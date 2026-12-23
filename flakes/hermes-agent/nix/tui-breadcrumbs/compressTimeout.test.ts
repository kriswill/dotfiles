import { expect, test, spyOn } from 'bun:test'
import { JsonRpcRequestChannel } from './json-rpc-channel.js'

test('only default compression waits get the CLI budget', async () => {
  const channel = new JsonRpcRequestChannel({ requestTimeoutMs: 120000, replySurface: 'tui' })
  let id: string
  channel.attach({ send: text => { id = JSON.parse(text).id } })
  const timer = spyOn(globalThis, 'setTimeout')
  try {
    for (const [operation, override, expected] of [
      ['rename', undefined, 120000], ['compress', 5000, 5000], ['compress', undefined, 660000]
    ] as const) {
      const pending = channel.request('session.mutate', { operation }, override)
      const duration = timer.mock.calls.at(-1)?.[1]
      channel.handleFrame(JSON.stringify({ id: id!, result: {} }))
      await pending
      expect(duration).toBe(expected)
    }
  } finally {
    timer.mockRestore()
  }
})
