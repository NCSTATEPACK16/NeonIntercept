#!/usr/bin/env bash
# shellcheck disable=SC2329  # gate_* functions and helpers are invoked indirectly ("gate_$g", trap)
# NEON INTERCEPT verification harness: the single definition of "green".
#
#   bash tools/verify.sh --quick            # G0-G4, the inner loop
#   bash tools/verify.sh --session S3       # every gate session S3 requires
#   bash tools/verify.sh --gates G3,G5      # specific gates only
#   options: --keep-going   run expensive gates even after a cheap gate failed
#            --no-display   CI only: lets G7 (windowed capture) SKIP instead of FAIL
#
# Gates: G0 env | G1 import | G2 build scenes | G3 tests | G4 policy | G5 web export
#        G6 web smoke | G7 windowed capture | G8 gauntlet | G9 iPad simulator build
#
# The last line is always one of:
#   NEON_VERIFY PASS session=<id> gates=<list> skipped=<list|none> elapsed=<s>s
#   NEON_VERIFY FAIL session=<id> failed=<list> first=<gate>: <reason>
# Exit code 0 only on PASS. Logs: build/verify/*.log. Summary: build/verify/summary.txt
#
# Why this exists: Godot exits 0 even after SCRIPT ERRORs, so every Godot run here is
# log-scanned, time-limited, and must print an explicit success marker.
# Portable to macOS /bin/bash 3.2 (no associative arrays, no mapfile, no ${x,,}).

set -u

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT" || exit 2
OUT="build/verify"
mkdir -p "$OUT"

SESSION="quick"
GATES_OVERRIDE=""
KEEP_GOING=0
NO_DISPLAY=0
GODOT_BIN=""
CHILD_PID=""
GATE_REASON=""
SCAN_FIRST=""

usage() {
  awk 'NR > 2 && /^#/ { sub(/^# ?/, ""); print; next } NR > 2 { exit }' "$0"
}

while [ $# -gt 0 ]; do
  case "$1" in
    --quick) SESSION="quick" ;;
    --session) shift; SESSION="${1:-}" ;;
    --session=*) SESSION="${1#*=}" ;;
    --gates) shift; GATES_OVERRIDE="$(printf '%s' "${1:-}" | tr ',' ' ')"; SESSION="custom" ;;
    --gates=*) GATES_OVERRIDE="$(printf '%s' "${1#*=}" | tr ',' ' ')"; SESSION="custom" ;;
    --keep-going) KEEP_GOING=1 ;;
    --no-display) NO_DISPLAY=1 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "verify.sh: unknown argument '$1'"; usage; exit 2 ;;
  esac
  shift
done
SESSION="$(printf '%s' "$SESSION" | tr '[:lower:]' '[:upper:]')"
[ "$SESSION" = "QUICK" ] && SESSION="quick"
[ "$SESSION" = "CUSTOM" ] && SESSION="custom"

gates_for() {
  case "$1" in
    quick) echo "G0 G1 G2 G3 G4" ;;
    S1) echo "G0 G1 G2 G3 G4 G5 G6 G7" ;;
    S2|S3|S4) echo "G0 G1 G2 G3 G4 G5 G6 G7 G8" ;;
    S5) echo "G0 G1 G2 G3 G4 G5 G6 G7 G8 G9" ;;
    custom) echo "$GATES_OVERRIDE" ;;
    *) echo "" ;;
  esac
}

gauntlet_seeds_for() {
  case "$1" in
    S2) echo 10 ;;
    S3|S4) echo 20 ;;
    S5) echo 50 ;;
    *) echo 5 ;;
  esac
}

REQ="$(gates_for "$SESSION")"
if [ -z "$REQ" ]; then
  echo "verify.sh: unknown session '$SESSION' (use --quick, --session S1..S5, or --gates)"
  echo "NEON_VERIFY FAIL session=$SESSION failed=args first=args: unknown session"
  exit 2
fi
case " $REQ " in *" G0 "*) ;; *) REQ="G0 $REQ" ;; esac   # G0 always runs: it locates Godot

# ---------------------------------------------------------------- helpers

cleanup_child() {
  if [ -n "$CHILD_PID" ]; then
    kill -TERM "$CHILD_PID" 2>/dev/null
    sleep 1
    kill -KILL "$CHILD_PID" 2>/dev/null
  fi
}
trap 'cleanup_child; echo "NEON_VERIFY FAIL session=$SESSION failed=interrupted first=interrupted: signal"; exit 130' INT TERM

# run_logged <timeout_seconds> <logfile> <cmd...>  -> command exit code, or 124 on timeout
# NEON_TIMEOUT_OVERRIDE=<s> replaces every gate timeout (used to test this harness).
run_logged() {
  local limit="${NEON_TIMEOUT_OVERRIDE:-$1}" log="$2"
  shift 2
  echo "\$ $*" >"$log"
  "$@" >>"$log" 2>&1 &
  CHILD_PID=$!
  local ticks=0 max=$((limit * 4))
  while kill -0 "$CHILD_PID" 2>/dev/null; do
    if [ "$ticks" -ge "$max" ]; then
      cleanup_child
      wait "$CHILD_PID" 2>/dev/null
      CHILD_PID=""
      echo "VERIFY_TIMEOUT after ${limit}s" >>"$log"
      return 124
    fi
    sleep 0.25
    ticks=$((ticks + 1))
  done
  wait "$CHILD_PID"
  local rc=$?
  CHILD_PID=""
  return "$rc"
}

# Lines that make a Godot log red. Test names never contain these exact phrases.
BAD_RE='SCRIPT ERROR|Parse Error|USER ERROR|USER WARNING|SHADER ERROR|^ERROR:|[[:space:]]ERROR:|^WARNING:|[[:space:]]WARNING:|leaked at exit|Leaked instance|still in use at exit|Orphan StringName|Failed to load script|Failed loading resource|Invalid call|Invalid access|Invalid get index|Invalid set index|Nonexistent function|Attempt to call|not declared in the current scope|Could not find type|Assertion failed'

ALLOW_RAW="tools/verify_allowlist.txt"
ALLOW_EFF="$OUT/.allowlist.effective"
: >"$ALLOW_EFF"
if [ -f "$ALLOW_RAW" ]; then
  grep -vE '^[[:space:]]*(#|$)' "$ALLOW_RAW" >"$ALLOW_EFF" 2>/dev/null || true
fi

# scan_log <log>  -> 0 clean, 1 offending lines (first one in SCAN_FIRST)
scan_log() {
  local log="$1" hits res_hits
  hits="$(grep -E "$BAD_RE" "$log" 2>/dev/null || true)"
  if [ -n "$hits" ] && [ -s "$ALLOW_EFF" ]; then
    hits="$(printf '%s\n' "$hits" | grep -vE -f "$ALLOW_EFF" || true)"
  fi
  # A res:// problem can never be allowlisted.
  res_hits="$(grep -E "$BAD_RE" "$log" 2>/dev/null | grep 'res://' || true)"
  if [ -n "$res_hits" ]; then
    hits="$(printf '%s\n%s\n' "$res_hits" "$hits" | grep -v '^$' || true)"
  fi
  if [ -n "$hits" ]; then
    printf '%s\n' "$hits" >"${log%.log}.offending.txt"
    SCAN_FIRST="$(printf '%s\n' "$hits" | head -n 1 | cut -c1-220)"
    return 1
  fi
  return 0
}

# check_run <log> <rc> <marker|"">
check_run() {
  local log="$1" rc="$2" marker="$3"
  if [ "$rc" -eq 124 ]; then GATE_REASON="timeout (see $log)"; return 1; fi
  if ! scan_log "$log"; then GATE_REASON="$SCAN_FIRST  (all: ${log%.log}.offending.txt)"; return 1; fi
  if [ "$rc" -ne 0 ]; then GATE_REASON="exit code $rc (see $log)"; return 1; fi
  if [ -n "$marker" ] && ! grep -q "$marker" "$log"; then
    GATE_REASON="success marker '$marker' missing (see $log)"; return 1
  fi
  return 0
}

find_godot() {
  if [ -n "${GODOT:-}" ]; then
    if [ -x "$GODOT" ] || command -v "$GODOT" >/dev/null 2>&1; then echo "$GODOT"; return; fi
  fi
  local c
  for c in godot godot4 Godot; do
    if command -v "$c" >/dev/null 2>&1; then command -v "$c"; return; fi
  done
  for c in "/Applications/Godot.app/Contents/MacOS/Godot" "$HOME/Applications/Godot.app/Contents/MacOS/Godot"; do
    if [ -x "$c" ]; then echo "$c"; return; fi
  done
  echo ""
}

# "4.7.1.stable.official.abc123" -> "4.7.1.stable"
template_dir_name() {
  printf '%s' "$1" | awk -F. '{ out=$1; for (i=2; i<=NF; i++) { out=out"."$i; if ($i ~ /^(stable|rc[0-9]+|beta[0-9]+|alpha[0-9]+|dev[0-9]+)$/) break } print out }'
}

templates_root() {
  case "$(uname -s)" in
    Darwin) echo "$HOME/Library/Application Support/Godot/export_templates" ;;
    MINGW*|MSYS*|CYGWIN*) echo "${APPDATA:-$HOME/AppData/Roaming}/Godot/export_templates" ;;
    *) echo "${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates" ;;
  esac
}

wants() { case " $REQ " in *" $1 "*) return 0 ;; *) return 1 ;; esac; }

# ---------------------------------------------------------------- gates

gate_G0() {
  local log="$OUT/G0_env.log" ver want tdir troot
  : >"$log"
  GODOT_BIN="$(find_godot)"
  if [ -z "$GODOT_BIN" ]; then
    GATE_REASON="Godot not found: install 4.7.x or export GODOT=/path/to/Godot"; return 1
  fi
  ver="$("$GODOT_BIN" --headless --version 2>/dev/null | tr -d '\r' | grep -E '^[0-9]+\.[0-9]+' | tail -n 1)"
  want="$(tr -d ' \r\n' <.godot-version 2>/dev/null)"
  {
    echo "godot: $GODOT_BIN"
    echo "version: $ver (want $want.x)"
    echo "os: $(uname -sm)"
    echo "python3: $(command -v python3 || echo MISSING)"
    echo "node: $(node -v 2>/dev/null || echo MISSING)"
    echo "git head: $(git rev-parse --short HEAD 2>/dev/null || echo none)"
  } >>"$log"
  case "$ver" in
    "$want".*) ;;
    *) GATE_REASON="Godot '$ver' does not match .godot-version ($want.x)"; return 1 ;;
  esac
  if ! command -v python3 >/dev/null 2>&1; then GATE_REASON="python3 missing"; return 1; fi
  tdir="$(template_dir_name "$ver")"
  troot="$(templates_root)/$tdir"
  echo "templates: $troot" >>"$log"
  if wants G5 && [ ! -f "$troot/web_nothreads_release.zip" ]; then
    GATE_REASON="Web export templates missing ($troot/web_nothreads_release.zip). Install via Editor > Manage Export Templates"; return 1
  fi
  if wants G9 && [ ! -f "$troot/ios.zip" ]; then
    GATE_REASON="iOS export template missing ($troot/ios.zip)"; return 1
  fi
  if wants G6; then
    local major
    major="$(node -v 2>/dev/null | sed -E 's/^v([0-9]+).*/\1/')"
    if [ -z "$major" ] || [ "$major" -lt 20 ]; then GATE_REASON="Node >= 20 required for G6 (found '$(node -v 2>/dev/null)')"; return 1; fi
    if [ ! -d tools/web/node_modules/playwright ]; then
      GATE_REASON="run: (cd tools/web && npm install && npx playwright install chromium)"; return 1
    fi
  fi
  GATE_REASON="$ver"
  return 0
}

gate_G1() {
  local log="$OUT/G1_import.log"
  run_logged 600 "$log" "$GODOT_BIN" --headless --path . --import
  check_run "$log" $? "" || return 1
  return 0
}

gate_G2() {
  local log="$OUT/G2_build_scenes.log"
  run_logged 300 "$log" "$GODOT_BIN" --headless --path . -s res://tools/build_scenes.gd
  check_run "$log" $? "BUILD_SCENES OK" || return 1
  if [ ! -f scenes/Main.tscn ]; then GATE_REASON="scenes/Main.tscn not generated"; return 1; fi
  GATE_REASON="$(grep -c '^  wrote ' "$log" | tr -d ' ') scene(s) written"
  return 0
}

gate_G3() {
  local log="$OUT/G3_tests.log"
  run_logged 900 "$log" "$GODOT_BIN" --headless --path . --fixed-fps 60 -s res://tests/run_tests.gd -- \
    --dirs=res://tests/unit,res://tests/acceptance
  check_run "$log" $? "TESTS PASS" || return 1
  GATE_REASON="$(grep -m1 'TESTS PASS' "$log")"
  return 0
}

gate_G4() {
  local log="$OUT/G4_policy.log" v
  : >"$log"
  # 1. No media / font / model / imported-asset files outside generated outputs.
  v="$(find . \( -path ./build -o -path ./generated -o -path ./.godot -o -path ./.mcp -o -path ./.git -o -name node_modules \) -prune -o -type f \( \
      -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' -o -iname '*.gif' -o -iname '*.bmp' -o -iname '*.tga' \
      -o -iname '*.svg' -o -iname '*.ktx' -o -iname '*.exr' -o -iname '*.hdr' -o -iname '*.ogg' -o -iname '*.wav' -o -iname '*.mp3' \
      -o -iname '*.flac' -o -iname '*.ttf' -o -iname '*.otf' -o -iname '*.woff' -o -iname '*.woff2' -o -iname '*.fnt' -o -iname '*.glb' \
      -o -iname '*.gltf' -o -iname '*.fbx' -o -iname '*.obj' -o -iname '*.blend' -o -iname '*.import' \) -print 2>/dev/null)"
  [ -n "$v" ] && printf 'external/binary asset files are not allowed:\n%s\n' "$v" >>"$log"
  # 2. Resources and scenes only where generators put them.
  v="$(find . \( -path ./build -o -path ./generated -o -path ./scenes -o -path ./.godot -o -path ./.git -o -name node_modules \) -prune -o -type f \( -name '*.tscn' -o -name '*.tres' -o -name '*.res' -o -name '*.scn' \) -print 2>/dev/null)"
  [ -n "$v" ] && printf 'scene/resource files outside scenes/ (generated) are not allowed:\n%s\n' "$v" >>"$log"
  # 3. No third-party addons.
  [ -d addons ] && echo "addons/ directory is not allowed (no third-party code)" >>"$log"
  # 4. Godot MCP bridge must not be left behind.
  grep -n "McpBridge" project.godot >/dev/null 2>&1 && echo "project.godot still contains the McpBridge autoload: call stop_project in the Godot MCP" >>"$log"
  # 5. Locked project settings.
  grep -q '^renderer/rendering_method="gl_compatibility"' project.godot || echo 'project.godot: renderer/rendering_method must stay "gl_compatibility"' >>"$log"
  grep -q '^renderer/rendering_method.mobile="gl_compatibility"' project.godot || echo 'project.godot: renderer/rendering_method.mobile must stay "gl_compatibility"' >>"$log"
  for v in untyped_declaration unsafe_property_access unsafe_method_access; do
    grep -q "^gdscript/warnings/$v=2" project.godot || echo "project.godot: gdscript/warnings/$v must stay 2 (error)" >>"$log"
  done
  grep -q '^variant/thread_support=false' export_presets.cfg 2>/dev/null || echo "export_presets.cfg: Web preset must keep variant/thread_support=false" >>"$log"
  # 6. Sim purity: no engine clocks, global RNG, input, nodes or tree access in sim/.
  if [ -d sim ]; then
    local purity
    purity='(^|[^.A-Za-z0-9_])(randf|randi|randf_range|randi_range|randfn|randomize|seed)\(|(^|[^A-Za-z0-9_])(Time|OS|Engine|Input|DisplayServer|RenderingServer|AudioServer)\.|get_tree\(|get_node\(|^[[:space:]]*extends[[:space:]]+(Node|Control|CanvasItem|CanvasLayer|Sprite2D)'
    find sim -name '*.gd' -print 2>/dev/null | while IFS= read -r f; do
      hits="$(sed -e 's/#.*$//' "$f" | grep -nE "$purity" || true)"
      [ -n "$hits" ] && printf 'sim purity violation in %s:\n%s\n' "$f" "$hits" >>"$log"
    done
  fi
  # 7. Nothing huge committed.
  v="$(find . \( -path ./build -o -path ./generated -o -path ./.godot -o -path ./.git -o -name node_modules \) -prune -o -type f -size +1024k -print 2>/dev/null)"
  [ -n "$v" ] && printf 'files over 1 MB are not allowed in the repo:\n%s\n' "$v" >>"$log"
  if [ -s "$log" ]; then
    GATE_REASON="$(head -n 1 "$log") (see $log)"
    return 1
  fi
  echo "policy clean" >"$log"
  GATE_REASON="policy clean"
  return 0
}

gate_G5() {
  local log="$OUT/G5_web_export.log" f size budget
  rm -rf build/web && mkdir -p build/web
  run_logged 900 "$log" "$GODOT_BIN" --headless --path . --export-release "Web" build/web/index.html
  check_run "$log" $? "" || return 1
  for f in index.html index.js index.wasm index.pck; do
    if [ ! -f "build/web/$f" ]; then GATE_REASON="build/web/$f missing after export (see $log)"; return 1; fi
  done
  size=$(( $(wc -c <build/web/index.pck) / 1024 ))
  budget="${NEON_PCK_BUDGET_KB:-3072}"
  if [ "$size" -gt "$budget" ]; then GATE_REASON="index.pck is ${size} KB (budget ${budget} KB)"; return 1; fi
  GATE_REASON="index.pck ${size} KB"
  return 0
}

gate_G6() {
  local log="$OUT/G6_web_smoke.log" rc
  if [ ! -f build/web/index.html ]; then GATE_REASON="no web build (G5 must pass first)"; return 1; fi
  run_logged 300 "$log" node tools/web/smoke.mjs --dir build/web --out build/qa/web
  rc=$?
  if [ "$rc" -eq 124 ]; then GATE_REASON="timeout (see $log)"; return 1; fi
  if [ "$rc" -ne 0 ] || ! grep -q "SMOKE PASS" "$log"; then
    GATE_REASON="$(grep -m1 -E 'SMOKE FAIL|Error' "$log" | cut -c1-220) (see $log)"; return 1
  fi
  GATE_REASON="$(grep -m1 'SMOKE PASS' "$log")"
  return 0
}

gate_G7() {
  local log="$OUT/G7_capture.log"
  if [ "$NO_DISPLAY" -eq 1 ]; then GATE_REASON="--no-display"; return 2; fi
  if [ "$(uname -s)" != "Darwin" ] && [ -z "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]; then
    GATE_REASON="no display available (windowed capture needs one)"; return 2
  fi
  mkdir -p build/qa
  run_logged 300 "$log" "$GODOT_BIN" --path . --resolution 1440x1080 -s res://tests/qa/capture.gd -- --out=build/qa
  check_run "$log" $? "CAPTURE PASS" || return 1
  GATE_REASON="frames: $(grep -o 'file=[^ ]*' "$log" | sed 's/file=//' | tr '\n' ' ')- open them with Read"
  return 0
}

gate_G8() {
  local log="$OUT/G8_gauntlet.log" seeds
  if [ ! -d tests/gauntlet ]; then GATE_REASON="tests/gauntlet/ missing (introduced in S2.1)"; return 1; fi
  seeds="${NEON_GAUNTLET_SEEDS:-$(gauntlet_seeds_for "$SESSION")}"
  run_logged 2700 "$log" "$GODOT_BIN" --headless --path . --fixed-fps 60 -s res://tests/run_tests.gd -- \
    --dirs=res://tests/gauntlet --seeds="$seeds" --watchdog=2600
  check_run "$log" $? "TESTS PASS" || return 1
  GATE_REASON="$(grep -m1 'TESTS PASS' "$log") seeds=$seeds"
  return 0
}

gate_G9() {
  local log="$OUT/G9_ios.log" rc
  if [ "$(uname -s)" != "Darwin" ]; then GATE_REASON="requires macOS with Xcode"; return 1; fi
  if [ ! -f tools/ios_build.sh ]; then GATE_REASON="tools/ios_build.sh missing (introduced in S5.1)"; return 1; fi
  run_logged 2400 "$log" env GODOT="$GODOT_BIN" bash tools/ios_build.sh
  rc=$?
  if [ "$rc" -eq 124 ]; then GATE_REASON="timeout (see $log)"; return 1; fi
  if [ "$rc" -ne 0 ] || ! grep -q "IOS PASS" "$log"; then GATE_REASON="ios_build.sh failed (exit $rc, see $log)"; return 1; fi
  GATE_REASON="$(grep -m1 'IOS PASS' "$log")"
  return 0
}

is_cheap() { case "$1" in G0|G1|G2|G3|G4) return 0 ;; *) return 1 ;; esac; }

# ---------------------------------------------------------------- run

START_ALL=$(date +%s)
echo "NEON verify: session=$SESSION gates=$(echo "$REQ" | tr ' ' ',')"
NAMES=""
LINES=""
FAILED=""
SKIPPED=""
FIRST_FAIL=""
CHEAP_FAILED=0

record() {  # gate result secs note
  local line
  line="$(printf '%-3s %-6s %4ss  %s' "$1" "$2" "$3" "$4")"
  echo "$line"
  LINES="$LINES$line
"
  NAMES="$NAMES $1"
  case "$2" in
    FAIL|NOTRUN)
      FAILED="$FAILED,$1"
      [ -z "$FIRST_FAIL" ] && FIRST_FAIL="$1: $4"
      ;;
    SKIP) SKIPPED="$SKIPPED,$1" ;;
  esac
}

for g in $REQ; do
  if [ "$g" != "G0" ] && [ -z "$GODOT_BIN" ]; then
    record "$g" "NOTRUN" 0 "Godot unavailable (G0 failed)"; continue
  fi
  if [ "$CHEAP_FAILED" -eq 1 ] && [ "$KEEP_GOING" -eq 0 ] && ! is_cheap "$g"; then
    record "$g" "NOTRUN" 0 "not run: an earlier gate failed (use --keep-going)"; continue
  fi
  t0=$(date +%s)
  GATE_REASON=""
  "gate_$g"
  rc=$?
  secs=$(( $(date +%s) - t0 ))
  if [ "$rc" -eq 0 ]; then
    record "$g" "PASS" "$secs" "$GATE_REASON"
  elif [ "$rc" -eq 2 ] && [ "$g" = "G7" ] && [ "$NO_DISPLAY" -eq 1 ]; then
    record "$g" "SKIP" "$secs" "$GATE_REASON"
  else
    [ "$rc" -eq 2 ] && GATE_REASON="cannot skip a required gate: $GATE_REASON"
    record "$g" "FAIL" "$secs" "$GATE_REASON"
    is_cheap "$g" && CHEAP_FAILED=1
  fi
done

ELAPSED=$(( $(date +%s) - START_ALL ))
GATES_CSV="$(echo "$REQ" | tr ' ' ',')"
if [ -z "$FAILED" ]; then
  SK="${SKIPPED#,}"; [ -z "$SK" ] && SK="none"
  FINAL="NEON_VERIFY PASS session=$SESSION gates=$GATES_CSV skipped=$SK elapsed=${ELAPSED}s"
  CODE=0
else
  FINAL="NEON_VERIFY FAIL session=$SESSION failed=${FAILED#,} first=$FIRST_FAIL"
  CODE=1
fi
{
  echo "utc: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
  echo "head: $(git rev-parse --short HEAD 2>/dev/null || echo none)"
  printf '%s' "$LINES"
  echo "$FINAL"
} >"$OUT/summary.txt"
echo "$FINAL"
exit $CODE
