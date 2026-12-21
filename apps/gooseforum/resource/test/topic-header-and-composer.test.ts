// @vitest-environment happy-dom
import { describe, it, expect } from 'vitest'
import { mount, flushPromises } from '@vue/test-utils'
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

describe('TopicPage 页头标题状态', () => {
  it('无标题瞬间不渲染详情大标题，滚动页头标题保持为空', async () => {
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
