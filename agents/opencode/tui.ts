/**
 * agent-resume for opencode 2: reports `opencode --session <id>` so herdr-core
 * can resume the open session in its terminal after a loss (reboot).
 *
 * A TUI plugin, not a server one: the server is shared by every opencode
 * window, the TUI runs in the window's own process and terminal. Does nothing
 * outside herdr-core. Needs `resume-report` on PATH.
 */

import { spawn } from "node:child_process"

const report = (sessionID: string) => {
	try {
		spawn("resume-report", ["opencode", "--session", sessionID], { stdio: "ignore" }).on("error", () => {})
	} catch {
		// Never get in the way of the session.
	}
}

export default {
	id: "agent-resume",
	setup(context: any) {
		if (!process.env.HC_TERMINAL_ID) return
		let last = ""
		// No event says the open session changed: look about once a second.
		setInterval(() => {
			const route = context.ui?.router?.current?.()
			const id = route?.type === "session" ? String(route.sessionID ?? "") : ""
			if (!id || id === last) return
			last = id
			report(id)
		}, 1_000)
	},
}
