import { h, shallowRef, Transition } from 'vue'
import type { PreparedPage } from '../../../src/runtime/router'
import type { PagePayload } from '@gooseforum/client'
import { createBrowserApp as createApp } from './create-app'
import PublishPage from '../../../src/site/pages/PublishPage.vue'
import { i18n, setLocale } from '../../../src/runtime/i18n'
import { installNavigation } from '../../../src/runtime/router'
import { pageRequiresDocumentReload } from '../../../src/runtime/document-boundary'
import { resetFeedAccount } from '../../../src/runtime/feed-telemetry'
import { applyThemeTemporary, type SiteTheme } from '../../../src/runtime/site-theme'
import '../../../src/styles/resource.css'
await setLocale((new URLSearchParams(location.search).get('lang') || 'zh') as 'zh' | 'en' | 'ja' | 'de')
applyThemeTemporary((new URLSearchParams(location.search).get('theme') || 'gf-light') as SiteTheme)
;(window as unknown as { testSetLocale: typeof setLocale }).testSetLocale = setLocale
;(window as unknown as { testToolbarLabels: () => Record<string,string> }).testToolbarLabels = () => Object.fromEntries(['code','link','list','quote','italic','bold','upload'].map(type => [type, i18n.global.t('editor.menu.' + type)]))
const layout = {
  site: {
    name: 'yourtj',
    description: '侧栏折叠夹具',
    logo: '',
    favicon: '',
    brandType: 'text',
    brandText: 'yourtj',
    brandImage: '',
  },
  viewer: {
    id: 7,
    username: '',
    email: '',
    avatarUrl: '',
    isAuthenticated: true,
    canAccessAdmin: false,
    isModerator: false,
    requiresEmailVerification: false,
    adminPermissions: [],
  },
  sidebar: {
    main: [],
    resources: [{ key: 'status', label: '运行状态', url: 'https://status.yourtj.de' }],
    groups: [{ key: 'custom', title: '自定义', items: [{ key: 'custom-a', label: '自定义入口', url: '/custom' }] }],
    categories: Array.from({ length: 8 }, (_, index) => ({
      id: index + 1,
      label: `分类 ${index + 1}`,
      url: `/c/${index + 1}`,
      color: '#10b981',
    })),
    activeKey: 'topics',
  },
  footer: { links: [{ name: 'About', url: '/about' }], primary: ['© yourtj'] },
  unread: { notifications: false, messages: false, moderationReports: false },
  posting: { maxTitleLength: 80 },
  theme: { enabled: false, current: 'gf-light', themeColor: '#fbfdff' },
  umamiEnabled: false,
}
;(window as any).fixtureLayout = layout
const page = {
  layout,
  props: { topicId: 17, isEditing: true, categories: [{ id: 1, name: '校园生活', color: '#059669' }], topic: {
    title: '修改后重新提交', content: '修改正文和图片后，可以重新提交审核。', categoryIds: [1], contentType: new URLSearchParams(location.search).get('type') === '2' ? 2 : 3,
    images: ['/assets/test/fixtures/browser/topic-feed-art.svg'],
  } } as any,
}
// Exercise the same route preparation and editor guard registration as the site.
const currentPage = shallowRef<PreparedPage>({
  payload: {
    component: 'publish.index',
    url: location.pathname + location.search,
    ...page,
  } as PagePayload,
  component: PublishPage,
})
const router = installNavigation(currentPage.value, { render: () => null }, (next) => {
  currentPage.value = next
}, (next) => pageRequiresDocumentReload(currentPage.value.payload, next.payload))
const app = createApp({ render: () => h(Transition, { name: 'gf-page' }, () => h(currentPage.value.component, { key: currentPage.value.payload.url, layout: currentPage.value.payload.layout, props: currentPage.value.payload.props })) }).use(i18n).use(router)
await router.isReady()
;(window as any).testLeavePublish = async (path = '/drafts?test=held') => {
  await router.push(path)
  return router.currentRoute.value.fullPath
}
app.mount('#app')
