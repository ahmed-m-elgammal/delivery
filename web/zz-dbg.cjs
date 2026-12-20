const { chromium } = require('playwright');
const BASE = 'http://127.0.0.1:8080';
(async () => {
  const browser = await chromium.launch({ executablePath: '/usr/bin/google-chrome', args: ['--no-sandbox'] });
  const page = await browser.newPage({ viewport: { width: 1280, height: 1000 } });
  await page.goto(`${BASE}/admin/vendors/?lang=en`, { waitUntil: 'networkidle' });
  await page.waitForTimeout(1500);
  console.log('URL1', page.url());
  console.log('TEXT1', (await page.locator('body').innerText()).slice(0, 600).replace(/\n+/g, ' | '));
  const inputs = await page.locator('input').count();
  console.log('inputs', inputs);
  if (inputs >= 2) {
    await page.locator('input').nth(0).fill('demo@marketak.app');
    await page.locator('input').nth(1).fill('demo12345');
    const buttons = await page.locator('button').allInnerTexts();
    console.log('buttons', JSON.stringify(buttons));
    await page.locator('form button').last().click();
    await page.waitForTimeout(3000);
    console.log('URL2', page.url());
    console.log('TEXT2', (await page.locator('body').innerText()).slice(0, 600).replace(/\n+/g, ' | '));
  }
  await browser.close();
})().catch((e) => { console.error('FAILED', e.message); process.exit(1); });
