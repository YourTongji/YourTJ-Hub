// @vitest-environment happy-dom
import { afterEach, beforeEach, describe, expect, test, vi } from 'vitest'
import { DOMWrapper, flushPromises, mount, type VueWrapper } from '@vue/test-utils'
import { i18n } from '../src/runtime/i18n'
import { closePanel, consumeWikiJumpState, openPanel, panelOpen, type WikiSearchItem } from '../src/runtime/use-wiki-search'
import WikiSearchPanel from '../src/site/components/WikiSearchPanel.vue'

let wrapper: VueWrapper | null = null

beforeEach(() => {
  i18n.global.locale.value = 'zh'
})

afterEach(async () => {
  wrapper?.unmount()
  wrapper = null
  closePanel()
  await flushPromises()
  document.body.innerHTML = ''
  sessionStorage.clear()
  vi.restoreAllMocks()
  vi.unstubAllGlobals()
  vi.useRealTimers()
})

function searchItem(namespace: string, page: string, anchors: string[]): WikiSearchItem {
  return {
    namespace, path: `${namespace}/${page}`, title: page, anchors,
    titleHit: true, snippet: page, score: 1, hitType: 'title',
  }
}

const interleavedResults = [
  searchItem('A', 'first', ['s-1']),
  searchItem('B', 'first', ['s-2']),
  searchItem('A', '选课 指南', ['s-3', 's-4']),
]

describe('WikiSearchPanel grouped result navigation', () => {
  beforeEach(() => {
    vi.useFakeTimers({ toFake: ['setTimeout', 'clearTimeout'] })
    vi.spyOn(window.location, 'assign').mockImplementation(() => {})
  })

  async function search(items = interleavedResults) {
    vi.stubGlobal('fetch', vi.fn().mockResolvedValue({
      ok: true,
      json: async () => ({ result: { query: '选课', total: items.length, items } }),
    }))
    mountPanel()
    await flushPromises()
    const input = new DOMWrapper(document.querySelector<HTMLInputElement>('[role="combobox"]')!)
    await input.setValue('选课')
    await vi.advanceTimersByTimeAsync(120)
    await flushPromises()
    return input
  }

  function options() {
    return Array.from(document.querySelectorAll<HTMLButtonElement>('[role="option"]'))
  }

  function expectActive(input: DOMWrapper<HTMLInputElement>, index: number) {
    const selected = options().filter((option) => option.getAttribute('aria-selected') === 'true')
    expect(selected).toEqual([options()[index]])
    expect(input.attributes('aria-activedescendant')).toBe(selected[0]!.id)
  }

  test('Enter opens the highlighted grouped result and preserves its matching anchors', async () => {
    const input = await search()
    expect(options().map((option) => option.textContent)).toEqual([
      expect.stringContaining('A/first'),
      expect.stringContaining('A/选课 指南'),
      expect.stringContaining('B/first'),
    ])
    await input.trigger('keydown', { key: 'ArrowDown' })
    expectActive(input, 1)
    await input.trigger('keydown', { key: 'Enter' })
    expect(window.location.assign).toHaveBeenCalledWith('/wiki/A/%E9%80%89%E8%AF%BE%20%E6%8C%87%E5%8D%97#s-3')
    expect(consumeWikiJumpState()).toEqual({ query: '选课', anchors: ['s-3', 's-4'] })
  })

  test('a valid result with no anchors can open its page', async () => {
    const input = await search([searchItem('A', 'title only', [])])
    expectActive(input, 0)
    await input.trigger('keydown', { key: 'Enter' })
    expect(window.location.assign).toHaveBeenCalledWith('/wiki/A/title%20only')
    expect(consumeWikiJumpState()).toBeNull()
  })

  test('up and down wrap in visible order across namespace boundaries', async () => {
    const input = await search()
    expectActive(input, 0)
    await input.trigger('keydown', { key: 'ArrowUp' })
    expectActive(input, 2)
    await input.trigger('keydown', { key: 'ArrowDown' })
    expectActive(input, 0)
    await input.trigger('keydown', { key: 'ArrowDown' })
    expectActive(input, 1)
    await input.trigger('keydown', { key: 'ArrowDown' })
    expectActive(input, 2)
    await input.trigger('keydown', { key: 'Enter' })
    expect(window.location.assign).toHaveBeenCalledWith('/wiki/B/first#s-2')
  })

  test.each(['mouseenter then Enter', 'click'])('%s opens the displayed item', async (action) => {
    const input = await search()
    const second = new DOMWrapper(options()[1]!)
    if (action === 'click') {
      await second.trigger('click')
    } else {
      await second.trigger('mouseenter')
      expectActive(input, 1)
      await input.trigger('keydown', { key: 'Enter' })
    }
    expect(window.location.assign).toHaveBeenCalledWith('/wiki/A/%E9%80%89%E8%AF%BE%20%E6%8C%87%E5%8D%97#s-3')
    expect(consumeWikiJumpState()).toEqual({ query: '选课', anchors: ['s-3', 's-4'] })
  })

  test('single-namespace results without anchors retain their navigation behavior', async () => {
    const input = await search([searchItem('A', 'first', []), searchItem('A', 'second', [])])
    await input.trigger('keydown', { key: 'ArrowDown' })
    expectActive(input, 1)
    await input.trigger('keydown', { key: 'Enter' })
    expect(window.location.assign).toHaveBeenCalledWith('/wiki/A/second')
    expect(consumeWikiJumpState()).toBeNull()
  })

  test('empty results ignore navigation keys', async () => {
    const input = await search([])
    for (const key of ['ArrowDown', 'ArrowUp', 'Enter']) await input.trigger('keydown', { key })
    expect(options()).toHaveLength(0)
    expect(input.attributes('aria-activedescendant')).toBeUndefined()
    expect(window.location.assign).not.toHaveBeenCalled()
  })

  test('clearing the query removes the previous selection', async () => {
    const input = await search()
    await input.trigger('keydown', { key: 'ArrowDown' })
    await input.setValue('')
    await input.trigger('keydown', { key: 'Enter' })
    expect(options()).toHaveLength(0)
    expect(input.attributes('aria-activedescendant')).toBeUndefined()
    expect(window.location.assign).not.toHaveBeenCalled()
  })

  test('editing a nonempty query immediately invalidates the previous keyboard selection', async () => {
    const input = await search()
    await input.trigger('keydown', { key: 'ArrowDown' })
    expectActive(input, 1)
    vi.stubGlobal('fetch', vi.fn().mockResolvedValue(Response.json({
      result: { query: '课程', total: 1, items: [searchItem('B', 'new', ['s-5'])] },
    })))
    await input.setValue('课程')
    expect(options()).toHaveLength(0)
    await input.trigger('keydown', { key: 'Enter' })
    expect(window.location.assign).not.toHaveBeenCalled()
    expect(input.attributes('aria-activedescendant')).toBeUndefined()
    await vi.advanceTimersByTimeAsync(120)
    await flushPromises()
    expectActive(input, 0)
    await input.trigger('keydown', { key: 'Enter' })
    expect(window.location.assign).toHaveBeenCalledExactlyOnceWith('/wiki/B/new#s-5')
    expect(consumeWikiJumpState()).toEqual({ query: '课程', anchors: ['s-5'] })
  })

  test('a superseded request failure cannot replace current results', async () => {
    const input = await search()
    let rejectOld!: (error: Error) => void
    const slow = new Promise<Response>((_resolve, reject) => { rejectOld = reject })
    const fetcher = vi.fn().mockReturnValueOnce(slow).mockResolvedValueOnce(Response.json({
      result: { query: '最新', total: 1, items: [searchItem('B', 'latest', ['s-6'])] },
    }))
    vi.stubGlobal('fetch', fetcher)
    await input.setValue('过期')
    await vi.advanceTimersByTimeAsync(120)
    await input.setValue('最新')
    await vi.advanceTimersByTimeAsync(120)
    await flushPromises()
    expectActive(input, 0)
    rejectOld(new Error('Old response failed'))
    await flushPromises()
    expectActive(input, 0)
    await input.trigger('keydown', { key: 'Enter' })
    expect(window.location.assign).toHaveBeenCalledExactlyOnceWith('/wiki/B/latest#s-6')
  })

  test('only the newest request for a repeated query can supply results', async () => {
    const input = await search()
    let resolveOld!: (response: Response) => void
    const slow = new Promise<Response>(resolve => { resolveOld = resolve })
    const fetcher = vi.fn().mockReturnValueOnce(slow).mockResolvedValueOnce(Response.json({
      result: { query: '重复', total: 1, items: [searchItem('B', 'newer', ['s-7'])] },
    }))
    vi.stubGlobal('fetch', fetcher)
    await input.setValue('重复')
    await vi.advanceTimersByTimeAsync(120)
    await input.setValue('其他')
    await input.setValue('重复')
    await vi.advanceTimersByTimeAsync(120)
    await flushPromises()
    expectActive(input, 0)
    resolveOld(Response.json({
      result: { query: '重复', total: 1, items: [searchItem('A', 'older', ['s-8'])] },
    }))
    await flushPromises()
    await input.trigger('keydown', { key: 'Enter' })
    expect(window.location.assign).toHaveBeenCalledExactlyOnceWith('/wiki/B/newer#s-7')
  })

  test('closing and reopening invalidates a late failure from the previous panel', async () => {
    const input = await search()
    let rejectOld!: (error: Error) => void
    const slow = new Promise<Response>((_resolve, reject) => { rejectOld = reject })
    const fetcher = vi.fn().mockReturnValueOnce(slow).mockResolvedValueOnce(Response.json({
      result: { query: '选课', total: 1, items: [searchItem('A', 'reopened', ['s-9'])] },
    }))
    vi.stubGlobal('fetch', fetcher)
    await input.setValue('迟到')
    await vi.advanceTimersByTimeAsync(120)
    closePanel()
    await flushPromises()
    openPanel()
    await flushPromises()
    const reopened = new DOMWrapper(document.querySelector<HTMLInputElement>('[role="combobox"]')!)
    await reopened.setValue('选课')
    await vi.advanceTimersByTimeAsync(120)
    await flushPromises()
    expectActive(reopened, 0)
    expect(fetcher.mock.calls[0]![1].signal.aborted).toBe(true)
    rejectOld(new Error('Old panel failed'))
    await flushPromises()
    expectActive(reopened, 0)
    await reopened.trigger('keydown', { key: 'Enter' })
    expect(window.location.assign).toHaveBeenCalledExactlyOnceWith('/wiki/A/reopened#s-9')
  })

  test.each(['composition event', 'legacy IME keyCode'] as const)('%s leaves candidate keys to the input method', async (mode) => {
    const input = await search()
    expectActive(input, 0)
    input.element.dispatchEvent(new CompositionEvent('compositionstart', { bubbles: true }))
    input.element.value = '课程'
    input.element.dispatchEvent(new Event('input', { bubbles: true }))
    await flushPromises()
    // Vue defers v-model updates until compositionend, so old results still exist.
    for (const key of ['ArrowDown', 'ArrowUp', 'Enter']) {
      const event = new KeyboardEvent('keydown', {
        key, bubbles: true, cancelable: true, isComposing: mode === 'composition event',
      })
      if (mode === 'legacy IME keyCode') Object.defineProperty(event, 'keyCode', { value: 229 })
      input.element.dispatchEvent(event)
      expect(event.defaultPrevented).toBe(false)
      expectActive(input, 0)
    }
    expect(window.location.assign).not.toHaveBeenCalled()
    vi.stubGlobal('fetch', vi.fn().mockResolvedValue(Response.json({
      result: { query: '课程', total: 1, items: [searchItem('B', 'committed', ['s-10'])] },
    })))
    input.element.dispatchEvent(new CompositionEvent('compositionend', { bubbles: true }))
    await flushPromises()
    await vi.advanceTimersByTimeAsync(120)
    await flushPromises()
    expectActive(input, 0)
    await input.trigger('keydown', { key: 'Enter' })
    expect(window.location.assign).toHaveBeenCalledExactlyOnceWith('/wiki/B/committed#s-10')
  })

  test('unmounting during a search aborts and discards an old response before remount', async () => {
    const input = await search()
    let resolveOld!: (response: Response) => void
    const slow = new Promise<Response>(resolve => { resolveOld = resolve })
    const fetcher = vi.fn().mockReturnValueOnce(slow).mockResolvedValueOnce(Response.json({
      result: { query: '选课', total: 1, items: [searchItem('A', 'remounted', ['s-11'])] },
    }))
    vi.stubGlobal('fetch', fetcher)
    await input.setValue('选课旧')
    await vi.advanceTimersByTimeAsync(120)
    wrapper!.unmount()
    wrapper = null
    expect(panelOpen.value).toBe(false)
    expect(fetcher.mock.calls[0]![1].signal.aborted).toBe(true)
    mountPanel()
    await flushPromises()
    const remounted = new DOMWrapper(document.querySelector<HTMLInputElement>('[role="combobox"]')!)
    await remounted.setValue('选课')
    await vi.advanceTimersByTimeAsync(120)
    await flushPromises()
    resolveOld(Response.json({ result: { query: '选课旧', total: 1, items: [searchItem('B', 'unmounted', [])] } }))
    await flushPromises()
    expectActive(remounted, 0)
    await remounted.trigger('keydown', { key: 'Enter' })
    expect(window.location.assign).toHaveBeenCalledExactlyOnceWith('/wiki/A/remounted#s-11')
  })

  test('normalizes query whitespace in the same way as the backend', async () => {
    const input = await search()
    const fetcher = vi.fn().mockResolvedValue(Response.json({
      result: { query: '课程', total: 1, items: [searchItem('B', '课程指南', ['s-12'])] },
    }))
    vi.stubGlobal('fetch', fetcher)
    await input.setValue('\u0085课程\u0085')
    await vi.advanceTimersByTimeAsync(120)
    await flushPromises()
    expectActive(input, 0)
    expect(new URL(fetcher.mock.calls[0]![0], window.location.origin).searchParams.get('q')).toBe('课程')
    expect(options()[0]!.querySelector('mark')?.textContent).toBe('课程')
  })

  test('saves the normalized query that produced the matched anchors', async () => {
    const input = await search()
    vi.stubGlobal('fetch', vi.fn().mockResolvedValue(Response.json({
      result: { query: '课程', total: 1, items: [searchItem('B', '课程指南', ['s-12'])] },
    })))
    await input.setValue('\u0085课程\u0085')
    await vi.advanceTimersByTimeAsync(120)
    await flushPromises()
    expectActive(input, 0)
    await input.trigger('keydown', { key: 'Enter' })
    expect(consumeWikiJumpState()).toEqual({ query: '课程', anchors: ['s-12'] })
  })

  test('closing and reopening the panel removes the previous selection', async () => {
    const input = await search()
    await input.trigger('keydown', { key: 'ArrowDown' })
    expectActive(input, 1)
    closePanel()
    await flushPromises()
    openPanel()
    await flushPromises()
    const reopened = new DOMWrapper(document.querySelector<HTMLInputElement>('[role="combobox"]')!)
    expect(reopened.element.value).toBe('')
    expect(reopened.attributes('aria-activedescendant')).toBeUndefined()
    await reopened.trigger('keydown', { key: 'Enter' })
    expect(window.location.assign).not.toHaveBeenCalled()
  })
})

function mountPanel() {
  openPanel()
  wrapper = mount(WikiSearchPanel, {
    global: { plugins: [i18n] },
    attachTo: document.body,
  })
  return wrapper
}

describe('WikiSearchPanel Dialog 可访问性', () => {
  test('aria-describedby 指向存在的描述元素（P2-5 建议项）', async () => {
    mountPanel()
    await flushPromises()

    const dialog = document.querySelector('[role="dialog"]')
    expect(dialog).not.toBeNull()
    const describedBy = dialog?.getAttribute('aria-describedby')
    expect(describedBy).toBeTruthy()
    // reka-ui 自动把 aria-describedby 指向 DialogDescription 的 id
    expect(document.getElementById(describedBy!)).not.toBeNull()
    expect(document.getElementById(describedBy!)?.textContent).toContain('搜索')
  })

  test('点击遮罩（Content 自身区域）关闭面板（P1-3 建议项）', async () => {
    mountPanel()
    await flushPromises()
    expect(document.querySelector('[role="dialog"]')).not.toBeNull()

    // Content 是 fixed inset-0，卡片外点击命中 Content 自身 → @pointerdown.self 关闭
    const dialog = document.querySelector('[role="dialog"]')!
    dialog.dispatchEvent(new PointerEvent('pointerdown', { bubbles: true }))
    await flushPromises()

    expect(document.querySelector('[role="dialog"]')).toBeNull()
  })

  test('点击卡片内部不关闭面板', async () => {
    mountPanel()
    await flushPromises()

    // 内容经 Teleport 到 body，须用 document 查询；卡片内冒泡到 Content 时
    // target 非 Content 自身，@pointerdown.self 不触发，面板保持打开。
    const input = document.querySelector<HTMLInputElement>('input[role="combobox"]')
    expect(input).not.toBeNull()
    input!.dispatchEvent(new PointerEvent('pointerdown', { bubbles: true }))
    await flushPromises()

    expect(document.querySelector('[role="dialog"]')).not.toBeNull()
  })
})

describe('WikiSearchPanel search failures', () => {
  beforeEach(() => {
    vi.useFakeTimers({ toFake: ['setTimeout', 'clearTimeout'] })
  })

  test.each([
    ['HTTP 503', () => new Response('<html>Service unavailable</html>', { status: 503 })],
    ['HTTP 429', () => Response.json({ message: 'rate limited' }, { status: 429 })],
    ['invalid JSON', () => new Response('not JSON')],
    ['missing result', () => Response.json({})],
    ['missing query', () => Response.json({ result: { total: 0, items: [] } })],
    ['mismatched query', () => Response.json({ result: { query: '课程', total: 0, items: [] } })],
    ['missing items', () => Response.json({ result: { query: '选课', total: 0 } })],
    ['null item', () => Response.json({ result: { query: '选课', total: 1, items: [null] } })],
    ['empty item', () => Response.json({ result: { query: '选课', total: 1, items: [{}] } })],
    ['missing anchors', () => Response.json({ result: { query: '选课', total: 1, items: [{ ...interleavedResults[0], anchors: undefined }] } })],
    ['invalid anchor element', () => Response.json({ result: { query: '选课', total: 2, items: [interleavedResults[0], { ...interleavedResults[1], anchors: [1] }] } })],
    ['invalid path', () => Response.json({ result: { query: '选课', total: 1, items: [{ ...interleavedResults[0], path: null }] } })],
    ['invalid title', () => Response.json({ result: { query: '选课', total: 1, items: [{ ...interleavedResults[0], title: 1 }] } })],
    ['invalid snippet', () => Response.json({ result: { query: '选课', total: 1, items: [{ ...interleavedResults[0], snippet: null }] } })],
    ['backend unavailable', () => Response.json({ result: { query: '选课', total: 0, items: [], searchUnavailable: true } })],
  ])('%s shows unavailable rather than no results', async (_name, response) => {
    vi.stubGlobal('fetch', vi.fn().mockResolvedValue(response()))
    mountPanel()
    await flushPromises()
    const input = new DOMWrapper(document.querySelector<HTMLInputElement>('[role="combobox"]')!)
    await input.setValue('选课')
    await vi.advanceTimersByTimeAsync(120)
    await flushPromises()
    expect(document.body.textContent).toContain(i18n.global.t('wikiSearch.unavailable'))
    expect(document.body.textContent).not.toContain(i18n.global.t('wikiSearch.emptyTitle'))
    expect(document.querySelectorAll('[role="option"]')).toHaveLength(0)

    // A later successful query must leave the error state and remain a true empty result.
    vi.stubGlobal('fetch', vi.fn().mockResolvedValue(Response.json({
      result: { query: '课程', total: 0, items: [] },
    })))
    await input.setValue('课程')
    await vi.advanceTimersByTimeAsync(120)
    await flushPromises()
    expect(document.body.textContent).toContain(i18n.global.t('wikiSearch.emptyTitle'))
    expect(document.body.textContent).not.toContain(i18n.global.t('wikiSearch.unavailable'))
  })
})
