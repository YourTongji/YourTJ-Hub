import { h } from 'vue'
import { createBrowserApp as createApp } from './create-app'
import { installNavigation } from '../../../src/runtime/router'
import type { PagePayload } from '@gooseforum/client'
import PublishPage from '../../../src/site/pages/PublishPage.vue'
import { i18n, setLocale } from '../../../src/runtime/i18n'
import { applyThemeTemporary, type SiteTheme } from '../../../src/runtime/site-theme'
import '../../../src/styles/resource.css'
await setLocale((new URLSearchParams(location.search).get('lang') || 'zh') as 'zh' | 'en' | 'ja' | 'de')
applyThemeTemporary((new URLSearchParams(location.search).get('theme') || 'gf-light') as SiteTheme)
const isEditing = new URLSearchParams(location.search).get('editing') === '1'
const initialTopicStatus = new URLSearchParams(location.search).get('status')
const page = {
  layout: { viewer: { id: 7, isAuthenticated: true }, posting: {} },
  props: { topicId: isEditing ? 17 : undefined, isEditing, categories: [{ id: 1, name: '校园生活', color: '#059669' }], topic: {
    title: '修改后重新提交', content: '修改正文和图片后，可以重新提交审核。', categoryIds: [1], contentType: new URLSearchParams(location.search).get('type') === '2' ? 2 : 3,
    topicStatus: initialTopicStatus === null ? undefined : Number(initialTopicStatus),
    images: ['/assets/test/fixtures/browser/topic-feed-art.svg'],
  } },
}
const initial = {
  payload: { component: 'publish.index', url: location.pathname + location.search, ...page } as PagePayload,
  component: PublishPage,
}
const router = installNavigation(initial, { render: () => null }, () => {})
const app = createApp({
  render: () => h(PublishPage, { layout: page.layout as any, props: page.props as any }),
}).use(i18n).use(router)
await router.isReady()
;(window as unknown as { leavePublishFixture: () => Promise<unknown> }).leavePublishFixture = () => router.push('/leave')
app.mount('#app')
