// @vitest-environment happy-dom
import { afterEach, expect, test } from 'vitest'
import { mount } from '@vue/test-utils'
import type { TopicPayload } from '@gooseforum/client'
import { i18n } from '@/runtime/i18n'
import StickerText from '@/site/components/StickerText.vue'
import TopicList from '@/site/components/TopicList.vue'
import TopicRow from '@/site/components/TopicRow.vue'
import { rememberStickerUrls, resetResolvedStickerCache } from '@/site/composables/useResolvedStickers'

const market = 'm_' + 'a'.repeat(40)
const personal = 'u_' + 'b'.repeat(48)
const generated = [market, personal]
const named = 'm_short'
const stickerUrls = new Map([
  [market, '/market.png'],
  [personal, '/personal.png'],
  [named, '/named.png'],
])
const content = '前文 [:sticker:' + market + ':] [:sticker:' + personal + ':] [:sticker:' + named + ':] 后文'
const topic: TopicPayload = {
  id: 42, title: '话题', description: content, url: '/p/42', pinWeight: 0,
  processStatus: 0, contentType: 2, author: { id: 1, username: 'reader', avatarUrl: '' },
  participants: [], categories: [], replyCount: 0, viewCount: 0,
  activityText: '', lastUpdateTime: '',
}
const global = { plugins: [i18n] }
const originalLocale = i18n.global.locale.value

afterEach(() => {
  i18n.global.locale.value = originalLocale
  resetResolvedStickerCache()
})

test.each(['zh', 'en'] as const)('topic row keeps the text and masks generated names in %s', (locale) => {
  i18n.global.locale.value = locale
  const wrapper = mount(TopicRow, { props: { topic, stickerUrls }, global })
  try {
    const custom = i18n.global.t('stickers.custom')
    expect(wrapper.get('p').text()).toBe('前文 [' + custom + '] [' + custom + '] [m_short] 后文')
    expect(wrapper.find('p img').exists()).toBe(false)
  } finally {
    wrapper.unmount()
  }
})

test('an untitled pinned link shows a readable label, not an internal key', () => {
  rememberStickerUrls(generated.concat(named).map(name => ({ name, url: stickerUrls.get(name)! })))
  const wrapper = mount(TopicList, {
    props: { topics: [{ ...topic, title: '', pinWeight: 1 }], showPinned: true }, global,
  })
  try {
    const link = wrapper.get('a[href="/p/42"]')
    expect(link.text()).toContain('[' + i18n.global.t('stickers.custom') + ']')
    expect(link.attributes('title')).not.toContain(market)
    expect(link.attributes('title')).not.toContain(personal)
    expect(link.attributes('title')).toContain('[m_short]')
  } finally {
    wrapper.unmount()
  }
})

test('preview images keep their URLs but use readable alternative text', () => {
  const wrapper = mount(StickerText, {
    props: { content: content + ' [:sticker:unknown:]', stickerUrls }, global,
  })
  try {
    const images = wrapper.findAll('img')
    expect(images.map(img => img.attributes('src'))).toEqual(['/market.png', '/personal.png', '/named.png'])
    const custom = '[' + i18n.global.t('stickers.custom') + ']'
    expect(images.map(img => img.attributes('alt'))).toEqual([custom, custom, '[m_short]'])
    expect(wrapper.text()).not.toContain('unknown')
  } finally {
    wrapper.unmount()
  }
})
