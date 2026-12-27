
\echo '== place_order signatures (0345 was recorded then failed)'
select p.oid::regprocedure as fn
from pg_proc p join pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'public' and p.proname = 'place_order';

\echo '== place_order arguments and defaults, as the project has them'
select p.oid::regprocedure as fn, pg_get_function_arguments(p.oid) as args
from pg_proc p join pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'public' and p.proname = 'place_order';
