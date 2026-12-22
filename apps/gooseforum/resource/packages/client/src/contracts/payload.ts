import type { UserDecoration } from './decoration.js'
export interface PagePayload<TProps = unknown, TComponent extends string = string> {
  component: TComponent
  props: TProps
  meta: PageMeta
  layout: LayoutPayload
  url: string
  version: string
}

export interface PageMeta {
  title: string
  description?: string
  canonical?: string
  prevUrl?: string
  nextUrl?: string
  robots?: string
  openGraph?: {
    title?: string
    description?: string
    type?: string
    url?: string
    siteName?: string
    image?: string
    publishedTime?: string
    modifiedTime?: string
    author?: string
    section?: string
    tags?: string[]
  }
  twitter?: {
    card?: string
    title?: string
    description?: string
    image?: string
  }
  jsonLd?: unknown
}

export interface ErrorPageProps {
  code: string
  title: string
  messageCode?: string
  params?: Record<string, unknown>
}

export interface LoginPageProps {
  /** Public advisory state; the server revalidates every registration. */
  passwordSignupState?: 'open' | 'disabled' | 'daily_limit' | 'mail_unavailable' | 'unavailable'
  tongjiRegistration?: boolean
  initialMode: 'login' | 'register' | 'forgot'
  redirectUrl: string
  githubUrl: string
  githubReady: boolean
  googleUrl: string
  tongjiReady?: boolean
  tongjiUrl?: string
  tongjiNotice?: string
  appleReady?: boolean
  googleReady: boolean
  termsOfServiceEnabled: boolean
  privacyPolicyEnabled: boolean
  allowedDomains: string[]
  // issue #1278: 站点关闭验证码时前端不渲染、不校验验证码；缺省按开启处理。
  captchaRequired?: boolean
  oauthNotice: boolean
}

export interface ResetPasswordPageProps {
  token: string
}

export interface LayoutPayload {
  dailyRanking?: boolean
  site: SitePayload
  viewer: ViewerPayload
  header?: NavItemPayload[]
  sidebar: SidebarPayload
  footer: FooterPayload
  unread: UnreadStatusPayload
  posting: PostingPayload
  theme: ThemePayload
  umamiEnabled: boolean
}

export interface PostingPayload {
  maxTitleLength: number
}

export interface ThemePayload {
  enabled: boolean
  href?: string
  colors?: Record<string, string>
  current: 'gf-light' | 'gf-dark'
  themeColor: string
}

export const siteThemeTokenKeys = [
  'color-base-100',
  'color-base-200',
  'color-base-300',
  'color-base-content',
  'color-icon-muted',
  'color-line',
  'color-primary',
  'color-primary-content',
  'color-secondary',
  'color-secondary-content',
  'color-accent',
  'color-accent-content',
  'color-neutral',
  'color-neutral-content',
  'color-info',
  'color-info-content',
  'color-success',
  'color-success-content',
  'color-warning',
  'color-warning-content',
  'color-error',
  'color-error-content',
  'radius-selector',
  'radius-field',
  'radius-box',
  'size-selector',
  'size-field',
  'border',
  'depth',
] as const

export type SiteThemeTokenKey = typeof siteThemeTokenKeys[number]

export interface SiteThemeTokens {
  'color-base-100': string
  'color-base-200': string
  'color-base-300': string
  'color-base-content': string
  'color-icon-muted': string
  'color-line': string
  'color-primary': string
  'color-primary-content': string
  'color-secondary': string
  'color-secondary-content': string
  'color-accent': string
  'color-accent-content': string
  'color-neutral': string
  'color-neutral-content': string
  'color-info': string
  'color-info-content': string
  'color-success': string
  'color-success-content': string
  'color-warning': string
  'color-warning-content': string
  'color-error': string
  'color-error-content': string
  'radius-selector': string
  'radius-field': string
  'radius-box': string
  'size-selector': string
  'size-field': string
  border: string
  depth: string
}

export function createEmptySiteThemeTokens(): SiteThemeTokens {
  return {
    'color-base-100': '',
    'color-base-200': '',
    'color-base-300': '',
    'color-base-content': '',
    'color-icon-muted': '',
    'color-line': '',
    'color-primary': '',
    'color-primary-content': '',
    'color-secondary': '',
    'color-secondary-content': '',
    'color-accent': '',
    'color-accent-content': '',
    'color-neutral': '',
    'color-neutral-content': '',
    'color-info': '',
    'color-info-content': '',
    'color-success': '',
    'color-success-content': '',
    'color-warning': '',
    'color-warning-content': '',
    'color-error': '',
    'color-error-content': '',
    'radius-selector': '',
    'radius-field': '',
    'radius-box': '',
    'size-selector': '',
    'size-field': '',
    border: '',
    depth: '',
  }
}

export function cloneSiteThemeTokens(tokens: SiteThemeTokens): SiteThemeTokens {
  return { ...tokens }
}

export interface SiteThemeConfig {
  version: number
  enabled: boolean
  themes: SiteThemeDefinition[]
  prepublish?: SiteThemePrepublish
  publishedAt?: string
}

export interface SiteThemeDefinition {
  name: 'gf-light' | 'gf-dark'
  label: string
  colorScheme: 'light' | 'dark'
  tokens: SiteThemeTokens
}

export interface SiteThemePrepublish {
  enabled: boolean
  themes: SiteThemeDefinition[]
  updatedAt?: string
}

export interface ThemePreviewProps {
  theme: SiteThemeConfig
  defaults: SiteThemeConfig
}

export type UnreadBadgeStyle = 'number' | 'dot'

export type UnreadBadgeCategory = 'replies' | 'mentions' | 'likes' | 'following' | 'system'

export interface NotificationPreferences {
  badgeStyle: UnreadBadgeStyle
  badgeCategories: UnreadBadgeCategory[]
}

export interface UnreadStatusPayload {
  notifications: boolean
  messages: boolean
  badgeCategories?: UnreadBadgeCategory[]
  badgeStyle?: UnreadBadgeStyle
  notificationCount?: number
  messageCount?: number
  moderationReports?: boolean
  latestNotificationType?: string
  /** 最新一条未读通知的 id（单调递增；仅在有未读时存在）。 */
  latestUnreadId?: number
  inboxMail?: boolean
  unreadCount?: number
  claimable?: boolean
}

export interface SitePayload {
  name: string
  description: string
  url?: string
  logo: string
  favicon: string
  brandType: string
  brandText: string
  brandImage: string
  /**
   * 外链免确认白名单（issue #1200）：小写主机名，条目覆盖其全部子域；
   * 命中且风险为 normal_external 的站外链接跳过确认弹层。
   */
  trustedExternalDomains: string[]
}

export interface ViewerPayload {
  id: number
  username: string
  email: string
  decoration?: UserDecoration
  avatarUrl: string
  isAuthenticated: boolean
  canAccessAdmin: boolean
  isModerator: boolean
  requiresEmailVerification: boolean
  adminPermissions: number[]
  canManageAgents?: boolean
}

export interface CategoryNavPayload {
  id: number
  label: string
  url: string
  /** 后台配置的分类图标（emoji/短文本），空值由前端回退为名称首字。 */
  icon?: string
  color: string
}

export interface NavItemPayload {
  key: string
  label: string
  i18nLabel?: string
  url: string
}

export interface SidebarPayload {
  main?: NavItemPayload[]
  resources?: NavItemPayload[]
  groups?: Array<{
    key: string
    title: string
    i18nLabel?: string
    items: NavItemPayload[]
  }>
  categories: CategoryNavPayload[]
  activeKey: string
  /** 侧栏模式：wiki 模式下替换左栏为 wiki 导航树。 */
  mode?: 'forum' | 'wiki'
  /** wiki 模式下的左栏导航树（wiki 模式才填充）。 */
  wikiTree?: WikiTreeNamespace[]
}

export interface WikiTreeNode {
  /** A Markdown page or a non-clickable repository directory. */
  kind: 'page' | 'directory'
  pageId: number
  path: string
  title: string
  active: boolean
  children: WikiTreeNode[]
}

export interface WikiTreeNamespace {
  name: string
  label: string
  nodes: WikiTreeNode[]
}

export interface FooterPayload {
  links: Array<{ name: string; url: string }>
  primary: string[]
}

export interface PaginationPayload {
  page: number
  nextPage: number
  hasNext: boolean
  nextUrl: string
}

export interface SeenProof {
  token: string
  topicIds: number[]
  issuedAt: number
  expiresAt: number
}
export interface SeenPatch {
  proof: string
  seen: Record<number, number>
}
export interface FeedRefreshRequest {
  seenPatches?: SeenPatch[]
  replaceSnapshotId?: string
}
export interface FeedReconcileRequest {
  topicIds: number[]
  /** Regular feeds may retain their viewer's public topics; For You defaults to false. */
  includeOwn?: boolean
}
export interface FeedSessionResponse {
  viewerId: number
  topics: TopicPayload[]
  removedIds: number[]
  seenProofs: SeenProof[]
  snapshotId: string
  pagination?: PaginationPayload
  available: boolean
  seenConfirmed: boolean
}
export interface HomeProps {
  /** Browser-only recovery marker; never serialized by the server. */
  sessionLost?: boolean
  sessionCursorExpired?: boolean
  snapshotId?: string
  seenProofs?: SeenProof[]
  actualSort?: string
  degradeReason?: string
  feedTrace?: string
  /** Server-defined sort keys include following (sign-in required), solved and unsolved (questions only). */
  sort: string
  tabs: Array<{ key: string; label?: string; url: string; active: boolean }>
  topics: TopicPayload[]
  /** Follow nextUrl verbatim: following uses an account-scoped chronological cursor. */
  pagination: PaginationPayload
  announcement: {
    enabled: boolean
    html: string
    publishedAt?: string
    items?: Array<{ id: string; title: string; html: string }>
  }
}

export interface TopicDetailProps {
  topic: TopicDetailPayload
  postStream: PostWindowPayload
  hotTopics: TopicPayload[]
  permissions: {
    isOwnTopic: boolean
    canManageAgentReplies?: boolean
    canPost: boolean
    canModerateTopic: boolean
  }
}

export interface TopicDetailPayload {
  solved?: boolean
  /** Missing on older servers; defaults to allowing Agent replies. */
  agentRepliesDisabled?: boolean
  id: number
  title: string
  description: string
  firstImageUrl?: string
  images?: string[]
  url: string
  topicStatus: number
  processStatus: number
  authorDeleted: boolean
  moderatorRemoved: boolean
  author: {
    kind?: 'member' | 'persona' | 'anonymous'
    publicUid?: string
    profileUrl?: string
    id: number
    username: string
    nickname?: string
    decoration?: UserDecoration
    avatarUrl: string
    wornBadge?: UserBadgePayload | null
  }
  participants: Array<{ kind?: 'member' | 'persona' | 'anonymous'; publicUid?: string; profileUrl?: string; id: number; username: string; nickname?: string; avatarUrl: string; decoration?: UserDecoration; wornBadge?: UserBadgePayload | null }>
  categories: Array<{ id: number; name: string; url: string; color: string }>
  replyCount: number
  maxPostNo: number
  viewCount: number
  likeCount: number
  repostCount?: number
  isLiked: boolean
  isBookmarked: boolean
  isWatched: boolean
  isReposted?: boolean
  quotedTopic?: QuotedTopicPayload
  createdAt: string
  updatedAt: string
  contentType: 0 | 1 | 2 | 3
}

export interface PostMention {
  username: string
  userId: number
  /** UTF-16 offsets into the unchanged raw content; end is exclusive. */
  start: number
  end: number
}

export interface PostPayload {
  mentions?: PostMention[]
  id: number
  topicId: number
  postNo: number
  content: string
  renderedContent: string
  processStatus: number
  isHidden: boolean
  isAuthorDeleted: boolean
  isModeratorRemoved: boolean
  canModerate: boolean
  author: {
    kind?: 'member' | 'persona' | 'anonymous'
    publicUid?: string
    profileUrl?: string
    id: number
    username: string
    nickname?: string
    decoration?: UserDecoration
    avatarUrl: string
    wornBadge?: UserBadgePayload | null
  }
  createdAt: string
  replyToPostId?: number
  replyToUserId?: number
  replyToUsername?: string
  isOwnPost: boolean
  /** 匿名楼层（wiki 评论区，issue #524）：author 为匿名占位，前端不得渲染个人主页链接/用户卡片。 */
  isAnonymous?: boolean
  updatedAt?: string
  lastEditor?: {
    kind?: 'member' | 'persona' | 'anonymous'
    publicUid?: string
    profileUrl?: string
    id: number
    username: string
    nickname?: string
    decoration?: UserDecoration
    avatarUrl: string
    wornBadge?: UserBadgePayload | null
  }
  lastEditedAt?: string
  revisionCount: number
  likeCount: number
  isLiked: boolean
  isBookmarked: boolean
  isAnswer: boolean
  /** True when the question owner marked this reply floor as a solution. */
  isSolution?: boolean
  /** True only for the question owner on a public reply by another account. */
  canMarkSolution?: boolean
  /** Topic gallery, only on the visible first post (issue #1228). */
  images?: string[]
}

export interface ReplyTargetPayload {
  id: number
  postNo?: number
  author: {
    kind?: 'member' | 'persona' | 'anonymous'
    publicUid?: string
    profileUrl?: string
    id: number
    username: string
    nickname?: string
    decoration?: UserDecoration
    avatarUrl: string
    wornBadge?: UserBadgePayload | null
  }
  renderedContent?: string
  isAuthorDeleted?: boolean
  isModeratorRemoved?: boolean
  /** 被回复楼层为匿名（wiki 评论区，issue #524）：author 为匿名占位，前端不得渲染个人主页链接/用户卡片。 */
  isAnonymous?: boolean
  unavailable?: boolean
}

export interface PostWindowPayload {
  posts: PostPayload[]
  replyTargets: ReplyTargetPayload[]
  anchorPostId?: number
  beforePostNo?: number
  afterPostNo?: number
  hasBefore: boolean
  hasAfter: boolean
  total: number
  maxPostNo: number
}

export interface QuotedTopicPayload {
  solved?: boolean
  id: number
  title?: string
  description?: string
  url?: string
  author?: {
    kind?: 'member' | 'persona' | 'anonymous'
    publicUid?: string
    profileUrl?: string
    id: number
    username: string
    nickname?: string
    decoration?: UserDecoration
    avatarUrl: string
    wornBadge?: UserBadgePayload | null
  }
  images?: string[]
  createdAt?: string
  contentType?: 0 | 1 | 2 | 3
  unavailable?: boolean
}

export interface RepostTopicResult {
  reposted: boolean
  repostCount: number
}

export interface TopicPayload {
  solved?: boolean
  feedTrace?: string
  feedPosition?: number
  feedReason?: string
  id: number
  title: string
  description: string
  firstImageUrl?: string
  images?: string[]
  url: string
  author: {
    kind?: 'member' | 'persona' | 'anonymous'
    publicUid?: string
    profileUrl?: string
    id: number
    username: string
    nickname?: string
    decoration?: UserDecoration
    avatarUrl: string
    wornBadge?: UserBadgePayload | null
  }
  participants: Array<{ kind?: 'member' | 'persona' | 'anonymous'; publicUid?: string; profileUrl?: string; id: number; username: string; nickname?: string; avatarUrl: string; decoration?: UserDecoration; wornBadge?: UserBadgePayload | null }>
  categories: Array<{ id: number; name: string; url: string; color: string }>
  replyCount: number
  viewCount: number
  likeCount: number
  repostCount?: number
  pinWeight: number
  processStatus: number
  activityText: string
  lastUpdateTime: string
  unseen?: boolean
  /** Absent when authenticated interaction state is unavailable. */
  liked?: boolean
  bookmarked?: boolean
  reposted?: boolean
  quotedTopic?: QuotedTopicPayload
  contentType: 0 | 1 | 2 | 3
}

export interface ModerationPageProps {
  categoryTabs: Array<{ key: string; label?: string; url: string; active: boolean }>
  topics: TopicPayload[]
  pagination: {
    page: number
    nextPage: number
    hasNext: boolean
    nextUrl: string
  }
}

export interface ModerationLogSubject {
  type: 'topic' | 'post' | 'category' | 'user' | 'system' | string
  id: number
  title: string
  url?: string
  excerpt?: string
}

export interface ModerationLogItem {
  id: number
  action: string
  actor: {
    kind?: 'member' | 'persona' | 'anonymous'
    publicUid?: string
    profileUrl?: string
    id: number
    username: string
    /** Current nickname; absent when the actor has none. */
    nickname?: string
    decoration?: UserDecoration
    avatarUrl: string
  }
  subject: ModerationLogSubject
  categories: Array<{ id: number; name: string; url: string; color: string }>
  messageCode: string
  params: Record<string, unknown>
  createdAt: string
}

export interface ModerationLogListResponse {
  items: ModerationLogItem[]
  nextCursor: number
  hasNext: boolean
}

export interface ModerationReportItem {
  id: number
  targetType: 'topic' | 'post' | 'chat_message'
  targetId: number
  targetUrl: string
  title: string
  excerpt: string
  reason: string
  note: string
  status: string
  resolution: string
  reporter: {
    id: number
    username: string
    /** Current nickname; absent when the reporter has none. */
    nickname?: string
    decoration?: UserDecoration
    avatarUrl: string
  }
  handler: {
    id: number
    username: string
    /** Current nickname; absent when the handler has none. */
    nickname?: string
    decoration?: UserDecoration
    avatarUrl: string
  }
  categories: Array<{ id: number; name: string; url: string; color: string }>
  createdAt: string
  handledAt?: string
  targetDeleted?: boolean
}

export interface ModerationReportListResponse {
  items: ModerationReportItem[]
  nextCursor: number
  hasNext: boolean
}

export interface ModerationActionPageProps {
  // 快捷审批确认页（issue #1049）：token 只在前端读取并 POST 给 preview/execute，SSR 仅提供空壳。
}

/** 快捷审批确认页视图（issue #1049）：无权限、token 无效或过期时不含目标内容。 */
export interface ModerationApprovalActionView {
  state: 'ready' | 'done' | 'processed' | 'changed' | 'expired' | 'invalid' | 'forbidden' | 'notFound' | 'failed'
  subject?: 'review.topic' | 'review.post' | 'report' | 'appeal'
  action?: 'approve' | 'reject' | 'ban' | 'hide' | 'dismiss'
  targetType?: 'topic' | 'post' | 'chat_message' | 'course_review'
  targetId?: number
  reportId?: number
  title?: string
  excerpt?: string
  anonymous?: boolean
  targetUrl?: string
  workbenchUrl: string
  expiresAt?: string
  /** 申诉复核：原审核理由与作者的申诉说明，只在站内确认页展示。 */
  originalReason?: string
  appealReason?: string
}

export interface ModerationDeletedContentView {
  contentType: 'topic' | 'post'
  contentId: number
  topicId?: number
  title: string
  content: string
  authorId: number
  authorName: string
  categories: Array<{ id: number; name: string; url: string; color: string }>
  deletedBy: number
  deletedByWho: string
  deletedAt: string
  deleteReason: string
  targetUrl: string
}

export interface UserCardPayload {
  userId: number
  username: string
  nickname: string
  decoration?: UserDecoration
  avatarUrl: string
  profileCoverUrl: string
  bio: string
  signature: string
  websiteName: string
  website: string
  prestige: number
  externalInformation: Record<string, { link?: string }>
  isAdmin: boolean
  topicCount: number
  replyCount: number
  likeReceivedCount: number
  likeGivenCount: number
  followerCount: number
  followingCount: number
  collectionCount: number
  isOnline: boolean
  isFollowing: boolean
  // viewer 视角：当前登录者与对方互相关注（issue #1320）
  isMutualFollowing: boolean
  isSelf: boolean
  displayBadges?: UserBadgePayload[]
  badges: UserBadgePayload[]
  wornBadge?: UserBadgePayload | null
  lastActiveTime: string
  createdAt: string
  isAccountClosed: boolean
}

export interface UserReplyPayload {
  id: number
  topicId: number
  postNo: number
  url: string
  excerpt: string
  createdAt: string
  liked?: boolean
  bookmarked?: boolean
  likeCount?: number
  topicTitle: string
  parentAuthor?: TopicPayload['author'] | null
  parentExcerpt?: string
  parentCreatedAt?: string
  parentPostNo?: number
  topicReplyCount: number
  topicViewCount: number
}

export interface UserRepostPayload {
  id: number
  topic: TopicPayload
  repostedAt: string
}

export interface UserProfileProps {
  user: UserCardPayload
  section: 'summary' | 'activity' | 'badges' | 'bookmarks' | 'following' | 'followers'
  activityTab: 'timeline' | 'topics' | 'reposts' | 'replies' | 'likes' | 'bookmarks' | 'following' | 'followers'
  tabs: Array<{ key: string; label?: string; url: string; active: boolean }>
  activityTabs: Array<{ key: string; label?: string; url: string; active: boolean }>
  pagination: PaginationPayload
  badges: UserBadgePayload[]
  topics: TopicPayload[]
  reposts?: UserRepostPayload[]
  activities: UserActivityPayload[]
  replies?: UserReplyPayload[]
  likes: UserLikePayload[]
  bookmarks: UserBookmarkPayload[]
  following: UserConnectionPayload[]
  followers: UserConnectionPayload[]
  isOwnProfile: boolean
  canManageAgent?: boolean
  canMessage: boolean
  canFollow: boolean
  messageUrl: string
  settingsUrl: string
  /** Profile sections as resolved for the current viewer (issue #1124). */
  visibility: UserProfileVisibility
}

export type ProfileVisibilityReason = 'signin' | 'followers' | 'mutual' | 'private'

export interface ProfileSectionVisibility {
  visible: boolean
  /** Present only when the section is hidden from this viewer. */
  reason?: ProfileVisibilityReason
  /** Present only on the owner's own profile. */
  audience?: 'everyone' | 'members' | 'followers' | 'mutual' | 'self'
}

export interface UserProfileVisibility {
  profileTopics: ProfileSectionVisibility
  profileActivity: ProfileSectionVisibility
  profileLikes: ProfileSectionVisibility
  followingList: ProfileSectionVisibility
  followersList: ProfileSectionVisibility
}

export interface BadgePayload {
  code: string
  type: string
  grantMode: string
  name: string
  description: string
  iconType: string
  iconKey: string
  iconUrl: string
  color: string
  level: string
  isEnabled: boolean
  isWearable: boolean
  sortOrder: number
}

export interface UserBadgePayload extends BadgePayload {
  source: string
  reason: string
  grantedAt: string
}

export interface UserActivityPayload {
  /** Current viewer state; omitted for guests or unavailable content. */
  liked?: boolean
  bookmarked?: boolean
  likeCount?: number
  id: number
  action: number
  subjectType: string
  subjectId: number
  contentPreview: string
  url: string
  label: string
  createdAt: string
}

export interface UserLikePayload {
  author?: TopicPayload['author']
  excerpt?: string
  thumbnailUrl?: string
  id: number
  topicId: number
  title: string
  url: string
  likedAt: string
}

export interface UserBookmarkPayload {
  author?: TopicPayload['author']
  thumbnailUrl?: string
  id: number
  type: 'topic' | 'post'
  topicId: number
  postId?: number
  postNo?: number
  title: string
  excerpt?: string
  url: string
  bookmarkedAt: string
}

export interface UserConnectionPayload {
  id: number
  username: string
  nickname: string
  decoration?: UserDecoration
  avatarUrl: string
  bio: string
  url: string
  isFollowing: boolean
  // viewer 视角：当前登录者与对方互相关注（issue #1320）
  isMutualFollowing: boolean
  isSelf: boolean
}

export interface CategoryPageProps {
  category: {
    id: number
    name: string
    description: string
    icon: string
    color: string
    url: string
  }
  sort: string
  tabs: Array<{ key: string; label?: string; url: string; active: boolean }>
  topics: TopicPayload[]
  pagination: {
    page: number
    nextPage: number
    hasNext: boolean
    nextUrl: string
  }
}

export interface LinksPageProps {
  groups: LinkGroupPayload[]
  totalCount: number
}

export interface LinkGroupPayload {
  name: string
  emoji: string
  color: string
  links: FriendLinkPayload[]
}

export interface FriendLinkPayload {
  name: string
  desc: string
  url: string
  logoUrl: string
}

export interface SponsorsPageProps {
  sections: SponsorSectionPayload[]
  totalCount: number
  content: SponsorsPageIntroPayload
  contact: SponsorsContactPayload
  rules: SponsorsRulePayload[]
}

export interface TermsPageProps {
  enabled: boolean
  contentHtml: string
}

export interface PrivacyPageProps {
  enabled: boolean
  contentHtml: string
}

export interface SponsorSectionPayload {
  key: string
  label: string
  tone: string
  sponsors: SponsorPayload[]
}

export interface SponsorPayload {
  name: string
  message: string
  link: string
  decoration?: UserDecoration
  avatarUrl: string
}

export interface SponsorsPageIntroPayload {
  title: string
  description: string
}

export interface SponsorsContactPayload {
  title: string
  description: string
  buttonText: string
  buttonLink: string
}

export interface SponsorsRulePayload {
  content: string
}

export interface NotificationsPageProps {
  loadFailed?: boolean
  category?: NotificationCategory
  filter?: NotificationFilter
  total: number
  unreadCount: number
  notifications: NotificationPayload[]
  pagination: {
    page: number
    nextPage: number
    hasNext: boolean
    nextUrl: string
  }
}

export type NotificationFilter = 'all' | 'unread'
export type NotificationCategory = 'all' | 'mentions' | 'replies' | 'likes' | 'following' | 'system'

export interface NotificationListResponse {
  items: NotificationPayload[]
  nextCursor: number
  hasNext: boolean
  unreadCount: number
}

export type NotificationTemplateKey =
  | 'notifications.templates.mention'
  | 'notifications.templates.like'
  | 'notifications.templates.repost'
  | 'notifications.templates.quote'
  | 'notifications.templates.comment'
  | 'notifications.templates.postReply'
  | 'notifications.templates.topicPost'
  | 'notifications.templates.follow'
  | 'notifications.templates.badge'
  | 'notifications.templates.wikiUpdated'
  | 'notifications.templates.reviewPending'
  | 'notifications.templates.reviewApproved'
  | 'notifications.templates.reviewRejected'
  // 审核申诉（#1114）：沿用三种审核事件类型，仅模板不同。
  | 'notifications.templates.appealSubmitted'
  | 'notifications.templates.appealApproved'
  | 'notifications.templates.appealRejected'
  | 'notifications.templates.appealStale'

export interface DraftsPageProps {
  total: number
  drafts: DraftPayload[]
  pagination: {
    page: number
    nextPage: number
    hasNext: boolean
    nextUrl: string
  }
}

export interface DraftPayload {
  id: number
  title: string
  description: string
  editUrl: string
  replyCount: number
  viewCount: number
  processStatus: number
  updatedAt: string
  createdAt: string
  categories: Array<{ id: number; name: string; url: string; color: string }>
}

// review_pending links to the author's candidate; review_approved is human-only.
// review_rejected links to content management; payload.topicTitle is masked by the server.
export interface NotificationPayload {
  id: number
  eventType: string
  isRead: boolean
  contentUnavailable?: boolean
  createdAt: string
  title: string
  content: string
  actor: {
    kind?: 'member' | 'persona' | 'anonymous'
    publicUid?: string
    profileUrl?: string
    id: number
    username: string
    /** Current nickname; absent when the actor has none. */
    nickname?: string
    decoration?: UserDecoration
    avatarUrl?: string
  }
  topic?: {
    id: number
    title: string
    url: string
  }
  payload: {
    title?: string
    content?: string
    hasDirectMention?: boolean
    templateKey?: NotificationTemplateKey
    templateParams?: NotificationTemplateParams
    actorId: number
    actorName?: string
    topicId?: number
    postId?: number
    postNo?: number
    topicTitle?: string
    metadata?: {
      followerName?: string
      badgeCode?: string
      badgeName?: string
      badgeIconUrl?: string
      profileUrl?: string
    }
  }
}

// NotificationTemplateParams 只承载正文预览；徽章/关注等结构化字段统一走 metadata。
export interface NotificationTemplateParams {
  preview?: string
}

export interface MessagesPageProps {
  conversations: ChatItemPayload[]
  suggestedUsers: UserConnectionPayload[]
}

export interface ChatItemPayload {
  id: number
  peerId: number
  peerUsername: string
  /** Current nickname; absent when the peer has none. */
  peerNickname?: string
  peerDecoration?: UserDecoration
  peerAvatar: string
  lastMsg: string
  lastMsgTime: string
  unreadCount: number
  convId: number
  peerUrl: string
}

export interface SettingsPageProps {
  user: SettingsUserPayload
  appleOAuthReady?: boolean
  googleOAuthReady: boolean
  /** issue #530：无邮箱 OAuth 绑定账号可走 set-password 首次设密（服务端门禁）。 */
  canSetPassword: boolean
  stats: {
    topicCount: number
    replyCount: number
    followerCount: number
    followingCount: number
    likeReceivedCount: number
    likeGivenCount: number
    collectionCount: number
    createdAt: string
  }
  tabs: Array<{ key: string; label?: string; url: string; active: boolean }>
}

export interface SettingsUserPayload {
  id: number
  username: string
  email: string
  /** issue #678：两阶段换绑暂存邮箱；空 = 无进行中的换绑。 */
  pendingEmail: string
  nickname: string
  locale: string
  decoration?: UserDecoration
  avatarUrl: string
  profileCoverUrl: string
  bio: string
  signature: string
  websiteName: string
  website: string
  prestige: number
  createdAt: string
  externalInformation: Record<string, { link?: string }>
  wornBadgeCode: string
  displayBadges?: UserBadgePayload[]
  badges: UserBadgePayload[]
  wearableBadges: UserBadgePayload[]
  wornBadge?: UserBadgePayload | null
}

export interface PublishPageProps {
  topicId: number
  isEditing: boolean
  categories: PublishCategoryPayload[]
  topic: {
    images?: string[]
    title: string
    content: string
    categoryIds: number[]
    topicStatus: number
    agentRepliesDisabled?: boolean
    identity?: 'member' | 'persona'
    contentType?: 0 | 1 | 2 | 3 // 0=regular, 1=question, 2=thought, 3=article
    quoteTopicId?: number
  }
  quotedTopic?: QuotedTopicPayload
}

export interface PublishCategoryPayload {
  id: number
  name: string
  color: string
}

export interface UserSearchPayload {
  id: number
  username: string
  nickname: string
  decoration?: UserDecoration
  avatarUrl: string
  bio: string
}

export interface CategorySearchPayload {
  id: number
  name: string
  slug: string
  icon: string
  color: string
  desc: string
}

export interface SearchPageProps {
  query: string
  scope: string
  topics: TopicPayload[]
  users: UserSearchPayload[]
  categories: CategorySearchPayload[]
  courses: CourseSearchPayload[]
  total: number
  usersTotal: number
  categoriesTotal: number
  coursesTotal: number
  totalPages: number
  pagination: {
    page: number
    nextPage: number
    hasNext: boolean
    nextUrl: string
  }
  failedScopes?: string[]
  searchUnavailable?: boolean
}

export interface CourseSearchPayload {
  id: number
  primaryCode: string
  name: string
  department: string
  creditX10: number
  aliases?: string[]
  // (code, teacher) 复合身份：卡片身份教师（teacher_id=0 无教师时省略）。
  teacherId?: number
  teacherName?: string
  instructors?: string[]
  terms?: string[]
  campus?: string[]
  // B1 统计投影（PRD §5.1）：非 NULL 评分均分 / 可见评价数；无评分时省略。
  ratingAvg?: number
  reviewCount?: number
}

export interface CourseCatalogPageProps {
  query: {
    keyword?: string
    department?: string[]
    term?: string[]
    campus?: string[]
    instructor?: string[]
    onlyWithReviews?: boolean
    sortBy?: string
    page: number
    size: number
  }
  courses: CourseSummaryPayload[]
  pagination: {
    page: number
    nextPage: number
    hasNext: boolean
    nextUrl: string
  }
  departments: string[]
  /** 可筛选学期（value=code，label 优先学期名），按 starts_on 倒序。 */
  terms: Array<{ value: string; label: string }>
  /** 可筛选校区（course_offering.campus 原始值），按字典序。 */
  campuses: string[]
  /** 当前登录用户已收藏的课程 id（issue #331）；未登录/无收藏时省略或为空。 */
  bookmarkedCourseIDs?: number[]
}

/** Catalog search uses Meilisearch candidates with database visibility/filter/rating validation.
 * HTTP 503 with Retry-After is a retriable failure, never an empty successful list. */
export interface CourseSummaryPayload {
  id: number
  primaryCode: string
  name: string
  department: string
  creditX10: number
  // (code, teacher) 复合身份：卡片身份教师（teacher_id=0 无教师时省略，前端显示「无教师」）。
  teacherId?: number
  teacherName?: string
  aliases?: string[]
  instructors?: string[]
  recentTerms?: string[]
  // B1 统计投影（PRD §5.1）：非 NULL 评分均分 / 可见评价数；无评分时省略。
  ratingAvg?: number
  reviewCount?: number
}

export interface CourseDetailPageProps {
  course: {
    id: number
    primaryCode: string
    name: string
    department: string
    creditX10: number
    // (code, teacher) 复合身份：卡片身份教师（teacher_id=0 无教师时省略，前端显示「无教师」）。
    teacherId?: number
    teacherName?: string
    aliases?: string[]
    // B1 统计投影（PRD §5.1）：均分 / 评论数 / 1-5 星各档计数（index 0 = 1 星）。
    // 无评分/无评价时省略（omitempty），前端按 undefined 降级展示。
    ratingAvg?: number
    reviewCount?: number
    ratingDistribution?: number[]
    // 课评范围三档（teacher 默认 / team 团队聚合 / course 课程级）。
    reviewScope?: 'teacher' | 'team' | 'course'
    // 教学团队键；reviewScope=team 时评分聚合为团队读时聚合值。
    teamKey?: string
    // team 档团队全部卡的去重教师名单（教学团队 · 张三、李四等 N 位教师）。
    teamInstructors?: string[]
    // 原名标注：本卡 EQUIVALENT/RENAMED_FROM 且 approved/merged 的旧卡名称。
    legacyNames?: string[]
    offerings?: Array<{
      id: number
      termCode: string
      termName?: string
      campus?: string
      faculty?: string
      // 班号信息（如 32000101 / 01班）；旧数据包导入的 offering 无此字段。
      classCode?: string
      className?: string
      instructors?: string[]
      ratingAvg?: number
      reviewCount?: number
    }>
  }
}

export interface CourseReviewModerationPageProps {
  // 课评审核页数据全部走 JSON API 异步加载（见 runtime/api.ts），SSR 仅提供空壳。
}

export interface CourseManagementPageProps {
  // 课程/评价管理页数据全部走 JSON API 异步加载（见 runtime/api.ts），SSR 仅提供空壳。
}

export interface SchedulePageProps {
  // 排课器课程数据全部走 PK JSON API（/api/pk/*）异步加载（见 runtime/pk-api.ts）。
  // sectionTimes：后台「设置 → 排课器作息」维护的 12 节起止时间（SSR 注入，
  // 供课表左侧时间与上午/下午/晚上分组；未配置时前端走内置默认表）。
  sectionTimes?: Array<{ section: number; start: string; end: string }>
}

// ---- wiki 分站 ----

export interface WikiNamespacePayload {
  name: string
  description: string
  pageCount: number
  updatedAt: string
  /** 首个 approved 页面的完整路径（首段 = 命名空间目录名），供首页 namespace 卡跳转。 */
  firstPagePath?: string
}

export interface WikiRecentPagePayload {
  pageId: number
  path: string
  title: string
  updatedAt: string
}

export interface WikiHomeProps {
  namespaces: WikiNamespacePayload[]
  recent: WikiRecentPagePayload[]
  /** PageManager/Admin 可见「前往管理端」。 */
  canManage: boolean
}

export interface WikiTocItem {
  level: number
  id: string
  text: string
}

export interface WikiContributorPayload {
  userId: number
  username: string
  /** GitHub noreply 邮箱可解析时的动态头像直链；自定义邮箱贡献者为空。 */
  decoration?: UserDecoration
  avatarUrl: string
  /** GitHub 主页外链（{username}）；自定义邮箱贡献者为空。 */
  githubUrl?: string
  count: number
  lastEditedAt: string
}

export interface WikiPageDetailPayload {
  id: number
  topicId: number
  namespace: string
  path: string
  title: string
  /** 服务端 goldmark 输出的渲染 HTML。 */
  content: string
  toc: WikiTocItem[]
  updatedAt: string
  likeCount: number
  viewCount: number
  postCount: number
  liked: boolean
  bookmarked: boolean
  watched: boolean
  canEdit: boolean
  publishedRevisionNo: number
  /** GitHub SSOT：仓库编辑外链（{repo}/edit/{branch}/{path}.md；未配置时为空）。 */
  editUrl?: string
  /** GitHub SSOT：仓库历史外链（{repo}/commits/{branch}/{path}.md；未配置时为空）。 */
  historyUrl?: string
}

export interface WikiDetailProps {
  page: WikiPageDetailPayload
  contributors: WikiContributorPayload[]
  /** 复用现有 TopicPayload 类型（TopicPage 的 hotTopics 同型）。 */
  hotTopics: TopicPayload[]
}

export interface UserBlocksPayload { ownerId: number; blocks: { targetUserId: number; username: string }[] }
export interface UserBlockRequest { targetUserId: number; blocked: boolean }

export interface SendChatMessageRequest { peerId: number; content: string; msgType: 1 | 2 | 3; clientMessageId?: string }


export interface ChatForwardEntry { senderName: string; avatarUrl?: string; content: string; createdAt: string; msgType: number; forwarded?: ChatForwardBundle }
export interface ChatForwardBundle { version: number; messages: ChatForwardEntry[] }
export interface ForwardChatMessagesRequest { convId: number; peerId: number; messageIds: number[]; mode: 'individual' | 'merged'; clientForwardId: string }
export interface ForwardChatMessagesResult { convId: number; messageIds: number[] }

/** Public persona profile: topics/replies only; member identity and relationships are absent. */
export interface AnonymousProfileProps {
 showContent: boolean
 persona: {kind:'persona'; publicUid:string; name:string; avatarUrl:string; profileUrl:string}
 topics: TopicPayload[]
 replies: Array<{id:number;url:string;excerpt:string}>
 topicCount:number
 replyCount:number
 page:number
 hasNext:boolean
}
