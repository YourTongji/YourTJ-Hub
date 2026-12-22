import { afterEach, beforeEach, describe, expect, test, vi } from 'vitest'
const { fetchNotifications } = vi.hoisted(() => ({ fetchNotifications: vi.fn() }))
vi.mock('../src/runtime/api', () => ({ fetchNotifications }))
vi.mock('../src/runtime/document-title', () => ({ setUnreadMessagesDocumentTitle: vi.fn() }))

import type * as BrowserNotificationModule from '../src/runtime/browser-notification'

// 模块持有 lastShownAt/channel 内部状态，逐测试 vi.resetModules 保证隔离。
let mod: typeof BrowserNotificationModule
let storage: { getItem: ReturnType<typeof vi.fn>; setItem: ReturnType<typeof vi.fn>; removeItem: ReturnType<typeof vi.fn> }
let pageHidden: boolean

class FakeNotification {
  static permission: NotificationPermission = 'default'
  static requestPermission = vi.fn<() => Promise<NotificationPermission>>()
  static instances: FakeNotification[] = []
  title: string
  options: NotificationOptions
  onclick: (() => void) | null = null
  closed = false

  constructor(title: string, options?: NotificationOptions) {
    this.title = title
    this.options = options || {}
    FakeNotification.instances.push(this)
  }

  close() {
    this.closed = true
  }
}

class FakeBroadcastChannel {
  static instances: FakeBroadcastChannel[] = []
  static posted: Array<{ at: number }> = []
  name: string
  onmessage: ((event: MessageEvent) => void) | null = null

  constructor(name: string) {
    this.name = name
    FakeBroadcastChannel.instances.push(this)
  }

  postMessage(data: unknown) {
    FakeBroadcastChannel.posted.push(data as { at: number })
  }

  close() {}
}

function createStorage() {
  const store = new Map<string, string>()
  return {
    getItem: vi.fn((key: string) => store.get(key) ?? null),
    setItem: vi.fn((key: string, value: string) => { store.set(key, value) }),
    removeItem: vi.fn((key: string) => { store.delete(key) }),
  }
}

async function loadModule() {
  vi.resetModules()
  mod = await import('../src/runtime/browser-notification')
}

function stubGlobals(options: { withBroadcastChannel?: boolean } = {}) {
  vi.stubGlobal('navigator', { languages: ['zh-CN'] })
  vi.stubGlobal('window', {
    localStorage: storage,
    Notification: FakeNotification,
    focus: vi.fn(),
    location: { href: 'http://localhost:3010/' },
  })
  if (options.withBroadcastChannel) {
    vi.stubGlobal('BroadcastChannel', FakeBroadcastChannel)
  }
}

// vue 的 runtime-dom 在导入时需要真实 document，因此 document stub 必须在模块加载完成后注入。
function stubDocument() {
  vi.stubGlobal('document', {
    cookie: '',
    documentElement: { lang: 'zh' },
    get hidden() {
      return pageHidden
    },
  })
}

beforeEach(async () => {
  fetchNotifications.mockReset()
  fetchNotifications.mockImplementation(async (_filter, cursor) => ({
    items: [{ id: cursor - 1, eventType: 'comment', isRead: false, payload: { actorId: 0 } }],
  }))
  vi.useFakeTimers()
  pageHidden = true
  storage = createStorage()
  FakeNotification.instances = []
  FakeNotification.permission = 'default'
  FakeNotification.requestPermission = vi.fn<() => Promise<NotificationPermission>>(async () => 'granted')
  FakeBroadcastChannel.instances = []
  FakeBroadcastChannel.posted = []
  stubGlobals()
  await loadModule()
  stubDocument()
})

afterEach(() => {
  vi.useRealTimers()
  vi.unstubAllGlobals()
})

function enableForTest() {
  storage.setItem('goose:browser-notifications', 'on')
  FakeNotification.permission = 'granted'
}

describe('偏好读写', () => {
  test('isBrowserNotificationSupported 反映浏览器能力', () => {
    expect(mod.isBrowserNotificationSupported()).toBe(true)
    vi.stubGlobal('window', { localStorage: storage })
    expect(mod.isBrowserNotificationSupported()).toBe(false)
  })

  test('isBrowserNotificationEnabled 读取 localStorage 开关', () => {
    expect(mod.isBrowserNotificationEnabled()).toBe(false)
    storage.setItem('goose:browser-notifications', 'on')
    expect(mod.isBrowserNotificationEnabled()).toBe(true)
    storage.removeItem('goose:browser-notifications')
    expect(mod.isBrowserNotificationEnabled()).toBe(false)
  })

  test('enableBrowserNotifications 授权后写入偏好并返回 true', async () => {
    expect(await mod.enableBrowserNotifications()).toBe(true)
    expect(FakeNotification.requestPermission).toHaveBeenCalledOnce()
    expect(storage.setItem).toHaveBeenCalledWith('goose:browser-notifications', 'on')
    expect(mod.isBrowserNotificationEnabled()).toBe(true)
  })

  test('enableBrowserNotifications 拒绝授权时不落偏好并返回 false', async () => {
    FakeNotification.requestPermission = vi.fn<() => Promise<NotificationPermission>>(async () => 'denied')
    expect(await mod.enableBrowserNotifications()).toBe(false)
    expect(storage.setItem).not.toHaveBeenCalledWith('goose:browser-notifications', 'on')
    expect(mod.isBrowserNotificationEnabled()).toBe(false)
  })

  test('enableBrowserNotifications 已授权时不再弹权限请求', async () => {
    FakeNotification.permission = 'granted'
    expect(await mod.enableBrowserNotifications()).toBe(true)
    expect(FakeNotification.requestPermission).not.toHaveBeenCalled()
  })

  test('disableBrowserNotifications 移除偏好', () => {
    storage.setItem('goose:browser-notifications', 'on')
    mod.disableBrowserNotifications()
    expect(storage.removeItem).toHaveBeenCalledWith('goose:browser-notifications')
    expect(mod.isBrowserNotificationEnabled()).toBe(false)
  })
})

describe('showBrowserNotification', () => {
  test('不支持浏览器不展示', () => {
    enableForTest()
    vi.stubGlobal('window', { localStorage: storage })
    expect(mod.showBrowserNotification('comment')).toBe(false)
    expect(FakeNotification.instances).toHaveLength(0)
  })

  test('偏好关闭不展示', () => {
    FakeNotification.permission = 'granted'
    expect(mod.showBrowserNotification('comment')).toBe(false)
    expect(FakeNotification.instances).toHaveLength(0)
  })

  test('权限未授予不展示', () => {
    storage.setItem('goose:browser-notifications', 'on')
    expect(mod.showBrowserNotification('comment')).toBe(false)
    expect(FakeNotification.instances).toHaveLength(0)
  })

  test('页面前台不展示', () => {
    enableForTest()
    pageHidden = false
    expect(mod.showBrowserNotification('comment')).toBe(false)
    expect(FakeNotification.instances).toHaveLength(0)
  })

  test('条件满足时展示通知并按类型映射文案', () => {
    enableForTest()
    expect(mod.showBrowserNotification('follow')).toBe(true)
    expect(FakeNotification.instances).toHaveLength(1)
    const notification = FakeNotification.instances[0]
    expect(notification.title).toBe('通知')
    expect(notification.options.body).toBe('用户 关注了你')
    expect(notification.options.icon).toBe('/static/pic/icon_300.webp')
    expect(notification.options.tag).toBe('goose:unread')
  })

  test('不同通知类型映射不同文案', () => {
    enableForTest()
    mod.showBrowserNotification('comment')
    vi.advanceTimersByTime(60_000)
    mod.showBrowserNotification('badge')
    expect(FakeNotification.instances).toHaveLength(2)
    expect(FakeNotification.instances[0].options.body).toBe('用户 评论了你的主题')
    expect(FakeNotification.instances[1].options.body).toBe('你获得了新的徽章')
  })

  test('未知类型回落通用文案', () => {
    enableForTest()
    expect(mod.showBrowserNotification('system')).toBe(true)
    expect(FakeNotification.instances[0].options.body).toBe('你有一条新的系统通知')
  })

  test('点击通知聚焦页面并跳转通知中心', () => {
    enableForTest()
    expect(mod.showBrowserNotification('comment')).toBe(true)
    const notification = FakeNotification.instances[0]
    notification.onclick?.()
    expect(notification.closed).toBe(true)
    expect((window as unknown as { focus: ReturnType<typeof vi.fn> }).focus).toHaveBeenCalled()
    expect((window as unknown as { location: { href: string } }).location.href).toBe('/notifications')
  })

  test('去重窗口内重复触发只弹一次', () => {
    enableForTest()
    expect(mod.showBrowserNotification('comment')).toBe(true)
    expect(mod.showBrowserNotification('comment')).toBe(false)
    expect(FakeNotification.instances).toHaveLength(1)
    vi.advanceTimersByTime(60_000)
    expect(mod.showBrowserNotification('comment')).toBe(true)
    expect(FakeNotification.instances).toHaveLength(2)
  })

  test('其他标签页广播去重：收到消息后本标签页不再弹', async () => {
    enableForTest()
    // happy-dom 自带真实 BroadcastChannel：模块加载即建频道的实现会先抓到
    // 真实实例，之后 stub 的 Fake 收不到 post。因此先 stub、再重载模块，
    // 让模块级 ensureDedupChannel 持有 Fake。
    vi.stubGlobal('BroadcastChannel', FakeBroadcastChannel)
    await loadModule()
    expect(mod.showBrowserNotification('comment')).toBe(true)
    expect(FakeBroadcastChannel.posted).toHaveLength(1)
    // 模拟另一标签页/SW 刚弹过通知
    FakeBroadcastChannel.instances[0].onmessage?.({ data: { at: Date.now() + 1 } } as MessageEvent)
    expect(mod.showBrowserNotification('comment')).toBe(false)
    expect(FakeNotification.instances).toHaveLength(1)
  })
})

describe('maybeNotifyUnread 翻转检测', () => {
  test('非「无未读→有未读」翻转不弹', () => {
    enableForTest()
    mod.maybeNotifyUnread(true, true, 'comment')
    mod.maybeNotifyUnread(true, false, 'comment')
    mod.maybeNotifyUnread(false, false, 'comment')
    expect(FakeNotification.instances).toHaveLength(0)
  })

})

describe('maybeNotifyUnread id 触发', async () => {
  test('连续未读期间新 id 前移仍触发', async () => {
    enableForTest()
    await mod.maybeNotifyUnread(false, true, 'comment', 100)
    expect(FakeNotification.instances).toHaveLength(1)
    vi.advanceTimersByTime(60_000)
    await mod.maybeNotifyUnread(true, true, 'post_reply', 200)
    expect(FakeNotification.instances).toHaveLength(2)
  })

  test('同 id 不重复触发（id 去重独立于时间窗）', async () => {
    enableForTest()
    await mod.maybeNotifyUnread(false, true, 'comment', 100)
    expect(FakeNotification.instances).toHaveLength(1)
    vi.advanceTimersByTime(60_000)
    await mod.maybeNotifyUnread(true, true, 'comment', 100)
    expect(FakeNotification.instances).toHaveLength(1)
  })

  test('已读清零重置游标后可再次触发', async () => {
    enableForTest()
    await mod.maybeNotifyUnread(false, true, 'comment', 100)
    expect(FakeNotification.instances).toHaveLength(1)
    await mod.maybeNotifyUnread(true, false, '', 0)
    expect(FakeNotification.instances).toHaveLength(1)
    vi.advanceTimersByTime(60_000)
    await mod.maybeNotifyUnread(false, true, 'comment', 300)
    expect(FakeNotification.instances).toHaveLength(2)
  })

  test('页面可见时只推进游标不弹，切后台后新 id 才触发', async () => {
    enableForTest()
    pageHidden = false
    await mod.maybeNotifyUnread(false, true, 'comment', 100)
    expect(FakeNotification.instances).toHaveLength(0)
    pageHidden = true
    await mod.maybeNotifyUnread(true, true, 'comment', 100)
    expect(FakeNotification.instances).toHaveLength(0)
    await mod.maybeNotifyUnread(true, true, 'post_reply', 200)
    expect(FakeNotification.instances).toHaveLength(1)
  })

  test('无 id 时无法验证投递权限，不弹系统通知', async () => {
    enableForTest()
    await mod.maybeNotifyUnread(true, true, 'comment', 0)
    expect(FakeNotification.instances).toHaveLength(0)
    vi.advanceTimersByTime(60_000)
    await mod.maybeNotifyUnread(false, true, 'comment', 0)
    expect(FakeNotification.instances).toHaveLength(0)
    expect(fetchNotifications).not.toHaveBeenCalled()
  })
})

describe('通知点击 SPA 导航桥', () => {
  test('已注册导航桥时点击走 SPA 跳转而非整页导航', async () => {
    enableForTest()
    // beforeEach 的 vi.resetModules 保证动态 import 与 mod 共享同一份全新模块实例
    const nav = await import('../src/runtime/app-navigation')
    const spy = vi.fn()
    nav.registerAppNavigator(spy)
    expect(mod.showBrowserNotification('comment')).toBe(true)
    const notification = FakeNotification.instances[0]
    notification.onclick?.()
    expect(spy).toHaveBeenCalledWith('/notifications')
    expect((window as unknown as { location: { href: string } }).location.href).toBe('http://localhost:3010/')
  })
})

describe('mention notifications', () => {
  test.each([['zh', '用户 提到了你'], ['en', 'User mentioned you'], ['ja', 'ユーザー があなたに言及しました'], ['de', 'Benutzer hat dich erwähnt']])('uses mention copy in %s', async (locale, body) => {
    enableForTest()
    const { setLocale } = await import('../src/runtime/i18n')
    await setLocale(locale as 'zh' | 'en' | 'ja' | 'de')
    mod.showBrowserNotification('mention')
    expect(FakeNotification.instances[0].options.body).toBe(body)
  })

  test.each([['/p/post/512/8', 8], ['/p/post/512#post-4096', 0]])('opens the mentioned post at %s', async (url, postNo) => {
    enableForTest()
    fetchNotifications.mockResolvedValue({ items: [{ id: 100, isRead: false, eventType: 'mention', actor: { username: 'Alice' }, topic: { id: 512 }, payload: { topicId: 512, postId: 4096, postNo } }] })
    await mod.maybeNotifyUnread(false, true, 'mention', 100)
    expect(fetchNotifications).toHaveBeenCalledWith('delivery', 101, 1)
    const notice = FakeNotification.instances[0]
    expect(notice.options.body).toBe('Alice 提到了你')
    notice.onclick?.()
    expect(window.location.href).toBe(url)
  })

  test('query failure never produces an unverified alert', async () => {
    enableForTest()
    fetchNotifications.mockRejectedValue(new Error('offline'))
    await mod.maybeNotifyUnread(false, true, 'mention', 100)
    expect(FakeNotification.instances).toHaveLength(0)
  })

  test.each([
    { id: 99, isRead: false },
    { id: 100, isRead: true },
    { id: 100, isRead: false, contentUnavailable: true },
    { id: 100 },
  ])('requires an exact unread and visible source %j', async row => {
    enableForTest()
    fetchNotifications.mockResolvedValue({ items: [{ ...row, eventType: 'mention', payload: { actorId: 0 } }] })
    await mod.maybeNotifyUnread(false, true, 'mention', 100)
    expect(FakeNotification.instances).toHaveLength(0)
  })

  test('clearing unread state discards an in-flight mention', async () => {
    enableForTest()
    let resolve!: (value: unknown) => void
    fetchNotifications.mockReturnValue(new Promise(done => { resolve = done }))
    const pending = mod.maybeNotifyUnread(false, true, 'mention', 100)
    mod.maybeNotifyUnread(true, false, '', 0)
    resolve({ items: [{ id: 100, isRead: false, eventType: 'mention', payload: { actorId: 7 } }] })
    await pending
    expect(FakeNotification.instances).toHaveLength(0)
  })

  test('foreground and disabled notices do not fetch extra data', async () => {
    await mod.maybeNotifyUnread(false, true, 'mention', 100)
    enableForTest()
    pageHidden = false
    await mod.maybeNotifyUnread(true, true, 'mention', 200)
    expect(fetchNotifications).not.toHaveBeenCalled()
  })
})


describe('source-aware notification dedup', () => {
 test('different source IDs within one minute are preserved; repeats across tabs are suppressed', async () => {
  enableForTest()
  vi.stubGlobal('BroadcastChannel', FakeBroadcastChannel)
  await loadModule()
  await mod.maybeNotifyUnread(false,true,'comment',401)
  await mod.maybeNotifyUnread(true,true,'comment',402)
  expect(FakeNotification.instances).toHaveLength(2)
  await loadModule()
  await mod.maybeNotifyUnread(false,true,'comment',402)
  expect(FakeNotification.instances).toHaveLength(2)
  FakeBroadcastChannel.instances.at(-1)?.onmessage?.({data:{source:'notification:403',at:Date.now()}} as MessageEvent)
  await mod.maybeNotifyUnread(true,true,'comment',403)
  expect(FakeNotification.instances).toHaveLength(2)
 })
})

test.each(['quote', 'repost', 'follow', 'system', 'unknown'])('server denial silences %s polling', async event => {
  enableForTest()
  fetchNotifications.mockResolvedValueOnce({ items: [] })
  await mod.maybeNotifyUnread(false, true, event, 701)
  expect(fetchNotifications).toHaveBeenCalledWith('delivery', 702, 1)
  expect(FakeNotification.instances).toHaveLength(0)
})

describe('browser notification account changes', () => {
  test.each(['logout', 'switch'])('discards a pending delivery on %s', async action => {
    enableForTest()
    Object.assign(window, { setInterval, clearInterval })
    const status = (await import('../src/runtime/unread-status')).useUnreadStatus()
    let resolve!: (value: unknown) => void
    fetchNotifications.mockReturnValueOnce(new Promise(done => { resolve = done }))
    const initial = { notifications: true, messages: false, latestNotificationType: 'comment', latestUnreadId: 500 }
    status.startPolling(initial, 11)
    expect(fetchNotifications).toHaveBeenCalledWith('delivery', 501, 1)
    if (action === 'logout') status.stopPolling(true)
    else status.startPolling({ ...initial, latestUnreadId: 401 }, 22)

    resolve({ items: [{ id: 500, isRead: false, actor: { username: 'OldUser' }, eventType: 'comment', payload: { actorId: 7 } }] })
    await vi.advanceTimersByTimeAsync(0)
    status.stopPolling(true)
    expect(FakeNotification.instances.some(n => n.options.body?.includes('OldUser'))).toBe(false)
    if (action === 'switch') expect(fetchNotifications).toHaveBeenCalledWith('delivery', 402, 1)
    expect(FakeNotification.instances).toHaveLength(action === 'switch' ? 1 : 0)
  })
})

describe('browser notification retries', () => {
  test('rechecks a failed source once on the next poll without duplicating the alert', async () => {
    enableForTest()
    fetchNotifications.mockRejectedValueOnce(new Error('offline'))
    await mod.maybeNotifyUnread(false, true, 'comment', 808)
    expect(FakeNotification.instances).toHaveLength(0)
    await mod.maybeNotifyUnread(true, true, 'comment', 808)
    await mod.maybeNotifyUnread(true, true, 'comment', 808)
    expect(fetchNotifications).toHaveBeenCalledTimes(2)
    expect(FakeNotification.instances).toHaveLength(1)
  })

  test('bounds retries and does not retry a policy denial', async () => {
    enableForTest()
    fetchNotifications.mockRejectedValueOnce(new Error('offline')).mockRejectedValueOnce(new Error('offline'))
    fetchNotifications.mockResolvedValueOnce({ items: [] })
    for (const id of [808, 808, 808, 809, 809]) await mod.maybeNotifyUnread(true, true, 'comment', id)
    expect(fetchNotifications.mock.calls.map(call => call[1])).toEqual([809, 809, 810])
    expect(FakeNotification.instances).toHaveLength(0)
  })

  test('returning to the foreground cancels the pending retry', async () => {
    enableForTest()
    fetchNotifications.mockRejectedValueOnce(new Error('offline'))
    await mod.maybeNotifyUnread(false, true, 'comment', 808)
    pageHidden = false
    await mod.maybeNotifyUnread(true, true, 'comment', 808)
    pageHidden = true
    await mod.maybeNotifyUnread(true, true, 'comment', 808)
    expect(fetchNotifications).toHaveBeenCalledTimes(1)
    expect(FakeNotification.instances).toHaveLength(0)
  })

  test('a delayed failure cannot rewind a newer notification', async () => {
    enableForTest()
    let reject!: (reason: Error) => void
    fetchNotifications.mockReturnValueOnce(new Promise((_, fail) => { reject = fail }))
    const pending = mod.maybeNotifyUnread(false, true, 'comment', 808)
    await mod.maybeNotifyUnread(true, true, 'comment', 809)
    reject(new Error('late failure'))
    await pending
    await mod.maybeNotifyUnread(true, true, 'comment', 809)
    await mod.maybeNotifyUnread(true, true, 'comment', 808)
    expect(fetchNotifications).toHaveBeenCalledTimes(2)
    expect(FakeNotification.instances).toHaveLength(1)
  })
})

test.each([
  ['review_pending', 'notifications.templates.appealSubmitted', '/settings?tab=content'],
  ['review_pending', 'notifications.templates.reviewPending', '/settings?tab=content'],
  ['review_approved', 'notifications.templates.appealApproved', '/p/post/42/2'],
  ['wiki_updated', 'notifications.templates.wikiUpdated', '/wiki/docs/current'],
])('browser click opens the delivery target for %s (%s)', async (eventType, templateKey, target) => {
  enableForTest()
  const url = eventType === 'wiki_updated' ? target : '/p/post/42/2'
  fetchNotifications.mockResolvedValue({ items: [{ id: 100, isRead: false, eventType, topic: { id: 42, url }, payload: { templateKey } }] })
  await mod.maybeNotifyUnread(false, true, eventType, 100)
  FakeNotification.instances[0].onclick?.()
  expect(window.location.href).toBe(target)
})
