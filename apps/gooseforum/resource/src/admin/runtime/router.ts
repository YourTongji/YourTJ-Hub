import { adminText } from '@/admin/runtime/i18n-text'
import { canVisitAdminPath, firstAdminPath } from '@/admin/runtime/access'
import { createRouter, createWebHistory } from 'vue-router'

const settingsPages = {
  '/admin/settings/site-info': 'site-info',
  '/admin/settings/mail': 'mail',
  '/admin/settings/security': 'security',
  '/admin/settings/posting': 'posting',
  '/admin/settings/rate-limit': 'rate-limit',
  '/admin/settings/mcp': 'mcp',
  '/admin/settings/ai-summary': 'ai-summary',
  '/admin/settings/announcement': 'announcement',
  '/admin/settings/http-notify': 'http-notify',
  '/admin/settings/storage': 'storage',
  '/admin/settings/terms': 'terms',
  '/admin/settings/privacy': 'privacy',
  '/admin/settings/onesystem': 'onesystem',
  '/admin/settings/schedule': 'schedule',
} as const

export const adminRouter = createRouter({
  history: createWebHistory(),
  routes: [
    {
      path: '/admin',
      component: () => import('@/admin/pages/StatsPage.vue'),
    },
    { path: '/admin/anonymous-identities', component: () => import('@/admin/pages/management/AnonymousManagementPage.vue') },
    { path: '/admin/feed-statistics', component: () => import('@/admin/pages/FeedStatisticsPage.vue') },
    {
      path: '/admin/users',
      component: () => import('@/admin/pages/management/UsersManagementPage.vue'),
    },
    {
      path: '/admin/agents',
      component: () => import('@/admin/pages/management/AgentsManagementPage.vue'),
    },
    {
      path: '/admin/agent-comment-policy',
      component: () => import('@/admin/pages/management/AgentCommentPolicyPage.vue'),
    },
    {
      path: '/admin/roles',
      component: () => import('@/admin/pages/management/RolesManagementPage.vue'),
    },
    {
      path: '/admin/categories',
      component: () => import('@/admin/pages/management/CategoriesManagementPage.vue'),
    },
    {
      path: '/admin/posts',
      component: () => import('@/admin/pages/management/PostsManagementPage.vue'),
    },
    {
      path: '/admin/links',
      component: () => import('@/admin/pages/management/LinksManagementPage.vue'),
    },
    {
      path: '/admin/wiki',
      component: () => import('@/admin/pages/WikiManage.vue'),
    },
    {
      path: '/admin/sponsors',
      component: () => import('@/admin/pages/management/SponsorsManagementPage.vue'),
    },
    { path: '/admin/decorations', component: () => import('@/admin/pages/management/DecorationsManagementPage.vue') },
    { path: '/admin/user-decorations', component: () => import('@/admin/pages/management/UserDecorationsManagementPage.vue') },
    {
      path: '/admin/inbox-mail',
      component: () => import('@/admin/pages/management/inbox/InboxMailPage.vue'),
    },
    {
      path: '/admin/badges',
      component: () => import('@/admin/pages/management/BadgesManagementPage.vue'),
    },
    {
      path: '/admin/stickers',
      component: () => import('@/admin/pages/management/StickersManagementPage.vue'),
    },
    {
      path: '/admin/sticker-market',
      component: () => import('@/admin/pages/management/StickerMarketManagementPage.vue'),
    },
    {
      path: '/admin/files/resources',
      component: () => import('@/admin/pages/management/FileResourcesManagementPage.vue'),
    },
    {
      path: '/admin/opt-records',
      component: () => import('@/admin/pages/management/OptRecordsManagementPage.vue'),
    },
    {
      path: '/admin/review-queue',
      component: () => import('@/admin/pages/management/ReviewQueueManagementPage.vue'),
    },
    {
      path: '/admin/search',
      component: () => import('@/admin/pages/management/SearchIndexesPage.vue'),
    },
    {
      path: '/admin/data',
      component: () => import('@/admin/pages/management/DataManagementPage.vue'),
    },
    {
      path: '/admin/settings/site-chrome',
      component: () => import('@/admin/pages/management/SiteChromeManagementPage.vue'),
    },
    { path: '/admin/settings/campus-calendar', component: () => import('@/admin/pages/CampusCalendarRulesPage.vue') },
    { path: '/admin/settings/ai-moderation', component: () => import('@/admin/pages/AiModerationSettingsPage.vue') },
    ...Object.entries(settingsPages).map(([path, kind]) => ({
      path,
      component: () => import('@/admin/pages/AdminSettingsPage.vue'),
      meta: { pageProps: { kind } },
    })),
    {
      path: '/admin/unknown',
      component: () => import('@/admin/pages/AdminPlaceholderPage.vue'),
      meta: {
        pageProps: {
          title: adminText('k002d'),
          description: adminText('k002e'),
        },
      },
    },
    {
      path: '/admin/:pathMatch(.*)*',
      redirect: '/admin',
    },
  ],
})

adminRouter.beforeEach((to) => {
  const path = to.path.replace(/\/+$/, '') || '/admin'
  if (canVisitAdminPath(path)) {
    return true
  }
  const fallback = firstAdminPath()
  return fallback === path ? true : fallback
})
