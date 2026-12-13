// @vitest-environment happy-dom
import { readFileSync } from 'node:fs'
import { afterEach, beforeEach, expect, test, vi } from 'vitest'
import { flushPromises, mount } from '@vue/test-utils'
import type { InboxCampaignRecord, InboxEditorOptions, InboxMessageView, InboxAudiencePreview } from '@gooseforum/client'
import { i18n, setLocale } from '../src/runtime/i18n'
import CampaignEditor from '../src/admin/pages/management/inbox/CampaignEditor.vue'
import { campaigns } from '../src/admin/pages/management/inbox/api'

vi.mock('../src/admin/pages/management/inbox/api', () => ({
  campaigns: {
    detail: vi.fn(), audience: vi.fn(), message: vi.fn(), create: vi.fn(), update: vi.fn(),
    prepare: vi.fn(), decide: vi.fn(), test: vi.fn(), report: vi.fn(), recipient: vi.fn(),
  },
}))
const fixture = <T>(name: string): T =>
  JSON.parse(readFileSync('../../../packages/api-contract/fixtures/inbox-' + name + '.json', 'utf8')).result

beforeEach(async () => {
  await setLocale('en')
  vi.mocked(campaigns.report).mockResolvedValue(fixture('campaign-report'))
  sessionStorage.clear()
  vi.stubGlobal('crypto', { getRandomValues: globalThis.crypto.getRandomValues.bind(globalThis.crypto) })
})
afterEach(() => {
  vi.unstubAllGlobals()
  vi.resetAllMocks()
  document.body.innerHTML = ''
})

function mountEditor(initial?: InboxCampaignRecord) {
  return mount(CampaignEditor, {
    props: { actor: 7, initial, options: fixture<InboxEditorOptions>('editor-options') },
    global: { plugins: [i18n], stubs: { Vditor: true } },
    attachTo: document.body,
  })
}

test('editor restores a saved step, invalidates old estimates, and preserves input after a write conflict', async () => {
  const record = fixture<InboxCampaignRecord>('campaign-record')
  sessionStorage.setItem('inbox.composer.7.1', '2')
  const view = mountEditor(record)
  try {
    await flushPromises()
    expect(view.get('nav [aria-current="step"]').text()).toContain('Audience')
    const click = async (text: string) => {
      const control = view.findAll('button').find(b => b.text().includes(text))
      expect(control, text).toBeDefined()
      await control!.trigger('click')
      await flushPromises()
    }
    vi.mocked(campaigns.audience).mockResolvedValue({ evaluationAt: '2026-01-01T00:00:00Z', count: 2, sample: [7, 11], excluded: { deleted: 0, bots: 1 } })
    await click('Estimate audience')
    expect(view.text()).toContain('2 matching accounts')
    await click('Add condition')
    expect(view.text()).not.toContain('2 matching accounts')
    await view.findAll('input.mail-control')[1].setValue('11')
    await click('Estimate audience')
    expect(vi.mocked(campaigns.audience).mock.lastCall![0]).toMatchObject({
      kind: 'filter', payload: { where: { all: [
        { field: 'user_id', op: 'eq', value: 7 }, { field: 'user_id', op: 'eq', value: 11 },
      ] } },
    })
    vi.mocked(campaigns.update).mockRejectedValueOnce(new Error('Revision conflict'))
    await click('Save draft')
    expect(view.get('[role="alert"]').text()).toContain('Revision conflict')
    expect((view.findAll('input.mail-control')[1].element as HTMLInputElement).value).toBe('11')
    expect(campaigns.prepare).not.toHaveBeenCalled()
    expect(campaigns.decide).not.toHaveBeenCalled()
  } finally { view.unmount() }
})

test('review refuses a stale draft instead of publishing or overwriting it', async () => {
  const record = fixture<InboxCampaignRecord>('campaign-record')
  vi.mocked(campaigns.detail).mockResolvedValue({ ...record, receipt: { ...record.receipt, revision: 8 } })
  const view = mountEditor(record)
  try {
    await flushPromises()
    await view.findAll('nav button')[6].trigger('click')
    await flushPromises()
    expect(view.get('[role="alert"]').text()).toContain('draft changed')
    expect(campaigns.update).not.toHaveBeenCalled()
    expect(campaigns.prepare).not.toHaveBeenCalled()
    expect(campaigns.decide).not.toHaveBeenCalled()
  } finally { view.unmount() }
})

test('frozen configuration can be inspected but offers no write operation', async () => {
  const record = fixture<InboxCampaignRecord>('campaign-record')
  record.receipt.status = 'running'
  vi.mocked(campaigns.detail).mockResolvedValue(record)
  vi.mocked(campaigns.message).mockResolvedValue(fixture<InboxMessageView>('message-preview'))
  vi.mocked(campaigns.audience).mockResolvedValue(fixture<InboxAudiencePreview>('audience-preview'))
  const view = mountEditor(record)
  try {
    await flushPromises()
    expect(view.find('[role="alert"]').exists()).toBe(false)
    expect(view.text()).toContain('Configuration locked')
    expect(view.text()).toContain('Message version')
    expect(view.text()).not.toContain('Save draft')
    expect(view.text()).not.toContain('Publish campaign')
    expect(campaigns.prepare).not.toHaveBeenCalled()
    expect(campaigns.decide).not.toHaveBeenCalled()
  } finally { view.unmount() }
})
