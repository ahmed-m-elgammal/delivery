-- Who in marketak-test resolves to 01000000000. Read-only.
select 'user: ' || u.id || ' | phone ' || coalesce(u.phone, 'null') || ' | email '
       || coalesce(u.email, 'null') || ' | provider ' || coalesce(u.auth_provider, 'null')
       || ' | created ' || u.created_at
  from users u
 where regexp_replace(coalesce(u.phone, ''), '[^0-9]', '', 'g')
       in ('01000000000', '201000000000', '1000000000')
    or regexp_replace(coalesce(u.phone, ''), '[^0-9]', '', 'g') like '%1000000000';

select 'auth user: ' || x.id || ' | phone ' || coalesce(x.phone, 'null') || ' | email '
       || coalesce(x.email, 'null') || ' | created ' || x.created_at
  from auth.users x
 where regexp_replace(coalesce(x.phone, ''), '[^0-9]', '', 'g')
       in ('01000000000', '201000000000', '1000000000');

select 'any other user with a 11-digit phone starting 010: ' || count(*)
  from users where regexp_replace(coalesce(phone, ''), '[^0-9]', '', 'g') like '010%';

select 'rows in users: ' || count(*) from users;
