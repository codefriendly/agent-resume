#!/bin/sh
# tests/run.sh [HC_BIN]
#
# Without HC_BIN: the OSC 7577 report and each hook's input parsing (dry runs).
# With HC_BIN (a herdr-core build with OSC 7577 resume): end to end, in an
# isolated core (own HC_SESSION and XDG dirs under /var/tmp, removed after).
# A fake agent's hook process, without a terminal like a real hook, reports,
# and core keeps the command. A nested agent without a terminal reports
# nothing; the agent's own helper process (amp's plugin host) does. Never
# touches the machine's own core.
set -u
REPO=$(cd "$(dirname "$0")/.." && pwd)
export PATH="$REPO/bin:$PATH"
# This shell may itself run in herdr-core: never use its token or terminal.
unset OSC7577_TOKEN
TOKEN=test-token
fail=0
check() { # description, expected, actual
	if [ "$2" = "$3" ]; then echo "ok: $1"; else echo "FAIL: $1"; echo "  want: $2"; echo "  got:  $3"; fail=1; fi
}
sha() { if command -v sha256sum >/dev/null; then sha256sum; else shasum -a 256; fi | cut -d' ' -f1; }
# A report checked as herdr-core would (frame, mac from $TOKEN, time within
# 5 s) and shown as `pid=PID argv=ARG|ARG|...`; or what is wrong with it.
show() { # file
	r=$(cat "$1")
	[ -n "$r" ] || return 0
	esc=$(printf '\033')
	case $r in "$esc]7577;"*"$esc\\") ;; *) echo "bad frame: $r"; return ;; esac
	r=${r#"$esc]7577;"}
	r=${r%"$esc\\"}
	body=${r%:mac=*}
	[ "${r##*:mac=}" = "$(printf '%s:%s' "$body" "$TOKEN" | sha)" ] || { echo "bad mac: $r"; return; }
	t=${body#*:time=}
	t=${t%%:*}
	d=$(($(date +%s) - t))
	[ $d -ge 0 ] && [ $d -le 5 ] || { echo "bad time: $r"; return; }
	pid=${body#pid=}
	pid=${pid%%:*}
	argv=$(printf '%s\n' "${body#*:argv=}" | tr ',' '\n' | while IFS= read -r a; do
		printf '%s' "$a" | base64 -d
		printf '|'
	done)
	echo "pid=$pid argv=${argv%|}"
}
dry() { # what resume-report would send, for agent 4242
	out=$(mktemp)
	OSC7577_TOKEN=$TOKEN RESUME_REPORT_PID=4242 RESUME_REPORT_DRY=$out "$@"
	show "$out"
	rm -f "$out"
}
hook() { # agent, stdin JSON: the argv it reports (its own stdout, like agy's `{}`, is dropped)
	out=$(mktemp)
	printf '%s\n' "$2" | OSC7577_TOKEN=$TOKEN RESUME_REPORT_PID=4242 RESUME_REPORT_DRY=$out "$REPO/agents/$1/hook" >/dev/null
	show "$out" | sed 's/^pid=[0-9]* //'
	rm -f "$out"
}

check "plain arguments" 'pid=4242 argv=claude|--resume|abc-1' "$(dry resume-report claude --resume abc-1)"
check "spaces, commas and percent survive" 'pid=4242 argv=agent|--session|/a b/x,y%.jsonl' \
	"$(dry resume-report agent --session '/a b/x,y%.jsonl')"
check "each argument is padded base64" 'argv=YWdlbnQ=,LS1zZXNzaW9u,L2EgYi94LHklLmpzb25s:' \
	"$(out=$(mktemp); OSC7577_TOKEN=$TOKEN RESUME_REPORT_PID=1 RESUME_REPORT_DRY=$out resume-report agent --session '/a b/x,y%.jsonl'; grep -o 'argv=[^:]*:' "$out"; rm -f "$out")"
check "an empty argument stays one" 'pid=4242 argv=x||y' "$(dry resume-report x '' y)"
check "a trailing empty argument stays one" 'pid=4242 argv=x|' "$(dry resume-report x '')"
check "UTF-8 survives" 'pid=4242 argv=x|é' "$(dry resume-report x 'é')"
check "no command, nothing" '' "$(dry resume-report)"
check "without OSC7577_TOKEN, nothing" '' \
	"$(out=$(mktemp); RESUME_REPORT_PID=1 RESUME_REPORT_DRY=$out resume-report x; cat "$out"; rm -f "$out")"
check "no agent among the ancestors, nothing" '' \
	"$(out=$(mktemp); OSC7577_TOKEN=$TOKEN RESUME_REPORT_DRY=$out resume-report no-such-agent; cat "$out"; rm -f "$out")"
check "claude hook" 'argv=claude|--resume|7f3a-11' \
	"$(hook claude '{"session_id":"7f3a-11","transcript_path":"'"$REPO"'/README.md","hook_event_name":"Stop"}')"
check "claude hook, no transcript yet: a fresh claude" 'argv=claude' \
	"$(hook claude '{"session_id":"7f3a-11","transcript_path":"/nonexistent/7f3a-11.jsonl","hook_event_name":"SessionStart"}')"
check "goose hook" 'argv=goose|session|--resume|--session-id|20261103_1' \
	"$(hook goose '{"event":"SessionStart","session_id":"20261103_1","matcher_context":null}')"
check "grok hook" 'argv=grok|--resume|01a1a3c4-b84e' \
	"$(hook grok '{"hookEventName":"session_start","sessionId":"01a1a3c4-b84e","session_id":"01a1a3c4-b84e","source":"new"}')"
check "agy hook" 'argv=agy|--conversation|6b296ac6-cef0' \
	"$(hook agy '{"conversationId":"6b296ac6-cef0","workspacePaths":["/w"],"modelName":"auto"}')"
check "agy hook, a subagent: the root conversation" 'argv=agy|--conversation|root-1' \
	"$(hook agy '{"conversationId":"child-2","rootConversationId":"root-1"}')"
check "agy hook answers {}" '{}' \
	"$(printf '%s\n' '{"conversationId":"6b296ac6-cef0"}' | OSC7577_TOKEN=$TOKEN RESUME_REPORT_PID=4242 RESUME_REPORT_DRY=/dev/null "$REPO/agents/agy/hook")"
check "qwen hook" 'argv=qwen|--resume|e9219fd6-ef69' \
	"$(hook qwen '{"session_id":"e9219fd6-ef69","transcript_path":"'"$REPO"'/README.md","hook_event_name":"Stop"}')"
check "qwen hook, no transcript yet: a fresh qwen" 'argv=qwen' \
	"$(hook qwen '{"session_id":"e9219fd6-ef69","transcript_path":"/nonexistent/e9219fd6-ef69.jsonl","hook_event_name":"SessionStart"}')"
check "a hook without a session id, nothing" '' "$(hook claude '{"hook_event_name":"Stop"}')"
check "outside herdr-core, nothing" '' "$(env -u HC_TERMINAL_ID -u RESUME_REPORT_DRY resume-report claude --resume x 2>&1)"

# The amp plugin, with a fake amp (needs a node that runs TypeScript).
if node -e 'process.exit(process.features.typescript ? 0 : 1)' 2>/dev/null; then
	check "amp plugin: a background thread's end is not reported" 'T-a T-a T-c' \
		"$(HC_TERMINAL_ID=t PLUGIN="$REPO/agents/amp/agent-resume.ts" node --input-type=module -e '
			const plugin = (await import(process.env.PLUGIN)).default
			const on = {}, seen = [], amp = { activeThread: { current: { id: "T-a" } }, on: (e, f) => { on[e] = f } }
			const ctx = { $: async (_, id) => { seen.push(id) } }
			plugin(amp)
			await on["session.start"]({ thread: { id: "T-a" } }, ctx)
			await on["agent.end"]({ thread: { id: "T-b" } }, ctx)
			await on["agent.end"]({ thread: { id: "T-a" } }, ctx)
			amp.activeThread.current = null
			await on["agent.end"]({ thread: { id: "T-c" } }, ctx)
			console.log(seen.join(" "))' 2>/dev/null)"
else
	echo "(amp plugin skipped: no node that runs TypeScript)"
fi

# The installer, in a scratch home.
H=$(mktemp -d)
inst() { env -i PATH=/usr/bin:/bin HOME="$H" "$REPO/install" "$@" 2>/dev/null; }
check "install with no agent lists them and fails" 'claude 2' \
	"$(inst | grep -ow claude | head -n 1) $(inst >/dev/null; echo $?)"
mkdir -p "$H/.claude"
printf '%s\n' '{"theme":"dark","hooks":{"Stop":[{"hooks":[{"type":"command","command":"mine"}]}]}}' >"$H/.claude/settings.json"
before=$(jq -cS . "$H/.claude/settings.json")
inst claude >/dev/null
inst claude >/dev/null
check "install keeps your settings and adds its hook once" 'dark mine 1 1' \
	"$(jq -r --arg c "$H/.claude/hooks/agent-resume" '[.theme, .hooks.Stop[0].hooks[0].command,
		([.hooks.Stop[].hooks[] | select(.command == $c)] | length),
		([.hooks.SessionStart[].hooks[] | select(.command == $c)] | length)] | join(" ")' "$H/.claude/settings.json")"
check "install copies the hook" 'yes' "$([ -x "$H/.claude/hooks/agent-resume" ] && [ -x "$H/.local/bin/resume-report" ] && echo yes)"
inst --remove claude >/dev/null
check "--remove gives your settings back" "$before" "$(jq -cS . "$H/.claude/settings.json")"
check "--remove deletes the hook" 'gone' "$([ -e "$H/.claude/hooks/agent-resume" ] || echo gone)"
env -i PATH=/usr/bin:/bin HOME="$H" QWEN_HOME="$H/q" "$REPO/install" qwen >/dev/null 2>&1
check "qwen installs into QWEN_HOME" "$H/q/hooks/agent-resume" \
	"$([ -x "$H/q/hooks/agent-resume" ] && [ ! -e "$H/.qwen" ] && jq -r '.hooks.Stop[0].hooks[0].command' "$H/q/settings.json")"
printf '%s\n' '{"plugins":["theirs"]}' >"$H/real-cli.json"
mkdir -p "$H/.config/opencode" && ln -s "$H/real-cli.json" "$H/.config/opencode/cli.json"
inst opencode >/dev/null
check "a linked settings file is left alone" '{"plugins":["theirs"]}' "$(jq -c . "$H/real-cli.json")"
check "--dry-run changes nothing" 'nothing' \
	"$(inst --dry-run grok >/dev/null; [ -e "$H/.grok" ] || echo nothing)"
rm -rf "$H"

BIN=${1:-}
if [ -z "$BIN" ]; then
	echo "(end to end skipped: pass a herdr-core binary)"
	exit $fail
fi

ROOT=$(mktemp -d /var/tmp/agent-resume-test.XXXXXX)
mkdir -p "$ROOT/bin" "$ROOT/run" "$ROOT/state" "$ROOT/config"
chmod 700 "$ROOT/run"
ln -s "$BIN" "$ROOT/bin/hc"
cp "$(command -v bash)" "$ROOT/bin/fakeagent"
hc() {
	env -i PATH="$ROOT/bin:$REPO/bin:/usr/bin:/bin" HOME="$ROOT" HC_SESSION=agent-resume-test HC_FOREGROUND_MS=50 \
		XDG_RUNTIME_DIR="$ROOT/run" XDG_STATE_HOME="$ROOT/state" XDG_CONFIG_HOME="$ROOT/config" \
		hc --json "$@"
}
cleanup() {
	set +e
	hc server stop >/dev/null 2>&1
	pkill -9 -f "$ROOT" 2>/dev/null
	rm -rf "$ROOT"
}
trap cleanup EXIT
# What core would resume: the agents' recorded argv (its private state, read
# for the test only).
resume() {
	jq -c '[.. | objects | select(has("words")) | .words[] | .record.argv // empty] | last // empty' \
		"$ROOT/state/herdr-core/agent-resume-test/terminals.json" 2>/dev/null
}
wait_for() { # tenths of a second, command...
	n=$1; shift
	while ! "$@" >/dev/null 2>&1; do
		n=$((n - 1)); [ $n -le 0 ] && return 1
		sleep 0.1
	done
}
changes() { # from: wait until resume() is no longer FROM
	n=50; while [ "$(resume)" = "$1" ] && [ $n -gt 0 ]; do sleep 0.1; n=$((n - 1)); done
}

# What core starts after the loss: it says so, then waits.
printf '%s\n' '#!/bin/sh' 'echo "RESUMED: $*"' 'exec sleep 100' >"$ROOT/bin/resumed"
chmod +x "$ROOT/bin/resumed"
# The agent: in front of its terminal; its "hooks" run detached from any terminal (setsid).
cat >"$ROOT/agent.sh" <<EOF
while [ ! -e "$ROOT/go" ]; do sleep 0.05; done
setsid resume-report fakeagent --session 'one two' </dev/null
while [ ! -e "$ROOT/nested" ]; do sleep 0.05; done
setsid sh -c 'fakeagent -c "resume-report fakeagent --session nested; true"; true' </dev/null
while [ ! -e "$ROOT/helper" ]; do sleep 0.05; done
setsid fakeagent -c "resume-report fakeagent --session helper; true" </dev/null
while [ ! -e "$ROOT/wrongtoken" ]; do sleep 0.05; done
OSC7577_TOKEN=wrong setsid resume-report fakeagent --session wrongtoken </dev/null
while [ ! -e "$ROOT/bypid" ]; do sleep 0.05; done
RESUME_REPORT_PID=\$\$ setsid resume-report "$ROOT/bin/resumed" --session bypid </dev/null
exec sleep 100
EOF
T=$(hc run --bg --keep fakeagent "$ROOT/agent.sh" | jq -r .address)
wait_for 100 sh -c "[ \"\$($(command -v env) -i PATH=$ROOT/bin:/usr/bin:/bin HOME=$ROOT HC_SESSION=agent-resume-test XDG_RUNTIME_DIR=$ROOT/run XDG_STATE_HOME=$ROOT/state XDG_CONFIG_HOME=$ROOT/config hc --json get $T | jq -r .foreground.name)\" = fakeagent ]" ||
	{ echo "FAIL: the fake agent never came in front"; exit 1; }
touch "$ROOT/go"
changes ''
check "end to end: a hook without a terminal reaches its agent's terminal" '["fakeagent","--session","one two"]' "$(resume)"
touch "$ROOT/nested"
sleep 1
check "end to end: a nested agent (under a shell) without a terminal reports nothing" '["fakeagent","--session","one two"]' "$(resume)"
touch "$ROOT/helper"
changes '["fakeagent","--session","one two"]'
check "end to end: the agent's own helper (same name, no terminal) reaches it" '["fakeagent","--session","helper"]' "$(resume)"
touch "$ROOT/wrongtoken"
sleep 1
check "end to end: a wrong token is ignored" '["fakeagent","--session","helper"]' "$(resume)"
touch "$ROOT/bypid"
changes '["fakeagent","--session","helper"]'
check "end to end: RESUME_REPORT_PID names the agent, whatever its process is called" \
	"[\"$ROOT/bin/resumed\",\"--session\",\"bypid\"]" "$(resume)"
# The loss: kill this core's holder; the kept terminal comes back resumed.
holder=$(pgrep -f "herdr-core hold --socket $ROOT/run/")
[ -n "$holder" ] && kill -9 $holder
wait_for 100 sh -c "$(command -v env) -i PATH=$ROOT/bin:/usr/bin:/bin HOME=$ROOT HC_SESSION=agent-resume-test XDG_RUNTIME_DIR=$ROOT/run XDG_STATE_HOME=$ROOT/state XDG_CONFIG_HOME=$ROOT/config hc --json read $T | grep -q RESUMED"
check "end to end: after the loss, core resumes the reported command" 'RESUMED: --session bypid' \
	"$(hc read "$T" | jq -r .text | grep RESUMED)"
exit $fail
