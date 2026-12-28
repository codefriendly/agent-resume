# Changelog

## 1.1.0 (2026-12-27)

Checked against each agent's latest stable release as of 2026-12-27.

### Upgrading

- **Codex:** remove the old hook, which does nothing on Codex 0.176.0 and
  later. Run `./install --remove codex` from a 1.0.0 checkout before you
  update. Or by hand: delete `~/.codex/hooks/agent-resume` and its two entries
  in `~/.codex/hooks.json`. Resuming no longer needs
  `daemon_auto_start = false` in `~/.codex/config.toml`. Delete that line to
  get the shared daemon and `codex agents` view back, unless other hooks of
  yours need it off.
- **Codex before 0.176.0** is no longer supported: update Codex, or stay on
  1.0.0.
- **amp and agy:** run `./install amp` and `./install agy` again to get the
  fixes.

### Removed

- The Codex hook. Codex reports OSC 7577 itself since 0.176.0.

### Fixed

- agy: a subagent no longer replaces its parent's conversation.
- amp: a thread that finishes in the background no longer replaces the one on
  screen.
- Qwen Code: the installer uses `QWEN_HOME` when it is set.
- Manual install: repeating the opencode or goose steps updates the plugin
  instead of nesting a second copy inside it.

### Known issues

- opencode 2.4.6 and later removes the token before plugins run, so opencode
  windows don't resume. The installer now says so. Native reporting is
  proposed in [#66586](https://github.com/anomalyco/opencode/pull/66586).
- agy: a `/btw` side question may replace the main conversation until its next
  turn ends. The hook can't tell the two apart.
- Grok 2.x and agy's shared server are untested.

## 1.0.0 (2026-12-02)

First version: Claude Code, Codex, amp, opencode 2, goose, Grok, Antigravity
CLI and Qwen Code.
