import { h } from 'vue'
import { createBrowserApp } from './create-app'
import DecorationEditor from '../../../src/site/components/DecorationEditor.vue'
import TopicHeat from '../../../src/site/components/TopicHeat.vue'
import { i18n, setLocale } from '../../../src/runtime/i18n'
import '../../../src/styles/resource.css'
const params = new URLSearchParams(location.search)
await setLocale(params.get('lang') === 'de' ? 'de' : 'zh')
document.documentElement.dataset.theme = params.get('theme') || 'gf-light'
createBrowserApp({
  render: () => h('main', { class: 'mx-auto max-w-lg bg-base-100 p-4 text-base-content' }, [
    h(TopicHeat, { owner: 42, topicId: 17 }),
    h(DecorationEditor, { rewardsOwner: 42, avatarUrl: '/assets/test/fixtures/browser/topic-feed-art.svg', name: '同济同学' }),
  ]),
}).use(i18n).mount('#app')
