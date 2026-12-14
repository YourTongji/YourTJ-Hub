import { adminText } from '@/admin/runtime/i18n-text'
import { i18n } from '@/runtime/i18n'
import { resolveApiMessage } from '@/runtime/api-message'
import type {
  ApiEnvelope,
  BotContentSource,
  AdminAgent,
  AdminAgentCommentPolicy,
  AdminAgentCommentTopicPolicy,
  AdminAgentCreateResult,
  AdminAgentRotateResult,
  AdminAgentWebhookDelivery,
  AdminAgentWebhookDeliveryPage,
  AdminAgentInteractionIntentPage,
  AdminAgentWebhookSecretResult,
  AdminTaskRow,
  AdminTopic,
  AdminSticker,
  AdminStickerBatchRequest,
  AdminStickerPack,
  AdminStickerPackSaveRequest,
  AdminStickerMarketItemSaveRequest,
  AdminStickerMarketPackCreateRequest,
  AdminStickerMarketPackSaveRequest,
  AdminStickerMarketUploadResult,
  AdminStickerMarketPack,
  AdminStickerMarketPackDetail,
  AdminStickerMarketPage,
  AdminStickerMarketSyncResult,
  AdminBadge,
  AdminCategory,
  AdminCategoryModerator,
  AdminFileResource,
  AdminOptRecord,
  AdminPermissionOption,
  AdminRole,
  AdminUser,
  AnnouncementConfig,
  StickerImportResult,
  ImportReport,
  TopicSource,
  DailyTraffic,
  FriendLinkGroup,
  GithubRelease,
  HttpNotifyEndpoint,
  HttpNotifySettings,
  MailSettings,
  PageResult,
  PrivacyPolicyConfig,
  PostingSettings,
  MCPSettings,
  AiSummaryModelItem,
  AiSummarySettings,
  AiModerationConnectionCheck,
  AiModerationDecision,
  AiModerationOptions,
  AiModerationReplayReport,
  AiModerationSettingsInput,
  AiModerationSettingsView,
  OnesystemSettings,
  ScheduleSettings,
  PkSyncStatusItem,
  PkSyncScheduleSettings,
  PkMaterializeResult,
  PkValidateCredentialResult,
  RateLimitSettings,
  ReviewQueueItem,
  SecuritySettings,
  ServerVersion,
  SiteChromeConfig,
  SiteSettings,
  SiteStatistics,
  SponsorsConfig,
  TermsOfServiceConfig,
  UserBadgeOptions,
  StorageSettings,
  WikiNamespace,
  WikiNamespaceTree,
} from '@/admin/types'

const t = (key: string) => i18n.global.t(key)

function responseMessage(data: ApiEnvelope<unknown>, fallback: string) {
  return resolveApiMessage(data, fallback)
}

function apiError(data: ApiEnvelope<unknown>, fallback: string) {
  const error = new Error(responseMessage(data, fallback)) as Error & { messageCode?: string }
  if (typeof data.messageCode === 'string') {
    error.messageCode = data.messageCode
  }
  return error
}

async function readApiResponse<T>(response: Response, fallback: string): Promise<T> {
  if (response.status === 204) {
    return undefined as T
  }
  const data = (await response.json().catch(() => undefined)) as ApiEnvelope<T> | undefined
  if (!response.ok) {
    if (data?.messageCode) throw apiError(data, fallback)
    throw new Error(`HTTP ${response.status}`)
  }
  if (!data) throw new Error(fallback)
  if (data.code !== undefined && data.code !== 0) {
    throw apiError(data, fallback)
  }
  const result = data.result ?? data.data
  return result as T
}

async function getJson<T>(url: string, fallback: string): Promise<T> {
  const response = await fetch(url, { headers: { Accept: 'application/json' } })
  return readApiResponse<T>(response, fallback)
}

export async function postJson<T>(url: string, body?: unknown, fallback = adminText('k000l')): Promise<T> {
  const response = await fetch(url, {
    method: 'POST',
    headers: {
      Accept: 'application/json',
      'Content-Type': 'application/json',
    },
    body: JSON.stringify(body ?? {}),
  })
  return readApiResponse<T>(response, fallback)
}

async function postForm<T>(url: string, body: FormData, fallback = adminText('k000l')): Promise<T> {
  const response = await fetch(url, {
    method: 'POST',
    headers: {
      Accept: 'application/json',
    },
    body,
  })
  return readApiResponse<T>(response, fallback)
}

async function postEnvelope<T>(url: string, body?: unknown, fallback = adminText('k000l')): Promise<ApiEnvelope<T>> {
  const response = await fetch(url, {
    method: 'POST',
    headers: {
      Accept: 'application/json',
      'Content-Type': 'application/json',
    },
    body: JSON.stringify(body ?? {}),
  })
  if (!response.ok) {
    throw new Error(`HTTP ${response.status}`)
  }
  const data = (await response.json()) as ApiEnvelope<T>
  if (data.code !== undefined && data.code !== 0) {
    throw new Error(responseMessage(data, fallback))
  }
  return data
}

async function writeJson<T>(method: 'PUT' | 'DELETE', url: string, body?: unknown, fallback = adminText('k000l')): Promise<T> {
  const response = await fetch(url, {
    method,
    headers: {
      Accept: 'application/json',
      'Content-Type': 'application/json',
    },
    body: body === undefined ? undefined : JSON.stringify(body),
  })
  if (!response.ok) {
    let envelopeError: Error | null = null
    try {
      const data = (await response.json()) as ApiEnvelope<unknown>
      if (data.code !== undefined && data.code !== 0) {
        envelopeError = apiError(data, fallback)
      }
    } catch {
      // Not a JSON envelope; fall back to the generic HTTP status error below.
    }
    if (envelopeError) throw envelopeError
  }
  return readApiResponse<T>(response, fallback)
}

function putJson<T>(url: string, body?: unknown, fallback = adminText('k000l')): Promise<T> {
  return writeJson<T>('PUT', url, body, fallback)
}

function deleteJson<T>(url: string, fallback = adminText('k000l')): Promise<T> {
  return writeJson<T>('DELETE', url, undefined, fallback)
}

export async function getSiteStatistics(): Promise<SiteStatistics> {
  const response = await fetch('/api/forum/get-site-statistics', {
    headers: { Accept: 'application/json' },
  })
  return readApiResponse<SiteStatistics>(response, adminText('k000m'))
}

export interface AdminImageUploadResult {
  url?: string
  filename?: string
  size?: number
}

export function uploadAdminImage(file: File) {
  const body = new FormData()
  body.append('file', file)
  return postForm<AdminImageUploadResult>('/api/admin/img-upload', body, adminText('k000c'))
}

export async function getTrafficOverview(startDate?: string, endDate?: string): Promise<DailyTraffic[]> {
  return postJson<DailyTraffic[]>('/api/admin/traffic-overview', { startDate, endDate }, adminText('k000n'))
}

export async function getServerVersion(): Promise<ServerVersion> {
  const response = await fetch('/api/admin/server-version', {
    headers: { Accept: 'application/json' },
  })
  return readApiResponse<ServerVersion>(response, adminText('k000o'))
}

export async function getGithubReleases(): Promise<GithubRelease[]> {
  const response = await fetch('https://api.github.com/repos/YourTongji/YourTJ-Hub/releases', {
    headers: { Accept: 'application/vnd.github+json' },
  })
  if (!response.ok) {
    throw new Error(adminText('k000p'))
  }
  return (await response.json()) as GithubRelease[]
}

export function getUserList(params: { page?: number, pageSize?: number, username?: string, userId?: number, email?: string }) {
  return postJson<PageResult<AdminUser>>('/api/admin/user-list', params, adminText('k000q'))
}

export function editUser(data: { userId: number, status: number, validate: number, roleId: number }) {
  return postJson<unknown>('/api/admin/user-edit', data, adminText('k000r'))
}

export function getAllRoleItem() {
  return getJson<{ name: string, value: number }[]>('/api/admin/get-all-role-item', adminText('k000s'))
}

export function getUserBadgeOptions(userId: number) {
  return postJson<UserBadgeOptions>('/api/admin/user-badge-options', { userId }, adminText('k000t'))
}

export function saveUserBadges(userId: number, badgeCodes: string[]) {
  return postJson<unknown>('/api/admin/save-user-badges', { userId, badgeCodes }, adminText('k000u'))
}

export function getRoleList() {
  return postJson<PageResult<AdminRole>>('/api/admin/role-list', {}, adminText('k000v'))
}

export function getPermissionList() {
  return postJson<AdminPermissionOption[]>('/api/admin/get-permission-list', {}, adminText('k000w'))
}

export function saveRole(data: { id: number, roleName: string, permissions: number[] }) {
  return postJson<unknown>('/api/admin/role-save', data, adminText('k000x'))
}

export function deleteRole(id: number) {
  return postJson<unknown>('/api/admin/role-delete', { id }, adminText('k000y'))
}

export function getCategoryList() {
  return postJson<AdminCategory[]>('/api/admin/category-list', {}, adminText('k000z'))
}

export function saveCategory(data: AdminCategory & { id: number }) {
  return postJson<unknown>('/api/admin/category-save', data, adminText('k0010'))
}

export function deleteCategory(id: number) {
  return postJson<unknown>('/api/admin/category-delete', { id }, adminText('k0011'))
}

export function getGlobalModeratorList() {
  return postJson<AdminCategoryModerator[]>('/api/admin/global-moderator-list', {}, adminText('k00f4'))
}

export function addGlobalModerator(data: { userId?: number, username?: string }) {
  return postJson<unknown>('/api/admin/global-moderator-add', data, adminText('k00el'))
}

export function deleteGlobalModerator(id: number) {
  return postJson<unknown>('/api/admin/global-moderator-delete', { id }, adminText('k00ep'))
}

export function addCategoryModerator(data: { categoryId: number, userId?: number, username?: string }) {
  return postJson<unknown>('/api/admin/category-moderator-add', data, adminText('k00en'))
}

export function deleteCategoryModerator(id: number) {
  return postJson<unknown>('/api/admin/category-moderator-delete', { id }, adminText('k00er'))
}

export function getTopicsList(params: { page?: number, pageSize?: number, search?: string, agentCommentDisabled?: boolean }) {
  return postJson<PageResult<AdminTopic>>('/api/admin/topics/list', params, adminText('k0012'))
}

export function getOptRecordList(params: { page?: number, pageSize?: number, optUserId?: number, optType?: number, targetType?: number, targetId?: number }) {
  return postJson<PageResult<AdminOptRecord>>('/api/admin/opt-record-page', params, adminText('k0013'))
}

export function getFileResourceList(params: { page?: number, pageSize?: number }) {
  return postJson<PageResult<AdminFileResource>>('/api/admin/file-resources', params, adminText('k00fb'))
}

export function getTopicSource(id: number) {
  return postJson<TopicSource>('/api/admin/topics/source', { topicId: id }, adminText('k0014'))
}

export function editTopic(data: { topicId: number, processStatus: number }) {
  return postJson<unknown>('/api/admin/topics/edit', data, adminText('k0015'))
}

export function deleteTopic(id: number, reason: string) {
  return postJson<unknown>('/api/admin/topics/delete', { topicId: id, reason }, adminText('k00cd'))
}

export function updateTopicPin(data: { topicId: number, pinWeight: number }) {
  return postJson<unknown>('/api/admin/topics/pin-edit', data, adminText('k0016'))
}

export function updateTopicCategories(data: { topicId: number, categoryId: number[] }) {
  return postJson<unknown>('/api/admin/topics/categories-edit', data, adminText('k0017'))
}

export function getFriendLinks() {
  return getJson<FriendLinkGroup[]>('/api/admin/friend-links', adminText('k0018'))
}

export function saveFriendLinks(linksInfo: FriendLinkGroup[]) {
  return postJson<unknown>('/api/admin/save-friend-links', { linksInfo }, adminText('k0019'))
}

export function getSponsors() {
  return getJson<SponsorsConfig>('/api/admin/sponsors', adminText('k001a'))
}

export function saveSponsors(sponsorsInfo: SponsorsConfig) {
  return postJson<unknown>('/api/admin/save-sponsors', { sponsorsInfo }, adminText('k001b'))
}

export function getBadges() {
  return getJson<AdminBadge[]>('/api/admin/badges', adminText('k001c'))
}

export function saveBadge(data: AdminBadge) {
  return postJson<unknown>('/api/admin/badge-save', data, adminText('k001d'))
}

export function deleteBadge(code: string) {
  return postJson<unknown>('/api/admin/badge-delete', { code }, adminText('k001e'))
}

export function getStickers() {
  return getJson<AdminSticker[]>('/api/admin/stickers', adminText('k00vgc'))
}

export function saveSticker(data: { id: number, name: string, fileName?: string, pack?: string, sortOrder: number, isEnabled: boolean }) {
  return postJson<unknown>('/api/admin/sticker-save', data, adminText('k00vgd'))
}

export function deleteSticker(id: number) {
  return postJson<unknown>('/api/admin/sticker-delete', { id }, adminText('k00vge'))
}

/** Adds one image or a ZIP archive to an official pack (default `official`). */
export function importStickerPack(file: File, pack = '') {
  const body = new FormData()
  body.append('file', file)
  if (pack) body.append('pack', pack)
  return postForm<StickerImportResult>('/api/admin/sticker-import', body, adminText('k001u'))
}

export function getStickerPacks() {
  return getJson<AdminStickerPack[]>('/api/admin/sticker-packs', adminText('k00vgc'))
}

export function saveStickerPack(request: AdminStickerPackSaveRequest) {
  return postJson<{ key: string }>('/api/admin/sticker-pack-save', request, adminText('k00vgd'))
}

export function deleteStickerPack(key: string, moveTo = '') {
  return postJson<{ moved: number }>('/api/admin/sticker-pack-delete', { key, moveTo }, adminText('k00vge'))
}

export function batchStickers(request: AdminStickerBatchRequest) {
  return postJson<{ changed: number }>('/api/admin/sticker-batch', request, adminText('k00vgd'))
}

export interface StickerMarketQuery {
  source?: string
  topic?: string
  q?: string
  status?: string
  page?: number
  pageSize?: number
}

export function getStickerMarket(query: StickerMarketQuery = {}) {
  const params = new URLSearchParams()
  for (const [key, value] of Object.entries(query)) {
    if (value !== undefined && value !== '') params.set(key, String(value))
  }
  const search = params.toString()
  return getJson<AdminStickerMarketPage>(`/api/admin/sticker-market${search ? `?${search}` : ''}`, adminText('stickerMarketLoadFailed'))
}

export function syncStickerMarket() {
  return postJson<AdminStickerMarketSyncResult>('/api/admin/sticker-market-sync', {}, adminText('stickerMarketLoadFailed'))
}

export function getStickerMarketPack(id: number) {
  return getJson<AdminStickerMarketPackDetail>(`/api/admin/sticker-market-pack?id=${encodeURIComponent(id)}`, adminText('stickerMarketLoadFailed'))
}

export function importStickerMarketPack(id: number) {
  return postJson<AdminStickerMarketPack>('/api/admin/sticker-market-import', { id }, adminText('stickerMarketSaveFailed'))
}

export function saveStickerMarketPack(data: AdminStickerMarketPackSaveRequest) {
  return postJson<AdminStickerMarketPack>('/api/admin/sticker-market-pack-save', data, adminText('stickerMarketSaveFailed'))
}

export function createStickerMarketPack(request: AdminStickerMarketPackCreateRequest) {
  return postJson<AdminStickerMarketPack>('/api/admin/sticker-market-pack-create', request, adminText('stickerMarketSaveFailed'))
}

/** Adds one image or a ZIP archive to an uploaded market pack. */
export function uploadStickerMarketFile(packId: number, file: File) {
  const body = new FormData()
  body.append('packId', String(packId))
  body.append('file', file)
  return postForm<AdminStickerMarketUploadResult>('/api/admin/sticker-market-upload', body, adminText('stickerMarketSaveFailed'))
}

export function saveStickerMarketItem(request: AdminStickerMarketItemSaveRequest) {
  return postJson<boolean>('/api/admin/sticker-market-item-save', request, adminText('stickerMarketSaveFailed'))
}

export function getSiteSettings() {
  return getJson<SiteSettings>('/api/admin/site-settings', adminText('k001f'))
}

export function getSiteChrome() {
  return getJson<SiteChromeConfig>('/api/admin/site-chrome', '加载布局内容失败')
}

export function getMailSettings() {
  return getJson<MailSettings>('/api/admin/mail-settings', adminText('k001g'))
}

export function getSecuritySettings() {
  return getJson<SecuritySettings>('/api/admin/security-settings', adminText('k001h'))
}

export function getPostingSettings() {
  return getJson<PostingSettings>('/api/admin/posting-settings', adminText('k001i'))
}

export function getHttpNotifySettings() {
  return getJson<HttpNotifySettings>('/api/admin/http-notify-settings', adminText('k00ch'))
}

export function getAnnouncement() {
  return getJson<AnnouncementConfig>('/api/admin/announcement', adminText('k001j'))
}

export function saveSiteSettings(settings: SiteSettings) {
  return postJson<unknown>('/api/admin/save-site-settings', { settings }, adminText('k001k'))
}

export function saveSiteChrome(settings: SiteChromeConfig) {
  return postJson<unknown>('/api/admin/save-site-chrome', { settings }, '保存布局内容失败')
}

export function saveMailSettings(settings: MailSettings) {
  return postJson<unknown>('/api/admin/save-mail-settings', { settings }, adminText('k001l'))
}

export function testMailConnection(settings: MailSettings, testEmail: string) {
  return postEnvelope<{ success?: boolean, messageCode?: string, params?: Record<string, unknown> }>('/api/admin/test-mail-connection', { settings, testEmail }, adminText('k000i'))
}

export function saveSecuritySettings(settings: SecuritySettings) {
  return postJson<unknown>('/api/admin/save-security-settings', { settings }, adminText('k001m'))
}

export function savePostingSettings(settings: PostingSettings) {
  return postJson<unknown>('/api/admin/save-posting-settings', { settings }, adminText('k001n'))
}

export function getRateLimitSettings() {
  return getJson<RateLimitSettings>('/api/admin/rate-limit-settings', adminText('k00ih'))
}

export function saveRateLimitSettings(settings: RateLimitSettings) {
  return postJson<unknown>('/api/admin/save-rate-limit-settings', { settings }, adminText('k00ii'))
}

export function getMCPSettings() {
  return getJson<MCPSettings>('/api/admin/mcp-settings', adminText('k00mh'))
}

export function saveMCPSettings(settings: MCPSettings) {
  return postJson<unknown>('/api/admin/save-mcp-settings', { settings }, adminText('k00mi'))
}

export function getAiSummarySettings() {
  return getJson<AiSummarySettings>('/api/admin/ai-summary-settings', adminText('k00p2'))
}

export function saveAiSummarySettings(settings: AiSummarySettings) {
  return postJson<unknown>('/api/admin/save-ai-summary-settings', { settings }, adminText('k00p3'))
}

export function listAiSummaryModels(params: { baseUrl?: string, apiKey?: string }) {
  return postJson<{ models: AiSummaryModelItem[] }>('/api/admin/ai-summary-models', params, adminText('k00p8'))
}

export function getAiModerationSettings() {
  return getJson<AiModerationSettingsView>('/api/admin/ai-moderation-settings', t('aiModerationAdmin.loadFailed'))
}

export function saveAiModerationSettings(settings: AiModerationSettingsInput) {
  return postJson<unknown>('/api/admin/save-ai-moderation-settings', { settings }, t('aiModerationAdmin.saveFailed'))
}

export function listAiModerationDecisions(params: { page: number, pageSize: number, finalAction?: string, humanAction?: string, mode?: string }) {
  return postJson<{ items: AiModerationDecision[], total: number, page: number, pageSize: number }>(
    '/api/admin/ai-moderation/decisions', params, t('aiModerationAdmin.decisionsFailed'))
}

export function labelAiModerationDecision(id: number, label: 'approved' | 'rejected') {
  return postJson<unknown>('/api/admin/ai-moderation/decisions/label', { id, label }, t('aiModerationAdmin.labelFailed'))
}

export function testAiModerationConnection(target: 'jev' | 'vision', settings: AiModerationSettingsInput) {
  return postJson<AiModerationConnectionCheck>('/api/admin/ai-moderation/test', { target, settings }, t('aiModerationAdmin.testRequestFailed'))
}

export function replayAiModeration(options?: AiModerationOptions) {
  return postJson<AiModerationReplayReport>('/api/admin/ai-moderation/replay', options ? { options } : {}, t('aiModerationAdmin.replayFailed'))
}

export function getOnesystemSettings() {
  return getJson<OnesystemSettings>('/api/admin/onesystem-settings', adminText('k00s0'))
}

export function saveOnesystemSettings(settings: { undergraduateCookie?: string, graduateXToken?: string }) {
  return postJson<unknown>('/api/admin/save-onesystem-settings', settings, adminText('k00s1'))
}

export function syncPkCalendar(term: string, depth = 1, audience: 'undergraduate' | 'graduate' = 'undergraduate') {
  return postJson<{ started: boolean, calendarId: number, term: string, audience: 'undergraduate' | 'graduate' }>(
    '/api/admin/pk/sync-calendar',
    { term, depth, audience },
    adminText('k00s2'),
  )
}

export function getPkSyncStatus() {
  return getJson<PkSyncStatusItem[]>('/api/admin/pk/sync-status', adminText('k00s3'))
}

export function getPkSyncScheduleSettings() {
  return getJson<PkSyncScheduleSettings>('/api/admin/pk/sync-schedule-settings', adminText('k00wd'))
}

export function savePkSyncScheduleSettings(settings: PkSyncScheduleSettings) {
  return postJson<unknown>('/api/admin/pk/sync-schedule-settings', settings, adminText('k00wc'))
}

export function validatePkCredential(audience: 'undergraduate' | 'graduate', credential?: string) {
  // credential 留空时后端按环境变量/管理端已保存设置解析（JSON 序列化会丢弃 undefined）。
  return postJson<PkValidateCredentialResult>(
    '/api/admin/pk/validate-credential',
    { audience, credential },
    adminText('k00wh1'),
  )
}

export function getScheduleSettings() {
  return getJson<ScheduleSettings>('/api/admin/schedule-settings', adminText('k00u7'))
}

export function saveScheduleSettings(settings: ScheduleSettings) {
  // 契约 AdminSaveScheduleSettingsRequest：body = { settings: { sectionTimes } }。
  // 曾发裸 { sectionTimes }，后端绑定零值 Settings 后静默存空表（review P1）。
  return postJson<unknown>('/api/admin/save-schedule-settings', { settings }, adminText('k00u8'))
}

export function saveHttpNotifySettings(settings: HttpNotifySettings) {
  return postJson<unknown>('/api/admin/save-http-notify-settings', { settings }, adminText('k00ci'))
}

// testHttpNotifyEndpoint 用表单中的（可能未保存的）配置向单个回调地址发送测试消息（issue #1049）。
export function testHttpNotifyEndpoint(endpoint: HttpNotifyEndpoint) {
  return postJson<{ success: boolean, messageCode: string, params?: { error?: string } }>(
    '/api/admin/test-http-notify-endpoint',
    { endpoint },
    adminText('k00xi'),
  )
}

export function saveAnnouncement(settings: AnnouncementConfig) {
  return postJson<unknown>('/api/admin/save-announcement', { settings }, adminText('k001o'))
}

export function getStorageSettings() {
  return getJson<StorageSettings>('/api/admin/storage-settings', adminText('k00fk'))
}

export function saveStorageSettings(settings: StorageSettings) {
  return postJson<unknown>('/api/admin/save-storage-settings', { settings }, adminText('k00fk'))
}

export function testStorageConnection(settings: StorageSettings) {
  return postJson<{ success: boolean, messageCode: string, params?: { error?: string } }>(
    '/api/admin/test-storage-connection',
    { settings },
    adminText('k00fl'),
  )
}

export function createStorageMigrateTask(clearAfterMigrate: boolean) {
  return postJson<{ taskId: number }>('/api/admin/storage-migrate-task', { clearAfterMigrate }, adminText('k00fm'))
}

export function getStorageMigrateTasks() {
  return getJson<AdminTaskRow[]>('/api/admin/storage-migrate-tasks', adminText('k00fm'))
}

export function getTermsOfService() {
  return getJson<TermsOfServiceConfig>('/api/admin/terms-of-service', adminText('k00go'))
}

export function saveTermsOfService(settings: TermsOfServiceConfig) {
  return postJson<unknown>('/api/admin/save-terms-of-service', { settings }, adminText('k00go'))
}

export function getPrivacyPolicy() {
  return getJson<PrivacyPolicyConfig>('/api/admin/privacy-policy', adminText('k00gt'))
}

export function savePrivacyPolicy(settings: PrivacyPolicyConfig) {
  return postJson<unknown>('/api/admin/save-privacy-policy', { settings }, adminText('k00gt'))
}

export function getReviewQueue(kind: 'topic' | 'post' | 'sticker', page: number, pageSize: number) {
  return postJson<{ items: ReviewQueueItem[], total: number, page: number, pageSize: number }>(
    '/api/admin/review-queue',
    { kind, page, pageSize },
    adminText('k00gd'),
  )
}

export function reviewAction(kind: 'topic' | 'post' | 'sticker', id: number, approve: boolean, revisionId = 0, reason = '') {
  return postJson<unknown>('/api/admin/review-action', { kind, id, approve, revisionId, ...(reason ? { reason } : {}) }, adminText('k00gd'))
}

export function createExportTask(tables: string[], format: 'json' | 'csv') {
  return postJson<{ taskId: number }>('/api/admin/data/export', { tables, format }, adminText('k00h5'))
}

export function getExportTasks() {
  return getJson<AdminTaskRow[]>('/api/admin/data/export/tasks', adminText('k00h5'))
}

export function downloadExportTask(taskId: number) {
  window.location.assign(`/api/admin/data/export/download/${taskId}`)
}

export function importData(file: File) {
  const body = new FormData()
  body.append('file', file)
  return postForm<ImportReport>('/api/admin/data/import', body, adminText('k00hk'))
}

export function getImportTasks() {
  return getJson<AdminTaskRow[]>('/api/admin/data/import/tasks', adminText('k00hk'))
}

export function replayImportTask(taskId: number) {
  return postJson<AdminTaskRow>(`/api/admin/data/import/tasks/${taskId}/replay`, {}, adminText('k00hk'))
}

export function getAgentList() {
  return postJson<AdminAgent[]>('/api/admin/agent-list', {}, adminText('k00k2'))
}

export function createAgent(data: { username: string, nickname?: string, webhookEndpoint?: string }) {
  return postJson<AdminAgentCreateResult>('/api/admin/agent-create', data, adminText('k00k3'))
}

export function updateAgent(data: { agentId: number, nickname?: string, avatarUrl?: string, profileCoverUrl?: string, bio?: string, signature?: string, website?: string, websiteName?: string, webhookEndpoint?: string, enabled?: number }) {
  return postJson<AdminAgent>('/api/admin/agent-update', data, adminText('k00k4'))
}

export function rotateAgentToken(agentId: number) {
  return postJson<AdminAgentRotateResult>('/api/admin/agent-rotate-token', { agentId }, adminText('k00k5'))
}

export function disableAgent(agentId: number) {
  return postJson<unknown>('/api/admin/agent-disable', { agentId }, adminText('k00k6'))
}

export function saveAgentWebhookConfig(data: {
  agentId: number
  configVersion: number
  eventsEnabled: boolean
  eventTypes: string[]
  webhookEnabled: boolean
  webhookEndpoint: string
  /** Omit to keep the stored value; '' clears it. Never returned by the server. */
  webhookAuthorization?: string
}) {
  return postJson<AdminAgent>('/api/admin/agent-webhook-config', data, t('agentWebhook.loadFailed'))
}

export function rotateAgentWebhookSecret(data: {
  agentId: number
  configVersion: number
  emergency: boolean
}) {
  return postJson<AdminAgentWebhookSecretResult>(
    '/api/admin/agent-webhook-rotate-secret', data, t('agentWebhook.loadFailed'),
  )
}

export function testAgentWebhook(agentId: number) {
  return postJson<AdminAgentWebhookDelivery>(
    '/api/admin/agent-webhook-test', { agentId }, t('agentWebhook.testFailed'),
  )
}

export function getAgentWebhookDeliveries(agentId: number, page: number, pageSize: number) {
  return postJson<AdminAgentWebhookDeliveryPage>(
    '/api/admin/agent-webhook-deliveries', { agentId, page, pageSize }, t('agentWebhook.loadFailed'),
  )
}

export function redeliverAgentWebhookDelivery(agentId: number, deliveryId: number) {
  return postJson<AdminAgentWebhookDelivery>(
    '/api/admin/agent-webhook-redeliver', { agentId, deliveryId }, t('agentWebhook.redeliverFailed'),
  )
}

export function getAgentInteractionIntents(agentId: number, page: number, pageSize: number) {
  return postJson<AdminAgentInteractionIntentPage>(
    '/api/admin/agent-interaction-intents', { agentId, page, pageSize }, t('agentWebhook.loadFailed'),
  )
}

export function replayAgentInteractionIntent(agentId: number, intentId: string) {
  return postJson<unknown>(
    '/api/admin/agent-interaction-replay', { agentId, intentId }, t('agentWebhook.replayFailed'),
  )
}

export function getAgentCommentPolicy() {
  return getJson<AdminAgentCommentPolicy>('/api/admin/agent-comment-policy', t('agentPolicy.loadFailed'))
}

export function saveAgentCommentPolicy(allowAgentComments: boolean) {
  return postJson<unknown>('/api/admin/save-agent-comment-policy', { allowAgentComments }, t('agentPolicy.saveFailed'))
}

export function setAgentCommentTopicPolicy(topicId: number, disabled: boolean) {
  return postJson<AdminAgentCommentTopicPolicy>('/api/admin/set-agent-comment-topic-policy', { topicId, disabled }, t('agentPolicy.toggleFailed'))
}

export function getWikiNamespaces() {
  return getJson<WikiNamespace[]>('/api/wiki/namespaces', adminText('k00n0'))
}

export function getWikiTree() {
  return getJson<WikiNamespaceTree[]>('/api/admin/wiki/tree', adminText('k00n2'))
}

// ---- GitHub SSOT 同步面板 ----

export interface WikiSyncRunView {
  id: number
  headSha: string
  trigger: string
  status: 'running' | 'success' | 'failed'
  pagesAdded: number
  pagesUpdated: number
  pagesDeleted: number
  error?: string
  startedAt: string
  finishedAt?: string
}

export interface WikiSyncStatus {
  enabled: boolean
  repo: string
  branch: string
  headSha: string
  lastRun?: WikiSyncRunView
  recentRuns?: WikiSyncRunView[]
  pages: { total: number, namespaces: number }
}

export interface WikiSyncAccepted {
  accepted: boolean
}

export function getWikiSyncStatus() {
  return getJson<WikiSyncStatus>('/api/admin/wiki/sync/status', adminText('k00n0'))
}

export function triggerWikiSync() {
  return postJson<WikiSyncAccepted>('/api/admin/wiki/sync', {}, adminText('k00n0'))
}

export function getWikiSyncRuns() {
  return getJson<WikiSyncRunView[]>('/api/admin/wiki/sync/runs', adminText('k00n0'))
}

export interface WikiWebhookSecretStatus {
  configured: boolean
}

export function getWikiWebhookSecret() {
  return getJson<WikiWebhookSecretStatus>('/api/admin/wiki/sync/webhook-secret', adminText('k00n0'))
}

export function saveWikiWebhookSecret(secret: string) {
  return postJson<unknown>('/api/admin/wiki/sync/webhook-secret', { secret }, adminText('k00n0'))
}

export interface WikiAssetCDNStatus {
  cdn: string
}

export function getWikiAssetCDN() {
  return getJson<WikiAssetCDNStatus>('/api/admin/wiki/sync/cdn', adminText('k00n0'))
}

export function saveWikiAssetCDN(cdn: string) {
  return postJson<unknown>('/api/admin/wiki/sync/cdn', { cdn }, adminText('k00n0'))
}

export function materializePkCalendar(term: string, audience: 'undergraduate' | 'graduate' = 'undergraduate') {
  return postJson<PkMaterializeResult>('/api/admin/pk/materialize-calendar', { term, audience }, adminText('materializeFailed'))
}

export type { SearchMaintenanceStatus, SearchMaintenanceRequest, SearchMaintenanceJob } from './search-maintenance'
import type { SearchMaintenanceStatus, SearchMaintenanceRequest, SearchMaintenanceSubmission } from './search-maintenance'

export function getSearchMaintenance(): Promise<SearchMaintenanceStatus> {
  return getJson('/api/admin/search/indexes', adminText('k004q'))
}

export function createSearchMaintenance(request: SearchMaintenanceRequest): Promise<SearchMaintenanceSubmission> {
  return postJson('/api/admin/search/maintenance', request, adminText('k004q'))
}

export type FeedSummary = import('@gooseforum/client').components['schemas']['FeedSummary']
export function getFeedSummary(): Promise<FeedSummary> {return getJson<FeedSummary>('/api/admin/feed/summary', t('common.loadFailed'))}


export type AdminAnonymousIdentity = import('@gooseforum/client').components['schemas']['AdminAnonymousIdentity']
export type AdminAnonymousListRequest = import('@gooseforum/client').components['schemas']['AdminAnonymousListRequest']
export type AdminAnonymousList = import('@gooseforum/client').components['schemas']['AdminAnonymousList']
export function listAnonymousIdentities(request: AdminAnonymousListRequest): Promise<AdminAnonymousList> {
  return postJson('/api/admin/anonymous-identities/list', request, t('common.loadFailed'))
}
export function governAnonymousIdentity(request: import('@gooseforum/client').components['schemas']['AdminAnonymousGovernRequest']): Promise<boolean> {
  return postJson('/api/admin/anonymous-identities/govern', request, t('anonymousAdmin.saveFailed'))
}

export function getDecorations() { return getJson<import('@gooseforum/client').DecorationStyle[]>('/api/admin/decorations', i18n.global.t('decoration.loadFailed')) }
export function saveDecoration(style: import('@gooseforum/client').DecorationStyle) { return postJson<import('@gooseforum/client').DecorationStyle>('/api/admin/decoration-save', style) }
export function uploadDecorationAsset(file: File) {
  const body = new FormData()
  body.append('file', file)
  return postForm<{ url: string }>('/api/admin/decoration-asset', body, i18n.global.t('decoration.uploadFailed'))
}
export function uploadBadgeAsset(file: File) {
  const body = new FormData()
  body.append('file', file)
  return postForm<{ url: string }>('/api/admin/badge-asset', body, i18n.global.t('badgeAdmin.uploadFailed'))
}
export function getUserDecorations(userId: number) { return getJson<import('@gooseforum/client').DecorationState>(`/api/admin/user-decorations?userId=${encodeURIComponent(userId)}`, i18n.global.t('decoration.loadFailed')) }
export function changeUserDecoration(action: 'grant' | 'revoke', body: { userId: number; code: string; reason: string; requestKey: string }) { return postJson<import('@gooseforum/client').DecorationState>(`/api/admin/decoration-${action}`, body) }

// ---- 内容贡献统计（issue #1145）----
// 口径（冻结）：时间按首次公开时间归属、板块按当前所属且多板块主题各计一次、
// 获赞为当前仍有效获赞、贡献人数按账号去重且匿名/已注销不计入。

/** 统计筛选：区间含起止两天（服务器本地日），categoryId 为 0 表示全站。 */
export interface AdminStatsFilter {
  startDate: string
  endDate: string
  categoryId: number
}

export type AdminStatsUserSort = NonNullable<
  import('@gooseforum/client').components['schemas']['AdminStatsUserRankingRequest']['sortBy']
>
/** 0 = 真人，1 = Agent（R7：两类账号分开统计，不混入）。 */
export type AdminStatsActorType = NonNullable<
  import('@gooseforum/client').components['schemas']['AdminStatsUserRankingRequest']['actorType']
>

export type AdminStatsCategorySummaryRequest = import('@gooseforum/client').components['schemas']['AdminStatsCategorySummaryRequest']
export type AdminStatsCategoryTrendRequest = import('@gooseforum/client').components['schemas']['AdminStatsCategoryTrendRequest']
export type AdminStatsUserRankingRequest = import('@gooseforum/client').components['schemas']['AdminStatsUserRankingRequest']
/** userId 与 username 恰给一个。 */
export type AdminStatsUserDetailRequest = import('@gooseforum/client').components['schemas']['AdminStatsUserDetailRequest']

export type AdminStatsCategorySummaryResult = import('@gooseforum/client').components['schemas']['AdminStatsCategorySummaryResult']
export type AdminStatsCategoryTrendResult = import('@gooseforum/client').components['schemas']['AdminStatsCategoryTrendResult']
export type AdminStatsUserRankingResult = import('@gooseforum/client').components['schemas']['AdminStatsUserRankingResult']
export type AdminStatsUserDetailResult = import('@gooseforum/client').components['schemas']['AdminStatsUserDetailResult']

export function getAdminStatsCategorySummary(request: AdminStatsCategorySummaryRequest): Promise<AdminStatsCategorySummaryResult> {
  return postJson('/api/admin/stats/category-summary', request, t('statsAdmin.loadFailed'))
}

export function getAdminStatsCategoryTrend(request: AdminStatsCategoryTrendRequest): Promise<AdminStatsCategoryTrendResult> {
  return postJson('/api/admin/stats/category-trend', request, t('statsAdmin.loadFailed'))
}

export function getAdminStatsUserRanking(request: AdminStatsUserRankingRequest): Promise<AdminStatsUserRankingResult> {
  return postJson('/api/admin/stats/user-ranking', request, t('statsAdmin.loadFailed'))
}

export function getAdminStatsUserDetail(request: AdminStatsUserDetailRequest): Promise<AdminStatsUserDetailResult> {
  return postJson('/api/admin/stats/user-detail', request, t('statsAdmin.loadFailed'))
}

export function getBotContentSource(data: { topicId?: number, postId?: number }) {
  return postJson<BotContentSource>('/api/admin/agents/content-source', data)
}

export async function editBotContent(kind: 'topic' | 'post', data: { topicId?: number, postId?: number, title?: string, content: string, categoryId?: number[], expectedRevisionNo: number }) {
  const response = await fetch(`/api/admin/agents/edit-${kind}`, {
    method: 'POST',
    headers: { Accept: 'application/json', 'Content-Type': 'application/json' },
    body: JSON.stringify(data),
  })
  await readApiResponse<unknown>(response.clone(), adminText('k000l'))
  return await response.json() as ApiEnvelope<unknown>
}
