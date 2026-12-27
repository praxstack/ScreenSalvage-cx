// Run with playwright-core and Chrome. The optional URL also checks production.
const { chromium } = require('playwright-core')
const assert = require('node:assert/strict')
const { pathToFileURL } = require('node:url')
const path = require('node:path')
;(async () => {
  const browser = await chromium.launch({ channel: 'chrome', headless: true })
  try {
    for (const width of [320, 390, 768, 1440]) {
      const page = await browser.newPage({viewport:{width,height:1040},reducedMotion:'reduce'})
      const errors = []
      page.on('pageerror', error => errors.push(error.message))
      await page.goto(process.argv[2] || pathToFileURL(path.resolve(__dirname, '../docs/index.html')).href)
      assert.match(await page.locator('.kicker').innerText(), /v0\.3\.1/i)
      const crop = page.locator('#crop-window')
      const cdp = await page.context().newCDPSession(page)
      async function checkAccessibleValue() {
        const {nodes} = await cdp.send('Accessibility.getFullAXTree')
        const slider = nodes.find(n => n.role.value === 'slider' && !n.ignored)
        assert(slider)
        assert(slider.description.value.includes(await describe()))
        assert(slider.description.value.includes('resize'))
        const status = nodes.find(n => n.role.value === 'status' && !n.ignored)
        assert.equal(status.properties.find(p => p.name === 'live').value.value, 'polite')
      }
      const pressed = page.locator('[data-preset][aria-pressed=true]')
      const describe = () => crop.getAttribute('aria-valuetext')
      await page.locator('[data-preset=larger]').click()
      const initial = await describe()
      assert.equal(await pressed.count(), 1)
      for (const key of ['ArrowDown','ArrowRight','ArrowUp','ArrowLeft','Alt+ArrowLeft','Alt+ArrowDown']) {
        const before = await describe()
        await crop.press(key)
        assert.notEqual(await describe(), before)
        assert.equal(await pressed.count(), 0)
        assert.match(await describe(), /^Left \d+ pixels, top \d+ pixels, width \d+ pixels, height \d+ pixels$/)
        await checkAccessibleValue()
        if (key === 'ArrowDown') {
          await page.waitForFunction(text => document.querySelector('#crop-announcement').textContent.includes(text), await describe())
          assert.match(await describe(), /top 298 pixels/)
        }
      }
      await page.locator('[data-preset=larger]').click()
      assert.equal(await describe(), initial)
      await crop.scrollIntoViewIfNeeded()
      const handle = await page.locator('.handle.se').boundingBox()
      const x=handle.x+handle.width/2, y=handle.y+handle.height/2
      await page.mouse.move(x,y)
      await page.mouse.down()
      await page.mouse.move(x-26,y-18,{steps:5})
      await page.mouse.up()
      assert.equal(await pressed.count(), 0)
      assert.notEqual(await describe(), initial)
      await checkAccessibleValue()
      assert.match(await page.locator('#demo-status').textContent(), /Custom/)
      await page.locator('[data-preset=balanced]').click()
      assert.equal(await pressed.count(), 1)
      assert.equal(await page.evaluate(()=>document.documentElement.scrollWidth-innerWidth),0)
      assert.deepEqual(errors, [])
      console.log('PASS',width,'all arrows, resize, Chrome accessibility tree, live text, custom state, preset reset, no overflow')
      await page.close()
    }
  } finally { await browser.close() }
})().catch(e=>{console.error(e);process.exitCode=1})
