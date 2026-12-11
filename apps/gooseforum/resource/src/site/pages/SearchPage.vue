<script setup lang="ts">
import UserAvatar from '@/site/components/UserAvatar.vue'
import UserNickname from '@/site/components/UserNickname.vue'
import { userDisplayName } from '@/runtime/private-notes'
import { useRouter } from 'vue-router'
import { computed, onActivated, ref, watch } from 'vue'
import { useI18n } from 'vue-i18n'
import { BookOpen, FolderOpen, Search, UsersRound } from '@lucide/vue'
import { formatNumber } from '@/runtime/format'
import EmptyState from '@/site/components/EmptyState.vue'
import PageHeader from '@/site/components/PageHeader.vue'
import TopicList from '@/site/components/TopicList.vue'
import type { LayoutPayload, SearchPageProps } from '@gooseforum/client'

const page = defineProps<{
  layout: LayoutPayload
  props: SearchPageProps
  pageUrl: string
}>()
const { t } = useI18n()
const router = useRouter()

const query = ref(page.props.query)
const scope = computed(() => page.props.scope || 'all')
const topics = computed(() => page.props.topics || [])
const users = computed(() => page.props.users || [])
const categories = computed(() => page.props.categories || [])
const courses = computed(() => page.props.courses || [])
const hasQuery = computed(() => (page.props.query || '').trim().length > 0)
const hasResults = computed(() => topics.value.length > 0 || users.value.length > 0 || categories.value.length > 0 || courses.value.length > 0)
const hasTopicResults = computed(() => topics.value.length > 0)
const hasUserResults = computed(() => users.value.length > 0)
const hasCategoryResults = computed(() => categories.value.length > 0)
const hasCourseResults = computed(() => courses.value.length > 0)
const searchUnavailable = computed(() => page.props.searchUnavailable === true)
const failedScopes = computed(() => page.props.failedScopes || [])
const hasPartialFailure = computed(() => failedScopes.value.length > 0 && !searchUnavailable.value)
// Index totals can include topics filtered out by current DB visibility on this page.
const hasTopicPagination = computed(() =>
  hasQuery.value && !searchUnavailable.value && !failedScopes.value.includes('topics') &&
  (scope.value === 'all' || scope.value === 'topics') && page.props.totalPages > 1,
)
const scopeLabelMap: Record<string, string> = {
  topics: 'scopeTopics',
  users: 'scopeUsers',
  categories: 'scopeCategories',
  courses: 'scopeCourses',
}
const scopeLabels = computed(() => failedScopes.value.map((s) => (scopeLabelMap[s] ? t(`searchPage.${scopeLabelMap[s]}`) : s)).join(', '))
const searchDescription = computed(() => {
  if (!hasQuery.value) return t('searchPage.emptyPrompt')
  if (searchUnavailable.value || hasPartialFailure.value) return page.props.query
  const count = scope.value === 'all' ? page.props.total + page.props.usersTotal + page.props.categoriesTotal + page.props.coursesTotal : scope.value === 'users' ? page.props.usersTotal : scope.value === 'categories' ? page.props.categoriesTotal : scope.value === 'courses' ? page.props.coursesTotal : page.props.total
  return `${page.props.query} · ${t('searchPage.resultCount', { count: formatNumber(count) })}`
})

function scopeCount(key: string, count: number) {
  return (scope.value === 'all' || scope.value === key) && !failedScopes.value.includes(key) ? count : undefined
}

const scopeTabs = computed(() => {
  const base = '/search'
  const scopeParam = (value: string) => (value === 'all' || !value ? '' : `&scope=${value}`)
  return [
    { key: 'all', label: t('searchPage.scopeAll'), url: `${base}?q=${encodeURIComponent(page.props.query)}`, active: scope.value === 'all', count: undefined },
    { key: 'topics', label: t('searchPage.scopeTopics'), url: `${base}?q=${encodeURIComponent(page.props.query)}${scopeParam('topics')}`, active: scope.value === 'topics', count: scopeCount('topics', page.props.total) },
    { key: 'users', label: t('searchPage.scopeUsers'), url: `${base}?q=${encodeURIComponent(page.props.query)}${scopeParam('users')}`, active: scope.value === 'users', count: scopeCount('users', page.props.usersTotal) },
    { key: 'categories', label: t('searchPage.scopeCategories'), url: `${base}?q=${encodeURIComponent(page.props.query)}${scopeParam('categories')}`, active: scope.value === 'categories', count: scopeCount('categories', page.props.categoriesTotal) },
    { key: 'courses', label: t('searchPage.scopeCourses'), url: `${base}?q=${encodeURIComponent(page.props.query)}${scopeParam('courses')}`, active: scope.value === 'courses', count: scopeCount('courses', page.props.coursesTotal) },
  ]
})

// 分页链接保留当前 scope（与后端 Pagination.NextURL 一致）
function pageURL(nextPage: number) {
  const params = new URLSearchParams()
  if (page.props.query) params.set('q', page.props.query)
  if (scope.value !== 'all') params.set('scope', scope.value)
  if (nextPage > 1) params.set('page', String(nextPage))
  const qs = params.toString()
  return qs ? `/search?${qs}` : '/search'
}

const topicResults = ref<HTMLElement>()
let returnFocus: { href: string; position: number } | undefined

function rememberTopicLink(event: MouseEvent) {
  returnFocus = undefined
  if (event.detail !== 0 || event.defaultPrevented || event.ctrlKey || event.metaKey || event.shiftKey || event.altKey) return
  const link = event.target instanceof Element ? event.target.closest('a') : null
  const href = link?.getAttribute('href')
  const position = window.history.state?.position
  if (typeof position === 'number' && link === document.activeElement && href && topics.value.some(topic => topic.url === href)) {
    returnFocus = { href, position }
  }
}

// The cached search page can also be revisited by a new navigation to the same URL.
onActivated(() => {
  const target = returnFocus
  returnFocus = undefined
  if (!target || window.history.state?.position !== target.position || document.activeElement !== document.body) return
  const link = topicResults.value?.querySelector<HTMLAnchorElement>(`a[href="${CSS.escape(target.href)}"]`)
  link?.focus({ preventScroll: true })
})

function userUrl(user: { id: number }) {
  return `/u/${user.id}`
}
function categoryUrl(cat: { slug: string; id: number }) {
  return `/c/${cat.slug}/${cat.id}`
}
function courseUrl(course: { id: number }) {
  return `/courses/${course.id}`
}

// 搜索提交走客户端路由跳转：页面 body 为空壳、内容由 Vue 客户端渲染，
// 原生 GET 提交会先卸载整页再渲染（期间白屏），故拦截 submit 复用
// router.push 的 X-Goose-Page JSON 拉取路径（顶部 loading bar，旧页保持）。
// action/method 保留作无 JS 环境的原生回退。
let retryingCurrentSearch = false

async function submitSearch(event: SubmitEvent) {
  event.preventDefault()
  const form = event.currentTarget as HTMLFormElement
  const rawQuery = new FormData(form).get('q')
  const q = typeof rawQuery === 'string' ? rawQuery.trim() : ''
  const params = new URLSearchParams()
  if (q) params.set('q', q)
  if (scope.value !== 'all') params.set('scope', scope.value)
  const qs = params.toString()
  const retry = hasQuery.value && q === page.props.query && page.props.pagination.page === 1 &&
    (searchUnavailable.value || hasPartialFailure.value)
  if (retry && retryingCurrentSearch) return
  if (retry) retryingCurrentSearch = true
  try {
    // A failed first page needs a fresh request, even when the form still points to this URL.
    const { path, query: currentQuery, hash } = router.currentRoute.value
    const failure = retry
      ? await router.replace({ path, query: currentQuery, hash, force: true })
      : await router.push(qs ? `/search?${qs}` : '/search')
    // Keep the cached results page's input in sync when Back reactivates it.
    if (!failure) query.value = page.props.query
  } catch {
    form.submit()
  } finally {
    if (retry) retryingCurrentSearch = false
  }
}

watch(
  () => page.props.query,
  () => {
    query.value = page.props.query
  },
)
</script>

<template>
  <main class="min-w-0 pb-8">
    <PageHeader :title="t('searchPage.title')" :description="searchDescription" compact>
      <template #badge>
        <span class="gf-badge gf-badge-muted h-5 text-[11px] uppercase">{{ t('searchPage.label') }}</span>
      </template>
      <template #actions>
        <form action="/search" method="GET" class="w-full sm:w-80 lg:w-96" @submit="submitSearch">
          <input v-if="scope !== 'all'" type="hidden" name="scope" :value="scope" />
          <label class="flex h-10 items-center gap-2 rounded-field border border-line bg-base-100 px-3 text-sm text-base-content/55 transition focus-within:border-primary focus-within:ring-4 focus-within:ring-primary/20">
            <Search class="h-4 w-4 shrink-0" />
            <input v-model="query" name="q" class="min-w-0 flex-1 bg-transparent text-base-content outline-none placeholder:text-base-content/55" :placeholder="t('searchPage.inputPlaceholder')" />
            <button type="submit" class="gf-button gf-button-sm gf-button-neutral shrink-0">{{ t('common.search') }}</button>
          </label>
        </form>
        </template>
      </PageHeader>

      <!-- 搜索范围分段：与首页/分类页 gf-tab 体系一致（实心激活胶囊 + 结果计数）。
           移动端 4 列等宽均分（带左右留白不贴边），桌面端内容自适应靠左 -->
      <div
        v-if="hasQuery && !searchUnavailable"
        class="gf-home-topic-tabs mb-3 grid grid-cols-4 gap-1.5 px-3 sm:flex sm:gap-2 sm:px-0"
        role="group"
        :aria-label="t('searchPage.scopeAll')"
      >
        <a
          v-for="tab in scopeTabs"
          :key="tab.key"
          :href="tab.url"
          class="gf-tab justify-center sm:justify-start"
          :class="tab.active ? 'gf-tab-active' : 'gf-tab-idle'"
          :aria-pressed="tab.active"
        >
          {{ tab.label }}
          <span
            v-if="tab.count !== undefined"
            class="ml-1 text-[11px] font-semibold tabular-nums"
            :class="tab.active ? 'text-neutral-content/70' : 'text-base-content/40'"
          >{{ formatNumber(tab.count) }}</span>
        </a>
      </div>

      <div v-if="hasPartialFailure" class="mb-3 rounded-field border border-warning/30 bg-warning/5 px-4 py-3 text-sm text-base-content/70">
        <p class="font-medium text-base-content/80">{{ t('searchPage.partialFailureTitle') }}</p>
        <p>{{ t('searchPage.partialFailureDescription', { scopes: scopeLabels }) }}</p>
      </div>

      <section id="search-results" tabindex="-1" :aria-label="searchDescription" class="gf-card overflow-hidden">
        <template v-if="hasResults || hasTopicPagination">
          <div v-if="hasUserResults && (scope === 'all' || scope === 'users')" class="border-b border-line">
            <h2 class="flex items-center gap-2 px-4 pt-3 text-sm font-semibold text-base-content/70">
              <UsersRound class="h-4 w-4" />
              {{ t('searchPage.usersSection') }}
              <span class="text-xs font-normal text-base-content/45">{{ t('searchPage.usersCount', { count: formatNumber(page.props.usersTotal) }) }}</span>
            </h2>
            <ul class="divide-y divide-line">
              <li v-for="user in users" :key="user.id">
                <a :href="userUrl(user)" class="flex items-center gap-3 px-4 py-3 transition hover:bg-base-200/60">
                  <UserAvatar :frame="user.decoration?.avatarFrame" :src="user.avatarUrl" :alt="user.username" class="h-10 w-10 shrink-0 rounded-full bg-base-300 object-cover" />
                  <div class="min-w-0">
                    <p class="truncate text-sm font-medium text-base-content"><UserNickname :style-definition="user.decoration?.nicknameStyle">{{ userDisplayName(user.id, user.username, user.nickname) }}</UserNickname></p>
                    <p class="truncate text-xs text-base-content/55">@{{ user.username }}</p>
                    <p v-if="user.bio" class="mt-0.5 truncate text-xs text-base-content/45">{{ user.bio }}</p>
                  </div>
                </a>
              </li>
            </ul>
          </div>

          <div v-if="(hasTopicResults || hasTopicPagination) && (scope === 'all' || scope === 'topics')" ref="topicResults" class="border-b border-line" @click="rememberTopicLink">
            <h2 v-if="scope === 'all'" class="flex items-center gap-2 px-4 pt-3 text-sm font-semibold text-base-content/70">
              {{ t('searchPage.topicsSection') }}
              <span class="text-xs font-normal text-base-content/45">{{ t('searchPage.topicsCount', { count: formatNumber(page.props.total) }) }}</span>
            </h2>
            <TopicList v-if="hasTopicResults" :topics="topics" />
            <EmptyState
              v-else
              :icon="Search"
              :title="t('searchPage.topicPageEmptyTitle')"
              :description="t('searchPage.topicPageEmptyDescription')"
            />
            <footer v-if="hasTopicPagination" class="flex flex-col gap-3 border-t border-line bg-base-200/50 px-4 py-3 sm:flex-row sm:items-center sm:justify-between">
              <div class="text-sm text-base-content/55">
                {{ t('common.page', { page: page.props.pagination.page, total: page.props.totalPages }) }}
              </div>
              <div class="flex items-center gap-2">
                <a
                  v-if="page.props.pagination.page > 1"
                  :href="pageURL(page.props.pagination.page - 1)"
                  class="gf-button gf-button-sm gf-button-secondary"
                >
                  {{ t('common.previousPage') }}
                </a>
                <a
                  v-if="page.props.pagination.hasNext"
                  :href="page.props.pagination.nextUrl"
                  class="gf-button gf-button-sm gf-button-secondary"
                  rel="next"
                >
                  {{ t('common.nextPage') }}
                </a>
              </div>
            </footer>
          </div>

          <div v-if="hasCategoryResults && (scope === 'all' || scope === 'categories')" class="border-b border-line">
            <h2 class="flex items-center gap-2 px-4 pt-3 text-sm font-semibold text-base-content/70">
              <FolderOpen class="h-4 w-4" />
              {{ t('searchPage.categoriesSection') }}
              <span class="text-xs font-normal text-base-content/45">{{ t('searchPage.categoriesCount', { count: formatNumber(page.props.categoriesTotal) }) }}</span>
            </h2>
            <div class="grid grid-cols-2 gap-2 p-3 sm:grid-cols-3">
              <a
                v-for="cat in categories"
                :key="cat.id"
                :href="categoryUrl(cat)"
                class="flex min-w-0 items-center gap-2.5 rounded-field border border-line bg-base-100 p-3 transition hover:border-primary/40 hover:bg-base-200/60"
              >
                <span class="flex h-9 w-9 shrink-0 items-center justify-center rounded-field text-lg" :style="{ backgroundColor: cat.color || undefined }">{{ cat.icon || '#' }}</span>
                <div class="min-w-0">
                  <p class="truncate text-sm font-semibold text-base-content">{{ cat.name }}</p>
                  <p v-if="cat.desc" class="mt-0.5 truncate text-xs text-base-content/55">{{ cat.desc }}</p>
                </div>
              </a>
            </div>
          </div>

          <div v-if="hasCourseResults && (scope === 'all' || scope === 'courses')" class="border-b border-line">
            <h2 class="flex items-center gap-2 px-4 pt-3 text-sm font-semibold text-base-content/70">
              <BookOpen class="h-4 w-4" />
              {{ t('searchPage.coursesSection') }}
              <span class="text-xs font-normal text-base-content/45">{{ t('searchPage.coursesCount', { count: formatNumber(page.props.coursesTotal) }) }}</span>
            </h2>
            <div class="grid gap-2 p-3 sm:grid-cols-2">
              <a
                v-for="course in courses"
                :key="course.id"
                :href="courseUrl(course)"
                class="flex min-w-0 items-start gap-2.5 rounded-field border border-line bg-base-100 p-3 transition hover:border-primary/40 hover:bg-base-200/60"
              >
                <span class="flex h-9 w-9 shrink-0 items-center justify-center rounded-field bg-primary/10 text-lg text-primary">
                  <BookOpen class="h-4 w-4" />
                </span>
                <div class="min-w-0">
                  <p class="truncate text-sm font-semibold text-base-content">{{ course.name }}</p>
                  <p class="mt-0.5 truncate text-xs text-base-content/55">{{ course.primaryCode }} · {{ course.department }}</p>
                  <p class="mt-0.5 truncate text-xs text-base-content/45">
                    {{ course.teacherName || t('coursesPage.noTeacher') }}
                  </p>
                </div>
              </a>
            </div>
          </div>
        </template>

        <EmptyState v-else-if="searchUnavailable" :icon="Search" :title="t('searchPage.unavailableTitle')" :description="t('searchPage.unavailableDescription')" />

        <EmptyState
          v-else-if="hasQuery"
          :icon="UsersRound"
          :title="t('searchPage.noResultsForQuery', { query: page.props.query })"
          :description="t('searchPage.noResultsDescription')"
        />

        <EmptyState v-else :icon="Search" :title="t('searchPage.startTitle')" :description="t('searchPage.startDescription')" />
      </section>
    </main>
</template>
