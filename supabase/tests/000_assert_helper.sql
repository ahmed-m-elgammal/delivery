-- tiny assertion helper used by every test file
create or replace function t_assert(p_ok boolean, p_msg text) returns void
language plpgsql as $$
begin
  if not coalesce(p_ok, false) then
    raise exception 'TEST FAILED: %', p_msg;
  end if;
end;
$$;
