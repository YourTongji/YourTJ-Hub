import { h, ref } from 'vue'
import PostStream from '../../../src/site/components/PostStream.vue'
import PostReplyRow from '../../../src/site/components/PostReplyRow.vue'
import { createBrowserApp } from './create-app'
import type { PostPayload, ViewerPayload } from '@gooseforum/client'
import { i18n, setLocale } from '../../../src/runtime/i18n'
import '../../../src/styles/resource.css'

await setLocale('zh')
const viewer = { id: 1, username: 'owner', isAuthenticated: true } as ViewerPayload
const author = { id: 2, username: 'peer', avatarUrl: '' }
function post(id: number, postNo: number, extra: Partial<PostPayload> = {}): PostPayload {
  return {
    id, postNo, topicId: 42, content: 'Reply ' + id, renderedContent: '<p>Reply ' + id + '</p>',
    processStatus: 0, isHidden: false, isAuthorDeleted: false, isModeratorRemoved: false,
    canModerate: false, author, createdAt: '2026-12-20T08:00:00Z',
    updatedAt: '2026-12-20T08:00:00Z', revisionCount: 0, likeCount: 0,
    isLiked: false, isBookmarked: false, isAnswer: false, isSolution: false, canMarkSolution: false,
    ...extra,
  }
}
const app = createBrowserApp({ setup() {
  const solved = ref(false)
  const nested = ref(post(201, 4, { canMarkSolution: true, isSolution: true }))
  const posts = ref<PostPayload[]>([
    post(100, 1),
    post(101, 2, { canMarkSolution: true }),
    post(102, 3, { isSolution: true }),
  ])
  return () => h('div', [
    h('section', { id: 'stream' }, h(PostStream, {
      topicId: 42, topicTitle: 'Question', contentType: 1, solved: solved.value,
      viewer, canPost: true,
      initialPostStream: { posts: posts.value, replyTargets: [], hasBefore: false, hasAfter: false, total: 3, maxPostNo: 4 },
      onSolutionChanged: (value: boolean) => {
        solved.value = value
        const target = posts.value.find(item => item.id === 101)
        if (target) target.isSolution = value
      },
    })),
    h('section', { id: 'nested' }, h(PostReplyRow, {
      post: nested.value, isQuestionTopic: true, authenticated: true, canPost: true,
      actionState: { likeCount: 0, isLiked: false, isBookmarked: false, actingLike: false, actingBookmark: false },
      onSolutionChanged: (isSolution: boolean, topicSolved: boolean) => {
        nested.value = { ...nested.value, isSolution }
        solved.value = topicSolved
      },
    })),
    h('section', { id: 'readonly' }, h(PostReplyRow, {
      post: post(202, 5, { isSolution: true }), isQuestionTopic: true, authenticated: true, canPost: true,
      actionState: { likeCount: 0, isLiked: false, isBookmarked: false, actingLike: false, actingBookmark: false },
      onSolutionChanged: () => {},
    })),
  ])
}}).use(i18n)
for (const name of ['code-copy', 'code-highlight', 'math-render', 'content-enhancements']) app.directive(name, {})
app.mount('#app')
