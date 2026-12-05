// Throwaway probe: ask the extraction model for one band per row, so the crop
// idea can be measured before any of it is built. Not part of the worker.
import { readFileSync } from 'node:fs';
import { EXTRACT_PROMPT } from '../src/config.ts';

const ACCOUNT = process.env.CLOUDFLARE_ACCOUNT_ID ?? '';
const TOKEN = process.env.CLOUDFLARE_API_TOKEN ?? '';
const image = readFileSync(new URL('./fixtures/real/opa-page1.jpg', import.meta.url));

const prompt = `${EXTRACT_PROMPT}

THIS PASS, one addition: add a second key "bands" next to "rows": one integer per row, in the same order as rows, saying which tenth of the page height that row is printed in. 0 is the top tenth, 9 is the bottom tenth. Use only 0 to 9.`;
const body = {
  messages: [{
    role: 'user',
    content: [
      { type: 'text', text: prompt },
      { type: 'image_url', image_url: { url: `data:image/jpeg;base64,${image.toString('base64')}` } },
    ],
  }],
  max_tokens: 4096,
};
const response = await fetch(
  `https://api.cloudflare.com/client/v4/accounts/${ACCOUNT}/ai/run/@cf/mistralai/mistral-small-3.1-24b-instruct`,
  { method: 'POST', headers: { Authorization: `Bearer ${TOKEN}`, 'content-type': 'application/json' }, body: JSON.stringify(body) },
);
const json = await response.json();
console.log(`probe http ${response.status} success=${json?.success}`);
const text = json?.result?.response ?? '';
console.log('---REPLY-START---');
console.log(typeof text === 'string' ? text : JSON.stringify(text));
console.log('---REPLY-END---');
