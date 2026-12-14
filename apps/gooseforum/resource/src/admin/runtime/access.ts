export enum AdminPermission {
  Admin = 0,
  UserManager = 1,
  TopicsManager = 2,
  PageManager = 3,
  RoleManager = 4,
  SiteManager = 5,
  RevealAnonymousIdentity = 7,
}

const adminPathPermissions: Record<string, AdminPermission> = {
  '/admin': AdminPermission.Admin,
  '/admin/users': AdminPermission.UserManager,
  '/admin/anonymous-identities': AdminPermission.RevealAnonymousIdentity,
  '/admin/feed-statistics': AdminPermission.Admin,
  '/admin/inbox-mail': AdminPermission.PageManager,
  '/admin/agents': AdminPermission.Admin,
  '/admin/agent-comment-policy': AdminPermission.Admin,
  '/admin/roles': AdminPermission.RoleManager,
  '/admin/categories': AdminPermission.TopicsManager,
  '/admin/posts': AdminPermission.TopicsManager,
  '/admin/links': AdminPermission.PageManager,
  '/admin/wiki': AdminPermission.PageManager,
  '/admin/sponsors': AdminPermission.PageManager,
  '/admin/decorations': AdminPermission.SiteManager,
  '/admin/user-decorations': AdminPermission.UserManager,
  '/admin/badges': AdminPermission.SiteManager,
  '/admin/stickers': AdminPermission.SiteManager,
  '/admin/sticker-market': AdminPermission.SiteManager,
  '/admin/files/resources': AdminPermission.SiteManager,
  '/admin/opt-records': AdminPermission.Admin,
  '/admin/review-queue': AdminPermission.SiteManager,
  '/admin/search': AdminPermission.SiteManager,
  '/admin/data': AdminPermission.SiteManager,
  '/admin/settings/site-info': AdminPermission.SiteManager,
  '/admin/settings/mail': AdminPermission.SiteManager,
  '/admin/settings/security': AdminPermission.SiteManager,
  '/admin/settings/posting': AdminPermission.SiteManager,
  '/admin/settings/rate-limit': AdminPermission.SiteManager,
  '/admin/settings/mcp': AdminPermission.SiteManager,
  '/admin/settings/ai-summary': AdminPermission.SiteManager,
  '/admin/settings/ai-moderation': AdminPermission.SiteManager,
  '/admin/settings/http-notify': AdminPermission.SiteManager,
  '/admin/settings/storage': AdminPermission.SiteManager,
  '/admin/settings/terms': AdminPermission.SiteManager,
  '/admin/settings/privacy': AdminPermission.SiteManager,
  '/admin/settings/onesystem': AdminPermission.SiteManager,
  '/admin/settings/schedule': AdminPermission.SiteManager,
  '/admin/settings/campus-calendar': AdminPermission.SiteManager,
  '/admin/settings/site-chrome': AdminPermission.SiteManager,
  '/admin/settings/announcement': AdminPermission.PageManager,
  '/admin/unknown': AdminPermission.PageManager,
}

const adminEntryPaths = [
  '/admin',
  '/admin/users',
  '/admin/anonymous-identities',
  '/admin/feed-statistics',
  '/admin/inbox-mail',
  '/admin/agents',
  '/admin/agent-comment-policy',
  '/admin/posts',
  '/admin/categories',
  '/admin/roles',
  '/admin/links',
  '/admin/wiki',
  '/admin/sponsors',
  '/admin/decorations',
  '/admin/user-decorations',
  '/admin/badges',
  '/admin/stickers',
  '/admin/sticker-market',
  '/admin/files/resources',
  '/admin/opt-records',
  '/admin/review-queue',
  '/admin/search',
  '/admin/data',
  '/admin/settings/site-info',
  '/admin/settings/mail',
  '/admin/settings/security',
  '/admin/settings/posting',
  '/admin/settings/rate-limit',
  '/admin/settings/mcp',
  '/admin/settings/ai-summary',
  '/admin/settings/ai-moderation',
  '/admin/settings/storage',
  '/admin/settings/terms',
  '/admin/settings/privacy',
  '/admin/settings/onesystem',
  '/admin/settings/schedule',
  '/admin/settings/campus-calendar',
  '/admin/settings/site-chrome',
  '/admin/settings/announcement',
  '/admin/settings/http-notify',
  '/admin/unknown',
]

let permissions = new Set<number>()
let canManageAgents = false

export function configureAdminAccess(values: number[] = [], agentManagement = false) {
  permissions = new Set(values)
  canManageAgents = agentManagement
}

export function hasAdminPermission(permission: AdminPermission) {
  return permissions.has(permission) || (permission !== AdminPermission.RevealAnonymousIdentity && permissions.has(AdminPermission.Admin))
}

export function canVisitAdminPath(path: string) {
  if (path === '/admin/inbox-mail') {
    return hasAdminPermission(AdminPermission.PageManager) || hasAdminPermission(AdminPermission.SiteManager)
  }
  if (path === '/admin/agents' && canManageAgents) return true
  if (path === '/admin/anonymous-identities') {
    return hasAdminPermission(AdminPermission.UserManager) && hasAdminPermission(AdminPermission.RevealAnonymousIdentity)
  }
  const permission = adminPathPermissions[path]
  return permission !== undefined && hasAdminPermission(permission)
}

export function firstAdminPath() {
  return adminEntryPaths.find(canVisitAdminPath) || '/admin/unknown'
}
