<script setup lang="ts">
// 「交给 Agent」：一张两联的票。上联（去程）把当前学期/专业/方案拼成提示词，连同站内
// skill 地址复制给外部 agent；下联（回程）粘贴 agent 给回的导入链接或 JSON，预览后
// 导入为新方案。打开 /schedule#import=… 时由页面带着令牌直接打开下联。
// 格式与导入规则见 utils/scheduleHandoff.ts 与 .agents/skills/yourtj-course-selection。
import { computed, nextTick, onBeforeUnmount, ref, watch } from 'vue'
import { useI18n } from 'vue-i18n'
import { DialogContent, DialogDescription, DialogOverlay, DialogPortal, DialogRoot, DialogTitle } from 'reka-ui'
import { Check, Copy, ExternalLink, Loader2, X } from '@lucide/vue'
import { MAX_PLANS, useScheduleStore } from '@/site/composables/useScheduleStore'
import { getPkCourseDetails, searchPkCourses } from '@/runtime/pk-api'
import { useFlashMessages } from '@/runtime/flash-message'
import {
  HANDOFF_SKILL,
  HandoffImportError,
  buildHandoffPrompt,
  handoffBlocker,
  importHandoff,
  parseHandoff,
  skillFileUrl,
} from '@/site/utils/scheduleHandoff'

const props = defineProps<{
  open: boolean
  signedIn: boolean
  /** 从 #import= 链接打开时带入的令牌。 */
  initialToken?: string
}>()

const emit = defineEmits<{
  close: []
  switchAudience: []
}>()

const { t } = useI18n()
const store = useScheduleStore()
const { push: flash } = useFlashMessages()

const origin = typeof window === 'undefined' ? '' : window.location.origin
const skillUrl = skillFileUrl(origin)
const installCommand = `d=~/.agents/skills/${HANDOFF_SKILL}; mkdir -p "$d" && for f in SKILL.md reference.md examples.md; do curl -fsSL "${skillFileUrl(origin, '$f')}" -o "$d/$f"; done`

const wishes = ref('')
const pasted = ref(props.initialToken ?? '')
const importing = ref(false)
const importError = ref('')
const importButton = ref<HTMLButtonElement | null>(null)

watch(() => props.initialToken, (token) => {
  if (token) pasted.value = token
})

const activePlan = computed(() => store.state.plans.find((plan) => plan.id === store.state.activePlanId))
const calendarName = (id: number | undefined) =>
  store.state.calendars.find((calendar) => calendar.calendarId === id)?.calendarName

const contextChips = computed(() => {
  const { calendarId, grade, major, majorName } = store.state.majorSelected
  const chips: string[] = []
  if (calendarId !== undefined) chips.push(calendarName(calendarId) ?? String(calendarId))
  if (grade && major) chips.push(t('schedule.handoff.majorChip', { grade, major: majorName || major }))
  if (activePlan.value) {
    const count = activePlan.value.stagedCourses.length
    chips.push(t('schedule.handoff.planChip', { name: activePlan.value.name, count }, count))
  }
  return chips
})

const prompt = computed(() => {
  const { calendarId, grade, major, majorName } = store.state.majorSelected
  const current = (activePlan.value?.stagedCourses ?? []).map((course) => ({
    course: course.courseCode,
    class: course.courseDetail.find((detail) => detail.status === 1 || detail.status === 2)?.code,
  }))
  return buildHandoffPrompt(t, {
    skillUrl,
    term: calendarId === undefined ? undefined : { id: calendarId, name: calendarName(calendarId) },
    grade,
    major: major ? { code: major, name: majorName } : undefined,
    current,
    wishes: wishes.value,
  })
})

const parsed = computed(() => (pasted.value.trim() ? parseHandoff(pasted.value) : null))
const payload = computed(() => (parsed.value?.ok ? parsed.value.payload : null))
const parseErrorText = computed(() =>
  parsed.value && !parsed.value.ok ? t(`schedule.handoff.parse.${parsed.value.error}`) : '',
)
const blocker = computed(() => (payload.value ? handoffBlocker(store, payload.value, MAX_PLANS) : null))
const blockerText = computed(() => {
  if (!payload.value || !blocker.value) return ''
  return t(`schedule.handoff.blocked.${blocker.value}`, {
    target: calendarName(payload.value.calendarId) ?? payload.value.calendarId,
    current: calendarName(store.state.majorSelected.calendarId) ?? '',
    max: MAX_PLANS,
  })
})
const placedCount = computed(() => payload.value?.items.filter((item) => item.class).length ?? 0)

/** 复制反馈：图标与文字短暂切到「已复制」。 */
const copied = ref<'prompt' | 'command' | null>(null)
let copiedTimer: ReturnType<typeof setTimeout> | undefined

async function copy(kind: 'prompt' | 'command') {
  try {
    await navigator.clipboard.writeText(kind === 'prompt' ? prompt.value : installCommand)
    copied.value = kind
    clearTimeout(copiedTimer)
    copiedTimer = setTimeout(() => {
      copied.value = null
    }, 2000)
  } catch {
    flash(t('schedule.handoff.copyFailed'), 'warning')
  }
}

onBeforeUnmount(() => clearTimeout(copiedTimer))

async function runImport() {
  if (!payload.value || blocker.value || importing.value) return
  importing.value = true
  importError.value = ''
  try {
    const result = await importHandoff(store, payload.value, { searchPkCourses, getPkCourseDetails }, MAX_PLANS)
    const missing = [...result.missingCourses, ...result.missingClasses]
    if (missing.length) {
      flash(t('schedule.handoff.importedPartly', { name: result.planName, count: result.added, codes: missing.join(', ') }, result.added), 'warning')
    } else {
      flash(t('schedule.handoff.imported', { name: result.planName, count: result.added }, result.added), 'success')
    }
    pasted.value = ''
    emit('close')
  } catch (err) {
    importError.value = err instanceof HandoffImportError
      ? t(err.reason === 'nothingFound' ? 'schedule.handoff.nothingFound' : `schedule.handoff.blocked.${err.reason}`, { max: MAX_PLANS, target: '', current: '' })
      : err instanceof Error ? err.message : t('schedule.loadFailed')
  } finally {
    importing.value = false
  }
}

/** 从链接打开时直接落到下联的导入按钮上。 */
function handleOpenAutoFocus(event: Event) {
  if (!props.initialToken) return
  event.preventDefault()
  void nextTick(() => {
    importButton.value?.scrollIntoView({ block: 'nearest' })
    importButton.value?.focus()
  })
}
</script>

<template>
  <DialogRoot :open="open" @update:open="(value) => { if (!value) emit('close') }">
    <DialogPortal>
      <DialogOverlay class="fixed inset-0 z-[2100] bg-black/40" />
      <DialogContent
        class="handoff-ticket fixed left-1/2 top-1/2 z-[2100] flex max-h-[88dvh] w-[94vw] max-w-[560px] -translate-x-1/2 -translate-y-1/2 flex-col outline-none"
        data-testid="schedule-handoff-dialog"
        @open-auto-focus="handleOpenAutoFocus"
      >
        <!-- 上联 · 去程 -->
        <section class="handoff-stub-top flex min-h-0 flex-col bg-base-100 pb-5 pt-4" :aria-label="t('schedule.handoff.outLabel')">
          <div class="shrink-0 px-5">
            <div class="flex items-start justify-between gap-3">
              <div class="min-w-0">
                <p class="text-[11px] font-semibold tracking-[0.08em] text-primary/80">{{ t('schedule.handoff.outLabel') }}</p>
                <DialogTitle class="mt-0.5 text-base font-bold text-balance text-base-content">{{ t('schedule.handoff.title') }}</DialogTitle>
              </div>
              <button type="button" class="gf-icon-button -me-1.5 shrink-0" :aria-label="t('common.close')" @click="emit('close')">
                <X class="h-4 w-4" />
              </button>
            </div>
            <DialogDescription class="mt-1 text-[13px] leading-relaxed text-pretty text-base-content/70">
              {{ t('schedule.handoff.description') }}
            </DialogDescription>
          </div>

          <!-- 只有上联正文滚动：滚动条收在票面内，下联的导入按钮始终可见。 -->
          <div class="gf-scrollbar-thin min-h-0 flex-1 overflow-y-auto overscroll-contain px-5 pb-2">
            <ul v-if="contextChips.length" class="mt-3 flex flex-wrap gap-1.5" :aria-label="t('schedule.handoff.contextLabel')">
              <li
                v-for="chip in contextChips"
                :key="chip"
                class="rounded-full bg-base-200/80 px-2.5 py-0.5 text-xs font-medium text-base-content/75"
              >
                {{ chip }}
              </li>
            </ul>

            <label class="mt-4 block">
              <span class="mb-1 block text-[12px] font-medium text-base-content/70">{{ t('schedule.handoff.wishesLabel') }}</span>
              <textarea
                v-model="wishes"
                rows="2"
                maxlength="400"
                class="gf-textarea gf-scrollbar-thin text-base sm:text-sm"
                :placeholder="t('schedule.handoff.wishesPlaceholder')"
              />
            </label>

            <pre
              class="mt-3 whitespace-pre-wrap break-words rounded-xl bg-base-200/60 px-3 py-2.5 font-sans text-xs leading-relaxed text-base-content/80"
              data-testid="schedule-handoff-prompt"
            >{{ prompt }}</pre>

            <div class="mt-3 flex flex-wrap items-center gap-2">
              <button
                type="button"
                class="gf-button gf-button-md active:scale-[0.96]"
                :class="payload ? 'gf-button-outline' : 'gf-button-primary'"
                data-testid="schedule-handoff-copy"
                @click="copy('prompt')"
              >
                <span class="relative grid size-4 place-items-center" aria-hidden="true">
                  <Copy class="handoff-icon size-4" :class="{ 'handoff-icon-off': copied === 'prompt' }" />
                  <Check class="handoff-icon absolute size-4" :class="{ 'handoff-icon-off': copied !== 'prompt' }" />
                </span>
                {{ copied === 'prompt' ? t('schedule.handoff.copied') : t('schedule.handoff.copyPrompt') }}
              </button>
              <a class="gf-button gf-button-md gf-button-ghost" :href="skillUrl" target="_blank" rel="noopener">
                {{ t('schedule.handoff.viewSkill') }}
                <ExternalLink class="h-3.5 w-3.5" aria-hidden="true" />
              </a>
            </div>

            <details class="group mt-4 rounded-xl border border-line/60 px-3 py-2">
              <summary class="cursor-pointer select-none text-[12px] font-medium text-base-content/75 marker:text-base-content/40">
                {{ t('schedule.handoff.installTitle') }}
              </summary>
              <p class="mt-1.5 text-xs leading-relaxed text-pretty text-base-content/60">{{ t('schedule.handoff.installHint') }}</p>
              <div class="mt-2 flex items-start gap-2">
                <code class="gf-scrollbar-thin min-w-0 flex-1 overflow-x-auto whitespace-pre rounded-lg bg-base-200/60 px-2.5 py-2 font-mono text-[11px] text-base-content/80">{{ installCommand }}</code>
                <button
                  type="button"
                  class="gf-icon-button shrink-0"
                  :aria-label="copied === 'command' ? t('schedule.handoff.copied') : t('schedule.handoff.copyCommand')"
                  @click="copy('command')"
                >
                  <Check v-if="copied === 'command'" class="h-4 w-4 text-success" />
                  <Copy v-else class="h-4 w-4" />
                </button>
              </div>
            </details>
          </div>
        </section>

        <!-- 下联 · 回程（顶边虚线即撕线；上移 1px 盖住两联遮罩在小数像素处的接缝） -->
        <section
          class="handoff-stub-bottom relative -mt-px shrink-0 bg-base-100 px-5 pb-5 pt-6 before:absolute before:inset-x-5 before:top-0 before:border-t-[1.5px] before:border-dashed before:border-line before:content-['']"
          :aria-label="t('schedule.handoff.backLabel')"
        >
          <p class="text-[11px] font-semibold tracking-[0.08em] text-primary/80">{{ t('schedule.handoff.backLabel') }}</p>
          <label class="mt-0.5 block">
            <span class="mb-1.5 block text-sm font-bold text-base-content">{{ t('schedule.handoff.pasteLabel') }}</span>
            <textarea
              v-model="pasted"
              rows="3"
              spellcheck="false"
              class="gf-textarea gf-scrollbar-thin font-mono text-base sm:text-xs"
              :placeholder="t('schedule.handoff.pastePlaceholder')"
              :aria-invalid="parseErrorText ? 'true' : undefined"
              aria-describedby="schedule-handoff-status"
              data-testid="schedule-handoff-paste"
            />
          </label>

          <div id="schedule-handoff-status" class="mt-2 text-xs leading-relaxed" role="status">
            <p v-if="parseErrorText" class="text-error">{{ parseErrorText }}</p>
            <div v-else-if="payload" class="rounded-xl bg-base-200/60 px-3 py-2.5" data-testid="schedule-handoff-preview">
              <p class="text-[13px] font-semibold text-base-content">
                {{ t('schedule.handoff.previewTitle', { name: payload.name || t('schedule.handoff.previewUnnamed'), count: payload.items.length }, payload.items.length) }}
              </p>
              <p class="mt-0.5 text-base-content/65">
                {{ t('schedule.handoff.previewDetail', { term: calendarName(payload.calendarId) ?? payload.calendarId, count: placedCount }) }}
              </p>
              <p class="mt-1.5 line-clamp-2 font-mono text-[11px] text-base-content/55" :title="payload.items.map((item) => item.course).join(' ')">
                {{ payload.items.map((item) => item.course).join(' ') }}
              </p>
            </div>
            <p v-if="blockerText" class="mt-2 rounded-lg bg-warning/10 px-3 py-2 text-warning" data-testid="schedule-handoff-blocked">
              {{ blockerText }}
              <button
                v-if="blocker === 'graduate'"
                type="button"
                class="ms-1 font-semibold text-primary underline underline-offset-2"
                @click="emit('switchAudience')"
              >
                {{ t('schedule.handoff.switchUndergraduate') }}
              </button>
            </p>
            <p v-if="importError" class="mt-2 text-error">{{ importError }}</p>
          </div>

          <div class="mt-4 flex flex-wrap items-center justify-between gap-x-3 gap-y-2">
            <p class="text-xs text-base-content/60">
              {{ signedIn ? t('schedule.handoff.savesToAccount') : t('schedule.handoff.savesLocally') }}
            </p>
            <button
              ref="importButton"
              type="button"
              class="gf-button gf-button-md active:scale-[0.96]"
              :class="payload ? 'gf-button-primary' : 'gf-button-outline'"
              :disabled="!payload || Boolean(blocker) || importing"
              data-testid="schedule-handoff-import"
              @click="runImport"
            >
              <Loader2 v-if="importing" class="h-4 w-4 animate-spin" />
              {{ importing ? t('schedule.handoff.importing') : t('schedule.handoff.importAction') }}
            </button>
          </div>
        </section>
      </DialogContent>
    </DialogPortal>
  </DialogRoot>
</template>

<style scoped>
/* 票据：两联在撕线两端各被打一个半圆孔，阴影跟着遮罩后的轮廓走。 */
.handoff-ticket {
  --notch: 11px;
  filter: drop-shadow(0 1px 2px oklch(0 0 0 / 0.08)) drop-shadow(0 18px 40px oklch(0 0 0 / 0.18));
}

.handoff-stub-top {
  border-radius: 1rem 1rem 0 0;
  mask:
    radial-gradient(circle var(--notch) at 0 100%, #0000 98%, #000) 0 0 / 51% 100% no-repeat,
    radial-gradient(circle var(--notch) at 100% 100%, #0000 98%, #000) 100% 0 / 51% 100% no-repeat;
}

.handoff-stub-bottom {
  border-radius: 0 0 1rem 1rem;
  mask:
    radial-gradient(circle var(--notch) at 0 0, #0000 98%, #000) 0 0 / 51% 100% no-repeat,
    radial-gradient(circle var(--notch) at 100% 0, #0000 98%, #000) 100% 0 / 51% 100% no-repeat;
}

.handoff-icon {
  transition-property: opacity, scale, filter;
  transition-duration: 200ms;
  transition-timing-function: cubic-bezier(0.2, 0, 0, 1);
}

.handoff-icon-off {
  opacity: 0;
  scale: 0.25;
  filter: blur(4px);
}
</style>
