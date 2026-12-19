<script setup lang="ts">
import { computed, onMounted, ref } from 'vue'
import { useI18n } from 'vue-i18n'
import { RefreshCw } from '@lucide/vue'
import type { components, DecorationStyle } from '@gooseforum/client'
import { getRewards, orderFrame } from '@/runtime/api'
import { levelLabel, receiptLabel } from '@/runtime/reward-labels'
import { createUuidV4 } from '@/runtime/uuid'
import UserAvatar from './UserAvatar.vue'

type Wallet = components['schemas']['RewardWallet']
type Order = components['schemas']['OrderFrameInput']
type Product = Wallet['products'][number]
defineProps<{ owner: number; avatarUrl: string; name: string; catalog: DecorationStyle[] }>()
const emit = defineEmits<{ delivered: [] }>()
const { t } = useI18n()
const wallet = ref<Wallet>()
const loading = ref(false)
const sending = ref(false)
const error = ref('')
const message = ref('')
const choice = ref<{ order: Order; price: number }>()
const labels = { frame_basic: 'basic', frame_advanced: 'advanced', frame_sponsor: 'supporter' }
const kinds: Record<string, string> = {
  registration: 'registration', check_in: 'checkIn', topic: 'topic', reply: 'reply',
  course: 'course', wiki: 'wiki', report: 'report', opening: 'opening', compensation: 'compensation',
  heat: 'heat', heat_share: 'heatShare', purchase: 'purchase', refund: 'refund', withdraw: 'withdraw',
}
const progress = computed(() => {
  const w = wallet.value
  if (!w?.nextLevel) return 100
  return Math.min(100, Math.max(0, (w.experience - w.levelFloor) / (w.nextLevel - w.levelFloor) * 100))
})
async function refresh() {
  if (loading.value) return
  loading.value = true
  error.value = ''
  try {
    wallet.value = await getRewards()
  } catch {
    error.value = t('rewards.loadFailed')
  } finally {
    loading.value = false
  }
}
function choose(product: Product) {
  if (product.sku === 'frame_sponsor' || choice.value) return
  message.value = ''
  error.value = ''
  choice.value = { order: { sku: product.sku, requestId: createUuidV4() }, price: product.price }
}
async function submit() {
  if (!choice.value || sending.value) return
  sending.value = true
  error.value = ''
  try {
    const result = await orderFrame(choice.value.order)
    choice.value = undefined
    if (result.status === 'delivered') emit('delivered')
    message.value = t(receiptLabel(result.status))
    await refresh()
  } catch {
    error.value = t('rewards.uncertain')
  } finally {
    sending.value = false
  }
}
onMounted(refresh)
</script>

<template>
  <section class="mt-4 min-w-0 space-y-3 border-t border-line pt-4 text-sm" data-rewards>
    <div class="flex items-center justify-between gap-2">
      <h3 class="font-semibold">{{ t('rewards.title') }}</h3>
      <button type="button" class="gf-button gf-button-sm gf-button-ghost" :disabled="loading || sending || !!choice" :aria-label="t('rewards.refresh')" @click="refresh">
        <RefreshCw class="size-4" :class="{ 'animate-spin': loading }" aria-hidden="true" />
      </button>
    </div>
    <p v-if="wallet && !wallet.eligible" role="status">{{ t('rewards.inactive') }}</p>
    <template v-else-if="wallet">
      <div class="space-y-2 rounded-xl bg-primary/5 p-3">
        <div class="flex flex-wrap items-center justify-between gap-1">
          <strong class="text-primary">Lv.{{ wallet.level }} · {{ t(levelLabel(wallet.level)) }}</strong>
          <span class="text-xs font-medium tabular-nums">{{ t('rewards.today', { n: wallet.todayXp }) }}</span>
        </div>
        <div role="progressbar" :aria-label="t('rewards.level')" :aria-valuenow="Math.round(progress)" class="h-2 overflow-hidden rounded-full bg-primary/15">
          <div class="h-full rounded-full bg-primary" :style="{ width: progress + '%' }" />
        </div>
        <div class="flex flex-wrap justify-between gap-1 text-xs tabular-nums">
          <span>{{ wallet.experience }} XP</span>
          <span>{{ wallet.nextLevel ? t('rewards.next', { n: wallet.nextLevel - wallet.experience }) : t('rewards.max') }}</span>
        </div>
        <p class="text-xs leading-5 text-base-content/70">{{ t('rewards.limits', { plans: wallet.planLimit, stickers: wallet.stickerLimit }) }}</p>
      </div>
      <div class="flex flex-wrap items-center justify-between gap-2">
        <h4 class="font-medium">{{ t('rewards.frames') }}</h4>
        <span class="text-xs">{{ t('rewards.wallet') }} <strong class="text-base tabular-nums">{{ wallet.balance }}</strong></span>
      </div>
      <p v-if="wallet.paused" role="status">{{ t('rewards.paused') }}</p>
      <ul class="divide-y divide-line">
        <li v-for="item in wallet.products" :key="item.sku" class="flex items-center gap-3 py-2.5">
          <UserAvatar :frame="catalog.find(style => style.code === item.sku && style.isEnabled)" :src="avatarUrl" :alt="name" class="size-10 shrink-0 rounded-full" img-class="rounded-full" />
          <div class="min-w-0 grow break-words">
            <p class="font-medium">{{ t(`rewards.${labels[item.sku]}`) }}</p>
            <span class="text-xs text-base-content/65">{{ item.grantOnly ? t('rewards.grantOnly') : t('rewards.amount', { n: item.price }) }}</span>
          </div>
          <span v-if="!item.available || item.pending || item.owned" class="max-w-[40%] text-end text-xs font-medium">
            {{ t(!item.available ? 'rewards.unavailable' : item.pending ? 'rewards.pending' : 'rewards.owned') }}
          </span>
          <button v-else-if="!item.grantOnly" type="button" :data-buy="item.sku" class="gf-button gf-button-sm gf-button-secondary shrink-0" :disabled="loading || !!choice || sending || wallet.paused || item.price > wallet.balance" @click="choose(item)">
            {{ t('rewards.buy') }}
          </button>
        </li>
      </ul>
      <div v-if="choice" class="space-y-3 rounded-lg border border-line p-3">
        <p>{{ t('rewards.purchaseQuestion', { n: choice.price, name: t(`rewards.${labels[choice.order.sku]}`) }) }}</p>
        <div class="flex flex-wrap gap-2">
          <button type="button" class="gf-button gf-button-md gf-button-primary" :disabled="sending" data-confirm @click="submit">{{ t(error ? 'rewards.retry' : 'rewards.confirm') }}</button>
          <button type="button" class="gf-button gf-button-md gf-button-secondary" :disabled="sending" @click="choice = undefined; error = ''">{{ t('rewards.cancel') }}</button>
        </div>
      </div>
      <p v-if="message" role="status" class="text-primary">{{ message }}</p>
      <details class="text-xs">
        <summary class="cursor-pointer py-2 font-medium">{{ t('rewards.recent') }}</summary>
        <p v-if="!wallet.movements.length" class="text-base-content/60">{{ t('rewards.empty') }}</p>
        <ul v-else class="divide-y divide-line">
          <li v-for="(row, i) in wallet.movements" :key="i" class="flex items-center gap-2 py-2 tabular-nums">
            <time class="text-base-content/65">{{ row.day }}</time>
            <span class="min-w-0 grow break-words">{{ t(`rewards.${kinds[row.kind] ?? 'adjustment'}`) }}</span>
            <strong :class="{ 'text-primary': row.delta > 0 }">{{ row.delta > 0 ? '+' : '' }}{{ row.delta }}</strong>
          </li>
        </ul>
      </details>
    </template>
    <p v-if="error" role="alert" class="text-error">{{ error }}</p>
  </section>
</template>
