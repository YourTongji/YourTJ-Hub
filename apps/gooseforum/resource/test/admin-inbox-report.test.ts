import { describe, expect, it } from 'vitest'
import { metricRows, recipientQuery } from '../src/admin/pages/management/inbox/report'
import { readFileSync } from 'node:fs'

const sample = JSON.parse(readFileSync('../../../packages/api-contract/fixtures/inbox-campaign-report.json', 'utf8'))

describe('campaign reporting', () => {
  it('preserves server denominators and suppresses missing rates', () => {
    const metrics = sample.result.metrics
    const rows = metricRows(metrics)
    expect(rows.find(r => r.key === 'dismiss')?.metric).toEqual({ count: 4, base: 16, rate: 0.25 })
    expect(metricRows({ delivered: 1, read: { count: 0, base: 1 } }))
      .toEqual([{ key: 'read', metric: { count: 0, base: 1 } }])
    expect(metricRows({ delivered: 5, read: { count: 0, base: 5, rate: 0 } })[0].metric.rate).toBe(0)
  })
  it('only submits a single exact search criterion and rejects unsafe IDs', () => {
    expect(recipientQuery(1, 'username', ' 007 ')).toEqual({ id: 1, username: '007' })
    expect(recipientQuery(1, 'userId', ' 42 ')).toEqual({ id: 1, userId: 42 })
    for (const value of ['', '0', '-1', '1.5', '1e2', '9007199254740993']) {
      expect(recipientQuery(1, 'userId', value)).toBeUndefined()
    }
    expect(recipientQuery(1, 'username', ' '.repeat(3))).toBeUndefined()
    expect(recipientQuery(1, 'username', 'a'.repeat(65))).toBeUndefined()
  })
})
