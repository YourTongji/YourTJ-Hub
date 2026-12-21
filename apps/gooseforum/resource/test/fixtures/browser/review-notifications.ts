import { h } from 'vue'
import { createBrowserApp as createApp } from './create-app'
import NotificationsPage from '../../../src/site/pages/NotificationsPage.vue'
import { i18n, setLocale } from '../../../src/runtime/i18n'
import '../../../src/styles/resource.css'
import type { LayoutPayload, NotificationPayload } from '@gooseforum/client'
const params = new URLSearchParams(location.search)
await setLocale(params.get('locale') === 'de' ? 'de' : 'zh')
document.documentElement.dataset.theme = new URLSearchParams(location.search).get('theme') || 'gf-light'
const notifications = ['Pending', 'Approved', 'Rejected'].map((state, index) => ({
  id: index + 1, eventType: `review_${state.toLowerCase()}`, isRead: false, createdAt: '2026-10-04T08:00:00Z', title: '', content: '', actor: { id: 0, username: '' },
  topic: { id: 42, title: state === 'Rejected' ? '校******论' : '校园生活中的一次讨论', url: state === 'Rejected' ? '/settings?tab=content' : '/p/post/42/1' },
  payload: { templateKey: `notifications.templates.review${state}`, actorId: 0, topicId: 42, postNo: 1, topicTitle: state === 'Rejected' ? '校******论' : '校园生活中的一次讨论', templateParams: {}, metadata: { followerName: '' } },
})) as NotificationPayload[]
if (params.has('preview')) {
  notifications.unshift({
    id: 20, eventType: 'post_reply', isRead: false, createdAt: '2026-11-01T09:00:00Z', title: '',
    content: `${'M'.repeat(12)}${'i'.repeat(51)}…`, actor: { id: 2, username: 'Alice' },
    topic: { id: 42, title: 'Campus', url: '/p/post/42/2' },
    payload: { actorId: 2, topicId: 42, topicTitle: 'Campus', hasDirectMention: false },
  })
}
if (params.has('narrow')) {
  for (const [index, eventType] of ['post_reply', 'like', 'topic_post'].entries()) {
    notifications.push({
      id: 30 + index, eventType, isRead: false, createdAt: '2026-11-01T09:00:00Z', title: '', content: '楼层正文',
      actor: { id: 2, username: '今天也在嘉定等最后一班校车' },
      topic: { id: 42, title: '图书馆靠窗的位子今天终于抢到了，快来一起自习吧', url: '/p/post/42/2' },
      payload: { actorId: 2, templateKey: eventType === 'topic_post' ? 'notifications.templates.topicPost' : undefined },
    })
  }
}
if (params.has('taxonomy')) {
  notifications.unshift({ id: 10, eventType: 'post_reply', isRead: false, createdAt: '2026-10-12T01:00:00Z', title: '', content: '', actor: { id: 2, username: 'Alice' }, topic: { id: 42, title: 'Campus', url: '/p/post/42/2' }, payload: { actorId: 2, topicId: 42, topicTitle: 'Campus', hasDirectMention: true } })
}
createApp({ render: () => h('main', { class: 'mx-auto max-w-3xl bg-base-100 p-4 text-base-content' }, h(NotificationsPage, { layout: {} as LayoutPayload, props: { total: 3, unreadCount: 3, notifications, pagination: { page: 1, hasNext: false, nextPage: 0, nextUrl: '' } } })) }).use(i18n).mount('#app')
