# NEON INTERCEPT: build kit
**Neon Intercept: Arcade Missile Defense**

A neon-vector arcade missile-defense roguelite for **web (Netlify)** and **iPad (Xcode)**, built by **five Claude Code `/goal` loop sessions**.
Godot 4.7 · typed GDScript · zero external assets: every pixel is drawn in code, every sound is synthesised.

## What's in the kit
| Path | What it is |
|---|---|
| `CLAUDE.md` | Rules Claude Code loads every session: loop protocol, hard rules, platform rules, gotchas |
| `docs/DESIGN.md` | The game spec. Mechanics and every tuning number live here |
| `docs/DECISIONS.md` | Why things are the way they are (renderer, audio, touch, layout…) |
| `sessions/S1…S5_*.md` | One file per loop session, each with its `/goal` line to paste |
| `MILESTONES.json`, `STATE.md` | Progress and handoff notes (the loop maintains them) |
| `tools/verify.sh` | The only definition of "green": gates G0–G9, one PASS/FAIL line |
| `tools/milestones.py` | The only way milestones change status (refuses "done" without a fresh PASS) |
| `tools/web/smoke.mjs` | Playwright smoke test of the web build (touch + mouse) |
| `.mcp.json` | The Godot MCP server for this repo (godot-mcp-runtime) |
| `.claude/settings.json` | Permissions, plus a hook that re-reads STATE.md after compaction |
| Starters | `project.godot`, `export_presets.cfg`, `tools/build_scenes.gd`, `tests/*.gd`, `game/main.gd`, `platform/web_hooks.gd`. Validated and fixed in S1.1 |

## One-time setup (run all five sessions on the MacBook)
1. **Godot 4.7.x:** `brew install --cask godot`, then `ln -sf /Applications/Godot.app/Contents/MacOS/Godot /opt/homebrew/bin/godot`
2. **Export templates:** open Godot → *Editor › Manage Export Templates* → install **Web** and **iOS** for your exact 4.7.x.
3. **Xcode 26** with an iPad simulator runtime (*Xcode › Settings › Components*), then `sudo xcode-select -s /Applications/Xcode.app`
4. **Node 20+:** `brew install node`. **Netlify CLI:** `npm i -g netlify-cli && netlify login`
5. **Claude Code ≥ 2.1.139** (for `/goal`).

## Bootstrap the repo
```bash
cd ~/Documents/ClaudeWork
unzip ~/Downloads/NeonIntercept-kit.zip          # creates ./NeonIntercept
cd NeonIntercept
git init && git add -A && git commit -m "S1.0: kit"
gh repo create NCSTATEPACK16/NeonIntercept --private --source . --push   # optional
netlify sites:create --name neon-intercept-<suffix>                      # optional: enables draft deploys
```

## Godot MCP: required tool
- **Server:** `godot-mcp-runtime` (MIT, free, runs via `npx`; needs Godot ≥ 4.5 and Node ≥ 20). It lets Claude take screenshots, simulate input, run live GDScript and profile the *running* game. That's the cure for an agent that otherwise can't see what it built.
- It's declared in `.mcp.json`. Claude Code asks you once to approve the project server.
- The paths default to `/opt/homebrew/bin/npx` and `/Applications/Godot.app/...`. Override them with the `NEON_NPX` and `GODOT` env vars.
- `GODOT_MCP_DISABLE_ELICITATION=true` is set so its once-per-project confirmation prompt can't stall an unattended loop.
- It temporarily adds an `McpBridge` autoload to `project.godot` while a game runs. `verify.sh` refuses to go green if that line is ever left behind.
- *Lighter alternative:* `Coding-Solo/godot-mcp` (launch + logs only, no screenshots or input). Not enough for this project.

## Run a session
```bash
cd ~/Documents/ClaudeWork/NeonIntercept
claude --mcp-config .mcp.json --strict-mcp-config     # loads only the Godot MCP: fewer schema tokens
```
1. Press Shift+Tab until **auto mode** is on.
2. Open `sessions/S1_FIRST_LIGHT.md` and paste its `/goal …` block. Walk away.
3. `/goal` shows the status and the evaluator's latest reason. `/goal clear` stops the loop.

Use one fresh Claude Code process per session, in order S1 → S5. Opus is the best fit for S1 (architecture) and S4 (shaders + DSP).

**How a session proves it's done:** its last turn shows the raw output of `bash tools/verify.sh --session S#` (a PASS line), `python3 tools/milestones.py S#` (`k/k done`) and `git status --porcelain` (empty). The `/goal` evaluator only reads the transcript, so these must be printed, not claimed.

## Your checkpoints
Each session file ends with a short **Human checkpoint**: play the draft deploy on desktop and on the iPad, then bring feedback back to the planning chat.
**Before S5:** `echo YOURTEAMID > .apple-team-id` (your 10-character Apple Team ID; gitignored, copied into the iOS preset).

## Release (after S5)
- **Web:** play the RC draft URL, then `netlify deploy --prod --dir build/web`.
- **iPad:** open `build/ios-release/*.xcodeproj` in Xcode and follow `docs/RELEASE_IOS.md` (signing → run on iPad → Archive → TestFlight).

## Troubleshooting
| Symptom | Fix |
|---|---|
| `NEON_BLOCKED:` printed | Read the STATE.md Blockers section, fix it, then re-run the same `/goal` |
| G0 fails | Godot version doesn't match `.godot-version`, or the templates aren't installed |
| G6 READY timeout | Open `build/qa/web/touch.console.log` |
| G7 "no display" | Run on the Mac desktop session, not over SSH. (G7 briefly opens a game window on every session verify; that's expected) |
| Loop stopped without progress | `/goal` shows the reason. Send "continue" or re-issue the `/goal` |
| Context got compacted | Normal: the SessionStart hook re-injects STATE.md and milestone status |
