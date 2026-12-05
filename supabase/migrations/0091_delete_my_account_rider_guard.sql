-- 0091: the customer wipe refuses a rider with a part in flight or cash in hand.
--
-- 0090 gave a rider their own deletion request (request_my_account_deletion) and
-- refused it while a part was in flight or the balance was not zero. That is the
-- rider's own path. The customer path sits open next to it: delete_my_account
-- (0075) nulls the profile and signs the person out on the spot, and it looks at
-- an unfinished order only as the customer, so a rider holding cash can wipe
-- their account from the customer app in the middle of a delivery.
--
-- A rider is almost always a customer on the same phone, so this is one tap away
-- and not a hypothetical. The client choosing the rider path is not a guard: a
-- rider on an older build never makes that choice, and the older build is
-- exactly the one that calls delete_my_account.
--
-- Not a new rule. rules-v1 Q41 (docs/rules-v1.md:91, Ali 51996583) already says
-- a rider with unsettled cash cannot delete the account until it is settled.
-- Nothing enforced it on this path until here.
--
-- delete_my_account is therefore redefined with 0090's two checks in front of
-- 0075's own active-order check, which stays. Both entry points now answer the
-- same: the refusals live on the server, not in the client's choice of door.
-- The codes are 0090's ('rider:cash_unsettled', 'rider:active_part') so the app
-- reads one refusal whichever door the tap came through.
--
-- Why a new number and not an edit to 0090: marketak-test records a sha256 of
-- every file it applies and refuses to re-apply a recorded one
-- (tools/apply_migrations_supabase.sh, drift guard). An edited 0090 is drift and
-- blocks every apply behind it; a new file is simply applied.

create or replace function delete_my_account() returns void
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := auth.uid();
  v_balance bigint;
begin
  if v_uid is null then
    raise exception using errcode = 'P0001', message = 'delete_my_account:not_signed_in';
  end if;
  if not exists (select 1 from users where id = v_uid and deleted_at is null) then
    raise exception using errcode = 'P0001', message = 'delete_my_account:profile_missing';
  end if;

  -- a rider holding cash is refused: the ledger would keep pointing at a person
  -- with no name left to reconcile against
  select coalesce(sum(amount), 0) into v_balance
    from ledger_entries
   where account_type = 'rider' and account_id = v_uid;
  if v_balance <> 0 then
    raise exception using errcode = 'P0001', message = 'rider:cash_unsettled';
  end if;
  if rider_has_active_part(v_uid) then
    raise exception using errcode = 'P0001', message = 'rider:active_part';
  end if;

  if exists (
    select 1
      from orders o
      join order_parts p on p.order_id = o.id
      join status_steps ss on ss.flow_code = p.flow_code and ss.code = p.status_code
     where o.customer_id = v_uid and not ss.is_terminal
  ) then
    raise exception using errcode = 'P0001', message = 'delete_my_account:active_order';
  end if;

  perform set_config('marketak.profile_writer', 'on', true);

  update users
     set display_name = null,
         email = null,
         phone = null,
         profile_complete = false,
         deleted_at = now()
   where id = v_uid;

  update addresses
     set line = null, phone = null, label = null, is_default = false,
         deleted_at = coalesce(deleted_at, now())
   where user_id = v_uid;

  delete from device_tokens where user_id = v_uid;
end $$;

-- same grants as 0075: the app calls it, nobody else
revoke execute on function delete_my_account() from public;
grant execute on function delete_my_account() to authenticated;
