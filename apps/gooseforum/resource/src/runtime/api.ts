import type { AcademyQuery, AcademyReviewQuery, AcademyPage, AcademySelection } from '@gooseforum/client'
import { feedFetch, feedTopicHeaders } from './feed-telemetry'
import type { components, RepostTopicResult, TopicPayload } from '@gooseforum/client'
// CourseSummaryPayload 以别名导入：本文件 1663 行另有一个同名但形状不同的
// CourseSummaryPayload（AI 总结：consensus/keywords/pros/cons），二者同名异物。
// 这里导入的是课程卡片（id/name/ratingAvg/...），故别名为 CourseCatalogItem 避免混淆。
import type { CourseSummaryPayload as CourseCatalogItem, LinkPreview, MentionTarget, ModerationApprovalActionView, ModerationDeletedContentView, ModerationLogListResponse, ModerationReportListResponse, NotificationCategory, NotificationFilter, NotificationListResponse, PostPayload, PostWindowPayload, StickerItem, StickerMarketPack, StickerMarketPackDetail, StickerMarketPage, StickerOfficialPack, UserCardPayload } from '@gooseforum/client'
import { i18n } from './i18n'
import type { ReviewQueueItem } from '@/admin/types'
import { resolveApiMessage } from './api-message'
import { LINK_PREVIEW_REQUEST_LIMIT } from './link-preview'

interface ApiResponse<T> {
  code?: number
  messageCode?: string
  params?: Record<string, unknown>
  result?: T
  data?: T
}

export class ApiResponseError extends Error {
  readonly messageCode?: string
  readonly params?: Record<string, unknown>
  readonly retryAfterSeconds?: number

  constructor(message: string, messageCode?: string, retryAfterSeconds?: number, params?: Record<string, unknown>) {
    super(message)
    this.name = 'ApiResponseError'
    this.messageCode = messageCode
    this.retryAfterSeconds = retryAfterSeconds
    this.params = params
  }
}

export function sensitiveWordsFromError(error: unknown): string[] {
  if (!(error instanceof ApiResponseError)) return []
  const words = Array.isArray(error.params?.words)
    ? error.params.words.filter((word): word is string => typeof word === 'string')
    : []
  const legacyWord = typeof error.params?.word === 'string' ? [error.params.word] : []
  return [...new Set([...words, ...legacyWord].map(word => word.trim()).filter(Boolean))]
}

function rateLimitMessage(data: ApiResponse<unknown>, fallback: string, retryAfterSeconds?: number) {
  return resolveApiMessage({
    ...data,
    params: { ...(data.params ?? {}), retryAfterSeconds },
  }, fallback)
}

function responseMessage(data: ApiResponse<unknown>, fallback: string) {
  return resolveApiMessage(data, fallback)
}

export async function resolveLinkPreviews(urls: readonly string[], signal?: AbortSignal): Promise<LinkPreview[]> {
  const response = await feedFetch('/api/link-previews/resolve', {
    method: 'POST',
    headers: {
      Accept: 'application/json',
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({ urls: urls.slice(0, LINK_PREVIEW_REQUEST_LIMIT) }),
    signal,
  })
  return readApiResponse<LinkPreview[]>(response, t('linkPreview.loadFailed'))
}

// assertHttpOk 供手写 !response.ok 分支使用：HTTP 层失败但 body 是结构化
// {code,messageCode} 信封时抛 ApiResponseError（messageCode 保留给 UI 展示可操作
// 文案），否则保持通用 `HTTP ${status}` 错误。403 permission.emailRequired
// （邮箱验证开启时 pending 账号写拦截，issue #404/#415）即走前者，让注册即发
// 会话的未验证用户看到激活指引而非无差别 HTTP 403。
async function assertHttpOk(response: Response, fallback: string): Promise<void> {
  if (response.ok) {
    return
  }
  const data = await response.json().catch(() => undefined) as ApiResponse<unknown> | undefined
  if (data?.messageCode) {
    throw new ApiResponseError(responseMessage(data, fallback), data.messageCode, undefined, data.params)
  }
  throw new Error(`HTTP ${response.status}`)
}

function t(key: string) {
  return i18n.global.t(key)
}

// 待审成功信封（issue #975）：敏感词转审与 AI 审查转审共用，不暴露触因。
export const PENDING_REVIEW_MESSAGE_CODE = 'content.moderation.pendingReview'
// 发布后检查：内容已保存但暂不公开，正在后台自动检查。
export const CHECKING_MESSAGE_CODE = 'content.moderation.checking'

/** 成功信封携带的审核状态：两种码都表示暂不公开；checking 只在发布后检查时出现。 */
function reviewState(messageCode?: string): { pendingReview: boolean, checking?: true } {
  if (messageCode === CHECKING_MESSAGE_CODE) return { pendingReview: true, checking: true }
  return { pendingReview: messageCode === PENDING_REVIEW_MESSAGE_CODE }
}

/** 内容暂不公开时的本地化提示：正在自动检查，或已提交人工审核。 */
export function pendingReviewMessage(result?: { checking?: boolean }) {
  if (result?.checking) return resolveApiMessage({ messageCode: CHECKING_MESSAGE_CODE }, t('api.checking'))
  return resolveApiMessage({ messageCode: PENDING_REVIEW_MESSAGE_CODE }, t('api.pendingReview'))
}

export async function readApiResponse<T>(response: Response, fallback: string): Promise<T> {
  return (await readApiEnvelope<T>(response, fallback)).result
}

// readApiEnvelope 与 readApiResponse 同语义，额外返回成功信封的 messageCode。
async function readApiEnvelope<T>(response: Response, fallback: string): Promise<{ result: T, messageCode?: string, params?: Record<string, unknown> }> {
  const data = await response.json().catch(() => undefined) as ApiResponse<T> | undefined
  if (response.status === 429) {
    const retryHeader = Number(response.headers.get('Retry-After'))
    const retryAfterSeconds = Number.isFinite(retryHeader) && retryHeader > 0
      ? retryHeader
      : Number(data?.params?.retryAfterSeconds) || undefined
    throw new ApiResponseError(
      data?.messageCode ? rateLimitMessage(data, fallback, retryAfterSeconds) : fallback,
      data?.messageCode,
      retryAfterSeconds,
      { ...(data?.params ?? {}), ...(retryAfterSeconds === undefined ? {} : { retryAfterSeconds }) },
    )
  }
  if (data?.code !== undefined && data.code !== 0) {
    throw new ApiResponseError(responseMessage(data, fallback), data.messageCode, undefined, data.params)
  }
  if (!response.ok) {
    throw new Error(`HTTP ${response.status}`)
  }
  if (!data) {
    throw new Error(fallback)
  }
  return { result: (data.result ?? data.data) as T, messageCode: data.messageCode, params: data.params }
}

async function readApiSuccessMessage(response: Response, successFallback: string, errorFallback: string): Promise<string> {
  // Message-only auth/recovery calls use the same structured HTTP/429 parser as
  // data responses. Never render server result/message text as an error.
  const data = await readApiEnvelope<unknown>(response, errorFallback).catch(error => {
    if (error instanceof ApiResponseError) throw error
    throw new Error(errorFallback)
  })
  return responseMessage(data, successFallback)
}

export interface CreatePostResult {
  id: number
  postNo?: number
  renderedContent: string
  /** 内容已转入人工审核（敏感词或 AI 图文审查），通过前不公开。 */
  pendingReview?: boolean
  /** 发布后检查：正在后台自动检查。 */
  checking?: boolean
}

export interface UpdatePostResult {
  id: number
  postNo?: number
  content: string
  renderedContent: string
  updatedAt: string
  lastEditorId: number
  lastEditedAt: string
  revisionCount: number
  /** 编辑后的内容已转入人工审核，通过前不公开。 */
  pendingReview?: boolean
  /** 发布后检查：正在后台自动检查。 */
  checking?: boolean
}

export interface PostRevisionResult {
  postId: number
  versions: Array<{
    version: number
    editor: PostPayload['author']
    content: string
    renderedHTML: string
    processStatus: number
    createdAt: string
  }>
  hasMore: boolean
  beforeVersion: number
}

export async function getPostRevisions(postId: number, beforeVersion = 0, limit = 20): Promise<PostRevisionResult> {
  const params = new URLSearchParams({
    postId: String(postId),
    limit: String(limit),
  })
  if (beforeVersion > 0) params.set('beforeVersion', String(beforeVersion))
  const response = await feedFetch(`/api/forum/posts/revisions?${params.toString()}`, {
    headers: {
      Accept: 'application/json',
    },
  })
  return readApiResponse<PostRevisionResult>(response, t('api.revisionsLoadFailed'))
}


export async function updatePost(postId: number, content: string): Promise<UpdatePostResult> {
  const response = await feedFetch('/api/forum/posts/update', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({
      postId,
      content,
    }),
  })
  const { result, messageCode } = await readApiEnvelope<UpdatePostResult>(response, t('api.replyUpdateFailed'))
  return { ...result, ...reviewState(messageCode) }
}

export interface DeletePostResult {
  hasChildren: boolean
}

export async function deletePost(postId: number): Promise<DeletePostResult> {
  const response = await feedFetch('/api/forum/posts/delete', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({
      postId,
    }),
  })
  return readApiResponse<DeletePostResult>(response, t('api.replyDeleteFailed'))
}

export async function deleteTopic(topicId: number): Promise<boolean> {
  const response = await feedFetch('/api/forum/topics/delete', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({
      topicId,
    }),
  })
  return readApiResponse<boolean>(response, t('api.topicDeleteFailed'))
}

export type DeletedContentType = 'topic' | 'post'

export interface DeletedContentItem {
  id: number
  contentType: DeletedContentType
  title?: string
  excerpt?: string
  topicId?: number
  postNo?: number
  visibility: string
  retention: string
  deletedAt: string
  canRestore: boolean
  canPermanent: boolean
  hasReplies?: boolean
}

export interface DeletedContentListResult {
  items: DeletedContentItem[]
  hasMore: boolean
  nextCursorId: number
}

export async function getDeletedContent(contentType: DeletedContentType, cursorId = 0, limit = 20): Promise<DeletedContentListResult> {
  const params = new URLSearchParams({
    contentType,
    limit: String(limit),
  })
  if (cursorId > 0) params.set('cursorId', String(cursorId))

  const response = await feedFetch(`/api/forum/user/deleted-content?${params.toString()}`, {
    headers: {
      Accept: 'application/json',
    },
  })
  return readApiResponse<DeletedContentListResult>(response, t('api.deletedContentLoadFailed'))
}

export async function restoreDeletedContent(contentType: DeletedContentType, contentId: number): Promise<boolean> {
  const response = await feedFetch('/api/forum/user/content-restore', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({
      contentType,
      contentId,
    }),
  })
  return readApiResponse<boolean>(response, t('api.contentRestoreFailed'))
}

export async function purgeDeletedContent(contentType: DeletedContentType, contentId: number): Promise<boolean> {
  const response = await feedFetch('/api/forum/user/content-purge', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({
      contentType,
      contentId,
      reason: 'user_purge',
    }),
  })
  return readApiResponse<boolean>(response, t('api.contentPurgeFailed'))
}

/** 删除生命周期埋点（PRD R14）：前端点击/确认类事件上报。 */
export async function reportContentEvent(eventType: 'content_delete_clicked' | 'content_delete_confirmed', contentType: DeletedContentType, contentId: number): Promise<boolean> {
  const response = await feedFetch('/api/forum/user/content-event', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({
      eventType,
      contentType,
      contentId,
    }),
  })
  return readApiResponse<boolean>(response, t('api.operationFailed'))
}

export interface MyContentItem {
  processStatus: number
  revisionId: number
  reviewReason?: string
  hasPublishedVersion: boolean
  content: string
  images: string[]
  /** 最新被拒版本是否仍可申诉（#1114），与提交接口同一规则。 */
  canAppeal?: boolean
  /** 最新版本已提交的申诉；未申诉为 null。 */
  appeal?: OwnerAppeal | null
  id: number
  contentType: DeletedContentType
  title: string
  excerpt?: string
  topicId?: number
  postNo?: number
  createdAt: string
}

export interface MyContentListResult {
  items: MyContentItem[]
  hasMore: boolean
  nextCursorId: number
}

/** 我的内容列表（PRD R9）：本人仍公开的内容/回复，供批量删除。 */
export async function getMyContent(contentType: DeletedContentType, cursorId = 0, limit = 20): Promise<MyContentListResult> {
  const params = new URLSearchParams({ contentType, limit: String(limit) })
  if (cursorId > 0) params.set('cursorId', String(cursorId))
  const response = await feedFetch(`/api/forum/user/my-content?${params.toString()}`, {
    headers: { Accept: 'application/json' },
  })
  return readApiResponse<MyContentListResult>(response, t('api.deletedContentLoadFailed'))
}

export interface BatchDeleteResultItem {
  contentId: number
  success: boolean
  message?: string
}

export interface BatchDeleteContentResult {
  succeeded: number
  failed: number
  results: BatchDeleteResultItem[]
}

/** 批量删除本人内容（PRD R9）：超过频率阈值时后端要求二次确认。
 * force=true 时后端强制校验当前用户密码，防止账号被盗后无脑清空内容。 */
export async function batchDeleteContent(
  contentType: DeletedContentType,
  contentIds: number[],
  force = false,
  password = '',
): Promise<BatchDeleteContentResult> {
  const response = await feedFetch('/api/forum/user/content-batch-delete', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ contentType, contentIds, force, password }),
  })
  return readApiResponse<BatchDeleteContentResult>(response, t('api.topicDeleteFailed'))
}

/** 注销账号（PRD R10）：mode=anonymize 保留内容匿名化；mode=delete 先删除全部内容再注销。
 * 注销不可逆，后端强制校验当前密码。 */
export async function closeAccount(mode: 'anonymize' | 'delete', password: string): Promise<boolean> {
  const response = await feedFetch('/api/forum/user/account-close', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ mode, password }),
  })
  return readApiResponse<boolean>(response, t('api.operationFailed'))
}

/** 退出登录并吊销当前会话。 */
export async function logout(): Promise<boolean> {
  window.dispatchEvent(new Event('goose:session-cleared'))
  const response = await feedFetch('/api/logout', { method: 'POST' })
  return readApiResponse<boolean>(response, t('api.operationFailed'))
}

export interface PostWindowInput {
  topicId: number
  anchorPostId?: number
  anchorPostNo?: number
  beforePostNo?: number
  afterPostNo?: number
  limit?: number
}

export async function getPostWindow(input: PostWindowInput): Promise<PostWindowPayload> {
  const params = new URLSearchParams({
    topicId: String(input.topicId),
  })
  if (input.anchorPostId) params.set('anchorPostId', String(input.anchorPostId))
  if (input.anchorPostNo) params.set('anchorPostNo', String(input.anchorPostNo))
  if (input.beforePostNo) params.set('beforePostNo', String(input.beforePostNo))
  if (input.afterPostNo) params.set('afterPostNo', String(input.afterPostNo))
  if (input.limit) params.set('limit', String(input.limit))

  const response = await feedFetch(`/api/forum/posts/window?${params.toString()}`, {
    headers: {
      Accept: 'application/json',
    },
  })
  return readApiResponse<PostWindowPayload>(response, t('api.repliesLoadFailed'))
}

/** Dedicated mention candidates include enabled bot personas without changing human search. */
export async function getMentionTargets(query: string, signal?: AbortSignal): Promise<MentionTarget[]> {
  const params = new URLSearchParams({ q: query, limit: '20' })
  const response = await fetch(`/api/forum/mention-targets?${params.toString()}`, {
    headers: { Accept: 'application/json' },
    signal,
  })
  const targets = await readApiResponse<MentionTarget[]>(response, t('api.searchUsersFailed'))
  return Array.isArray(targets) ? targets : []
}

/** 启用表情包列表（编辑器选择面板，MADR 0030）：公开只读，仅启用项、按 sortOrder 排序。 */
export async function getForumStickers(): Promise<StickerItem[]> {
  const response = await feedFetch('/api/forum/stickers', {
    headers: {
      Accept: 'application/json',
    },
  })
  const stickers = await readApiResponse<StickerItem[]>(response, t('api.stickersLoadFailed'))
  return Array.isArray(stickers) ? stickers : []
}

/** Official pack names and covers in the order administrators chose; only packs with enabled stickers. */
export async function getForumStickerPacks(): Promise<StickerOfficialPack[]> {
  const response = await feedFetch('/api/forum/sticker-packs', { headers: { Accept: 'application/json' } })
  const packs = await readApiResponse<StickerOfficialPack[]>(response, t('api.stickersLoadFailed'))
  return Array.isArray(packs) ? packs : []
}

/** Resolve shared tokens without enumerating anyone's private sticker library. */
export async function resolveForumStickers(names: string[]): Promise<StickerItem[]> {
  const response = await feedFetch('/api/forum/stickers/resolve', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', Accept: 'application/json' },
    body: JSON.stringify({ names }),
  })
  const items = await readApiResponse<StickerItem[]>(response, t('api.stickersLoadFailed'))
  return Array.isArray(items) ? items : []
}

/** Save a shared sticker to the viewer's personal library; saving again is a no-op. */
export async function saveMySticker(stickerName: string): Promise<StickerItem> {
  const response = await feedFetch('/api/forum/my-sticker-save', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', Accept: 'application/json' },
    body: JSON.stringify({ stickerName }),
  })
  return readApiResponse<StickerItem>(response, t('stickers.saveFailed'))
}

/** The viewer's private sticker library in saved order, including pending uploads. */
export async function getMyStickers(): Promise<StickerItem[]> {
  const response = await feedFetch('/api/forum/my-stickers', { headers: { Accept: 'application/json' } })
  const items = await readApiResponse<StickerItem[]>(response, t('api.stickersLoadFailed'))
  return Array.isArray(items) ? items : []
}

/**
 * Add an uploaded image (fileName from /file/img-upload) or relabel a member.
 * Uploads stay pending until review approves them.
 */
export async function saveMyStickerEntry(request: { stickerName?: string, fileName?: string, displayName?: string }): Promise<StickerItem> {
  const response = await feedFetch('/api/forum/my-sticker-save', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', Accept: 'application/json' },
    body: JSON.stringify(request),
  })
  return readApiResponse<StickerItem>(response, t('stickers.saveFailed'))
}

/** Remove a membership; the asset and anything already sent stay intact. */
export async function deleteMySticker(name: string): Promise<void> {
  const response = await feedFetch('/api/forum/my-sticker-delete', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', Accept: 'application/json' },
    body: JSON.stringify({ name }),
  })
  await readApiResponse<boolean>(response, t('stickers.mine.actionFailed'))
}

/** Full membership order; a stale list fails instead of dropping concurrent changes. */
export async function orderMyStickers(names: string[]): Promise<void> {
  const response = await feedFetch('/api/forum/my-stickers-order', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', Accept: 'application/json' },
    body: JSON.stringify({ names }),
  })
  await readApiResponse<boolean>(response, t('stickers.mine.actionFailed'))
}

/** Published market packs (issue #1429); browsing needs no account. */
export async function getStickerMarket(query: { topic?: string, page?: number, pageSize?: number } = {}): Promise<StickerMarketPage> {
  const params = new URLSearchParams()
  if (query.topic) params.set('topic', query.topic)
  if (query.page) params.set('page', String(query.page))
  if (query.pageSize) params.set('pageSize', String(query.pageSize))
  const search = params.toString()
  const response = await feedFetch(`/api/forum/sticker-market${search ? `?${search}` : ''}`, { headers: { Accept: 'application/json' } })
  return readApiResponse<StickerMarketPage>(response, t('api.stickersLoadFailed'))
}

export async function getStickerMarketPack(id: number): Promise<StickerMarketPackDetail> {
  const response = await feedFetch(`/api/forum/sticker-market/pack?id=${encodeURIComponent(id)}`, { headers: { Accept: 'application/json' } })
  return readApiResponse<StickerMarketPackDetail>(response, t('api.stickersLoadFailed'))
}

/** The viewer's subscribed packs, synchronized across devices. */
export async function getMyStickerPacks(): Promise<StickerMarketPack[]> {
  const response = await feedFetch('/api/forum/my-sticker-packs', { headers: { Accept: 'application/json' } })
  const packs = await readApiResponse<StickerMarketPack[]>(response, t('api.stickersLoadFailed'))
  return Array.isArray(packs) ? packs : []
}

export async function saveMyStickerPack(packId: number): Promise<StickerMarketPack> {
  const response = await feedFetch('/api/forum/my-sticker-pack-save', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', Accept: 'application/json' },
    body: JSON.stringify({ packId }),
  })
  return readApiResponse<StickerMarketPack>(response, t('stickers.packActionFailed'))
}

export async function deleteMyStickerPack(packId: number): Promise<void> {
  const response = await feedFetch('/api/forum/my-sticker-pack-delete', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', Accept: 'application/json' },
    body: JSON.stringify({ packId }),
  })
  await readApiResponse<boolean>(response, t('stickers.packActionFailed'))
}

export async function likeTopic(id: number, action: 1 | 2, topic?: TopicPayload): Promise<boolean> {
  const response = await feedFetch('/api/forum/topics/like', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      ...(topic ? feedTopicHeaders(topic) : {}),
    },
    body: JSON.stringify({
      topicId: id,
      action,
    }),
  })
  return readApiResponse<boolean>(response, t('api.likeFailed'))
}

export async function bookmarkTopic(id: number, action: 1 | 2, topic?: TopicPayload): Promise<boolean> {
  const response = await feedFetch('/api/forum/topics/bookmark', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      ...(topic ? feedTopicHeaders(topic) : {}),
    },
    body: JSON.stringify({
      topicId: id,
      action,
    }),
  })
  return readApiResponse<boolean>(response, t('api.bookmarkFailed'))
}

export async function repostTopic(id: number, action: 1 | 2, topic?: TopicPayload): Promise<RepostTopicResult> {
  const response = await feedFetch('/api/forum/topics/repost', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      ...(topic ? feedTopicHeaders(topic) : {}),
    },
    body: JSON.stringify({
      topicId: id,
      action,
    }),
  })
  return readApiResponse<RepostTopicResult>(response, t('api.repostFailed'))
}

export async function bookmarkCourse(courseId: number, action: 1 | 2): Promise<boolean> {
  const response = await feedFetch('/api/forum/courses/bookmark', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({
      courseId,
      action,
    }),
  })
  return readApiResponse<boolean>(response, t('api.bookmarkFailed'))
}

export async function watchTopic(id: number, action: 1 | 2): Promise<boolean> {
  const response = await feedFetch('/api/forum/topics/watch', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({
      topicId: id,
      action,
    }),
  })
  return readApiResponse<boolean>(response, t('api.watchFailed'))
}

export async function likePost(postId: number, action: 1 | 2): Promise<boolean> {
  const response = await feedFetch('/api/forum/posts/like', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({
      postId,
      action,
    }),
  })
  return readApiResponse<boolean>(response, t('api.likeFailed'))
}

export async function bookmarkPost(postId: number, action: 1 | 2): Promise<boolean> {
  const response = await feedFetch('/api/forum/posts/bookmark', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({
      postId,
      action,
    }),
  })
  return readApiResponse<boolean>(response, t('api.bookmarkFailed'))
}

export interface PostSolutionResult {
  topicId: number
  solved: boolean
}

export async function setPostSolution(postId: number, solved: boolean): Promise<PostSolutionResult> {
  const response = await fetch('/api/forum/posts/solution', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ postId, solved }),
  })
  const result = await readApiResponse<PostSolutionResult>(response, t('questionStatus.failed'))
  if (!result || typeof result.topicId !== 'number' || typeof result.solved !== 'boolean') throw new Error(t('questionStatus.failed'))
  return result
}

export async function updateTopicAgentReplies(topicId: number, agentRepliesDisabled: boolean): Promise<boolean> {
  const response = await fetch('/api/forum/topics/agent-replies', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ topicId, agentRepliesDisabled }),
  })
  return readApiResponse<boolean>(response, t('publish.saveFailed'))
}

export async function updateModerationTopicStatus(id: number, action: 'ban' | 'unban'): Promise<boolean> {
  const response = await feedFetch('/api/forum/moderation/topic-status', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({ topicId: id, action }),
  })
  return readApiResponse<boolean>(response, t('api.moderationActionFailed'))
}

export async function submitReport(targetType: 'topic' | 'post', targetId: number, reason: string, note: string): Promise<boolean> {
  const response = await feedFetch('/api/forum/report', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({ targetType, targetId, reason, note }),
  })
  return readApiResponse<boolean>(response, t('api.reportFailed'))
}

export async function updateModerationPostStatus(id: number, action: 'ban' | 'unban'): Promise<boolean> {
  const response = await feedFetch('/api/forum/moderation/post-status', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({ postId: id, action }),
  })
  return readApiResponse<boolean>(response, t('api.moderationActionFailed'))
}

export async function fetchModerationReports(cursor = 0, pageSize = 20, status = 'open'): Promise<ModerationReportListResponse> {
  const response = await feedFetch('/api/forum/moderation/reports', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({ cursor, pageSize, status }),
  })
  return readApiResponse<ModerationReportListResponse>(response, t('api.moderationReportsFailed'))
}

export type AppealItem = components['schemas']['ModerationAppealItem']
export type AppealStatus = AppealItem['status']
export type OwnerAppeal = components['schemas']['ModerationAppealOwnerSummary']

export async function fetchContentAppeals(kind: 'topic' | 'post', id: number): Promise<components['schemas']['ModerationAppealHistoryResult']> {
  const response = await feedFetch(`/api/forum/content/appeals?${new URLSearchParams({ kind, id: String(id) })}`, { headers: { Accept: 'application/json' } })
  return readApiResponse(response, t('appeals.queue.loadFailed'))
}

export async function submitContentAppeal(kind: 'topic' | 'post', id: number, revisionId: number, reason: string): Promise<unknown> {
  const response = await feedFetch('/api/forum/content/appeals', {
    method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ kind, id, revisionId, reason }),
  })
  return readApiResponse(response, t('appeals.submitFailed'))
}

export async function fetchModerationAppeals(status: AppealStatus, page = 1, pageSize = 20): Promise<components['schemas']['ModerationAppealQueueResult']> {
  const response = await feedFetch('/api/forum/moderation/appeals', {
    method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ status, page, pageSize }),
  })
  return readApiResponse(response, t('appeals.queue.loadFailed'))
}

export async function moderationAppealAction(id: number, approve: boolean, reason: string): Promise<unknown> {
  const response = await feedFetch('/api/forum/moderation/appeal-action', {
    method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ id, approve, reason }),
  })
  return readApiResponse(response, t('appeals.queue.actionFailed'))
}

// 前台版主工作台待审队列（issue #975）：与后台审核队列同形，按版主管辖分类收窄。
export interface ModerationReviewQueueResult {
  items: ReviewQueueItem[]
  total: number
  page: number
  pageSize: number
}

export async function fetchModerationReviewQueue(kind: 'topic' | 'post', page = 1, pageSize = 20): Promise<ModerationReviewQueueResult> {
  const response = await feedFetch('/api/forum/moderation/review-queue', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ kind, page, pageSize }),
  })
  return readApiResponse<ModerationReviewQueueResult>(response, t('moderation.review.loadFailed'))
}

export async function moderationReviewAction(kind: 'topic' | 'post', id: number, approve: boolean, revisionId = 0, reason = ''): Promise<unknown> {
  const response = await feedFetch('/api/forum/moderation/review-action', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ kind, id, approve, revisionId, ...(reason ? { reason } : {}) }),
  })
  return readApiResponse<unknown>(response, t('moderation.review.actionFailed'))
}

export async function updateModerationReportStatus(id: number, action: 'ban' | 'resolve' | 'reject' | 'show'): Promise<boolean> {
  const response = await feedFetch('/api/forum/moderation/report-status', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({ id, action }),
  })
  return readApiResponse<boolean>(response, t('api.moderationActionFailed'))
}

// 快捷审批确认页（issue #1049）：token 只放在 POST body；preview 只读，execute 按当前
// 登录会话重新校验权限后执行，非 ready 状态原样返回且不产生变更。
export async function previewModerationApprovalAction(token: string): Promise<ModerationApprovalActionView> {
  return postModerationApprovalAction('/api/forum/moderation/approval-action/preview', token)
}

/** reason 只用于申诉复核：驳回必填，作者会看到。 */
export async function executeModerationApprovalAction(token: string, reason = ''): Promise<ModerationApprovalActionView> {
  return postModerationApprovalAction('/api/forum/moderation/approval-action/execute', token, reason)
}

async function postModerationApprovalAction(url: string, token: string, reason = ''): Promise<ModerationApprovalActionView> {
  const response = await fetch(url, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
    },
    body: JSON.stringify(reason ? { token, reason } : { token }),
  })
  return readApiResponse<ModerationApprovalActionView>(response, t('api.moderationActionFailed'))
}

export async function fetchModerationLogs(cursor = 0, pageSize = 20): Promise<ModerationLogListResponse> {
  const response = await feedFetch('/api/forum/moderation/logs', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({ cursor, pageSize }),
  })
  return readApiResponse<ModerationLogListResponse>(response, t('api.moderationLogsFailed'))
}

/** 版主查看已删除内容原文（PRD R7）：必须提供理由，每次查看都会记审计日志。 */
export async function viewDeletedContent(contentType: 'topic' | 'post', contentId: number, reason: string): Promise<ModerationDeletedContentView> {
  const response = await feedFetch('/api/forum/moderation/view-deleted-content', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({ contentType, contentId, reason }),
  })
  return readApiResponse<ModerationDeletedContentView>(response, t('api.moderationActionFailed'))
}

export async function markAllNotificationsRead(): Promise<boolean> {
  const response = await feedFetch('/api/forum/notification/mark-all-read', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
    },
  })
  return readApiResponse<boolean>(response, t('api.markReadFailed'))
}

export async function markNotificationRead(notificationId: number): Promise<boolean> {
  const response = await feedFetch('/api/forum/notification/mark-read', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({ notificationId }),
    keepalive: true,
  })
  return readApiResponse<boolean>(response, t('api.markReadFailed'))
}

export async function fetchNotifications(filter: NotificationFilter | 'delivery', cursor = 0, limit = 20, category: NotificationCategory = 'all'): Promise<NotificationListResponse> {
  const params = new URLSearchParams({
    filter,
    category,
    cursor: String(cursor),
    limit: String(limit),
  })
  const response = await feedFetch(`/api/forum/notifications?${params.toString()}`, {
    cache: filter === 'delivery' ? 'no-store' : undefined,
    headers: {
      Accept: 'application/json',
    },
  })
  return readApiResponse<NotificationListResponse>(response, t('api.notificationsLoadFailed'))
}

export async function getUserCard(userId: number): Promise<UserCardPayload> {
  const response = await feedFetch(`/api/user-card?userId=${encodeURIComponent(String(userId))}`, {
    headers: {
      Accept: 'application/json',
    },
  })
  if (!response.ok) {
    throw new Error(`HTTP ${response.status}`)
  }

  const data = (await response.json()) as ApiResponse<UserCardPayload>
  if (data.code !== undefined && data.code !== 0) {
    throw new Error(responseMessage(data, t('api.userLoadFailed')))
  }

  const result = data.result ?? data.data
  if (!result) {
    throw new Error(t('api.userEmpty'))
  }
  return result
}

export type FollowUserResult = components['schemas']['FollowUserResult']

export async function followUser(userId: number, isFollowing: boolean): Promise<FollowUserResult> {
  const response = await feedFetch('/api/forum/follow-user', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({
      id: userId,
      action: isFollowing ? 2 : 1,
    }),
  })
  await assertHttpOk(response, t('api.followFailed'))

  const data = (await response.json()) as ApiResponse<FollowUserResult>
  if (data.code !== undefined && data.code !== 0) {
    throw new Error(responseMessage(data, t('api.followFailed')))
  }
  // 服务端返回动作执行后的真实状态（issue #1320）；旧服务端的裸 true 回退为乐观值。
  const result = data.result ?? data.data
  if (!result || typeof result !== 'object') {
    return { isFollowing: !isFollowing, isMutualFollowing: false }
  }
  return { isFollowing: Boolean(result.isFollowing), isMutualFollowing: Boolean(result.isMutualFollowing) }
}

export interface SubmitTopicInput {
 identity?: 'member' | 'persona'
  topicId: number
  title: string
  content: string
  categoryId: number[]
  topicStatus: 0 | 1
  agentRepliesDisabled?: boolean
  website?: string
  captchaId?: string
  captchaCode?: string
  contentType?: 0 | 1 | 2 | 3 // 0=regular, 1=question, 2=thought, 3=article
  images?: string[]
  quoteTopicId?: number
}

export async function submitTopic(topic: SubmitTopicInput): Promise<number> {
  return (await submitTopicResult(topic)).id
}

export interface SubmitTopicResult {
  id: number
  /** 话题已转入人工审核（敏感词或 AI 图文审查），通过前不公开。 */
  pendingReview: boolean
  /** 发布后检查：正在后台自动检查。 */
  checking?: boolean
}

export async function submitTopicResult(topic: SubmitTopicInput): Promise<SubmitTopicResult> {
  let response: Response
  try {
    response = await feedFetch('/api/forum/topics/write', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
      },
      body: JSON.stringify(topic),
    })
  } catch {
    throw new Error(t('api.topicSaveFailed'))
  }
  if (response.status === 429) {
    return { id: await readApiResponse<number>(response, t('api.topicSaveFailed')), pendingReview: false }
  }
  await assertHttpOk(response, t('api.topicSaveFailed'))

  const data = (await response.json()) as ApiResponse<number>
  if (data.code !== undefined && data.code !== 0) {
    throw new ApiResponseError(responseMessage(data, t('api.topicSaveFailed')), data.messageCode, undefined, data.params)
  }
  return { id: data.result ?? data.data ?? topic.topicId, ...reviewState(data.messageCode) }
}

export async function createPost(topicId: number, content: string, replyToPostId = 0, extra?: { captchaId?: string, captchaCode?: string, website?: string, isAnonymous?: boolean, identity?: 'member' | 'persona' }): Promise<CreatePostResult | number | boolean> {
  const response = await feedFetch('/api/forum/posts/create', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({
      topicId,
      content,
      replyToPostId,
      ...(extra ?? {}),
    }),
  })
  const { result, messageCode } = await readApiEnvelope<CreatePostResult | number | boolean>(response, t('api.replyFailed'))
  const review = reviewState(messageCode)
  if (review.pendingReview && typeof result === 'object' && result !== null) {
    return { ...result, ...review }
  }
  return result
}

export async function uploadImage(file: File): Promise<string> {
  const initResponse = await feedFetch('/file/img-upload/init', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ filename: file.name, contentType: file.type, size: file.size }),
  })
  const init = await readApiResponse<ImageUploadInitResult>(initResponse, t('api.imageUploadFailed'))
  if (init.mode === 'proxy') return uploadImageThroughServer(file)
  if (init.mode !== 'direct' || !init.name || !init.upload?.url || init.upload.method !== 'POST') {
    if (init.name) await abortDirectImageUpload(init.name)
    throw new Error(t('api.imageUploadEmpty'))
  }

  const formData = new FormData()
  for (const [key, value] of Object.entries(init.upload.fields || {})) formData.append(key, value)
  formData.append('file', file, file.name)
  let uploadResponse: Response
  try {
    uploadResponse = await feedFetch(init.upload.url, { method: 'POST', body: formData })
  } catch (uploadError) {
    try {
      return await completeDirectImageUpload(init.name)
    } catch {
      // 对象请求可能仍在途；服务端会安全过期未完成的直传对象。
      throw uploadError
    }
  }
  if (!uploadResponse.ok) {
    await abortDirectImageUpload(init.name)
    throw new Error(`HTTP ${uploadResponse.status}`)
  }
  try {
    return await completeDirectImageUpload(init.name)
  } catch (error) {
    if (!isTransientUploadError(error)) await abortDirectImageUpload(init.name)
    throw error
  }
}

interface ImageUploadInitResult {
  mode: 'proxy' | 'direct'
  name?: string
  upload?: {
    url: string
    method: string
    fields: Record<string, string>
    expiresAt: string
  }
}

// uploadImageThroughServer 走服务端代理 multipart 上传（本地存储提供方）。
async function uploadImageThroughServer(file: File): Promise<string> {
  const formData = new FormData()
  formData.append('file', file)
  const response = await feedFetch('/file/img-upload', {
    method: 'POST',
    body: formData,
  })
  const result = await readApiResponse<{ url: string }>(response, t('api.imageUploadFailed'))
  if (!result?.url) {
    throw new Error(t('api.imageUploadEmpty'))
  }
  return result.url
}

// completeDirectImageUpload 在浏览器直传对象后发布图片；瞬时错误重试一次。
async function completeDirectImageUpload(name: string): Promise<string> {
  const complete = async () => {
    const response = await feedFetch('/file/img-upload/complete', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ name }),
    })
    const result = await readApiResponse<{ url: string }>(response, t('api.imageUploadFailed'))
    if (!result?.url) throw new Error(t('api.imageUploadEmpty'))
    return result.url
  }
  try {
    return await complete()
  } catch (error) {
    if (!isTransientUploadError(error)) throw error
    return complete()
  }
}

function isTransientUploadError(error: unknown) {
  // 网络错误（TypeError）与 HTTP 5xx（readApiResponse 抛出的裸 Error）视为瞬时错误；
  // 业务失败（ApiResponseError，HTTP 200 + code 1）不重试。
  return error instanceof TypeError || (error instanceof Error && /^HTTP 5\d\d/.test(error.message))
}

// abortDirectImageUpload 取消未完成的直传对象；失败可忽略（服务端清理任务兜底）。
async function abortDirectImageUpload(name: string) {
  try {
    await feedFetch('/file/img-upload/abort', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ name }),
    })
  } catch {
    // 过期的待发布对象也会被服务端清理任务移除。
  }
}

export interface ChatMessagePayload {
  forwarded?: import('@gooseforum/client').ChatForwardBundle
  id: number
  senderId: number
  content: string
  msgType: number
  isRead: number
  createdAt: string
  isSelf: boolean
}

export interface ChatMessagesResponse {
  list: ChatMessagePayload[]
  hasMoreBefore: boolean
  hasMoreAfter: boolean
  nextBeforeId: number
  latestId: number
}

export interface ChatMessagesInput {
  convId: number
  beforeId?: number
  afterId?: number
  limit?: number
}

export async function getChatMessages(input: ChatMessagesInput): Promise<ChatMessagesResponse> {
  const response = await feedFetch('/api/forum/chat/messages', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({
      convId: input.convId,
      beforeId: input.beforeId || 0,
      afterId: input.afterId || 0,
      limit: input.limit || 30,
    }),
  })
  if (!response.ok) {
    throw new Error(`HTTP ${response.status}`)
  }

  const data = (await response.json()) as ApiResponse<ChatMessagesResponse>
  if (data.code !== undefined && data.code !== 0) {
    throw new Error(responseMessage(data, t('api.messagesLoadFailed')))
  }
  const result = data.result ?? data.data
  return {
    list: result?.list ?? [],
    hasMoreBefore: Boolean(result?.hasMoreBefore),
    hasMoreAfter: Boolean(result?.hasMoreAfter),
    nextBeforeId: result?.nextBeforeId ?? 0,
    latestId: result?.latestId ?? 0,
  }
}

export async function sendChatMessage(peerId: number, content: string): Promise<number> {
  const response = await feedFetch('/api/forum/chat/send', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({ peerId, content, msgType: 1 }),
  })
  await assertHttpOk(response, t('api.sendFailed'))

  const data = (await response.json()) as ApiResponse<{ convId: number }>
  if (data.code !== undefined && data.code !== 0) {
    throw new ApiResponseError(responseMessage(data, t('api.sendFailed')), data.messageCode, undefined, data.params)
  }
  return data.result?.convId ?? data.data?.convId ?? 0
}

export async function markChatRead(convId: number): Promise<boolean> {
  const response = await feedFetch('/api/forum/chat/mark-read', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({ convId }),
  })
  await assertHttpOk(response, t('api.markReadFailed'))

  const data = (await response.json()) as ApiResponse<boolean>
  if (data.code !== undefined && data.code !== 0) {
    throw new Error(responseMessage(data, t('api.markReadFailed')))
  }
  return data.result ?? data.data ?? true
}

export interface SaveUserInfoInput {
  nickname: string
  locale?: string
  bio: string
  signature: string
  website: string
  websiteName: string
  externalInformation: Record<string, { link?: string }>
}

export async function saveUserInfo(input: SaveUserInfoInput): Promise<boolean> {
  const response = await feedFetch('/api/set-user-info', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
    },
    body: JSON.stringify(input),
  })
  await readApiResponse<unknown>(response, t('api.profileSaveFailed'))
  return true
}

export async function saveUserProfileCover(profileCoverUrl: string): Promise<boolean> {
  const response = await feedFetch('/api/set-user-profile-cover', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({ profileCoverUrl }),
  })
  await readApiResponse<unknown>(response, t('api.coverSaveFailed'))
  return true
}

export async function savePresetAvatar(avatarUrl: string): Promise<string> {
  const response = await feedFetch('/api/set-preset-avatar', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({ avatarUrl }),
  })
  const result = await readApiResponse<{ avatarUrl?: string }>(response, t('api.avatarPresetFailed'))
  if (!result.avatarUrl) throw new Error(t('api.avatarPresetEmpty'))
  return result.avatarUrl
}

export async function displayBadges(badgeCodes: string[]): Promise<boolean> {
  const response = await feedFetch('/api/display-badges', {
    method: 'POST', headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ badgeCodes }),
  })
  await readApiResponse<unknown>(response, t('api.badgeWearFailed'))
  return true
}

export async function wearBadge(badgeCode: string): Promise<boolean> {
  const response = await feedFetch('/api/wear-badge', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({ badgeCode }),
  })
  await readApiResponse<unknown>(response, t('api.badgeWearFailed'))
  return true
}

export async function saveUserEmail(email: string, password: string): Promise<string | undefined> {
  const response = await feedFetch('/api/set-user-email', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({ email, password }),
  })
  return (await readApiEnvelope<unknown>(response, t('api.emailSaveFailed'))).messageCode
}

export type ActivationStatus = components['schemas']['ActivationStatus']

export async function getActivationStatus(signal?: AbortSignal): Promise<ActivationStatus> {
  const response = await feedFetch('/api/resend-activation-email', { signal, cache: 'no-store' })
  return readApiResponse<ActivationStatus>(response, t('api.activationEmailSendFailed'))
}

export async function resendActivationEmail(): Promise<string> {
  const response = await feedFetch('/api/resend-activation-email', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
    },
  })
  return readApiSuccessMessage(response, t('settings.status.activationEmailSent'), t('api.activationEmailSendFailed'))
}

export async function saveUserName(username: string): Promise<boolean> {
  const response = await feedFetch('/api/set-user-name', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({ username }),
  })
  await readApiResponse<unknown>(response, t('api.usernameSaveFailed'))
  return true
}

export async function changePassword(oldPassword: string, newPassword: string): Promise<boolean> {
  const response = await feedFetch('/api/change-password', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({ oldPassword, newPassword }),
  })
  await readApiResponse<unknown>(response, t('api.passwordChangeFailed'))
  return true
}

// setPassword 为无邮箱 OAuth 绑定账号首次设置密码（issue #530，免旧密码）。
// 成功即全端会话吊销，调用方必须引导重新登录。
export async function setPassword(newPassword: string): Promise<boolean> {
  const response = await feedFetch('/api/set-password', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({ newPassword }),
  })
  await readApiResponse<unknown>(response, t('api.passwordChangeFailed'))
  return true
}

export async function uploadAvatar(avatar: Blob | Blob[], agentId?: number): Promise<string> {
  const formData = new FormData()
  if (agentId !== undefined) formData.append('agentId', String(agentId))
  const avatars = Array.isArray(avatar) ? avatar : [avatar]
  const fields = ['avatar', 'avatarMedium']
  const filenames = ['avatar.webp', 'avatar_medium.webp']
  avatars.slice(0, 2).forEach((item, index) => {
    formData.append(fields[index], item, item instanceof File ? item.name : filenames[index])
  })
  const response = await feedFetch('/api/upload-avatar', {
    method: 'POST',
    body: formData,
  })
  const result = await readApiResponse<string | { avatarUrl?: string; url?: string }>(response, t('api.avatarUploadFailed'))
  if (typeof result === 'string') return result
  const url = result.avatarUrl || result.url
  if (!url) throw new Error(t('api.avatarUploadEmpty'))
  return url
}

// uploadImageFile 上传一张通用图片（个人资料封面等），
// 复用 /file/img-upload 的权限、类型与大小校验。
export async function uploadImageFile(file: Blob, filename: string): Promise<string> {
  const formData = new FormData()
  formData.append('file', file, filename)
  const response = await feedFetch('/file/img-upload', {
    method: 'POST',
    body: formData,
  })
  const result = await readApiResponse<string | { url?: string }>(response, t('api.imageUploadFailed'))
  if (typeof result === 'string') return result
  const url = result.url
  if (!url) throw new Error(t('api.imageUploadEmpty'))
  return url
}

export interface OAuthBindingPayload {
  bound: boolean
  provider?: string
  createdAt?: string
  updatedAt?: string
}

export type OAuthBindingsPayload = Record<string, OAuthBindingPayload>

export async function getOAuthBindings(): Promise<OAuthBindingsPayload> {
  const response = await feedFetch('/api/oauth/bindings', {
    headers: {
      Accept: 'application/json',
    },
  })
  return readApiResponse<OAuthBindingsPayload>(response, t('api.bindingsLoadFailed'))
}

export async function unbindOAuth(provider: string): Promise<boolean> {
  const response = await feedFetch(`/api/auth/${encodeURIComponent(provider)}/unbind`, {
    method: 'POST',
  })
  await readApiResponse<unknown>(response, t('api.unbindFailed'))
  return true
}

export interface UserSessionPayload {
  id: number
  ipMasked: string
  userAgent: string
  createdAt: number
  expiresAt: number
  isCurrent: boolean
}

export async function listSessions(): Promise<UserSessionPayload[]> {
  const response = await feedFetch('/api/user/sessions', {
    headers: {
      Accept: 'application/json',
    },
  })
  return readApiResponse<UserSessionPayload[]>(response, t('api.sessionsLoadFailed'))
}

export async function revokeSession(id: number): Promise<boolean> {
  const response = await feedFetch('/api/user/sessions/revoke', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({ id }),
  })
  await readApiResponse<unknown>(response, t('api.sessionRevokeFailed'))
  return true
}

export async function revokeAllSessions(): Promise<boolean> {
  const response = await feedFetch('/api/user/sessions/revoke-all', {
    method: 'POST',
  })
  await readApiResponse<unknown>(response, t('api.sessionRevokeAllFailed'))
  return true
}

export type UserPrivacySettings = components['schemas']['UserPrivacySettings']
export type ProfileAudience = components['schemas']['ProfileAudience']
export type ProfilePrivacySection = Exclude<keyof UserPrivacySettings, 'chatMessagePolicy'>
export type ChatMessagePolicy = components['schemas']['ChatMessagePolicy']

// Account-level profile privacy (issue #1124): the server is the only source of
// truth, so callers render a saved value only after the request succeeds.
export async function getPrivacySettings(): Promise<UserPrivacySettings> {
  const response = await feedFetch('/api/user/privacy-settings', {
    cache: 'no-store',
    headers: { Accept: 'application/json' },
  })
  return readApiResponse<UserPrivacySettings>(response, t('api.privacyLoadFailed'))
}

export async function updatePrivacySettings(update: Partial<UserPrivacySettings>): Promise<UserPrivacySettings> {
  const response = await feedFetch('/api/user/privacy-settings', {
    method: 'PATCH',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(update),
  })
  return readApiResponse<UserPrivacySettings>(response, t('api.privacySaveFailed'))
}

export interface TotpSetupPayload {
  secret: string
  otpauthUrl: string
}

export interface TotpEnablePayload {
  recoveryCodes: string[]
}

export async function getTotpSetup(password: string): Promise<TotpSetupPayload> {
  const response = await feedFetch('/api/user/totp/setup', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({ password }),
  })
  return readApiResponse<TotpSetupPayload>(response, t('api.totpSetupFailed'))
}

export async function enableTotp(code: string): Promise<TotpEnablePayload> {
  const response = await feedFetch('/api/user/totp/enable', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({ code }),
  })
  return readApiResponse<TotpEnablePayload>(response, t('api.totpEnableFailed'))
}

export async function disableTotp(code: string): Promise<boolean> {
  const response = await feedFetch('/api/user/totp/disable', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({ code }),
  })
  await readApiResponse<unknown>(response, t('api.totpDisableFailed'))
  return true
}

export async function verifyTotp(code: string): Promise<boolean> {
  const response = await feedFetch('/api/auth/totp/verify', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({ code }),
  })
  await readApiResponse<unknown>(response, t('api.totpVerifyFailed'))
  return true
}

export interface TotpStatusPayload {
  enabled: boolean
}

export async function getTotpStatus(): Promise<TotpStatusPayload> {
  const response = await feedFetch('/api/user/totp/status', {
    headers: {
      Accept: 'application/json',
    },
  })
  return readApiResponse<TotpStatusPayload>(response, t('api.totpSetupFailed'))
}

export interface PasskeyStatusPayload {
  enabled: boolean
}

export interface PasskeyCredentialSummary {
  id: string
  name: string
  createdAt: string
  lastUsedAt?: string
  backupEligible: boolean
  backupState: boolean
  transports: string[]
}

interface PasskeyBeginPayload {
  ceremonyId: string
  publicKey: Record<string, unknown>
}

export async function getPasskeyStatus(): Promise<PasskeyStatusPayload> {
  const response = await feedFetch('/api/auth/passkey/status', {
    headers: { Accept: 'application/json' },
  })
  return readApiResponse<PasskeyStatusPayload>(response, t('auth.passkeyError'))
}

export async function listPasskeyCredentials(): Promise<PasskeyCredentialSummary[]> {
  const response = await feedFetch('/api/user/passkeys', {
    headers: { Accept: 'application/json' },
  })
  return readApiResponse<PasskeyCredentialSummary[]>(response, t('settings.security.passkeyFailed'))
}

async function passkeyManagementProof(password: string, totpCode: string): Promise<string> {
  const encryptedPassword = await encryptLoginPassword(password)
  const response = await feedFetch('/api/user/passkeys/reauth', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ encryptedPassword, ...(totpCode ? { totpCode } : {}) }),
  })
  const result = await readApiResponse<{ proof: string }>(response, t('settings.security.passkeyFailed'))
  return result.proof
}

async function beginPasskeyRegistration(proof: string): Promise<PasskeyBeginPayload> {
  const response = await feedFetch('/api/user/passkeys/registration/begin', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ proof }),
  })
  return readApiResponse<PasskeyBeginPayload>(response, t('settings.security.passkeyFailed'))
}

function decodeBase64Url(value: string): Uint8Array {
  const base64 = value.replace(/-/g, '+').replace(/_/g, '/')
  const padded = base64 + '='.repeat((4 - base64.length % 4) % 4)
  const binary = atob(padded)
  return Uint8Array.from(binary, (char) => char.charCodeAt(0))
}

function encodeBase64Url(value: ArrayBuffer): string {
  const bytes = new Uint8Array(value)
  let binary = ''
  for (let offset = 0; offset < bytes.length; offset += 0x8000) {
    binary += String.fromCharCode(...bytes.subarray(offset, offset + 0x8000))
  }
  return btoa(binary).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/g, '')
}

function browserCredentialOptions(raw: Record<string, unknown>, registration: boolean): PublicKeyCredentialCreationOptions | PublicKeyCredentialRequestOptions {
  const options = { ...raw } as Record<string, any>
  options.challenge = decodeBase64Url(String(options.challenge || ''))
  if (registration) {
    const user = options.user as Record<string, unknown> | undefined
    if (!user?.id) throw new Error(t('auth.passkeyError'))
    options.user = { ...user, id: decodeBase64Url(String(user.id)) }
    options.excludeCredentials = (options.excludeCredentials ?? []).map((item: Record<string, unknown>) => ({
      ...item,
      id: decodeBase64Url(String(item.id)),
    }))
    return options as PublicKeyCredentialCreationOptions
  }
  options.allowCredentials = options.allowCredentials?.map((item: Record<string, unknown>) => ({
    ...item,
    id: decodeBase64Url(String(item.id)),
  }))
  return options as PublicKeyCredentialRequestOptions
}

function browserRegistrationCredential(credential: PublicKeyCredential): Record<string, unknown> {
  const response = credential.response as AuthenticatorAttestationResponse
  return {
    id: credential.id,
    rawId: encodeBase64Url(credential.rawId),
    type: credential.type,
    authenticatorAttachment: credential.authenticatorAttachment,
    response: {
      clientDataJSON: encodeBase64Url(response.clientDataJSON),
      attestationObject: encodeBase64Url(response.attestationObject),
      transports: typeof response.getTransports === 'function' ? response.getTransports() : [],
    },
  }
}

function browserAssertionCredential(credential: PublicKeyCredential): Record<string, unknown> {
  const response = credential.response as AuthenticatorAssertionResponse
  return {
    id: credential.id,
    rawId: encodeBase64Url(credential.rawId),
    type: credential.type,
    authenticatorAttachment: credential.authenticatorAttachment,
    response: {
      clientDataJSON: encodeBase64Url(response.clientDataJSON),
      authenticatorData: encodeBase64Url(response.authenticatorData),
      signature: encodeBase64Url(response.signature),
      userHandle: response.userHandle ? encodeBase64Url(response.userHandle) : null,
    },
  }
}

export async function loginWithPasskey(): Promise<void> {
  if (!window.isSecureContext || !navigator.credentials || typeof PublicKeyCredential === 'undefined') {
    throw new Error(t('auth.passkeyUnavailable'))
  }
  const beginResponse = await feedFetch('/api/auth/passkey/login/begin', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: '{}',
  })
  const begin = await readApiResponse<PasskeyBeginPayload>(beginResponse, t('auth.passkeyError'))
  let credential: PublicKeyCredential | null
  try {
    credential = await navigator.credentials.get({
      publicKey: browserCredentialOptions(begin.publicKey, false) as PublicKeyCredentialRequestOptions,
    }) as PublicKeyCredential | null
  } catch (error) {
    if (error instanceof DOMException && ['AbortError', 'NotAllowedError'].includes(error.name)) {
      throw new Error(t('auth.passkeyCancelled'))
    }
    if (error instanceof DOMException && error.name === 'SecurityError') {
      throw new Error(t('auth.passkeyUnavailable'))
    }
    throw error
  }
  if (!credential) throw new Error(t('auth.passkeyError'))
  const response = await feedFetch('/api/auth/passkey/login/finish', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ ceremonyId: begin.ceremonyId, credential: browserAssertionCredential(credential) }),
  })
  await readApiResponse<unknown>(response, t('auth.passkeyError'))
}

export async function registerPasskey(password: string, totpCode: string, name: string): Promise<PasskeyCredentialSummary> {
  if (!navigator.credentials || typeof PublicKeyCredential === 'undefined') throw new Error(t('auth.passkeyUnavailable'))
  const proof = await passkeyManagementProof(password, totpCode)
  const begin = await beginPasskeyRegistration(proof)
  let credential: PublicKeyCredential | null
  try {
    credential = await navigator.credentials.create({
      publicKey: browserCredentialOptions(begin.publicKey, true) as PublicKeyCredentialCreationOptions,
    }) as PublicKeyCredential | null
  } catch (error) {
    if (error instanceof DOMException && ['AbortError', 'NotAllowedError'].includes(error.name)) {
      throw new Error(t('auth.passkeyCancelled'))
    }
    if (error instanceof DOMException && error.name === 'SecurityError') {
      throw new Error(t('auth.passkeyUnavailable'))
    }
    throw error
  }
  if (!credential) throw new Error(t('settings.security.passkeyFailed'))
  const response = await feedFetch('/api/user/passkeys/registration/finish', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ ceremonyId: begin.ceremonyId, name, credential: browserRegistrationCredential(credential) }),
  })
  return readApiResponse<PasskeyCredentialSummary>(response, t('settings.security.passkeyFailed'))
}

export async function renamePasskey(password: string, totpCode: string, credentialId: string, name: string): Promise<void> {
  const proof = await passkeyManagementProof(password, totpCode)
  const response = await feedFetch('/api/user/passkeys/rename', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ proof, credentialId, name }),
  })
  await readApiResponse<unknown>(response, t('settings.security.passkeyFailed'))
}

export async function revokePasskey(password: string, totpCode: string, credentialId: string): Promise<void> {
  const proof = await passkeyManagementProof(password, totpCode)
  const response = await feedFetch('/api/user/passkeys/revoke', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ proof, credentialId }),
  })
  await readApiResponse<unknown>(response, t('settings.security.passkeyFailed'))
}

interface CaptchaPayload {
  captchaId: string
  captchaImg: string
}

interface LoginPublicKeyPayload {
  publicKey: string
  serverTs: number
}

const loginInvalidRequestCode = 'auth.login.invalidRequest'

let publicKeyPromise: Promise<LoginPublicKeyPayload> | undefined

export async function getCaptcha(): Promise<CaptchaPayload> {
  const response = await feedFetch('/api/get-captcha', {
    headers: {
      Accept: 'application/json',
    },
  })
  return readApiResponse<CaptchaPayload>(response, t('api.captchaLoadFailed'))
}

export interface LoginResult {
  twoFactorRequired: boolean
}

export async function login(username: string, password: string, captchaId: string, captchaCode: string): Promise<LoginResult> {
  let result: LoginResult
  try {
    result = await submitLogin(username, password, captchaId, captchaCode, true)
  } catch (error) {
    if (!(error instanceof ApiResponseError) || error.messageCode !== loginInvalidRequestCode) {
      throw error
    }
    clearLoginPublicKey()
    result = await submitLogin(username, password, captchaId, captchaCode, true)
  }
  return result
}

async function submitLogin(username: string, password: string, captchaId: string, captchaCode: string, refreshKey = false): Promise<LoginResult> {
  const encryptedPassword = await encryptLoginPassword(password, refreshKey)
  const response = await feedFetch('/api/login', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({
      username,
      encryptedPassword,
      captchaId,
      captchaCode,
    }),
  })
  const result = await readApiResponse<{ twoFactorRequired?: boolean }>(response, t('api.loginFailed'))
  return { twoFactorRequired: Boolean(result?.twoFactorRequired) }
}


export async function register(
  username: string,
  email: string,
  password: string,
  captchaId: string,
  captchaCode: string,
  locale?: string,
  website = '',
): Promise<string> {
  const response = await feedFetch('/api/register', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({
      userName: username,
      email,
      passWord: password,
      locale,
      captchaId,
      captchaCode,
      website,
    }),
  })
  return readApiSuccessMessage(response, t('auth.validation.registerSuccess'), t('api.registerFailed'))
}

export async function forgotPassword(email: string, captchaId: string, captchaCode: string, website = ''): Promise<string> {
  const response = await feedFetch('/api/forgot-password', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({
      email,
      captchaId,
      captchaCode,
      website,
    }),
  })
  return readApiSuccessMessage(response, t('server.auth.passwordReset.mailQueued'), t('api.resetEmailFailed'))
}


export async function resetPassword(token: string, newPassword: string): Promise<string> {
  const response = await feedFetch('/api/reset-password', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({
      token,
      newPassword,
    }),
  })
  return readApiSuccessMessage(response, t('server.auth.passwordReset.success'), t('api.passwordResetFailed'))
}

async function encryptLoginPassword(password: string, refreshKey = false): Promise<string> {
  const key = await getLoginPublicKey(refreshKey)
  const payload = JSON.stringify({
    password,
    ts: key.serverTs,
  })
  if (!window.crypto?.subtle) {
    return encryptLoginPasswordWithForge(key.publicKey, payload)
  }
  try {
    return await encryptLoginPasswordWithWebCrypto(key.publicKey, payload)
  } catch {
    return encryptLoginPasswordWithForge(key.publicKey, payload)
  }
}

async function encryptLoginPasswordWithWebCrypto(publicKey: string, payload: string): Promise<string> {
  const key = await window.crypto.subtle.importKey(
    'spki',
    pemToArrayBuffer(publicKey),
    {
      name: 'RSA-OAEP',
      hash: 'SHA-256',
    },
    false,
    ['encrypt'],
  )

  const encrypted = await window.crypto.subtle.encrypt(
    { name: 'RSA-OAEP' },
    key,
    new TextEncoder().encode(payload),
  )

  return arrayBufferToBase64(encrypted)
}

async function encryptLoginPasswordWithForge(publicKey: string, payload: string): Promise<string> {
  const { default: forge } = await import('node-forge')
  const key = forge.pki.publicKeyFromPem(publicKey)
  const encrypted = key.encrypt(forge.util.encodeUtf8(payload), 'RSA-OAEP', {
    md: forge.md.sha256.create(),
    mgf1: {
      md: forge.md.sha256.create(),
    },
  })
  return forge.util.encode64(encrypted)
}

async function getLoginPublicKey(refresh = false): Promise<LoginPublicKeyPayload> {
  if (refresh) {
    clearLoginPublicKey()
  }
  if (!publicKeyPromise) {
    publicKeyPromise = fetch('/api/login-public-key', {
      headers: {
        Accept: 'application/json',
      },
    })
      .then((response) => readApiResponse<LoginPublicKeyPayload>(response, t('api.loginKeyLoadFailed')))
      .catch((error) => {
        publicKeyPromise = undefined
        throw error
      })
  }
  return publicKeyPromise
}

function clearLoginPublicKey() {
  publicKeyPromise = undefined
}

function pemToArrayBuffer(pem: string): ArrayBuffer {
  const base64 = pem
    .replace(/-----BEGIN PUBLIC KEY-----/g, '')
    .replace(/-----END PUBLIC KEY-----/g, '')
    .replace(/\s/g, '')
  const binary = window.atob(base64)
  const bytes = new Uint8Array(binary.length)
  for (let i = 0; i < binary.length; i += 1) {
    bytes[i] = binary.charCodeAt(i)
  }
  return bytes.buffer
}

function arrayBufferToBase64(buffer: ArrayBuffer): string {
  const bytes = new Uint8Array(buffer)
  let binary = ''
  for (let i = 0; i < bytes.byteLength; i += 1) {
    binary += String.fromCharCode(bytes[i])
  }
  return window.btoa(binary)
}

// ---- 课评（course review）----

export interface ReviewAuthorPayload {
  kind: 'anonymous' | 'member' | 'legacy'
  decoration?: import('@gooseforum/client').UserDecoration
  label: string
  avatarUrl?: string
}

export interface ReviewViewerPayload {
  canEdit: boolean
  canDelete: boolean
  isHelpful: boolean
  isDisliked: boolean
}

export interface ReviewPayload {
  id: number
  offeringId: number
  rating: number | null
  content: string
  contentHtml: string
  author: ReviewAuthorPayload
  viewer: ReviewViewerPayload
  helpfulCount: number
  dislikeCount: number
  createdAt: string
  updatedAt: string
}

export interface CreateCourseReviewInput {
  target?: AcademySelection
  offeringId: number
  rating: number
  content: string
  isAnonymous: boolean
}

export interface UpdateCourseReviewInput {
  rating?: number | null
  content?: string
  isAnonymous?: boolean
}

export interface ModerationCourseReviewReportItem {
  id: number
  reviewId: number
  reason: string
  note: string
  status: string
  resolution: string
  excerpt: string
  reporter: { id: number; username: string; nickname?: string; avatarUrl: string }
  handler: { id: number; username: string; nickname?: string; avatarUrl: string }
  createdAt: string
  handledAt?: string
  reportCount: number
}

export interface ModerationCourseReviewReportListResponse {
  items: ModerationCourseReviewReportItem[]
  nextCursor: number
  hasNext: boolean
}

export interface CourseReviewAuthorRevealPayload {
  reviewId: number
  authorUserId?: number
  username?: string
  nickname?: string
  isAnonymous: boolean
  source: string
}

export interface RelatedCourseItem {
  id: number
  primaryCode: string
  name: string
  department: string
  teacherName?: string
  instructors?: string[]
  ratingAvg: number
  ratingCount: number
  reviewCount: number
}

// 课程沿革条目（GET /courses/:id/related 的 lineage）：已确认关系（approved/merged），
// direction=to（本卡为当前卡，from 为历史旧卡）/ from（本卡为历史卡，to 为新卡）。
export interface CourseLineageItem {
  relationId: number
  fromCourseId: number
  fromName: string
  toCourseId: number
  toName: string
  relationType: 'EQUIVALENT' | 'RENAMED_FROM' | 'SPLIT_FROM' | 'MERGED_FROM' | 'RELATED'
  status: 'approved' | 'merged'
  direction: 'to' | 'from'
}
export interface CourseRelatedResult {
  teacherOtherCourses: RelatedCourseItem[]
  sameCourseOtherTeachers: RelatedCourseItem[]
  lineage?: CourseLineageItem[]
}

export async function getCourseRelated(courseId: number): Promise<CourseRelatedResult> {
  const response = await feedFetch(`/api/forum/courses/${courseId}/related`, {
    headers: {
      Accept: 'application/json',
    },
  })
  return readApiResponse<CourseRelatedResult>(response, t('api.courseRelatedLoadFailed'))
}

// CourseCatalogPageResult 课程目录 JSON API 分页结果（GET /api/forum/courses）。
// 命名区别于 SSR props 的 CourseCatalogPageProps：后者额外携带 departments/terms/
// campuses/收藏集合等静态面板数据，翻页并不需要。
export interface CourseCatalogPageResult {
  list: CourseCatalogItem[]
  page: number
  size: number
  total: number
  hasNext: boolean
}

export interface ListCoursesInput {
  keyword?: string
  department?: string[]
  term?: string[]
  campus?: string[]
  instructor?: string[]
  onlyWithReviews?: boolean
  sortBy?: string
  page?: number
  size?: number
}

// 课程目录翻页走 JSON API 而非 SSR 页面路由：SSR 首屏才需要 departments/terms/
// campuses 等静态筛选项与收藏集合，翻页重复请求 SSR 会把这些查询按滚动页数
// 线性放大（每页重跑 3 个 DISTINCT 扫描 + 收藏集合查询，而前端只取课程列表）。
export async function listCourses(input: ListCoursesInput = {}): Promise<CourseCatalogPageResult> {
  const params = new URLSearchParams()
  if (input.keyword) params.set('keyword', input.keyword)
  for (const value of input.department ?? []) params.append('department', value)
  for (const value of input.term ?? []) params.append('term', value)
  for (const value of input.campus ?? []) params.append('campus', value)
  for (const value of input.instructor ?? []) params.append('instructor', value)
  if (input.onlyWithReviews) params.set('onlyWithReviews', '1')
  if (input.sortBy) params.set('sortBy', input.sortBy)
  params.set('page', String(input.page ?? 1))
  params.set('size', String(input.size ?? 20))
  let response: Response | undefined
  try {
    response = await feedFetch(`/api/forum/courses?${params.toString()}`, {
      headers: { Accept: 'application/json' },
    })
    return await readApiResponse<CourseCatalogPageResult>(response, t('common.loadFailed'))
  } catch (error) {
    if (error instanceof ApiResponseError) throw error
    const temporarilyUnavailable = response && [502, 503, 504].includes(response.status)
    if ((!response && error instanceof TypeError) || temporarilyUnavailable) {
      throw new Error(t('coursesPage.loadMoreFailed'), { cause: error })
    }
    throw error
  }
}

export interface ReviewPage {
  list: ReviewPayload[]
  nextCursor?: string
  total: number
}

// 默认 pageSize=20（issue #174 验收约定默认 20、上限 50）。
export async function listCourseReviews(courseId: number, offeringId = 0, cursor = '', pageSize = 20): Promise<ReviewPage> {
  const params = new URLSearchParams()
  if (offeringId > 0) params.set('offeringId', String(offeringId))
  if (cursor) params.set('cursor', cursor)
  params.set('pageSize', String(pageSize))
  const query = params.toString()
  const response = await feedFetch(`/api/forum/courses/${courseId}/reviews${query ? `?${query}` : ''}`, {
    headers: {
      Accept: 'application/json',
    },
  })
  return readApiResponse<ReviewPage>(response, t('api.reviewsLoadFailed'))
}

export async function createCourseReview(input: CreateCourseReviewInput): Promise<ReviewPayload> {
  const response = await feedFetch('/api/forum/course-reviews', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
    },
    body: JSON.stringify(input),
  })
  return readApiResponse<ReviewPayload>(response, t('api.reviewCreateFailed'))
}

export async function updateCourseReview(reviewId: number, input: UpdateCourseReviewInput): Promise<ReviewPayload> {
  const response = await feedFetch(`/api/forum/course-reviews/${reviewId}`, {
    method: 'PATCH',
    headers: {
      'Content-Type': 'application/json',
    },
    body: JSON.stringify(input),
  })
  return readApiResponse<ReviewPayload>(response, t('api.reviewUpdateFailed'))
}

export async function deleteCourseReview(reviewId: number): Promise<boolean> {
  const response = await feedFetch(`/api/forum/course-reviews/${reviewId}`, {
    method: 'DELETE',
  })
  return readApiResponse<boolean>(response, t('api.reviewDeleteFailed'))
}

export async function setReviewHelpful(reviewId: number, helpful: boolean): Promise<boolean> {
  const response = await feedFetch(`/api/forum/course-reviews/${reviewId}/helpful`, {
    method: helpful ? 'PUT' : 'DELETE',
  })
  return readApiResponse<boolean>(response, t('api.reviewHelpfulFailed'))
}

export async function setReviewDislike(reviewId: number, dislike: boolean): Promise<boolean> {
  const response = await feedFetch(`/api/forum/course-reviews/${reviewId}/dislike`, {
    method: dislike ? 'PUT' : 'DELETE',
  })
  return readApiResponse<boolean>(response, t('api.reviewDislikeFailed'))
}

export async function reportCourseReview(reviewId: number, reason: string, note: string): Promise<boolean> {
  const response = await feedFetch(`/api/forum/course-reviews/${reviewId}/reports`, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({ reason, note }),
  })
  return readApiResponse<boolean>(response, t('api.reviewReportFailed'))
}

export async function moderationCourseReviewStatus(reviewId: number, action: 'hide' | 'show'): Promise<boolean> {
  const response = await feedFetch('/api/forum/moderation/course-review-status', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({ reviewId, action }),
  })
  return readApiResponse<boolean>(response, t('api.moderationActionFailed'))
}

export async function fetchModerationCourseReviewReports(
  status: 'open' | 'resolved' | 'rejected',
  cursor = 0,
  pageSize = 20,
): Promise<ModerationCourseReviewReportListResponse> {
  const response = await feedFetch('/api/forum/moderation/course-review-reports', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({ status, cursor, pageSize }),
  })
  return readApiResponse<ModerationCourseReviewReportListResponse>(response, t('api.moderationCourseReviewReportsFailed'))
}

export async function revealCourseReviewAuthor(reviewId: number, reason: string): Promise<CourseReviewAuthorRevealPayload> {
  const response = await feedFetch('/api/forum/moderation/course-review-reveal', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({ reviewId, reason }),
  })
  return readApiResponse<CourseReviewAuthorRevealPayload>(response, t('api.moderationCourseReviewRevealFailed'))
}

// ---- 课评管理（课程/评价 CRUD + 统计重建，CourseManager） ----

export interface AdminCourseItem {
  id: number
  primaryCode: string
  name: string
  department: string
  creditX10: number
  status: number
  aliases: string[]
  instructors: string[]
  reviewCount: number
  ratingAvg?: number
  createdAt: string
}

export interface AdminCourseListResult {
  list: AdminCourseItem[]
  page: number
  size: number
  total: number
  hasNext: boolean
}

export interface AdminCourseCreateInput {
  primaryCode: string
  name: string
  department?: string
  creditX10?: number
  aliases?: string[]
  instructors?: string[]
}

export interface AdminCourseUpdateInput {
  primaryCode?: string
  name?: string
  department?: string
  creditX10?: number
  reviewScope?: string
  teamKey?: string
  aliases?: string[]
  instructors?: string[]
}

export interface AdminReviewItem {
  id: number
  offeringId: number
  courseId: number
  courseCode: string
  courseName: string
  rating: number | null
  content: string
  status: number
  author: ReviewAuthorPayload
  createdAt: string
  updatedAt: string
}

export interface AdminReviewListResult {
  items: AdminReviewItem[]
  nextCursor: number
  hasNext: boolean
}

export interface AdminReviewUpdateInput {
  rating?: number | null
  content?: string
}

export async function fetchAdminCourses(keyword = '', department = '', page = 1, pageSize = 20): Promise<AdminCourseListResult> {
  const response = await feedFetch('/api/forum/moderation/course-list', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ keyword, department, page, pageSize }),
  })
  return readApiResponse<AdminCourseListResult>(response, t('api.adminCourseListFailed'))
}

export async function createAdminCourse(input: AdminCourseCreateInput): Promise<AdminCourseItem> {
  const response = await feedFetch('/api/forum/moderation/course-create', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(input),
  })
  return readApiResponse<AdminCourseItem>(response, t('api.adminCourseCreateFailed'))
}

export async function updateAdminCourse(courseId: number, input: AdminCourseUpdateInput): Promise<AdminCourseItem> {
  const response = await feedFetch('/api/forum/moderation/course-update', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ courseId, ...input }),
  })
  return readApiResponse<AdminCourseItem>(response, t('api.adminCourseUpdateFailed'))
}

export async function deleteAdminCourse(courseId: number): Promise<boolean> {
  const response = await feedFetch('/api/forum/moderation/course-delete', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ courseId }),
  })
  return readApiResponse<boolean>(response, t('api.adminCourseDeleteFailed'))
}

export async function fetchAdminReviews(keyword = '', status = -1, cursor = 0, pageSize = 20): Promise<AdminReviewListResult> {
  const response = await feedFetch('/api/forum/moderation/course-review-list', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ keyword, status, cursor, pageSize }),
  })
  return readApiResponse<AdminReviewListResult>(response, t('api.adminReviewListFailed'))
}

export async function updateAdminReview(reviewId: number, input: AdminReviewUpdateInput): Promise<ReviewPayload> {
  const response = await feedFetch('/api/forum/moderation/course-review-edit', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ reviewId, ...input }),
  })
  return readApiResponse<ReviewPayload>(response, t('api.adminReviewUpdateFailed'))
}

export async function deleteAdminReview(reviewId: number): Promise<boolean> {
  const response = await feedFetch('/api/forum/moderation/course-review-delete', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ reviewId }),
  })
  return readApiResponse<boolean>(response, t('api.adminReviewDeleteFailed'))
}

export async function rebuildCourseStats(): Promise<boolean> {
  const response = await feedFetch('/api/forum/moderation/course-stats-rebuild', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
  })
  return readApiResponse<boolean>(response, t('api.adminCourseStatsRebuildFailed'))
}

// ---- 课程沿革审核（CourseManager） ----

export interface CourseRelationItem {
  id: number
  fromCourseId: number
  toCourseId: number
  relationType: 'EQUIVALENT' | 'RENAMED_FROM' | 'SPLIT_FROM' | 'MERGED_FROM' | 'RELATED'
  source: 'rule' | 'manual'
  confidence: number
  evidenceJson: string
  manual: boolean
  status: 'pending' | 'approved' | 'ignored' | 'merged'
  createdAt: string
  updatedAt: string
  fromCourse?: CourseRelationCourseBrief
  toCourse?: CourseRelationCourseBrief
}

export interface CourseRelationCourseBrief {
  id: number
  primaryCode: string
  name: string
  department?: string
  teacherName?: string
  teacherCode?: string
  creditX10: number
  status: number // 0 可见 / 1 隐藏（合并后旧卡隐藏）
}

export interface CourseRelationListResult {
  list: CourseRelationItem[]
  page: number
  size: number
  total: number
  hasNext: boolean
}

export interface CourseRelationCreateInput {
  fromCourseId: number
  toCourseId: number
  relationType: string
  evidence?: string
  confidence?: number
}

export interface CourseMergeResult {
  relationId: number
  fromCourseId: number
  toCourseId: number
  fromName: string
  toName: string
  movedOfferings: number
  migratedAliases: number
  skippedAliases: number
}

export interface AdminCourseDetailItem {
  bookmarked: boolean
  id: number
  primaryCode: string
  name: string
  department: string
  creditX10: number
  reviewScope?: string
  teamKey?: string
}

export async function fetchCourseRelations(status = '', relationType = '', page = 1, pageSize = 20): Promise<CourseRelationListResult> {
  // 「全部」时 status/relationType 为空串——契约 enum 只允许非空值，空过滤字段不进请求体
  // （review P2：schema 校验客户端会拒绝 "" 枚举值）。
  const payload: Record<string, unknown> = { page, pageSize }
  if (status) payload.status = status
  if (relationType) payload.relationType = relationType
  const response = await feedFetch('/api/forum/moderation/course-relation-list', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(payload),
  })
  return readApiResponse<CourseRelationListResult>(response, t('api.adminCourseRelationListFailed'))
}

export async function approveCourseRelation(relationId: number): Promise<CourseRelationItem> {
  const response = await feedFetch('/api/forum/moderation/course-relation-approve', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ relationId }),
  })
  return readApiResponse<CourseRelationItem>(response, t('api.adminCourseRelationOpFailed'))
}

export async function ignoreCourseRelation(relationId: number): Promise<CourseRelationItem> {
  const response = await feedFetch('/api/forum/moderation/course-relation-ignore', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ relationId }),
  })
  return readApiResponse<CourseRelationItem>(response, t('api.adminCourseRelationOpFailed'))
}

export async function resetCourseRelation(relationId: number): Promise<CourseRelationItem> {
  const response = await feedFetch('/api/forum/moderation/course-relation-reset', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ relationId }),
  })
  return readApiResponse<CourseRelationItem>(response, t('api.adminCourseRelationOpFailed'))
}

export async function createCourseRelation(input: CourseRelationCreateInput): Promise<CourseRelationItem> {
  const response = await feedFetch('/api/forum/moderation/course-relation-create', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(input),
  })
  return readApiResponse<CourseRelationItem>(response, t('api.adminCourseRelationCreateFailed'))
}

export async function mergeCourseRelation(relationId: number): Promise<CourseMergeResult> {
  const response = await feedFetch('/api/forum/moderation/course-merge', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ relationId }),
  })
  return readApiResponse<CourseMergeResult>(response, t('api.courseMergeFailed'))
}

export async function undoMergeCourseRelation(relationId: number): Promise<CourseMergeResult> {
  const response = await feedFetch('/api/forum/moderation/course-merge-undo', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ relationId }),
  })
  return readApiResponse<CourseMergeResult>(response, t('api.courseMergeUndoFailed'))
}

// 管理端编辑弹窗预填 reviewScope/teamKey 用；隐藏课程详情不可读时由调用方降级。
export async function getCourseDetail(courseId: number): Promise<AdminCourseDetailItem> {
  const response = await feedFetch(`/api/forum/courses/${courseId}`, {
    headers: { Accept: 'application/json' },
  })
  return readApiResponse<AdminCourseDetailItem>(response, t('api.courseDetailLoadFailed'))
}

// ---- B7: AI 课程总结（issue #181） ----

// CourseSummaryStatus 与后端契约一致；error/rateLimited 为前端本地状态。
// none 仅在 check 预检（?check=true）返回：无缓存行、从未生成过。
export type CourseSummaryStatus = 'cached' | 'generated' | 'insufficient_data' | 'none' | 'disabled' | 'error' | 'rateLimited'

export type CourseSummarySentiment = 'positive' | 'neutral' | 'negative'

export interface CourseSummaryRepresentativeReview {
  excerpt: string
  sentiment: CourseSummarySentiment
}

export interface CourseSummaryPayload {
  consensus: string
  keywords: string[]
  pros: string[]
  cons: string[]
  representativeReviews: CourseSummaryRepresentativeReview[]
}

export interface CourseSummaryResult {
  status: CourseSummaryStatus
  summary?: CourseSummaryPayload
  generatedAt?: string
  model?: string
  retryAfterSeconds?: number
}

// getCourseSummary 获取课程 AI 总结。
// check=true 走只读预检：不生成、不消耗限流，返回 cached/insufficient_data/none/disabled，
// 供页面挂载时决定是否自动展开。
export async function getCourseSummary(courseId: number, refresh = false, check = false): Promise<CourseSummaryResult> {
  const params = new URLSearchParams()
  if (refresh) params.set('refresh', 'true')
  if (check) params.set('check', 'true')
  const query = params.toString()
  const response = await feedFetch(`/api/forum/courses/${courseId}/summary${query ? `?${query}` : ''}`, {
    headers: { Accept: 'application/json' },
  })
  if (response.status === 429) {
    const retryHeader = Number(response.headers.get('Retry-After'))
    const retryAfterSeconds = Number.isFinite(retryHeader) && retryHeader > 0 ? retryHeader : undefined
    return { status: 'rateLimited', retryAfterSeconds }
  }
  if (!response.ok) {
    return { status: 'error' }
  }
  const data = (await response.json().catch(() => undefined)) as
    | { code?: number; result?: CourseSummaryResult; data?: CourseSummaryResult }
    | undefined
  if (!data) return { status: 'error' }
  const result = (data.result ?? data.data) as CourseSummaryResult | undefined
  if (!result) return { status: 'error' }
  return result
}

export async function getPrivateNotes(): Promise<import('@gooseforum/client').PrivateNotesPayload> {
  return readApiResponse(await feedFetch('/api/user-notes', { cache: 'no-store' }), t('api.operationFailed'))
}
export async function setPrivateNote(targetUserId: number, note: string): Promise<boolean> {
  return readApiResponse(await feedFetch('/api/user-note', {
    method: 'POST', headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ targetUserId, note }),
  }), t('api.operationFailed'))
}
export interface TongjiRegistrationStatus { csrfToken: string; email: string; expiresAt: string }
export async function getTongjiRegistration(): Promise<TongjiRegistrationStatus> {
  return readApiResponse<TongjiRegistrationStatus>(await feedFetch('/api/auth/tongji/registration', { cache: 'no-store' }), t('tongjiRegistration.expired'))
}
export async function completeTongjiRegistration(username: string, password: string, csrfToken: string): Promise<{ redirect: string }> {
  return readApiResponse<{ redirect: string }>(await feedFetch('/api/auth/tongji/registration', {
    method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ username, password, csrfToken }),
  }), t('auth.validation.registerFailed'))
}

export async function getDecorations(): Promise<import('@gooseforum/client').DecorationState> {
  return readApiResponse(await feedFetch('/api/user/decorations', { headers: { Accept: 'application/json' } }), t('decoration.loadFailed'))
}
export async function equipDecorations(equipped: { avatarFrame: string; nicknameStyle: string }): Promise<import('@gooseforum/client').DecorationState> {
  return readApiResponse(await feedFetch('/api/user/decorations/equip', { method: 'POST', headers: { 'Content-Type': 'application/json', Accept: 'application/json' }, body: JSON.stringify(equipped) }), t('decoration.saveFailed'))
}

async function readAcademy<T>(path: 'courses' | 'reviews', input: AcademyQuery | AcademyReviewQuery): Promise<T> {
  const params = new URLSearchParams()
  for (const [name, value] of Object.entries(input)) {
    if (value !== undefined && value !== '') params.set(name, String(value))
  }
  const response = await feedFetch(`/api/forum/academy/${path}?${params}`, {
    headers: { Accept: 'application/json' },
  })
  if (response.status === 409) throw new Error(t('academy.changed'))
  return readApiResponse<T>(response, t('common.loadFailed'))
}

export function listAcademyCourses(input: AcademyQuery) {
  return readAcademy<AcademyPage>('courses', input)
}

export function listAcademyReviews(input: AcademyReviewQuery) {
  return readAcademy<ReviewPage>('reviews', input)
}
