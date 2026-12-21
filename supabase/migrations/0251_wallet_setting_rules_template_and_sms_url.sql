-- 0251: the two wallet settings no screen could save.
--
-- The USSD code a customer's phone dials (0242) and the address of the
-- wallet-sms function (0244) are both rows in settings. Neither has a row in
-- setting_rules, and update_settings refuses a key it has no rule for (0049).
-- So the only way to change either one today is a direct write to the database
-- - the exact thing 0049 was written to end - and a Wallets tab added later
-- would be refused on save, which looks like a broken screen and not like a
-- missing rule.
--
-- This migration is the rule and nothing else. The screen that edits these is
-- PR #792 (the Wallets tab); this is what it needs underneath it.
--
-- Two new kinds, because neither value is a number, a flag or a choice:
--
--   template  the USSD code with {price} and {number} in it. Both holes are
--             required. A template missing one dials the wrong amount or the
--             wrong wallet, and the money lands nowhere or on another number -
--             a customer standing in front of the door with a payment that
--             never arrived. 120 characters is well past any USSD string; the
--             limit is here to stop a pasted sentence, not to size the code.
--
--   url       the endpoint the SMS outbox posts to. http or https and no
--             spaces, because net.http_post refuses anything else and a value
--             that cannot be posted to is an outbox that never drains. It stays
--             nullable: the deploy workflow fills it, and until it is filled
--             the sweep leaves the messages pending (0244) rather than failing
--             a payment.

-- The kind check is dropped by name-of-shape rather than by a guessed
-- constraint name: `create table` names it setting_rules_kind_check, but a
-- database that got the table another way would keep the old list and silently
-- refuse the two new kinds below.
do $$
declare
  c record;
begin
  for c in
    select conname from pg_constraint
     where conrelid = 'setting_rules'::regclass
       and contype = 'c'
       and pg_get_constraintdef(oid) ilike '%kind%'
  loop
    execute format('alter table setting_rules drop constraint %I', c.conname);
  end loop;
end $$;

alter table setting_rules add constraint setting_rules_kind_check
  check (kind in ('bool', 'int', 'number', 'piasters', 'choice', 'phone', 'template', 'url'));

create or replace function setting_value_ok(r setting_rules, v jsonb)
returns boolean
language plpgsql immutable set search_path = public as $$
declare
  v_text text;
begin
  if v is null or v = 'null'::jsonb then
    return r.nullable;
  end if;
  case r.kind
    when 'bool' then
      return jsonb_typeof(v) = 'boolean';
    when 'choice' then
      return r.options @> v;
    when 'phone' then
      return jsonb_typeof(v) = 'string' and (v #>> '{}') ~ '^\+?[0-9]{7,15}$';
    when 'template' then
      if jsonb_typeof(v) <> 'string' then
        return false;
      end if;
      v_text := v #>> '{}';
      return length(v_text) between 1 and 120
         and position('{price}' in v_text) > 0
         and position('{number}' in v_text) > 0;
    when 'url' then
      if jsonb_typeof(v) <> 'string' then
        return false;
      end if;
      v_text := v #>> '{}';
      return length(v_text) between 8 and 300
         and v_text ~ '^https?://[^[:space:]]+$';
    when 'number' then
      return jsonb_typeof(v) = 'number'
        and (v #>> '{}')::numeric between r.min_value and r.max_value;
    else
      -- int and piasters are whole numbers: money is never a fraction
      return jsonb_typeof(v) = 'number'
        and (v #>> '{}')::numeric = trunc((v #>> '{}')::numeric)
        and (v #>> '{}')::numeric between r.min_value and r.max_value;
  end case;
end;
$$;

insert into setting_rules (key, kind, min_value, max_value, options, nullable) values
  ('wallet_payment_ussd_template', 'template', null, null, null, false),
  ('wallet_sms_function_url', 'url', null, null, null, true)
on conflict (key) do nothing;
