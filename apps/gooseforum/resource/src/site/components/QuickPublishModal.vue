<script setup lang="ts">
import { useWriteRecovery } from '@/site/composables/useWriteRecovery'
import WriteRecoveryActions from '@/site/components/WriteRecoveryActions.vue'
import IdentityPicker from '@/site/components/IdentityPicker.vue'
import GfSwitch from '@/site/components/GfSwitch.vue'
import { computed, nextTick, onBeforeUnmount, onMounted, ref, watch } from 'vue'
import { useI18n } from 'vue-i18n'
import { useRouter } from 'vue-router'
import Draggable from 'vuedraggable'
import { AlertTriangle, Bot, BotOff, Check, ChevronDown, ChevronLeft, ChevronRight, FileText, HelpCircle, Loader2, Plus, Sparkles, X } from '@lucide/vue'
import {
  DialogContent,
  DialogOverlay,
  DialogPortal,
  DialogRoot,
  DialogTitle,
  PopoverContent,
  PopoverPortal,
  PopoverRoot,
  PopoverTrigger,
} from 'reka-ui'
import type { LayoutPayload } from '@gooseforum/client'
import { pendingReviewMessage, sensitiveWordsFromError, submitTopic, submitTopicResult, uploadImage } from '@/runtime/api'
import { queueFlashMessage, useFlashMessages } from '@/runtime/flash-message'
import { showModerationBlocked } from '@/runtime/moderation-blocked'
import { processImageFile, validateImageFile } from '@/runtime/image'
import { useCaptchaChallenge } from '@/site/composables/useCaptchaChallenge'
import { useQuickPublish } from '@/site/composables/useQuickPublish'
import VditorOfficial from '@/site/components/VditorOfficial.vue'
import MentionCandidates from '@/site/components/MentionCandidates.vue'
import StickerPicker from '@/site/components/StickerPicker.vue'
import { useMentionAutocomplete } from '@/site/composables/useMentionAutocomplete'
import { containsSensitiveText } from '@/site/utils/sensitive-highlight'
import { clearQuickPublishDraft, readQuickPublishDraft, writeQuickPublishDraft, type QuickPublishDraftStash } from '@/site/utils/quick-publish-draft'

interface UploadedImageItem {
  id: string
  url: string
  alt: string
  uploading?: boolean
}

const { push: pushFlash } = useFlashMessages()
const MAX_IMAGE_COUNT = 9
const UPLOAD_CONCURRENCY = 3

const props = defineProps<{
  layout: LayoutPayload
}>()

const { t } = useI18n()
const router = useRouter()
const { quickPublishOpen, quickPublishType, quickPublishEditPayload, closeQuickPublish } = useQuickPublish()
const isEditing = computed(() => Boolean(quickPublishEditPayload.value && quickPublishEditPayload.value.topicId > 0))

const {
  captchaRequired,
  showPublishCaptchaExplanation,
  captchaId,
  captchaImg,
  captchaCode,
  captchaLoading,
  loadCaptcha,
  clearCaptcha,
  challengeFromError,
} = useCaptchaChallenge()

const agentRepliesDisabled = ref(false)
const title = ref('')
const identity = ref<'member' | 'persona'>('member')
const content = ref('')
const categoryIds = ref<number[]>([])
const categoryPickerOpen = ref(false)
const titleFocused = ref(false)
const submitting = ref(false)
const uploading = ref(false)
const uploadTotal = ref(0)
const uploadDone = ref(0)
const errorMessage = ref('')
const { code: writeRecoveryCode, capture: captureWriteFailure } = useWriteRecovery(errorMessage)
const sensitiveWords = ref<string[]>([])
const validationAttempted = ref(false)
const titleInput = ref<HTMLInputElement | null>(null)
const categoryPickerTrigger = ref<HTMLButtonElement | null>(null)
const fileInput = ref<HTMLInputElement | null>(null)
const imageDropActive = ref(false)
let imageDragDepth = 0
const editor = ref<InstanceType<typeof VditorOfficial> | null>(null)
const editorHost = ref<HTMLElement | null>(null)
const {
  mentionOpen,
  mentionQuery,
  mentionCandidates,
  mentionActiveIndex,
  mentionLoading,
  mentionFailed,
  mentionDocked,
  mentionPanelStyle,
  refreshMentionSession,
  closeMention,
  selectMention,
} = useMentionAutocomplete({
  editor: () => editor.value,
  // 瞬间/提问快速发布无本地上下文；服务端搜索提供全部候选（issue #590）
  localUsers: () => [],
  currentUserId: () => (props.layout.viewer.isAuthenticated ? props.layout.viewer.id : 0),
  surface: () => editorHost.value,
})
const uploadedImages = ref<UploadedImageItem[]>([])

// —— 草稿与离开保护（issue #583）——
// 弹层首次打开后常驻挂载（everOpenedQuickPublish），守卫必须在调用时检查打开状态，
// 不能依赖组件生命周期（onMounted 只注册一次，回调内实时判断）。
const leavePromptOpen = ref(false)
const savingDraft = ref(false)
const draftRestored = ref(false)
const forcedNav = ref(false)
const baselineSnapshot = ref('')
const draftUserId = ref(0)
const continueEditingButton = ref<HTMLButtonElement | null>(null)
let previousFocus: HTMLElement | null = null
const viewerId = computed(() => props.layout.viewer.isAuthenticated ? props.layout.viewer.id : 0)
let pendingNavResolve: ((allow: boolean) => void) | undefined
let removeRouteGuard: (() => void) | undefined
let stashTimer = 0

const categories = computed(() => props.layout?.sidebar?.categories || [])
const categoryMissing = computed(() => validationAttempted.value && categoryIds.value.length === 0)

const selectedCategory = computed(() => {
  if (categoryIds.value.length === 0) return null
  return categories.value.find((c) => c.id === categoryIds.value[0]) || null
})

const configuredTitleMaxLength = computed(() => Math.max(0, props.layout.posting.maxTitleLength))
const titleMaxLength = computed(() => (quickPublishType.value === 2 ? Math.min(30, configuredTitleMaxLength.value) : configuredTitleMaxLength.value))
const titleLength = computed(() => Array.from(title.value).length)

const typeMeta = computed(() => {
  const isEdit = isEditing.value
  switch (quickPublishType.value) {
    case 1:
      return {
        title: isEdit ? t('publish.contentTypesEdit.question') : t('publish.contentTypesAction.question'),
        badgeClass: 'bg-emerald-500/10 text-emerald-600 dark:text-emerald-400 border-emerald-500/20',
        icon: HelpCircle,
        placeholder: t('publish.modal.questionTitlePlaceholder'),
        editorPlaceholder: t('publish.modal.contentPlaceholder'),
      }
    case 2:
    default:
      return {
        title: isEdit ? t('publish.contentTypesEdit.thought') : t('publish.contentTypesAction.thought'),
        badgeClass: 'bg-purple-500/10 text-purple-600 dark:text-purple-400 border-purple-500/20',
        icon: Sparkles,
        placeholder: t('publish.modal.thoughtTitlePlaceholder'),
        editorPlaceholder: t('publish.modal.contentPlaceholder'),
      }
  }
})

// 快照序列化与 PublishPage editorSnapshot 同构：标题/正文 trim、分类排序、图片取已上传 URL。
function editorSnapshot() {
  return JSON.stringify({
    agentRepliesDisabled: agentRepliesDisabled.value,
    title: title.value.trim(),
    content: content.value.trim(),
    categoryIds: [...categoryIds.value].sort((a, b) => a - b),
    images: uploadedImages.value.filter((i) => !i.uploading).map((i) => i.url),
  })
}

const uploadedImageUrls = computed(() => uploadedImages.value.filter((i) => !i.uploading && i.url).map((i) => i.url))
const dirty = computed(() => uploading.value || editorSnapshot() !== baselineSnapshot.value)
const hasContent = computed(() => Boolean(agentRepliesDisabled.value || title.value.trim() || content.value.trim() || categoryIds.value.length > 0 || uploadedImageUrls.value.length > 0))
// 服务端草稿需要正文/分类；标题仅对非瞬间类型必填（瞬间留空即空标题草稿）。
// 编辑模式不提供保存草稿（把已发布话题降级为 topicStatus:0 草稿是错误语义）。
const canSaveDraft = computed(() => !isEditing.value && Boolean((title.value.trim() || quickPublishType.value === 2) && content.value.trim() && categoryIds.value.length > 0) && !submitting.value && !savingDraft.value && !uploading.value)

function stashHasContent(stash: QuickPublishDraftStash): boolean {
  return Boolean(stash.agentRepliesDisabled || stash.title.trim() || stash.content.trim() || stash.categoryIds.length > 0 || stash.images.length > 0)
}

function resolvePendingNav(allow: boolean) {
  const resolve = pendingNavResolve
  pendingNavResolve = undefined
  resolve?.(allow)
}

function closeLeavePrompt() {
  leavePromptOpen.value = false
  resolvePendingNav(false)
}

function doClose() {
  closeQuickPublish()
}

function requestClose() {
  stashCurrentDraft()
  if (!dirty.value) {
    doClose()
  } else {
    leavePromptOpen.value = true
  }
}

function handleDialogOpenChange(val: boolean) {
  if (val) return
  // 遮罩点击 / Esc 触发的关闭请求：若离开确认已打开，仅取消确认（并取消挂起的导航）。
  if (leavePromptOpen.value) {
    closeLeavePrompt()
    return
  }
  requestClose()
}

function discardAndClose() {
  clearQuickPublishDraft(draftUserId.value, quickPublishType.value, quickPublishEditPayload.value?.topicId)
  leavePromptOpen.value = false
  doClose()
  resolvePendingNav(true)
}

async function saveDraftAndClose() {
  if (!canSaveDraft.value) return
  savingDraft.value = true
  errorMessage.value = ''
  content.value = editor.value?.syncValue() ?? content.value
  clearSensitiveHighlight()

  try {
    await submitTopic({
      topicId: 0,
      title: title.value.trim(),
      content: content.value.trim(),
      categoryId: [...categoryIds.value],
      agentRepliesDisabled: agentRepliesDisabled.value,
      topicStatus: 0, identity: identity.value,
      contentType: quickPublishType.value,
      images: uploadedImageUrls.value,
      captchaId: captchaRequired.value ? (captchaId.value || undefined) : undefined,
      captchaCode: captchaRequired.value ? (captchaCode.value || undefined) : undefined,
    })
    clearQuickPublishDraft(draftUserId.value, quickPublishType.value, quickPublishEditPayload.value?.topicId)
    leavePromptOpen.value = false
    doClose()
    resolvePendingNav(true)
    forcedNav.value = true
    try {
      await router.push('/drafts')
    } catch {
      if (typeof window !== 'undefined') window.location.href = '/drafts'
    } finally {
      forcedNav.value = false
    }
  } catch (err) {
    if (challengeFromError(err)) {
      clearSensitiveHighlight()
      errorMessage.value = t('server.auth.captcha.invalid')
      void loadCaptcha()
    } else {
      sensitiveWords.value = sensitiveWordsFromError(err)
      errorMessage.value = err instanceof Error ? err.message : t('publish.draftSaveFailed')
      captureWriteFailure(err)
      showModerationBlocked(err)
    }
  } finally {
    savingDraft.value = false
  }
}

function saveDraftFromFooter() {
  validationAttempted.value = true
  content.value = editor.value?.syncValue() ?? content.value
  if (categoryIds.value.length === 0) {
    errorMessage.value = t('publish.validation.categoryRequired')
    categoryPickerOpen.value = true
    void nextTick(() => categoryPickerTrigger.value?.focus())
    return
  }
  // 与 canSaveDraft 同规则：瞬间允许空标题草稿，其余类型标题必填。
  if ((!title.value.trim() && quickPublishType.value !== 2) || !content.value.trim()) {
    errorMessage.value = t('publish.validation.requiredFields')
    return
  }
  void saveDraftAndClose()
}

function handleBeforeUnload(event: BeforeUnloadEvent) {
  if (!quickPublishOpen.value || forcedNav.value) return
  stashCurrentDraft()
  if (!dirty.value) return
  event.preventDefault()
  event.returnValue = ''
}

onMounted(() => {
  window.addEventListener('beforeunload', handleBeforeUnload)
  // A drag may finish elsewhere or lose focus without a matching dragleave.
  // Reset only the local hint; never consume another drop target's event.
  window.addEventListener('dragend', resetImageDrop, true)
  window.addEventListener('drop', resetImageDrop, true)
  window.addEventListener('blur', resetImageDrop)
  removeRouteGuard = router.beforeEach(() => {
    if (!quickPublishOpen.value || forcedNav.value) return true
    stashCurrentDraft()
    if (!dirty.value) return true
    resolvePendingNav(false)
    leavePromptOpen.value = true
    return new Promise<boolean>((resolve) => {
      pendingNavResolve = resolve
    })
  })
})

onBeforeUnmount(() => {
  window.removeEventListener('beforeunload', handleBeforeUnload)
  window.removeEventListener('dragend', resetImageDrop, true)
  window.removeEventListener('drop', resetImageDrop, true)
  window.removeEventListener('blur', resetImageDrop)
  removeRouteGuard?.()
  resolvePendingNav(true)
  if (stashTimer) window.clearTimeout(stashTimer)
})

watch(
  quickPublishOpen,
  (open) => {
    resetImageDrop()
    if (open) {
      errorMessage.value = ''
      sensitiveWords.value = []
      validationAttempted.value = false
      categoryPickerOpen.value = false
      titleFocused.value = false
      leavePromptOpen.value = false
      savingDraft.value = false
      draftRestored.value = false
      clearCaptcha()
      draftUserId.value = viewerId.value
      identity.value = quickPublishEditPayload.value?.identity ?? 'member'

      agentRepliesDisabled.value = false
      const stash = readQuickPublishDraft(draftUserId.value, quickPublishType.value, quickPublishEditPayload.value?.topicId)
      if (stash && stashHasContent(stash)) {
        // 本地暂存优先：恢复上次未保存的内容并提示
        agentRepliesDisabled.value = stash.agentRepliesDisabled ?? false
        title.value = stash.title
        content.value = stash.content
        identity.value = quickPublishEditPayload.value?.identity ?? stash.identity ?? 'member'
        categoryIds.value = [...stash.categoryIds]
        uploadedImages.value = stash.images.map((url, idx) => ({
          id: `stash-${idx}-${Date.now()}`,
          url,
          alt: '',
        }))
        draftRestored.value = true
      } else if (quickPublishEditPayload.value) {
        // 编辑模式：回显原话题标题、正文、分类与图片
        title.value = quickPublishEditPayload.value.title || ''
        content.value = quickPublishEditPayload.value.content || ''
        categoryIds.value = quickPublishEditPayload.value.categoryIds?.length
          ? [...quickPublishEditPayload.value.categoryIds]
          : (categories.value.length > 0 ? [categories.value[0].id] : [])
        uploadedImages.value = (quickPublishEditPayload.value.images || []).map((url, idx) => ({
          id: `edit-${idx}-${Date.now()}`,
          url,
          alt: '',
        }))
      } else {
        // 新建模式：重置为空
        title.value = ''
        content.value = ''
        categoryIds.value = []
        uploadedImages.value = []
      }

      // 基线快照在字段填充完成后捕获：此后任何偏离都视为未保存改动
      baselineSnapshot.value = stash && stashHasContent(stash)
        ? JSON.stringify({ agentRepliesDisabled: false, title: '', content: '', categoryIds: [], images: [] })
        : editorSnapshot()

      void nextTick(() => {
        titleInput.value?.focus()
        if (editor.value && content.value) {
          editor.value.setValue?.(content.value)
        }
      })
    } else {
      title.value = ''
      content.value = ''
      categoryIds.value = []
      uploadedImages.value = []
      sensitiveWords.value = []
      closeMention()
      leavePromptOpen.value = false
      savingDraft.value = false
      draftRestored.value = false
      if (stashTimer) {
        window.clearTimeout(stashTimer)
        stashTimer = 0
      }
    }
  },
  { immediate: true },
)

// Flush on page exit as well as the debounce; clearing all fields must not
// resurrect the last nonempty stash. Capture ownership when the modal opens.
function captureEditorContent() {
  // Vditor's input callback is delayed; persistence/leave boundaries need the
  // editor's current committed document, including an explicit empty value.
  content.value = editor.value?.syncValue() ?? content.value
}

function stashCurrentDraft() {
  if (!quickPublishOpen.value || viewerId.value !== draftUserId.value) return
  captureEditorContent()
  if (stashTimer) window.clearTimeout(stashTimer)
  stashTimer = 0
  if (!hasContent.value) {
    clearQuickPublishDraft(draftUserId.value, quickPublishType.value, quickPublishEditPayload.value?.topicId)
    return
  }
  writeQuickPublishDraft(draftUserId.value, quickPublishType.value, {
    title: title.value,
    content: content.value, identity: identity.value,
    categoryIds: [...categoryIds.value],
    images: uploadedImageUrls.value,
    agentRepliesDisabled: agentRepliesDisabled.value,
  }, quickPublishEditPayload.value?.topicId)
}

watch([title, content, identity, agentRepliesDisabled, categoryIds, uploadedImages, quickPublishOpen], () => {
  if (!quickPublishOpen.value) return
  if (stashTimer) window.clearTimeout(stashTimer)
  stashTimer = window.setTimeout(stashCurrentDraft, 500)
}, { deep: true })

watch(viewerId, () => {
  if (quickPublishOpen.value && viewerId.value !== draftUserId.value) {
    resolvePendingNav(false)
    doClose()
  }
}, { flush: 'sync' })

watch(leavePromptOpen, async open => {
  if (open) {
    previousFocus = document.activeElement instanceof HTMLElement ? document.activeElement : null
    await nextTick()
    continueEditingButton.value?.focus()
  } else if (quickPublishOpen.value) {
    previousFocus?.focus()
  }
})

function trapLeavePromptFocus(event: KeyboardEvent) {
  if (event.key !== 'Tab') return
  const buttons = Array.from((event.currentTarget as HTMLElement).querySelectorAll<HTMLButtonElement>('button:not(:disabled)'))
  if (!buttons.length) return
  const index = buttons.indexOf(document.activeElement as HTMLButtonElement)
  event.preventDefault()
  buttons[(index + (event.shiftKey ? -1 : 1) + buttons.length) % buttons.length]?.focus()
}

function selectCategory(catId: number) {
  categoryIds.value = [catId]
  categoryPickerOpen.value = false
  errorMessage.value = ''
}

function handleTitleEnter() {
  editor.value?.focus()
}

function clearSensitiveHighlight() {
  sensitiveWords.value = []
}

function handleBodyInput() {
  clearSensitiveHighlight()
  refreshMentionSession()
}

// 站点表情包面板（MADR 0030）：选中后向编辑器光标处插入 [:sticker:name:] token
const stickerPickerOpen = ref(false)

function insertStickerToken(name: string) {
  stickerPickerOpen.value = false
  editor.value?.insertMarkdown(`[:sticker:${name}:]`)
}

function handleTitleInput() {
  clearSensitiveHighlight()
  const runes = Array.from(title.value)
  if (runes.length > titleMaxLength.value) {
    title.value = runes.slice(0, titleMaxLength.value).join('')
  }
}

function imageAlt(filename: string) {
  return filename.replace(/\.[^.]+$/, '').replace(/[[\]\n\r]/g, ' ').trim() || 'image'
}

function triggerUpload() {
  fileInput.value?.click()
}

function handleFileInputChange(event: Event) {
  const input = event.target as HTMLInputElement
  if (input.files && input.files.length > 0) {
    void uploadImageFiles(Array.from(input.files))
    input.value = ''
  }
}

function hasFileDrag(transfer: DataTransfer | null): transfer is DataTransfer {
  return !!transfer && (Array.from(transfer.types).includes('Files') ||
    Array.from(transfer.items).some(item => item.kind === 'file') || transfer.files.length > 0)
}

function resetImageDrop() {
  imageDragDepth = 0
  imageDropActive.value = false
}

function updateImageDrag(event: DragEvent) {
  const transfer = event.dataTransfer
  if (!hasFileDrag(transfer)) return
  // Files are protected until drop. Some browsers omit MIME types during hover.
  event.preventDefault()
  const items = Array.from(transfer.items).filter(item => item.kind === 'file')
  imageDropActive.value = !uploading.value && uploadedImages.value.length < MAX_IMAGE_COUNT && (items.length === 0 ||
    items.some(item => !item.type || item.type.startsWith('image/')))
  transfer.dropEffect = uploading.value ? 'none' : 'copy'
}

function handleImageDragEnter(event: DragEvent) {
  if (!hasFileDrag(event.dataTransfer)) return
  imageDragDepth += 1
  updateImageDrag(event)
}

function handleImageDragLeave() {
  if (imageDragDepth > 0) imageDragDepth -= 1
  if (imageDragDepth === 0) resetImageDrop()
}

function handleImageDrop(event: DragEvent) {
  const transfer = event.dataTransfer
  resetImageDrop()
  if (!hasFileDrag(transfer)) return
  event.preventDefault()
  event.stopPropagation()
  // Use the same limits, validation, upload pipeline and order as the file input.
  void uploadImageFiles(Array.from(transfer.files))
}

function removeImage(index: number) {
  uploadedImages.value.splice(index, 1)
}

function moveImage(index: number, direction: 'left' | 'right') {
  const targetIndex = direction === 'left' ? index - 1 : index + 1
  if (targetIndex < 0 || targetIndex >= uploadedImages.value.length) return
  const [moved] = uploadedImages.value.splice(index, 1)
  uploadedImages.value.splice(targetIndex, 0, moved)
}

async function uploadImageFiles(files: File[]) {
  if (!files.length || uploading.value) return
  // 数量上限：在选择/粘贴入口统一提前拦截，未达上限时仅处理可容纳的张数
  const remainingSlots = Math.max(0, MAX_IMAGE_COUNT - uploadedImages.value.length)
  const accepted = remainingSlots > 0 ? files.slice(0, remainingSlots) : []
  uploading.value = true
  uploadTotal.value = accepted.length
  uploadDone.value = 0
  errorMessage.value = ''
  clearSensitiveHighlight()
  if (accepted.length < files.length) {
    errorMessage.value = t('publish.modal.maxImageCount', { count: MAX_IMAGE_COUNT })
  }

  try {
    // 有界并发上传（默认 3 张在途）：按入参顺序抢占游标，失败即中止后续调度，
    // 成功项按占位入列顺序落位，最终图片列表顺序与选择顺序一致
    let cursor = 0
    let failed = false
    const worker = async () => {
      while (!failed && cursor < accepted.length) {
        const file = accepted[cursor++]
        const validation = validateImageFile(file)
        if (validation) {
          errorMessage.value = `${file.name}: ${validation}`
          continue
        }
        const tempId = `img_${Date.now()}_${Math.random().toString(36).slice(2, 7)}`
        uploadedImages.value.push({
          id: tempId,
          url: '',
          alt: imageAlt(file.name),
          uploading: true,
        })

        try {
          const processed = await processImageFile(file)
          const url = await uploadImage(processed.file)
          const item = uploadedImages.value.find((i) => i.id === tempId)
          if (item) {
            item.url = url
            item.uploading = false
          }
          // 发瞬间图片作为顶部媒体独立管理，不必插入正文
          uploadDone.value += 1
        } catch (err) {
          failed = true
          uploadedImages.value = uploadedImages.value.filter((i) => i.id !== tempId)
          errorMessage.value = err instanceof Error ? err.message : t('api.imageUploadFailed')
          captureWriteFailure(err)
        }
      }
    }

    const runnerCount = Math.min(UPLOAD_CONCURRENCY, accepted.length)
    await Promise.all(Array.from({ length: runnerCount }, () => worker()))
  } finally {
    uploading.value = false
    uploadTotal.value = 0
    uploadDone.value = 0
  }
}

function handleEditorError(err: Error) {
  errorMessage.value = err.message
}

async function handleSubmit() {
  validationAttempted.value = true
  content.value = editor.value?.syncValue() ?? content.value

  // 瞬间允许无标题：留空即空标题提交，不再从正文/图片占位提取（issue #895）。
  const finalTitle = title.value.trim()

  let finalContent = content.value.trim()
  if (quickPublishType.value === 2 && !finalContent && uploadedImages.value.length > 0) {
    finalContent = t('publish.modal.imageOnlyContent')
  }

  if (categoryIds.value.length === 0) {
    errorMessage.value = t('publish.validation.categoryRequired')
    categoryPickerOpen.value = true
    void nextTick(() => categoryPickerTrigger.value?.focus())
    return
  }

  if ((!finalTitle && quickPublishType.value !== 2) || !finalContent) {
    errorMessage.value = t('publish.validation.requiredFields')
    return
  }

  if (submitting.value || savingDraft.value || uploading.value) return
  submitting.value = true
  errorMessage.value = ''
  clearSensitiveHighlight()

  try {
    const targetTopicId = quickPublishEditPayload.value ? quickPublishEditPayload.value.topicId : 0
    const { id: topicId, pendingReview, checking } = await submitTopicResult({
      topicId: targetTopicId,
      title: finalTitle,
      content: finalContent,
      categoryId: categoryIds.value,
      agentRepliesDisabled: agentRepliesDisabled.value,
      topicStatus: 1, identity: quickPublishEditPayload.value ? undefined : identity.value,
      contentType: quickPublishType.value,
      images: uploadedImages.value.filter((i) => !i.uploading && i.url).map((i) => i.url),
      captchaId: captchaId.value || undefined,
      captchaCode: captchaCode.value || undefined,
    })

    closeQuickPublish()
    clearQuickPublishDraft(draftUserId.value, quickPublishType.value, quickPublishEditPayload.value?.topicId)
    // 待审（issue #975）：整页刷新时排队到下一页，SPA 跳转时直接展示。
    if (pendingReview) pushFlash(pendingReviewMessage({ checking }), 'info')
    if (targetTopicId > 0) {
      if (typeof window !== 'undefined') {
        if (window.location.pathname.includes(`/p/post/${targetTopicId}`)) {
          if (pendingReview) queueFlashMessage(pendingReviewMessage({ checking }), 'info')
          window.location.reload()
        } else {
          forcedNav.value = true
          try {
            await router.push(`/p/post/${targetTopicId}`)
          } catch {
            window.location.href = `/p/post/${targetTopicId}`
          } finally {
            forcedNav.value = false
          }
        }
      }
    } else if (topicId) {
      forcedNav.value = true
      try {
        await router.push(`/p/post/${topicId}`)
      } catch {
        window.location.href = `/p/post/${topicId}`
      } finally {
        forcedNav.value = false
      }
    }
  } catch (err) {
    if (challengeFromError(err)) {
      clearSensitiveHighlight()
      errorMessage.value = t('server.auth.captcha.invalid')
    } else {
      sensitiveWords.value = sensitiveWordsFromError(err)
      errorMessage.value = err instanceof Error ? err.message : t('publish.saveFailed')
      captureWriteFailure(err)
      showModerationBlocked(err)
    }
  } finally {
    submitting.value = false
  }
}
</script>

<template>
  <DialogRoot :open="quickPublishOpen" @update:open="handleDialogOpenChange">
    <DialogPortal>
      <DialogOverlay class="fixed inset-0 z-[80] bg-black/50 backdrop-blur-xs duration-200 data-[state=open]:animate-in data-[state=closed]:animate-out data-[state=closed]:fade-out-0 data-[state=open]:fade-in-0" />
      <DialogContent
        class="fixed left-1/2 top-1/2 z-[90] w-[96vw] sm:w-[92vw] max-w-2xl -translate-x-1/2 -translate-y-1/2 rounded-2xl sm:rounded-3xl border border-line/80 bg-base-100 shadow-2xl outline-none duration-200 data-[state=open]:animate-in data-[state=closed]:animate-out data-[state=closed]:fade-out-0 data-[state=open]:fade-in-0 data-[state=closed]:zoom-out-95 data-[state=open]:zoom-in-95 h-[88vh] sm:h-auto min-h-[520px] sm:min-h-0 max-h-[95vh] flex flex-col overflow-hidden"
        :aria-describedby="undefined"
        @keydown.meta.enter="handleSubmit"
        @keydown.ctrl.enter="handleSubmit"
      >
        <!-- 弹层顶栏：类型徽章与关闭按钮（具有平滑悬停微交互） -->
        <div class="flex items-center justify-between px-4 sm:px-6 pt-3.5 sm:pt-4 pb-2 shrink-0 border-b border-line/40">
          <div class="flex items-center gap-2">
            <DialogTitle class="sr-only">
              {{ typeMeta.title }}
            </DialogTitle>
            <span
              class="inline-flex items-center gap-1.5 rounded-full border px-2.5 sm:px-2.5 py-0.5 text-xs font-semibold transition-transform duration-200 hover:scale-105 shadow-2xs"
              :class="typeMeta.badgeClass"
            >
              <component :is="typeMeta.icon" class="h-3.5 w-3.5" />
              <span>{{ typeMeta.title }}</span>
            </span>
            <span v-if="!isEditing" class="text-xs sm:text-sm font-semibold text-base-content/80">
              {{ t('publish.modal.quickPublish') }}
            </span>
          </div>

          <div class="flex items-center gap-1">
            <PopoverRoot v-if="!isEditing">
              <PopoverTrigger as-child>
                <button
                  type="button"
                  class="rounded-full p-1.5 transition-colors duration-150 hover:bg-base-200 focus-visible:ring-2 focus-visible:ring-primary/40 outline-none"
                  :class="agentRepliesDisabled ? 'text-warning' : 'text-base-content/45 hover:text-base-content/70'"
                  :aria-label="t('agentReplies.allow')"
                  :title="agentRepliesDisabled ? t('agentReplies.off') : t('agentReplies.allow')"
                >
                  <BotOff v-if="agentRepliesDisabled" class="h-5 w-5" />
                  <Bot v-else class="h-5 w-5" />
                </button>
              </PopoverTrigger>
              <PopoverPortal>
                <PopoverContent side="bottom" align="end" :side-offset="8" :collision-padding="12" class="z-[100] w-72 max-w-[calc(100vw-1.5rem)] rounded-2xl bg-base-100 p-3.5 shadow-[0_12px_32px_-8px_oklch(0_0_0/0.25),0_0_0_1px_var(--gf-color-line)]">
                  <div class="flex items-start justify-between gap-3">
                    <div class="min-w-0">
                      <p id="quick-agent-replies-label" class="text-sm font-medium">{{ t('agentReplies.allow') }}</p>
                      <p id="quick-agent-replies-help" class="mt-0.5 text-xs leading-5 text-base-content/55">{{ t('agentReplies.help') }}</p>
                    </div>
                    <GfSwitch
                      class="mt-0.5"
                      :model-value="!agentRepliesDisabled"
                      :disabled="submitting || savingDraft"
                      labelledby="quick-agent-replies-label"
                      describedby="quick-agent-replies-help"
                      @update:model-value="agentRepliesDisabled = !$event"
                    />
                  </div>
                </PopoverContent>
              </PopoverPortal>
            </PopoverRoot>
            <button
              type="button"
              class="rounded-full p-1.5 text-base-content/40 hover:bg-base-200 hover:text-base-content hover:rotate-90 transition-all duration-200 active:scale-[0.92] focus-visible:ring-2 focus-visible:ring-primary/40 outline-none"
              :aria-label="t('publish.modal.close')"
              @click="requestClose"
            >
              <X class="h-5 w-5 transition-transform duration-200" />
            </button>
          </div>
        </div>

        <!-- 弹层主体：首行快捷传图 -> 选择分类 -> 填写标题 -> 添加正文铺满 -> 底部工具栏 -->
        <div class="flex-1 min-h-0 flex flex-col px-4 sm:px-6 py-2.5 sm:py-3 gap-2.5 sm:gap-3 overflow-hidden sm:overflow-y-auto">
          <!-- 本地暂存恢复提示（issue #583） -->
          <p
            v-if="draftRestored"
            data-test="quick-publish-draft-restored"
            class="shrink-0 flex items-center gap-1.5 text-xs font-medium text-primary/85 animate-in fade-in-0 slide-in-from-top-1 duration-150"
          >
            <span class="h-1.5 w-1.5 rounded-full bg-primary/70 shrink-0" />
            {{ t('publish.modal.draftRestored') }}
          </p>
          <!-- 首行入口：快捷传图与已上传图片预览横向滑动流（支持滑动预览与拖拽重排，移动端比例适度放大） -->
          <div class="gf-image-scroll-track shrink-0 flex items-center gap-3 overflow-x-auto pb-2 pt-0.5">
            <!-- 已上传/正在上传的图片缩略图卡片列表（支持桌面拖拽与移动端触控拖拽排序）
                 触控点按/拖拽降级（issue #455）：✕/左右移按钮豁免拖拽热区（filter），
                 触屏需长按 180ms 且位移超过阈值才进入拖拽，轻点按钮可正常触发点击 -->
            <Draggable
              v-model="uploadedImages"
              item-key="id"
              :animation="200"
              ghost-class="opacity-35"
              class="flex items-center gap-3 shrink-0"
              filter=".gf-image-card-btn"
              :prevent-on-filter="false"
              :delay="180"
              :delay-on-touch-only="true"
              :touch-start-threshold="10"
            >
              <template #item="{ element: img, index: idx }">
                <div
                  class="group relative h-[86px] w-[86px] sm:h-20 sm:w-20 shrink-0 overflow-hidden rounded-2xl sm:rounded-xl border border-line bg-base-200/50 shadow-xs transition-transform duration-150 cursor-grab active:cursor-grabbing select-none"
                >
                  <div v-if="img.uploading" class="absolute inset-0 flex items-center justify-center bg-base-200/80 pointer-events-none">
                    <Loader2 class="h-5 w-5 animate-spin text-primary" />
                  </div>
                  <img v-else :src="img.url" :alt="img.alt" class="h-full w-full object-cover pointer-events-none" />

                  <!-- 左下角：轮播次序角标（1, 2, 3...） -->
                  <span
                    v-if="!img.uploading"
                    class="absolute bottom-1.5 left-1.5 flex h-5 min-w-5 items-center justify-center rounded-md bg-black/70 backdrop-blur-xs px-1 text-[11px] font-mono font-bold text-white shadow-xs select-none pointer-events-none"
                  >
                    {{ idx + 1 }}
                  </span>

                  <!-- 调序操作按钮（向左/向右移动：支持点击微调与键盘/无障碍辅助） -->
                  <div
                    v-if="!img.uploading && uploadedImages.length > 1"
                    class="absolute bottom-1.5 right-1.5 flex items-center gap-1 opacity-0 group-hover:opacity-100 transition-opacity z-10"
                  >
                    <button
                      v-if="idx > 0"
                      type="button"
                      class="gf-image-card-btn flex h-5.5 w-5.5 items-center justify-center rounded-md bg-black/75 backdrop-blur-xs text-white hover:bg-black active:scale-90 transition-all cursor-pointer shadow-xs"
                      :title="t('publish.modal.moveImageLeft')"
                      :aria-label="t('publish.modal.moveImageLeft')"
                      @click.stop="moveImage(idx, 'left')"
                    >
                      <ChevronLeft class="h-4 w-4" />
                    </button>
                    <button
                      v-if="idx < uploadedImages.length - 1"
                      type="button"
                      class="gf-image-card-btn flex h-5.5 w-5.5 items-center justify-center rounded-md bg-black/75 backdrop-blur-xs text-white hover:bg-black active:scale-90 transition-all cursor-pointer shadow-xs"
                      :title="t('publish.modal.moveImageRight')"
                      :aria-label="t('publish.modal.moveImageRight')"
                      @click.stop="moveImage(idx, 'right')"
                    >
                      <ChevronRight class="h-4 w-4" />
                    </button>
                  </div>

                  <!-- 右上角删除按钮 -->
                  <button
                    v-if="!img.uploading"
                    type="button"
                    class="gf-image-card-btn absolute top-1.5 right-1.5 flex h-6 w-6 items-center justify-center rounded-full bg-black/70 backdrop-blur-xs text-white hover:bg-error transition-all active:scale-90 shadow-xs cursor-pointer z-10"
                    :aria-label="t('publish.modal.deleteImage')"
                    @click.stop="removeImage(idx)"
                  >
                    <X class="h-3.5 w-3.5 stroke-[2.5]" />
                  </button>
                </div>
              </template>
            </Draggable>

            <!-- 外部文件拖放仅覆盖加号和提示区；已有缩略图仍由 Draggable 排序。 -->
            <div
              class="flex items-center gap-3 shrink-0"
              :data-drag-active="imageDropActive ? 'true' : 'false'"
              @dragenter="handleImageDragEnter"
              @dragover="updateImageDrag"
              @dragleave="handleImageDragLeave"
              @drop="handleImageDrop"
            >
              <!-- 快捷传图 + 方形虚线卡片 -->
              <button
                type="button"
                class="flex h-[86px] w-[86px] sm:h-20 sm:w-20 shrink-0 flex-col items-center justify-center rounded-2xl sm:rounded-xl border-2 border-dashed hover:bg-base-200/80 hover:border-primary/60 hover:text-primary transition-all active:scale-[0.96] cursor-pointer"
                :class="imageDropActive
                  ? 'border-primary bg-primary/10 text-primary'
                  : 'border-line/80 bg-base-200/40 text-base-content/55'"
                :aria-label="t('publish.modal.addImages')"
                @click="triggerUpload"
              >
                <Plus class="h-6 w-6 sm:h-6 sm:w-6" />
                <span v-if="uploadedImages.length === 0" class="mt-1.5 text-[11px] font-medium leading-tight">
                  {{ t('publish.modal.addImages') }}
                </span>
              </button>

              <!-- 空图片提示 -->
              <div v-if="uploadedImages.length === 0" class="flex flex-col justify-center pl-1 text-xs select-none">
                <span class="font-medium text-base-content/65">{{ t('publish.modal.uploadTip') }}</span>
                <span class="text-[11px] text-base-content/40">{{ t('publish.modal.uploadTipDetail') }}</span>
              </div>
            </div>

            <!-- 隐藏的通用文件上传控件 -->
            <input
              ref="fileInput"
              type="file"
              accept="image/*"
              multiple
              class="hidden"
              @change="handleFileInputChange"
            />
          </div>

          <!-- 第二行：分类选择器，先于标题明确发布归属 -->
          <div class="shrink-0 flex flex-col items-start gap-1 pt-0.5">
            <PopoverRoot v-model:open="categoryPickerOpen">
              <PopoverTrigger as-child>
                <button
                  ref="categoryPickerTrigger"
                  type="button"
                  class="group inline-flex items-center gap-1.5 sm:gap-2 rounded-full border border-line/80 bg-base-200/50 hover:bg-base-200/80 hover:border-primary/40 px-3 py-1.5 text-xs font-medium text-base-content/85 transition-all duration-150 active:scale-[0.96] focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-primary/40 cursor-pointer"
                  :class="{ 'border-error bg-error/5 text-error focus-visible:ring-error/40': categoryMissing }"
                  :aria-label="t('publish.modal.addCategoryAndTopic')"
                  :aria-invalid="categoryMissing"
                  :aria-describedby="categoryMissing ? 'quick-publish-category-hint' : undefined"
                >
                  <Plus v-if="!selectedCategory" class="h-3.5 w-3.5 opacity-60 group-hover:opacity-100 transition-opacity" />
                  <span
                    v-if="selectedCategory"
                    class="h-2 w-2 rounded-full shrink-0 ring-1 ring-black/10 dark:ring-white/10 group-hover:scale-110 transition-transform duration-150"
                    :style="{ backgroundColor: selectedCategory.color || 'var(--gf-color-primary)' }"
                  />
                  <span>{{ selectedCategory ? selectedCategory.label : t('publish.modal.addCategoryAndTopic') }}</span>
                  <ChevronDown
                    class="h-3.5 w-3.5 opacity-60 group-hover:opacity-100 transition-transform duration-200 ease-out"
                    :class="{ 'rotate-180': categoryPickerOpen }"
                  />
                </button>
              </PopoverTrigger>

              <PopoverPortal>
                <PopoverContent
                  align="start"
                  :side-offset="6"
                  class="z-[100] w-56 max-w-[calc(100vw-2rem)] max-h-64 overflow-y-auto rounded-2xl border border-line/80 bg-base-100/98 p-1.5 shadow-xl backdrop-blur-md outline-none data-[state=open]:animate-in data-[state=closed]:animate-out data-[state=closed]:fade-out-0 data-[state=open]:fade-in-0 data-[state=closed]:zoom-out-95 data-[state=open]:zoom-in-95 duration-150 ease-out"
                >
                  <div class="px-2.5 py-1.5 text-[11px] font-semibold text-base-content/50 uppercase tracking-wider">
                    {{ t('publish.modal.selectCategory') }}
                  </div>
                  <button
                    v-for="cat in categories"
                    :key="cat.id"
                    type="button"
                    class="flex w-full items-center justify-between gap-2.5 rounded-xl px-2.5 py-2 text-xs text-left transition-all duration-150 hover:bg-base-200/80 active:scale-[0.98]"
                    :class="{ 'font-semibold text-primary bg-primary/8': categoryIds.includes(cat.id) }"
                    @click="selectCategory(cat.id)"
                  >
                    <div class="flex items-center gap-2 min-w-0">
                      <span
                        class="h-2 w-2 shrink-0 rounded-full"
                        :style="{ backgroundColor: cat.color || 'var(--gf-color-primary)' }"
                      />
                      <span class="truncate">{{ cat.label }}</span>
                    </div>
                    <Check v-if="categoryIds.includes(cat.id)" class="h-3.5 w-3.5 text-primary shrink-0" />
                  </button>
                </PopoverContent>
              </PopoverPortal>
            </PopoverRoot>
            <p
              v-if="categoryMissing"
              id="quick-publish-category-hint"
              role="alert"
              class="px-1 text-xs font-medium text-error animate-in fade-in-0 slide-in-from-top-1 duration-150"
            >
              {{ t('publish.validation.categoryRequired') }}
            </p>
          </div>

          <!-- 第三行：标题输入与字数计数器（如 0/30） -->
          <div class="shrink-0 pt-0.5">
            <div class="relative flex items-center justify-between gap-3">
              <input
                ref="titleInput"
                v-model="title"
                type="text"
                class="w-full text-base sm:text-lg font-bold placeholder:text-base-content/35 border-none bg-transparent outline-none focus:outline-none focus:ring-0 px-0 text-base-content transition"
                :class="{ 'gf-sensitive-field': containsSensitiveText(title, sensitiveWords) }"
                :placeholder="quickPublishType === 2 ? t('publish.modal.thoughtTitlePlaceholder') : typeMeta.placeholder"
                @input="handleTitleInput"
                @focus="titleFocused = true"
                @blur="titleFocused = false"
                @keydown.enter.prevent="handleTitleEnter"
              />
              <span class="shrink-0 text-xs font-mono text-base-content/40 select-none">
                {{ titleLength }}/{{ titleMaxLength }}
              </span>
            </div>
          </div>

          <!-- 极轻细微过渡线：聚焦时柔和过渡到主色调 -->
          <div
            class="shrink-0 h-px w-full transition-all duration-300"
            :class="titleFocused ? 'bg-primary/50 ring-1 ring-primary/20' : 'bg-line/40'"
          />

          <!-- 第四行：正文编辑器（弹性填满剩余空间，工具栏移到底部大拇指触控区，隐去传图按钮） -->
          <div ref="editorHost" class="gf-modal-editor relative flex-1 min-h-0 flex flex-col" :class="{ 'is-mention-picking': mentionOpen && mentionDocked }">
            <VditorOfficial
              ref="editor"
              v-model="content"
              :simple="true"
              :hide-upload="true"
              :profile="quickPublishType === 2 ? 'thought' : 'post'"
              :sensitive-words="sensitiveWords"
              :placeholder="t('publish.modal.contentPlaceholder')"
              @input="handleBodyInput"
              @upload="uploadImageFiles"
              @error="handleEditorError"
              :sticker-picker="true"
              @open-stickers="stickerPickerOpen = !stickerPickerOpen"
            />
            <!-- @mention 候选面板（issue #590）：与回复编辑器共享会话引擎与面板组件 -->
            <MentionCandidates
              :open="mentionOpen"
              :query="mentionQuery"
              :candidates="mentionCandidates"
              :active-index="mentionActiveIndex"
              :loading="mentionLoading"
              :failed="mentionFailed"
              :docked="mentionDocked"
              :panel-style="mentionPanelStyle"
              @select="selectMention"
            />
            <!-- 站点表情包面板（MADR 0030）：工具栏在底部，面板向上展开 -->
            <StickerPicker
              :open="stickerPickerOpen"
              placement="above"
              @select="insertStickerToken"
              @close="stickerPickerOpen = false"
            />
          </div>

          <!-- 验证码卡片（触发风控时展示） -->
          <div
            v-if="captchaRequired"
            class="shrink-0 gf-card flex flex-wrap items-center gap-2.5 sm:gap-3 p-2.5 sm:p-3 rounded-2xl border border-line bg-base-200/40 animate-in fade-in-0 duration-200"
          >
            <p v-if="showPublishCaptchaExplanation" class="w-full text-xs text-base-content/65">{{ t('auth.publishCaptchaExplanation') }}</p>
            <button
              type="button"
              class="relative h-9 w-24 shrink-0 overflow-hidden rounded-lg border border-line active:scale-95 transition-transform"
              :disabled="captchaLoading"
              @click="loadCaptcha()"
            >
              <Loader2 v-if="captchaLoading || !captchaImg" class="mx-auto h-4 w-4 animate-spin text-base-content/55" />
              <img v-else :src="captchaImg" :alt="t('auth.captchaAlt')" class="h-full w-full object-cover" />
            </button>
            <input
              v-model="captchaCode"
              type="text"
              maxlength="8"
              class="gf-input h-9 w-28 sm:w-32 px-2.5 text-sm rounded-lg"
              :placeholder="t('auth.captcha')"
              @keydown.enter.prevent="handleSubmit"
            />
          </div>

          <!-- 错误状态反馈 -->
          <p v-if="errorMessage && !categoryMissing" class="shrink-0 text-xs text-error font-medium px-1 animate-in fade-in-0 slide-in-from-top-1 duration-150">
            {{ errorMessage }}
          </p>
          <WriteRecoveryActions v-if="errorMessage" :code="writeRecoveryCode" />
        </div>

        <!-- 弹层底部操作栏：弱底色、圆角平滑过渡、主次操作分明 -->
        <div class="px-4 sm:px-6 py-2 sm:py-2.5 border-t border-line/60 bg-base-200/20 flex flex-wrap items-center justify-between gap-x-3 gap-y-2 shrink-0">
          <!-- 左侧：发布身份（紧邻发布按钮）与图片处理提示 -->
          <div class="text-xs text-base-content/50 flex items-center gap-2 min-w-0 -ms-1.5">
            <IdentityPicker :key="props.layout.viewer.id" :viewer="props.layout.viewer" v-model="identity" :disabled="!!quickPublishEditPayload" class="min-w-0" />
            <span v-if="uploading" class="inline-flex shrink-0 items-center gap-1.5 text-primary font-medium">
              <Loader2 class="h-3.5 w-3.5 animate-spin" />
              <span class="hidden sm:inline">{{ t('publish.processingImage') }}</span>
            </span>
          </div>

          <!-- 右侧：取消 / 保存草稿（新建模式）/ 立即发布（严格遵循 active:scale-[0.96] 微反馈）；放大字号时整组换行而不溢出 -->
          <div class="ms-auto flex min-w-0 flex-wrap items-center justify-end gap-2">
            <button
              type="button"
              class="gf-button gf-button-secondary rounded-xl text-xs px-3.5 py-1.5 sm:px-4 sm:py-2 transition-all duration-150 hover:bg-base-200/80 active:scale-[0.96]"
              @click="requestClose"
            >
              {{ t('publish.modal.cancel') }}
            </button>
            <button
              v-if="!isEditing"
              type="button"
              class="gf-button gf-button-secondary rounded-xl text-xs px-3.5 py-1.5 sm:px-4 sm:py-2 transition-all duration-150 hover:bg-base-200/80 active:scale-[0.96] disabled:opacity-50 disabled:cursor-not-allowed disabled:transform-none"
              :disabled="submitting || uploading || savingDraft"
              @click="saveDraftFromFooter"
            >
              <Loader2 v-if="savingDraft" class="h-3.5 w-3.5 animate-spin" />
              <span>{{ savingDraft ? t('common.saving') : t('publish.saveDraft') }}</span>
            </button>
            <button
              type="button"
              class="gf-button gf-button-primary rounded-xl text-xs px-4 py-1.5 sm:px-5 sm:py-2 inline-flex items-center gap-1.5 shadow-sm hover:shadow-md hover:brightness-105 active:scale-[0.96] transition-all duration-150 disabled:opacity-50 disabled:cursor-not-allowed disabled:transform-none"
              :disabled="submitting || uploading || savingDraft"
              title="⌘ / Ctrl + Enter"
              @click="handleSubmit"
            >
              <Loader2 v-if="submitting || uploading" class="h-3.5 w-3.5 animate-spin" />
              <span>{{ submitting ? t('common.saving') : (isEditing ? t('common.save') : t('publish.modal.submit')) }}</span>
            </button>
          </div>
        </div>

        <!-- 离开确认面板（issue #583）：内联覆盖层，避免嵌套 DialogRoot 的焦点/aria 冲突 -->
        <div
          v-if="leavePromptOpen"
          role="alertdialog"
          @keydown="trapLeavePromptFocus"
          aria-modal="true"
          aria-labelledby="quick-publish-leave-title"
          class="absolute inset-0 z-20 bg-base-100/95 backdrop-blur-sm flex items-center justify-center p-4 animate-in fade-in-0 duration-150"
        >
          <div class="w-full max-w-sm rounded-2xl border border-line/80 bg-base-100 p-4 sm:p-5 shadow-xl">
            <div class="flex items-start gap-3">
              <div class="flex h-10 w-10 shrink-0 items-center justify-center rounded-lg bg-warning/10 text-warning">
                <FileText class="h-5 w-5" />
              </div>
              <div class="min-w-0 flex-1">
                <h2 id="quick-publish-leave-title" class="text-base font-bold text-base-content">{{ t('publish.leaveTitle') }}</h2>
                <p class="mt-1 text-sm leading-6 text-base-content/55">{{ t('publish.leaveDescription') }}</p>
              </div>
            </div>

            <div
              v-if="!isEditing && !canSaveDraft"
              class="mt-4 flex items-start gap-2.5 rounded-xl border border-warning/20 bg-warning/10 px-3.5 py-3 text-sm leading-5 text-warning/90"
            >
              <AlertTriangle class="mt-0.5 h-4 w-4 shrink-0" />
              <span>{{ t('publish.draftRequirement') }}</span>
            </div>

            <div class="mt-5 flex flex-col-reverse gap-2 sm:flex-row sm:justify-end">
              <button ref="continueEditingButton" type="button" class="gf-button gf-button-secondary rounded-xl text-xs px-3.5 py-2 transition-all duration-150 hover:bg-base-200/80 active:scale-[0.96]" @click="closeLeavePrompt">
                {{ t('publish.continueEditing') }}
              </button>
              <button
                v-if="!isEditing && canSaveDraft"
                type="button"
                class="gf-button gf-button-primary rounded-xl text-xs px-3.5 py-2 inline-flex items-center gap-1.5 shadow-sm hover:shadow-md hover:brightness-105 active:scale-[0.96] transition-all duration-150 disabled:opacity-50 disabled:cursor-not-allowed disabled:transform-none"
                :disabled="savingDraft"
                @click="saveDraftAndClose"
              >
                <Loader2 v-if="savingDraft" class="h-3.5 w-3.5 animate-spin" />
                <FileText v-else class="h-3.5 w-3.5" />
                {{ savingDraft ? t('common.saving') : t('publish.saveDraft') }}
              </button>
              <button type="button" class="gf-button gf-button-error rounded-xl text-xs px-3.5 py-2 transition-all duration-150 hover:brightness-105 active:scale-[0.96]" @click="discardAndClose">
                {{ t('publish.leaveWithoutSaving') }}
              </button>
            </div>
          </div>
        </div>
      </DialogContent>
    </DialogPortal>
  </DialogRoot>
</template>

<style>
/* 弹层内的编辑器去除生硬的多重外边框，让工具栏与正文完全融入画布 */
.gf-modal-editor {
  display: flex !important;
  flex-direction: column !important;
}
.gf-modal-editor .vditor {
  border: none !important;
  border-radius: 0 !important;
  background-color: transparent !important;
  display: flex !important;
  flex-direction: column !important;
  flex: 1 1 auto !important;
  min-height: 0 !important;
  height: 100% !important;
}
.gf-modal-editor .vditor-content {
  background-color: transparent !important;
  flex: 1 1 auto !important;
  min-height: 120px !important;
  overflow-y: auto !important;
  -webkit-overflow-scrolling: touch !important;
}
.gf-modal-editor .vditor-reset {
  padding: 8px 0 !important;
  background-color: transparent !important;
  min-height: 100px !important;
}
.gf-modal-editor .vditor-toolbar {
  border-top: 1px solid var(--color-line, rgba(0, 0, 0, 0.08)) !important;
  border-bottom: none !important;
  background-color: transparent !important;
  padding-left: 0 !important;
  padding-right: 0 !important;
  order: 2 !important;
  margin-top: auto !important;
}
.gf-modal-editor .vditor-toolbar--pin {
  background-color: var(--color-base-100, #fff) !important;
}
.gf-modal-editor .vditor-content {
  order: 1 !important;
}
.gf-modal-editor .vditor-toolbar__item > .vditor-panel {
  z-index: 100 !important;
  top: auto !important;
  bottom: calc(100% + 8px) !important;
}
.gf-modal-editor .vditor-toolbar__item > .vditor-panel.vditor-panel--arrow:before {
  top: auto !important;
  bottom: -14px !important;
  border-top-color: var(--panel-background-color, #fff) !important;
  border-bottom-color: transparent !important;
}
/* 桌面端短文弹层：emoji 位于工具栏靠右侧（SIMPLE_TOOLBAR），向左对齐展开，防止被右侧容器边界裁切 */
@media (min-width: 641px) {
  .gf-modal-editor .vditor-panel:has(.vditor-emojis),
  .gf-modal-editor .vditor-toolbar__item:has(> [data-type="emoji"]) > .vditor-panel,
  .gf-modal-editor [data-type="emoji"] ~ .vditor-panel {
    right: 0 !important;
    left: auto !important;
    max-width: min(340px, calc(100vw - 32px)) !important;
  }

  .gf-modal-editor .vditor-panel:has(.vditor-emojis).vditor-panel--arrow:before,
  .gf-modal-editor .vditor-toolbar__item:has(> [data-type="emoji"]) > .vditor-panel.vditor-panel--arrow:before,
  .gf-modal-editor [data-type="emoji"] ~ .vditor-panel.vditor-panel--arrow:before {
    left: auto !important;
    right: 12px !important;
  }
}

/* 移动端短文弹层：emoji 位于工具栏最左侧（SIMPLE_MOBILE_TOOLBAR 首项），向右对齐展开，杜绝向左溢出屏幕边界 */
@media (max-width: 640px) {
  .gf-modal-editor .vditor-panel:has(.vditor-emojis),
  .gf-modal-editor .vditor-toolbar__item:has(> [data-type="emoji"]) > .vditor-panel,
  .gf-modal-editor [data-type="emoji"] ~ .vditor-panel {
    left: 0 !important;
    right: auto !important;
    max-width: min(320px, calc(100vw - 32px)) !important;
  }

  .gf-modal-editor .vditor-panel:has(.vditor-emojis).vditor-panel--arrow:before,
  .gf-modal-editor .vditor-toolbar__item:has(> [data-type="emoji"]) > .vditor-panel.vditor-panel--arrow:before,
  .gf-modal-editor [data-type="emoji"] ~ .vditor-panel.vditor-panel--arrow:before {
    left: 10px !important;
    right: auto !important;
  }
}

.gf-modal-editor .vditor-emojis {
  max-height: 160px !important;
}

/* 移动端专属针对性优化：模仿参考截图将工具栏移到正文下方（更符合用户单手持握直觉），正文区弹性占满避免多余空白，单行精简工具，去除悬浮气泡 */
@media (max-width: 640px) {
  .gf-modal-editor {
    flex: 1 1 auto !important;
    min-height: 0 !important;
  }
  .gf-modal-editor .vditor {
    height: 100% !important;
    overflow: visible !important;
  }
  .gf-modal-editor .vditor-content {
    flex: 1 1 auto !important;
    min-height: 140px !important;
  }
  .gf-modal-editor .vditor-toolbar {
    display: flex !important;
    flex-wrap: wrap !important;
    overflow: visible !important;
    gap: 4px !important;
    padding: 6px 0 !important;
    align-items: center !important;
  }
  .gf-modal-editor .vditor-toolbar__item {
    flex: 0 0 auto !important;
    min-width: 36px !important;
    width: 36px !important;
    height: 36px !important;
    margin: 0 !important;
    padding: 0 !important;
  }
  .gf-modal-editor .vditor-toolbar__item .vditor-tooltipped {
    width: 36px !important;
    height: 36px !important;
    min-width: 36px !important;
    max-width: 36px !important;
    padding: 6px !important;
    display: flex !important;
    align-items: center !important;
    justify-content: center !important;
    border-radius: 8px !important;
    box-sizing: border-box !important;
  }
  .gf-modal-editor .vditor-toolbar__item .vditor-tooltipped svg {
    width: 18px !important;
    height: 18px !important;
  }
}

/* 桌面端编辑器给足基础舒适高度 */
@media (min-width: 641px) {
  .gf-modal-editor {
    min-height: 240px;
  }
  .gf-modal-editor .vditor {
    min-height: 240px;
  }
}

/* 移动触控设备上关闭悬浮 tooltip 黑气泡，避免遮挡按钮 */
@media (hover: none) {
  .gf-modal-editor .vditor-toolbar__item .vditor-tooltipped::after,
  .gf-modal-editor .vditor-toolbar__item .vditor-tooltipped::before {
    display: none !important;
  }
}

/* 传图预览横向滑动指示条：多图时清晰可见，触控/鼠标滑动舒适 */
.gf-image-scroll-track {
  scrollbar-width: thin;
  scrollbar-color: color-mix(in oklch, var(--gf-color-base-content) 25%, transparent) transparent;
}

.gf-image-scroll-track::-webkit-scrollbar {
  height: 5px;
}

.gf-image-scroll-track::-webkit-scrollbar-track {
  background: transparent;
  border-radius: 9999px;
}

.gf-image-scroll-track::-webkit-scrollbar-thumb {
  background: color-mix(in oklch, var(--gf-color-base-content) 25%, transparent);
  border-radius: 9999px;
}

.gf-image-scroll-track::-webkit-scrollbar-thumb:hover {
  background: color-mix(in oklch, var(--gf-color-base-content) 45%, transparent);
}

/* @mention 挑选态（issue #590 review）：停靠候选面板参与弹层内 flex 布局时，
 * 压缩编辑器最小高度并钉住面板不收缩，保证候选列表完整落在弹层可视区内可点
 * （弹层主体移动端 overflow-hidden，static 面板此前会被裁切至不可触达） */
.gf-modal-editor.is-mention-picking .vditor-content {
  min-height: 0 !important;
}

.gf-modal-editor.is-mention-picking .gf-mention-panel.is-docked {
  flex-shrink: 0;
  /* Reserve space for the identity row and toolbar in short viewports. */
  max-height: min(234px, 30vh);
}
</style>
