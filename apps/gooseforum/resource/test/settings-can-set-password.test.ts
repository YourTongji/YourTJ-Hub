// @vitest-environment happy-dom
// issue #530：设置页 canSetPassword 分支 UI 生效的组件级验收。
// canSetPassword=true（无邮箱 OAuth 绑定账号，服务端门禁）→ 不再渲染
// 「当前密码」输入框，改为 set-password 提示文案 + 「设置密码」按钮；
// 提交走 setPassword 并跳转登录页（会话已全端吊销）。
import { describe, expect, test, vi } from 'vitest'
import { flushPromises, mount } from '@vue/test-utils'
import { currentLocale, i18n, setLocale } from '../src/runtime/i18n'
import type { LayoutPayload, SettingsPageProps } from '@gooseforum/client'

// 设置页 onMounted 会拉取绑定/会话/TOTP 状态并初始化 Web Push / 浏览器通知；
// 统一 mock 为安静值，聚焦 canSetPassword 表单分支本身。
vi.mock('../src/runtime/anonymous-identity', () => ({
  getIdentityState: vi.fn(async () => ({ persona: null, disabled: false, governanceDisabled: false, batches: [] })),
}))
vi.mock('../src/runtime/api', () => ({
  ApiResponseError: class ApiResponseError extends Error {},
  batchDeleteContent: vi.fn(async () => true),
  changePassword: vi.fn(async () => true),
  closeAccount: vi.fn(async () => true),
  disableTotp: vi.fn(async () => true),
  enableTotp: vi.fn(async () => ({ recoveryCodes: [] })),
  getDeletedContent: vi.fn(async () => ({ items: [], hasMore: false, nextCursorId: 0 })),
  getDecorations: vi.fn(async () => ({ catalog: [], ownedCodes: [], equipped: { avatarFrame: '', nicknameStyle: '' } })),
  getMyContent: vi.fn(async () => ({ items: [], hasMore: false, nextCursorId: 0 })),
  getOAuthBindings: vi.fn(async () => ({})),
  getTotpSetup: vi.fn(async () => ({ otpauthUrl: '' })),
  getTotpStatus: vi.fn(async () => ({ enabled: false })),
  listSessions: vi.fn(async () => []),
  logout: vi.fn(async () => true),
  purgeDeletedContent: vi.fn(async () => true),
  getActivationStatus: vi.fn(async () => ({ targetEmail: 'new@example.test', state: 'ready', remainingToday: 3, dailyLimit: 3, retryAfterSeconds: 0 })),
  resendActivationEmail: vi.fn(async () => ''),
  restoreDeletedContent: vi.fn(async () => true),
  revokeAllSessions: vi.fn(async () => true),
  revokeSession: vi.fn(async () => true),
  savePresetAvatar: vi.fn(async () => true),
  saveUserEmail: vi.fn(async () => ''),
  saveUserInfo: vi.fn(async () => ''),
  saveUserName: vi.fn(async () => ''),
  saveUserProfileCover: vi.fn(async () => ''),
  sensitiveWordsFromError: vi.fn(async () => []),
  setPassword: vi.fn(async () => true),
  unbindOAuth: vi.fn(async () => true),
  uploadAvatar: vi.fn(async () => ''),
  uploadImageFile: vi.fn(async () => ''),
  wearBadge: vi.fn(async () => true),
}))
vi.mock('../src/runtime/web-push', () => ({
  getPushPreferences: vi.fn(async () => ({ chat: true, mentionsAndReplies: true, activity: false, following: false, system: true, systemDefaultOnly: true })),
  updatePushPreferences: vi.fn(async (changes: Record<string, boolean>) => ({ chat: true, mentionsAndReplies: true, activity: false, following: false, system: true, systemDefaultOnly: true, ...changes })),
  PushError: class PushError extends Error {},
  currentPushSubscription: vi.fn(async () => null),
  disableWebPush: vi.fn(async () => true),
  enableWebPush: vi.fn(async () => true),
  prepareWebPush: vi.fn(() => null),
  rebindPushSubscription: vi.fn(async () => true),
}))
vi.mock('../src/runtime/browser-notification', () => ({
  disableBrowserNotifications: vi.fn(),
  enableBrowserNotifications: vi.fn(async () => true),
  isBrowserNotificationEnabled: vi.fn(() => false),
  isBrowserNotificationSupported: vi.fn(() => false),
}))
vi.mock('../src/runtime/site-theme', async () => {
  const { ref } = await import('vue')
  return {
    useSiteTheme: () => ({ preference: ref('auto'), setPreference: vi.fn() }),
  }
})
vi.mock('../src/runtime/flash-message', () => ({
  useFlashMessages: () => ({ push: vi.fn() }),
}))

import { changePassword, setPassword, saveUserEmail, resendActivationEmail, getActivationStatus, getOAuthBindings, unbindOAuth } from '../src/runtime/api'
import SettingsPage from '../src/site/pages/SettingsPage.vue'

const layout: LayoutPayload = {
  site: {
    name: 'yourtj',
    description: '',
    logo: '',
    favicon: '',
    brandType: 'text',
    brandText: 'yourtj',
    brandImage: '',
  },
  viewer: {
    id: 7,
    username: 'oauth-user',
    email: '',
    avatarUrl: '/static/pic/1.webp',
    isAuthenticated: true,
    canAccessAdmin: false,
    isModerator: false,
    requiresEmailVerification: false,
    adminPermissions: [],
  },
  sidebar: { categories: [], activeKey: 'settings' },
  footer: { links: [], primary: [] },
  unread: { notifications: false, messages: false },
  posting: { maxTitleLength: 100 },
  theme: { enabled: false, current: 'gf-light', themeColor: '' },
  umamiEnabled: false,
}

function buildProps(canSetPassword: boolean): SettingsPageProps {
  return {
    user: {
      id: 7,
      username: 'oauth-user',
      email: '',
      nickname: '',
      locale: 'zh',
      avatarUrl: '/static/pic/1.webp',
      profileCoverUrl: '',
      bio: '',
      signature: '',
      websiteName: '',
      website: '',
      prestige: 0,
      createdAt: '2026-01-01T00:00:00Z',
      externalInformation: {},
      wornBadgeCode: '',
      badges: [],
      wearableBadges: [],
      wornBadge: null,
    },
    googleOAuthReady: false,
    canSetPassword,
    stats: {
      topicCount: 0,
      replyCount: 0,
      followerCount: 0,
      followingCount: 0,
      likeReceivedCount: 0,
      likeGivenCount: 0,
      collectionCount: 0,
      createdAt: '2026-01-01T00:00:00Z',
    },
    tabs: [
      { key: 'profile', url: '/settings', active: true },
      { key: 'account', url: '/settings?tab=account', active: false },
      { key: 'privacy', url: '/settings?tab=privacy', active: false },
      { key: 'notifications', url: '/settings?tab=notifications', active: false },
      { key: 'binding', url: '/settings?tab=binding', active: false },
      { key: 'security', url: '/settings?tab=security', active: false },
      { key: 'content', url: '/settings?tab=content', active: false },
      { key: 'stickers', url: '/settings?tab=stickers', active: false },
      { key: 'deleted', url: '/settings?tab=deleted', active: false },
      { key: 'general', url: '/settings?tab=general', active: false },
    ],
  }
}

function mountPage(canSetPassword: boolean) {
  return mount(SettingsPage, {
    props: { layout, props: buildProps(canSetPassword) },
    global: {
      plugins: [i18n],
      stubs: {
        UserAvatar: true,
        AvatarImageEditor: true,
        CoverImageEditor: true,
        SectionHeader: true,
        SiteSelect: true,
        teleport: true,
      },
    },
    attachTo: document.body,
  })
}

// 定位「设置/修改密码」表单：含 auth.newPassword 标签的那个 form
// （账号页同一分区还有 email 表单，security 分区是 TOTP 表单）。
function findPasswordForm(wrapper: ReturnType<typeof mountPage>) {
  const newPasswordLabel = i18n.global.t('auth.newPassword')
  return wrapper.findAll('form').find((item) => item.text().includes(newPasswordLabel))
}

describe('SettingsPage canSetPassword 分支（issue #530）', () => {
  test('canSetPassword=true：隐藏当前密码框，展示 set-password 提示与「设置密码」按钮', () => {
    const wrapper = mountPage(true)
    const form = findPasswordForm(wrapper)
    expect(form).toBeTruthy()

    const hint = i18n.global.t('settings.account.setPasswordHint')
    const currentLabel = i18n.global.t('settings.account.currentPassword')
    expect(form!.text()).toContain(hint)
    expect(form!.text()).not.toContain(currentLabel)

    // 只有 新密码 + 确认密码 两个输入框（没有当前密码）
    const inputs = form!.findAll('input[type="password"]')
    expect(inputs).toHaveLength(2)

    const submit = form!.find('button[type="submit"]')
    expect(submit.text()).toContain(i18n.global.t('settings.account.setPassword'))
    expect(submit.text()).not.toContain(i18n.global.t('settings.account.changePassword'))
    wrapper.unmount()
  })

  test('canSetPassword=false：保留当前密码框与「修改密码」按钮（普通改密路径不回归）', () => {
    const wrapper = mountPage(false)
    const form = findPasswordForm(wrapper)
    expect(form).toBeTruthy()

    expect(form!.text()).not.toContain(i18n.global.t('settings.account.setPasswordHint'))
    expect(form!.text()).toContain(i18n.global.t('settings.account.currentPassword'))
    expect(form!.findAll('input[type="password"]')).toHaveLength(3)

    const submit = form!.find('button[type="submit"]')
    expect(submit.text()).toContain(i18n.global.t('settings.account.changePassword'))
    wrapper.unmount()
  })

  test('canSetPassword=true 提交时调用 setPassword（免旧密码），不调用 changePassword', async () => {
    const wrapper = mountPage(true)
    const form = findPasswordForm(wrapper)
    expect(form).toBeTruthy()

    const inputs = form!.findAll('input[type="password"]')
    await inputs[0].setValue('brand-new-pw1')
    await inputs[1].setValue('brand-new-pw1')
    // 成功即 TokenVersion++ 全端吊销 → 组件跳转 /login；断言聚焦在
    // 「走了 set-password 分支」本身（window.location 赋值在 happy-dom 下安全）。
    await form!.find('button[type="submit"]').trigger('submit')
    await flushPromises()

    expect(vi.mocked(setPassword)).toHaveBeenCalledWith('brand-new-pw1')
    expect(vi.mocked(changePassword)).not.toHaveBeenCalled()
    wrapper.unmount()
  })
})


describe('SettingsPage public and private profile fields (issue #665)', () => {
  test('keeps email editing and verification outside the public profile section', async () => {
    const wrapper = mountPage(false)
    const publicSection = wrapper.findAll('section').reverse().find(section =>
      section.find('section-header-stub').exists() && section.find('section-header-stub').attributes('title') === i18n.global.t('settings.profile.title'))!
    expect(publicSection.text()).toContain(i18n.global.t('auth.username'))
    expect(publicSection.text()).not.toContain(i18n.global.t('auth.email'))
    const privateSection = wrapper.findAll('section').reverse().find(section =>
      section.find('section-header-stub').exists() && section.find('section-header-stub').attributes('title') === i18n.global.t('settings.privateAccount.title'))!
    expect(privateSection).toBeTruthy()
    expect(privateSection.find('section-header-stub').attributes('description')).toBe(i18n.global.t('settings.privateAccount.description'))
    await privateSection.find('button').trigger('click')
    await privateSection.find('input[type="email"]').setValue('new@example.com')
    await privateSection.find('input[type="password"]').setValue('current-password')
    const save = privateSection.findAll('button').find(button => button.text() === i18n.global.t('common.save'))!
    await save.trigger('click')
    await flushPromises()
    expect(saveUserEmail).toHaveBeenCalledWith('new@example.com', 'current-password')
    wrapper.unmount()
  })

  test('shows resend guidance rather than a success claim when the confirmation receipt is missing', async () => {
    vi.mocked(saveUserEmail).mockResolvedValueOnce('user.emailChange.emailRetry')
    const wrapper = mountPage(false)
    const section = wrapper.findAll('section').reverse().find(section =>
      section.find('section-header-stub').attributes('title') === i18n.global.t('settings.privateAccount.title'))!
    await section.find('button').trigger('click')
    await section.find('input[type="email"]').setValue('new@example.com')
    await section.find('input[type="password"]').setValue('current-password')
    await section.findAll('button').find(button => button.text() === i18n.global.t('common.save'))!.trigger('click')
    await flushPromises()
    expect(wrapper.text()).toContain(i18n.global.t('server.user.emailChange.emailRetry'))
    expect(wrapper.text()).not.toContain(i18n.global.t('settings.status.emailChangeStaged'))
    wrapper.unmount()
  })

  test.each([
    ['zh', '新邮箱 pending@example.com 待确认', '若未收到确认邮件，可在下方重发', '验证邮件已发往'],
    ['en', 'The new address pending@example.com is awaiting confirmation', 'If you have not received the confirmation email, resend it below', 'A confirmation email was sent to'],
    ['ja', '新しいメールアドレス pending@example.com は確認待ちです', '確認メールが届いていない場合は、下から再送できます', '確認メールを pending@example.com に送信しました'],
    ['de', 'Die neue Adresse pending@example.com muss noch bestätigt werden', 'Falls die Bestätigungs-E-Mail nicht angekommen ist, kannst du sie unten erneut anfordern', 'Eine Bestätigungs-E-Mail wurde an'],
  ] as const)('shows honest pending-email recovery after reload (%s)', async (locale, pending, retry, sent) => {
    const previousLocale = currentLocale()
    await setLocale(locale)
    const props = buildProps(false)
    props.user.email = 'current@example.com'
    props.user.pendingEmail = 'pending@example.com'
    vi.mocked(getActivationStatus).mockResolvedValueOnce({
      currentEmail: 'current@example.com', pendingEmail: 'pending@example.com',
      targetEmail: 'pending@example.com', state: 'ready', remainingToday: 3, dailyLimit: 3, retryAfterSeconds: 0,
    })
    // A new SettingsPage instance receives only the server's current and pending addresses,
    // exactly like a reload after the transient receipt has disappeared.
    const wrapper = mount(SettingsPage, {
      props: { layout, props },
      global: { plugins: [i18n], stubs: { UserAvatar: true, AvatarImageEditor: true, CoverImageEditor: true, SectionHeader: true, SiteSelect: true, teleport: true } },
    })
    try {
      await flushPromises()
      const section = wrapper.findAll('section').reverse().find(section => section.text().includes('pending@example.com'))!
      expect(section.find('section-header-stub').attributes('title')).toBe(i18n.global.t('settings.privateAccount.title'))
      expect(section.text()).toContain('current@example.com')
      expect(section.text()).toContain(pending)
      expect(section.text()).toContain(retry)
      expect(section.text()).not.toContain(sent)
      const resend = section.get('[data-testid="activation-email-action"]').findAll('button').find(button => button.text() === i18n.global.t('settings.emailVerification.action'))!
      expect(resend.attributes('disabled')).toBeUndefined()
    } finally {
      wrapper.unmount()
      await setLocale(previousLocale)
    }
  })

  test('keeps current-address verification and pending-address resend in the private section', async () => {
    const props = buildProps(false)
    props.user.pendingEmail = 'pending@example.com'
    const wrapper = mount(SettingsPage, {
      props: { layout: { ...layout, viewer: { ...layout.viewer, requiresEmailVerification: true } }, props },
      global: { plugins: [i18n], stubs: { UserAvatar: true, AvatarImageEditor: true, CoverImageEditor: true, SectionHeader: true, SiteSelect: true, teleport: true } },
    })
    const section = wrapper.findAll('section').reverse().find(section => section.text().includes('pending@example.com'))!
    expect(section.find('section-header-stub').attributes('title')).toBe(i18n.global.t('settings.privateAccount.title'))
    expect(section.text()).toContain(i18n.global.t('settings.emailVerification.title'))
    await flushPromises()
    const resend = section.findAll('button').find(button => button.text() === i18n.global.t('settings.emailVerification.action'))!
    await resend.trigger('click')
    await flushPromises()
    expect(resendActivationEmail).toHaveBeenCalled()
    wrapper.unmount()
  })
})


describe('Apple binding management on Web', () => {
  test('an existing native Apple binding can be disconnected without a Web Apple login flow', async () => {
    vi.mocked(getOAuthBindings).mockResolvedValueOnce({ apple: { bound: true, provider: 'apple' } })
    const wrapper = mountPage(false)
    await flushPromises()
    const label = wrapper.findAll('h3').find(item => item.text() === 'Apple')!
    expect(label).toBeTruthy()
    const row = label.element.parentElement!.parentElement!.parentElement!
    const disconnect = row.querySelector('button')!
    expect(disconnect.disabled).toBe(false)
    expect(disconnect.textContent).toContain(i18n.global.t('settings.binding.disconnect'))
    disconnect.click()
    await flushPromises()
    expect(unbindOAuth).toHaveBeenCalledWith('apple')
    expect(wrapper.findAll('h3').some(item => item.text() === 'Apple')).toBe(false)
    wrapper.unmount()
  })

  test('an unbound account is not offered a nonexistent Web Apple connection route', async () => {
    vi.mocked(getOAuthBindings).mockResolvedValueOnce({ apple: { bound: false } })
    const wrapper = mountPage(false)
    await flushPromises()
    expect(wrapper.findAll('h3').some(item => item.text() === 'Apple')).toBe(false)
    wrapper.unmount()
  })
})


describe('anonymous identity belongs to private settings', () => {
  test('profile editing has no identity setup; Privacy reveals the compact management row', async () => {
    const wrapper = mountPage(false)
    await flushPromises()
    expect(wrapper.find('#anonymous-identity').exists()).toBe(false)
    const tab = wrapper.findAll('nav button').find(button => button.text() === i18n.global.t('settings.tabs.privacy'))!
    await tab.trigger('click')
    await flushPromises()
    expect(wrapper.find('#anonymous-identity').exists()).toBe(true)
    expect(wrapper.find('#anonymous-identity').text()).toContain(i18n.global.t('anonymous.notSet'))
    expect(wrapper.find('#anonymous-identity').text()).not.toContain(i18n.global.t('anonymous.boundary'))
    wrapper.unmount()
  })
  test('the old anonymous-identity anchor opens Privacy instead of the public profile tab', async () => {
    const original = location.href
    history.replaceState(null, '', '/settings#anonymous-identity')
    const wrapper = mountPage(false)
    await flushPromises()
    expect(wrapper.find('#anonymous-identity').exists()).toBe(true)
    wrapper.unmount()
    history.replaceState(null, '', original)
  })
  test('switching away from the legacy anchor keeps the selected tab after reload', async () => {
    const original = location.href
    history.replaceState(null, '', '/settings#anonymous-identity')
    let wrapper = mountPage(false)
    try {
      await flushPromises()
      const account = wrapper.findAll('nav button').find(button => button.text() === i18n.global.t('settings.tabs.account'))!
      await account.trigger('click')
      await flushPromises()
      expect(new URL(location.href).hash).toBe('')
      expect(new URL(location.href).searchParams.get('tab')).toBe('account')
      wrapper.unmount()
      wrapper = mountPage(false)
      await flushPromises()
      expect(wrapper.find('#anonymous-identity').exists()).toBe(false)
    } finally {
      wrapper.unmount()
      history.replaceState(null, '', original)
    }
  })
})
