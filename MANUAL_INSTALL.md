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

## amp

```sh
mkdir -p ~/.config/amp/plugins && cp agents/amp/agent-resume.ts ~/.config/amp/plugins/
```

Then run `thread: reload configuration` in a running amp.

## opencode 2

This only works before opencode 2.4.6. Later versions hide the token from
plugins: see the [README](README.md#notes).

```sh
mkdir -p ~/.config/opencode/plugins && rm -rf ~/.config/opencode/plugins/agent-resume
cp -R agents/opencode ~/.config/opencode/plugins/agent-resume
rm ~/.config/opencode/plugins/agent-resume/install
```

`~/.config/opencode/cli.json`:

```json
{ "plugins": ["/home/you/.config/opencode/plugins/agent-resume"] }
```

## goose

```sh
mkdir -p ~/.agents/plugins && rm -rf ~/.agents/plugins/agent-resume
cp -R agents/goose ~/.agents/plugins/agent-resume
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

`~/.gemini/config/hooks.json`:

```json
{
  "agent-resume": {
    "SessionStart": [{ "command": "/home/you/.gemini/antigravity-cli/hooks/agent-resume" }],
    "Stop": [{ "command": "/home/you/.gemini/antigravity-cli/hooks/agent-resume" }]
  }
}
```

## Qwen Code

If you set `QWEN_HOME`, use that folder instead of `~/.qwen`.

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
settings file. `./install --remove <agent>` does both.
