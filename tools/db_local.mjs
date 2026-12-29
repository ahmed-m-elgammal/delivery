// The database tools/run_db_tests.sh uses when it is given no server to talk
// to: a real Postgres 16, compiled to WebAssembly, running inside this node
// process. No Docker, no daemon, no PostGIS install, no root.
//
// Why this engine: the alternative ways to get a Postgres were a container
// (not available where the agents work), a system server (not installed), or a
// build from source (minutes of compiler time and still no PostGIS). PGlite is
// the actual PostgreSQL source built for wasm, pinned to 16.4 so the local run
// agrees with the Postgres 16 service container in ci.yml. It is a single
// connection, which is what a test run wants anyway.
//
// What it does, in order:
//   1. starts the engine
//   2. applies tools/sql/db_scratch_stub.sql (the Supabase shape)
//   3. applies tools/sql/db_local_shim.sql (API roles, geography, pgcrypto)
//   4. applies every migration in version order
//   5. runs the SQL suite exactly as tools/run_db_tests_supabase.sh emits it -
//      one session, cumulative, a privilege reset after every file - by
//      reading that stream and executing it file by file so a failure names
//      the file it came from
//
// The suite order, the privilege snapshot and the reset live in that one
// script; this file only consumes what it prints.
//
// Usage: node tools/db_local.mjs [--repo DIR] [--migrations-only] [--keep]
//        node tools/db_local.mjs --check-transform   (no database, exit 1 if
//                                                     the statements the shim
//                                                     stands in for changed)

import fs from 'node:fs'
import path from 'node:path'
import { execFileSync } from 'node:child_process'
import { pathToFileURL, fileURLToPath } from 'node:url'
import { transform, migrationFiles as migrationsIn } from './db_local_sql.mjs'

const HERE = path.dirname(fileURLToPath(import.meta.url))
const REPO = path.resolve(process.argv.includes('--repo')
  ? process.argv[process.argv.indexOf('--repo') + 1]
  : path.join(HERE, '..'))

const migrationsDir = path.join(REPO, 'supabase/migrations')
const migrationFiles = migrationsIn(migrationsDir)

if (process.argv.includes('--check-transform')) {
  let applied = []
  for (const f of migrationFiles) {
    const { found } = transform(fs.readFileSync(path.join(migrationsDir, f), 'utf8'), f)
    if (found.length) applied.push(`${f}: ${found.join(', ')}`)
  }
  for (const line of applied) console.log(line)
  console.log(`OK: ${applied.length} migration(s) use a statement the shim stands in for; nothing else does`)
  process.exit(0)
}

// ---------------------------------------------------------------------------
// the engine
// ---------------------------------------------------------------------------
let PGlite
try {
  // The package lives in tools/.db_local (installed on first run by
  // tools/run_db_tests.sh), so it is resolved from there rather than from the
  // repo's own node_modules, which a checkout may not have.
  const vendored = path.join(HERE, '.db_local/node_modules/@electric-sql/pglite/dist/index.js')
  const entry = fs.existsSync(vendored) ? pathToFileURL(vendored).href : '@electric-sql/pglite'
  ;({ PGlite } = await import(entry))
} catch {
  console.error('db_local: @electric-sql/pglite is not installed.')
  console.error('db_local: tools/run_db_tests.sh installs it; or run')
  console.error('db_local:   npm install --prefix tools/.db_local @electric-sql/pglite@0.2.17')
  console.error('db_local: or point the runner at a server: tools/run_db_tests.sh "postgresql://..."')
  process.exit(2)
}

const dataDir = process.argv.includes('--keep')
  ? path.join(REPO, 'tools/.db_local/data')
  : undefined
const db = await new PGlite(dataDir ? { dataDir } : undefined)

const t0 = Date.now()
const failures = []
let current = 'startup'

async function step(label, sql, { fatal = true } = {}) {
  current = label
  try {
    await db.exec(sql)
    return true
  } catch (e) {
    const msg = String(e.message || e).split('\n').slice(0, 6).join('\n  ')
    failures.push({ label, msg })
    if (fatal) throw new Error(`${label}: ${msg}`)
    return false
  }
}

try {
  await step('stub', fs.readFileSync(path.join(REPO, 'tools/sql/db_scratch_stub.sql'), 'utf8'))
  // the shim belongs to the runner, not to the tree under test
  await step('shim', fs.readFileSync(path.join(HERE, 'sql/db_local_shim.sql'), 'utf8'))

  const migratedAt = Date.now()
  for (const f of migrationFiles) {
    const sql = fs.readFileSync(path.join(migrationsDir, f), 'utf8')
    await step(`migration ${f}`, transform(sql, f).sql)
  }
  console.log(`== migrations: ${migrationFiles.length} applied in ${((Date.now() - migratedAt) / 1000).toFixed(1)}s`)

  if (process.argv.includes('--migrations-only')) {
    console.log('== migrations only, suite skipped')
    await db.close()
    process.exit(0)
  }

  // The suite as the project runs it: one stream, one session, cumulative.
  const stream = execFileSync(path.join(REPO, 'tools/run_db_tests_supabase.sh'), ['--print'], { encoding: 'utf8', maxBuffer: 512 * 1024 * 1024 })

  // Split the stream at its own markers, so a failure names the file it came
  // from and the echo lines never reach the engine.
  const chunks = []
  let chunk = { label: 'suite preamble', lines: [] }
  for (const line of stream.split('\n')) {
    const m = line.match(/^\\echo == (test|reset privileges after) (\S+)$/)
    if (m) {
      chunks.push(chunk)
      chunk = { label: `${m[1]} ${m[2]}`, lines: [] }
      continue
    }
    if (line.startsWith('\\echo')) continue
    chunk.lines.push(line)
  }
  chunks.push(chunk)

  // begin;/rollback; stay in the stream and are executed: the suite runs in one
  // transaction, as on the project, so nothing a test writes survives it.
  const suiteStart = Date.now()
  let tests = 0
  for (const c of chunks) {
    const sql = c.lines.join('\n').trim()
    if (!sql) continue
    if (c.label.startsWith('test ')) {
      tests += 1
      if (process.argv.includes('--verbose')) console.log(`   ${c.label}`)
    }
    await step(c.label, sql)
  }
  console.log(`== suite: ${tests} files in ${((Date.now() - suiteStart) / 1000).toFixed(1)}s`)
  console.log(`== total ${((Date.now() - t0) / 1000).toFixed(1)}s`)
  console.log('ALL DB TESTS PASSED')
  await db.close()
  process.exit(0)
} catch (e) {
  console.error(`FAIL: ${e.message}`)
  if (failures.length) {
    console.error(`first failure: ${failures[0].label}`)
  }
  try { await db.close() } catch {}
  process.exit(1)
}
