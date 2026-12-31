// @vitest-environment happy-dom
import { beforeEach, describe, expect, test, vi } from 'vitest'
import { flushPromises, mount } from '@vue/test-utils'
import { nextTick } from 'vue'
import { i18n } from '../src/runtime/i18n'
import type { StickerItem, StickerMarketPack, StickerMarketPackDetail, StickerMarketPage, StickerOfficialPack } from '../packages/client/src/contracts/sticker'

const getForumStickers = vi.fn<() => Promise<StickerItem[]>>()
const getForumStickerPacks = vi.fn<() => Promise<StickerOfficialPack[]>>()
const getMyStickers = vi.fn<() => Promise<StickerItem[]>>()
const getMyStickerPacks = vi.fn<() => Promise<StickerMarketPack[]>>()
const getStickerMarket = vi.fn<(query: unknown) => Promise<StickerMarketPage>>()
const getStickerMarketPack = vi.fn<(id: number) => Promise<StickerMarketPackDetail>>()
const saveMyStickerPack = vi.fn<(id: number) => Promise<StickerMarketPack>>()
const deleteMyStickerPack = vi.fn<(id: number) => Promise<void>>()

vi.mock('@/runtime/api', () => ({
  ApiResponseError: class ApiResponseError extends Error {},
  getForumStickers: () => getForumStickers(),
  getForumStickerPacks: () => getForumStickerPacks(),
  getMyStickers: () => getMyStickers(),
  saveMyStickerEntry: vi.fn(),
  deleteMySticker: vi.fn(),
  orderMyStickers: vi.fn(),
  uploadImageFile: vi.fn(),
  getMyStickerPacks: () => getMyStickerPacks(),
  getStickerMarket: (query: unknown) => getStickerMarket(query),
  getStickerMarketPack: (id: number) => getStickerMarketPack(id),
  saveMyStickerPack: (id: number) => saveMyStickerPack(id),
  deleteMyStickerPack: (id: number) => deleteMyStickerPack(id),
}))

const marketPack: StickerMarketPack = { id: 9201, name: 'Pack One', topic: 'anime', stickerCount: 2, coverUrl: '/file/img/stickers/market/a.png' }
const marketStickers: StickerItem[] = [
  { name: 'm_aaaa', url: '/file/img/stickers/market/a.png', displayName: 'Pack One 1', pack: 'market' },
  { name: 'm_bbbb', url: '/file/img/stickers/market/b.png', displayName: 'Pack One 2', pack: 'market' },
]

const stickers: StickerItem[] = [
  { name: 'smile', url: '/file/img/stickers/smile.png' },
  { name: 'wave', url: '/file/img/stickers/wave.gif' },
]

// useStickerLibrary 的缓存是模块级状态：每个用例 resetModules 后动态 import，
// 保证各用例从空白缓存开始；vi.mock 注册不受 resetModules 影响。
async function importStickerPicker() {
  vi.resetModules()
  const mod = await import('../src/site/components/StickerPicker.vue')
  return mod.default
}

function mountPicker(StickerPicker: typeof import('../src/site/components/StickerPicker.vue').default, props: Record<string, unknown> = {}) {
  return mount(StickerPicker, {
    props: { open: true, ...props },
    // 预览气泡挂在 body 上；桩掉 Teleport 让它留在组件树里便于断言。
    global: { plugins: [i18n], stubs: { teleport: true } },
  })
}

beforeEach(() => {
  i18n.global.locale.value = 'zh'
  vi.clearAllMocks()
  getMyStickerPacks.mockResolvedValue([])
  getForumStickerPacks.mockRejectedValue(new Error('old server'))
  getMyStickers.mockResolvedValue([])
})

describe('StickerPicker 表情包选择面板（MADR 0030）', () => {
  test('打开时拉取启用贴纸并渲染懒加载网格预览', async () => {
    getForumStickers.mockResolvedValue(stickers)
    const StickerPicker = await importStickerPicker()
    const wrapper = mountPicker(StickerPicker)
    await flushPromises()

    expect(getForumStickers).toHaveBeenCalledTimes(1)
    const cells = wrapper.findAll('.gf-sticker-cell')
    expect(cells).toHaveLength(2)
    const img = cells[0].find('img')
    expect(img.attributes('src')).toBe('/file/img/stickers/smile.png')
    expect(img.attributes('loading')).toBe('lazy')
    expect(cells[1].attributes('aria-label')).toBe('wave')
    wrapper.unmount()
  })

  test('点击贴纸 emit select(name)，token 由宿主拼装', async () => {
    getForumStickers.mockResolvedValue(stickers)
    const StickerPicker = await importStickerPicker()
    const wrapper = mountPicker(StickerPicker)
    await flushPromises()

    await wrapper.findAll('.gf-sticker-cell')[1].trigger('click')
    expect(wrapper.emitted('select')).toEqual([['wave']])
    wrapper.unmount()
  })

  test('模块级缓存全站共享：重复打开不再发请求', async () => {
    getForumStickers.mockResolvedValue(stickers)
    const StickerPicker = await importStickerPicker()
    const first = mountPicker(StickerPicker)
    await flushPromises()
    expect(getForumStickers).toHaveBeenCalledTimes(1)
    first.unmount()

    const second = mountPicker(StickerPicker)
    await flushPromises()
    expect(getForumStickers).toHaveBeenCalledTimes(1)
    expect(second.findAll('.gf-sticker-cell')).toHaveLength(2)
    second.unmount()
  })

  test('加载失败显示错误文案与重试，重试成功后渲染列表', async () => {
    getForumStickers.mockRejectedValueOnce(new Error('offline'))
    const StickerPicker = await importStickerPicker()
    const wrapper = mountPicker(StickerPicker)
    await flushPromises()

    expect(wrapper.text()).toContain(i18n.global.t('api.stickersLoadFailed'))
    getForumStickers.mockResolvedValueOnce(stickers)
    await wrapper.find(`button[aria-label="${i18n.global.t('common.retry')}"]`).trigger('click')
    await flushPromises()
    expect(wrapper.findAll('.gf-sticker-cell')).toHaveLength(2)
    wrapper.unmount()
  })

  test('空列表显示空态文案', async () => {
    getForumStickers.mockResolvedValue([])
    const StickerPicker = await importStickerPicker()
    const wrapper = mountPicker(StickerPicker)
    await flushPromises()

    expect(wrapper.text()).toContain(i18n.global.t('stickers.empty'))
    wrapper.unmount()
  })

  test('只保留本编辑器表情包触发器与面板内部，正文和其他编辑器点击关闭', async () => {
    getForumStickers.mockResolvedValue(stickers)
    const StickerPicker = await importStickerPicker()
    const wrapper = mount(StickerPicker, {
      props: { open: true },
      global: { plugins: [i18n], stubs: { teleport: true } },
      attachTo: document.body,
    })
    const fixture = document.createElement('div')
    fixture.className = 'vditor vditor-official'
    fixture.innerHTML = '<div class="vditor-toolbar"><button data-type="sticker"><span>贴纸</span></button><button data-type="emoji">表情</button><button data-type="more">更多</button><div class="vditor-hint"><button data-type="sticker"><span>更多贴纸</span></button></div></div><div contenteditable="true">正文</div>'
    const other = fixture.cloneNode(true) as HTMLElement
    // The actual three picker hosts render the panel and its editor as siblings.
    wrapper.element.parentElement!.prepend(fixture)
    document.body.appendChild(other)
    const down = (target: Element) => {
      const event = new Event('pointerdown', { bubbles: true, cancelable: true })
      target.dispatchEvent(event)
      expect(event.defaultPrevented).toBe(false)
    }
    try {
      await flushPromises()
      await nextTick()
      down(wrapper.get('.gf-sticker-cell').element)
      down(fixture.querySelector('button[data-type="sticker"] span')!)
      down(fixture.querySelector('.vditor-hint button[data-type="sticker"] span')!)
      expect(wrapper.emitted('close')).toBeUndefined()
      down(fixture.querySelector('[contenteditable]')!)
      expect(wrapper.emitted('close')).toHaveLength(1)
      down(fixture.querySelector('[data-type="emoji"]')!)
      expect(wrapper.emitted('close')).toHaveLength(2)
      down(other.querySelector('[data-type="sticker"]')!)
      expect(wrapper.emitted('close')).toHaveLength(3)
      down(document.body)
      expect(wrapper.emitted('close')).toHaveLength(4)
    } finally {
      other.remove()
      fixture.remove()
      wrapper.unmount()
    }
  })

  test('打开后在 nextTick 前卸载，不再注册文档或视口监听', async () => {
    getForumStickers.mockResolvedValue(stickers)
    const StickerPicker = await importStickerPicker()
    const documentAdd = vi.spyOn(document, 'addEventListener')
    const windowAdd = vi.spyOn(window, 'addEventListener')
    try {
      const wrapper = mountPicker(StickerPicker)
      wrapper.unmount()
      await flushPromises()
      expect(documentAdd.mock.calls.filter(([type]) => type === 'pointerdown')).toHaveLength(0)
      expect(windowAdd.mock.calls.filter(([type]) => type === 'resize' || type === 'scroll')).toHaveLength(0)
    } finally {
      documentAdd.mockRestore()
      windowAdd.mockRestore()
    }
  })

  test('关闭后卸载外部点击监听：再次分发不再 emit', async () => {
    getForumStickers.mockResolvedValue(stickers)
    const StickerPicker = await importStickerPicker()
    const wrapper = mountPicker(StickerPicker)
    await flushPromises()
    await nextTick()
    await wrapper.setProps({ open: false })
    await nextTick()

    document.body.dispatchEvent(new Event('pointerdown', { bubbles: true }))
    expect(wrapper.emitted('close')).toBeUndefined()
    wrapper.unmount()
  })

  test('已添加的市场表情包显示为页签，点开后插入其中的贴纸', async () => {
    getForumStickers.mockResolvedValue(stickers)
    getMyStickerPacks.mockResolvedValue([marketPack])
    getStickerMarketPack.mockResolvedValue({ pack: marketPack, stickers: marketStickers })
    const StickerPicker = await importStickerPicker()
    const wrapper = mountPicker(StickerPicker)
    await flushPromises()

    await wrapper.get('button[aria-label="Pack One"]').trigger('click')
    await flushPromises()
    expect(getStickerMarketPack).toHaveBeenCalledWith(9201)
    const cells = wrapper.findAll('.gf-sticker-cell')
    expect(cells.map(cell => cell.attributes('aria-label'))).toEqual(['Pack One 1', 'Pack One 2'])
    await cells[1].trigger('click')
    expect(wrapper.emitted('select')).toEqual([['m_bbbb']])
    wrapper.unmount()
  })

  test('市场浏览：添加表情包后回读成员状态，失败时提示', async () => {
    getForumStickers.mockResolvedValue(stickers)
    getStickerMarket.mockResolvedValue({ topics: [{ id: 'anime', label: '动画' }], packs: [marketPack], total: 1, page: 1, pageSize: 24 })
    saveMyStickerPack.mockRejectedValueOnce(new Error('最多添加 50 个表情包，请先移除一些。'))
    const StickerPicker = await importStickerPicker()
    const wrapper = mountPicker(StickerPicker)
    await flushPromises()

    await wrapper.get(`button[aria-label="${i18n.global.t('stickers.openMarket')}"]`).trigger('click')
    await flushPromises()
    expect(wrapper.text()).toContain('动画')
    const add = () => wrapper.find(`button[aria-label="${i18n.global.t('stickers.addPackLabel', { name: 'Pack One' })}"]`)
    await add().trigger('click')
    await flushPromises()
    expect(saveMyStickerPack).toHaveBeenCalledWith(9201)
    expect(add().exists()).toBe(true)
    expect(wrapper.get('[role="alert"]').text()).toContain('50')

    saveMyStickerPack.mockResolvedValueOnce(marketPack)
    getMyStickerPacks.mockResolvedValueOnce([marketPack])
    await add().trigger('click')
    await flushPromises()
    expect(wrapper.find(`button[aria-label="${i18n.global.t('stickers.removePackLabel', { name: 'Pack One' })}"]`).exists()).toBe(true)
    expect(wrapper.find('button[aria-label="Pack One"]').exists()).toBe(true)
    wrapper.unmount()
  })

  // 与 App 市场详情一致：市场里浏览的表情包只能放大预览，添加后到它的页签插入。
  test('市场浏览中的表情包点击只放大预览，不插入编辑器', async () => {
    getForumStickers.mockResolvedValue(stickers)
    getStickerMarket.mockResolvedValue({ topics: [], packs: [marketPack], total: 1, page: 1, pageSize: 24 })
    getStickerMarketPack.mockResolvedValue({ pack: marketPack, stickers: marketStickers })
    const StickerPicker = await importStickerPicker()
    const wrapper = mountPicker(StickerPicker)
    await flushPromises()

    await wrapper.get(`button[aria-label="${i18n.global.t('stickers.openMarket')}"]`).trigger('click')
    await flushPromises()
    await wrapper.get('.gf-sticker-pack-open').trigger('click')
    await flushPromises()
    const cells = wrapper.findAll('.gf-sticker-cell')
    expect(cells[0].attributes('aria-label')).toBe(i18n.global.t('stickers.viewLargerLabel', { name: 'Pack One 1' }))
    await cells[0].trigger('click')
    expect(wrapper.emitted('select')).toBeUndefined()
    expect(wrapper.get('.gf-sticker-preview-label').text()).toBe('Pack One 1')
    wrapper.unmount()
  })

  test('触屏长按显示放大预览，松手不插入；之后单击照常插入', async () => {
    vi.useFakeTimers()
    getForumStickers.mockResolvedValue(stickers)
    const StickerPicker = await importStickerPicker()
    const wrapper = mountPicker(StickerPicker)
    await flushPromises()

    const cell = wrapper.findAll('.gf-sticker-cell')[0]
    await cell.trigger('pointerdown', { pointerType: 'touch', clientX: 10, clientY: 10 })
    await vi.advanceTimersByTimeAsync(400)
    expect(wrapper.find('.gf-sticker-preview img').attributes('src')).toBe('/file/img/stickers/smile.png')
    await cell.trigger('pointerup', { pointerType: 'touch' })
    await cell.trigger('click')
    expect(wrapper.find('.gf-sticker-preview').exists()).toBe(false)
    expect(wrapper.emitted('select')).toBeUndefined()

    await cell.trigger('pointerdown', { pointerType: 'touch', clientX: 10, clientY: 10 })
    await cell.trigger('pointerup', { pointerType: 'touch' })
    await cell.trigger('click')
    expect(wrapper.emitted('select')).toEqual([['smile']])
    vi.useRealTimers()
    wrapper.unmount()
  })

  test('滑动滚动会取消长按，pointercancel 关闭预览', async () => {
    vi.useFakeTimers()
    getForumStickers.mockResolvedValue(stickers)
    const StickerPicker = await importStickerPicker()
    const wrapper = mountPicker(StickerPicker)
    await flushPromises()

    const grid = wrapper.get('.gf-sticker-picker-grid')
    const cell = wrapper.findAll('.gf-sticker-cell')[0]
    await cell.trigger('pointerdown', { pointerType: 'touch', clientX: 10, clientY: 10 })
    await grid.trigger('pointermove', { pointerType: 'touch', clientX: 10, clientY: 40 })
    await vi.advanceTimersByTimeAsync(400)
    expect(wrapper.find('.gf-sticker-preview').exists()).toBe(false)

    await cell.trigger('pointerdown', { pointerType: 'touch', clientX: 10, clientY: 10 })
    await vi.advanceTimersByTimeAsync(400)
    expect(wrapper.find('.gf-sticker-preview').exists()).toBe(true)
    await grid.trigger('pointercancel', { pointerType: 'touch' })
    expect(wrapper.find('.gf-sticker-preview').exists()).toBe(false)
    vi.useRealTimers()
    wrapper.unmount()
  })

  test('鼠标悬停片刻显示预览，移出网格关闭；Esc 先关预览再关面板', async () => {
    vi.useFakeTimers()
    getForumStickers.mockResolvedValue(stickers)
    const StickerPicker = await importStickerPicker()
    const wrapper = mountPicker(StickerPicker)
    await flushPromises()

    const cells = wrapper.findAll('.gf-sticker-cell')
    await cells[1].trigger('pointerenter', { pointerType: 'mouse' })
    await vi.advanceTimersByTimeAsync(350)
    expect(wrapper.find('.gf-sticker-preview-label').text()).toBe('wave')
    await wrapper.get('.gf-sticker-picker-grid').trigger('pointerleave', { pointerType: 'mouse' })
    expect(wrapper.find('.gf-sticker-preview').exists()).toBe(false)

    await cells[0].trigger('pointerenter', { pointerType: 'mouse' })
    await vi.advanceTimersByTimeAsync(350)
    await wrapper.get('[role="dialog"]').trigger('keydown', { key: 'Escape' })
    expect(wrapper.find('.gf-sticker-preview').exists()).toBe(false)
    expect(wrapper.emitted('close')).toBeUndefined()
    await wrapper.get('[role="dialog"]').trigger('keydown', { key: 'Escape' })
    expect(wrapper.emitted('close')).toHaveLength(1)
    vi.useRealTimers()
    wrapper.unmount()
  })

  test('官方表情包按分组顺序显示名称与封面，点选分组只显示该组', async () => {
    getForumStickers.mockResolvedValue([
      { name: 'smile', url: '/smile.png', pack: 'official' },
      { name: 'bug', url: '/bug.png', pack: 'memes' },
      { name: 'wave', url: '/wave.png', pack: 'official' },
      { name: 'loose', url: '/loose.png', pack: 'unnamed' },
    ])
    getForumStickerPacks.mockResolvedValue([
      { key: 'memes', name: '程序员梗', coverUrl: '/bug.png', stickerCount: 1 },
      { key: 'official', name: '默认', coverUrl: '', stickerCount: 2 },
    ])
    const StickerPicker = await importStickerPicker()
    const wrapper = mountPicker(StickerPicker)
    await flushPromises()

    const chips = wrapper.findAll('.gf-sticker-chip')
    expect(chips.map((chip) => chip.text())).toEqual([i18n.global.t('stickers.allTopics'), '程序员梗', '默认', 'unnamed'])
    expect(chips[1].find('img').attributes('src')).toBe('/bug.png')
    // "All" keeps each pack together, in pack order.
    expect(wrapper.findAll('.gf-sticker-cell').map((cell) => cell.attributes('aria-label'))).toEqual(['bug', 'smile', 'wave', 'loose'])

    await chips[2].trigger('click')
    expect(wrapper.findAll('.gf-sticker-cell').map((cell) => cell.attributes('aria-label'))).toEqual(['smile', 'wave'])
    wrapper.unmount()
  })

  test('“我的”页签列出收藏与上传；审核中的不能插入，管理按钮关闭面板并打开管理窗口', async () => {
    getForumStickers.mockResolvedValue(stickers)
    getMyStickers.mockResolvedValue([
      { name: 'smile', url: '/smile.png', displayName: '微笑' },
      { name: 'u_' + 'a'.repeat(48), url: '/u.png', isOfficial: false, isEnabled: false, reviewStatus: 'pending' },
    ])
    const StickerPicker = await importStickerPicker()
    const { myStickersDialogOpen } = await import('../src/site/composables/useMyStickersDialog')
    const wrapper = mountPicker(StickerPicker)
    await flushPromises()

    await wrapper.findAll('.gf-sticker-tab').find((tab) => tab.text() === i18n.global.t('stickers.tabMine'))!.trigger('click')
    await flushPromises()
    expect(getMyStickers).toHaveBeenCalledTimes(1)
    const cells = wrapper.findAll('.gf-sticker-cell')
    expect(cells).toHaveLength(2)
    expect(cells[1].attributes('aria-disabled')).toBe('true')
    expect(cells[1].attributes('aria-label')).toBe(i18n.global.t('stickers.mine.pendingCell', { name: i18n.global.t('stickers.custom') }))
    await cells[1].trigger('click')
    expect(wrapper.emitted('select')).toBeUndefined()
    await cells[0].trigger('click')
    expect(wrapper.emitted('select')).toEqual([['smile']])

    await wrapper.findAll('.gf-sticker-manage').find((button) => button.text().includes(i18n.global.t('stickers.mine.manage')))!.trigger('click')
    expect(wrapper.emitted('close')).toHaveLength(1)
    expect(myStickersDialogOpen.value).toBe(true)
    wrapper.unmount()
  })
})
