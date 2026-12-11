// @vitest-environment happy-dom
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { flushPromises, mount, type VueWrapper } from '@vue/test-utils'
import { createMemoryHistory, createRouter } from 'vue-router'
import { defineComponent } from 'vue'
import type { PagePayload, QuotedTopicPayload, TopicPayload, UserProfileProps, UserRepostPayload } from '@gooseforum/client'
import { i18n, setLocale } from '../src/runtime/i18n'
import QuotedTopicCard from '../src/site/components/QuotedTopicCard.vue'
import TopicCardActions from '../src/site/components/TopicCardActions.vue'
import TopicList from '../src/site/components/TopicList.vue'
import PublishPage from '../src/site/pages/PublishPage.vue'
import PostStream from '../src/site/components/PostStream.vue'
import TopicPage from '../src/site/pages/TopicPage.vue'
import UserPage from '../src/site/pages/UserPage.vue'
import TopicListFooter from '../src/site/components/TopicListFooter.vue'
import { layout as profileLayout, memberProfile } from './fixtures/profile'

const apiMocks = vi.hoisted(() => ({
  repostTopic: vi.fn(),
  likeTopic: vi.fn(),
  bookmarkTopic: vi.fn(),
  submitTopicResult: vi.fn(),
  resolveForumStickers: vi.fn(),
}))

vi.mock('@/runtime/api', async importOriginal => ({
  ...await importOriginal<typeof import('../src/runtime/api')>(),
  repostTopic: apiMocks.repostTopic,
  likeTopic: apiMocks.likeTopic,
  bookmarkTopic: apiMocks.bookmarkTopic,
  submitTopicResult: apiMocks.submitTopicResult,
  resolveForumStickers: apiMocks.resolveForumStickers,
}))

vi.mock('@/runtime/router', async (importOriginal) => ({
  ...await importOriginal<typeof import('@/runtime/router')>(),
  fetchPage: vi.fn(),
}))
vi.mock('@/runtime/content-updates', () => ({ useContentUpdates: vi.fn() }))

vi.mock('@/site/components/VditorOfficial.vue', () => ({
  default: defineComponent({
    props: { modelValue: String },
    emits: ['update:modelValue', 'input'],
    setup(props, { expose }) {
      expose({ syncValue: () => props.modelValue, getMentionContext: () => null })
    },
    template: `<textarea data-test="editor" :value="modelValue" @input="$emit('update:modelValue', $event.target.value); $emit('input')" />`,
  }),
}))

vi.mock('@/site/components/PostComposer.vue', () => ({
  default: {
    name: 'PostComposerStub',
    props: ['open', 'mode'],
    template: '<div data-test="post-composer" />',
  },
}))

import { fetchPage } from '@/runtime/router'

function sampleQuoted(overrides: Partial<QuotedTopicPayload> = {}): QuotedTopicPayload {
  return {
    id: 88,
    title: '被引用原帖',
    description: '原帖的精彩摘要内容',
    url: '/p/post/88',
    author: { id: 3, username: 'bob', nickname: 'Bob 同学', avatarUrl: '/avatar/bob.png' },
    images: ['/file/img/quoted.png'],
    createdAt: '2026-11-01T00:00:00Z',
    contentType: 2,
    ...overrides,
  }
}

function sampleTopic(overrides: Partial<TopicPayload> = {}): TopicPayload {
  return {
    id: 42,
    title: '转发测试帖',
    description: '测试摘要',
    url: '/p/post/42',
    author: { id: 1, username: 'alice', avatarUrl: '/avatar/alice.png' },
    participants: [],
    categories: [],
    replyCount: 7,
    viewCount: 100,
    likeCount: 5,
    repostCount: 2,
    pinWeight: 0,
    processStatus: 0,
    activityText: '刚刚',
    lastUpdateTime: '2026-11-02T00:00:00Z',
    contentType: 2,
    liked: false,
    bookmarked: false,
    reposted: false,
    ...overrides,
  }
}

const realLocation = window.location
let wrapper: VueWrapper | undefined

beforeEach(async () => {
  await setLocale('zh')
  document.body.innerHTML = ''
  apiMocks.repostTopic.mockReset()
  apiMocks.likeTopic.mockReset()
  apiMocks.bookmarkTopic.mockReset()
  apiMocks.submitTopicResult.mockReset()
  apiMocks.resolveForumStickers.mockReset().mockResolvedValue([])
  vi.mocked(fetchPage).mockReset()
  // @ts-expect-error replace location for redirect assertions
  delete window.location
  window.location = {
    href: 'http://localhost/',
    origin: 'http://localhost',
    pathname: '/',
    search: '',
    hash: '',
  } as unknown as Location
})

afterEach(() => {
  wrapper?.unmount()
  wrapper = undefined
  document.body.innerHTML = ''
  window.location = realLocation
})

describe('QuotedTopicCard', () => {
  it('renders author, title, description, thumbnail and clickable link', () => {
    wrapper = mount(QuotedTopicCard, {
      props: { quotedTopic: sampleQuoted() },
      global: { plugins: [i18n] },
    })
    const card = wrapper.get('[data-test="quoted-topic-card"]')
    expect(card.element.tagName).toBe('A')
    expect(card.attributes('href')).toBe('/p/post/88')
    expect(card.text()).toContain('Bob 同学')
    expect(card.text()).toContain('被引用原帖')
    expect(card.text()).toContain('原帖的精彩摘要内容')
    expect(card.get('img[src="/file/img/quoted.png"]').exists()).toBe(true)
  })

  it('renders anonymous persona tag when author has publicUid', () => {
    wrapper = mount(QuotedTopicCard, {
      props: {
        quotedTopic: sampleQuoted({
          author: { id: 0, kind: 'persona', publicUid: 'p_abc', username: '匿名学者', avatarUrl: '' },
        }),
      },
      global: { plugins: [i18n] },
    })
    expect(wrapper.text()).toContain('匿名学者')
    expect(wrapper.find('[data-test="quoted-topic-card"]').exists()).toBe(true)
  })

  it('renders unavailable tombstone non-clickably when unavailable is true', () => {
    wrapper = mount(QuotedTopicCard, {
      props: { quotedTopic: { id: 88, unavailable: true } },
      global: { plugins: [i18n] },
    })
    const tombstone = wrapper.get('[data-test="quoted-topic-unavailable"]')
    expect(tombstone.text()).toContain('该帖子已不可用')
    expect(wrapper.find('a').exists()).toBe(false)
  })

  it('emits remove when removable in non-interactive mode', async () => {
    wrapper = mount(QuotedTopicCard, {
      props: { quotedTopic: sampleQuoted(), interactive: false, removable: true },
      global: { plugins: [i18n] },
    })
    expect(wrapper.get('[data-test="quoted-topic-card"]').element.tagName).toBe('DIV')
    await wrapper.get('[data-test="quoted-topic-remove"]').trigger('click')
    expect(wrapper.emitted('remove')).toHaveLength(1)
  })
})

describe('TopicCardActions & RepostMenuPopover', () => {
  it('opens repost menu with Repost and Quote actions and reconciles optimistic repost', async () => {
    apiMocks.repostTopic.mockResolvedValueOnce({ reposted: true, repostCount: 3 })
    const topic = sampleTopic()
    wrapper = mount(TopicCardActions, {
      attachTo: document.body,
      props: { topic },
      global: { plugins: [i18n] },
    })

    const trigger = wrapper.get('[data-test="repost-trigger"]')
    expect(trigger.text()).toBe('2')
    await trigger.trigger('click')
    await flushPromises()

    const repostItem = document.body.querySelector<HTMLButtonElement>('[data-test="repost-menu-repost"]')
    const quoteItem = document.body.querySelector<HTMLAnchorElement>('[data-test="repost-menu-quote"]')
    expect(repostItem?.textContent).toContain('转发')
    expect(quoteItem?.getAttribute('href')).toBe('/publish?quoteTopicId=42&type=2')

    repostItem!.click()
    await flushPromises()

    expect(apiMocks.repostTopic).toHaveBeenCalledWith(42, 1, expect.objectContaining({ id: 42 }))
    expect(trigger.text()).toBe('3')
    expect(trigger.classes()).toContain('text-success')
    expect(topic.reposted).toBe(true)
    expect(topic.repostCount).toBe(3)
  })

  it('rolls back repost state on error and shows alert without mutating like state', async () => {
    apiMocks.repostTopic.mockRejectedValueOnce(new Error('repost failed'))
    wrapper = mount(TopicCardActions, {
      attachTo: document.body,
      props: { topic: sampleTopic({ liked: true, likeCount: 5, reposted: false, repostCount: 2 }) },
      global: { plugins: [i18n] },
    })

    await wrapper.get('[data-test="repost-trigger"]').trigger('click')
    await flushPromises()
    document.body.querySelector<HTMLButtonElement>('[data-test="repost-menu-repost"]')!.click()
    await flushPromises()

    const trigger = wrapper.get('[data-test="repost-trigger"]')
    expect(trigger.text()).toBe('2')
    expect(trigger.classes()).not.toContain('text-success')
    expect(wrapper.get('button[title="点赞"]').classes()).toContain('text-error')
    expect(wrapper.get('[role="alert"]').text()).toContain('repost failed')
  })

  it('redirects guests to login when clicking repost', async () => {
    wrapper = mount(TopicCardActions, {
      attachTo: document.body,
      props: { topic: sampleTopic({ reposted: undefined, liked: undefined, bookmarked: undefined }) },
      global: { plugins: [i18n] },
    })
    await wrapper.get('[data-test="repost-trigger"]').trigger('click')
    await flushPromises()
    document.body.querySelector<HTMLButtonElement>('[data-test="repost-menu-repost"]')!.click()
    await flushPromises()

    expect(window.location.href).toBe('/login?redirect=%2F')
    expect(apiMocks.repostTopic).not.toHaveBeenCalled()
  })

  it('renders QuotedTopicCard in TopicList card mode', () => {
    wrapper = mount(TopicList, {
      props: { topics: [sampleTopic({ quotedTopic: sampleQuoted() })], feedMode: 'card' },
      global: { plugins: [i18n] },
    })
    const quoted = wrapper.get('[data-test="quoted-topic-card"]')
    expect(quoted.attributes('href')).toBe('/p/post/88')
    expect(quoted.text()).toContain('被引用原帖')
  })
})

describe('PublishPage quote integration', () => {
  async function mountPublish(isEditing: boolean) {
    const router = createRouter({ history: createMemoryHistory(), routes: [{ path: '/publish', component: { template: '<div />' } }] })
    await router.push('/publish?quoteTopicId=88')
    await router.isReady()
    apiMocks.submitTopicResult.mockResolvedValue({ id: 99, pendingReview: false })
    wrapper = mount(PublishPage, {
      props: {
        layout: { viewer: { id: 7, isAuthenticated: true }, posting: {} } as any,
        props: {
          topicId: isEditing ? 99 : 0,
          isEditing,
          categories: [{ id: 1, name: '广场', color: '#3b82f6' }],
          topic: {
            title: '',
            content: '我的引用评论',
            categoryIds: [1],
            topicStatus: 1,
            contentType: 2,
            quoteTopicId: 88,
          },
          quotedTopic: sampleQuoted(),
        },
      },
      global: { plugins: [i18n, router], stubs: { PageHeader: true, MentionCandidates: true, StickerPicker: true } },
    })
    await flushPromises()
    return wrapper
  }

  it('displays QuotedTopicCard on create, passes quoteTopicId on submit, and supports detaching', async () => {
    const view = await mountPublish(false)
    expect(view.get('[data-test="publish-quoted-topic"]').text()).toContain('被引用原帖')
    expect(view.find('[data-test="quoted-topic-remove"]').exists()).toBe(true)

    await (view.vm as any).save()
    expect(apiMocks.submitTopicResult).toHaveBeenCalledWith(expect.objectContaining({
      contentType: 2,
      quoteTopicId: 88,
      topicStatus: 1,
    }))

    // Mount fresh and detach quote before saving
    view.unmount()
    apiMocks.submitTopicResult.mockClear()
    const detachedView = await mountPublish(false)
    await detachedView.get('[data-test="quoted-topic-remove"]').trigger('click')
    expect(detachedView.find('[data-test="publish-quoted-topic"]').exists()).toBe(false)
    await (detachedView.vm as any).save()
    expect(apiMocks.submitTopicResult.mock.calls[0]![0].quoteTopicId).toBeUndefined()
  })

  it('renders quote read-only on edit and omits quoteTopicId retargeting', async () => {
    const view = await mountPublish(true)
    expect(view.get('[data-test="publish-quoted-topic"]').text()).toContain('被引用原帖')
    expect(view.find('[data-test="quoted-topic-remove"]').exists()).toBe(false)
    await (view.vm as any).save()
    expect(apiMocks.submitTopicResult.mock.calls[0]![0].quoteTopicId).toBeUndefined()
  })
})

describe('TopicPage & PostStream repost and quote', () => {
  it('renders QuotedTopicCard on first post and handles repost toggle', async () => {
    apiMocks.repostTopic.mockResolvedValueOnce({ reposted: true, repostCount: 4 })
    wrapper = mount(TopicPage, {
      attachTo: document.body,
      props: {
        layout: {
          viewer: { id: 9, username: 'viewer', isAuthenticated: true, canAccessAdmin: false, isModerator: false, requiresEmailVerification: false, adminPermissions: [] },
        } as any,
        props: {
          topic: {
            id: 42,
            title: '引用详情页',
            description: '详情正文',
            url: '/p/post/42',
            topicStatus: 1,
            processStatus: 0,
            authorDeleted: false,
            moderatorRemoved: false,
            author: { id: 1, username: 'alice', avatarUrl: '' },
            participants: [],
            categories: [{ id: 1, name: '广场', url: '/c/1', color: '#3b82f6' }],
            replyCount: 1,
            maxPostNo: 1,
            viewCount: 50,
            likeCount: 2,
            repostCount: 3,
            isLiked: false,
            isReposted: false,
            isBookmarked: false,
            isWatched: false,
            quotedTopic: sampleQuoted(),
            createdAt: '2026-11-02T00:00:00Z',
            updatedAt: '2026-11-02T00:00:00Z',
            contentType: 2,
          },
          postStream: {
            posts: [{
              id: 101, topicId: 42, postNo: 1, content: '详情正文', renderedContent: '<p>详情正文</p>',
              processStatus: 0, isHidden: false, isAuthorDeleted: false, isModeratorRemoved: false,
              canModerate: false, author: { id: 1, username: 'alice', avatarUrl: '' },
              createdAt: '2026-11-02T00:00:00Z', isOwnPost: false, revisionCount: 1,
              likeCount: 2, isLiked: false, isBookmarked: false, isAnswer: false,
            }],
            replyTargets: [],
            hasBefore: false,
            hasAfter: false,
            total: 1,
            maxPostNo: 1,
          },
          hotTopics: [],
          permissions: { isOwnTopic: false, canPost: true, canModerateTopic: false },
        },
      },
      global: {
        plugins: [i18n],
        directives: {
          'code-copy': () => {},
          'code-highlight': () => {},
          'math-render': () => {},
          'content-enhancements': () => {},
        },
      },
    })
    await flushPromises()

    expect(wrapper.get('[data-test="quoted-topic-card"]').text()).toContain('被引用原帖')
    const desktopActions = wrapper.get('[data-test="desktop-topic-actions"]')
    await desktopActions.get('[data-test="repost-trigger"]').trigger('click')
    await flushPromises()
    document.body.querySelector<HTMLButtonElement>('[data-test="repost-menu-repost"]')!.click()
    await flushPromises()

    expect(apiMocks.repostTopic).toHaveBeenCalledWith(42, 1)
    expect(desktopActions.get('[data-test="repost-trigger"]').text()).toContain('4')
    expect(wrapper.findComponent(PostStream).emitted('repost-state')?.at(-1)?.[0]).toEqual({ repostCount: 4, isReposted: true })
  })
})

describe('UserPage reposts tab', () => {
  const repost1: UserRepostPayload = {
    id: 501,
    repostedAt: '2026-11-02T01:00:00Z',
    topic: sampleTopic({ id: 42, title: '第一条转发帖', quotedTopic: sampleQuoted() }),
  }
  const repost2: UserRepostPayload = {
    id: 502,
    repostedAt: '2026-11-01T01:00:00Z',
    topic: sampleTopic({ id: 43, title: '第二条转发帖' }),
  }

  it('renders reposts tab with attribution, quoted card, and cursor pagination', async () => {
    const activityTabs = [
      { key: 'timeline', url: '/u/1024/activity', active: false },
      { key: 'topics', url: '/u/1024/activity/topics', active: false },
      { key: 'reposts', url: '/u/1024/activity/reposts', active: true },
      { key: 'likes', url: '/u/1024/activity/likes', active: false },
    ]
    const props: UserProfileProps = {
      ...memberProfile,
      section: 'activity',
      activityTab: 'reposts',
      activityTabs,
      reposts: [repost1],
      pagination: { page: 1, nextPage: 2, hasNext: true, nextUrl: '/u/1024/activity/reposts?cursor=next' },
    }
    wrapper = mount(UserPage, {
      props: { layout: profileLayout, props },
      global: { plugins: [i18n], stubs: { PrivateNoteEditor: true } },
    })
    await flushPromises()

    expect(wrapper.get('[data-test="repost-attribution"]').text()).toContain('你已转发')
    expect(wrapper.text()).toContain('第一条转发帖')
    expect(wrapper.get('[data-test="quoted-topic-card"]').text()).toContain('被引用原帖')

    vi.mocked(fetchPage).mockResolvedValueOnce({
      props: {
        ...props,
        reposts: [repost1, repost2],
        pagination: { page: 2, nextPage: 0, hasNext: false, nextUrl: '' },
      },
    } as PagePayload<UserProfileProps>)
    await wrapper.findComponent(TopicListFooter).get('button').trigger('click')
    await flushPromises()

    expect(wrapper.findAll('[data-test="user-repost-item"]')).toHaveLength(2)
    expect(wrapper.text()).toContain('第二条转发帖')
  })

  it('hides reposts tab behind profileTopics visibility gate for visitors', () => {
    const props: UserProfileProps = {
      ...memberProfile,
      isOwnProfile: false,
      user: { ...memberProfile.user, isSelf: false },
      section: 'activity',
      activityTab: 'reposts',
      reposts: [repost1],
      visibility: {
        ...memberProfile.visibility,
        profileTopics: { visible: false, reason: 'followers' },
      },
    }
    wrapper = mount(UserPage, {
      props: { layout: profileLayout, props },
      global: { plugins: [i18n], stubs: { PrivateNoteEditor: true } },
    })

    expect(wrapper.get('[data-test="profile-section-hidden"]').attributes('data-reason')).toBe('followers')
    expect(wrapper.find('[data-test="user-repost-item"]').exists()).toBe(false)
  })
})
