<script setup lang="ts">
import { computed, ref } from 'vue'
import { useI18n } from 'vue-i18n'
import { Check, Copy, Download, ExternalLink, Sparkles, Terminal, Zap } from '@lucide/vue'
import PageHeader from '@/site/components/PageHeader.vue'
import type { LayoutPayload, SkillsPageProps } from '@gooseforum/client'

const page = defineProps<{
  layout: LayoutPayload
  props: SkillsPageProps
}>()
const { t } = useI18n()

const copiedKey = ref<string | null>(null)
let copyTimer: number | undefined

const installCommand = computed(
  () =>
    `mkdir -p ~/.agents/skills/yourtj-course-selection && curl -fsSL "${page.props.skillMdUrl}" -o ~/.agents/skills/yourtj-course-selection/SKILL.md`,
)

const endpoints = computed(() => [
  {
    key: 'meta',
    method: 'GET',
    path: '/meta',
    url: `${page.props.skillBaseUrl}/meta`,
    desc: t('skillsPage.endpoints.meta'),
  },
  {
    key: 'majors',
    method: 'GET',
    path: '/majors?calendarId=&grade=&q=',
    url: `${page.props.skillBaseUrl}/majors?grade=2024`,
    desc: t('skillsPage.endpoints.majors'),
  },
  {
    key: 'plan',
    method: 'GET',
    path: '/plan?grade=&majorCode=&nature=&q=',
    url: `${page.props.skillBaseUrl}/plan?grade=2024&majorCode=<code>&nature=all&includeReviews=true`,
    desc: t('skillsPage.endpoints.plan'),
  },
  {
    key: 'electives',
    method: 'GET',
    path: '/electives?typeIds=&day=&section=&q=',
    url: `${page.props.skillBaseUrl}/electives?day=1&section=1&includeReviews=true`,
    desc: t('skillsPage.endpoints.electives'),
  },
  {
    key: 'reviews',
    method: 'GET',
    path: '/reviews?courseId=|courseCode=&limit=5',
    url: `${page.props.skillBaseUrl}/reviews?courseCode=<code>&limit=5`,
    desc: t('skillsPage.endpoints.reviews'),
  },
])

async function copyText(key: string, text: string) {
  try {
    await navigator.clipboard.writeText(text)
    copiedKey.value = key
    if (copyTimer) window.clearTimeout(copyTimer)
    copyTimer = window.setTimeout(() => {
      copiedKey.value = null
    }, 1800)
  } catch {
    copiedKey.value = null
  }
}
</script>

<template>
  <div class="pb-12">
    <PageHeader :title="t('skillsPage.title')" :description="t('skillsPage.subtitle')" compact>
      <template #badge>
        <span class="gf-badge gf-badge-muted">{{ t('skillsPage.badgeReadOnly') }}</span>
      </template>
    </PageHeader>

    <div class="grid gap-5 xl:grid-cols-[minmax(0,1fr)_280px]">
      <div class="space-y-5">
        <section class="rounded-[var(--gf-radius-box)] border border-line/70 bg-base-200/45 p-4 sm:bg-base-100 sm:p-5">
          <div class="flex flex-wrap items-start justify-between gap-3">
            <div class="flex items-start gap-3">
              <div class="flex h-10 w-10 shrink-0 items-center justify-center rounded-[var(--gf-radius-field)] bg-primary/10 text-primary">
                <Sparkles class="h-5 w-5" />
              </div>
              <div class="min-w-0">
                <h2 class="text-base font-bold text-base-content">{{ t('skillsPage.skillCardTitle') }}</h2>
                <p class="mt-1 text-sm leading-6 text-base-content/65">{{ t('skillsPage.skillCardDesc') }}</p>
              </div>
            </div>
            <div class="flex flex-wrap items-center gap-2">
              <a
                :href="props.skillMdUrl"
                target="_blank"
                rel="noopener noreferrer"
                class="gf-button gf-button-sm gf-button-ghost"
              >
                <ExternalLink class="h-3.5 w-3.5" />
                {{ t('skillsPage.openSkill') }}
              </a>
              <a
                :href="props.skillMdUrl"
                download="SKILL.md"
                class="gf-button gf-button-sm gf-button-primary"
              >
                <Download class="h-3.5 w-3.5" />
                {{ t('skillsPage.downloadSkill') }}
              </a>
            </div>
          </div>

          <div class="mt-4 space-y-3">
            <div>
              <div class="mb-1.5 flex items-center justify-between gap-2 text-xs font-medium text-base-content/65">
                <span>{{ t('skillsPage.skillUrlLabel') }}</span>
                <button
                  type="button"
                  class="inline-flex items-center gap-1 rounded px-2 py-0.5 text-xs font-medium text-primary hover:bg-primary/10"
                  @click="copyText('skillUrl', props.skillMdUrl)"
                >
                  <Check v-if="copiedKey === 'skillUrl'" class="h-3.5 w-3.5" />
                  <Copy v-else class="h-3.5 w-3.5" />
                  {{ copiedKey === 'skillUrl' ? t('skillsPage.copied') : t('skillsPage.copy') }}
                </button>
              </div>
              <pre class="overflow-x-auto rounded-[var(--gf-radius-field)] border border-line/70 bg-base-200/70 px-3 py-2 text-xs leading-5 text-base-content">{{ props.skillMdUrl }}</pre>
            </div>

            <div>
              <div class="mb-1.5 flex items-center justify-between gap-2 text-xs font-medium text-base-content/65">
                <span class="inline-flex items-center gap-1">
                  <Terminal class="h-3.5 w-3.5" />
                  {{ t('skillsPage.installCmdLabel') }}
                </span>
                <button
                  type="button"
                  class="inline-flex items-center gap-1 rounded px-2 py-0.5 text-xs font-medium text-primary hover:bg-primary/10"
                  @click="copyText('installCmd', installCommand)"
                >
                  <Check v-if="copiedKey === 'installCmd'" class="h-3.5 w-3.5" />
                  <Copy v-else class="h-3.5 w-3.5" />
                  {{ copiedKey === 'installCmd' ? t('skillsPage.copied') : t('skillsPage.copy') }}
                </button>
              </div>
              <pre class="overflow-x-auto rounded-[var(--gf-radius-field)] border border-line/70 bg-base-200/70 px-3 py-2 text-xs leading-5 text-base-content">{{ installCommand }}</pre>
            </div>
          </div>
        </section>

        <section class="rounded-[var(--gf-radius-box)] border border-line/70 bg-base-200/45 p-4 sm:bg-base-100 sm:p-5">
          <h2 class="text-sm font-semibold text-base-content">{{ t('skillsPage.endpointsTitle') }}</h2>
          <p class="mt-1 text-xs leading-5 text-base-content/60">{{ props.skillBaseUrl }}</p>

          <div class="mt-3 divide-y divide-line/60">
            <div v-for="ep in endpoints" :key="ep.key" class="flex flex-col gap-2 py-3 sm:flex-row sm:items-start sm:justify-between">
              <div class="min-w-0 flex-1">
                <div class="flex flex-wrap items-center gap-2">
                  <span class="gf-badge gf-badge-muted font-mono text-[10px]">{{ ep.method }}</span>
                  <code class="break-all font-mono text-xs font-semibold text-base-content">{{ ep.path }}</code>
                </div>
                <p class="mt-1 text-xs leading-5 text-base-content/65">{{ ep.desc }}</p>
              </div>
              <button
                type="button"
                class="inline-flex shrink-0 items-center gap-1 self-start rounded-[var(--gf-radius-field)] border border-line/70 bg-base-100 px-2.5 py-1 text-xs font-medium text-base-content/75 transition hover:border-primary/40 hover:text-primary"
                @click="copyText(ep.key, ep.url)"
              >
                <Check v-if="copiedKey === ep.key" class="h-3.5 w-3.5 text-success" />
                <Copy v-else class="h-3.5 w-3.5" />
                {{ copiedKey === ep.key ? t('skillsPage.copied') : t('skillsPage.copy') }}
              </button>
            </div>
          </div>
        </section>

        <section class="rounded-[var(--gf-radius-box)] border border-line/70 bg-base-200/45 p-4 sm:bg-base-100 sm:p-5">
          <div class="flex items-center justify-between gap-2">
            <h2 class="text-sm font-semibold text-base-content">{{ t('skillsPage.previewTitle') }}</h2>
            <button
              type="button"
              class="inline-flex items-center gap-1 rounded px-2 py-0.5 text-xs font-medium text-primary hover:bg-primary/10"
              @click="copyText('preview', props.skillPreview)"
            >
              <Check v-if="copiedKey === 'preview'" class="h-3.5 w-3.5" />
              <Copy v-else class="h-3.5 w-3.5" />
              {{ copiedKey === 'preview' ? t('skillsPage.copied') : t('skillsPage.copy') }}
            </button>
          </div>
          <pre class="mt-3 max-h-96 overflow-auto rounded-[var(--gf-radius-field)] border border-line/70 bg-base-200/70 p-3 font-mono text-xs leading-5 text-base-content/85">{{ props.skillPreview }}</pre>
        </section>
      </div>

      <aside class="space-y-3">
        <div class="rounded-[var(--gf-radius-box)] border border-line/70 bg-base-200/45 p-4 sm:bg-base-100">
          <div class="flex items-center gap-2 text-sm font-semibold text-base-content">
            <Zap class="h-4 w-4 text-primary" />
            <span>{{ t('skillsPage.whyTitle') }}</span>
          </div>
          <ul class="mt-3 space-y-2.5 text-xs leading-5 text-base-content/75">
            <li>{{ t('skillsPage.why.tokens') }}</li>
            <li>{{ t('skillsPage.why.joined') }}</li>
            <li>{{ t('skillsPage.why.readonly') }}</li>
          </ul>
        </div>
      </aside>
    </div>
  </div>
</template>
