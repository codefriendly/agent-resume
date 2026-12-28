# Working on agent-resume

Read [README.md](README.md) first: it describes the design and the install.

## Layout

- `bin/resume-report`: the only piece every agent uses. It writes the
  OSC 7577 resume report (upstream herdr-core) to the agent's terminal.
- `install`, `lib/install.sh`: the installer and its helpers.
- `agents/<name>/`: one folder per agent. Its hook, extension or plugin,
  and its `install` steps (sourced by `./install`, using the helpers).
- `tests/run.sh`: every test.
- `MANUAL_INSTALL.md`: the installer's steps, by hand.
- `CHANGELOG.md`: what changed in each release, for users.

## Rules

- **Shared parts know no agents.** `resume-report`, `install` and
  `lib/install.sh` hold no list or table of agents, their commands, or
  their paths. Each agent's folder knows its own. `./install` finds the
  agents by looking for `agents/*/install`.
- **Agents are not patched.** Use their hooks, extensions and plugins only.
- **Hooks never break the agent.** They always exit 0, write nothing to
  stdout unless the agent requires a reply (agy's `{}`), and do nothing
  outside herdr-core (`HC_TERMINAL_ID` unset).
- **The installer never edits a linked settings file.** It prints the
  snippet instead. It merges into settings and never replaces them, and
  running it twice changes nothing more.
- **Keep the docs in step.** A change to an agent's install changes its
  `MANUAL_INSTALL.md` section, and a new agent gets a README row, a
  `MANUAL_INSTALL.md` section and tests.

## Adding an agent

1. Check that it doesn't report OSC 7577 itself (search its docs, changelog
   and binary for `OSC7577_TOKEN`). One that does needs nothing from here:
   Codex, Pi and Crush do. Check too that it doesn't remove the token before
   its hooks run: opencode does, so its plugin can't report.
2. Find out, from its docs or a probe hook that logs its input and its
   parent processes:
   - which events it has, and the session ID in their input;
   - its command to resume a session by ID;
   - whether its hooks run under the window's own process (the one with
     the terminal), or in a shared daemon or background service. A shared
     one reports into the wrong terminal: Codex's daemon did.
   - its process name. If it isn't the command's name (a Node script is
     `node-MainThread`), the hook sets `RESUME_REPORT_PID` to the agent's
     process.
3. Write `agents/<name>/hook` (or the plugin) and `agents/<name>/install`.
4. Add dry-run tests for its hook input to `tests/run.sh`.
5. Test it live end to end (below): the agent reports, the holder is
   killed, and the agent comes back in the same conversation. Check two
   windows at once, and a window that was never used.

## Testing

- `tests/run.sh` runs without a core. `tests/run.sh <herdr-core binary>`
  adds the end-to-end checks against a build with OSC 7577 resume
  (upstream herdr-core 0.1.23 or later, e.g. `/usr/bin/herdr-core`).
- **Live tests use only an isolated herdr-core:** its own `HC_SESSION`, and
  `XDG_RUNTIME_DIR`, `XDG_STATE_HOME` and `XDG_CONFIG_HOME` under
  `/var/tmp`, as `tests/run.sh` does. Never touch the machine's own core or
  the agents running in it. Clean up afterwards; note that `pkill -f
  <path>` also matches the shell running it.
- Give each agent its own scratch config folder in the test, never the
  user's real one. Link only login files when an agent needs an account.
- **Prefer free models.** Claude Code, opencode, goose and Qwen Code
  can run on a local Ollama model. Ask before any run that costs
  money, and use the agent's cheapest model and lowest effort.
- Kill the test core's holder process to simulate a loss: every terminal of
  that core comes back at once.
- An agent's own consent or terms screens are for its user to answer.

## Commits

Lowercase conventional commits, one line (`feat: …`, `fix: …`, `docs: …`).

## Releases

Semantic versions, tagged `vX.Y.Z`. Major: hooks already installed stop
working, or `resume-report` or `./install` changes incompatibly. Minor: an
agent is added or dropped. Patch: fixes. Each release has a `CHANGELOG.md`
section, which is also its GitHub release notes. Set the same version in
`agents/goose/plugin.json`.
