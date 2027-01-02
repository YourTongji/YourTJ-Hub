<script setup lang="ts">
import { computed, nextTick, ref, watch } from 'vue'
import { useI18n } from 'vue-i18n'
import { ChevronRight, Star } from '@lucide/vue'
import type { AcademyCourse, AcademyOption, AcademyQuery, AcademyReviewQuery, AcademyStats } from '@gooseforum/client'
import { listAcademyCourses, listAcademyReviews, type ReviewPage } from '@/runtime/api'

const props = defineProps<{ keyword?: string; cardId?: number }>()
const { t } = useI18n()
const params = new URLSearchParams(window.location.search)
const linkedId = props.cardId ? undefined : Number(params.get('academyId')) || undefined
const history = ref(Boolean(props.cardId || linkedId))
const audience = ref<AcademyQuery['audience']>(params.get('audience') === 'graduate' ? 'graduate' : 'undergraduate')
const level = computed(() => props.cardId ? results.value[0]?.audience : audience.value)
const results = ref<AcademyCourse[]>([])
const count = ref(0)
const selected = ref<AcademyCourse>()
const loading = ref(false)
const error = ref('')
const reviewError = ref('')
const pendingReviews = ref(false)
const filter = ref<AcademyReviewQuery>()
const reviews = ref<ReviewPage>()
const heading = ref('')
const reviewPanel = ref<HTMLElement>()
let request = 0
let reviewRequest = 0
let version = 0
let page = 0
const more = computed(() => results.value.length < count.value)
const mean = (stats: AcademyStats) => stats.ratings ? (stats.sum / stats.ratings).toFixed(1) : t('coursesPage.noRating')
const names = (option: AcademyOption) => option.members.map((m) => m.name).join(' · ') || t('academy.unknown')

function clearReviews() {
  reviewRequest++
  reviews.value = undefined
  filter.value = undefined
  pendingReviews.value = false
  reviewError.value = ''
}

async function load(next = false, id?: number) {
  const token = ++request
  loading.value = true
  error.value = ''
  if (!next) {
    selected.value = undefined
    clearReviews()
    if (!id) {
      page = version = count.value = 0
      results.value = []
    }
  }
  try {
    const response = await listAcademyCourses({
      keyword: id || linkedId ? undefined : props.keyword, audience: props.cardId ? undefined : audience.value,
      cardId: id ? undefined : props.cardId, courseId: id ?? linkedId, history: history.value,
      version: next ? version : undefined, page: next ? page + 1 : 1,
    })
    if (token !== request) return
    if (id) {
      selected.value = response.items[0]
      if (!selected.value) error.value = t('academy.none')
    } else {
      results.value = next ? [...results.value, ...response.items] : response.items
      count.value = response.total
      page++
      version = response.version
      if (props.cardId || linkedId) selected.value = response.items[0]
    }
  } catch (e) {
    if (token === request) error.value = e instanceof Error ? e.message : t('common.loadFailed')
  } finally {
    if (token === request) loading.value = false
  }
}

function toggle(id: number) {
  if (selected.value?.id !== id) return load(false, id)
  selected.value = undefined
  clearReviews()
}

async function show(q: AcademyReviewQuery, label: string, cursor?: string) {
  const token = ++reviewRequest
  filter.value = q
  heading.value = label
  if (!cursor) {
    reviews.value = undefined
    void nextTick(() => {
      if (token === reviewRequest) reviewPanel.value?.scrollIntoView?.({ block: 'nearest' })
    })
  }
  reviewError.value = ''
  pendingReviews.value = true
  try {
    const response = await listAcademyReviews({ ...q, cursor, size: 10 })
    if (token !== reviewRequest) return
    const previous = cursor ? (reviews.value?.list ?? []) : []
    reviews.value = { ...response, list: [...previous, ...response.list] }
  } catch {
    if (token === reviewRequest) reviewError.value = t('common.loadFailed')
  } finally {
    if (token === reviewRequest) pendingReviews.value = false
  }
}

function instructor(courseId: number, option: AcademyOption) {
  if (option.scope === 'teacher') {
    return show({ courseId, scope: 'teacher', teacherId: option.members[0]!.id }, names(option))
  }
  const section = option.classes[0]
  if (section && option.scope === 'team') {
    return show({ courseId, scope: 'team', batchId: section.batchId, sectionId: section.sectionId }, names(option))
  }
}

watch([() => props.keyword, () => props.cardId, history, audience], () => void load(), { immediate: true })
</script>

<template>
  <section class="overflow-hidden" :aria-label="t('academy.compare')" :aria-busy="loading">
    <div class="flex flex-wrap items-center justify-between gap-3 border-b border-line px-4 py-3 text-sm">
      <label class="inline-flex items-center gap-2">
        <input v-model="history" type="checkbox" class="size-4 accent-primary" />
        {{ t('academy.history') }}
      </label>
      <select :value="level" :disabled="Boolean(cardId || linkedId)" @change="audience = ($event.target as HTMLSelectElement).value as AcademyQuery['audience']" class="h-9 max-w-[50%] rounded-md border border-line bg-base-100 px-2 text-sm" :aria-label="t('academy.audience')">
        <option value="undergraduate">{{ t('academy.undergrad') }}</option>
        <option value="graduate">{{ t('academy.grad') }}</option>
      </select>
    </div>
    <div v-if="error" role="alert" class="p-4 text-sm">
      {{ error }} <button type="button" class="text-primary" @click="load()">{{ t('academy.reload') }}</button>
    </div>
    <div v-else-if="!loading && !results.length" class="p-6 text-sm text-base-content/65">{{ t('academy.none') }}</div>
    <article v-for="item in results" :key="item.id" class="border-b border-line/70 last:border-0">
      <button type="button" class="flex w-full items-center gap-3 p-4 text-left hover:bg-base-200/50"
        :aria-expanded="selected?.id === item.id" @click="toggle(item.id)">
        <span class="min-w-0 flex-1">
          <span class="font-semibold">{{ item.title }}</span>
          <span class="ml-2 text-xs text-base-content/65" v-if="item.creditX10 != null">{{ t('academy.credits', { n: item.creditX10 / 10 }) }}</span>
          <span class="mt-1 block text-xs text-base-content/65">
            {{ t('academy.teachers', { n: item.options.filter(o => o.scope === 'teacher' && !o.historical).length }) }}
            · {{ t('academy.reviews', { n: item.stats.reviews }) }}
          </span>
          <span v-if="keyword" class="mt-1 block truncate text-sm text-primary">{{ item.options.slice(0, 4).map(names).join(' / ') }}</span>
        </span>
        <ChevronRight aria-hidden="true" class="size-4 transition-transform" :class="{ 'rotate-90': selected?.id === item.id }" />
      </button>
      <div v-if="selected && selected.id === item.id" class="space-y-3 bg-base-200/40 p-3 sm:p-5">
        <div class="flex flex-wrap gap-1 text-sm">
          <button type="button" class="gf-button gf-button-sm" :aria-pressed="filter?.scope === 'all'" :class="filter?.scope === 'all' ? 'gf-button-primary' : 'gf-button-ghost'" @click="show({ courseId: item.id, scope: 'all' }, t('academy.all'))">{{ t('academy.all') }}</button>
          <button type="button" class="gf-button gf-button-sm" :aria-pressed="filter?.scope === 'course'" :class="filter?.scope === 'course' ? 'gf-button-primary' : 'gf-button-ghost'" @click="show({ courseId: item.id, scope: 'course' }, t('academy.course'))">{{ t('academy.course') }}</button>
          <button type="button" class="gf-button gf-button-sm" :aria-pressed="filter?.scope === 'reference'" :class="filter?.scope === 'reference' ? 'gf-button-primary' : 'gf-button-ghost'" @click="show({ courseId: item.id, scope: 'reference' }, t('academy.reference'))">{{ t('academy.reference') }}</button>
        </div>
        <div v-for="option in selected.options" :key="option.scope + ':' + option.members.map(x => x.id).join(',')" class="rounded-lg border border-line bg-base-100 p-3">
          <div class="flex flex-wrap items-center justify-between gap-2">
            <button type="button" class="text-left font-semibold hover:text-primary" :disabled="option.scope === 'unknown'" @click="instructor(item.id, option)">
              {{ names(option) }}
              <span v-if="option.historical" class="gf-badge gf-badge-muted">{{ t('academy.past') }}</span>
              <span v-if="option.scope === 'team'" class="gf-badge gf-badge-muted">{{ t('academy.team') }}</span>
            </button>
            <span class="inline-flex items-center gap-1 text-sm tabular-nums">
              <Star v-if="option.stats.ratings" class="size-4 fill-warning text-warning" /> {{ mean(option.stats) }}
              <span class="text-xs text-base-content/65">{{ t('academy.score', { n: option.stats.ratings }) }}</span>
              <span class="text-xs text-base-content/65" v-if="option.stats.ratings > 0 && option.stats.ratings < 3">{{ t('academy.small') }}</span>
            </span>
          </div>
          <div class="mt-2 flex flex-wrap gap-3 text-sm">
            <details v-if="option.classes.length" class="min-w-0 grow">
              <summary class="cursor-pointer">{{ t('academy.classes', { n: option.classCount }) }}</summary>
              <div v-for="cl in option.classes" :key="cl.sectionId" class="mt-2 border-t border-line/60 py-2 text-xs leading-6">
                <p>{{ [...new Set([cl.term, cl.code, cl.newCode, cl.classCode, cl.displayCode, cl.campus, cl.faculty, cl.assessment, cl.language].filter(Boolean))].join(' · ') }}</p>
                <p class="whitespace-pre-line">{{ cl.schedule }}</p>
                <button type="button" class="mr-3 text-primary" @click="show({ courseId: item.id, scope: 'section', sectionId: cl.sectionId }, cl.classCode || cl.displayCode || cl.newCode || cl.code || t('academy.section'))">{{ t('academy.section') }}</button>
                <a v-if="cl.cardId && cl.offeringId" class="text-primary" :href="`/courses/${cl.cardId}?offeringId=${cl.offeringId}`">{{ t('academy.open') }} →</a>
              </div>
            </details>
            <button type="button" class="self-start text-primary" v-if="option.scope !== 'unknown'" @click="instructor(item.id, option)">{{ t('academy.reviews', { n: option.stats.reviews }) }}</button>
          </div>
        </div>
        <div v-if="selected.related.length" class="flex flex-wrap gap-3 text-sm">
          {{ t('academy.related') }}
          <a v-for="other in selected.related" :key="other.id" class="text-primary" :href="'/courses?keyword=' + encodeURIComponent(other.title) + '&amp;audience=' + other.audience + '&amp;history=true&amp;academyId=' + other.id">{{ other.title }}</a>
        </div>
        <section v-if="filter" ref="reviewPanel" class="scroll-mt-24 space-y-3 rounded-lg bg-base-100 p-4" aria-live="polite">
          <h3 class="font-semibold">{{ heading }} · {{ t('academy.reviews', { n: reviews?.total ?? 0 }) }}</h3>
          <p v-if="filter.scope === 'reference'" class="text-sm text-base-content/65">{{ t('academy.referenceNote') }}</p>
          <div v-for="r in reviews?.list" :key="r.id" class="border-t border-line pt-2">
            <span class="text-xs text-base-content/65">{{ r.author.kind === 'member' ? r.author.label : t(r.author.kind === 'legacy' ? 'courseDetailPage.authorLegacy' : 'courseDetailPage.authorAnonymous') }} · {{ r.createdAt.slice(0, 10) }} <span v-if="r.rating"> · ★ {{ r.rating }}</span></span>
            <div v-if="r.contentHtml" class="gf-prose gf-prose-post mt-2 text-sm" v-content-enhancements v-html="r.contentHtml" />
            <p v-else class="mt-2 whitespace-pre-wrap break-words text-sm leading-relaxed">{{ r.content }}</p>
          </div>
          <p v-if="reviewError" role="alert">{{ reviewError }}</p>
          <button type="button" class="text-primary" v-if="reviewError" @click="show(filter, heading, reviews?.nextCursor ?? undefined)">{{ t('academy.reload') }}</button>
          <button type="button" class="text-primary" v-else-if="reviews?.nextCursor" :disabled="pendingReviews" @click="show(filter, heading, reviews.nextCursor)">{{ t('academy.more') }}</button>
          <span v-if="pendingReviews" role="status" :aria-label="t('common.loading')" class="inline-block size-4 animate-spin rounded-full border-2 border-primary border-t-transparent" />
        </section>
      </div>
    </article>
    <div v-if="loading" class="flex justify-center p-6"><span role="status" :aria-label="t('common.loading')" class="inline-block size-5 animate-spin rounded-full border-2 border-primary border-t-transparent" /></div>
    <button v-else-if="more && !error" type="button" class="w-full p-4 text-sm text-primary" @click="load(true)">{{ t('academy.more') }}</button>
  </section>
</template>
