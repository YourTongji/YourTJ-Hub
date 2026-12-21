import { h, ref } from 'vue'
import HomePage from '../../../src/site/pages/HomePage.vue'
import { resetFeedAccount } from '../../../src/runtime/feed-telemetry'
import { createBrowserApp } from './create-app'
import type { CategoryPageProps, LayoutPayload, TopicPayload } from '@gooseforum/client'
import CategoryPage from '../../../src/site/pages/CategoryPage.vue'
import PostSolutionCheck from '../../../src/site/components/PostSolutionCheck.vue'
import TopicFeedMeta from '../../../src/site/components/TopicFeedMeta.vue'
import { publishQuestionState } from '../../../src/site/utils/question-resolution'
import { i18n, setLocale } from '../../../src/runtime/i18n'
import '../../../src/styles/resource.css'

await setLocale('zh')
const question: TopicPayload = {
  id: 42, title: '如何预约图书馆小组讨论室？', description: '可以提前几天预约，需要几位同学一起使用？',
  author: { id: 8, username: '梧桐树', avatarUrl: '/assets/test/fixtures/browser/topic-feed-art.svg' }, participants: [], categories: [],
  url: '/p/post/42', replyCount: 3, viewCount: 28, activityText: '', lastUpdateTime: new Date().toISOString(),
  processStatus: 0, contentType: 1, pinWeight: 0,
}
const params = new URLSearchParams(location.search)
const sort = params.get('sort') || 'latest'
const list = params.get('list')
const pageUrl = list === 'home' ? '/?sort=' + sort : '/c/life/7/l/' + sort
const layout = { viewer: { id: 8, isAuthenticated: true, requiresEmailVerification: false } } as LayoutPayload
resetFeedAccount(layout.viewer.id)
question.solved = sort === 'solved'
const props: CategoryPageProps = {
  category: { id: 7, name: '校园生活', description: '', icon: '', color: '#3b82f6', url: '/c/life/7' },
  sort,
  tabs: ['latest', 'new', 'unsolved', 'solved'].map(key => ({
    key, active: key === sort, url: `/c/life/7/l/${key}`,
  })),
  topics: list ? Array.from({ length: 20 }, (_, i) => ({ ...question, id: 42 + i, url: '/p/post/' + (42 + i) })) : [question],
  pagination: list
    ? { page: 1, nextPage: 2, hasNext: true, nextUrl: pageUrl + (list === 'home' ? '&' : '?') + 'page=2' }
    : { page: 1, nextPage: 0, hasNext: false, nextUrl: '' },
}
createBrowserApp({ setup() {
  const solved = ref(question.solved)
  const postSolved = ref(question.solved)
  const homeProps = { ...props, announcement: { enabled: false, html: '', items: [] } }
  return () => h('main', { class: 'mx-auto max-w-4xl p-3' }, [
    list === 'home'
      ? h(HomePage, { props: homeProps, layout, pageUrl })
      : h(CategoryPage, { props, layout, pageUrl }),
    h('section', { id: 'author', class: 'gf-card p-4' }, [
      h(TopicFeedMeta, { topic: { ...question, solved: solved.value } }),
      h('div', { id: 'floor-43' }, [
        h(PostSolutionCheck, {
          topicId: 42, postId: 43, checked: postSolved.value,
          onChanged: (isSolution: boolean, topicSolved: boolean) => {
            postSolved.value = isSolution
            solved.value = topicSolved
            publishQuestionState(42, topicSolved)
          },
        }),
        postSolved.value
          ? h('span', { 'data-test': 'solution-stamp', class: '-rotate-6' }, '解决方案')
          : null,
      ]),
    ]),
    h('section', { id: 'reader' }, [h('span', { 'data-test': 'reader-floor' }, '读者视角')]),
  ])
}}).use(i18n).mount('#app')
