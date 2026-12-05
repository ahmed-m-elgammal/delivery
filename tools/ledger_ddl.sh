#!/usr/bin/env bash
# The ledger's own DDL, in one place. Sourced by tools/apply_migrations_supabase.sh
# (which pipes it to the project inside its locked, raised-timeout transaction)
# and by tools/test_ledger_ddl.sh (which runs it against an empty Postgres and
# proves the first run enables RLS and adds sha256, and the second run issues
# neither ALTER). Edit it here and both follow; nothing is copied.
# Prints SQL on stdout. Takes no arguments and touches no database itself.
ledger_ddl_sql() {
  printf "create table if not exists public._ci_migrations (\n"
  printf "  filename text primary key,\n"
  printf "  applied_at timestamptz not null default now());\n"
  # every public table carries RLS (test 007); with no policies this denies
  # all non-owners, and CI connects as the owner, so tracking is unaffected.
  # Guarded (main, 5 Dec): "alter table ... enable row level security" asks for
  # ACCESS EXCLUSIVE even when RLS is already on, so on every run after the
  # first it takes a lock to change nothing - and that is the lock a pg_dump
  # blocks. Reading relrowsecurity takes ACCESS SHARE on the catalog row, which
  # nothing blocks, so an ordinary apply no longer requests the exclusive lock
  # at all and the raised timeout above is needed only on the first run of a
  # project, when the setting really does change.
  printf "do \$\$ declare rls_on boolean; begin\n"
  printf "  select c.relrowsecurity into rls_on from pg_class c where c.oid = 'public._ci_migrations'::regclass;\n"
  printf "  if rls_on is not true then\n"
  printf "    alter table public._ci_migrations enable row level security;\n"
  printf "  end if;\n"
  printf "end \$\$;\n"
  # same trap, same guard: "add column if not exists" still takes ACCESS
  # EXCLUSIVE to discover the column is already there, so it asks for the lock
  # that a dump blocks on every run. Read pg_attribute instead and only alter
  # when the column is genuinely missing.
  printf "do \$\$ declare has_col boolean; begin\n"
  printf "  select exists (select 1 from pg_attribute a where a.attrelid = 'public._ci_migrations'::regclass and a.attname = 'sha256' and not a.attisdropped) into has_col;\n"
  printf "  if not has_col then\n"
  printf "    alter table public._ci_migrations add column sha256 text;\n"
  printf "  end if;\n"
  printf "end \$\$;\n"
}
