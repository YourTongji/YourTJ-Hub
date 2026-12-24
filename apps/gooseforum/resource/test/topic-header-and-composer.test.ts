// @vitest-environment happy-dom
import { describe, it, expect } from 'vitest'
import { mount, flushPromises } from '@vue/test-utils'
import { Eye, Heart, MessageSquare } from '@lucide/vue'
import type { TopicDetailProps } from '@gooseforum/client'
import TopicPage from '../src/site/pages/TopicPage.vue'
import PostComposer from '../src/site/components/PostComposer.vue'
import { createI18n } from 'vue-i18n'
import { useShellState } from '../src/runtime/shell-state'
import zh from '../src/locales/zh'

const i18n = createI18n({
  legacy: false,
  locale: 'zh',
  messages: { zh },
})

describe('TopicPage 页头', () => {
  async function mountTopic(overrides: Partial<TopicDetailProps['topic']> = {}) {
    const topic = {
      id: 102,
      title: '',
      description: '只有正文的瞬间',
      contentType: 2, // 瞬间
      createdAt: '2026-08-06 17:03:00',
      replyCount: 0,
      viewCount: 12,
      likeCount: 0,
      isLiked: false,
      isBookmarked: false,
      author: {
        id: 1,
        username: 'testuser',
        nickname: '测试作者',
        avatarUrl: '/avatar.png',
      },
      categories: [
        { id: 2, name: '闲聊茶馆', color: '#f59e0b', url: '/c/chat' },
      ],
      ...overrides,
    }

    const wrapper = mount(TopicPage, {
      props: {
        layout: { viewer: null } as any,
        props: {
          topic,
          posts: [],
          totalPosts: 1,
          replyTarget: null,
          postWindow: null,
          postStream: { posts: [] },
          hotTopics: [],
          permissions: { canPost: true },
        } as any,
      },
      global: {
        plugins: [i18n],
        stubs: {
          UserAvatar: true,
          PostStream: true,
          Breadcrumb: true,
          PostStreamFloatingActions: true,
        },
      },
    })
    await flushPromises()

    return wrapper
  }

  it('文章的两套页头元数据均显示分区和对应的回复、浏览、点赞数', async () => {
    const wrapper = await mountTopic({
      title: '文章标题',
      contentType: 3,
      replyCount: 12,
      viewCount: 345,
      likeCount: 67,
    })
    const header = wrapper.get('header')
    const categories = header.findAll('a[href="/c/chat"]')
    expect(categories.map(link => link.text())).toEqual(['闲聊茶馆', '闲聊茶馆'])

    // 分别核对每个计数的含义，避免日期或其他统计数字误匹配。
    for (const [icon, count] of [[MessageSquare, '12'], [Eye, '345'], [Heart, '67']] as const) {
      const counts = header.findAllComponents(icon)
        .map(item => item.element.parentElement?.textContent?.trim())
      expect(counts).toEqual([count, count])
    }
    wrapper.unmount()
  })

  it('无标题瞬间不渲染详情大标题，滚动页头标题保持为空', async () => {
    const wrapper = await mountTopic()
    expect(wrapper.find('h1').exists()).toBe(false)
    expect(useShellState().headerTitle).toBe('')
    wrapper.unmount()
  })
})

describe('PostComposer 对话框与高度调节手柄', () => {
  it('打开时提供可访问的高度调节手柄', async () => {
    const wrapper = mount(PostComposer, {
      props: {
        open: true,
        authenticated: true,
        submitting: false,
        errorMessage: '',
        successMessage: '',
      },
      global: {
        plugins: [i18n],
        stubs: {
          VditorOfficial: {
            template: '<div class="vditor-mock" />',
            methods: { focus() {} },
          },
          TurnstileWidget: true,
        },
      },
      attachTo: document.body,
    })
    await flushPromises()

    const dialog = document.body.querySelector('[role="dialog"]')
    expect(dialog).not.toBeNull()

    const resizeHandle = dialog?.querySelector('[role="separator"]')
    expect(resizeHandle).not.toBeNull()
    expect(resizeHandle?.getAttribute('aria-orientation')).toBe('horizontal')
    expect(resizeHandle?.getAttribute('aria-label')).toBe(i18n.global.t('topic.resizeComposer'))

    wrapper.unmount()
  })
})
