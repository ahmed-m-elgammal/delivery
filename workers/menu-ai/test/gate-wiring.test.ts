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
import { readFileSync, readdirSync, statSync } from 'node:fs';
import { dirname, join, relative, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const here = dirname(fileURLToPath(import.meta.url));
const REPO = join(here, '../../..');
const WORKFLOW = readFileSync(join(REPO, '.github/workflows/workers-deploy.yml'), 'utf8');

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
// Scoped to the photo step's own block: the reach step above also diffs paths,
// and the two lists answer different questions. Strict decides whether a bad
// reading fails the build; reach decides whether the model runs at all.
const diffLine = photoReport.split('\n').find((line) => line.includes('diff --name-only'));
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

// A pull request that cannot reach the model must not call it. "Cannot reach"
// is a claim about the import graph, so the graph is what this checks.
const reachStep = step('decide whether this change can reach the model');
const reachLine = reachStep.split('\n').find((line) => line.includes('diff --name-only'));
assert.ok(reachLine, 'the reach decision no longer looks at the diff');
assert.match(reachLine!, /-- .*workers\/menu-ai/, 'the reach condition no longer covers the worker');
assert.match(reachLine!, /-- .*web\/tests\/fixtures\/menus/, 'the reach condition no longer covers the truth fixtures');
// The worker does not import this file, but this file decides whether and how
// the model is called, so a pull request touching only it can still move what
// the model does.
assert.match(reachLine!, /\.github\/workflows\/workers-deploy\.yml/, 'the reach condition no longer covers the workflow that calls the model');

// The deploys are not proofs: they must not inherit the reach condition, or a
// pull request that cannot reach the model would stop deploying a preview.
const previewDeploy = step('deploy the preview worker');
const prodDeploy = step('deploy production, with no public address');
assert.ok(!previewDeploy.includes('steps.reach'), 'the preview deploy now waits on the reach decision');
assert.ok(!prodDeploy.includes('steps.reach'), 'the production deploy now waits on the reach decision');

assert.match(proveStep, /steps\.reach\.outputs\.reach == 'true'/, 'the route proof no longer waits for the reach decision');
assert.match(photoReport, /steps\.reach\.outputs\.reach == 'true'/, 'the real-photo gate no longer waits for the reach decision');
assert.match(qualityGate, /steps\.reach\.outputs\.reach == 'true'/, 'the quality gate no longer waits for the reach decision');

// An unreadable base commit must fall towards proving, not towards skipping.
assert.match(reachStep, /assuming this change can reach the model/, 'an unreadable base commit now skips the proof instead of running it');

// A measurement run prices one call, so the proofs must not run in it: seven
// calls would swamp the one being measured.
const measureDecision = step('decide whether this run is a measurement');
assert.match(measureDecision, /github\.event\.inputs\.measure/, 'the measurement decision no longer reads the dispatch input');
const measureStep = step('measure one model call');
assert.match(measureStep, /if: steps\.measure\.outputs\.kind != ''/, 'the measurement step no longer runs only on a measurement');
assert.match(measureStep, /node test\/measure\.mjs/, 'the measurement step no longer runs the measurement script');
for (const [name, block] of [['route proof', proveStep], ['real-photo gate', photoReport], ['quality gate', qualityGate]] as const) {
  assert.match(block, /steps\.measure\.outputs\.kind == ''/, `the ${name} runs during a measurement, which would swamp the reading`);
}

// Every run deploys the same preview worker, so every run shares one queue. A
// group keyed by event or ref let a dispatch and a pull request deploy it at once,
// and the second one replaced the secret the first was proving with.
const groupLine = WORKFLOW.split('\n').find((line) => line.trimStart().startsWith('group:'));
assert.ok(groupLine, 'the concurrency group is gone');
assert.match(groupLine!, /group: workers-deploy-preview/, 'the concurrency group is keyed per event or ref again, so two runs can share the preview worker at once');
assert.doesNotMatch(groupLine!, /github\.(ref|event_name)/, 'the concurrency group depends on the event or ref again');

// And the secret itself must be the same on every run: a per-run value replaces
// the one another run is still using.
const secretStep = step("set the preview worker's secret");
assert.doesNotMatch(secretStep, /openssl rand/, 'the preview secret is invented per run again, which makes two runs invalidate each other');
assert.match(secretStep, /sha256sum/, 'the fallback secret is no longer derived from a value every run holds');
assert.match(secretStep, /echo "stable=true"/, 'the secret is no longer reported as stable, so the quality gate would never run');
assert.match(step('set the production secret, when the repo has one'), /steps\.secret\.outputs\.from_repo == 'true'/, 'a derived preview secret can be pushed to production');

// The name allowance is a gate of its own: if the workflow stops running its
// test, the list becomes editable without anyone checking it.
assert.match(step('test the name allowance'), /npm run test:names/, 'the workflow no longer runs the name allowance test');
const wiringPackage = JSON.parse(readFileSync(join(REPO, 'workers/menu-ai/package.json'), 'utf8')) as { scripts: Record<string, string> };
assert.equal(wiringPackage.scripts['test:names'], 'node test/name-match.test.mjs', 'test:names no longer runs the name allowance test');

// The token-count test is what keeps a vendor's ledger honest, so the workflow
// must run it.
assert.match(step('test the token counts'), /npm run test:usage/, 'the workflow no longer runs the token count test');

// The measurement shares the queue with every deploy, so it must have a budget of
// its own. The query abort is a preventative bound, not a diagnosis of an
// earlier run: its timestamps did not establish a hung meter query.
const measureMinutes = Number(/timeout-minutes:\s*(\d+)/.exec(measureStep)?.[1] ?? 0);
assert.ok(measureMinutes > 0 && measureMinutes <= 40, `the measure step has no usable timeout (${measureMinutes} minutes)`);
const meterSource = readFileSync(join(REPO, 'workers/menu-ai/test/measure.mjs'), 'utf8');
assert.match(meterSource, /signal:\s*AbortSignal\.timeout\(/, 'a meter query can hang the run forever: fetch has no timeout of its own');

const reachAt = WORKFLOW.indexOf('- name: decide whether this change can reach the model');
assert.ok(reachAt > 0 && reachAt < WORKFLOW.indexOf('- name: prove both routes on a menu image'), 'the reach decision runs after the step that reads it');

// The import graph. Every relative import under workers/menu-ai must resolve
// inside workers/menu-ai, because that is what the reach condition covers. The
// day someone imports a shared package, the proof would skip on exactly the pull
// request that could break the model, and this is the check that says so.
function sourceFiles(dir: string): string[] {
  const out: string[] = [];
  for (const name of readdirSync(dir)) {
    const full = join(dir, name);
    if (statSync(full).isDirectory()) {
      if (name !== 'node_modules') out.push(...sourceFiles(full));
      continue;
    }
    if (/\.(ts|mjs|js)$/.test(name)) out.push(full);
  }
  return out;
}

const workerRoot = join(REPO, 'workers/menu-ai');
const outside: string[] = [];
let imports = 0;
for (const file of sourceFiles(workerRoot)) {
  const text = readFileSync(file, 'utf8');
  for (const match of text.matchAll(/from\s+['"](\.[^'"]+)['"]/g)) {
    imports += 1;
    const target = resolve(dirname(file), match[1]!);
    const rel = relative(REPO, target);
    if (!rel.startsWith('workers/menu-ai/')) outside.push(`${relative(REPO, file)} -> ${rel}`);
  }
}
assert.deepEqual(outside, [], `the worker now imports from outside workers/menu-ai, so the reach condition is incomplete:\n  ${outside.join('\n  ')}`);
assert.ok(imports > 5, `the import walk found only ${imports} imports; it is not reading the sources`);

console.log(`gate wiring: 37 checks passed, ${imports} imports walked, 0 outside the worker`);
