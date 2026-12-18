import { createApp, h, shallowRef } from 'vue'
import App from '@/site/App.vue'
import '@/styles/resource.css'
import { readInitialPayload, updateDocumentMeta } from '@/runtime/payload'
import { installNavigation, preparePayload } from '@/runtime/router'
import { pageRequiresDocumentReload } from '@/runtime/document-boundary'
import { currentLocale, i18n } from '@/runtime/i18n'
import { hydrateFlashMessages } from '@/runtime/flash-message'
import { applySiteThemePayload, applyStoredTheme, initSystemThemeListener } from '@/runtime/site-theme'
import { applyStoredAppearanceSettings } from '@/runtime/appearance-settings'
import { installBaTouchEffect } from '@/runtime/ba-touch-effect'
import { registerAppNavigator } from '@/runtime/app-navigation'
import PayloadRouteView from '@/site/components/PayloadRouteView.vue'
import { codeHighlightDirective } from '@/runtime/code-highlight-directive'
import { mathRenderDirective } from '@/runtime/math-render-directive'
import { codeCopyDirective } from '@/runtime/code-copy-directive'
import { contentEnhancementsDirective } from '@/runtime/content-enhancements'
import { twemojiVuePlugin } from '@/runtime/twemoji'

const initialPayload = readInitialPayload()
const initialPage = await preparePayload(initialPayload)
const currentPage = shallowRef(initialPage)
const navigationEntry = typeof window !== 'undefined'
  ? performance.getEntriesByType('navigation')[0] as PerformanceNavigationTiming | undefined
  : undefined
const isReloadNavigation = navigationEntry?.type === 'reload'

document.documentElement.lang = currentLocale()
applySiteThemePayload(initialPayload.layout.theme)
applyStoredTheme()
initSystemThemeListener()
applyStoredAppearanceSettings()
installBaTouchEffect()

// 加载 Noto Serif SC（wiki/正文衬线字体）。用国内可直连的 Google Fonts 镜像
// （fonts.googleapis.cn）加速，标签带预连接；请求失败不阻塞页面渲染。
function installNotoSerifSc() {
  const preconnect = document.createElement('link')
  preconnect.rel = 'preconnect'
  preconnect.href = 'https://fonts.googleapis.cn'
  preconnect.crossOrigin = ''
  document.head.appendChild(preconnect)

  const link = document.createElement('link')
  link.rel = 'stylesheet'
  link.href = 'https://fonts.googleapis.cn/css2?family=Noto+Serif+SC:wght@400;500;600;700&display=swap'
  link.onerror = () => link.remove()
  document.head.appendChild(link)
}
installNotoSerifSc()

function needsDocumentReload(nextPage: typeof initialPage) {
  return pageRequiresDocumentReload(currentPage.value.payload, nextPage.payload)
}

function commitPage(nextPage: typeof initialPage) {
  if (needsDocumentReload(nextPage)) {
    window.location.reload()
    return
  }
  currentPage.value = nextPage
  applySiteThemePayload(nextPage.payload.layout.theme)
  updateDocumentMeta(nextPage.payload)
}

const router = installNavigation(initialPage, PayloadRouteView, commitPage, needsDocumentReload)
// 注册 SPA 导航桥：runtime 模块（如 browser-notification 通知点击）经此走 vue-router，
// 避免整页跳转；需在应用启动时注册一次。
registerAppNavigator((path) => {
  void router.push(path)
})

const app = createApp({
  setup() {
    return () => h(App, {
      page: currentPage.value,
    })
  },
})

app.use(i18n)
app.use(router)
app.use(twemojiVuePlugin)
app.directive('code-highlight', codeHighlightDirective)
app.directive('math-render', mathRenderDirective)
app.directive('code-copy', codeCopyDirective)
app.directive('content-enhancements', contentEnhancementsDirective)
await router.isReady()
// Preserve keyboard navigation if a reader tabbed into the initial HTML
// while the page modules were still loading.
const focusedLink = document.activeElement?.closest<HTMLAnchorElement>('[data-initial-home] a[href]')?.href
app.mount('#goose-app')
if (focusedLink) {
  const links = document.querySelectorAll<HTMLAnchorElement>('#goose-app a[href]')
  Array.from(links).find(link => link.href === focusedLink && link.getClientRects().length)?.focus({ preventScroll: true })
}

if (isReloadNavigation && typeof window !== 'undefined' && !window.location.hash) {
  requestAnimationFrame(() => {
    window.scrollTo({ top: 0, left: 0, behavior: 'auto' })
  })
}

hydrateFlashMessages()

window.addEventListener('goose:page', async (event) => {
  const nextPayload = event instanceof CustomEvent ? event.detail : undefined
  if (!nextPayload) return
  commitPage(await preparePayload(nextPayload))
})

// Analytics enablement is already compared on every real page navigation in
// commitPage. Idle tabs must not fetch a complete SSR page merely to poll one
// configuration bit; a navigation/reload applies configuration changes.
