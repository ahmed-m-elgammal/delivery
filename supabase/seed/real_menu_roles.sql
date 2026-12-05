-- Real menu seed, part of tools/seed_real_menu_test.sh. Split to stay under
-- the 350-line cap (AGENTS.md rule 4). Statements and their order are unchanged;
-- only the transaction boundaries are new. Ali's roles and the vendor owners; runs after every vendor file.

begin;
-- Ali's own login gets every surface on the test project, and the board gets
-- orders in the states it renders. Both are idempotent.
-- ---------------------------------------------------------------------------

-- Who gets the surfaces: his account, by id when the caller knows it (the
-- app tells us: this is the row his Google sign-in made), or by the email or
-- phone in his profile, or - when none of those is known yet - the single
-- account created in the last hour. If several accounts were created in the
-- last hour, nothing is granted and the log says so. Never every Google
-- account: an account nobody can sign into must not hold owner rights.
create temp table seed_who on commit drop as
with match as (
  select u.id from users u
   where (:'ali_user_id' <> '' and u.id = :'ali_user_id'::uuid)
      or lower(btrim(u.email)) = lower(:'ali')
      or (:'ali_phone' <> ''
          and regexp_replace(coalesce(u.phone, ''), '[^0-9]', '', 'g')
              = regexp_replace(:'ali_phone', '[^0-9]', '', 'g'))
),
recent as (
  select u.id from auth.users u where u.created_at > now() - interval '1 hour'
)
select id from match
union
select id from recent
 where (select count(*) from match) = 0 and (select count(*) from recent) = 1;

insert into user_roles (user_id, role, status, decided_at)
select w.id, r.role, 'approved', now()
  from seed_who w cross join (values ('customer'), ('admin')) as r(role)
on conflict (user_id, role) do update set status = 'approved', decided_at = now();

-- owner of every vendor this seed puts on the test project, and nobody else:
-- an owner row on an account nobody signs into is a bug waiting to happen
delete from vendor_staff s
 where s.vendor_id in (select v.id from vendors v
                        where v.slug in ('rokna-cafe', 'pizza-corner', 'crepe-corner', 'teby'))
   and s.user_id not in (select id from seed_who);

insert into vendor_staff (vendor_id, user_id, staff_role)
select v.id, w.id, 'owner'
  from seed_who w cross join vendors v
 where v.slug in ('rokna-cafe', 'pizza-corner', 'crepe-corner', 'teby')
on conflict (vendor_id, user_id) do update set staff_role = 'owner';

commit;
