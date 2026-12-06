#!/usr/bin/env node
// The token counts a vendor's allowance is charged against come from the
// provider, never from this repo. These cases pin the two shapes the provider
// uses, pin that a missing count stays missing, and check that both routes put
// the count on the wire: a draft that quietly drops `usage` would make every
// vendor's ledger a guess.

import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import assert from 'node:assert/strict';
import { modelUsage } from '../src/http.ts';

// Workers AI's text-generation shape.
assert.deepEqual(modelUsage({ response: 'ok', usage: { prompt_tokens: 198, completion_tokens: 4, total_tokens: 202 } }), {
  input: 198,
  output: 4,
});

// The chat-completions shape, which nests the same counts.
assert.deepEqual(modelUsage({ choices: [{ message: { content: 'ok' } }], usage: { prompt_tokens: 1105, completion_tokens: 2400 } }), {
  input: 1105,
  output: 2400,
});

// An OpenAI-shaped reply names them differently.
assert.deepEqual(modelUsage({ usage: { input_tokens: 7, output_tokens: 9 } }), { input: 7, output: 9 });

// Anything that is not a complete pair of counts is missing, not zero: a zero
// would let a call pass the ceiling for free.
assert.equal(modelUsage({ response: 'ok' }), null, 'a reply with no usage block reported a count');
assert.equal(modelUsage({ usage: { prompt_tokens: 198 } }), null, 'a half pair reported a count');
assert.equal(modelUsage({ usage: { prompt_tokens: -1, completion_tokens: 4 } }), null, 'a negative count was accepted');
assert.equal(modelUsage({ usage: { prompt_tokens: '198', completion_tokens: 4 } }), null, 'a string count was accepted');
assert.equal(modelUsage(null), null);
assert.equal(modelUsage('a string reply'), null);

// Both routes must carry it out. Read as text, because a route that answers 200
// without the field is the failure this checks for and no model is called here.
const here = import.meta.dirname;
for (const [file, name] of [
  ['../src/extract.ts', 'extract'],
  ['../src/translate.ts', 'translate'],
] as const) {
  const source = readFileSync(join(here, file), 'utf8');
  assert.match(source, /usage: reply\.usage/, `the ${name} route no longer returns the provider's token counts`);
}

console.log('usage: 2 shapes read, a missing or half count stays missing, both routes carry it');
