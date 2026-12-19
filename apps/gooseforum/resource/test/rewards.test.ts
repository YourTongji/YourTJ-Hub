// @vitest-environment happy-dom
import { afterEach, describe, expect, it, vi } from 'vitest'
import { flushPromises, mount } from '@vue/test-utils'
import { ref, effectScope } from 'vue'
import RewardsPanel from '../src/site/components/RewardsPanel.vue'
import TopicHeat from '../src/site/components/TopicHeat.vue'
import { getRewards, heatTopic, orderFrame, rewardActivity } from '../src/runtime/api'
import { useRewardActivity } from '../src/runtime/reward-activity'
import { setPlanLimit, useScheduleStore } from '../src/site/composables/useScheduleStore'
import type { components } from '@gooseforum/client'

vi.mock('../src/runtime/api', () => ({
  getRewards: vi.fn(), heatTopic: vi.fn(), orderFrame: vi.fn(), rewardActivity: vi.fn(),
}))
vi.mock('vue-i18n', async importOriginal => ({ ...await importOriginal<typeof import('vue-i18n')>(), useI18n: () => ({ t: (key: string) => key }) }))

function wallet(): components['schemas']['RewardWallet'] {
  return {"eligible":true,"level":1,"experience":0,"todayXp":0,"levelFloor":0,"nextLevel":250,"planLimit":10,"stickerLimit":1000,"paused":false,"balance":350,"products":[{"sku":"frame_basic","price":100,"grantOnly":false,"available":true,"owned":false,"pending":false},{"sku":"frame_advanced","price":500,"grantOnly":false,"available":true,"owned":false,"pending":false},{"sku":"frame_sponsor","price":0,"grantOnly":true,"available":true,"owned":false,"pending":false}],"movements":[]}
}
afterEach(() => {
  vi.restoreAllMocks()
  vi.resetAllMocks()
  vi.useRealTimers()
  sessionStorage.clear()
  setPlanLimit()
})

describe('private rewards', () => {
  it('keeps sponsor and insufficient products unpurchasable and retries the same intent', async () => {
    vi.mocked(getRewards).mockResolvedValue(wallet())
    vi.mocked(orderFrame).mockRejectedValueOnce(new Error('lost')).mockResolvedValue({ status: 'delivered' })
    const wrapper = mount(RewardsPanel, { props: { owner: 7, avatarUrl: '', name: 'A', catalog: [] } })
    await flushPromises()
    expect(wrapper.findAll('[data-buy]')).toHaveLength(2)
    expect(wrapper.get('[data-buy="frame_advanced"]').attributes('disabled')).toBeDefined()
    expect(wrapper.find('[data-buy="frame_sponsor"]').exists()).toBe(false)
    await wrapper.get('[data-buy="frame_basic"]').trigger('click')
    expect(orderFrame).not.toHaveBeenCalled()
    await wrapper.get('[data-confirm]').trigger('click')
    await flushPromises()
    expect(wrapper.get('[role="alert"]').text()).toContain('rewards.uncertain')
    await wrapper.get('[data-confirm]').trigger('click')
    await flushPromises()
    const calls = vi.mocked(orderFrame).mock.calls
    expect(calls[0][0]).toEqual({ sku: 'frame_basic', requestId: expect.any(String) })
    expect(calls[0]).toEqual(calls[1])
    expect(wrapper.emitted('delivered')).toHaveLength(1)
    wrapper.unmount()
  })

  it('uses one promotion key across ambiguous retries, including remounts', async () => {
    vi.mocked(getRewards).mockResolvedValue(wallet())
    vi.mocked(heatTopic).mockRejectedValueOnce(new Error('lost')).mockResolvedValue({ status: 'booked' })
    const open = async () => {
      const wrapper = mount(TopicHeat, { props: { topicId: 19, owner: 7 } })
      await wrapper.get('[data-heat]').trigger('click')
      await flushPromises()
      return wrapper
    }
    const first = await open()
    await first.get('[data-cost="50"]').trigger('click')
    expect(heatTopic).not.toHaveBeenCalled()
    await first.get('[data-confirm]').trigger('click')
    await flushPromises()
    first.unmount()
    const second = await open()
    await second.get('[data-confirm]').trigger('click')
    await flushPromises()
    const calls = vi.mocked(heatTopic).mock.calls
    expect(calls[0][0]).toEqual({ amount: 50, topicId: 19, requestId: expect.any(String) })
    expect(calls[0]).toEqual(calls[1])
    expect(second.text()).toContain('rewards.booked')
    second.unmount()
  })

  it('sends only active authenticated observations and stops when complete', async () => {
    vi.useFakeTimers()
    vi.spyOn(document, 'hasFocus').mockReturnValue(true)
    const owner = ref(0)
    const scope = effectScope()
    vi.mocked(rewardActivity).mockResolvedValueOnce({status:'accepted'}).mockResolvedValue({status:'complete'})
    scope.run(() => useRewardActivity(() => owner.value))
    await vi.advanceTimersByTimeAsync(15000)
    expect(rewardActivity).not.toHaveBeenCalled()
    owner.value = 7
    await vi.advanceTimersByTimeAsync(16000)
    expect(rewardActivity).toHaveBeenCalledTimes(2)
    await vi.advanceTimersByTimeAsync(31000)
    expect(rewardActivity).toHaveBeenCalledTimes(2)
    owner.value = 8
    await vi.advanceTimersByTimeAsync(100)
    expect(rewardActivity).toHaveBeenCalledTimes(3)
    scope.stop()
  })

  it('keeps local plans after a downgrade', () => {
    const store = useScheduleStore()
    setPlanLimit(11)
    for (let i = store.state.plans.length; i < 11; i++) expect(store.createPlan()).not.toBeNull()
    setPlanLimit(10)
    expect(store.state.plans).toHaveLength(11)
    expect(store.createPlan()).toBeNull()
  })
})
