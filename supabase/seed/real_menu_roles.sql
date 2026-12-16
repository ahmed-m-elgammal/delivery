-- Real menu seed, part of tools/seed_real_menu_test.sh. Split to stay under
-- the 350-line cap (AGENTS.md rule 4). Statements and their order are unchanged;
-- only the transaction boundaries are new. Ali's roles and the vendor owners; runs after every vendor file.

begin;
-- Ali's own login gets every surface on the test project, and the board gets
-- orders in the states it renders. Both are idempotent.
-- ---------------------------------------------------------------------------

-- Who gets the surfaces: his account, by id when the caller knows it (the
-- app tells us: this is the row his Google sign-in made), or by the email or
-- phone in his profile. Never every Google account: an account nobody can sign
-- into must not hold owner rights.
--
-- Nothing is granted to a guess. This used to fall back to "the single account
-- created in the last hour" when none of the three matched, and that handed
-- admin to whatever fixture login a cycle or e2e seed had created minutes
-- earlier: three fixture logins on the test project (cycle-vendor,
-- cycle-dash-vendor, cycle-dash-customer) are admins since 5 Dec because of it,
-- and none of their own seeds grants the role. It also silently turned the
-- vendor_staff delete below into "delete every owner of the four real vendors",
-- because that statement keeps the staff whose id is in seed_who. An empty
-- match now stops the seed in its own transaction, before either can happen.
create temp table seed_who on commit drop as
select u.id from users u
 where (:'ali_user_id' <> '' and u.id = :'ali_user_id'::uuid)
    or lower(btrim(u.email)) = lower(:'ali')
    or (:'ali_phone' <> ''
        and regexp_replace(coalesce(u.phone, ''), '[^0-9]', '', 'g')
            = regexp_replace(:'ali_phone', '[^0-9]', '', 'g'));

-- set_config rather than the variables inside the block: psql does not
-- substitute them inside dollar quotes, which is the trap grant-admin.yml
-- works around the same way.
select set_config('marketak.seed_who', (select count(*)::text from seed_who), false);
do $guard$
begin
  if coalesce(current_setting('marketak.seed_who', true), '0')::int = 0 then
    raise exception 'real menu seed: no users row matches ALI_USER_ID, ALI_EMAIL or ALI_PHONE. Refusing to grant roles, or to delete a vendor owner, on a guess.'
      using errcode = 'P0001';
  end if;
end $guard$;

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
