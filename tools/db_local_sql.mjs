// The migrations as the local database runs them: which order they go in, and
// the few statements the wasm shim stands in for.
//
import fs from 'node:fs'

// These lived inside tools/db_local.mjs until tools/test_address_repair.mjs
// needed to build a database too. One copy, imported by both, so the repair
// test applies a migration exactly the way the suite does - a second copy that
// drifted would test a migration that is not the one CI runs.

// ---------------------------------------------------------------------------
// the statements the shim replaces
// ---------------------------------------------------------------------------
// Both extensions are compiled into no wasm build, and both are answered by
// tools/sql/db_local_shim.sql instead. The geography typmod has to go too: a
// domain cannot take one, and a base type cannot be built from SQL.
//
// These are the only edits made to a migration before it runs, they are made
// here and nowhere else, and --check-transform fails the local run if a
// migration starts using something the shim does not answer.
export const TRANSFORMS = [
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
export const UNSUPPORTED = [
  { what: 'ST_Transform', re: /\bst_transform\s*\(/i },
  { what: 'ST_Buffer', re: /\bst_buffer\s*\(/i },
  { what: 'ST_Contains/Within/Intersects', re: /\bst_(contains|within|intersects|covers)\s*\(/i },
  { what: 'ST_AsText/AsGeoJSON', re: /\bst_(astext|asgeojson|asbinary)\s*\(/i },
  { what: 'a polygon or linestring type', re: /\b(polygon|linestring|multipolygon)\s*\(/i },
  // pg_cron and pg_net are guarded in the migrations by pg_available_extensions,
  // so they simply are not scheduled or called here; a new extension would not be.
  { what: 'another extension', re: /create extension (?!if not exists (pgcrypto|postgis|pg_cron|pg_net))/i },
]

export function transform(sql, file) {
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

// 0100 before 010, which the shell glob does not give you
export const versionOrder = (a, b) => {
  const pa = a.match(/^(\d+)/)
  const pb = b.match(/^(\d+)/)
  if (pa && pb && Number(pa[1]) !== Number(pb[1])) return Number(pa[1]) - Number(pb[1])
  return a < b ? -1 : a > b ? 1 : 0
}

export function migrationFiles(dir) {
  return fs.readdirSync(dir).filter(f => f.endsWith('.sql')).sort(versionOrder)
}
