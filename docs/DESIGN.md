# Design notes

Strays came out of a design interview: the author kept starting dev servers, Python scripts and Claude Code
sessions across terminal tabs and forgetting them. On the machine it was designed on there were seven Claude
sessions open (the oldest six days, each with about five MCP helper processes), and one `npm start` that had lost
its terminal nine hours earlier and was still serving a port. These are the decisions, and why.

## Shape

- **Menu-bar item + popover**, not a window app. A window you have to remember to open defeats the purpose. The
  icon shows a green number, how many AI sessions are working right now (nothing at 0), and gets an orange dot when
  something is stale. The server count lives in the panel header and the tooltip.
- **CLI too**, sharing all logic (`StraysCore`, `StraysSystem`) and settings with the app.

## What is listed

- **Dev filter**: your processes that listen on a port, plus known dev runtimes without one. Apple and app
  processes appear only if they hold a port, in a collapsed *System & apps* section (port 5000 = AirPlay is the
  classic trap).
- Things **apps start for themselves** (editor language servers, browser bridges) are hidden unless they hold a
  port: they are the app's business, not forgotten work.

## Grouping: what is "one thing"

A row is rooted at the top-most process below something the user interacts with: an interactive shell, a
terminal multiplexer, an AI session, an app, or launchd (after the terminal went away). Everything below the root
belongs to the row, so `npm start → sh -c → tsx → node` is one row named after its project with port 5317.

- **AI sessions are boundaries.** Their port-less children (MCP servers) fold under the session as helpers; a
  child that listens on a port (a dev server Claude started) becomes its own server row that remembers which
  session started it.
- **Project name** comes from the git root above the working directory (`mono › web` inside a monorepo), never
  climbing above the home folder.
- **Labels** prefer what a person typed: rewritten titles (`npm start`, `next-server`), package names from
  `node_modules`, console scripts from `bin/`, `python -m` modules, and the command inside Claude Code's
  `zsh -c "… eval '<command>' …"` wrapper.

## AI sessions: working or idle

Claude Code publishes its own status in `~/.claude/sessions/<pid>.json`: `busy`, `idle`, or `shell` (a shell
command it started is still running). Those three come from watching real session files, not from a spec, so Strays
shows exactly what the session reports and calls any other value "State unknown" instead of guessing.

- **Groups**: *Working* (only `busy`) on top, *Idle* (idle and shell-task sessions, foldable, remembered) below, and
  *Can't tell* (Codex, Gemini CLI, Aider, opencode, or a status Strays doesn't know) only when it has members.
  Order inside a group is unchanged, so rows move only when a session changes group, never under the cursor.
- **Markers**: a pulsing green dot and "Working 3m" (time in the current turn) on a soft green row; a hollow grey
  dot and "Idle 7m"; a blue terminal glyph and "Shell task running"; a grey question mark and "State unknown".
  Colour is never the only signal, and Reduce Motion turns the pulse and the spinner into still shapes.
  They are Core Animation layers on purpose: a SwiftUI `repeatForever` re-rendered the whole panel every frame
  (about 55% of a core) and kept doing so while the popover was closed.
- **Freshness**: with the panel closed, a full scan runs every 30 s and a light check re-reads only the status files
  of the sessions already listed every 5 s. That check needs no process table, and a file that now names another
  session (a recycled PID) is ignored.
- **Other agents are never guessed from CPU.** An agent waiting on a model API call uses almost none, so a guess
  would be wrong exactly when it matters. They say "State unknown" and stay out of the working count.

## Stale

- **Orphaned**: parent gone, adopted by launchd, and not a launchd job (`launchctl list` tells brew services
  apart).
- **Idle**: under 0.5% of a core over the last 3 h (observed history; falls back to the lifetime average), or, for
  Claude Code, the session's own `idle` (or `shell`) status and last activity. A `working` session is never idle.
- **Old**: running over 24 h.
- launchd services and system rows are never stale. All thresholds are settings.

## Stopping

- **Graceful, whole row**: the row's tree, but never across a boundary: terminal tabs (session leaders with a tty,
  shells not clearly running a command), apps, other AI sessions, macOS, other users, and other rows that were not
  selected. Freeze with `SIGSTOP` (re-scanning until nothing new appears), `SIGTERM`, `SIGCONT`, wait, pick up
  anything respawned, then freeze and `SIGKILL` survivors after 5 s.
- **The confirmation shows the real plan** (counted from a fresh snapshot) and names what it leaves running.
- **Inline two-click confirm** that names the count ("Stop 4"), no modal dialog. There is no undo for a killed
  process, so the friction is proportional: one extra click, and the strip disarms itself after 6 s.
- Bulk *Stop stale…* and *Stop everything in &lt;project&gt;* show the list before the one confirm.

## Extras that made the cut

Open in browser (only for ports that answered a `HEAD /` with HTTP), show the terminal tab (Terminal / iTerm2 via
AppleScript, by tty), open the project in Cursor (or VS Code, Zed, Xcode), copy menu, port lookup in the filter
(`:3000` shows the holder or "free"), daily reminder at 18:00, global shortcut ⌃⌥P, open at login, Docker
containers over the local socket.

## Found in the pre-release review (and fixed)

An independent review before the first release found that a stop could reach further than its row (an editor's integrated
terminal, a server listed separately), that unknown shells (pwsh, nix's `bash --rcfile`, xonsh) could be grouped
into a row, several redaction gaps, a helper's "copy stop command" resolving to its whole session, a respawn race,
a crash on absurd timestamps, a hang on a FIFO, and audit checks weaker than the docs. Each has a test now.

## Deliberately not done

- **Restarting** a stopped process: its environment, stdin and output are gone; a "restart" would be a guess.
- **Logs** of running processes: their stdout belongs to the terminal that started them.
- **Other users' processes**: would need root, which this project never asks for.
