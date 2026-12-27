<script setup lang="ts">
import { computed, onBeforeUnmount, onMounted, ref, watch } from 'vue'
import { ArrowDown, ArrowUp, CornerDownLeft, Search, X } from '@lucide/vue'
import { DialogContent, DialogDescription, DialogOverlay, DialogPortal, DialogRoot, DialogTitle } from 'reka-ui'
import { useI18n } from 'vue-i18n'
import {
  closePanel,
  highlightQuery,
  openPanel,
  panelOpen,
  sanitizeHighlightMarkup,
  saveWikiJumpState,
  searchWikiPages,
  type WikiSearchItem,
  type WikiSearchResponse,
} from '@/runtime/use-wiki-search'

const { t } = useI18n()

// ---- 面板开关（模块级共享）+ 可达性 ----
// 焦点移入/Tab 圈禁/Esc 关闭/焦点恢复/滚动锁定由 reka-ui Dialog 内置处理，
// panelOpen 是模块级共享状态，直接作为 Dialog 受控 open。

// ---- 搜索状态机：idle / loading / results / empty / unavailable ----
const query = ref('')
const results = ref<WikiSearchItem[]>([])
const total = ref(0)
const status = ref<'idle' | 'loading' | 'results' | 'empty' | 'unavailable'>('idle')
const activeIndex = ref(-1)
const inputRef = ref<HTMLInputElement | null>(null)
const listRef = ref<HTMLDivElement | null>(null)

let debounceTimer: number | undefined
let abortController: AbortController | null = null
let searchGeneration = 0

// Match the server's strings.TrimSpace for Unicode whitespace (including NEL).
// Preserve the existing JavaScript trim behavior for pasted input.
function normalizeQuery(value: string) {
  return value.trim().replace(/^\p{White_Space}+|\p{White_Space}+$/gu, '')
}
const normalizedQuery = computed(() => normalizeQuery(query.value))
const hasQuery = computed(() => normalizedQuery.value.length > 0)

// JSON is untyped at runtime. Check fields used by the panel before storing an
// item: render-time exceptions are outside the asynchronous request catch.
function isRenderableItem(value: unknown): boolean {
  if (!value || typeof value !== 'object') return false
  const item = value as Partial<WikiSearchItem>
  return typeof item.namespace === 'string' &&
    typeof item.path === 'string' && item.path.length > 0 &&
    typeof item.title === 'string' &&
    typeof item.snippet === 'string' &&
    (item.heading === undefined || typeof item.heading === 'string') &&
    (item.hitType === 'title' || item.hitType === 'body') &&
    Array.isArray(item.anchors) && item.anchors.every((anchor) => typeof anchor === 'string')
}

// 按命名空间分组展示（对齐 WikiSidebar 分组），组内保持 score 降序（后端已排序）。
// 每项携带全局索引 globalIndex（面板内唯一 id / aria-activedescendant 用）。
const groupedResults = computed(() => {
  const groups: Array<{ namespace: string; items: Array<WikiSearchItem & { globalIndex: number }> }> = []
  const byNamespace = new Map<string, WikiSearchItem[]>()
  for (const item of results.value) {
    const key = item.namespace || '—'
    if (!byNamespace.has(key)) byNamespace.set(key, [])
    byNamespace.get(key)!.push(item)
  }
  let cursor = 0
  for (const [namespace, items] of byNamespace) {
    groups.push({
      namespace,
      items: items.map((item) => ({ ...item, globalIndex: cursor++ })),
    })
  }
  return groups
})

// globalIndex follows the grouped display order, not the original API order.
const displayedResults = computed(() => groupedResults.value.flatMap((group) => group.items))
const activeItem = computed(() => displayedResults.value[activeIndex.value] ?? null)
const activeId = computed(() => (activeItem.value ? `wiki-search-option-${activeIndex.value}` : undefined))

function cancelSearch() {
  searchGeneration++
  window.clearTimeout(debounceTimer)
  abortController?.abort()
  abortController = null
}

function runSearch(raw: string) {
  cancelSearch()
  const generation = searchGeneration
  const trimmed = normalizeQuery(raw)
  // A visible query change invalidates the old keyboard selection immediately,
  // including the debounce interval before a new request starts.
  results.value = []
  total.value = 0
  activeIndex.value = -1
  if (!trimmed) {
    status.value = 'idle'
    return
  }
  status.value = 'loading'
  debounceTimer = window.setTimeout(async () => {
    if (generation !== searchGeneration || !panelOpen.value) return
    const controller = new AbortController()
    abortController = controller
    // The query text alone cannot distinguish A → B → A. Abort is best-effort:
    // a stale body parse or non-AbortError must not change the current panel.
    const isCurrent = () => generation === searchGeneration && !controller.signal.aborted &&
      panelOpen.value && normalizedQuery.value === trimmed
    try {
      const resp: WikiSearchResponse = await searchWikiPages(trimmed, controller.signal)
      if (!isCurrent()) return
      // A malformed current envelope or mismatched query echo is a failed
      // search, not a stale response that can leave 'loading' indefinitely.
      if (resp.query !== trimmed || !Array.isArray(resp.items) ||
          !resp.items.every(isRenderableItem) ||
          !Number.isFinite(resp.total) || resp.total < 0 || resp.searchUnavailable) {
        status.value = 'unavailable'
        return
      }
      results.value = resp.items
      total.value = resp.total
      status.value = resp.items.length ? 'results' : 'empty'
      activeIndex.value = resp.items.length ? 0 : -1
    } catch (err) {
      if (!isCurrent() || (err as Error | null)?.name === 'AbortError') return
      status.value = 'unavailable'
    } finally {
      if (abortController === controller) abortController = null
    }
  }, 120)
}

watch(query, (value) => runSearch(value))

// ---- 键盘导航：↑↓ 循环选择 / Enter 跳转 / Esc 由 reka-ui Dialog 处理 ----
function handleInputKeydown(event: KeyboardEvent) {
  // During IME composition Enter/arrow keys belong to the input method,
  // while Vue has not yet committed the new query. Safari can report 229.
  if (event.isComposing || event.keyCode === 229 || status.value !== 'results') return
  if (event.key === 'ArrowDown') {
    event.preventDefault()
    if (displayedResults.value.length === 0) return
    activeIndex.value = (activeIndex.value + 1) % displayedResults.value.length
    scrollActiveIntoView()
  } else if (event.key === 'ArrowUp') {
    event.preventDefault()
    if (displayedResults.value.length === 0) return
    activeIndex.value = (activeIndex.value - 1 + displayedResults.value.length) % displayedResults.value.length
    scrollActiveIntoView()
  } else if (event.key === 'Enter') {
    if (activeItem.value) {
      event.preventDefault()
      jumpTo(activeItem.value)
    }
  }
}

function scrollActiveIntoView() {
  listRef.value
    ?.querySelector<HTMLElement>(`[id="${activeId.value}"]`)
    ?.scrollIntoView({ block: 'nearest' })
}

/** 跳转到目标页：缓存连续定位上下文，导航到 <path>#<firstAnchor>。 */
function jumpTo(item: WikiSearchItem) {
  const anchor = item.anchors[0] ?? ''
  if (item.anchors.length) {
    saveWikiJumpState({ query: normalizedQuery.value, anchors: item.anchors })
  }
  closePanel()
  window.location.assign(`/wiki/${encodeWikiPath(item.path)}${anchor ? `#${anchor}` : ''}`)
}

function encodeWikiPath(path: string): string {
  return path.split('/').map((segment) => encodeURIComponent(segment)).join('/')
}

// ---- 键盘呼出：wiki 模式下 / 与 Ctrl/Cmd+K（面板组件唯一绑定，避免多入口重复） ----
function handleGlobalKeydown(event: KeyboardEvent) {
  const target = event.target as HTMLElement | null
  const typing = target?.matches('input, textarea, select, [contenteditable]')
  if (event.key === 'Escape') return // 交给 reka-ui Dialog
  const meta = event.ctrlKey || event.metaKey
  if ((event.key.toLowerCase() === 'k' && meta) || event.key === '/') {
    if (typing) return // 输入中不劫持
    event.preventDefault()
    if (panelOpen.value) {
      closePanel()
    } else {
      openWithFocus()
    }
  }
}

function openWithFocus() {
  openPanel()
}

// 面板打开时把焦点交给输入框（reka-ui Dialog 已处理移入，这里补充清空选择态）。
watch(panelOpen, (open) => {
  if (!open) {
    query.value = ''
    results.value = []
    total.value = 0
    status.value = 'idle'
    activeIndex.value = -1
    cancelSearch()
  } else {
    requestAnimationFrame(() => {
      if (panelOpen.value) inputRef.value?.focus()
    })
  }
})

onMounted(() => document.addEventListener('keydown', handleGlobalKeydown))
onBeforeUnmount(() => {
  document.removeEventListener('keydown', handleGlobalKeydown)
  cancelSearch()
  // 离开 wiki 模式时关闭共享面板，避免重新进入时残留弹出。
  if (panelOpen.value) closePanel()
})

// 供模板使用
const copy = {
  placeholder: t('wikiSearch.placeholder'),
  emptyTitle: t('wikiSearch.emptyTitle'),
  emptyHint: t('wikiSearch.emptyHint'),
  loading: t('wikiSearch.loading'),
  unavailable: t('wikiSearch.unavailable'),
  titleHit: t('wikiSearch.titleHit'),
  bodyHit: t('wikiSearch.bodyHit'),
  resultCount: (count: number) => t('wikiSearch.resultCount', { count }),
  hint: t('wikiSearch.hint'),
  close: t('wikiSearch.close'),
}
const highlight = highlightQuery
const sanitizeMarkup = sanitizeHighlightMarkup
</script>

<template>
  <DialogRoot v-model:open="panelOpen">
    <DialogPortal>
      <DialogOverlay class="fixed inset-0 z-[80] bg-neutral/30 backdrop-blur-[2px]" />
      <DialogContent
        class="fixed inset-0 z-[80] flex items-center justify-center px-3 outline-none"
        @pointerdown.self="closePanel"
      >
        <DialogTitle class="sr-only">{{ t('wikiSearch.panelLabel') }}</DialogTitle>
        <DialogDescription class="sr-only">{{ t('wikiSearch.panelDescription') }}</DialogDescription>
        <div class="gf-card max-h-[85vh] w-full max-w-xl overflow-hidden bg-base-100/85 shadow-lg backdrop-blur-xl">
          <div class="flex h-12 items-center gap-2 border-b border-line px-4">
            <Search class="h-5 w-5 shrink-0 text-icon-muted" aria-hidden="true" />
            <input
              ref="inputRef"
              v-model="query"
              type="search"
              role="combobox"
              :aria-expanded="status === 'results'"
              :aria-controls="'wiki-search-listbox'"
              :aria-activedescendant="activeId"
              aria-autocomplete="list"
              autocomplete="off"
              spellcheck="false"
              class="h-12 min-w-0 flex-1 bg-transparent text-base text-base-content outline-none placeholder:text-base-content/45"
              :placeholder="copy.placeholder"
              @keydown="handleInputKeydown"
            />
            <span v-if="hasQuery" class="hidden shrink-0 items-center gap-1 rounded bg-base-200 px-1.5 py-0.5 text-[11px] font-semibold text-base-content/55 sm:inline-flex">
              <ArrowDown class="h-3 w-3" aria-hidden="true" />
              <ArrowUp class="h-3 w-3" aria-hidden="true" />
            </span>
            <button
              type="button"
              class="inline-flex h-8 w-8 shrink-0 items-center justify-center rounded-md text-icon-muted transition-colors hover:bg-base-300 hover:text-base-content"
              :aria-label="copy.close"
              @click="closePanel"
            >
              <X class="h-5 w-5" />
            </button>
          </div>

          <div class="max-h-[55vh] overflow-y-auto">
            <div v-if="status === 'loading'" class="flex items-center gap-2 px-4 py-4 text-sm text-base-content/55">
              <span class="h-3.5 w-3.5 animate-spin rounded-full border-2 border-line border-t-primary" />
              {{ copy.loading }}
            </div>

            <div v-else-if="status === 'unavailable'" class="px-4 py-6 text-center text-sm text-base-content/55">
              {{ copy.unavailable }}
            </div>

            <div v-else-if="status === 'empty'" class="px-4 py-6 text-center">
              <p class="text-sm font-medium text-base-content">{{ copy.emptyTitle }}</p>
              <p class="mt-1 text-xs text-base-content/55">{{ copy.emptyHint }}</p>
            </div>

            <div
              v-else-if="status === 'results'"
              id="wiki-search-listbox"
              ref="listRef"
              role="listbox"
              :aria-label="t('wikiSearch.resultsLabel')"
              class="py-1"
            >
              <div v-for="group in groupedResults" :key="group.namespace">
                <div class="flex items-center gap-2 px-4 pt-2.5 pb-1">
                  <span class="text-[11px] font-bold uppercase tracking-wide text-base-content/55">{{ group.namespace }}</span>
                  <span class="h-px flex-1 bg-line/70" />
                </div>
                <button
                  v-for="(item) in group.items"
                  :id="`wiki-search-option-${item.globalIndex}`"
                  :key="`${item.path}-${item.anchors.join(',')}`"
                  type="button"
                  role="option"
                  :aria-selected="item.globalIndex === activeIndex"
                  class="block w-full px-4 py-2.5 text-left transition-colors"
                  :class="item.globalIndex === activeIndex ? 'bg-info/10' : 'hover:bg-base-200/60'"
                  @mouseenter="activeIndex = item.globalIndex"
                  @click="jumpTo(item)"
                >
                  <span class="flex min-w-0 items-center gap-2">
                    <span class="min-w-0 flex-1 truncate text-sm font-semibold text-base-content" v-html="highlight(item.title, normalizedQuery)" />
                    <span
                      class="shrink-0 rounded px-1.5 py-0.5 text-[10px] font-semibold"
                      :class="item.hitType === 'title' ? 'bg-primary/10 text-primary' : 'bg-base-200 text-base-content/55'"
                    >
                      {{ item.hitType === 'title' ? copy.titleHit : copy.bodyHit }}
                    </span>
                  </span>
                  <span class="mt-0.5 block truncate text-xs text-base-content/45">{{ item.namespace }} › {{ item.path }}</span>
                  <span v-if="item.heading" class="mt-0.5 block truncate text-xs text-base-content/60">§ {{ item.heading }}</span>
                  <span class="mt-1 block text-[13px] leading-5 text-base-content/70" v-html="sanitizeMarkup(item.snippet)" />
                </button>
              </div>
            </div>

            <div v-else class="px-4 py-4 text-sm text-base-content/45">
              {{ t('wikiSearch.idleHint') }}
            </div>
          </div>

          <div class="flex items-center justify-between border-t border-line bg-base-200/40 px-4 py-2 text-[11px] text-base-content/45">
            <span v-if="status === 'results'">{{ copy.resultCount(total) }}</span>
            <span v-else>{{ copy.hint }}</span>
            <span class="inline-flex items-center gap-1">
              <CornerDownLeft class="h-3 w-3" aria-hidden="true" />
              {{ t('wikiSearch.enterToJump') }}
            </span>
          </div>
        </div>
      </DialogContent>
    </DialogPortal>
  </DialogRoot>
</template>
