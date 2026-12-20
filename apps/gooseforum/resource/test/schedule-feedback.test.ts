// @vitest-environment happy-dom
import { afterEach, beforeEach, expect, test, vi } from 'vitest'
import { flushPromises, shallowMount } from '@vue/test-utils'
import SchedulePage from '../src/site/pages/SchedulePage.vue'
import { i18n, setLocale } from '../src/runtime/i18n'
import { hydrateFlashMessages, useFlashMessages } from '../src/runtime/flash-message'
import { scheduleSync } from '../src/site/composables/useScheduleSync'
import { syncPkCourseInfo } from '../src/runtime/pk-api'
import type { LayoutPayload } from '@gooseforum/client'
vi.mock('../src/runtime/pk-api', () => ({ getPkLatestUpdate: async () => ({}), syncPkCourseInfo: vi.fn() }))
vi.mock('../src/site/composables/useScheduleSync', async original => ({ ...await original<typeof import('../src/site/composables/useScheduleSync')>(), startScheduleSync: vi.fn(), stopScheduleSync: vi.fn() }))
beforeEach(async () => {
 await setLocale('zh')
 // Hydration is once per document, so clear the test queue explicitly on every case.
 sessionStorage.removeItem('goose:flash-messages')
 hydrateFlashMessages()
})
afterEach(() => { vi.restoreAllMocks(); const flash = useFlashMessages(); flash.messages.value.forEach(item => flash.dismiss(item.id)); sessionStorage.clear() })
test.each([false, true])('saving gives immediate feedback on the current document (success=%s)', async success => {
 vi.spyOn(scheduleSync, 'needsOwnerConfirmation').mockReturnValue(false)
 vi.spyOn(scheduleSync, 'saveNow').mockResolvedValue(success)
 vi.spyOn(scheduleSync, 'syncOnPageEnter').mockResolvedValue('merged')
 const wrapper = shallowMount(SchedulePage, { props: { layout: { viewer: { id:42, isAuthenticated:true } } as LayoutPayload, props: {} }, global: { plugins:[i18n], stubs: { PageHeader: { template:'<div><slot name="actions" /></div>' } } } })
 try {
  await flushPromises()
  await wrapper.get('[data-testid="schedule-cloud-sync"]').trigger('click')
  await flushPromises()
  expect(scheduleSync.saveNow).toHaveBeenCalledTimes(1)
  expect(syncPkCourseInfo).not.toHaveBeenCalled()
  const message = useFlashMessages().messages.value.at(-1)
  expect(message?.type).toBe(success ? 'success':'error')
  expect(message?.message).toBe(i18n.global.t(success ? 'schedule.syncSaved' : 'schedule.syncFailed'))
  expect(sessionStorage.getItem('goose:flash-messages')).toBeNull()
 } finally { wrapper.unmount() }
})

test('更新课程不会主动同步个人方案，空列表不会误报更新成功', async () => {
 const reconcile = vi.spyOn(scheduleSync, 'syncOnPageEnter').mockResolvedValue('merged')
 const save = vi.spyOn(scheduleSync, 'saveNow')
 const wrapper = shallowMount(SchedulePage, { props: { layout: { viewer: { id:42, isAuthenticated:true } } as LayoutPayload, props: {} }, global: { plugins:[i18n], stubs: { PageHeader: { template:'<div><slot name="actions" /></div>' } } } })
 try {
  await flushPromises()
  reconcile.mockClear()
  await wrapper.get('button.gf-button-outline').trigger('click')
  await flushPromises()
  expect(reconcile).not.toHaveBeenCalled()
  expect(save).not.toHaveBeenCalled()
  expect(syncPkCourseInfo).not.toHaveBeenCalled()
  expect(useFlashMessages().messages.value.at(-1)?.type).toBe('info')
 } finally { wrapper.unmount() }
})

test('guest save immediately explains login without attempting a cloud write', async () => {
 const save = vi.spyOn(scheduleSync, 'saveNow')
 const wrapper = shallowMount(SchedulePage, { props: { layout: {} as LayoutPayload, props: {} }, global: { plugins:[i18n], stubs: { PageHeader: { template:'<div><slot name="actions" /></div>' } } } })
 try {
  await wrapper.get('[data-testid="schedule-cloud-sync"]').trigger('click')
  expect(useFlashMessages().messages.value.at(-1)?.type).toBe('warning')
  expect(save).not.toHaveBeenCalled()
  expect(sessionStorage.getItem('goose:flash-messages')).toBeNull()
 } finally { wrapper.unmount() }
})

test('未归属的本地方案：同步按钮带用户去同步面板的确认卡片，不弹原生确认框也不上传', async () => {
 vi.spyOn(scheduleSync, 'needsOwnerConfirmation').mockReturnValue(true)
 vi.spyOn(scheduleSync, 'syncOnPageEnter').mockResolvedValue('idle')
 const save = vi.spyOn(scheduleSync, 'saveNow')
 const confirm = vi.fn()
 vi.stubGlobal('confirm', confirm)
 const adopt = document.createElement('button')
 adopt.id = 'schedule-adopt-plans'
 adopt.scrollIntoView = vi.fn()
 document.body.append(adopt)
 const wrapper = shallowMount(SchedulePage, { props: { layout: { viewer: { id:42, isAuthenticated:true } } as LayoutPayload, props: {} }, global: { plugins:[i18n], stubs: { PageHeader: { template:'<div><slot name="actions" /></div>' } } } })
 try {
  await flushPromises()
  await wrapper.get('[data-testid="schedule-cloud-sync"]').trigger('click')
  await flushPromises()
  expect(confirm).not.toHaveBeenCalled()
  expect(save).not.toHaveBeenCalled()
  expect(adopt.scrollIntoView).toHaveBeenCalled()
  expect(document.activeElement).toBe(adopt)
 } finally { wrapper.unmount(); adopt.remove(); vi.unstubAllGlobals() }
})
