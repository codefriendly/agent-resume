# agent-resume

Coding agents come back in their own conversation after a reboot, in the
same terminal. Each agent's hook tells the terminal runtime how to resume it.
The runtime keeps that command and runs it in the restored terminal.

It works with [herdr-core](https://github.com/herdrdev/herdr-core) 0.1.23 and
later, which implements the
[Program Resume Protocol (OSC 7577)](https://www.superlogical.com/rex/docs/build/program-resume).
Outside herdr-core (`$HC_TERMINAL_ID` or `$OSC7577_TOKEN` unset) everything
here does nothing.

## Install

```sh
./install            # lists the agents it can install
./install claude     # installs one
```

For each agent you name, it:

1. copies `resume-report` to `~/.local/bin` (`BIN_DIR` changes that, and
   it has to be on `PATH`);
2. copies that agent's hook or plugin into the agent's own folder;
3. adds the hook to the agent's settings, keeping everything else in them.

Running it again updates. Nothing points back into the checkout, so you can
move or delete it afterwards.

- `./install --dry-run <agent>` prints what it would change, and changes
  nothing.
- `./install --remove <agent>` undoes it. `resume-report` stays, since other
  agents may use it.
- It needs `jq`.
- **A settings file that is a link** (a dotfile manager such as chezmoi or
  stow owns it) is never edited. The installer prints the snippet to add
  instead.

**To install by hand** (no `jq`, or you'd rather see every step), follow
[MANUAL_INSTALL.md](MANUAL_INSTALL.md).

## How it works

`bin/resume-report COMMAND [ARG...]` is the only shared piece, and it knows
no agents. Each agent's own hook calls it with that agent's full resume
command:

```
resume-report claude --resume 7f3a…
```

It writes one OSC 7577 report to the agent's terminal:

```
ESC ] 7577 ; pid=<agent pid>:time=<unix seconds>:argv=Y2xhdWRl,LS1yZXN1bWU=,…:mac=<sha256 hex> ESC \
```

- **Format:** each argument is standard base64 (padded), and arguments are
  separated by commas. `pid` is the agent's process, not the hook's.
- **Token:** herdr-core gives each terminal a secret `OSC7577_TOKEN`, and
  hooks inherit it unless the agent removes it. `mac` is the SHA-256 of everything before `:mac=`,
  then `:`, then the token. herdr-core takes a report only with the right
  mac, a time within a minute of its clock, and a `pid` that is a live
  process of the same user under the terminal. Text that merely shows up
  on screen, such as a file or an agent's output, can't plant a command.
  Without a token, nothing is written.
- **Which terminal:** hooks have no terminal of their own, so the script
  walks up its parent processes to the nearest one named `COMMAND` and
  writes to that process's terminal. If that process has no terminal (a
  nested `claude -p`, for example), nothing is written. An agent whose
  process isn't named like its command names its process in
  `RESUME_REPORT_PID` instead.
- **Errors:** it never fails and never writes to stdout, so it can't break
  a hook or reach the model's context.

herdr-core ties the command to the agent's process. It drops the command
when that process exits, keeps it through a reboot or other loss, and
takes a newer report from the same process in its place, so reporting
again on every turn is fine. It runs the command in the agent's own working
directory. It needs `base64` and `sha256sum` (or `shasum -a 256` on macOS).

## Agents

| Agent | `./install` | Reports | When |
| --- | --- | --- | --- |
| Claude Code | `claude` | `claude --resume <session_id>` (plain `claude` until the first turn ends) | `SessionStart`, `Stop` |
| amp | `amp` | `amp threads continue <thread>` | `session.start`, `agent.end` of the thread on screen |
| opencode 2, **before 2.4.6 only** ([why](#notes)) | `opencode` | `opencode --session <id>` | the open session changes (checked each second) |
| goose | `goose` | `goose session --resume --session-id <id>` | `SessionStart`, `UserPromptSubmit` |
| Grok | `grok` | `grok --resume <session_id>` | `SessionStart`, `Stop` |
| Antigravity CLI | `agy` | `agy --conversation <conversationId>` | `SessionStart`, `Stop` |
| Qwen Code | `qwen` | `qwen --resume <session_id>` (plain `qwen` until the first turn ends) | `SessionStart`, `Stop` |

Each agent's files are in `agents/<name>/`, with its `install` steps.

Codex (0.176.0 and later), Pi (1.7.0 and later) and Crush (0.103.0 and
later) report OSC 7577 themselves, so they need nothing from here. All three
remove `OSC7577_TOKEN` before any hook or extension runs, so a hook couldn't
report for them anyway. If you installed the Codex hook from 1.0.0, see
[CHANGELOG.md](CHANGELOG.md) for removing it.

Codex doesn't report every session: not with a `CODEX_HOME` of your own, with
flags such as `-c`, `-p` or `-s`, or when its own binary is inside the working
directory (a standalone install started from `~`).

The hooks here report the conversation, not the options the agent was started
with (`agy --model …`). What else comes back is up to the agent: Claude Code
restores a session's model and permission mode, but not flags such as
`--mcp-config` or `--add-dir`.

### Notes

- **Claude Code** sessions running in the background (`/bg`, `claude agents`)
  run under a supervisor, not in the window, so they aren't covered.
- **amp** runs plugins in a helper process that is also named `amp` and has
  no terminal, under the window's `amp`. That is why `resume-report` walks
  on through a same-named parent.
- **opencode 2** plugins have two parts. The server part runs in the
  background service that every window shares, so it can't know its
  terminal. The TUI part runs in the window's own process. This plugin is TUI
  only. It reads `context.ui.router.current()`, which is
  `{type: "session", sessionID}` while a session is open. Since 2.4.6,
  opencode removes `OSC7577_TOKEN` at startup but doesn't report anything
  itself, so the plugin does nothing there. Native reporting is proposed in
  [#66586](https://github.com/anomalyco/opencode/pull/66586).
- **agy** starts a session with its first prompt, so a window
  that was never used reports nothing. A resumed window reports again at the
  end of its first turn. Windows on agy's shared server (Agent View,
  `--server`, `sharedServer`) are untested: their hooks may not run under the
  window.
- **goose** saves a session when it starts, so even an unused window comes
  back in its own session. After `/new`, the old session stays reported until
  the next prompt.
- **Grok** also runs the hooks in `~/.claude/settings.json`. The Claude hook
  finds no `claude` process above it there and does nothing. Grok loads
  hooks only in folders you have trusted. Grok 2.x runs them in a background
  daemon and is untested here.
- **agy** reads a JSON reply from its hooks on stdout, so its hook answers
  `{}`.
- **Qwen Code** runs as a Node script, so its process is named
  `node-MainThread`. Its hook runs as Qwen's own child and names its parent
  in `RESUME_REPORT_PID`.

## Tests

```
tests/run.sh                         # encoding, hook input, the installer
tests/run.sh /path/to/herdr-core     # plus end to end in an isolated core
```

The installer tests use a scratch home folder. The end-to-end part runs its
own core, with its own `HC_SESSION` and scratch dirs under `/var/tmp`, and
removes them afterwards. It never touches your running core.

Changes in each release: [CHANGELOG.md](CHANGELOG.md). Working on this repo, or adding an agent: see [AGENTS.md](AGENTS.md).

## License

MIT, see [LICENSE](LICENSE).
