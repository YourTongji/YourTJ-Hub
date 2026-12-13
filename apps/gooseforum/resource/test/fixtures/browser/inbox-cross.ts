import { h, nextTick, shallowRef } from 'vue'
import {
  readInboxClaim, readInboxMailId, readInboxPage, shouldOpenInboxPopup, type InboxMailContent,
} from '@gooseforum/client'
import { createBrowserApp } from './create-app'
import { i18n, setLocale } from '../../../src/runtime/i18n'
import InboxMessageBody from '../../../src/components/InboxMessageBody.vue'
import '../../../src/styles/resource.css'

await setLocale('zh')
const content = shallowRef<InboxMailContent>()
createBrowserApp({
  render() {
    const view = content.value
    if (!view) return null
    return h('main', { class: 'min-h-screen bg-base-100 p-4 text-base-content' }, [
      h('h1', { class: 'mb-4 text-xl font-bold' }, view.message.title),
      h(InboxMessageBody, { message: view.message }),
      h('ul', { class: 'mt-6' }, view.attachments.map(a =>
        h('li', { class: 'flex justify-between border-t border-line py-3' },
          [h('span', a.name), h('span', a.status)]))),
    ])
  },
}).use(i18n).mount('#app')

// Use the actual client decoders and renderer. The test owns only the HTTP
// transport and minimal surrounding layout until the mailbox screen lands.
async function call({ token, op, body }: { token: string, op: string, body: object }) {
  const response = await fetch('/api/inbox-mail/' + op, {
    method: 'POST', headers: { Authorization: 'Bearer ' + token, 'Content-Type': 'application/json' },
    body: JSON.stringify(body), redirect: 'error',
  })
  const raw = await response.text()
  if (!response.ok || raw.includes('inert-payload')) throw Error(op + ' invalid response ' + response.status)
  const { result, code } = JSON.parse(raw)
  if (code !== 0) throw Error(op + ' failed')
  switch (op) {
    case 'popup-candidate':
      return { available: result.available, deliveryId: result.available ? readInboxMailId(result.deliveryId) : null }
    case 'popup-action':
      return { changed: result.changed, open: shouldOpenInboxPopup(result), state: result.state }
    case 'list': {
      const items = readInboxPage(result).items
      if (items.length !== 1) throw Error('Unexpected mailbox size')
      return { id: items[0].deliveryId, read: items[0].isRead }
    }
    case 'read':
      return { changed: result.changed }
    case 'detail': {
      const view: InboxMailContent = result
      content.value = view
      await nextTick()
      return {
        id: readInboxMailId(view.item.deliveryId), read: view.item.isRead, state: view.item.claimState,
        claimable: view.item.claimable, statuses: view.attachments.map(a => a.status),
      }
    }
    case 'claim-all': {
      const claim = readInboxClaim(result)
      return {
        id: claim.deliveryId, state: claim.claimState, claimable: claim.claimable,
        statuses: claim.attachments.map(a => a.status),
      }
    }
    default: throw Error('Unexpected operation')
  }
}
Object.assign(window, { inboxCall: call })
