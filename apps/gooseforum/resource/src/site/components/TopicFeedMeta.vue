<script setup lang="ts">
import { computed } from 'vue'
import UserNickname from '@/site/components/UserNickname.vue'
import PersonaTag from './PersonaTag.vue'
import { authorURL } from '@/runtime/anonymous-identity'
import { userDisplayName } from '@/runtime/private-notes'
import { BookOpen, Eye, HelpCircle, MessageSquare, Pin, Repeat2, Sparkles } from '@lucide/vue'
import { useI18n } from 'vue-i18n'
import { formatNumber, timeAgo } from '@/runtime/format'
import QuotedTopicCard from '@/site/components/QuotedTopicCard.vue'
import UserAvatar from '@/site/components/UserAvatar.vue'
import StickerText from '@/site/components/StickerText.vue'
import { feedReasonKey } from '@/site/utils/feed-reason'
import { hasRenderableStickerText } from '@/site/utils/sticker-token'
import type { TopicPayload } from '@gooseforum/client'

const props = withDefaults(defineProps<{
  topic: TopicPayload
  compact?: boolean
  showCategories?: boolean
  showHot?: boolean
  showPinned?: boolean
  showStats?: boolean
  showQuote?: boolean
  stickerUrls?: Map<string, string>
}>(), {
  compact: false,
  showCategories: true,
  showHot: true,
  showPinned: true,
  showStats: true,
  showQuote: true,
  stickerUrls: () => new Map<string, string>(),
})

// 只含未解析表情的摘要不留下空段落。
const showDescription = computed(() => hasRenderableStickerText(props.topic.description ?? '', props.stickerUrls))

const { t } = useI18n()
const feedReason = (reason?: string | null) => { const key = feedReasonKey(reason); return key ? t(key) : '' }
</script>

<template>
  <div class="min-w-0">
    <div class="flex items-center gap-2.5">
      <UserAvatar :frame="topic.author.decoration?.avatarFrame"
        :src="topic.author.avatarUrl"
        :alt="topic.author.username"
        :badge="topic.author.wornBadge"
        class="h-8 w-8 shrink-0 rounded-full ring-2 ring-primary/20"
      />
      <div class="min-w-0 flex-1">
        <div class="flex flex-wrap items-center gap-x-2 gap-y-0.5">
          <span class="inline-flex max-w-full min-w-0 items-center gap-1.5 text-sm font-semibold leading-5 text-base-content">
            <span class="min-w-0 truncate"><UserNickname :style-definition="topic.author.decoration?.nicknameStyle">{{ userDisplayName(topic.author.id, topic.author.username, topic.author.nickname) }}</UserNickname></span>
            <PersonaTag v-if="topic.author.publicUid" />
            <span
              v-if="!topic.title && !topic.description && topic.unseen"
              class="unread-meta-dot inline-block h-2 w-2 shrink-0 rounded-full bg-primary"
              aria-hidden="true"
            />
          </span>
          <span class="text-xs leading-5 text-base-content/55">
            {{ timeAgo(topic.lastUpdateTime) }}<template v-if="feedReason(topic.feedReason)"
              ><span aria-hidden="true"> · </span><span class="font-medium text-base-content/70" data-test="feed-reason">{{ feedReason(topic.feedReason) }}</span></template>
          </span>
        </div>
        <div class="mt-1 flex min-w-0 flex-wrap items-center gap-1.5">
          <!-- Content type badge -->
          <span v-if="topic.contentType === 1" class="inline-flex h-5 shrink-0 items-center gap-1 whitespace-nowrap rounded-full bg-success/15 px-1.5 text-[11px] font-semibold text-success">
            <HelpCircle class="h-3 w-3" />
            <span>{{ t('publish.contentTypes.question') }}</span>
          </span>
          <span v-else-if="topic.contentType === 2" class="inline-flex h-5 shrink-0 items-center gap-1 whitespace-nowrap rounded-full bg-purple-500/15 px-1.5 text-[11px] font-semibold text-purple-600 dark:text-purple-400">
            <Sparkles class="h-3 w-3" />
            <span>{{ t('publish.contentTypes.thought') }}</span>
          </span>
          <span v-else-if="topic.contentType === 3" class="inline-flex h-5 shrink-0 items-center gap-1 whitespace-nowrap rounded-full bg-amber-500/15 px-1.5 text-[11px] font-semibold text-amber-600 dark:text-amber-400">
            <BookOpen class="h-3 w-3" />
            <span>{{ t('publish.contentTypes.article') }}</span>
          </span>
          <a
            v-for="category in showCategories ? topic.categories : []"
            :key="category.id"
            :href="category.url"
            class="gf-topic-chip"
          >
            <span class="h-1.5 w-1.5 rounded-full" :style="{ backgroundColor: category.color }" />
            {{ category.name }}
          </a>
          <span
            v-if="showHot && topic.viewCount > 500"
            class="inline-flex h-5 shrink-0 items-center gap-1 whitespace-nowrap rounded-full bg-warning/10 px-1.5 text-[11px] font-semibold text-warning"
          >
            <Sparkles class="h-3 w-3" /> hot
          </span>
        </div>
      </div>
      <span v-if="topic.processStatus === 2" class="inline-flex shrink-0 whitespace-nowrap rounded bg-warning/15 px-2 py-0.5 text-xs text-warning">{{ t('topic.pendingReviewBadge') }}</span>
      <Pin
        v-if="showPinned && topic.pinWeight > 0"
        class="mt-0.5 h-4 w-4 shrink-0 rotate-45 text-error"
        :aria-label="t('topicList.pinned')"
      />
    </div>

    <h3
      v-if="topic.title"
      class="mt-3 line-clamp-2 font-semibold text-base-content transition-colors group-hover:text-primary"
      :class="compact ? 'text-[15px] leading-6' : 'text-base leading-7'"
    >
      <TwemojiText :text="topic.title" />
      <span
        v-if="topic.unseen"
        class="ml-1.5 inline-block h-2 w-2 shrink-0 rounded-full bg-primary align-middle"
        aria-hidden="true"
      />
    </h3>
    <p
      v-if="showDescription"
      :class="!topic.title && topic.unseen
        ? 'mt-1.5 flex min-w-0 flex-nowrap items-start gap-1.5 text-sm leading-6 text-base-content/55'
        : 'mt-1.5 line-clamp-2 text-sm leading-6 text-base-content/55'"
    >
      <template v-if="!topic.title && topic.unseen">
        <span class="min-w-0 flex-1 line-clamp-2"><StickerText :content="topic.description ?? ''" :sticker-urls="stickerUrls" /></span>
        <span class="mt-2 inline-block h-2 w-2 shrink-0 rounded-full bg-primary" aria-hidden="true" />
      </template>
      <template v-else><StickerText :content="topic.description ?? ''" :sticker-urls="stickerUrls" /></template>
    </p>

    <slot name="media" />

    <QuotedTopicCard
      v-if="showQuote && topic.quotedTopic"
      :quoted-topic="topic.quotedTopic"
      :sticker-urls="stickerUrls"
      class="mt-2.5"
    />

    <div v-if="showStats" class="mt-3 flex items-center gap-1 border-t border-line/70 pt-2.5 text-xs text-base-content/55">
      <span
        class="inline-flex h-7 items-center gap-1.5 rounded-md px-2"
        :title="t('topicList.columns.replies') + ': ' + formatNumber(topic.replyCount)"
      >
        <MessageSquare class="h-4 w-4" />
        <span class="tabular-nums">{{ formatNumber(topic.replyCount) }}</span>
      </span>
      <span
        class="inline-flex h-7 items-center gap-1.5 rounded-md px-2"
        :title="t('topic.repost') + ': ' + formatNumber(topic.repostCount ?? 0)"
      >
        <Repeat2 class="h-4 w-4" />
        <span class="tabular-nums">{{ formatNumber(topic.repostCount ?? 0) }}</span>
      </span>
      <span class="inline-flex h-7 items-center gap-1.5 rounded-md px-2" :title="t('topicList.columns.views')">
        <Eye class="h-4 w-4" />
        <span class="tabular-nums">{{ formatNumber(topic.viewCount) }}</span>
      </span>
      <span class="ml-auto inline-flex h-7 items-center rounded-md px-2 tabular-nums">
        {{ timeAgo(topic.lastUpdateTime) }}
      </span>
    </div>
  </div>
</template>
