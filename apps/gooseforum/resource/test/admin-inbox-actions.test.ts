// @vitest-environment happy-dom
import { readFileSync } from 'node:fs'
import { mount, flushPromises } from '@vue/test-utils'
import { defineComponent } from 'vue'
import { afterEach, beforeEach, expect, it, vi } from 'vitest'
import { configureAdminAccess, AdminPermission as Role } from '../src/admin/runtime/access'
import { i18n, setLocale } from '../src/runtime/i18n'
import { campaigns } from '../src/admin/pages/management/inbox/api'
import CampaignActions from '../src/admin/pages/management/inbox/CampaignActions.vue'

vi.mock('../src/admin/pages/management/inbox/api', () => ({
  campaigns: { prepare: vi.fn(), decide: vi.fn() },
}))

function fixture(name: string) {
  return JSON.parse(readFileSync('../../../packages/api-contract/fixtures/inbox-' + name + '.json', 'utf8')).result
}

function render(role: Role, rewards = false, running = false) {
  configureAdminAccess([role])
  const receipt = fixture('campaign-record').receipt
  if (running) receipt.status = 'running'
  return mount(CampaignActions, {
    props: { receipt, name: 'Demo', rewards },
    global: {
      plugins: [i18n],
      stubs: {
        AdminConfirmDialog: defineComponent({
          props: ['description'],
          emits: ['confirm', 'update:open'],
          template: '<button data-confirm @click="$emit(\'confirm\')">{{ description }}</button>',
        }),
      },
    },
  })
}

beforeEach(async () => {
  await setLocale('en')
  vi.mocked(campaigns.prepare).mockResolvedValue(fixture('campaign-confirmation'))
  vi.mocked(campaigns.decide).mockResolvedValue(fixture('campaign-report').receipt)
})
afterEach(() => {
  configureAdminAccess([])
  vi.resetAllMocks()
})

it('separates ordinary authors, publishers, reward publishers and retraction', () => {
  const editor = render(Role.PageManager)
  const manager = render(Role.SiteManager, true)
  const ordinary = render(Role.SiteManager)
  const admin = render(Role.Admin, true)
  const running = render(Role.SiteManager, false, true)
  const retract = render(Role.Admin, false, true)
  try {
    expect(editor.find('button').exists()).toBe(false)
    expect(manager.find('button').exists()).toBe(false)
    expect(ordinary.text()).toContain('Publish campaign')
    expect(admin.text()).toContain('Publish campaign')
    expect(running.text()).not.toContain('Retract mail')
    expect(retract.text()).toContain('Retract mail')
  } finally { for (const view of [editor, manager, ordinary, admin, running, retract]) view.unmount() }
})

it('uses the server review once and invalidates it on a changed revision', async () => {
  const view = render(Role.Admin, true)
  try {
    await view.get('button').trigger('click')
    await flushPromises()
    expect(view.get('[data-confirm]').text()).toContain('34 badges')
    expect(campaigns.decide).not.toHaveBeenCalled()
    await view.setProps({ receipt: { ...view.props('receipt'), revision: 2 } })
    expect(view.find('[data-confirm]').exists()).toBe(false)
    await view.get('button').trigger('click')
    await flushPromises()
    await view.get('[data-confirm]').trigger('click')
    await flushPromises()
    expect(campaigns.decide).toHaveBeenCalledWith('publish', { token: 'b'.repeat(64), revision: 2, confirmHash: 'a'.repeat(64), id: 1 })
    expect(view.emitted('changed')).toHaveLength(1)
    expect(view.find('[data-confirm]').exists()).toBe(false)
  } finally { view.unmount() }
})

it('does not submit an expired or denied review', async () => {
  const view = render(Role.SiteManager)
  try {
    vi.mocked(campaigns.prepare).mockRejectedValueOnce(new Error('Denied'))
    await view.get('button').trigger('click')
    await flushPromises()
    expect(view.get('[role="alert"]').text()).toBe('Denied')
    vi.mocked(campaigns.prepare).mockResolvedValueOnce({ ...fixture('campaign-confirmation'), expiresAt: '2020-01-01T00:00:00Z' })
    await view.get('button').trigger('click')
    await flushPromises()
    await view.get('[data-confirm]').trigger('click')
    await flushPromises()
    expect(view.get('[role="alert"]').text()).toContain('expired')
    expect(campaigns.decide).not.toHaveBeenCalled()
  } finally { view.unmount() }
})
