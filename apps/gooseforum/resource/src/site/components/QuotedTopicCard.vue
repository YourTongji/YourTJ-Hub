<script setup lang="ts">
import QuestionBadge from '@/site/components/QuestionBadge.vue'
import { computed } from 'vue'
import { useI18n } from 'vue-i18n'
import { EyeOff, X } from '@lucide/vue'
import type { QuotedTopicPayload } from '@gooseforum/client'
import { timeAgo } from '@/runtime/format'
import { userDisplayName } from '@/runtime/private-notes'
import UserAvatar from '@/site/components/UserAvatar.vue'
import UserNickname from '@/site/components/UserNickname.vue'
import PersonaTag from '@/site/components/PersonaTag.vue'
import StickerText from '@/site/components/StickerText.vue'
import { hasRenderableStickerText } from '@/site/utils/sticker-token'

const props = withDefaults(defineProps<{
  quotedTopic: QuotedTopicPayload
  removable?: boolean
  interactive?: boolean
  stickerUrls?: Map<string, string>
}>(), {
  removable: false,
  interactive: true,
  stickerUrls: () => new Map<string, string>(),
})

const emit = defineEmits<{
  remove: []
}>()

const { t } = useI18n()

const quotedHref = computed(() => {
  if (props.quotedTopic.unavailable) return ''
  return props.quotedTopic.url || (props.quotedTopic.id > 0 ? `/p/post/${props.quotedTopic.id}` : '')
})

const clickable = computed(() => props.interactive && !props.removable && !props.quotedTopic.unavailable && Boolean(quotedHref.value))
const thumbnailUrl = computed(() => (props.quotedTopic.images ?? []).find(Boolean) || '')
const showDescription = computed(() => hasRenderableStickerText(props.quotedTopic.description ?? '', props.stickerUrls))
const author = computed(() => props.quotedTopic.author)
</script>

<template>
  <div
    v-if="quotedTopic.unavailable"
    data-test="quoted-topic-unavailable"
    class="gf-quoted-topic-card flex items-center justify-between gap-2 rounded-xl border border-line/80 bg-base-200/40 px-3 py-2.5 text-xs text-base-content/55"
  >
    <span class="inline-flex min-w-0 items-center gap-2">
      <EyeOff class="h-3.5 w-3.5 shrink-0" aria-hidden="true" />
      <span class="truncate">{{ t('topic.quoteUnavailable') }}</span>
    </span>
    <button
      v-if="removable"
      type="button"
      data-test="quoted-topic-remove"
      class="inline-flex h-6 w-6 shrink-0 items-center justify-center rounded-full text-base-content/55 transition-colors hover:bg-base-300/70 hover:text-base-content"
      :title="t('topic.removeQuote')"
      :aria-label="t('topic.removeQuote')"
      @click.stop.prevent="emit('remove')"
    >
      <X class="h-3.5 w-3.5" />
    </button>
  </div>

  <component
    :is="clickable ? 'a' : 'div'"
    v-else
    :href="clickable ? quotedHref : undefined"
    data-test="quoted-topic-card"
    class="gf-quoted-topic-card relative block rounded-xl border border-line/80 bg-base-200/35 p-3 text-left transition-colors"
    :class="clickable ? 'cursor-pointer hover:border-primary/30 hover:bg-base-200/60 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-primary/50' : ''"
    @click="clickable ? $event.stopPropagation() : undefined"
  >
    <div class="flex items-center justify-between gap-2">
      <div class="flex min-w-0 flex-1 items-center gap-1.5 text-xs">
        <UserAvatar
          v-if="author"
          :frame="author.decoration?.avatarFrame"
          :src="author.avatarUrl"
          :alt="author.username"
          :badge="author.wornBadge"
          class="h-5 w-5 shrink-0 rounded-full ring-1 ring-line"
        />
        <span v-if="author" class="min-w-0 truncate font-semibold text-base-content">
          <UserNickname :style-definition="author.decoration?.nicknameStyle">{{ userDisplayName(author.id, author.username, author.nickname) }}</UserNickname>
        </span>
        <PersonaTag v-if="author?.publicUid" />
        <QuestionBadge v-if="quotedTopic.contentType === 1 && quotedTopic.solved" solved />
        <template v-if="quotedTopic.createdAt">
          <span class="text-base-content/40" aria-hidden="true">·</span>
          <time class="shrink-0 text-base-content/55">{{ timeAgo(quotedTopic.createdAt) }}</time>
        </template>
      </div>
      <button
        v-if="removable"
        type="button"
        data-test="quoted-topic-remove"
        class="inline-flex h-6 w-6 shrink-0 items-center justify-center rounded-full text-base-content/55 transition-colors hover:bg-base-300/70 hover:text-base-content"
        :title="t('topic.removeQuote')"
        :aria-label="t('topic.removeQuote')"
        @click.stop.prevent="emit('remove')"
      >
        <X class="h-3.5 w-3.5" />
      </button>
    </div>

    <div class="mt-1.5 flex items-start gap-3">
      <div class="min-w-0 flex-1">
        <p
          v-if="quotedTopic.title"
          class="line-clamp-1 text-sm font-semibold leading-5 text-base-content"
        >
          <TwemojiText :text="quotedTopic.title" />
        </p>
        <p
          v-if="showDescription"
          class="mt-0.5 line-clamp-2 text-xs leading-5 text-base-content/65"
        >
          <StickerText :content="quotedTopic.description ?? ''" :sticker-urls="stickerUrls" />
        </p>
      </div>
      <img
        v-if="thumbnailUrl"
        :src="thumbnailUrl"
        :alt="quotedTopic.title || ''"
        loading="lazy"
        decoding="async"
        class="h-14 w-14 shrink-0 rounded-lg object-cover ring-1 ring-black/5 [data-theme='gf-dark']:ring-white/10"
      />
    </div>
  </component>
</template>
