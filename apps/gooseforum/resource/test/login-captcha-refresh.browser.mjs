import assert from 'node:assert/strict'
import { before, after, test } from 'node:test'
import { fileURLToPath } from 'node:url'
import { mkdir } from 'node:fs/promises'
import { chromium } from 'playwright'
import { createServer } from 'vite'
let server,browser,origin
before(async()=>{server=await createServer({root:fileURLToPath(new URL('../',import.meta.url)),server:{host:'127.0.0.1',port:0,open:false}});await server.listen();origin=`http://127.0.0.1:${server.httpServer.address().port}`;browser=await chromium.launch()})
after(async()=>{await browser?.close();await server?.close()})
const image=(id)=>`data:image/svg+xml;base64,${Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="112" height="40"><rect width="112" height="40" fill="#ddd"/><text x="12" y="29" font-size="24" fill="#222">${id}421</text></svg>`).toString('base64')}`
for(const lang of ['zh','en','ja','de']) for(const width of [320,1280]) for(const theme of ['gf-light','gf-dark']) test(`captcha refresh ${lang} ${width} ${theme}`,async()=>{
 const page=await browser.newPage({viewport:{width,height:950}})
 let calls=0,failNext=false,holdNext=false,held
 const errors=[]
 page.on('pageerror',error=>errors.push(error.message))
 const respond=(route,id)=>route.fulfill({json:{code:0,result:{captchaId:`challenge-${id}`,captchaImg:image(id)}}})
 try{
 await page.route('**/static/pic/brand-default*.webp', route => {
  const name = new URL(route.request().url()).pathname.split('/').pop()
  assert.ok(['brand-default.webp','brand-default-dark.webp'].includes(name))
  return route.fulfill({ path:fileURLToPath(new URL(`../static/pic/${name}`, import.meta.url)), contentType:'image/webp' })
 })
 await page.route('**/api/auth/passkey/status',route=>route.fulfill({json:{code:0,result:{enabled:false}}}))
 await page.route('**/api/get-captcha*',async route=>{
  const id=++calls
  if(holdNext){holdNext=false;held={route,id};return}
  if(failNext){failNext=false;return route.fulfill({json:{code:1,messageCode:'common.operationFailed',result:null}})}
  return respond(route,id)
 })
 await page.goto(`${origin}/assets/test/fixtures/browser/tongji-login.html?lang=${lang}&theme=${theme}`)
 const captcha=page.locator('img.gf-captcha-image')
 const input=page.locator('form input[aria-label]:not([type="password"])')
 const refresh=page.locator('button[aria-busy]')
 await captcha.waitFor()
 await input.fill('OLD-CODE')
 holdNext=true;await refresh.click()
 await page.waitForFunction(()=>document.querySelector('button[aria-busy]')?.getAttribute('aria-busy')==='true')
 assert.equal(await refresh.isDisabled(),true)
 assert.equal(await page.locator('form button[type="submit"]').first().isDisabled(),true)
 assert.equal(await input.inputValue(),'OLD-CODE')
 while(!held) await new Promise(resolve=>setTimeout(resolve,5))
 await respond(held.route,held.id);held=undefined
 await page.waitForFunction(()=>document.querySelector('button[aria-busy]')?.getAttribute('aria-busy')==='false')
 assert.equal(await input.inputValue(),'')
 await input.fill('KEEP-CODE');failNext=true;await refresh.click()
 await page.locator('#auth-captcha-error').waitFor()
 assert.equal(await input.inputValue(),'KEEP-CODE')
 assert.equal(await captcha.getAttribute('src'),image(2))
 assert.equal(await input.getAttribute('aria-describedby'),'auth-captcha-error')
 assert.ok(await refresh.getAttribute('aria-label'))
 assert.equal(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth),true)
 await page.evaluate(() => document.fonts.ready)
 await page.waitForFunction(() => [...document.images].every(image => image.complete && image.naturalWidth > 0))
 if(process.env.YOURTJ_TEST_ARTIFACTS){await mkdir(process.env.YOURTJ_TEST_ARTIFACTS,{recursive:true});await page.screenshot({path:`${process.env.YOURTJ_TEST_ARTIFACTS}/captcha-${lang}-${width}-${theme}.png`,fullPage:true})}
 await refresh.click();await page.locator('#auth-captcha-error').waitFor({state:'detached'})
 assert.equal(await input.inputValue(),'')
 holdNext=true;await refresh.click()
 while(!held) await new Promise(resolve=>setTimeout(resolve,5))
 await page.locator('.gf-segmented-item').nth(1).click()
 await page.waitForFunction(expected=>document.querySelector('img.gf-captcha-image')?.getAttribute('src')===expected,image(6))
 await respond(held.route,held.id);held=undefined
 await page.waitForLoadState('networkidle')
 assert.equal(await captcha.getAttribute('src'),image(6))
 assert.deepEqual(errors,[])
 }finally{await page.close()}
})

for (const failure of ['offline', '503']) {
  test(`registration can recover from a captcha ${failure} without losing form input`, async () => {
    const page = await browser.newPage({ locale: 'en-US', viewport: { width: 375, height: 850 } })
    const path = '/login?register=true'
    const payload = {
      component: 'auth.login', url: path, version: '1', meta: { title: 'Registration' },
      layout: {
        site: { name: 'yourtj', brandType: 'text' }, viewer: { id: 0, isAuthenticated: false },
        sidebar: { main: [], resources: [], groups: [], categories: [] }, footer: { links: [], primary: [] },
        unread: {}, posting: {}, theme: { current: 'gf-light' },
      },
      props: { initialMode: 'register', allowedDomains: [], captchaRequired: true, termsOfServiceEnabled: true },
    }
    let reads = 0
    const writes = []
    try {
      await page.route('**/*', async route => {
        const url = new URL(route.request().url())
        if (url.origin !== origin) return route.abort()
        if (route.request().method() !== 'GET') {
          writes.push(url.pathname)
          return route.abort()
        }
        if (url.pathname === '/login') {
          return route.fulfill({ contentType: 'text/html', body: `<!doctype html><html><head>
            <meta name="viewport" content="width=device-width, initial-scale=1"></head><body>
            <script type="application/json" id="goose-payload">${JSON.stringify(payload)}</script>
            <div id="goose-app"></div><script type="module" src="/assets/src/site/main.ts"></script></body></html>` })
        }
        if (url.pathname === '/api/get-captcha') {
          reads++
          if (reads === 1 || reads === 3) return failure === 'offline'
            ? route.abort('internetdisconnected')
            : route.fulfill({ status: 503, contentType: 'text/plain', body: 'Temporarily unavailable' })
          return route.fulfill({ json: { code: 0, result: { captchaId: `fixture-${reads}`, captchaImg: image(reads) } } })
        }
        // Keep the first failure on the Chinese fallback until the English catalog arrives.
        if (url.pathname.endsWith('/src/locales/en.ts')) {
          await page.locator('#auth-captcha-error').getByRole('button', { name: '刷新验证码' }).waitFor()
        }
        if (url.pathname.startsWith('/assets/')) return route.continue()
        return route.fulfill({ status: 404 })
      })
      await page.goto(origin + path)
      const form = page.locator('form').filter({ has: page.locator('#register-email') })
      const captcha = form.getByRole('textbox', { name: 'Captcha', exact: true })
      const refresh = form.getByRole('button', { name: 'Refresh captcha' })
      const username = form.locator('[autocomplete="username"]')
      const email = form.locator('#register-email')
      const passwords = form.locator('[autocomplete="new-password"]')
      const alert = page.locator('#auth-captcha-error')
      const retry = alert.getByRole('button', { name: 'Refresh captcha' })
      const submit = form.getByRole('button', { name: 'Create account' })
      await retry.waitFor()
      assert.match(await alert.innerText(), /Failed to load captcha/)
      assert.equal(await form.locator('img.gf-captcha-image').count(), 0)
      assert.ok(await submit.isDisabled())
      await username.fill('fixture_reader')
      await email.fill('reader@example.test')
      for (const field of await passwords.all()) await field.fill('FixturePass123')
      await form.getByRole('checkbox').check()
      await retry.click()
      await alert.waitFor({ state: 'detached' })
      await captcha.fill('old answer')
      await refresh.click()

      await alert.waitFor()
      assert.match(await alert.innerText(), /Failed to load captcha/)
      assert.equal(await captcha.inputValue(), 'old answer')
      assert.equal(await form.locator('img.gf-captcha-image').getAttribute('src'), image(2))
      await retry.click()
      await alert.waitFor({ state: 'detached' })
      assert.equal(await form.locator('img.gf-captcha-image').getAttribute('src'), image(4))
      assert.equal(await captcha.inputValue(), '')
      assert.equal(await username.inputValue(), 'fixture_reader')
      assert.equal(await email.inputValue(), 'reader@example.test')
      for (const field of await passwords.all()) assert.equal(await field.inputValue(), 'FixturePass123')
      assert.ok(await form.getByRole('checkbox').isChecked())
      assert.ok(await submit.isEnabled())
      assert.equal(reads, 4)
      assert.deepEqual(writes, [])
    } finally { await page.close() }
  })
}
