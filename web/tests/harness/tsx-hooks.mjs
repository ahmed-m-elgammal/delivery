// Module hooks so `node --test` can import the app's .tsx components.
//
// TypeScript is already a dev dependency, so its own transpiler does the JSX and
// no new package is needed. Two things node cannot do on its own are covered:
// the `@/` alias the app uses, and CSS-module imports.
import { readFileSync, statSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import ts from 'typescript';

const SRC = new URL('../../src/', import.meta.url);
const PROBE = ['', '.tsx', '.ts', '/index.tsx', '/index.ts'];

function isFile(url) {
  try {
    return statSync(fileURLToPath(url)).isFile();
  } catch {
    return false;
  }
}

function find(base) {
  for (const ext of PROBE) {
    const url = new URL(base + ext, SRC);
    if (isFile(url)) return url.href;
  }
  return null;
}

/** A relative import with no extension, the way the app writes them. */
function findNear(specifier, parentURL) {
  if (!parentURL || !specifier.startsWith('.')) return null;
  if (/\.[cm]?[jt]sx?$/.test(specifier)) return null;
  const base = new URL(specifier, parentURL).href;
  for (const ext of ['.ts', '.tsx', '/index.ts', '/index.tsx']) {
    const candidate = base + ext;
    if (isFile(candidate)) return candidate;
  }
  return null;
}

export async function resolve(specifier, context, next) {
  if (specifier.startsWith('@/')) {
    const found = find(specifier.slice(2));
    if (found) return { url: found, shortCircuit: true };
  }
  const near = findNear(specifier, context.parentURL);
  if (near) return { url: near, shortCircuit: true };
  return next(specifier, context);
}

export async function load(url, context, next) {
  if (url.startsWith(SRC.href) && /\.(ts|tsx)$/.test(url)) {
    const file = fileURLToPath(url);
    const { outputText } = ts.transpileModule(readFileSync(file, 'utf8'), {
      fileName: file,
      compilerOptions: {
        jsx: ts.JsxEmit.ReactJSX,
        module: ts.ModuleKind.ESNext,
        target: ts.ScriptTarget.ES2022,
        isolatedModules: true,
        verbatimModuleSyntax: false,
      },
    });
    return { format: 'module', source: outputText, shortCircuit: true };
  }
  if (/\.css$/.test(url)) {
    return {
      format: 'module',
      shortCircuit: true,
      source: 'export default new Proxy({}, { get: (_, key) => String(key) });',
    };
  }
  return next(url, context);
}
