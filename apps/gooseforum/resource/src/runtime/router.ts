import { activeForYouSession, forYouSessionLost, historySessionKey, isForYou, restoreForYouSession, saveForYouSession, saveSessionAnchor, sessionAnchor, restoreFeedAnchor, lostForYouPage } from './for-you-sessions'
import { beginFeedDetail, endFeedDetail, feedRequestHeaders, resetFeedAccount, feedAccountRevision, StaleFeedAccountError } from './feed-telemetry'
import { useNavigationState } from './navigation-state'
import { homeFeedNavigation } from './home-feed-navigation'
import { resolvePageComponent } from './page-registry'
import { createGooseClient } from '@gooseforum/client'
import type { Component } from 'vue'
import type { PagePayload } from '@gooseforum/client'
import { createRouter, createWebHistory, isNavigationFailure, type Router } from 'vue-router'

const client = createGooseClient()

// Payloads are prepared by a single catch-all route. Page components cannot
// rely on per-route leave guards because the matched route stays the same.
// Document callbacks run synchronously inside the approved editor snapshot scope.
type PageLeaveApproval = false | ((leaveDocument?: () => void) => boolean)
const pageLeaveGuards = new WeakMap<Router, () => PageLeaveApproval | Promise<PageLeaveApproval>>()

export function registerPageLeaveGuard(router: Router, guard: () => PageLeaveApproval | Promise<PageLeaveApproval>) {
  pageLeaveGuards.set(router, guard)
  return () => {
    if (pageLeaveGuards.get(router) === guard) pageLeaveGuards.delete(router)
  }
}

export interface PreparedPage {
  payload: PagePayload
  component: Component
}

export function pageRequiresDocumentReload(current: PreparedPage, next: PreparedPage): boolean {
  const from = current.payload.component
  const to = next.payload.component
  // Unload public scripts before mounting a private campus page, and clear
  // private data from page memory when leaving it.
  const campusBoundary = from !== to && (from === 'campus.home' || to === 'campus.home')
  return campusBoundary || current.payload.layout.umamiEnabled !== next.payload.layout.umamiEnabled
}

export function installNavigation(initialPage: PreparedPage, routeComponent: Component, onPage: (page: PreparedPage) => void, requiresDocumentReload?: (page: PreparedPage) => boolean): Router {
  resetFeedAccount(initialPage.payload.layout?.viewer?.id ?? 0)
  const navigation = useNavigationState()
  let committedPosition = window.history.state?.position
  let restoringKey = ""
  let initialNavigation = true
  let navigationSequence = 0
  const pagesByRoute = new Map<string, { page: PreparedPage; feedRequest?: number }>()

  const router = createRouter({
    history: createWebHistory(),
    routes: [
      {
        path: '/:pathMatch(.*)*',
        component: routeComponent,
      },
    ],
    scrollBehavior(to, _from, savedPosition) {
      // The atlas owns its camera and uses the hash for an OSM feature ID,
      // rather than a document anchor or a scroll position.
      if (to.path === '/map') return false
      return new Promise((resolve) => {
        requestAnimationFrame(() => {
          if (restoringKey) {
            restoreFeedAnchor(sessionAnchor(restoringKey))
            restoringKey = ''
            resolve(false)
            return
          }
          if (savedPosition) {
            resolve(savedPosition)
            return
          }
          if (to.hash) {
            resolve({
              el: decodeURIComponent(to.hash),
              top: 0,
            })
            return
          }
          resolve({ top: 0 })
        })
      })
    },
  })

  router.beforeEach(async (to, from) => {
    const sequence = ++navigationSequence
    if (initialNavigation) {
      initialNavigation = false
      pagesByRoute.set(to.fullPath, { page: initialPage })
      return true
    }

    const leaveGuard = pageLeaveGuards.get(router)
    // Saving can change the destination payload, so defer the page request
    // until the editor has accepted navigation and any draft write has settled.
    const canCommitLeave = leaveGuard ? await leaveGuard() : (leaveDocument?: () => void) => {
      leaveDocument?.()
      return true
    }
    const canCommitNavigation = (leaveDocument?: () => void) =>
      sequence === navigationSequence && canCommitLeave !== false && canCommitLeave(leaveDocument)

    // During a history traversal the browser already shows the target URL.
    // Keep the existing history path; aborting it while a reload starts can
    // roll the browser back out of the target entry.
    const targetPosition = window.history.state?.position
    const isHistoryTraversal = targetPosition != null && targetPosition !== committedPosition
    const switchDocument = () => canCommitNavigation(() => window.location.assign(to.fullPath))
    if (!canCommitNavigation()) return false

    // Permissions-Policy belongs to the document, so crossing the atlas boundary
    // must load a new document (including programmatic and history navigation).
    const changingMapPrivacy = to.path === '/map' && from.path === '/map' &&
      (to.query.mine === '1') !== (from.query.mine === '1')
    if ((to.path === '/map') !== (from.path === '/map') || changingMapPrivacy) {
      if (isHistoryTraversal) window.location.assign(to.fullPath)
      else switchDocument()
      return false
    }

    saveSessionAnchor()
    if (isHistoryTraversal) {
      const key = historySessionKey(targetPosition)
      const restored = restoreForYouSession(key)
      if (restored && restored.payload.url === to.fullPath) {
        endFeedDetail()
        homeFeedNavigation.cancel()
        restoringKey = key
        pagesByRoute.set(to.fullPath, { page: restored })
        return true
      }
      if (to.path === '/' && (to.query.sort === 'for_you' || window.history.state?.gooseForYou)) {
        // An evicted history entry must not silently start another batch.
        const lost = lostForYouPage(to.fullPath)
        if (lost) {
          endFeedDetail()
          homeFeedNavigation.cancel()
          pagesByRoute.set(to.fullPath, { page: lost })
          return true
        }
      }
    }
    const isHomeFeedNavigation = from.path === '/' && to.path === '/'
    const feedRequest = isHomeFeedNavigation ? homeFeedNavigation.begin(to.fullPath) : undefined
    if (!isHomeFeedNavigation) {
      homeFeedNavigation.cancel()
      navigation.setNavigating(true)
    }
    const url = new URL(to.fullPath, window.location.origin)
    try {
      const page = await getPreparedPage(url)
      // The original page is still editable during the request. Do not discard
      // input that arrived after the user approved leaving.
      if (!canCommitNavigation()) return false
      // A document boundary must not commit the SPA URL or mount the target.
      if (!isHistoryTraversal && requiresDocumentReload?.(page)) {
        if (feedRequest !== undefined) homeFeedNavigation.complete(feedRequest)
        switchDocument()
        return false
      }
      pagesByRoute.set(to.fullPath, { page, feedRequest })
      return true
    } catch (error) {
      if (error instanceof StaleFeedAccountError) return false
      if (feedRequest !== undefined) {
        homeFeedNavigation.fail(feedRequest, to.fullPath)
        return false
      }
      // A failed page fetch may reload the document only while its navigation is current.
      if (isHistoryTraversal) {
        if (canCommitNavigation()) window.location.href = url.toString()
      } else switchDocument()
      return false
    }
  })

  router.afterEach((_to, _from, failure) => {
    const isHomeFeedNavigation = _from.path === '/' && _to.path === '/'
    if (failure && isNavigationFailure(failure)) {
      pagesByRoute.delete(_to.fullPath)
      if (!isHomeFeedNavigation) navigation.setNavigating(false)
      return
    }
    const result = pagesByRoute.get(_to.fullPath)
    pagesByRoute.delete(_to.fullPath)
    if (result) {
      if (result.feedRequest !== undefined) homeFeedNavigation.complete(result.feedRequest)
      committedPosition = window.history.state?.position
      if (isForYou(result.page.payload)) {
        window.history.replaceState({ ...window.history.state, gooseForYou: true }, "")
        const key = historySessionKey(committedPosition)
        forYouSessionLost.value = Boolean((result.page.payload.props as import("@gooseforum/client").HomeProps).sessionLost)
        saveForYouSession(key, result.page)
        activeForYouSession.value = key
      } else { activeForYouSession.value = ''; forYouSessionLost.value = false }
      onPage(result.page)
    }
    if (!isHomeFeedNavigation) navigation.setNavigating(false)
  })

  document.addEventListener('click', async (event) => {
    if (window.location.pathname === '/map') return
    if (event.defaultPrevented || event.button !== 0) return
    if (event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return

    const link = (event.target as Element | null)?.closest<HTMLAnchorElement>('a[href]')
    if (!link || link.target === '_blank' || link.hasAttribute('download')) return

    const url = new URL(link.href)
    if (url.origin !== window.location.origin || !isRoutablePath(url.pathname)) return

    event.preventDefault()
    const targetPath = `${url.pathname}${url.search}${url.hash}`
    try {
      await navigateTo(targetPath, window.location.pathname)
    } catch {
      window.location.href = url.toString()
    }
  })

  return router

  // ---- 首页 ↔ Wiki 过场动画（机制对齐 codrops/PageFlipLayout 的 PageTurn）----
  // 侧栏在两种模式间整体切换（导航树 ↔ wiki 树），瞬时跳变突兀；
  // 用 View Transitions API 做「纸页盖入」过场。仅首页↔wiki 导航触发，
  // 其余导航保持原样；不支持 API 时退化为普通跳转。
  async function navigateTo(targetPath: string, fromPath: string) {
    if (!isHomeWikiTransition(fromPath, targetPath) || typeof document.startViewTransition !== 'function') {
      await router.push(targetPath)
      return
    }
    const root = document.documentElement
    const toPathname = new URL(targetPath, window.location.origin).pathname
    // 方向语义：去 wiki = 向前翻（纸页从右缘盖入）；回首页 = 向后翻（从左缘盖入）。
    root.classList.add('gf-page-flip', isWikiPath(toPathname) ? 'gf-page-flip--next' : 'gf-page-flip--prev')
    try {
      const transition = document.startViewTransition(async () => {
        await router.push(targetPath)
      })
      await transition.finished.catch(() => {})
    } finally {
      root.classList.remove('gf-page-flip', 'gf-page-flip--next', 'gf-page-flip--prev')
    }
  }
}

function isHomePath(path: string) {
  return path === '/' || path === ''
}

function isWikiPath(path: string) {
  return path === '/wiki' || path.startsWith('/wiki/')
}

function isHomeWikiTransition(fromPath: string, toPath: string) {
  const to = new URL(toPath, window.location.origin)
  return (isHomePath(fromPath) && isWikiPath(to.pathname)) || (isWikiPath(fromPath) && isHomePath(to.pathname))
}

async function getPreparedPage(url: URL): Promise<PreparedPage> {
  return preparePayload(await fetchPage(url))
}

export async function fetchPage(url: URL, prefetch = false): Promise<PagePayload> {
 const revision = feedAccountRevision()
 const payload = await client.pages.fetch(url, {headers: { ...feedRequestHeaders(url), ...(prefetch ? {'X-Goose-Prefetch': '1'} : {}) }})
 if (revision !== feedAccountRevision()) throw new StaleFeedAccountError("feed account changed")
 resetFeedAccount(payload.layout?.viewer?.id ?? 0)
 if (!prefetch && payload.component === 'topic.detail') {
 const match = url.pathname.match(/^\/p\/post\/(\d+)/)
 if (match) beginFeedDetail(Number(match[1]))
 } else if (!prefetch) endFeedDetail()
 return payload
}

export async function preparePayload(payload: PagePayload): Promise<PreparedPage> {
  const component = await resolvePageComponent(payload.component)
  if (!component) {
    throw new Error(`Unknown page component: ${payload.component}`)
  }
  return { payload, component }
}

function isRoutablePath(pathname: string) {
  if (pathname === '/map') return false
  if (
    pathname.startsWith('/api') ||
    pathname.startsWith('/admin') ||
    pathname.startsWith('/assets') ||
    pathname.startsWith('/static') ||
    pathname.startsWith('/file')
  ) {
    return false
  }
  if (pathname === '/robots.txt' || pathname === '/sitemap.xml' || pathname === '/rss.xml') {
    return false
  }
  return !/\.[a-z0-9]+$/i.test(pathname)
}
