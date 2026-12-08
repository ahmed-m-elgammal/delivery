-- 0146: the audit page reads settings changes too.
--
-- The page read audit_log alone, so a change to the commission, the delivery
-- fee or the service area - the settings that move money on every order - never
-- appeared in the trail an admin uses to answer "who changed this". They are
-- recorded, in settings_history (0010), just not where the page looks.
--
-- One view rather than two reads in the browser: the page pages by offset over
-- a single ordered result, and merging two reads in the client would page over
-- two unrelated windows. The view is security_invoker, so each table's own
-- policy still decides what the caller sees (both are admin-only: 0017), and a
-- non-admin reads nothing through it.
--
-- Ids are prefixed because both tables have their own bigserial and a row id
-- has to stay unique on a page that mixes them.

create or replace view audit_feed with (security_invoker = true) as
  select 'audit:' || a.id::text as id,
         a.actor_id,
         a.action,
         a.table_name,
         a.row_id,
         a.diff,
         a.at
    from audit_log a
  union all
  select 'settings:' || h.id::text as id,
         h.changed_by as actor_id,
         'settings_changed' as action,
         'settings' as table_name,
         h.key as row_id,
         jsonb_build_object('old', h.old_value, 'new', h.new_value) as diff,
         h.at
    from settings_history h;

comment on view audit_feed is
  'The admin audit trail: audit_log plus settings_history in the page''s own shape (0146). Read by the dashboard audit page; both tables stay admin-only through security_invoker.';

grant select on audit_feed to authenticated;
revoke all on audit_feed from anon;
