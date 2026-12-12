// @vitest-environment happy-dom
import { readFileSync } from 'node:fs'
import { mount } from '@vue/test-utils'
import { expect, it } from 'vitest'
import { readInboxBlock, type InboxMessageView } from '@gooseforum/client'
import { i18n } from '../src/runtime/i18n'
import InboxMessageBody from '../src/components/InboxMessageBody.vue'

const fixture: InboxMessageView = JSON.parse(
  readFileSync('../../../packages/api-contract/fixtures/inbox-message-preview.json', 'utf8'),
).result

it('renders the shared preview as prose and typed cards', () => {
  const view = mount(InboxMessageBody, {
    global: { plugins: [i18n] },
    props: { message: fixture, attachmentNames: { welcome: '校园纪念章' } },
  })
  expect(view.get('strong').text()).toBe('你好')
  expect(view.get('img').attributes('src')).toBe('/file/img/map.png')
  expect(view.text()).toContain('welcome_2026')
  expect(view.get('li').text()).toBe('校园纪念章')
  expect(view.get('a').attributes('href')).toBe('/topics/12')
  expect(view.get('a').text()).toBe('查看指南')
  view.unmount()
})

it('does not expose unknown payloads or turn malformed actions into links', () => {
  for (const url of ['//example.org', '/\\example.org', '/%2Fexample.org', 'javascript:void(0)']) {
    expect(readInboxBlock({ type: 'action_card', payload: { label: 'test', url } })).toEqual({ type: 'unsupported' })
  }
  const blocks = [
    readInboxBlock({ type: 'future', payload: { html: '<iframe>private</iframe>' } }),
    readInboxBlock({ type: 'reward_bundle', payload: { attachmentKeys: [null] } }),
  ]
  const view = mount(InboxMessageBody, { global: { plugins: [i18n] }, props: { message: { ...fixture, blocks } } })
  expect(view.find('a,iframe').exists()).toBe(false)
  expect(view.text()).not.toContain('private')
  expect(view.text()).toContain(i18n.global.t('inboxMail.unsupported'))
  view.unmount()
})
