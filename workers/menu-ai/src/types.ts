// The one internal interface both capabilities go through. An adapter answers
// translate and extractMenu for one provider; nothing above this line knows
// which company answered, and swapping the order is config, not code.

import type { Env } from './http.ts';

export type Target = 'ar' | 'en';

/** The adapters this worker can route to. Adding one means adding it here and in config. */
export type ProviderName = 'workers-ai' | 'gemini';

export interface ImageInput {
  bytes: Uint8Array;
  mimeType: string;
}

export interface TranslateInput {
  text: string;
  target: Target;
}

export interface ExtractInput {
  image: ImageInput;
}

export interface ProviderReply {
  provider: string;
  model: string;
  /** The translation, for translate. */
  text?: string;
  /** The model's own JSON transcription, for extractMenu. Never the final draft. */
  json?: Record<string, unknown>;
}

export interface Provider {
  readonly name: string;
  /** False when the worker holds no credential for this provider: the router skips it. */
  configured(env: Env): boolean;
  translate(input: TranslateInput, env: Env): Promise<ProviderReply>;
  extractMenu(input: ExtractInput, env: Env): Promise<ProviderReply>;
}

export type FailureKind = 'quota' | 'rate_limit' | 'auth' | 'timeout' | 'bad_output' | 'error';

/**
 * One provider's failure. Every one of them is recoverable: the router moves to
 * the next adapter, because a spent free allowance must not break a vendor's
 * import.
 */
export class ProviderError extends Error {
  constructor(
    readonly provider: string,
    readonly kind: FailureKind,
    message: string,
  ) {
    super(message);
    this.name = 'ProviderError';
  }
}
