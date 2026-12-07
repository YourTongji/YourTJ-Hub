import { onBeforeUnmount, onMounted, ref, type ComputedRef } from 'vue'
import { useRouter } from 'vue-router'
import { registerPageLeaveGuard } from '@/runtime/router'

interface UnsavedDraftGuardOptions {
  hasUnsavedChanges: () => boolean
  currentSnapshot: () => string
  canSaveDraft: ComputedRef<boolean>
  saveDraftBeforeLeave: () => Promise<boolean>
}

export function useUnsavedDraftGuard(options: UnsavedDraftGuardOptions) {
  const router = useRouter()
  const leavePromptOpen = ref(false)
  const forcedNavigation = ref(false)
  let removeRouteGuard: (() => void) | undefined
  type Approval = false | ((leaveDocument?: () => void) => boolean)
  let approvedDocumentUnload = false
  let pendingLeave: Promise<Approval> | undefined
  let saving = false
  let resolveLeavePrompt: ((allow: Approval) => void) | undefined

  onMounted(() => {
    removeRouteGuard = registerPageLeaveGuard(router, confirmRouteLeave)
    window.addEventListener('beforeunload', handleBeforeUnload)
  })

  onBeforeUnmount(() => {
    removeRouteGuard?.()
    settleLeavePrompt(false)
    window.removeEventListener('beforeunload', handleBeforeUnload)
  })

  function forceNextNavigation() {
    forcedNavigation.value = true
  }

  function handleBeforeUnload(event: BeforeUnloadEvent) {
    if (approvedDocumentUnload) {
      approvedDocumentUnload = false
      return
    }
    if (forcedNavigation.value || !options.hasUnsavedChanges()) return
    event.preventDefault()
    event.returnValue = ''
  }

  function allowCurrentSnapshot() {
    const approvedSnapshot = options.currentSnapshot()
    return (leaveDocument?: () => void) => {
      if (options.currentSnapshot() !== approvedSnapshot) return false
      if (leaveDocument) {
        // Do not retain permission if the browser never starts this unload.
        approvedDocumentUnload = true
        try {
          leaveDocument()
        } finally {
          approvedDocumentUnload = false
        }
      }
      return true
    }
  }

  function confirmRouteLeave() {
    if (forcedNavigation.value) return (leaveDocument?: () => void) => { leaveDocument?.(); return true }
    if (!options.hasUnsavedChanges()) return allowCurrentSnapshot()
    if (!pendingLeave) {
      leavePromptOpen.value = true
      pendingLeave = new Promise<Approval>((resolve) => {
        resolveLeavePrompt = resolve
      })
    }
    return pendingLeave
  }

  function settleLeavePrompt(allow: Approval) {
    const resolve = resolveLeavePrompt
    resolveLeavePrompt = undefined
    pendingLeave = undefined
    leavePromptOpen.value = false
    resolve?.(allow)
  }

  function closeLeavePrompt() {
    settleLeavePrompt(false)
  }

  function discardAndLeave() {
    // Approve the pending router navigation, not a later navigation or tab close.
    settleLeavePrompt(allowCurrentSnapshot())
  }

  async function saveDraftAndLeave() {
    const requestedLeave = pendingLeave
    if (!requestedLeave || saving || !options.canSaveDraft.value) return

    saving = true
    try {
      const saved = await options.saveDraftBeforeLeave()
      if (saved && pendingLeave === requestedLeave && !options.hasUnsavedChanges()) settleLeavePrompt(allowCurrentSnapshot())
    } finally {
      saving = false
    }
  }

  return {
    leavePromptOpen,
    forceNextNavigation,
    closeLeavePrompt,
    discardAndLeave,
    saveDraftAndLeave,
  }
}
