import { h, ref } from 'vue'
import { createBrowserApp } from './create-app'
import type { CategoryPageProps, LayoutPayload, TopicPayload } from '@gooseforum/client'
import CategoryPage from '../../../src/site/pages/CategoryPage.vue'
import QuestionSolution from '../../../src/site/components/QuestionSolution.vue'
import TopicFeedMeta from '../../../src/site/components/TopicFeedMeta.vue'
import { i18n, setLocale } from '../../../src/runtime/i18n'
import '../../../src/styles/resource.css'

await setLocale('zh')
const question: TopicPayload = {
  id: 42, title: '如何预约图书馆小组讨论室？', description: '可以提前几天预约，需要几位同学一起使用？',
  author: { id: 8, username: '梧桐树', avatarUrl: '/assets/test/fixtures/browser/topic-feed-art.svg' }, participants: [], categories: [],
  url: '/p/post/42', replyCount: 3, viewCount: 28, activityText: '', lastUpdateTime: new Date().toISOString(),
  processStatus: 0, contentType: 1, pinWeight: 0,
}
const sort = new URLSearchParams(location.search).get('sort') || 'latest'
const props: CategoryPageProps = {
  category: { id: 7, name: '校园生活', description: '', icon: '', color: '#3b82f6', url: '/c/life/7' },
  sort,
  tabs: ['latest', 'new', 'unsolved', 'solved'].map(key => ({
    key, active: key === sort, url: `/c/life/7/l/${key}`,
  })),
  topics: [question],
  pagination: { page: 1, nextPage: 0, hasNext: false, nextUrl: '' },
}
createBrowserApp({ setup() {
  const solved = ref(false)
  return () => h('main', { class: 'mx-auto max-w-4xl p-3' }, [
    h(CategoryPage, { props, layout: {} as LayoutPayload, pageUrl: '/c/life/7/l/' + sort }),
    h('section', { id: 'author', class: 'gf-card p-4' }, [
      h(TopicFeedMeta, { topic: { ...question, solved: solved.value } }),
      h(QuestionSolution, {
        topicId: 42, canSetSolved: true, solved: solved.value,
        onChanged: (value: boolean) => { solved.value = value },
      }),
    ]),
    h('section', { id: 'reader' }, [h(QuestionSolution, { topicId: 42, canSetSolved: false, solved: solved.value })]),
  ])
}}).use(i18n).mount('#app')
