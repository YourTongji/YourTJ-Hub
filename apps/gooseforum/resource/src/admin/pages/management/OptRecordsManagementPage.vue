<script setup lang="ts">import { adminText } from '@/admin/runtime/i18n-text'

import { onMounted, ref } from 'vue'
import { RefreshCw } from '@lucide/vue'
import { i18n } from '@/runtime/i18n'
import { BasicPage } from '@/admin/components/global-layout'
import { Badge } from '@/admin/components/ui/badge'
import { Button } from '@/admin/components/ui/button'
import { getOptRecordList } from '@/admin/runtime/api'
import type { AdminOptRecord, AdminPayload, ManageHomeProps } from '@/admin/types'
import ManagementTable from './ManagementTable.vue'

const props = defineProps<{
  payload: AdminPayload<ManageHomeProps>
}>()

const rows = ref<AdminOptRecord[]>([])
const loading = ref(false)
const error = ref('')
const page = ref(1)
const pageSize = ref(20)
const total = ref(0)

const columns = ['ID', adminText('k0036'), adminText('k0037'), adminText('k0038'), adminText('k0039'), adminText('k003a'), adminText('k003b')]

const optTypeCodeMap: Record<number, string> = {
  0: 'editUser',
  1: 'editTopic',
  2: 'editCategory',
  3: 'revealCourseReviewAuthor',
  4: 'createCourse',
  5: 'updateCourse',
  6: 'deleteCourse',
  7: 'updateReview',
  8: 'deleteReview',
  9: 'syncPk',
  10: 'exportData',
  11: 'revealPostAuthor',
  12: 'materializePk',
  13: 'reviewSticker',
  14: 'manageStickerMarket',
  15: 'manageInboxCampaign',
}

const targetTypeCodeMap: Record<number, string> = {
  0: 'system',
  1: 'user',
  2: 'topic',
  3: 'docProject',
  4: 'docVersion',
  5: 'docContent',
  6: 'category',
  7: 'courseReview',
  8: 'course',
  9: 'post',
  10: 'sticker',
}

const optInfoMessageKeyMap: Record<string, string> = {
  'admin.opt.inbox.campaign': 'mailControl.log',
  'admin.opt.user.updated': 'adminOptLog.messages.userUpdated',
  'admin.opt.topic.statusChanged': 'adminOptLog.messages.topicStatusChanged',
  'admin.opt.topic.pinWeightChanged': 'adminOptLog.messages.topicPinWeightChanged',
  'admin.opt.topic.categoriesChanged': 'adminOptLog.messages.topicCategoriesChanged',
  'admin.opt.topic.deleted': 'adminOptLog.messages.topicDeleted',
  'moderator.opt.topic.statusChanged': 'adminOptLog.messages.moderatorTopicStatusChanged',
  'admin.opt.category.moderatorAdded': 'adminOptLog.messages.categoryModeratorAdded',
  'admin.opt.category.moderatorRemoved': 'adminOptLog.messages.categoryModeratorRemoved',
  'admin.opt.data.exported': 'adminOptLog.messages.dataExported',
  'admin.opt.data.exported.download': 'adminOptLog.messages.dataExportDownloaded',
  'admin.opt.pk.materialized': 'adminOptLog.messages.pkMaterialized',
  'admin.opt.pk.synced': 'adminOptLog.messages.pkSynced',
  'admin.opt.agent.created': 'adminOptLog.messages.agentCreated',
  'admin.opt.agent.updated': 'adminOptLog.messages.agentUpdated',
  'admin.opt.agent.tokenRotated': 'adminOptLog.messages.agentTokenRotated',
  'admin.opt.agent.disabled': 'adminOptLog.messages.agentDisabled',
  'admin.opt.agent.webhookConfigured': 'adminOptLog.messages.agentWebhookConfigured',
  'admin.opt.agent.webhookRedelivered': 'adminOptLog.messages.agentWebhookRedelivered',
  'admin.opt.agent.webhookSecretRotated': 'adminOptLog.messages.agentWebhookSecretRotated',
  'admin.opt.agent.webhookTestQueued': 'adminOptLog.messages.agentWebhookTestQueued',
  'admin.opt.agent.interactionReplayed': 'adminOptLog.messages.agentInteractionReplayed',
  'course.created': 'adminOptLog.messages.courseCreated',
  'course.updated': 'adminOptLog.messages.courseUpdated',
  'course.deleted': 'adminOptLog.messages.courseDeleted',
  'course.merged': 'adminOptLog.messages.courseMerged',
  'course.mergeUndone': 'adminOptLog.messages.courseMergeUndone',
  'course.relation.created': 'adminOptLog.messages.courseRelationCreated',
  'course.relation.approved': 'adminOptLog.messages.courseRelationApproved',
  'course.relation.ignored': 'adminOptLog.messages.courseRelationIgnored',
  'course.relation.resetted': 'adminOptLog.messages.courseRelationReset',
  'review.updated': 'adminOptLog.messages.reviewUpdated',
  'review.deleted': 'adminOptLog.messages.reviewDeleted',
  'review.identityRevealed': 'adminOptLog.messages.reviewIdentityRevealed',
  'post.identityRevealed': 'adminOptLog.messages.postIdentityRevealed',
  'admin.opt.stickerMarket.synced': 'adminOptLog.messages.stickerMarketSynced',
  'admin.opt.stickerMarket.imported': 'adminOptLog.messages.stickerMarketImported',
  'admin.opt.stickerMarket.published': 'adminOptLog.messages.stickerMarketPublished',
  'admin.opt.stickerMarket.hidden': 'adminOptLog.messages.stickerMarketHidden',
  'admin.opt.stickerMarket.stickerDisabled': 'adminOptLog.messages.stickerMarketStickerDisabled',
  'admin.opt.stickerMarket.stickerEnabled': 'adminOptLog.messages.stickerMarketStickerEnabled',
  'admin.opt.stickerMarket.stickerRenamed': 'adminOptLog.messages.stickerMarketStickerRenamed',
  'admin.opt.stickerMarket.created': 'adminOptLog.messages.stickerMarketCreated',
  'admin.opt.stickerMarket.uploaded': 'adminOptLog.messages.stickerMarketUploaded',
}

// Review decisions share one code; the approve flag picks the wording.
const reviewDecisionKeys: Record<string, [string, string]> = {
  'admin.opt.review.topic': ['adminOptLog.messages.reviewTopicApproved', 'adminOptLog.messages.reviewTopicRejected'],
  'admin.opt.review.post': ['adminOptLog.messages.reviewPostApproved', 'adminOptLog.messages.reviewPostRejected'],
  'admin.opt.review.sticker': ['adminOptLog.messages.reviewStickerApproved', 'adminOptLog.messages.reviewStickerRejected'],
}

function pageResultSize(result: { pageSize?: number, size?: number }) {
  return result.pageSize || result.size || pageSize.value
}

async function loadRecords() {
  loading.value = true
  error.value = ''
  try {
    const result = await getOptRecordList({ page: page.value, pageSize: pageSize.value })
    rows.value = result.list || []
    total.value = result.total || 0
    page.value = result.page + 1
    pageSize.value = pageResultSize(result)
  } catch (err) {
    error.value = err instanceof Error ? err.message : adminText('k0013')
  } finally {
    loading.value = false
  }
}

function updatePage(value: number) {
  page.value = value
  void loadRecords()
}

function updatePageSize(value: number) {
  pageSize.value = value
  page.value = 1
  void loadRecords()
}

function optTypeName(value: number) {
  const code = optTypeCodeMap[value]
  const key = code ? `adminOptLog.optType.${code}` : ''
  return key && i18n.global.te(key) ? i18n.global.t(key) : adminText('k00aj', { value })
}

function targetTypeName(value: number) {
  const code = targetTypeCodeMap[value]
  const key = code ? `adminOptLog.targetType.${code}` : ''
  return key && i18n.global.te(key) ? i18n.global.t(key) : adminText('k00ak', { value })
}

function normalizeParam(value: unknown) {
  if (Array.isArray(value)) return value.join(', ')
  if (value === undefined || value === null) return ''
  return String(value)
}

function localizeOptParams(params: Record<string, unknown>) {
  const next: Record<string, unknown> = {}
  for (const [key, value] of Object.entries(params)) {
    next[key] = normalizeParam(value)
  }

  const status = typeof params.status === 'string' ? params.status : ''
  if (status) {
    const statusKey = `adminOptLog.status.${status}`
    next.status = i18n.global.te(statusKey) ? i18n.global.t(statusKey) : status
  }

  const changedFields = Array.isArray(params.changes)
    ? params.changes
      .map((item) => {
        const field = String(item)
        const fieldKey = `adminOptLog.userField.${field}`
        return i18n.global.te(fieldKey) ? i18n.global.t(fieldKey) : field
      })
      .join(', ')
    : ''
  if (changedFields) next.changedFields = changedFields

  return next
}

function tryParseOptInfo(value: string) {
  if (!value || value[0] !== '{') return undefined
  try {
    const parsed = JSON.parse(value) as { messageCode?: unknown, params?: unknown }
    if (typeof parsed.messageCode !== 'string') return undefined
    return {
      messageCode: parsed.messageCode,
      params: parsed.params && typeof parsed.params === 'object' && !Array.isArray(parsed.params)
        ? parsed.params as Record<string, unknown>
        : {},
    }
  } catch {
    return undefined
  }
}

function optInfoText(item: AdminOptRecord) {
  const payload = item.optInfoPayload || tryParseOptInfo(item.optInfo)
  if (!payload?.messageCode) return item.optInfo || '-'

  if (payload.messageCode === 'admin.opt.inbox.campaign') {
    const params = localizeOptParams(payload.params || {})
    const action = `mailControl.${params.action}`
    if (i18n.global.te(action)) params.action = i18n.global.t(action)
    return i18n.global.t('mailControl.log', params)
  }
  const decision = reviewDecisionKeys[payload.messageCode]
  const key = decision ? decision[payload.params?.approve === true ? 0 : 1] : optInfoMessageKeyMap[payload.messageCode]
  if (!key || !i18n.global.te(key)) return item.optInfo || payload.messageCode
  return i18n.global.t(key, localizeOptParams(payload.params || {}))
}

function hashes(item: AdminOptRecord) {
  const info = item.optInfoPayload || tryParseOptInfo(item.optInfo)
  return [info?.params?.beforeHash, info?.params?.afterHash].map(v => v || '—').join(' → ')
}

function formatTime(value: string) {
  if (!value) return '-'
  const date = new Date(value)
  if (Number.isNaN(date.getTime())) return value
  return date.toLocaleString('zh-CN', { hour12: false })
}

onMounted(loadRecords)
</script>

<template>
  <BasicPage :title="adminText('k007c')" :description="adminText('k007d')" sticky>
    <template #actions>
      <Button variant="outline" size="sm" type="button" :disabled="loading" @click="loadRecords">
        <RefreshCw class="size-4" :class="loading ? 'animate-spin' : ''" />
        {{ adminText('k004q') }}
      </Button>
    </template>

      <ManagementTable
        :columns="columns"
        :loading="loading && rows.length === 0"
        :error="error"
        :empty-text="adminText('k007e')"
        :total="total"
        :page="page"
        :page-size="pageSize"
        @retry="loadRecords"
        @update:page="updatePage"
        @update:page-size="updatePageSize"
      >
        <tr v-if="rows.length === 0">
          <td :colspan="columns.length" class="h-28 px-4 text-center text-muted-foreground">{{ adminText('k007e') }}</td>
        </tr>
        <tr v-for="item in rows" v-else :key="item.id" class="transition-colors hover:bg-muted/35">
          <td class="px-4 py-3 font-mono text-xs text-muted-foreground">{{ item.id }}</td>
          <td class="px-4 py-3 font-mono text-xs">{{ item.optUserId || '-' }}</td>
          <td class="px-4 py-3">
            <Badge variant="secondary">{{ optTypeName(item.optType) }}</Badge>
          </td>
          <td class="px-4 py-3 text-muted-foreground">{{ targetTypeName(item.targetType) }}</td>
          <td class="px-4 py-3 font-mono text-xs text-muted-foreground">{{ item.targetId || '-' }}</td>
          <td class="max-w-xl px-4 py-3">
            <details v-if="item.optType === 15" class="break-words">
              <summary class="cursor-pointer">{{ optInfoText(item) }}</summary>
              <p class="mt-2 text-xs text-muted-foreground">{{ i18n.global.t('mailControl.hashes') }}</p>
              <code class="break-all text-xs">{{ hashes(item) }}</code>
            </details>
            <div v-else class="line-clamp-2 text-foreground">{{ optInfoText(item) }}</div>
          </td>
          <td class="whitespace-nowrap px-4 py-3 text-muted-foreground">{{ formatTime(item.createdAt) }}</td>
        </tr>
      </ManagementTable>
    </BasicPage>
</template>
