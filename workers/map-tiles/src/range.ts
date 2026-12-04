export interface ByteRange {
  offset: number;
  length: number;
}

/**
 * One byte range from a Range header: "bytes=0-99", "bytes=100-" or the suffix
 * form "bytes=-50". Anything else (several ranges, units other than bytes,
 * reversed or past the end) is "invalid" so the caller answers 416. No header
 * is null, and the caller sends the whole file.
 */
export function parseRange(header: string | null, size: number): ByteRange | null | 'invalid' {
  if (!header) return null;
  const match = /^bytes=(\d*)-(\d*)$/.exec(header.trim());
  if (!match || (match[1] === '' && match[2] === '')) return 'invalid';
  if (match[1] === '') {
    const suffix = Number(match[2]);
    if (suffix === 0) return 'invalid';
    const length = Math.min(suffix, size);
    return { offset: size - length, length };
  }
  const start = Number(match[1]);
  const end = match[2] === '' ? size - 1 : Math.min(Number(match[2]), size - 1);
  if (start >= size || end < start) return 'invalid';
  return { offset: start, length: end - start + 1 };
}

export type RangeSpec = { offset: number; length?: number } | { suffix: number };

/** The same header, parsed without knowing the file size (R2 resolves it). */
export function parseRangeSpec(header: string | null): RangeSpec | null | 'invalid' {
  if (!header) return null;
  const match = /^bytes=(\d*)-(\d*)$/.exec(header.trim());
  if (!match || (match[1] === '' && match[2] === '')) return 'invalid';
  if (match[1] === '') {
    const suffix = Number(match[2]);
    return suffix === 0 ? 'invalid' : { suffix };
  }
  const start = Number(match[1]);
  if (match[2] === '') return { offset: start };
  const end = Number(match[2]);
  if (end < start) return 'invalid';
  return { offset: start, length: end - start + 1 };
}
