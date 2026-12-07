-- 0139: admin_list_riders is executable by anon, and it should not be.
--
-- 0053 revoked it from public and granted it to authenticated, but a function
-- created later without that pair gets the default EXECUTE to PUBLIC back, and
-- the guard inside it refuses the call rather than the function being
-- unreachable. Every other admin function in this repo is revoked from public
-- and anon and granted to authenticated (0068, 0055, 0136); this is the same
-- pair, applied to the one that was missed.
revoke execute on function admin_list_riders() from public, anon;
grant execute on function admin_list_riders() to authenticated;
