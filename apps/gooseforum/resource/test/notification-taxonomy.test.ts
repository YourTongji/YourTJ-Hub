// @vitest-environment happy-dom
import { afterEach, expect, test, vi } from 'vitest'
import { flushPromises, mount } from '@vue/test-utils'
import { Heart } from '@lucide/vue'
import { i18n, setLocale } from '../src/runtime/i18n'
import { notificationText } from '../src/runtime/notification-text'
import type { NotificationPayload } from '@gooseforum/client'
const { fetchNotifications, markNotificationRead, markAllNotificationsRead } = vi.hoisted(() => ({
  fetchNotifications: vi.fn(),
  markNotificationRead: vi.fn(),
  markAllNotificationsRead: vi.fn(),
}))
vi.mock('../src/runtime/api', () => ({ fetchNotifications, markAllNotificationsRead, markNotificationRead }))
const { unreadConfirmNotificationRead, unreadRefresh, unreadClearNotifications } = vi.hoisted(() => ({
  unreadConfirmNotificationRead: vi.fn(),
  unreadRefresh: vi.fn().mockResolvedValue(undefined),
  unreadClearNotifications: vi.fn(),
}))
vi.mock('../src/runtime/unread-status', () => ({
  useUnreadStatus: () => ({
    badgeStyle: { value: 'number' }, notificationCount: { value: undefined },
    clearNotifications: unreadClearNotifications, confirmNotificationRead: unreadConfirmNotificationRead, refresh: unreadRefresh,
    captureNotificationRequest: () => ({}), isCurrentNotificationOwner: () => true, isCurrentNotificationRequest: () => true,
  }),
}))
import NotificationsPage from '../src/site/pages/NotificationsPage.vue'
afterEach(()=>vi.clearAllMocks())
function item(eventType='post_reply'): NotificationPayload {
 return {id:1,eventType,isRead:false,createdAt:'',title:'',content:'',actor:{id:1,username:'Alice'},topic:{id:42,title:'Campus',url:'/p/post/42/2'},payload:{actorId:1,topicTitle:'Campus'}}
}
test.each(['zh','en','ja','de'] as const)('complete public copy and direct mention priority in %s',async locale=>{
 await setLocale(locale)
 const n=item(); n.payload.hasDirectMention=true
 const text=notificationText(n,i18n.global.t)
 expect(text).toContain('Alice');expect(text).toContain('Campus');expect(text).not.toContain('notifications.')
 expect(text).not.toBe(notificationText(item(),i18n.global.t))
 expect(notificationText({...item('old'),title:'notifications.templates.unknown'},i18n.global.t)).toBe(i18n.global.t('notifications.fallback'))
 expect(notificationText({...item('old'),title:'Public account notice'},i18n.global.t)).toBe('Public account notice')
})
test.each([
  { title: 'Campus', isRead: false, link: 'Campus' },
  { title: '', isRead: true, link: '查看内容' },
])('like shows one nickname and an outlined heart with link "$link"', async ({ title, isRead, link }) => {
  await setLocale('zh')
  const like = item('like')
  like.actor.nickname = '小鹿'
  like.isRead = isRead
  like.topic = { id: 42, title, url: '/p/post/42/2' }
  like.payload.topicTitle = title
  like.payload.templateKey = 'notifications.templates.like'
  like.content = '周五下午见。'
  const wrapper = mount(NotificationsPage, {
    props: { layout: {} as any, props: { notifications: [like], total: 1, unreadCount: isRead ? 0 : 1, pagination: { page: 1, nextPage: 0, hasNext: false, nextUrl: '' } } },
    global: { plugins: [i18n] },
  })
  const row = wrapper.get('article')
  expect(row.text().match(/小鹿/g)).toHaveLength(1)
  expect(row.text().match(/赞了你/g)).toHaveLength(1)
  expect(row.text()).not.toContain('赞了你的回复')
  expect(row.get('a[href="/p/post/42/2"]').text()).toBe(link)
  expect(row.text()).toContain(like.content)
  const heart = row.getComponent(Heart)
  expect(heart.attributes('fill')).toBe('none')
  expect(heart.classes()).not.toContain('fill-current')
  expect(heart.classes()).toContain(isRead ? 'text-base-content/55' : 'text-error')
  wrapper.unmount()
})

test.each([
  ['quote', '引用了你的内容'],
  ['repost', '转发了你的内容'],
  ['wiki_updated', '更新了你订阅的 wiki 页面'],
  ['follow', '关注了你'],
  ['post_reply', '回复了'],
])('legacy %s renders the actor and action only once without a template', async (event, verb) => {
  await setLocale('zh')
  const notice = item(event)
  if (event === 'follow' || event === 'post_reply') notice.topic = undefined
  if (event === 'follow') notice.actor.id = 0
  const wrapper = mount(NotificationsPage, {
    props: { layout: {} as any, props: { notifications: [notice], total: 1, unreadCount: 1, pagination: { page: 1, nextPage: 0, hasNext: false, nextUrl: '' } } },
    global: { plugins: [i18n] },
  })
  const row = wrapper.get('article')
  expect(row.text().split('Alice')).toHaveLength(2)
  expect(row.text().split(verb)).toHaveLength(2)
  if (notice.topic) expect(row.text().split('Campus')).toHaveLength(2)
  wrapper.unmount()
})

test('badge notices show one sentence and link only the quoted badge name', async () => {
  await setLocale('zh')
  const badge = { ...item('badge'), topic: undefined, content: '你获得了「初次评论」徽章' }
  const notices = [
    { ...badge, payload: { metadata: { badgeName: '初次评论', profileUrl: '/u/42' } } },
    { ...badge, id: 2, isRead: true, payload: { templateParams: { badgeName: '初次评论' } } },
    { ...badge, id: 3, content: '', payload: {} },
  ]
  const wrapper = mount(NotificationsPage, {
    props: { layout: {} as any, props: { notifications: notices, total: 3, unreadCount: 2, pagination: { page: 1, nextPage: 0, hasNext: false, nextUrl: '' } } },
    global: { plugins: [i18n] },
  })
  const rows = wrapper.findAll('article')
  for (const row of rows.slice(0, 2)) {
    expect(row.text().match(/你获得了「初次评论」徽章/g)).toHaveLength(1)
    expect(row.findAll('a')).toHaveLength(1)
    expect(row.get('a').text()).toBe('「初次评论」')
    expect(row.get('a').classes()).toContain('text-warning')
    expect(row.get('a').element.parentElement?.classList.contains('text-base-content')).toBe(true)
  }
  expect(rows[0].get('a').attributes('href')).toBe('/u/42')
  expect(rows[2].text().match(/你获得了新的徽章/g)).toHaveLength(1)
  wrapper.unmount()
})

test('a reply with a direct mention still says reply without an actor link', async () => {
  await setLocale('zh')
  const reply = item('post_reply')
  reply.actor.id = reply.payload.actorId = 0
  reply.payload.hasDirectMention = true
  const wrapper = mount(NotificationsPage, {
    props: { layout: {} as any, props: { notifications: [reply], total: 1, unreadCount: 1, pagination: { page: 1, nextPage: 0, hasNext: false, nextUrl: '' } } },
    global: { plugins: [i18n] },
  })
  expect(wrapper.get('article').text()).toContain('回复了你')
  wrapper.unmount()
})

test.each(['like', 'post_reply', 'mention'])('%s separates the topic preview from the reply', async event => {
  await setLocale('zh')
  const notices = ['原帖开头…', '  '].map((title, index) => ({
    ...item(event),
    id: index + 1,
    topic: { id: 42, title, url: '/p/post/42/2' },
    payload: { actorId: 1, topicTitle: '' },
    content: '楼层正文',
  }))
  const wrapper = mount(NotificationsPage, {
    props: { layout: {} as any, props: { notifications: notices, total: 2, unreadCount: 2, pagination: { page: 1, nextPage: 0, hasNext: false, nextUrl: '' } } },
    global: { plugins: [i18n] },
  })
  const rows = wrapper.findAll('article')
  expect(rows.map(row => row.get('a[href="/p/post/42/2"]').text())).toEqual(['原帖开头…', '查看内容'])
  for (const row of rows) {
    expect(row.text().match(/Alice/g)).toHaveLength(1)
    expect(row.get('p').text()).toBe('楼层正文')
  }
  wrapper.unmount()
})

test('only an untitled first post hides the longer preview of the same text', async () => {
  await setLocale('zh')
  const content = '@小鹿 今天图书馆四楼有两个空位，晚点一起去自习吧。'
  const title = content.slice(0, 20) + '…'
  const notices = [1, 2, 1].map((postNo, index) => ({
    ...item('mention'),
    id: index + 1,
    topic: { id: 42, title, url: '/p/post/42/' + postNo },
    payload: { actorId: 1, postNo, topicTitle: index === 2 ? title : '' },
    content,
  }))
  const wrapper = mount(NotificationsPage, {
    props: { layout: {} as any, props: { notifications: notices, total: 3, unreadCount: 3, pagination: { page: 1, nextPage: 0, hasNext: false, nextUrl: '' } } },
    global: { plugins: [i18n] },
  })
  const rows = wrapper.findAll('article')
  expect(rows[0].get('a[href="/p/post/42/1"]').text()).toBe(title)
  expect(rows[0].find('p').exists()).toBe(false)
  expect(rows[1].get('p').text()).toBe(content)
  expect(rows[2].get('p').text()).toBe(content)
  wrapper.unmount()
})

test('category and unread filter combine in server queries, including empty categories',async()=>{
 await setLocale('en')
 fetchNotifications.mockResolvedValue({items:[],nextCursor:0,hasNext:false,unreadCount:1})
 const wrapper=mount(NotificationsPage,{props:{layout:{} as any,props:{notifications:[item()],total:1,unreadCount:1,pagination:{page:1,nextPage:0,hasNext:false,nextUrl:''}}},global:{plugins:[i18n]}})
 await wrapper.findAll('button').find(button=>button.text()==='Mentions')!.trigger('click')
 await flushPromises()
 expect(fetchNotifications).toHaveBeenLastCalledWith('all',0,20,'mentions')
 await wrapper.get('input[type="checkbox"]').setValue(true)
 await flushPromises()
 expect(fetchNotifications).toHaveBeenLastCalledWith('unread',0,20,'mentions')
 expect(wrapper.text()).toContain('No unread notifications')
 wrapper.unmount()
})

// 同一次 flush 内既发生服务端 props 刷新、又发生用户点击时，点击必须生效：
// 一次点击就要加载被点分类的数据，且选中项与列表一致（issue #1183 第 3 项）。
test('a props refresh in the same flush as a category click still loads the clicked category',async()=>{
 await setLocale('en')
 fetchNotifications.mockResolvedValue({items:[],nextCursor:0,hasNext:false,unreadCount:1})
 const wrapper=mount(NotificationsPage,{props:{layout:{} as any,props:{category:'all',filter:'all',notifications:[item()],total:1,unreadCount:1,pagination:{page:1,nextPage:0,hasNext:false,nextUrl:''}}},global:{plugins:[i18n]}})
 fetchNotifications.mockClear()
 // 不 await：props 更新与随后的点击落在同一 flush。
 void wrapper.setProps({props:{category:'all',filter:'all',notifications:[item()],total:1,unreadCount:1,pagination:{page:1,nextPage:0,hasNext:false,nextUrl:''}}})
 await wrapper.findAll('button').find(button=>button.text()==='Likes')!.trigger('click')
 await flushPromises()
 expect(fetchNotifications).toHaveBeenLastCalledWith('all',0,20,'likes')
 expect(wrapper.findAll('button').find(button=>button.text()==='Likes')!.attributes('aria-pressed')).toBe('true')
 wrapper.unmount()
})

test('server-rendered category refresh restores both filters without re-fetching supplied rows', async()=>{
 await setLocale('en')
 const wrapper=mount(NotificationsPage,{props:{layout:{} as any,props:{category:'mentions',filter:'unread',notifications:[item()],total:1,unreadCount:1,pagination:{page:1,nextPage:0,hasNext:false,nextUrl:''}}},global:{plugins:[i18n]}})
 expect(wrapper.get('input[type="checkbox"]').element).toHaveProperty('checked',true)
 await wrapper.setProps({props:{category:'system',filter:'all',notifications:[item('system')],total:1,unreadCount:1,pagination:{page:1,nextPage:0,hasNext:false,nextUrl:''}}})
 await flushPromises()
 expect(wrapper.findAll('button').find(button=>button.text()==='System')!.attributes('aria-pressed')).toBe('true')
 expect(wrapper.get('input[type="checkbox"]').element).toHaveProperty('checked',false)
 expect(fetchNotifications).not.toHaveBeenCalled()
 wrapper.unmount()
})

test.each(['zh','en','ja','de'] as const)('all event copy has resolved placeholders in %s', async locale => {
 await setLocale(locale)
 for (const type of ['mention','post_reply','comment','like','follow','topic_post','wiki_updated','badge','system','review_pending','review_approved','review_rejected']) {
  const n=item(type); n.payload.metadata={badgeName:'Welcome'}
  const text=notificationText(n,i18n.global.t)
  expect(text, type).not.toMatch(/notifications\.|\{(?:actor|topic|badge)\}/)
  expect(text, type).not.toBe('查看通知详情')
 }
})

test('global mark-all applies to a category loaded while the request is pending', async () => {
 await setLocale('en')
 let finish!: () => void
 vi.mocked(markAllNotificationsRead).mockReturnValueOnce(new Promise<void>(resolve => { finish = resolve }))
 fetchNotifications.mockResolvedValueOnce({items:[item('system')],nextCursor:0,hasNext:false,unreadCount:1})
  .mockResolvedValueOnce({items:[{...item('system'),isRead:true}],nextCursor:0,hasNext:false,unreadCount:0})
 const wrapper=mount(NotificationsPage,{props:{layout:{} as any,props:{notifications:[item()],total:1,unreadCount:1,pagination:{page:1,nextPage:0,hasNext:false,nextUrl:''}}},global:{plugins:[i18n]}})
 await wrapper.findAll('button').find(button=>button.text()===i18n.global.t('notifications.markAllRead'))!.trigger('click')
 await wrapper.findAll('button').find(button=>button.text()==='System')!.trigger('click')
 await flushPromises()
 expect(wrapper.findAll('article button')).toHaveLength(1)
 finish(); await flushPromises()
 expect(wrapper.findAll('article button')).toHaveLength(0)
 expect(fetchNotifications).toHaveBeenCalledTimes(2)
 wrapper.unmount()
})

test('stale single-item mark-read failure never rolls back a newer category unread count', async () => {
 await setLocale('en')
 let rejectMark!: (reason: unknown) => void
 const staleMark = new Promise<boolean>((_, reject) => { rejectMark = reject })
 vi.mocked(markNotificationRead).mockReturnValueOnce(staleMark)
 unreadRefresh.mockResolvedValue(undefined)
 const wrapper = mount(NotificationsPage, { props: { layout: {} as any, props: { notifications: [item()], total: 1, unreadCount: 3, pagination: { page: 1, nextPage: 0, hasNext: false, nextUrl: '' } } }, global: { plugins: [i18n] } })
 expect(wrapper.text()).toContain('3 unread')
 await wrapper.findAll('article').find(article => article.text().includes('Campus'))!.find('a').trigger('click')
 // Switch to Mentions, which loads a fresh category with a smaller unread count.
 fetchNotifications.mockResolvedValueOnce({ items: [item('mention')], nextCursor: 0, hasNext: false, unreadCount: 1 })
 await wrapper.findAll('button').find(button => button.text() === 'Mentions')!.trigger('click')
 await flushPromises()
 expect(wrapper.text()).toContain('1 unread')
 // Now the category A request fails; the stale rollback must not resurrect A's count.
 rejectMark(new Error('rejected'))
 await flushPromises()
 expect(wrapper.text()).toContain('1 unread')
 expect(wrapper.text()).not.toContain('3 unread')
 expect(unreadRefresh).toHaveBeenCalledWith(true)
 wrapper.unmount()
})

test('failed server page retries the same category and filter from the beginning', async () => {
  await setLocale('zh')
  const props = { notifications: [], category: 'likes' as const, filter: 'unread' as const, loadFailed: true, total: 0, unreadCount: 1, pagination: { page: 1, nextPage: 0, hasNext: false, nextUrl: '' } }
  const wrapper = mount(NotificationsPage, { props: { layout: {} as any, props }, global: { plugins: [i18n] } })
  await flushPromises()
  expect(wrapper.text()).toContain(i18n.global.t('api.notificationsLoadFailed'))
  expect(wrapper.text()).not.toContain(i18n.global.t('notifications.unreadEmptyTitle'))
  expect(fetchNotifications).not.toHaveBeenCalled()
  fetchNotifications.mockResolvedValueOnce({ items: [item('like')], unreadCount: 1, nextCursor: 0, hasNext: false })
  await wrapper.findAll('button').find(b => b.text() === i18n.global.t('common.retry'))!.trigger('click')
  await flushPromises()
  expect(fetchNotifications).toHaveBeenCalledWith('unread', 0, 20, 'likes')
  expect(wrapper.get('article').text()).toContain('Alice')
  expect(wrapper.text()).not.toContain(i18n.global.t('api.notificationsLoadFailed'))
  wrapper.unmount()
})

test.each([
  ['zh', '赞了你'], ['en', 'gave you a like'], ['ja', 'あなたにいいねしました'], ['de', 'hat dir ein Like gegeben'],
] as const)('short like copy in %s', async (locale, verb) => {
  await setLocale(locale)
  expect(notificationText(item('like'), i18n.global.t, 'list')).toContain(verb)
  expect(i18n.global.t('notifications.templates.like')).toBe(verb)
})

test('hidden reply retains its row but suppresses stale text', async () => {
  await setLocale('zh')
  const hidden = { ...item(), content: 'stale text', contentUnavailable: true }
  const wrapper = mount(NotificationsPage, {
    props: { layout: {} as any, props: { notifications: [hidden], total: 1, unreadCount: 1, pagination: { page: 1, nextPage: 0, hasNext: false, nextUrl: '' } } },
    global: { plugins: [i18n] },
  })
  const row = wrapper.get('article')
  expect(row.text()).toContain('内容不可见')
  expect(row.text()).not.toContain(hidden.content)
  expect(row.get('a[href="/p/post/42/2"]').text()).toBe('Campus')
  wrapper.unmount()
})

test.each(['wiki_updated', 'mention', 'comment', 'topic_post'])('%s without a profile shows the linked title once', async event => {
  await setLocale('zh')
  const notice = item(event)
  notice.actor = { id: 0, username: '' }
  notice.payload.actorId = 0
  if (event === 'wiki_updated') {
    notice.topic!.url = '/wiki/docs/campus'
    notice.content = 'Campus'
  }
  const wrapper = mount(NotificationsPage, {
    props: { layout: {} as any, props: { notifications: [notice], total: 1, unreadCount: 1, pagination: { page: 1, nextPage: 0, hasNext: false, nextUrl: '' } } },
    global: { plugins: [i18n] },
  })
  const row = wrapper.get('article')
  expect(row.get('a').text()).toBe('Campus')
  expect(row.text().match(/Campus/g)).toHaveLength(1)
  expect(notificationText(notice, i18n.global.t)).toContain('Campus')
  wrapper.unmount()
})
