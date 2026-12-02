# Installing by hand

These are the steps `./install` takes, for when you'd rather not use it: no
`jq`, a dotfile manager owns your settings, or you want to see every change.
`./install --dry-run <agent>` prints the same steps with your real paths.

Copy the files out of the repo. Nothing should point into the checkout, so
you can move or delete it afterwards. To update, copy them again.

In the settings below, `/home/you` stands for your home directory
(`/Users/you` on macOS). Write it out in full: not every agent expands `~`
or `$HOME` in a hook command.

Merge each snippet into the settings file you already have. Don't replace
the file.

## resume-report

Every agent needs it on `PATH`:

```sh
install -m 755 bin/resume-report ~/.local/bin/
```

## Claude Code

```sh
mkdir -p ~/.claude/hooks && install -m 755 agents/claude/hook ~/.claude/hooks/agent-resume
```

`~/.claude/settings.json`:

```json
{
  "hooks": {
    "SessionStart": [{ "hooks": [{ "type": "command", "command": "/home/you/.claude/hooks/agent-resume" }] }],
    "Stop": [{ "hooks": [{ "type": "command", "command": "/home/you/.claude/hooks/agent-resume" }] }]
  }
}
```

## Codex

```sh
mkdir -p ~/.codex/hooks && install -m 755 agents/codex/hook ~/.codex/hooks/agent-resume
```

`~/.codex/hooks.json`:

```json
{
  "hooks": {
    "SessionStart": [{ "hooks": [{ "type": "command", "command": "/home/you/.codex/hooks/agent-resume" }] }],
    "UserPromptSubmit": [{ "hooks": [{ "type": "command", "command": "/home/you/.codex/hooks/agent-resume" }] }]
  }
}
```

`~/.codex/config.toml`:

```toml
[features]
daemon_auto_start = false
```

> **Warning:** this turns off Codex's "← for agents" view (`codex agents`).
> Without it, every Codex window reports into the first window's terminal.
> A daemon that is already running (`codex agents` starts one) is still
> joined. See [Codex in the README](README.md#codex).

Codex asks you to trust the new hooks the next time it starts.

## amp

```sh
mkdir -p ~/.config/amp/plugins && cp agents/amp/agent-resume.ts ~/.config/amp/plugins/
```

Then run `plugins: reload` in a running amp.

## opencode 2

```sh
mkdir -p ~/.config/opencode/plugins && cp -R agents/opencode ~/.config/opencode/plugins/agent-resume
rm ~/.config/opencode/plugins/agent-resume/install
```

`~/.config/opencode/cli.json`:

```json
{ "plugins": ["/home/you/.config/opencode/plugins/agent-resume"] }
```

## goose

```sh
mkdir -p ~/.agents/plugins && cp -R agents/goose ~/.agents/plugins/agent-resume
rm ~/.agents/plugins/agent-resume/install
```

goose finds the plugin on its next start.

## Grok

```sh
mkdir -p ~/.grok/hooks && install -m 755 agents/grok/hook ~/.grok/hooks/agent-resume
```

`~/.grok/hooks/agent-resume.json`, a file of its own:

```json
{
  "hooks": {
    "SessionStart": [{ "hooks": [{ "type": "command", "command": "/home/you/.grok/hooks/agent-resume" }] }],
    "Stop": [{ "hooks": [{ "type": "command", "command": "/home/you/.grok/hooks/agent-resume" }] }]
  }
}
```

## Antigravity CLI (agy)

```sh
mkdir -p ~/.gemini/antigravity-cli/hooks && install -m 755 agents/agy/hook ~/.gemini/antigravity-cli/hooks/agent-resume
```

`~/.gemini/config/hooks.json` (agy moves `~/.gemini/antigravity-cli/hooks.json`
there and links it back):

```json
{
  "agent-resume": {
    "SessionStart": [{ "command": "/home/you/.gemini/antigravity-cli/hooks/agent-resume" }],
    "Stop": [{ "command": "/home/you/.gemini/antigravity-cli/hooks/agent-resume" }]
  }
}
```

## Qwen Code

```sh
mkdir -p ~/.qwen/hooks && install -m 755 agents/qwen/hook ~/.qwen/hooks/agent-resume
```

`~/.qwen/settings.json`:

```json
{
  "hooks": {
    "SessionStart": [{ "hooks": [{ "type": "command", "command": "/home/you/.qwen/hooks/agent-resume" }] }],
    "Stop": [{ "hooks": [{ "type": "command", "command": "/home/you/.qwen/hooks/agent-resume" }] }]
  }
}
```

## Removing

Delete the copied file or folder, and take the snippet back out of the
settings file. `./install --remove <agent>` does both. It leaves Codex's
`daemon_auto_start = false`: delete that line yourself to get the shared
daemon back.
