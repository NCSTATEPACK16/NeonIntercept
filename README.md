# NEON INTERCEPT: build kit
**Neon Intercept: Arcade Missile Defense**

A neon-vector arcade missile-defense roguelite for **web (Netlify)** and **iPad + iPhone (Xcode)**, built by **five Claude Code `/goal` loop sessions**.
Godot 4.7 · typed GDScript · zero external assets: every pixel is drawn in code, every sound is synthesised.

## What's in the kit
| Path | What it is |
|---|---|
| `CLAUDE.md` | Rules Claude Code loads every session: loop protocol, hard rules, platform rules, gotchas |
| `docs/DESIGN.md` | The game spec. Mechanics and every tuning number live here |
| `docs/DECISIONS.md` | Why things are the way they are (renderer, audio, touch, layout, hosting, run shape…) |
| `docs/CONTEXT.md` | Domain glossary: the words code, tests and reports use |
| `sessions/S1…S5_*.md` | One file per loop session, each with its `/goal` line to paste |
| `MILESTONES.json`, `STATE.md` | Progress and handoff notes (the loop maintains them) |
| `tools/verify.sh` | The only definition of "green": gates G0–G9, one PASS/FAIL line |
| `tools/milestones.py` | The only way milestones change status (refuses "done" without a fresh PASS) |
| `tools/web/smoke.mjs` | Playwright smoke test of the web build (touch + mouse) |
| `.mcp.json` | The Godot MCP server for this repo (godot-mcp-runtime) |
| `.claude/settings.json` | Permissions, plus a hook that re-reads STATE.md after compaction |
| Starters | `project.godot`, `export_presets.cfg`, `tools/build_scenes.gd`, `tests/*.gd`, `game/main.gd`, `platform/web_hooks.gd`. Validated and fixed in S1.1 |

## Play the latest build
No build is hosted yet (D024: one Netlify deploy, after S5). Export and serve it yourself from a clone of the branch you want to play (`s1-first-light` until it is merged):

```bash
bash tools/verify.sh --gates G5
```

```bash
python3 -m http.server 8080 -d build/web
```

Open `http://localhost:8080` on the same machine, or `http://<your-computer-ip>:8080` from an iPad or iPhone on the same Wi-Fi. G5 needs Godot 4.7.2 and its Web export templates (see the Mac setup below).

**How to play (S1 build):** tap or click the sky to fire. The interceptor detonates exactly where you tapped. By default the nearest ready battery fires (**AUTO**). Tap a silo, or press `1` `2` `3`, to arm Rapid Flak, Plasma Nova or Twin-Rail; tap it again or press `Q` to return to AUTO. `P`/`Esc` pauses. Lose all six cities and it's game over: tap, or press `R`, to retry.

## Where things run (D015)
| Sessions | Host | Why |
|---|---|---|
| S1–S4 | **Claude Code cloud sessions** on the `NeonIntercept` environment | Unattended. The environment's setup script installs Godot 4.7.2, the Web templates, netlify-cli and the smoke-test deps. G7 runs on an Xvfb display |
| S5 | **MacBook** | G9 needs Xcode and the iPad/iPhone simulators |

Each session works on its own branch and pushes every green commit (D016). Bradner Team merges the branch into `main` at the human checkpoint, then starts the next session.

| Session | Branch | Turn cap |
|---|---|---|
| S1 First Light | `s1-first-light` | 45 |
| S2 Threat Matrix | `s2-threat-matrix` | 60 |
| S3 Command Doctrine | `s3-command-doctrine` | 45 |
| S4 Signal & Noise | `s4-signal-and-noise` | 55 |
| S5 Launch (Mac) | `s5-launch` | 62 |

## Run a cloud session (S1–S4)
1. At claude.ai/code, start a **new session** with the **NeonIntercept** environment and the `NCSTATEPACK16/NeonIntercept` repository selected.
2. Turn **auto mode** on.
3. Open `sessions/S#_*.md` and paste its `/goal …` block. Walk away.
4. `/goal` shows the status and the evaluator's latest reason. `/goal clear` stops the loop.
5. When it finishes: review the `s#-…` branch (open a PR), merge it to `main`, then do the session's **Human checkpoint**.

**How a session proves it's done:** its last turn shows the raw output of `bash tools/verify.sh --session S#` (a PASS line), `python3 tools/milestones.py S#` (`k/k done`), `git status --porcelain` (empty) and `git log @{u}..HEAD` (empty: everything pushed). The `/goal` evaluator only reads the transcript, so these must be printed, not claimed.

## One-time Mac setup (before S5)
1. **Godot 4.7.2** (the exact version the cloud uses; needed from the first checkpoint if you want to play builds locally). Then `ln -sf /Applications/Godot.app/Contents/MacOS/Godot /opt/homebrew/bin/godot`.
2. **Export templates:** in Godot, *Editor › Manage Export Templates* → install **Web** and **iOS** for that exact version.
3. **Xcode 26** with **iPad and iPhone** simulator runtimes (*Xcode › Settings › Components*), then `sudo xcode-select -s /Applications/Xcode.app`.
4. **Node 20+:** `brew install node`. **Netlify CLI** (for the final deploy only): `npm i -g netlify-cli`.
5. **Claude Code ≥ 2.1.139** (for `/goal`). Clone the repo, then `cd tools/web && npm install && npx playwright install chromium`.
6. Run `claude --mcp-config .mcp.json --strict-mcp-config`, turn on auto mode, and paste the `/goal` from `sessions/S5_LAUNCH.md`.

The Apple Team ID (`Q82SM8NY2Y`) is already in `export_presets.cfg` (D017).

## Links
- Repo: https://github.com/NCSTATEPACK16/NeonIntercept
- Netlify site: https://neon-intercept-ncsp16.netlify.app (site id `e617bd8b-fcf5-48ce-8b69-f4234e869000`). **Nothing is deployed until all five loops finish** (D024). Then follow `docs/RELEASE_WEB.md`

## Godot MCP: required tool
- **Server:** `godot-mcp-runtime` (MIT, free, runs via `npx`; needs Godot ≥ 4.5 and Node ≥ 20). It lets Claude take screenshots, simulate input, run live GDScript and profile the *running* game.
- It's declared in `.mcp.json`. Paths come from the `NEON_NPX` and `GODOT` env vars (set on the cloud environment), defaulting to the Homebrew paths on the Mac.
- `GODOT_MCP_DISABLE_ELICITATION=true` is set so its once-per-project confirmation prompt can't stall an unattended loop.
- It temporarily adds an `McpBridge` autoload to `project.godot` while a game runs. `verify.sh` refuses to go green if that line is ever left behind.

## Your checkpoints
Each session file ends with a short **Human checkpoint**: merge the branch, export and serve the web build from the Mac (`bash tools/verify.sh --gates G5` then `python3 -m http.server 8080 -d build/web`), play it on desktop, iPad and iPhone, then bring feedback back to a planning chat.

## Release (after S5)
- **Web:** follow `docs/RELEASE_WEB.md` (written in S5.6): `netlify login` → `netlify link` → draft deploy → check → `netlify deploy --prod --dir build/web`.
- **iOS:** open `build/ios-release/*.xcodeproj` in Xcode and follow `docs/RELEASE_IOS.md` (signing → run on iPad and iPhone → Archive → TestFlight).

## Troubleshooting
| Symptom | Fix |
|---|---|
| `NEON_BLOCKED:` printed | Read the STATE.md Blockers section, fix it, then re-run the same `/goal` |
| G0 fails | Godot version doesn't match `.godot-version`, or the templates aren't installed |
| G6 READY timeout | Open `build/qa/web/touch.console.log` |
| G7 "no display" | Cloud: the SessionStart hook didn't start Xvfb. Run `pgrep Xvfb \|\| (Xvfb :99 -screen 0 2732x2048x24 -nolisten tcp &)`. Mac: run in the desktop session, not over SSH |
| `godot: command not found` in the cloud | The session isn't on the NeonIntercept environment, or its setup script failed. Start a new session on that environment |
| Loop stopped without progress | `/goal` shows the reason. Send "continue" or re-issue the `/goal` |
| Context got compacted | Normal: the SessionStart hook re-injects STATE.md and milestone status |
