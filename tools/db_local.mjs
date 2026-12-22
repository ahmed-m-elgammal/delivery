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

const HERE = path.dirname(fileURLToPath(import.meta.url))
const REPO = path.resolve(process.argv.includes('--repo')
  ? process.argv[process.argv.indexOf('--repo') + 1]
  : path.join(HERE, '..'))

// ---------------------------------------------------------------------------
// the two statements the shim replaces
// ---------------------------------------------------------------------------
// Both extensions are compiled into no wasm build, and both are answered by
// tools/sql/db_local_shim.sql instead. The geography typmod has to go too: a
// domain cannot take one, and a base type cannot be built from SQL.
//
// These are the only edits made to a migration before it runs, they are made
// here and nowhere else, and --check-transform fails the local run if a
// migration starts using something the shim does not answer.
const TRANSFORMS = [
  { what: 'create extension pgcrypto', from: /create extension if not exists pgcrypto;/gi, to: '-- pgcrypto: provided by tools/sql/db_local_shim.sql locally' },
  { what: 'create extension postgis', from: /create extension if not exists postgis;/gi, to: '-- postgis: provided by tools/sql/db_local_shim.sql locally' },
  { what: 'geography(Point, 4326)', from: /geography\s*\(\s*point\s*,\s*4326\s*\)/gi, to: 'geography' },
  // A geography column parses 'SRID=4326;POINT(lon lat)' itself; the local
  // type is a point, which parses '(lon,lat)'. Four migrations build the EWKT
  // literal for the same insert, so it is rewritten to the point literal.
  { what: 'the EWKT point literal', from: /'SRID=4326;POINT\(%s %s\)'/g, to: "'(%s,%s)'" },
]

// Anything that would still need a geometry engine, and would otherwise fail
// somewhere deep in a migration with a confusing message.
const UNSUPPORTED = [
  { what: 'ST_Transform', re: /\bst_transform\s*\(/i },
  { what: 'ST_Buffer', re: /\bst_buffer\s*\(/i },
  { what: 'ST_Contains/Within/Intersects', re: /\bst_(contains|within|intersects|covers)\s*\(/i },
  { what: 'ST_AsText/AsGeoJSON', re: /\bst_(astext|asgeojson|asbinary)\s*\(/i },
  { what: 'a polygon or linestring type', re: /\b(polygon|linestring|multipolygon)\s*\(/i },
  // pg_cron and pg_net are guarded in the migrations by pg_available_extensions,
  // so they simply are not scheduled or called here; a new extension would not be.
  { what: 'another extension', re: /create extension (?!if not exists (pgcrypto|postgis|pg_cron|pg_net))/i },
]

function transform(sql, file) {
  const found = []
  for (const t of TRANSFORMS) {
    const hits = (sql.match(t.from) || []).length
    if (hits) found.push(`${t.what} x${hits}`)
    sql = sql.replace(t.from, t.to)
  }
  for (const u of UNSUPPORTED) {
    if (u.re.test(sql)) {
      throw new Error(`${file} uses ${u.what}, which the local shim does not answer.\n`
        + 'Either extend tools/sql/db_local_shim.sql or run this suite against a PostGIS server:'
        + ' tools/run_db_tests.sh "postgresql://..."')
    }
  }
  return { sql, found }
}

const versionOrder = (a, b) => {
  const pa = a.match(/^(\d+)/)
  const pb = b.match(/^(\d+)/)
  if (pa && pb && Number(pa[1]) !== Number(pb[1])) return Number(pa[1]) - Number(pb[1])
  return a < b ? -1 : a > b ? 1 : 0
}

const migrationsDir = path.join(REPO, 'supabase/migrations')
const migrationFiles = fs.readdirSync(migrationsDir).filter(f => f.endsWith('.sql')).sort(versionOrder)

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
