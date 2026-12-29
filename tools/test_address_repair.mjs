// The repair migration against a database that is in the state the projects are
// in: the line rule present but NOT VALID, holding a row it refuses.
//
// Why this is not a file in supabase/tests. The suite runs after every
// migration, where no row can be in that state any more - the migration has
// just repaired it. So the state has to be built, and the migration applied on
// top of it, which is the only place the repair can be exercised at all.
//
// Usage: node tools/test_address_repair.mjs
//        (run tools/run_db_tests.sh once first: it installs the engine)
//
// The steps, each named when it runs:
//   1. a database with every migration applied, built the way the suite builds
//      it: the same shim, the same transforms (tools/db_local_sql.mjs)
//   2. supabase/tests_repair/000 puts it back in the state the projects are in
//   3. the repair migration, twice: the second run is the idempotency check
//   4. supabase/tests_repair/001 asserts the outcome
// Before the migration exists step 3 is skipped, so the assertions run against
// an unrepaired database and fail on the defect itself rather than on a missing
// file.
import fs from 'node:fs'
import path from 'node:path'
import { pathToFileURL, fileURLToPath } from 'node:url'
import { transform, migrationFiles } from './db_local_sql.mjs'

const HERE = path.dirname(fileURLToPath(import.meta.url))
const REPO = path.resolve(path.join(HERE, '..'))
const MIGRATIONS = path.join(REPO, 'supabase/migrations')
const MIGRATION = path.join(
  MIGRATIONS, '0367_repair_the_address_rows_the_line_rule_cannot_touch.sql')
const STATE = path.join(REPO, 'supabase/tests_repair/000_the_state_the_projects_are_in.sql')
const ASSERT = path.join(
  REPO, 'supabase/tests_repair/001_a_broken_line_can_be_deleted_and_replaced.sql')
const HELPER = path.join(REPO, 'supabase/tests/000_assert_helper.sql')

const vendored = path.join(HERE, '.db_local/node_modules/@electric-sql/pglite/dist/index.js')
if (!fs.existsSync(vendored)) {
  console.error('test_address_repair: the local database engine is not installed.')
  console.error('test_address_repair: run tools/run_db_tests.sh once, which installs it')
  process.exit(2)
}
const { PGlite } = await import(pathToFileURL(vendored).href)
const db = new PGlite()

async function run(label, sql) {
  process.stdout.write(`== ${label}\n`)
  try {
    await db.exec(sql)
  } catch (e) {
    console.error(`FAIL: ${label}`)
    console.error(`  ${String(e.message || e).split('\n').slice(0, 8).join('\n  ')}`)
    try { await db.close() } catch {}
    process.exit(1)
  }
}

// 1. every migration, applied exactly as tools/db_local.mjs applies them
const files = migrationFiles(MIGRATIONS)
process.stdout.write(`== ${files.length} migrations\n`)
await run('the Supabase stub', fs.readFileSync(path.join(HERE, 'sql/db_scratch_stub.sql'), 'utf8'))
await run('the local shim', fs.readFileSync(path.join(HERE, 'sql/db_local_shim.sql'), 'utf8'))
for (const f of files) {
  try {
    await db.exec(transform(fs.readFileSync(path.join(MIGRATIONS, f), 'utf8'), f).sql)
  } catch (e) {
    console.error(`FAIL: migration ${f}`)
    console.error(`  ${String(e.message || e).split('\n').slice(0, 8).join('\n  ')}`)
    process.exit(1)
  }
}

// 2-4. the state, the repair, the assertions
await run('the assertion helper', fs.readFileSync(HELPER, 'utf8'))
await run('the state the projects are in', fs.readFileSync(STATE, 'utf8'))
if (fs.existsSync(MIGRATION)) {
  const repair = fs.readFileSync(MIGRATION, 'utf8')
  await run('the repair migration', repair)
  await run('the repair migration, again (it must change nothing)', repair)
} else {
  console.log(`== the repair migration is not in this tree (${path.basename(MIGRATION)})`)
  console.log('   the assertions below run against the unrepaired database')
}
await run('the assertions', fs.readFileSync(ASSERT, 'utf8'))

// 5. a rule the migration does not know about. Both projects could carry one
// added by hand or by another branch, and this migration would repair the three
// it knows, validate them, and leave that one trapping every row it refuses.
// It has to stop instead, naming the constraint.
if (fs.existsSync(MIGRATION)) {
  process.stdout.write('== a rule the migration does not know about stops it\n')
  await db.exec(`alter table addresses
    add constraint addresses_a_rule_the_migration_does_not_know
    check (label is null or length(label) <= 40) not valid`)
  let stopped = ''
  try {
    await db.exec(fs.readFileSync(MIGRATION, 'utf8'))
  } catch (e) {
    stopped = String(e.message || e)
  }
  if (!stopped.includes('addresses_a_rule_the_migration_does_not_know')) {
    console.error('FAIL: the migration did not stop on a rule it does not know')
    console.error(`  ${stopped ? stopped.split('\n').slice(0, 4).join('\n  ') : 'it ran to completion'}`)
    try { await db.close() } catch {}
    process.exit(1)
  }
  console.log('   ok: it stopped, and named the constraint')
}

console.log('ALL ADDRESS REPAIR TESTS PASSED')
await db.close()
process.exit(0)
