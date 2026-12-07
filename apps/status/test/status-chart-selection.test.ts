// @vitest-environment happy-dom
import { expect, it } from 'vitest'
import { mount } from '@vue/test-utils'
import { readFileSync } from 'node:fs'
import StatusTrafficChart from '../src/components/StatusTrafficChart.vue'
import StatusResourceChart from '../src/components/StatusResourceChart.vue'
import { i18n } from '../src/runtime/i18n'
import type { StatusSnapshot } from '../src/types'

const fixture = JSON.parse(readFileSync('test/fixtures/status-connected.json', 'utf8')).result as StatusSnapshot
const hour = (n: number) => `2026-09-14T${String(n).padStart(2, '0')}:00:00Z`
const trafficPoint = (n: number, pageviews: number) => ({ time: hour(n), pageviews, visitors: pageviews - 1 })
const sample = (n: number, cpu: number) => ({ time: hour(n), cpu, memoryPercent: 40 })
const global = { plugins: [i18n] }
function traffic(first: number, third: number, views: number) {
  return {
    ...fixture.traffic.data!,
    startAt: hour(first),
    endAt: hour(third),
    series: [trafficPoint(first, 11), trafficPoint(2, views), trafficPoint(third, 37)],
  }
}

it('keeps the focused traffic bucket by timestamp as the window advances', async () => {
  const initial = traffic(1, 3, 23)
  const wrapper = mount(StatusTrafficChart, { props: { traffic: initial, range: '24h' }, global })
  try {
    await wrapper.findAll('.chart-bucket')[1]!.trigger('focus')
    expect(wrapper.get('.chart-tooltip strong').text()).toBe('23')

    await wrapper.setProps({ traffic: { ...initial, startAt: hour(2), endAt: hour(4), series: [trafficPoint(2, 24), trafficPoint(3, 37), trafficPoint(4, 48)] } })
    expect(wrapper.get('.chart-tooltip strong').text()).toBe('24')

    await wrapper.setProps({ traffic: { ...initial, startAt: hour(3), endAt: hour(4), series: [trafficPoint(3, 37), trafficPoint(4, 48)] } })
    expect(wrapper.find('.chart-tooltip').exists()).toBe(false)

    await wrapper.setProps({ traffic: initial })
    expect(wrapper.find('.chart-tooltip').exists()).toBe(false)
  } finally { wrapper.unmount() }
})

it('keeps resource tooltip and guide on the hovered sample after history rolls', async () => {
  const initial = [sample(1, 11), sample(2, 23), sample(3, 37)]
  const wrapper = mount(StatusResourceChart, { props: { points: initial, range: '6h' }, global })
  try {
    await wrapper.findAll('.resource-point-hit')[1]!.trigger('mouseenter')
    expect(wrapper.get('.resource-tooltip strong').text()).toBe('23.0%')
    await wrapper.setProps({ points: [sample(2, 24), sample(3, 37), sample(4, 48)] })
    expect(wrapper.get('.resource-tooltip strong').text()).toBe('24.0%')
    const pointX = Number(wrapper.get('.resource-point-hit').attributes('cx'))
    expect(parseFloat((wrapper.get('.resource-guide').element as HTMLElement).style.left)).toBeCloseTo(pointX / 720 * 100)

    await wrapper.setProps({ points: [sample(3, 37), sample(4, 48)] })
    expect(wrapper.find('.resource-tooltip').exists()).toBe(false)
    expect(wrapper.find('.resource-guide').exists()).toBe(false)
    await wrapper.setProps({ points: initial })
    expect(wrapper.find('.resource-tooltip').exists()).toBe(false)
  } finally { wrapper.unmount() }
})
