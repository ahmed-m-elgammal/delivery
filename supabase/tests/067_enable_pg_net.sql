-- 0073: pg_net is on wherever it can be installed, and the push dispatch hook
-- is still there. Where pg_net is not available (the scratch database) the
-- migration does nothing and this only checks the hook. Rolls back.
reset role;
begin;

select t_assert(
  not exists (select 1 from pg_available_extensions where name = 'pg_net')
  or exists (select 1 from pg_extension where extname = 'pg_net'),
  'pg_net is installed when it is available');
select t_assert(
  not exists (select 1 from pg_extension where extname = 'pg_net')
  or to_regprocedure('net.http_post(text,jsonb,jsonb,jsonb,integer)') is not null,
  'net.http_post has the signature the dispatch trigger looks for');
select t_assert(to_regprocedure('public.dispatch_notification()') is not null,
  'the dispatch trigger function from 0047 is still there');

rollback;
