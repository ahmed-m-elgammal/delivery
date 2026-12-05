// What these prove: the price gate is still wired the way the workflow promises.
// No model, no network, no account — this reads .github/workflows/workers-deploy.yml
// and checks the invocation, because the gate cannot observe its own configuration.
//
// Why this exists: the workflow file used to be in the strict path list, so a
// change to this workflow was judged by a vision-model reading it cannot affect,
// while the thing that actually decides whether the gate runs — this step's own
// command line — had nothing watching it. Removing the file from the list closed
// the first problem; this test closes the second.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const here = dirname(fileURLToPath(import.meta.url));
const WORKFLOW = readFileSync(join(here, '../../../.github/workflows/workers-deploy.yml'), 'utf8');

/** The block of a named step: from its `- name:` to the next step or group. */
function step(name: string): string {
  const start = WORKFLOW.indexOf(`- name: ${name}`);
  assert.notEqual(start, -1, `step "${name}" is gone from the workflow`);
  const rest = WORKFLOW.slice(start + 1);
  const next = rest.search(/\n {6}- name: |\n {4}- name: /);
  return next === -1 ? rest : rest.slice(0, next);
}

const photoReport = step('extract the real menu photos');

assert.match(photoReport, /node test\/photo-report\.mjs/, 'the real-photo step no longer runs photo-report.mjs');
assert.match(photoReport, /--truth \.\.\/\.\.\/web\/tests\/fixtures\/menus\/opa-truth\.json/, 'the gate no longer compares against the committed truth file');
assert.match(photoReport, /--image test\/fixtures\/real\/opa-page1\.jpg/, 'page 1 is no longer read');
assert.match(photoReport, /--image test\/fixtures\/real\/opa-page2\.jpg/, 'page 2 is no longer read');
assert.match(photoReport, /\$strict/, 'the strictness variable is no longer passed to the gate');

// No model call on a push to main: that tree was proved by the pull request
// that produced it, and re-proving it spends the daily allowance vendors share.
// If this condition is removed, every push to main costs about seven model calls
// again, and nothing else in the file would say so.
assert.match(photoReport, /if: github\.event_name != 'push'/, 'the real-photo step calls the model on push to main again');

const proveStep = step('prove both routes on a menu image');
assert.match(proveStep, /if: github\.event_name != 'push'/, 'the route proof calls the model on push to main again');

const qualityGate = step('gate on extraction quality');
assert.match(qualityGate, /github\.event_name != 'push'/, 'the quality gate calls the model on push to main again');

// The preview deploy and the production deploy still run on every push: what is
// skipped is the model call, not the deploy.
assert.doesNotMatch(step('deploy the preview worker'), /github\.event_name != 'push'/, 'the preview deploy is now skipped on push');
assert.doesNotMatch(step('deploy production, with no public address'), /github\.event_name != 'push'/, 'the production deploy is now skipped on push');

// The strictness switch must be decided by the extractor's own paths, and this
// workflow must not be one of them: nothing in this file chooses the model, the
// prompt or the images the gate reads, so it cannot move what the model does.
const diffLine = WORKFLOW.split('\n').find((line) => line.includes('diff --name-only'));
assert.ok(diffLine, 'the path check that decides --strict is gone');
assert.match(diffLine!, /-- workers\/menu-ai/, 'the extractor is no longer in the strict path list');
assert.match(diffLine!, /web\/tests\/fixtures\/menus/, 'the truth fixtures are no longer in the strict path list');
assert.doesNotMatch(diffLine!, /workers-deploy\.yml/, 'this workflow is back in the strict path list; it cannot affect what the model does, so a workflow change would wait on a model reading');

// And the model itself must stay out of the workflow, or the argument above is
// false: a workflow edit could then change the model the gate exercises.
const modelLines = WORKFLOW.split('\n').filter((line) => /@cf\/|EXTRACT_MODEL|TRANSLATE_MODEL/.test(line) && !line.trimStart().startsWith('#'));
for (const line of modelLines) {
  assert.match(line, /llama-3\.2-11b-vision-instruct/, `the workflow names a model other than the one-time licence call: ${line.trim()}`);
}

console.log('gate wiring: 15 checks passed');
