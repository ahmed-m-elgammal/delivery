// The router. Config decides the order; the first adapter that answers wins;
// every failure - spent free allowance, rate limit, timeout, a reply that is not
// JSON - hands the request to the next adapter. Every call is logged with the
// provider that answered, and the answer carries the same fact, so quality can
// be compared per provider on the same Arabic menus.

import { PROVIDER_ORDER, PROVIDERS } from '../config.ts';
import type { Env } from '../http.ts';
import {
  ProviderError,
  type ExtractInput,
  type Provider,
  type ProviderName,
  type ProviderReply,
  type TranslateInput,
} from '../types.ts';
import { gemini } from './gemini.ts';
import { workersAi } from './workers-ai.ts';

const ADAPTERS: Record<ProviderName, Provider> = {
  'workers-ai': workersAi,
  gemini,
};

export interface Attempt {
  provider: ProviderName;
  outcome: 'answered' | 'failed' | 'not_configured';
  ms?: number;
  error?: string;
}

/** Every provider declined or was switched off: the caller turns this into a 502. */
export class NoProviderAnswered extends Error {
  constructor(readonly attempts: Attempt[]) {
    super('no provider answered');
    this.name = 'NoProviderAnswered';
  }
}

/** What the worker can actually do right now, for /health and for the response. */
export function providerStatus(env: Env) {
  return PROVIDER_ORDER.map((name) => ({
    provider: name,
    configured: ADAPTERS[name].configured(env),
    translate_model: PROVIDERS[name].translate_model,
    extract_model: PROVIDERS[name].extract_model,
  }));
}

async function run(
  capability: 'translate' | 'extractMenu',
  env: Env,
  ask: (adapter: Provider) => Promise<ProviderReply>,
): Promise<{ reply: ProviderReply; attempts: Attempt[] }> {
  const attempts: Attempt[] = [];
  for (const name of PROVIDER_ORDER) {
    const adapter = ADAPTERS[name];
    if (adapter === undefined || !adapter.configured(env)) {
      attempts.push({ provider: name, outcome: 'not_configured' });
      continue;
    }
    const started = Date.now();
    try {
      const reply = await ask(adapter);
      const ms = Date.now() - started;
      attempts.push({ provider: name, outcome: 'answered', ms });
      console.log(JSON.stringify({ event: 'provider_answered', capability, provider: name, model: reply.model, ms }));
      return { reply, attempts };
    } catch (error) {
      const ms = Date.now() - started;
      const failure = error instanceof ProviderError ? error.kind : 'error';
      const message = String(error instanceof Error ? error.message : error).slice(0, 200);
      attempts.push({ provider: name, outcome: 'failed', ms, error: `${failure}: ${message}` });
      console.log(JSON.stringify({ event: 'provider_failed', capability, provider: name, ms, failure, error: message }));
    }
  }
  throw new NoProviderAnswered(attempts);
}

export function translateWithFallback(input: TranslateInput, env: Env) {
  return run('translate', env, (adapter) => adapter.translate(input, env));
}

export function extractWithFallback(input: ExtractInput, env: Env) {
  return run('extractMenu', env, (adapter) => adapter.extractMenu(input, env));
}
