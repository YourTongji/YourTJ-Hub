<script setup lang="ts">
import SiteChromeItemActions from './SiteChromeItemActions.vue'
import AdminSelect from '@/admin/components/AdminSelect.vue'
import { computed, onMounted, reactive, ref, shallowRef } from 'vue'
import { useI18n } from 'vue-i18n'
import Draggable from 'vuedraggable'
import { useEventListener, useResizeObserver } from '@vueuse/core'
import {
  Bell,
  BookOpen,
  CalendarRange,
  Eye,
  EyeOff,
  GraduationCap,
  FileText,
  Flame,
  Heart,
  Inbox,
  Languages,
  LayoutGrid,
  Library,
  Link as LinkIcon,
  List,
  MessageCircle,
  Moon,
  Pencil,
  PenSquare,
  Plus,
  Save,
  Scale,
  Search,
  TrendingUp,
  Upload,
} from '@lucide/vue'
import { BasicPage } from '@/admin/components/global-layout'
import { Button } from '@/admin/components/ui/button'
import { Input } from '@/admin/components/ui/input'
import { Switch } from '@/admin/components/ui/switch'
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from '@/admin/components/ui/dialog'
import { getSiteChrome, saveSiteChrome, uploadAdminImage } from '@/admin/runtime/api'
import { adminText } from '@/admin/runtime/i18n-text'
import { adminToast } from '@/admin/runtime/toast'
import type { AdminPayload, ManageHomeProps, SiteChromeConfig, SiteChromeGroup, SiteChromeItem } from '@/admin/types'
import { safeUrl } from '@/runtime/safe-url'
import { createUuidV4 } from '@/runtime/uuid'

const props = defineProps<{
  payload: AdminPayload<ManageHomeProps>
}>()

const { t } = useI18n()

type GroupKey = 'header' | 'mainMenu' | 'resources'
type ItemDialogState = { group: GroupKey, index: number | null } | { group: 'sidebarGroup', groupIndex: number, index: number | null }
type FooterDialogState = { kind: 'link', index: number | null } | { kind: 'primary', index: number | null }

const loading = ref(false)
const loaded = ref(false)
const saving = ref(false)
const error = ref('')
const config = ref<SiteChromeConfig>({ header: [], mainMenu: [], resources: [], sidebarGroups: [] })
const dialog = ref<ItemDialogState | null>(null)
const groupDialog = ref<{ index: number | null } | null>(null)
const brandDialogOpen = ref(false)
const footerManageOpen = ref(false)
const footerDialog = ref<FooterDialogState | null>(null)
const form = reactive<SiteChromeItem>(emptyItem())
const groupForm = reactive<SiteChromeGroup>(emptyGroup())
const footerLinkForm = reactive({ name: '', url: '' })
const footerPrimaryForm = reactive({ content: '' })
const brandForm = reactive({ brandType: 'default', brandText: '', brandImage: '' })
// 主体预览交互态：tabs 与视图切换在预览区内可点击切换（装饰预览，不改变配置）。
const previewTab = ref<'latest' | 'hot' | 'popular'>('latest')
const previewFeedMode = ref<'table' | 'card'>('table')
const previewTabs = [
  { key: 'latest' as const, labelKey: 'topicList.tabs.latest' },
  { key: 'hot' as const, labelKey: 'topicList.tabs.hot' },
  { key: 'popular' as const, labelKey: 'topicList.tabs.popular' },
]

// 固定侧栏主列表：与前台 AppShell 侧栏分区（sidebarSections）顺序对齐的无编辑项提示
//（浏览无标题平铺 → 功能 → 个人；私信/通知已上移 navbar，不进侧栏）。
// 自定义主菜单项（config.mainMenu）渲染在个人项之后——对应 AppShell
// personalItems（drafts + 服务端 main 项）→ adminItems 的顺序。
const fixedMainItems = [
  { key: 'topics', labelKey: 'shell.nav.topics', icon: MessageCircle, active: true },
  { key: 'hot', labelKey: 'shell.nav.hot', icon: Flame },
  { key: 'popular', labelKey: 'shell.nav.popular', icon: TrendingUp },
  { key: 'courses', labelKey: 'shell.nav.courses', icon: BookOpen },
  { key: 'schedule', labelKey: 'shell.nav.schedule', icon: CalendarRange },
  { key: 'wiki', labelKey: 'shell.nav.wiki', icon: Library },
  { key: 'drafts', labelKey: 'shell.nav.drafts', icon: FileText },
]

// 管理项固定预览：紧随自定义主菜单项之后，与 AppShell adminItems 对应
//（moderation 依权限可见；courseReviews/courseManage 需 CourseManager 权限）。
const fixedAdminItems = [
  { key: 'moderation', labelKey: 'shell.nav.moderation', icon: Scale },
  { key: 'courseReviews', labelKey: 'shell.nav.courseReviews', icon: GraduationCap },
  { key: 'courseManage', labelKey: 'shell.nav.courseManage', icon: BookOpen },
]
const fixedResourceItems = [
  { key: 'links', labelKey: 'shell.nav.links', icon: LinkIcon },
  { key: 'sponsors', labelKey: 'shell.nav.sponsors', icon: Heart },
]
const categories = computed(() => props.payload.layout.sidebar.categories || [])
const brandType = computed(() => config.value.brandType || props.payload.layout.site.brandType || 'default')
const brandText = computed(() => config.value.brandText || props.payload.layout.site.brandText || props.payload.layout.site.name || 'YourTJHub')
const brandImage = computed(() => config.value.brandImage || props.payload.layout.site.brandImage || props.payload.layout.site.logo || '')
// Keep ordinary vertical swipes available while editing a long menu on touch screens.
const dragOptions = { delay: 200, delayOnTouchOnly: true, touchStartThreshold: 4 }
const dialogClass = 'site-layout-dialog transition-none w-[calc(100%-2rem)] max-h-[calc(100dvh-2rem)] grid-cols-1 overflow-y-auto overscroll-contain pointer-coarse:[&_[data-slot=dialog-footer]_button]:min-h-11'

// WKWebView can shrink *after* the browser has scrolled to the focused field.
// Move only the open dialog. Ordinary scrolling to its actions stays independent.
const editingDialog = shallowRef<HTMLElement | null>(null)
function revealEditorField() {
  const field = document.activeElement
  const dialog = editingDialog.value
  if (!dialog || !(field instanceof HTMLInputElement) || !dialog.contains(field)) return
  const bounds = dialog.getBoundingClientRect()
  const rect = field.getBoundingClientRect()
  if (rect.top < bounds.top || rect.bottom > bounds.bottom) {
    dialog.scrollTop += (rect.top + rect.bottom - bounds.top - bounds.bottom) / 2
  }
}
useEventListener('focusin', ({ target }) => {
  editingDialog.value = target instanceof HTMLInputElement ? target.closest<HTMLElement>('.site-layout-dialog') : null
  revealEditorField()
})
useResizeObserver(editingDialog, revealEditorField)

const addButtonClass = 'max-w-full whitespace-normal pointer-coarse:min-h-11 rounded-md border border-dashed border-border/70 bg-muted/40 font-medium text-muted-foreground transition hover:scale-[1.01] hover:border-[var(--gf-color-primary)]/40 hover:bg-[var(--gf-color-primary)]/10 hover:text-[var(--gf-color-primary)] active:scale-[0.99]'

function normalizeFooterInfo(footerInfo: SiteChromeConfig['footerInfo'] = { primary: [], list: [] }) {
  const normalized = footerInfo && typeof footerInfo === 'object'
    ? footerInfo
    : { primary: [], list: [] }
  return {
    primary: Array.isArray(normalized.primary) ? normalized.primary.map(item => ({ content: item?.content || '' })) : [],
    list: Array.isArray(normalized.list) ? normalized.list.map(item => ({ name: item?.name || '', url: item?.url || '' })) : [],
  }
}

function emptyItem(): SiteChromeItem {
  return {
    id: createUuidV4(),
    enabled: true,
    type: 'link',
    label: '',
    i18nLabel: '',
    url: '',
  }
}

function emptyGroup(): SiteChromeGroup {
  return {
    id: createUuidV4(),
    title: adminText('k00e4'),
    i18nLabel: '',
    items: [],
  }
}

function normalizeItem(item: Partial<SiteChromeItem> = {}): SiteChromeItem {
  return {
    ...emptyItem(),
    ...item,
    id: item.id || createUuidV4(),
    enabled: item.enabled !== false,
    type: ['link', 'text'].includes(item.type || '') ? item.type || 'link' : 'link',
    label: item.label || '',
    i18nLabel: item.i18nLabel || '',
    url: item.url || '',
  }
}

function normalizeGroup(group: Partial<SiteChromeGroup> = {}): SiteChromeGroup {
  return {
    ...emptyGroup(),
    ...group,
    id: group.id || createUuidV4(),
    title: group.title || adminText('k00e4'),
    i18nLabel: group.i18nLabel || '',
    items: Array.isArray(group.items) ? group.items.map(normalizeItem) : [],
  }
}

function normalize(value: Partial<SiteChromeConfig> = {}): SiteChromeConfig {
  return {
    header: normalizeHeaderItems(value.header),
    mainMenu: Array.isArray(value.mainMenu) ? value.mainMenu.map(normalizeItem) : [],
    resources: Array.isArray(value.resources) ? value.resources.map(normalizeItem) : [],
    sidebarGroups: Array.isArray(value.sidebarGroups) ? value.sidebarGroups.map(normalizeGroup) : [],
    footerInfo: normalizeFooterInfo(value.footerInfo),
    brandType: ['default', 'text', 'image'].includes(value.brandType || '') ? value.brandType || 'default' : 'default',
    brandText: value.brandText || '',
    brandImage: value.brandImage || '',
  }
}

function defaultHeaderItems(): SiteChromeItem[] {
  return [
    normalizeItem({ id: 'sponsors', enabled: true, type: 'link', label: 'Sponsors', i18nLabel: 'shell.nav.sponsors', url: '/sponsors' }),
    normalizeItem({ id: 'links', enabled: true, type: 'link', label: 'Links', i18nLabel: 'shell.nav.links', url: '/links' }),
  ]
}

function normalizeHeaderItems(items: SiteChromeConfig['header'] | undefined): SiteChromeItem[] {
  const normalized = Array.isArray(items) ? items.map(normalizeItem) : []
  const existing = new Set(normalized.map(item => item.id))
  return [
    ...defaultHeaderItems().filter(item => !existing.has(item.id)),
    ...normalized,
  ]
}

function displayChromeLabel(item: SiteChromeItem) {
  return item.i18nLabel ? t(item.i18nLabel) : item.label || adminText('k00dd')
}

function isSystemHeaderItem(item: SiteChromeItem) {
  return ['sponsors', 'links'].includes(item.id)
}

async function load() {
  loading.value = true
  error.value = ''
  try {
    const chrome = await getSiteChrome()
    config.value = normalize(chrome)
  } catch (err) {
    error.value = err instanceof Error ? err.message : adminText('k00db')
  } finally {
    loaded.value = true
    loading.value = false
  }
}

async function persist() {
  saving.value = true
  try {
    config.value = normalize(config.value)
    await saveSiteChrome(config.value)
    adminToast.success(adminText('k000e'))
  } catch (err) {
    adminToast.error(err, adminText('k000f'))
  } finally {
    saving.value = false
  }
}

function openItem(group: GroupKey, index: number | null) {
  dialog.value = { group, index }
  Object.assign(form, index === null ? emptyItem() : normalizeItem(config.value[group][index]))
}

function openSidebarGroupItem(groupIndex: number, index: number | null) {
  dialog.value = { group: 'sidebarGroup', groupIndex, index }
  const list = config.value.sidebarGroups[groupIndex]?.items || []
  Object.assign(form, index === null ? emptyItem() : normalizeItem(list[index]))
}

function saveItem() {
  if (!dialog.value) return
  if (form.url.trim() !== '' && !safeUrl(form.url, 'site-link')) {
    adminToast.warning(adminText('k00up'))
    return
  }
  const item = normalizeItem(form)
  const list = dialog.value.group === 'sidebarGroup'
    ? config.value.sidebarGroups[dialog.value.groupIndex].items
    : config.value[dialog.value.group]
  if (dialog.value.index === null) list.push(item)
  else list[dialog.value.index] = item
  dialog.value = null
}

function removeItem(group: GroupKey, index: number) {
  if (group === 'header' && isSystemHeaderItem(config.value.header[index])) {
    config.value.header[index].enabled = false
    return
  }
  config.value[group].splice(index, 1)
}

function toggleHeaderItemVisibility(index: number) {
  const item = config.value.header[index]
  if (!item) return
  item.enabled = !item.enabled
}

function removeSidebarGroupItem(groupIndex: number, index: number) {
  config.value.sidebarGroups[groupIndex]?.items.splice(index, 1)
}

function openGroup(index: number | null) {
  groupDialog.value = { index }
  Object.assign(groupForm, index === null ? emptyGroup() : normalizeGroup(config.value.sidebarGroups[index]))
}

function saveGroup() {
  if (!groupDialog.value) return
  const group = normalizeGroup(groupForm)
  if (groupDialog.value.index === null) config.value.sidebarGroups.push(group)
  else config.value.sidebarGroups[groupDialog.value.index] = group
  groupDialog.value = null
}

function removeGroup(index: number) {
  config.value.sidebarGroups.splice(index, 1)
}

function openBrandDialog() {
  Object.assign(brandForm, {
    brandType: config.value.brandType || 'default',
    brandText: config.value.brandText || '',
    brandImage: config.value.brandImage || '',
  })
  brandDialogOpen.value = true
}

function saveBrandDialog() {
  if (brandForm.brandImage.trim() !== '' && !safeUrl(brandForm.brandImage, 'image')) {
    adminToast.warning(adminText('k00up'))
    return
  }
  config.value.brandType = ['default', 'text', 'image'].includes(brandForm.brandType) ? brandForm.brandType : 'default'
  config.value.brandText = brandForm.brandText.trim()
  config.value.brandImage = brandForm.brandImage.trim()
  brandDialogOpen.value = false
}

async function uploadBrandImage(event: Event) {
  const input = event.target as HTMLInputElement
  const file = input.files?.[0]
  if (!file) return
  try {
    const data = await uploadAdminImage(file)
    brandForm.brandImage = data.url || ''
    adminToast.success(adminText('k000b'))
  } catch (err) {
    adminToast.error(err, adminText('k000c'))
  } finally {
    input.value = ''
  }
}

function ensureFooterInfo() {
  config.value.footerInfo ||= { primary: [], list: [] }
  return config.value.footerInfo
}

function footerLinkKey(item: { name: string, url: string }) {
  return `${ensureFooterInfo().list.indexOf(item)}-${item.name}-${item.url}`
}

function footerPrimaryKey(item: { content: string }) {
  return `${ensureFooterInfo().primary.indexOf(item)}-${item.content}`
}

function openFooterLink(index: number | null) {
  footerDialog.value = { kind: 'link', index }
  const link = index === null ? { name: '', url: '' } : ensureFooterInfo().list[index]
  Object.assign(footerLinkForm, { name: link?.name || '', url: link?.url || '' })
}

function openFooterPrimary(index: number | null) {
  footerDialog.value = { kind: 'primary', index }
  const item = index === null ? { content: '' } : ensureFooterInfo().primary[index]
  Object.assign(footerPrimaryForm, { content: item?.content || '' })
}

function saveFooterEntry() {
  if (!footerDialog.value) return
  const footer = ensureFooterInfo()
  if (footerDialog.value.kind === 'link') {
    if (footerLinkForm.url.trim() !== '' && !safeUrl(footerLinkForm.url, 'site-link')) {
      adminToast.warning(adminText('k00up'))
      return
    }
    const link = { name: footerLinkForm.name.trim(), url: footerLinkForm.url.trim() }
    if (footerDialog.value.index === null) footer.list.push(link)
    else footer.list[footerDialog.value.index] = link
  } else {
    const item = { content: footerPrimaryForm.content.trim() }
    if (footerDialog.value.index === null) footer.primary.push(item)
    else footer.primary[footerDialog.value.index] = item
  }
  footerDialog.value = null
}

function removeFooterLink(index: number) {
  ensureFooterInfo().list.splice(index, 1)
}

function removeFooterPrimary(index: number) {
  ensureFooterInfo().primary.splice(index, 1)
}

onMounted(load)
</script>

<template>
  <BasicPage :title="adminText('k00d9')" :description="adminText('k00da')">
    <template #actions>
      <Button type="button" size="sm" class="pointer-coarse:min-h-11" :disabled="saving || loading" @click="persist">
        <Save class="mr-2 h-4 w-4" />
        {{ saving ? adminText('k005f') : adminText('k005g') }}
      </Button>
    </template>

    <div v-if="error" class="rounded-md border border-destructive/30 bg-destructive/5 px-3 py-2 text-sm text-destructive">{{ error }}</div>
    <div v-else-if="loading && !loaded" class="rounded-md border bg-card px-3 py-8 text-center text-sm text-muted-foreground">{{ adminText('k0046') }}</div>

    <section v-else class="@container rounded-xl border bg-muted text-foreground shadow-sm">
      <header class="border-b border-transparent bg-card/0 shadow-none backdrop-blur-none">
        <div class="mx-auto flex min-h-16 w-full max-w-[1600px] flex-wrap items-center gap-x-5 gap-y-2 px-3 py-2 @2xl:px-5">
          <!-- 左列：品牌 + 顶部导航链接（与前台 navbar 左列一致） -->
          <div class="flex min-w-0 max-w-full flex-wrap items-center gap-x-4 gap-y-2">
            <button
              type="button"
              class="flex min-h-11 min-w-0 max-w-full items-center gap-2 rounded-md border border-dashed border-transparent px-2 py-1 text-left transition hover:border-[var(--gf-color-primary)]/25 hover:bg-[var(--gf-color-primary)]/5"
              :aria-label="adminText('k0085') + ' ' + brandText"
              @click="openBrandDialog"
            >
              <img v-if="brandType === 'image' && brandImage" :src="brandImage" :alt="brandText" class="h-8 w-auto max-w-40 object-contain @2xl:h-9" />
              <span v-else-if="brandType === 'text'" class="max-w-44 truncate text-xl font-semibold tracking-tighter text-primary @2xl:max-w-72 @2xl:text-2xl">{{ brandText }}</span>
              <img v-else src="/static/pic/brand-default.webp" :alt="brandText" class="h-8 w-auto max-w-40 object-contain @2xl:h-9" />
              <span class="inline-flex size-5 shrink-0 items-center justify-center text-muted-foreground">
                <Pencil class="h-3.5 w-3.5" />
              </span>
            </button>

            <nav class="min-w-0 max-w-full" aria-label="Header navigation preview">
              <Draggable
                v-model="config.header"
                item-key="id"
                v-bind="dragOptions"
                handle=".chrome-drag-label"
                class="flex flex-wrap items-center gap-1"
              >
                <template #item="{ element, index }">
                  <div class="chrome-drag-item inline-flex min-w-0 max-w-64 items-center gap-1 rounded-md pl-2 text-sm font-medium text-muted-foreground hover:bg-accent">
                    <span
                      class="chrome-drag-label min-w-0 cursor-grab truncate py-1 active:cursor-grabbing pointer-coarse:py-3"
                      :class="{ 'opacity-50': !element.enabled }"
                      :title="displayChromeLabel(element)"
                    >{{ displayChromeLabel(element) }}</span>
                    <button
                      v-if="isSystemHeaderItem(element)"
                      type="button"
                      class="inline-flex size-7 shrink-0 items-center justify-center rounded-md hover:text-foreground pointer-coarse:size-11"
                      :aria-label="displayChromeLabel(element)"
                      :aria-pressed="element.enabled"
                      @click="toggleHeaderItemVisibility(index)"
                    >
                      <EyeOff v-if="element.enabled" class="size-3.5" />
                      <Eye v-else class="size-3.5" />
                    </button>
                    <SiteChromeItemActions
                      v-else
                      :label="displayChromeLabel(element)"
                      @edit="openItem('header', index)"
                      @remove="removeItem('header', index)"
                    />
                  </div>
                </template>
                <template #footer>
                  <Button variant="ghost" size="sm" type="button" :class="['h-7 px-2 text-sm', addButtonClass]" @click="openItem('header', null)">
                    <Plus class="mr-1 h-3.5 w-3.5" />{{ adminText('k00de') }}
                  </Button>
                </template>
              </Draggable>
            </nav>
          </div>

          <!-- 桌面居中搜索栏预览（navbar v3：居中胶囊） -->
          <div class="hidden min-w-0 flex-1 basis-44 justify-center @3xl:flex">
            <div class="flex h-9 w-full max-w-[480px] items-center gap-2 rounded-full border border-border bg-muted px-3.5">
              <Search class="h-4 w-4 shrink-0 text-foreground/45" aria-hidden="true" />
              <span class="min-w-0 flex-1 truncate text-sm text-foreground/50">{{ t('searchPage.inputPlaceholder') }}</span>
            </div>
          </div>

          <!-- 右侧操作组（navbar v3 固定 UI：发布 CTA + 通知/私信/搜索/主题/语言 + 头像） -->
          <div class="flex max-w-full flex-wrap items-center gap-1 @md:gap-2">
            <span class="inline-flex h-10 shrink-0 items-center gap-1.5 rounded-md bg-[var(--gf-color-primary)] px-2 @md:px-4 text-sm font-semibold text-[var(--gf-color-primary-content)]">
              <PenSquare class="h-4 w-4" />
              {{ t('shell.publish') }}
            </span>
            <span class="inline-flex size-6 items-center justify-center rounded-full text-muted-foreground @md:size-10" :title="t('shell.nav.notifications')">
              <Bell class="h-5 w-5" />
            </span>
            <span class="inline-flex size-6 items-center justify-center rounded-full text-muted-foreground @md:size-10" :title="t('shell.nav.messages')">
              <Inbox class="h-5 w-5" />
            </span>
            <span class="inline-flex size-6 items-center justify-center rounded-full text-muted-foreground @md:size-10" :title="t('shell.search')">
              <Search class="h-5 w-5" />
            </span>
            <span class="inline-flex size-6 items-center justify-center rounded-full text-muted-foreground @md:size-10" :title="t('auth.switchToDark')">
              <Moon class="h-5 w-5" />
            </span>
            <span class="inline-flex size-6 items-center justify-center rounded-full text-muted-foreground @md:size-10" :title="t('shell.switchLanguage')">
              <Languages class="h-5 w-5" />
            </span>
            <span class="inline-flex size-6 shrink-0 items-center justify-center rounded-full ring-1 ring-border @md:ml-1 @md:size-10">
              <img
                v-if="props.payload.layout.viewer.avatarUrl"
                :src="props.payload.layout.viewer.avatarUrl"
                :alt="props.payload.layout.viewer.username"
                class="size-6 rounded-full object-cover @md:size-8"
              />
              <span v-else class="size-6 rounded-full bg-muted @md:size-8" />
            </span>
          </div>
        </div>
      </header>

      <div class="mx-auto grid w-full max-w-[1600px] grid-cols-1 gap-3 px-3 py-3 @2xl:grid-cols-[224px_minmax(0,1fr)] @2xl:px-5">
        <aside class="-my-3 min-w-0 self-start">
          <nav class="py-3">
            <div class="space-y-0.5 pb-2">
              <div
                v-for="item in fixedMainItems"
                :key="item.key"
                class="flex h-8 items-center gap-2 rounded-md px-2 text-[13px] font-medium transition-colors duration-150"
                :class="item.active ? 'bg-[var(--gf-color-primary)]/10 text-[var(--gf-color-primary)]' : 'text-muted-foreground'"
                :title="adminText('k00df')"
              >
                <component :is="item.icon" class="h-4 w-4 shrink-0" />
                <span class="min-w-0 flex-1 truncate">{{ t(item.labelKey) }}</span>
              </div>

              <Draggable v-model="config.mainMenu" item-key="id" v-bind="dragOptions" handle=".chrome-drag-label" class="space-y-0.5">
                <template #item="{ element, index }">
                  <div class="chrome-drag-item flex min-h-8 items-center gap-2 rounded-md pl-2 text-[13px] font-medium text-muted-foreground hover:bg-accent">
                    <span class="chrome-drag-label flex min-w-0 flex-1 cursor-grab items-center gap-2 py-1 active:cursor-grabbing pointer-coarse:py-3" :class="{ 'opacity-50': !element.enabled }">
                      <LinkIcon class="size-4 shrink-0" />
                      <span class="truncate" :title="element.label">{{ element.label || adminText('k00dd') }}</span>
                    </span>
                    <SiteChromeItemActions
                      :label="element.label || adminText('k00dd')"
                      @edit="openItem('mainMenu', index)"
                      @remove="removeItem('mainMenu', index)"
                    />
                  </div>
                </template>
                <template #footer>
                  <Button variant="ghost" size="sm" type="button" :class="['mt-1 h-7 px-2 text-[13px]', addButtonClass]" @click="openItem('mainMenu', null)">
                    <Plus class="mr-1 h-4 w-4" />{{ adminText('k00dg') }}
                  </Button>
                </template>
              </Draggable>
              <div
                v-for="item in fixedAdminItems"
                :key="item.key"
                class="flex h-8 items-center gap-2 rounded-md px-2 text-[13px] font-medium text-muted-foreground transition-colors duration-150"
                :title="adminText('k00df')"
              >
                <component :is="item.icon" class="h-4 w-4 shrink-0" />
                <span class="min-w-0 flex-1 truncate">{{ t(item.labelKey) }}</span>
              </div>
            </div>

            <div class="mt-2">
              <div class="mb-1 px-2 text-[10px] font-bold uppercase tracking-wide text-muted-foreground">{{ t('shell.resources') }}</div>
              <div class="space-y-px">
                <div
                  v-for="item in fixedResourceItems"
                  :key="item.key"
                  class="flex h-7 items-center gap-2 rounded-md px-2 text-[13px] font-medium text-muted-foreground transition-colors duration-150"
                  :title="adminText('k00dh')"
                >
                  <component :is="item.icon" class="h-4 w-4 shrink-0" />
                  <span class="truncate">{{ t(item.labelKey) }}</span>
                </div>
                <Draggable v-model="config.resources" item-key="id" v-bind="dragOptions" handle=".chrome-drag-label" class="space-y-px">
                  <template #item="{ element, index }">
                    <div class="chrome-drag-item flex min-h-8 items-center gap-2 rounded-md pl-2 text-[13px] font-medium text-muted-foreground hover:bg-accent">
                      <span class="chrome-drag-label flex min-w-0 flex-1 cursor-grab items-center gap-2 py-1 active:cursor-grabbing pointer-coarse:py-3" :class="{ 'opacity-50': !element.enabled }">
                        <LinkIcon class="size-4 shrink-0" />
                        <span class="truncate" :title="element.label">{{ element.label || adminText('k00dd') }}</span>
                      </span>
                      <SiteChromeItemActions
                        :label="element.label || adminText('k00dd')"
                        @edit="openItem('resources', index)"
                        @remove="removeItem('resources', index)"
                      />
                    </div>
                  </template>
                  <template #footer>
                    <Button variant="ghost" size="sm" type="button" :class="['mt-1 h-7 px-2 text-[13px]', addButtonClass]" @click="openItem('resources', null)">
                      <Plus class="mr-1 h-4 w-4" />{{ adminText('k00di') }}
                    </Button>
                  </template>
                </Draggable>
              </div>
            </div>

            <div
              v-for="(group, groupIndex) in config.sidebarGroups"
              :key="group.id"
              class="mt-2"
            >
              <div class="mb-1 flex min-h-7 items-center pl-2">
                <div class="min-w-0 flex-1 truncate text-[10px] font-bold uppercase tracking-wide text-muted-foreground">{{ group.title }}</div>
                <SiteChromeItemActions :label="group.title" @edit="openGroup(groupIndex)" @remove="removeGroup(groupIndex)" />
              </div>

              <Draggable v-model="group.items" item-key="id" v-bind="dragOptions" handle=".chrome-drag-label" class="space-y-px">
                <template #item="{ element, index }">
                  <div class="chrome-drag-item flex min-h-8 items-center gap-2 rounded-md pl-2 text-[13px] font-medium text-muted-foreground hover:bg-accent">
                    <span class="chrome-drag-label flex min-w-0 flex-1 cursor-grab items-center gap-2 py-1 active:cursor-grabbing pointer-coarse:py-3" :class="{ 'opacity-50': !element.enabled }">
                      <LinkIcon class="size-4 shrink-0" />
                      <span class="truncate" :title="element.label">{{ element.label || adminText('k00dd') }}</span>
                    </span>
                    <SiteChromeItemActions
                      :label="element.label || adminText('k00dd')"
                      @edit="openSidebarGroupItem(groupIndex, index)"
                      @remove="removeSidebarGroupItem(groupIndex, index)"
                    />
                  </div>
                </template>
                <template #footer>
                  <Button variant="ghost" size="sm" type="button" :class="['mt-1 h-7 px-2 text-[13px]', addButtonClass]" @click="openSidebarGroupItem(groupIndex, null)">
                    <Plus class="mr-1 h-4 w-4" />{{ adminText('k00de') }}
                  </Button>
                </template>
              </Draggable>
            </div>

            <Button variant="ghost" size="sm" type="button" :class="['mt-2 h-7 w-full justify-start px-2 text-[13px]', addButtonClass]" @click="openGroup(null)">
              <Plus class="mr-1 h-4 w-4" />{{ adminText('k00dj') }}
            </Button>

            <div class="mt-2">
              <div class="mb-1 px-2 text-[10px] font-bold uppercase tracking-wide text-muted-foreground">{{ t('shell.categories') }}</div>
              <div v-for="category in categories" :key="category.id" class="flex h-7 items-center gap-2 rounded-md px-2 text-[13px] font-medium text-muted-foreground transition-colors duration-150" :title="adminText('k00dk')">
                <span class="h-2 w-2 rounded-[3px]" :style="{ backgroundColor: category.color }" />
                <span class="truncate">{{ category.label }}</span>
              </div>
              <div v-if="!categories.length" class="px-2 py-1 text-[13px] text-muted-foreground">{{ adminText('k00dl') }}</div>
            </div>

            <footer class="mt-2">
              <button
                type="button"
                class="flex min-h-11 w-full flex-col justify-center gap-1 rounded-md border border-dashed px-2 py-2 text-left text-xs leading-5 text-muted-foreground hover:bg-accent"
                @click="footerManageOpen = true"
              >
                <span class="flex w-full items-center gap-2 font-medium text-foreground">
                  <Pencil class="size-3.5" />{{ adminText('k00eb') }}
                </span>
                <span v-if="ensureFooterInfo().list.length" class="flex flex-wrap gap-x-3 wrap-anywhere">
                  <span v-for="link in ensureFooterInfo().list" :key="footerLinkKey(link)">
                    {{ link.name || adminText('k00dd') }}
                  </span>
                </span>
                <span v-if="ensureFooterInfo().primary.length" class="flex flex-wrap gap-x-3 wrap-anywhere">
                  <span v-for="item in ensureFooterInfo().primary" :key="footerPrimaryKey(item)">
                    {{ item.content || adminText('k00dd') }}
                  </span>
                </span>
              </button>
            </footer>
          </nav>
        </aside>

        <main class="min-w-0 rounded-lg border border-border bg-card">
          <!-- tabs（最新/热门/流行）+ 视图切换：预览区内可交互，结构与前台一致（轻量 tab，无轨道） -->
          <div class="flex min-h-14 flex-wrap items-center justify-between gap-2 border-b border-border px-2 py-2 @2xl:px-4">
            <div class="flex flex-wrap items-center gap-1">
              <button
                v-for="tab in previewTabs"
                :key="tab.key"
                type="button"
                class="rounded-md px-2 py-1.5 text-sm transition-colors duration-150 pointer-coarse:min-h-11"
                :aria-pressed="previewTab === tab.key"
                :class="previewTab === tab.key
                  ? 'bg-[var(--gf-color-primary)] font-semibold text-[var(--gf-color-primary-content)]'
                  : 'font-medium text-muted-foreground hover:bg-muted/80 hover:text-foreground'"
                @click="previewTab = tab.key"
              >
                {{ t(tab.labelKey) }}
              </button>
            </div>
            <div class="flex flex-wrap items-center gap-0.5 rounded-full border border-border bg-card p-0.5">
              <button
                type="button"
                class="inline-flex h-7 items-center gap-1 rounded-full pointer-coarse:min-h-11 px-2.5 text-xs font-semibold transition-colors duration-150"
                :class="previewFeedMode === 'table'
                  ? 'bg-[var(--gf-color-primary)] text-[var(--gf-color-primary-content)]'
                  : 'text-muted-foreground hover:text-foreground'"
                :aria-pressed="previewFeedMode === 'table'"
                @click="previewFeedMode = 'table'"
              >
                <List class="h-3.5 w-3.5" />{{ t('topicList.feedModeTable') }}
              </button>
              <button
                type="button"
                class="inline-flex h-7 items-center gap-1 rounded-full pointer-coarse:min-h-11 px-2.5 text-xs font-semibold transition-colors duration-150"
                :class="previewFeedMode === 'card'
                  ? 'bg-[var(--gf-color-primary)] text-[var(--gf-color-primary-content)]'
                  : 'text-muted-foreground hover:text-foreground'"
                :aria-pressed="previewFeedMode === 'card'"
                @click="previewFeedMode = 'card'"
              >
                <LayoutGrid class="h-3.5 w-3.5" />{{ t('topicList.feedModeCard') }}
              </button>
            </div>
          </div>


          <div class="space-y-0 divide-y divide-border px-4">
            <div v-for="index in 7" :key="index" class="py-4">
              <div class="h-4 w-2/3 rounded bg-foreground/90" />
              <div class="mt-3 h-3.5 w-4/5 rounded bg-foreground/20" />
            </div>
          </div>
        </main>
      </div>
    </section>

    <Dialog :open="brandDialogOpen" @update:open="brandDialogOpen = $event">
      <DialogContent :class="[dialogClass, 'sm:max-w-md']">
        <DialogHeader>
          <DialogTitle>{{ adminText('k0085') }}</DialogTitle>
          <DialogDescription>{{ adminText('k00dq') }}</DialogDescription>
        </DialogHeader>

        <form class="grid min-w-0 grid-cols-1 gap-4" @submit.prevent="saveBrandDialog">
          <div role="radiogroup" :aria-label="adminText('k0085')" class="inline-flex w-fit max-w-full flex-wrap rounded-lg bg-muted p-0.5 text-sm">
            <button
              v-for="option in [{ value: 'default', label: adminText('k0086') }, { value: 'text', label: adminText('k0087') }, { value: 'image', label: adminText('k0088') }] as const"
              :key="option.value"
              type="button"
              role="radio"
              :aria-checked="brandForm.brandType === option.value"
              class="rounded-md px-3 py-1.5 font-medium transition-colors pointer-coarse:min-h-11"
              :class="brandForm.brandType === option.value ? 'bg-background text-foreground shadow-sm' : 'text-muted-foreground hover:text-foreground'"
              @click="brandForm.brandType = option.value"
            >{{ option.label }}</button>
          </div>

          <label v-if="brandForm.brandType === 'default'" class="grid gap-1.5 text-sm">
            <span class="font-medium">{{ adminText('k0086') }}</span>
            <Input model-value="YourTJHub" disabled />
          </label>

          <label v-if="brandForm.brandType === 'text'" class="grid gap-1.5 text-sm">
            <span class="font-medium">{{ adminText('k0089') }}</span>
            <Input v-model="brandForm.brandText" placeholder="GooseForum" />
          </label>

          <label v-if="brandForm.brandType === 'image'" class="grid gap-1.5 text-sm">
            <span class="font-medium">{{ adminText('k008a') }}</span>
            <div class="flex flex-wrap gap-2">
              <Input v-model="brandForm.brandImage" class="min-w-0 flex-1 basis-48" placeholder="Brand Image URL" />
              <Button variant="outline" type="button" class="relative shrink-0 overflow-hidden pointer-coarse:min-h-11">
                <Upload class="mr-2 h-4 w-4" />{{ adminText('k0084') }}
                <input type="file" accept="image/*" class="absolute inset-0 cursor-pointer opacity-0" @change="uploadBrandImage" />
              </Button>
            </div>
          </label>

          <DialogFooter>
            <Button variant="outline" type="button" @click="brandDialogOpen = false">{{ adminText('k009q') }}</Button>
            <Button type="submit">{{ adminText('k005g') }}</Button>
          </DialogFooter>
        </form>
      </DialogContent>
    </Dialog>

    <Dialog :open="dialog !== null" @update:open="(open) => !open && (dialog = null)">
      <DialogContent :class="[dialogClass, 'sm:max-w-lg']">
        <DialogHeader>
          <DialogTitle>{{ dialog?.index === null ? adminText('k00do') : adminText('k00dp') }}</DialogTitle>
          <DialogDescription>{{ adminText('k00dq') }}</DialogDescription>
        </DialogHeader>

        <form class="grid min-w-0 grid-cols-1 gap-4" @submit.prevent="saveItem">
          <label class="grid gap-1.5 text-sm">
            <span class="font-medium">{{ adminText('k00dr') }}</span>
            <AdminSelect v-model="form.type" :options="[{ value: 'link', label: adminText('k00ds') }, { value: 'text', label: adminText('k00dt') }]" class="w-full" />
          </label>
          <label class="grid gap-1.5 text-sm">
            <span class="font-medium">{{ adminText('k00dv') }}</span>
            <Input v-model="form.label" :placeholder="adminText('k00dw')" />
          </label>
          <label class="grid gap-1.5 text-sm">
            <span class="font-medium">{{ adminText('k00dm') }}</span>
            <Input v-model="form.url" :placeholder="adminText('k00eg')" />
          </label>
          <label class="flex items-center justify-between rounded-md border px-3 py-2 text-sm">
            <span class="font-medium">{{ adminText('k00e2') }}</span>
            <Switch v-model="form.enabled" />
          </label>
          <DialogFooter>
            <Button variant="outline" type="button" @click="dialog = null">{{ adminText('k009q') }}</Button>
            <Button type="submit">{{ adminText('k00e3') }}</Button>
          </DialogFooter>
        </form>
      </DialogContent>
    </Dialog>

    <Dialog :open="groupDialog !== null" @update:open="(open) => !open && (groupDialog = null)">
      <DialogContent :class="[dialogClass, 'sm:max-w-md']">
        <DialogHeader>
          <DialogTitle>{{ groupDialog?.index === null ? adminText('k00e4') : adminText('k00e5') }}</DialogTitle>
          <DialogDescription>{{ adminText('k00e6') }}</DialogDescription>
        </DialogHeader>

        <form class="grid min-w-0 grid-cols-1 gap-4" @submit.prevent="saveGroup">
          <label class="grid gap-1.5 text-sm">
            <span class="font-medium">{{ adminText('k00e7') }}</span>
            <Input v-model="groupForm.title" :placeholder="adminText('k00e8')" />
          </label>
          <DialogFooter>
            <Button variant="outline" type="button" @click="groupDialog = null">{{ adminText('k009q') }}</Button>
            <Button type="submit">{{ adminText('k00e9') }}</Button>
          </DialogFooter>
        </form>
      </DialogContent>
    </Dialog>

    <Dialog :open="footerManageOpen" @update:open="footerManageOpen = $event">
      <DialogContent :class="[dialogClass, 'gap-3 p-4 sm:max-w-3xl']">
        <DialogHeader>
          <DialogTitle>{{ adminText('k00eb') }}</DialogTitle>
          <DialogDescription>{{ adminText('k00ec') }}</DialogDescription>
        </DialogHeader>

        <div class="rounded-md border border-dashed border-border/70 bg-card px-4 py-3">
          <footer class="text-xs leading-5 text-muted-foreground">
            <Draggable
              v-bind="dragOptions"
              v-model="ensureFooterInfo().list"
              :item-key="footerLinkKey"
              handle=".footer-manage-drag"
              class="flex flex-wrap items-center gap-x-3 gap-y-0.5"
            >
              <template #item="{ element, index }">
                <span class="inline-flex min-w-0 max-w-full items-center gap-1 rounded-md hover:bg-accent">
                  <span class="footer-manage-drag inline-flex size-7 shrink-0 cursor-grab items-center justify-center text-muted-foreground active:cursor-grabbing pointer-coarse:size-11" aria-hidden="true">⋮⋮</span>
                  <button type="button" class="min-w-0 max-w-40 truncate rounded px-1 text-left hover:text-foreground pointer-coarse:min-h-11" @click="openFooterLink(index)">
                    {{ element.name || adminText('k00dd') }}
                  </button>
                  <SiteChromeItemActions
                    :label="element.name || adminText('k00dd')"
                    @edit="openFooterLink(index)"
                    @remove="removeFooterLink(index)"
                  />
                </span>
              </template>
              <template #footer>
                <Button variant="ghost" size="sm" type="button" :class="['h-6 px-2 text-xs', addButtonClass]" @click="openFooterLink(null)">
                  <Plus class="mr-1 h-3.5 w-3.5" />{{ adminText('k00de') }}
                </Button>
                <span v-if="!ensureFooterInfo().list.length" class="text-xs text-foreground/45">{{ adminText('k008i') }}</span>
              </template>
            </Draggable>

            <Draggable
              v-bind="dragOptions"
              v-model="ensureFooterInfo().primary"
              :item-key="footerPrimaryKey"
              handle=".footer-manage-drag"
              class="mt-1 flex flex-wrap items-center gap-x-3 gap-y-0.5"
            >
              <template #item="{ element, index }">
                <span class="inline-flex min-w-0 max-w-full items-center gap-1 rounded-md hover:bg-accent">
                  <span class="footer-manage-drag inline-flex size-7 shrink-0 cursor-grab items-center justify-center text-muted-foreground active:cursor-grabbing pointer-coarse:size-11" aria-hidden="true">⋮⋮</span>
                  <button type="button" class="min-w-0 max-w-72 truncate rounded px-1 text-left hover:text-foreground pointer-coarse:min-h-11" @click="openFooterPrimary(index)">
                    {{ element.content || adminText('k00dd') }}
                  </button>
                  <SiteChromeItemActions
                    :label="element.content || adminText('k00dd')"
                    @edit="openFooterPrimary(index)"
                    @remove="removeFooterPrimary(index)"
                  />
                </span>
              </template>
              <template #footer>
                <Button variant="ghost" size="sm" type="button" :class="['h-6 px-2 text-xs', addButtonClass]" @click="openFooterPrimary(null)">
                  <Plus class="mr-1 h-3.5 w-3.5" />{{ adminText('k00dn') }}
                </Button>
                <span v-if="!ensureFooterInfo().primary.length" class="text-xs text-foreground/45">{{ adminText('k0062') }}</span>
              </template>
            </Draggable>
          </footer>
        </div>

        <DialogFooter>
          <Button type="button" @click="footerManageOpen = false">{{ adminText('k00b8') }}</Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>

    <Dialog :open="footerDialog !== null" @update:open="(open) => !open && (footerDialog = null)">
      <DialogContent :class="[dialogClass, 'sm:max-w-md']">
        <DialogHeader>
          <DialogTitle>{{ footerDialog?.kind === 'primary' ? adminText('k00dn') : adminText('k00dm') }}</DialogTitle>
          <DialogDescription>{{ adminText('k00ec') }}</DialogDescription>
        </DialogHeader>

        <form v-if="footerDialog?.kind === 'link'" class="grid min-w-0 grid-cols-1 gap-4" @submit.prevent="saveFooterEntry">
          <label class="grid gap-1.5 text-sm">
            <span class="font-medium">{{ adminText('k00ed') }}</span>
            <Input v-model="footerLinkForm.name" :placeholder="adminText('k00ee')" />
          </label>
          <label class="grid gap-1.5 text-sm">
            <span class="font-medium">{{ adminText('k00dm') }}</span>
            <Input v-model="footerLinkForm.url" :placeholder="adminText('k00eh')" />
          </label>
          <DialogFooter>
            <Button variant="outline" type="button" @click="footerDialog = null">{{ adminText('k009q') }}</Button>
            <Button type="submit">{{ adminText('k00ef') }}</Button>
          </DialogFooter>
        </form>

        <form v-else class="grid min-w-0 grid-cols-1 gap-4" @submit.prevent="saveFooterEntry">
          <label class="grid gap-1.5 text-sm">
            <span class="font-medium">{{ adminText('k00dn') }}</span>
            <Input v-model="footerPrimaryForm.content" :placeholder="adminText('k00dn')" />
          </label>
          <DialogFooter>
            <Button variant="outline" type="button" @click="footerDialog = null">{{ adminText('k009q') }}</Button>
            <Button type="submit">{{ adminText('k00ef') }}</Button>
          </DialogFooter>
        </form>
      </DialogContent>
    </Dialog>

  </BasicPage>
</template>

<style>
/* With the landscape keyboard and native toolbar, the web view can be one row high. */
@media (max-height: 220px) {
  .site-layout-dialog {
    max-height: calc(100dvh - 8px);
    padding-block: 0.5rem 2px;
  }
}

/* A medium touch sheet leaves the preview above it. WKWebView does not
   expose the fold by default. Keep the dialog below the viewport midpoint
   and release this constraint when the keyboard makes the viewport shallow. */
@media (pointer: coarse) and (orientation: portrait) and (32rem <= width < 48rem) {
  .site-layout-dialog {
    top: auto;
    bottom: 1rem;
    translate: -50% 0;
    max-height: 50dvh;
    padding: 1rem;
    gap: 0.75rem;
  }

  .site-layout-dialog form {
    gap: 0.75rem;
  }
}

@media (max-height: 220px) and (min-width: 540px),
       (pointer: coarse) and (orientation: portrait) and (32rem <= width < 48rem) {
  .site-layout-dialog form label:has([data-slot="input"]) {
    grid-template-columns: minmax(0, 7rem) minmax(0, 1fr);
    align-items: center;
  }
}
</style>
