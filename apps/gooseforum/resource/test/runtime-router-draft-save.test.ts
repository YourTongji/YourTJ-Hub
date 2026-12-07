// @vitest-environment happy-dom
import { afterEach, expect, it, vi } from 'vitest'
import { computed, createApp, defineComponent, h } from 'vue'
import type { PagePayload } from '@gooseforum/client'
import { installNavigation } from '../src/runtime/router'
import { StaleFeedAccountError } from '../src/runtime/feed-telemetry'
import { useUnsavedDraftGuard } from '../src/site/composables/useUnsavedDraftGuard'

const fetchPagePayload = vi.hoisted(() => vi.fn())
vi.mock('@gooseforum/client', () => ({
  createGooseClient: () => ({ pages: { fetch: fetchPagePayload } }),
}))
vi.mock('../src/runtime/page-registry', () => ({ resolvePageComponent: vi.fn(async () => ({})) }))

let app: ReturnType<typeof createApp> | undefined

function payload(url: string, drafts: string[]) {
  return { component: 'drafts.index', url, props: { drafts: [...drafts] } } as unknown as PagePayload
}

async function setup() {
  const drafts: string[] = []
  const hasUnsavedChanges = vi.fn(() => true)
  const currentSnapshot = vi.fn(() => 'draft from editor')
  const commits: PagePayload[] = []
  const saveDraft = vi.fn(async () => {
    drafts.push('draft from editor')
    hasUnsavedChanges.mockReturnValue(false)
    return true
  })
  fetchPagePayload.mockImplementation(async (url: URL) => payload(url.pathname + url.search, drafts))
  let guard!: ReturnType<typeof useUnsavedDraftGuard>
  const editor = defineComponent({ setup() {
    guard = useUnsavedDraftGuard({
      hasUnsavedChanges,
      currentSnapshot,
      canSaveDraft: computed(() => true),
      saveDraftBeforeLeave: saveDraft,
    })
    return () => h('div')
  } })
  window.history.replaceState({}, '', '/publish')
  const router = installNavigation(
    { payload: payload('/publish', []), component: editor },
    editor,
    (next) => commits.push(next.payload),
  )
  app = createApp(editor)
  app.use(router)
  await router.isReady()
  app.mount(document.createElement('div'))
  commits.length = 0
  return { router, guard, saveDraft, commits, hasUnsavedChanges, currentSnapshot }
}

afterEach(() => {
  app?.unmount()
  app = undefined
  fetchPagePayload.mockReset()
})

it('reads the next page only after the draft save and commits the fresh list at the requested URL', async () => {
  const { router, guard, saveDraft, commits } = await setup()
  const leave = router.push('/drafts?tab=latest')
  await vi.waitFor(() => expect(guard.leavePromptOpen.value).toBe(true))
  await guard.saveDraftAndLeave()
  await leave

  expect(saveDraft).toHaveBeenCalledOnce()
  expect(fetchPagePayload).toHaveBeenCalledOnce()
  expect(router.currentRoute.value.fullPath).toBe('/drafts?tab=latest')
  expect(commits).toEqual([payload('/drafts?tab=latest', ['draft from editor'])])
})

it('retains the editor on a failed save or cancel and does not request the blocked page', async () => {
  const { router, guard, saveDraft, commits } = await setup()
  saveDraft.mockResolvedValueOnce(false)
  const leave = router.push('/drafts')
  await vi.waitFor(() => expect(guard.leavePromptOpen.value).toBe(true))
  await guard.saveDraftAndLeave()
  expect(guard.leavePromptOpen.value).toBe(true)
  guard.closeLeavePrompt()
  await leave

  expect(router.currentRoute.value.fullPath).toBe('/publish')
  expect(commits).toEqual([])
  expect(fetchPagePayload).not.toHaveBeenCalled()
})

it('can discard the edit and request its destination without storing any draft', async () => {
  const { router, guard, saveDraft, commits } = await setup()
  const leave = router.push('/drafts')
  await vi.waitFor(() => expect(guard.leavePromptOpen.value).toBe(true))
  guard.discardAndLeave()
  await leave

  expect(saveDraft).not.toHaveBeenCalled()
  expect(fetchPagePayload).toHaveBeenCalledOnce()
  expect(commits).toEqual([payload('/drafts', [])])
})

it('shares one prompt and one write across competing navigation and save attempts', async () => {
  const { router, guard, saveDraft, commits, hasUnsavedChanges } = await setup()
  const older = router.push('/drafts?tab=old')
  await vi.waitFor(() => expect(guard.leavePromptOpen.value).toBe(true))
  const latest = router.push('/drafts?tab=latest')
  await vi.waitFor(() => expect(hasUnsavedChanges).toHaveBeenCalledTimes(2))
  let releaseSave!: () => void
  const finishSave = new Promise<void>((resolve) => { releaseSave = resolve })
  saveDraft.mockImplementation(async () => {
    await finishSave
    hasUnsavedChanges.mockReturnValue(false)
    return true
  })
  const save = guard.saveDraftAndLeave()
  await guard.saveDraftAndLeave()
  releaseSave()
  await Promise.all([save, older, latest])

  expect(saveDraft).toHaveBeenCalledOnce()
  expect(fetchPagePayload).toHaveBeenCalledOnce()
  expect(router.currentRoute.value.fullPath).toBe('/drafts?tab=latest')
  expect(commits.map((page) => page.url)).toEqual(['/drafts?tab=latest'])
})

it('restores both unsaved-change protections if the approved discard navigation is aborted', async () => {
  const { router, guard, saveDraft, commits } = await setup()
  fetchPagePayload.mockRejectedValueOnce(new StaleFeedAccountError('stale page'))
  const leave = router.push('/drafts')
  await vi.waitFor(() => expect(guard.leavePromptOpen.value).toBe(true))
  guard.discardAndLeave()
  await leave

  expect(router.currentRoute.value.fullPath).toBe('/publish')
  expect(commits).toEqual([])
  expect(saveDraft).not.toHaveBeenCalled()
  const unload = new Event('beforeunload', { cancelable: true })
  window.dispatchEvent(unload)
  expect(unload.defaultPrevented).toBe(true)

  const retry = router.push('/drafts?tab=retry')
  await vi.waitFor(() => expect(guard.leavePromptOpen.value).toBe(true))
  guard.closeLeavePrompt()
  await retry
  expect(fetchPagePayload).toHaveBeenCalledOnce()
  expect(router.currentRoute.value.fullPath).toBe('/publish')
})


it('does not commit a fetched destination after the user edits the approved draft snapshot', async () => {
  const { router, guard, commits, currentSnapshot, hasUnsavedChanges } = await setup()
  let resolvePage!: (page: PagePayload) => void
  fetchPagePayload.mockImplementationOnce(() => new Promise<PagePayload>((resolve) => {
    resolvePage = resolve
  }))
  const leave = router.push('/drafts')
  await vi.waitFor(() => expect(guard.leavePromptOpen.value).toBe(true))
  await guard.saveDraftAndLeave()
  await vi.waitFor(() => expect(fetchPagePayload).toHaveBeenCalledOnce())
  currentSnapshot.mockReturnValue('draft from editor with newer input')
  hasUnsavedChanges.mockReturnValue(true)
  resolvePage(payload('/drafts', ['draft from editor']))
  await leave

  expect(router.currentRoute.value.fullPath).toBe('/publish')
  expect(commits).toEqual([])
  const unload = new Event('beforeunload', { cancelable: true })
  window.dispatchEvent(unload)
  expect(unload.defaultPrevented).toBe(true)
})
