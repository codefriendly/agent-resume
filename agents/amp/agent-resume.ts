/**
 * agent-resume for amp: reports `amp threads continue <thread>` so herdr-core
 * can resume this thread in its terminal after a loss (reboot). Does nothing
 * outside herdr-core. Needs `resume-report` on PATH.
 */

import type { PluginAPI } from '@ampcode/plugin'

export const description = 'Lets herdr-core resume this thread in its terminal after a reboot'

export default function (amp: PluginAPI) {
	if (!process.env.HC_TERMINAL_ID) return
	const report = async (thread: string, ctx: { $: PluginAPI['$'] }) => {
		try {
			await ctx.$`resume-report amp threads continue ${thread}`
		} catch {
			// Never get in the way of the thread.
		}
	}
	// When a thread starts or is opened, and after each turn. A newer report
	// from the same amp replaces the older one.
	amp.on('session.start', async (event, ctx) => report(event.thread.id, ctx))
	amp.on('agent.end', async (event, ctx) => {
		// A thread finishing in the background must not replace the one on screen.
		const active = amp.activeThread?.current
		if (!active || active.id === event.thread.id) await report(event.thread.id, ctx)
	})
}
