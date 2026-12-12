import { h } from 'vue'
import type { PagePayload } from '@gooseforum/client'
import { createBrowserApp as createApp } from './create-app'
import PublishPage from '../../../src/site/pages/PublishPage.vue'
import { i18n, setLocale } from '../../../src/runtime/i18n'
import { installNavigation } from '../../../src/runtime/router'
import { resetFeedAccount } from '../../../src/runtime/feed-telemetry'
import { applyThemeTemporary, type SiteTheme } from '../../../src/runtime/site-theme'
import '../../../src/styles/resource.css'
await setLocale((new URLSearchParams(location.search).get('lang') || 'zh') as 'zh' | 'en' | 'ja' | 'de')
applyThemeTemporary((new URLSearchParams(location.search).get('theme') || 'gf-light') as SiteTheme)
;(window as unknown as { testSetLocale: typeof setLocale }).testSetLocale = setLocale
;(window as unknown as { testToolbarLabels: () => Record<string,string> }).testToolbarLabels = () => Object.fromEntries(['code','link','list','quote','italic','bold','upload'].map(type => [type, i18n.global.t('editor.menu.' + type)]))
const page = {
  layout: { viewer: { id: 7, isAuthenticated: true }, posting: {} } as any,
  props: { topicId: 17, isEditing: true, categories: [{ id: 1, name: '校园生活', color: '#059669' }], topic: {
    title: '修改后重新提交', content: new URLSearchParams(location.search).get('body') ?? '修改正文和图片后，可以重新提交审核。', categoryIds: [1], contentType: new URLSearchParams(location.search).get('type') === '2' ? 2 : 3,
    images: ['/assets/test/fixtures/browser/topic-feed-art.svg'],
  } } as any,
}
// Exercise the same route preparation and editor guard registration as the site.
const router = installNavigation({
  payload: {
    component: 'publish.index',
    url: location.pathname + location.search,
    ...page,
  } as PagePayload,
  component: PublishPage,
}, { render: () => null }, () => {})
const app = createApp({ render: () => h(PublishPage, page) }).use(i18n).use(router)
await router.isReady()
;(window as unknown as { testLeavePublish: () => Promise<string> }).testLeavePublish = async () => {
  await router.push('/leave')
  return router.currentRoute.value.path
}
;(window as unknown as { testStalePublishDestination: () => void }).testStalePublishDestination = () => resetFeedAccount(8)
app.mount('#app')
