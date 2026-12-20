import assert from 'node:assert/strict'
import { execFileSync } from 'node:child_process'
import { readFile, mkdtemp, rm, writeFile, mkdir } from 'node:fs/promises'
import { createServer } from 'node:http'
import { tmpdir } from 'node:os'
import { resolve, sep } from 'node:path'
import { fileURLToPath } from 'node:url'
import { setTimeout as delay } from 'node:timers/promises'
import { test } from 'node:test'
import { chromium } from 'playwright'

const resource = fileURLToPath(new URL('../', import.meta.url))
const fixture = {
  component:'home.index',url:'/',version:'1',meta:{title:'Asset preload acceptance'},
  layout:{site:{name:'yourtj',description:'Fixture',brandType:'text',brandText:'yourtj'},
    viewer:{id:0,isAuthenticated:false,requiresEmailVerification:false,adminPermissions:[]},
    sidebar:{main:[{key:'custom',label:'Custom sidebar menu',url:'/custom-menu'}],resources:[],groups:[],categories:[],activeKey:'topics'},footer:{links:[],primary:[]},
    unread:{notifications:false,messages:false,moderationReports:false},posting:{maxTitleLength:80},
    theme:{enabled:false,current:'gf-light',themeColor:'#fff'},umamiEnabled:false},
  props:{sort:'latest',actualSort:'latest',tabs:[{key:'latest',active:true,url:'/?sort=latest'}],
    topics:Array.from({length:17},(_,i)=>({id:i+1,title:`Synthetic campus topic ${i+1}`,description:'Readable campus topic description. '.repeat(4),
      url:`/p/post/${i+1}`,author:{id:100+i,username:'fixture',avatarUrl:''},participants:[],categories:[],replyCount:2,likeCount:0,viewCount:1,
      activityText:'2020-10-30T09:11:42+08:00',lastUpdateTime:'2020-10-30T09:11:42+08:00',pinWeight:0,processStatus:0,contentType:0,liked:false,bookmarked:false})),
    pagination:{page:1,hasNext:false,nextUrl:''},announcement:{enabled:false,html:'',items:[]}},
}

test('initial document discovers the real Vite graph without refetching topics', async () => {
  const directory=await mkdtemp(resolve(tmpdir(),'yourtj-initial-assets-'))
  let server,browser
  try {
    await writeFile(resolve(directory, 'fixture.json'), JSON.stringify(fixture))
    try { execFileSync('go',['test','./app/http/controllers/forum/','-run','^TestResourceEntryBrowserFixture$','-count=1'],
      {cwd:resolve(resource,'..'),env:{...process.env,YOURTJ_ASSET_FIXTURE_OUTPUT:directory},stdio:'pipe'})
    } catch(error) { throw new Error(`Go asset fixture failed:\n${error.stdout?.toString().slice(-6000)||''}\n${error.stderr?.toString().slice(-6000)||''}`) }
    const head=await readFile(resolve(directory,'head.html'),'utf8')
    const home=await readFile(resolve(directory, 'home.html'), 'utf8')
    const control=home.replace(/(<div id="goose-app" aria-live="polite">)[\s\S]*?<noscript>/, '$1</div><noscript>')
    assert.notEqual(control, home)
    const preloadPaths=[...head.matchAll(/rel="modulepreload" href="([^"]+)"/g)].map(m=>m[1])
    assert.ok(preloadPaths.some(path=>/HomePage/.test(path)))
    assert.equal(preloadPaths.filter(path=>path.includes('shell-icons-')).length,1)
    assert.equal(preloadPaths.filter(path=>path.includes('site-icons-')).length,1)
    assert.equal(preloadPaths.filter(path=>path.includes('shell-primitives-')).length,1)
    const script=head.match(/type="module" src="([^"]+)"/)[1]
    server=createServer(async (request,response)=>{
      const path=new URL(request.url,'http://fixture').pathname
      if(path==='/') {
        const hints=request.url.includes('hints=1')
        response.setHeader('Content-Type','text/html')
        if (request.url.includes('paint=')) {
          response.end(request.url.includes('paint=1') ? home : control)
          return
        }
        response.end(`<!doctype html><html lang="en" data-theme="gf-light"><head><meta name="viewport" content="width=device-width,initial-scale=1">${hints?head:head.replace(/<link rel="modulepreload"[^>]*>/g,'')}</head><body><script id="goose-payload" type="application/json">${JSON.stringify(fixture)}</script><div id="goose-app"></div></body></html>`)
      } else if(path.startsWith('/assets/')) {
        await delay(80) // fixed loopback latency exposes discovery order, not a user p75 estimate
        try {
          const file=resolve(resource,'static/dist',path.slice('/assets/'.length))
          if(!file.startsWith(resolve(resource,'static/dist')+sep)) throw Error('outside fixture')
          const data=await readFile(file)
          response.setHeader('Content-Type',path.endsWith('.css')?'text/css':path.endsWith('.js')?'text/javascript':'application/octet-stream')
          response.end(data)
        }catch { response.statusCode=404;response.end() }
      }else if(path==='/api/forum/stickers') {
        response.setHeader('Content-Type','application/json');response.end(JSON.stringify({code:0,data:[]}))
      }else {response.statusCode=404;response.end()}
    })
    await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve))
    const origin=`http://127.0.0.1:${server.address().port}`
    browser=await chromium.launch()
    const results=[]
    for(const [run,hints] of Array.from({length:3},(_,run)=>[[run,false],[run,true]]).flat()) {
      const context=await browser.newContext({viewport:{width:1280,height:900},serviceWorkers:'block'})
      const page=await context.newPage();const errors=[],api=[]
      await page.addInitScript(()=>{window.__lcp=0;new PerformanceObserver(list=>{window.__lcp=list.getEntries().at(-1)?.startTime??0}).observe({type:'largest-contentful-paint',buffered:true})});
      page.on('pageerror',error=>errors.push(error.message))
      page.on('request',request=>{if(request.url().startsWith(origin+'/api/'))api.push(new URL(request.url()).pathname)})
      await page.route('**/*',route=>route.request().url().startsWith(origin)?route.continue():route.abort())
      await page.goto(origin+`/?hints=${hints?1:0}`,{waitUntil:'domcontentloaded'})
      await page.locator('a[href="/p/post/1"]').first().waitFor({state:'visible',timeout:15000})
      await page.waitForTimeout(150)
      const metrics=await page.evaluate(()=>({lcp:window.__lcp,dcl:performance.getEntriesByType('navigation')[0].domContentLoadedEventEnd,resources:performance.getEntriesByType('resource').map(r=>({path:new URL(r.name).pathname,start:r.startTime,end:r.responseEnd})),rendered:document.querySelectorAll('.gf-topic-row').length}))
      assert.deepEqual(errors,[])
      assert.ok(metrics.rendered>=17)
      assert.ok(!api.some(path=>/topic|feed|home/.test(path)),`initial feed refetched: ${api}`)
      const entry=metrics.resources.find(r=>r.path===script)
      const home=metrics.resources.find(r=>/HomePage.*\.js$/.test(r.path))
      assert.ok(entry&&home)
      if(hints) {
        assert.ok(home.start<entry.end,'home requested while entry still downloads')
        for(const path of preloadPaths) assert.equal(metrics.resources.filter(r=>r.path===path).length,1,`duplicate/missing preload ${path}`)
      } else assert.ok(home.start>=entry.end,'control must discover home after entry')
      results.push({run,hints,entry,home,lcp:metrics.lcp,dcl:metrics.dcl,rendered:metrics.rendered,api})
      await context.close()
    }
    await checkInitialFocus(browser, origin, script)
    const timings = await measureInitialHome(browser, origin, script)
    if(process.env.YOURTJ_TEST_ARTIFACTS) {
      await mkdir(process.env.YOURTJ_TEST_ARTIFACTS,{recursive:true})
      await writeFile(resolve(process.env.YOURTJ_TEST_ARTIFACTS,'home-paint.json'),JSON.stringify(timings,null,2))
      await writeFile(resolve(process.env.YOURTJ_TEST_ARTIFACTS,'built-asset-discovery.json'),JSON.stringify(results,null,2))
    }
    console.log(JSON.stringify(results))
  } finally {
    await browser?.close()
    if(server) await new Promise(resolve=>server.close(resolve))
    await rm(directory,{recursive:true,force:true})
  }
})

// A different personalized layout can remove the link the reader focused.
// Restore an equivalent brand link, but do not jump to a different topic.
async function checkInitialFocus(browser, origin, script) {
  for (const brand of [true, false]) {
    const page = await browser.newPage({ serviceWorkers: 'block' })
    const errors = []
    let release
    const hold = new Promise(resolve => { release = resolve })
    try {
      page.on('pageerror', error => errors.push(error.message))
      await page.route('**/*', async route => {
        const url = new URL(route.request().url())
        if (url.origin !== origin) return route.abort()
        if (url.pathname === script) await hold
        return route.continue()
      })
      await page.goto(origin + '/?paint=1', { waitUntil: 'commit' })
      const preview = page.locator('[data-initial-home]')
      const link = brand ? preview.locator('header a') : preview.locator('article a').first()
      if (!brand) await link.evaluate(el => { el.href = '/p/post/99999' })
      await link.focus()
      assert.ok(await link.evaluate(el => document.activeElement === el))
      release()
      await page.locator('[data-feed-view]:visible a[href="/p/post/1"]').first().waitFor()
      assert.equal(await page.evaluate(() => document.activeElement.getAttribute('href')), brand ? '/' : null)
      assert.deepEqual(errors, [])
    } finally {
      release()
      await page.close()
    }
  }
}

// Compare the same rendered document with and without its initial rows.
// The first pass holds the entry script to check ordering and keyboard focus.
// Optional additional samples load normally. Timings are diagnostic only.
async function measureInitialHome(browser, origin, script) {
  const records = []
  const images = process.env.YOURTJ_SCREENSHOT_DIR
  const trials = Number(process.env.YOURTJ_HOME_TIMING_RUNS || 0)
  assert.ok(Number.isSafeInteger(trials) && trials >= 0)
  for (let run = 0; run <= trials; run++) for (const width of [1280, 390]) {
    for (const initial of [false, true]) {
      const page = await browser.newPage({ viewport: { width, height: 900 }, serviceWorkers: 'block' })
      const api = [], errors = []
      let release
      const hold = new Promise(resolve => { release = resolve })
      try {
        page.on('pageerror', e => errors.push(e.message))
        await page.addInitScript(() => {
          window.measurements = { firstTopic: 0, lcp: 0, shift: 0 }
          new PerformanceObserver(list => {
            window.measurements.lcp = list.getEntries().at(-1).startTime
          }).observe({ type: 'largest-contentful-paint', buffered: true })
          new PerformanceObserver(list => {
            for (const item of list.getEntries()) if (!item.hadRecentInput) window.measurements.shift += item.value
          }).observe({ type: 'layout-shift', buffered: true })
          function firstTopic() {
            const link = document.querySelector('#goose-app a[href="/p/post/1"]')
            if (link?.getClientRects().length) window.measurements.firstTopic = performance.now()
            else requestAnimationFrame(firstTopic)
          }
          requestAnimationFrame(firstTopic)
        })
        await page.route('**/*', async route => {
          const url = new URL(route.request().url())
          if (url.origin !== origin) return route.abort()
          if (url.pathname.startsWith('/api/')) api.push(url.pathname)
          if (run === 0 && url.pathname === script) await hold
          return route.continue()
        })
        await page.goto(origin + '/?paint=' + Number(initial), { waitUntil: 'commit' })
        const root = page.locator('#goose-app')
        await root.waitFor({ state: 'attached' })
        const preview = root.locator('[data-initial-home]')
        if (run === 0 && initial) {
          await preview.locator('a[href="/p/post/1"]').waitFor()
          assert.equal(await preview.locator('article').count(), 12)
          assert.equal(await preview.locator('a[href="/custom-menu"]').count(), 0)
          const text = await preview.locator('article').first().innerText()
          assert.match(text, /2020-10-30/)
          assert.doesNotMatch(text, /T09:11:42/)
          assert.ok(await preview.getByText('Synthetic campus topic 1', { exact: true }).isVisible())
          assert.ok(await preview.evaluate(el => el.scrollWidth <= innerWidth))
          if (images) await page.screenshot({ path: resolve(images, `home-initial-${width}.png`) })
          await preview.locator('a[href="/p/post/1"]').focus()
        } else if (run === 0) {
          assert.equal(await root.locator('a').count(), 0)
        }
        release()
        await root.locator('[data-feed-view]:visible a[href="/p/post/1"]').first().waitFor({ timeout: 15000 })
        const observedApp = await page.evaluate(() => performance.now())
        if (initial && run === 0) assert.equal(await page.evaluate(() => document.activeElement?.getAttribute('href')), '/p/post/1')
        await page.waitForFunction(() => window.measurements.firstTopic && window.measurements.lcp, null, { timeout: 5000 })
        await page.waitForTimeout(250)
        assert.equal(await preview.count(), 0)
        assert.equal(await root.locator('[data-feed-view]:visible [data-feed-id]').count(), 17)
        assert.deepEqual(errors, [])
        assert.ok(!api.some(path => /topic|feed|home/.test(path)), `refetch: ${api}`)
        const metrics = await page.evaluate(() => ({
          ...window.measurements,
          fcp: performance.getEntriesByName('first-contentful-paint')[0]?.startTime,
        }))
        records.push({ run, width, initial, observedApp, ...metrics })
        if (run === 0 && initial && images) await page.screenshot({ path: resolve(images, `home-interactive-${width}.png`) })
      } finally {
        release()
        await page.close()
      }
    }
  }
  const noJS = await browser.newPage({ javaScriptEnabled: false })
  try {
    await noJS.route('**/*', route => new URL(route.request().url()).origin === origin ? route.continue() : route.abort())
    await noJS.goto(origin + '/?paint=1')
    assert.equal(await noJS.locator('[data-initial-home]').isVisible(), false)
    assert.equal(await noJS.locator('.gf-crawler-topic-row:visible').count(), 17)
  } finally { await noJS.close() }
  console.log('Home paint (run 0 holds entry script)', records)
  return records
}
