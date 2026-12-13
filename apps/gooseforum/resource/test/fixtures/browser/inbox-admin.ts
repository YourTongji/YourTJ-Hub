import { h } from 'vue'
import { createMemoryHistory, createRouter, RouterView } from 'vue-router'
import { createBrowserApp } from './create-app'
import { i18n, setLocale } from '../../../src/runtime/i18n'
import { configureAdminAccess, AdminPermission } from '../../../src/admin/runtime/access'
import InboxMailPage from '../../../src/admin/pages/management/inbox/InboxMailPage.vue'
import '../../../src/admin/styles/admin.css'

const query = new URLSearchParams(location.search)
document.documentElement.dataset.theme = query.get('theme') || 'gf-light'
await setLocale((query.get('lang') || 'en') as 'zh' | 'en' | 'ja' | 'de')
configureAdminAccess([query.get('role') === 'publisher' ? AdminPermission.SiteManager : AdminPermission.Admin])
const payload = { layout: { viewer: { id: 7 } } }
const router = createRouter({ history: createMemoryHistory(), routes: [{ path: '/', component: InboxMailPage, props: { payload } }] })
await router.push('/')
createBrowserApp({ render: () => h(RouterView) }).use(i18n).use(router).mount('#app')
