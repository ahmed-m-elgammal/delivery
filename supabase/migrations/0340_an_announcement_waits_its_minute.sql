-- 0340: an admin writes an announcement in Arabic and English, it waits its
-- minute, and it can still be called back before it goes.
--
-- Ali, 25 Dec 2026: a screen in the admin console for custom notifications,
-- written in both languages, where each phone receives the language it reads.
-- No separate notification channel: an announcement rides the same channel as
-- the order pushes and is muted with them.
--
-- This is the one place the server sends words, and Ali amended rule 2 for it.
-- Both languages are stored on the row; the function sends each phone the one
-- its device_tokens.locale names. An order push still sends keys only.
--
-- Three things the spec asked for and this file enforces rather than trusting
-- the screen: reach is counted here, never sent by the client; a send with no
-- device is refused and recorded; a big send needs a typed confirmation. A
-- push cannot be recalled, so a send waits at least a minute and stays
-- cancelable until it goes.

alter table push_dispatches add column if not exists attempts int not null default 0;
-- When the sweep last handed this row to the function. Separate from
-- started_at on purpose: started_at is the function's claim, and the sweep
-- filling it would make every claim find nothing to send.
alter table push_dispatches add column if not exists posted_at timestamptz;

-- the three settings this work adds, each with the rule the settings screen
-- checks a new value against (0049)
insert into setting_rules (key, kind, min_value, max_value, options, nullable) values
  ('push_pool_enabled', 'bool', null, null, null, false),
  ('announcement_confirm_threshold', 'int', 1, 100000, null, false),
  ('announcement_min_delay_sec', 'int', 60, 3600, null, false)
on conflict (key) do nothing;

insert into settings (key, value, description) values
  ('push_pool_enabled', 'true'::jsonb,
   'Push every free rider when an order enters the pool'),
  ('announcement_confirm_threshold', '200'::jsonb,
   'Reach at or above which an announcement needs a typed confirmation'),
  ('announcement_min_delay_sec', '60'::jsonb,
   'Shortest wait between writing an announcement and it going, so it can be called back')
on conflict (key) do nothing;

create table if not exists announcements (
  id uuid primary key default gen_random_uuid(),
  title_ar text not null check (char_length(title_ar) between 1 and 120),
  title_en text not null check (char_length(title_en) between 1 and 120),
  body_ar text not null check (char_length(body_ar) between 1 and 500),
  body_en text not null check (char_length(body_en) between 1 and 500),
  image_url text check (image_url is null or char_length(image_url) <= 500),
  target_count int not null,
  scheduled_for timestamptz not null,
  dispatch_id uuid references push_dispatches (id) on delete set null,
  created_by uuid not null references users (id),
  created_at timestamptz not null default now(),
  canceled_at timestamptz,
  canceled_by uuid references users (id)
);

comment on table announcements is
  'An admin announcement, in both languages, with the moment it is due and who wrote it. The push it becomes is a push_dispatches row of kind announcement.';

alter table announcements enable row level security;

drop policy if exists announcements_admin_read on announcements;
create policy announcements_admin_read on announcements
  for select to authenticated using (is_admin());

create index if not exists announcements_recent on announcements (created_at desc);

-- a dispatch that names an announcement names one that exists
do $$
begin
  if not exists (
    select 1 from pg_constraint where conname = 'push_dispatches_announcement_fk') then
    alter table push_dispatches
      add constraint push_dispatches_announcement_fk
      foreign key (announcement_id) references announcements (id) on delete cascade;
  end if;
end $$;

-- What the composer shows as reach before anything is written.
create or replace function announcement_reach() returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
begin
  perform announcement_guard();
  return (
    select jsonb_build_object(
      'devices', count(*),
      'ar', count(*) filter (where coalesce(locale, 'ar') = 'ar'),
      'en', count(*) filter (where locale = 'en'))
      from device_tokens
  );
end $$;

create or replace function announcement_guard() returns uuid
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := (select auth.uid());
begin
  if v_uid is null then
    raise exception 'announcement:not_signed_in' using errcode = 'P0001';
  end if;
  if not is_admin() then
    raise exception 'announcement:not_admin' using errcode = 'P0001';
  end if;
  return v_uid;
end $$;

-- Write the announcement and its dispatch. Returns what the screen needs to
-- say back: the reach, when it goes, and whether the caller still has to
-- confirm. Nothing is sent from here; the sweep does that at its minute.
create or replace function send_announcement(
  p_title_ar text,
  p_title_en text,
  p_body_ar text,
  p_body_en text,
  p_image_url text default null,
  p_delay_seconds int default null,
  p_confirmed boolean default false
) returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := announcement_guard();
  v_devices int;
  v_threshold int := coalesce(setting_num('announcement_confirm_threshold'), 200)::int;
  v_min_delay int := coalesce(setting_num('announcement_min_delay_sec'), 60)::int;
  v_delay int;
  v_when timestamptz;
  v_announcement uuid;
  v_dispatch uuid;
begin
  if coalesce(btrim(p_title_ar), '') = '' or coalesce(btrim(p_title_en), '') = ''
     or coalesce(btrim(p_body_ar), '') = '' or coalesce(btrim(p_body_en), '') = '' then
    raise exception 'announcement:missing_language' using errcode = 'P0001';
  end if;
  if p_image_url is not null and btrim(p_image_url) <> ''
     and btrim(p_image_url) !~ '^https://' then
    raise exception 'announcement:bad_image' using errcode = 'P0001';
  end if;
  -- a push is read in a notification shade, and a megabyte of text is not an
  -- announcement: the limit is here as well as on the screen, because the
  -- screen is not the only thing that can call this
  if char_length(btrim(p_title_ar)) > 120 or char_length(btrim(p_title_en)) > 120
     or char_length(btrim(p_body_ar)) > 500
     or char_length(btrim(p_body_en)) > 500
     or char_length(btrim(coalesce(p_image_url, ''))) > 500 then
    raise exception 'announcement:too_long' using errcode = 'P0001';
  end if;

  select count(*)::int into v_devices from device_tokens;

  -- Nobody to tell: refused, and the attempt is on the record so a send that
  -- looked like it went can be explained.
  if v_devices = 0 then
    insert into push_dispatches (kind, type, state, target_count, finished_at, note)
    values ('announcement', 'announcement', 'skipped', 0, now(), 'no_devices')
    returning id into v_dispatch;
    -- the row this refusal wrote is a dispatch, not an announcement: naming
    -- an announcement that was never created would point the trail at nothing
    insert into audit_log (actor_id, action, table_name, row_id, diff)
    values (v_uid, 'announcement_refused', 'push_dispatches', v_dispatch::text,
            jsonb_build_object('reason', 'no_devices'));
    return jsonb_build_object('refused', 'no_devices', 'dispatch_id', v_dispatch,
                              'reach', 0);
  end if;

  if v_devices >= v_threshold and not coalesce(p_confirmed, false) then
    return jsonb_build_object('needs_confirmation', true, 'reach', v_devices,
                              'threshold', v_threshold);
  end if;

  v_delay := greatest(coalesce(p_delay_seconds, v_min_delay), v_min_delay);
  v_when := now() + make_interval(secs => v_delay);

  insert into announcements (title_ar, title_en, body_ar, body_en, image_url,
                             target_count, scheduled_for, created_by)
  values (btrim(p_title_ar), btrim(p_title_en), btrim(p_body_ar), btrim(p_body_en),
          nullif(btrim(coalesce(p_image_url, '')), ''), v_devices, v_when, v_uid)
  returning id into v_announcement;

  insert into push_dispatches (kind, type, announcement_id, scheduled_for, target_count)
  values ('announcement', 'announcement', v_announcement, v_when, v_devices)
  returning id into v_dispatch;

  update announcements set dispatch_id = v_dispatch where id = v_announcement;

  insert into audit_log (actor_id, action, table_name, row_id, diff)
  values (v_uid, 'announcement_send', 'announcements', v_announcement::text,
          jsonb_build_object('reach', v_devices, 'scheduled_for', v_when,
                             'image', p_image_url is not null));

  return jsonb_build_object('announcement_id', v_announcement,
                            'dispatch_id', v_dispatch,
                            'reach', v_devices,
                            'scheduled_for', v_when,
                            'delay_seconds', v_delay);
end $$;

-- Call it back before it goes. A push already sent cannot be recalled, so
-- after the moment this answers not_cancelable and says why.
create or replace function cancel_announcement(p_id uuid) returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := announcement_guard();
  v_row announcements;
begin
  select * into v_row from announcements where id = p_id for update;
  if not found then
    raise exception 'announcement:not_found' using errcode = 'P0001';
  end if;
  if v_row.canceled_at is not null then
    return jsonb_build_object('canceled', false, 'reason', 'already_canceled');
  end if;
  if v_row.scheduled_for <= now() then
    return jsonb_build_object('canceled', false, 'reason', 'already_gone');
  end if;

  update announcements
     set canceled_at = now(), canceled_by = v_uid
   where id = p_id;

  update push_dispatches
     set state = 'skipped', note = 'canceled', finished_at = now()
   where id = v_row.dispatch_id and state = 'pending';

  -- the diff names the moment it was due: that is what the cancellation took
  -- away, and the row itself carries who called it back and when
  insert into audit_log (actor_id, action, table_name, row_id, diff)
  values (v_uid, 'announcement_cancel', 'announcements', p_id::text,
          jsonb_build_object('scheduled_for', v_row.scheduled_for));

  return jsonb_build_object('canceled', true, 'announcement_id', p_id);
end $$;

-- The minute hand: hand every due announcement to send-push. Guarded the same
-- way 0047 guards its call, and safe to run twice: a dispatch already started
-- inside the last five minutes is left alone.
create or replace function dispatch_due_announcements() returns int
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_url text := (select value #>> '{}' from settings where key = 'push_function_url');
  v_row record;
  v_count int := 0;
  v_attempts int := 5;
begin
  if v_url is null or v_url = '' then
    return 0;
  end if;
  if to_regprocedure('net.http_post(text,jsonb,jsonb,jsonb,integer)') is null then
    return 0;
  end if;

  -- Give up on a row the function never finished: a crash mid-send leaves the
  -- same shape as a claim that never landed, and re-posting for ever is worse
  -- than saying it failed.
  update push_dispatches
     set state = 'failed', note = 'never_finished', finished_at = now()
   where kind = 'announcement' and state = 'pending'
     and attempts >= v_attempts;
  for v_row in
    select d.id from push_dispatches d
      join announcements a on a.id = d.announcement_id
     where d.kind = 'announcement' and d.state = 'pending'
       and d.scheduled_for <= now()
       and a.canceled_at is null
       and (d.posted_at is null or d.posted_at < now() - interval '5 minutes')
     order by d.scheduled_for
     limit 20
  loop
    begin
      execute 'select net.http_post(url := $1, body := $2, '
           || 'headers := ''{"Content-Type": "application/json"}''::jsonb)'
        using v_url, jsonb_build_object('dispatch_id', v_row.id);
      -- posted_at, not started_at: the claim in the function is a PATCH
      -- filtered on started_at being empty, so the sweep must leave it empty.
      update push_dispatches
         set posted_at = now(), attempts = attempts + 1
       where id = v_row.id;
      v_count := v_count + 1;
    exception when others then
      null;
    end;
  end loop;
  return v_count;
end $$;

do $$
begin
  if exists (select 1 from pg_available_extensions where name = 'pg_cron') then
    create extension if not exists pg_cron;
    -- a re-run must not leave a second job with the same name behind
    if exists (select 1 from cron.job where jobname = 'announcement-sweep') then
      perform cron.unschedule('announcement-sweep');
    end if;
    perform cron.schedule('announcement-sweep', '* * * * *',
                          'select public.dispatch_due_announcements()');
  else
    raise notice 'pg_cron is not available here; announcement sweep is not scheduled';
  end if;
end $$;

-- The Sent tab: every announcement with what happened to it, newest first.
create or replace function announcements_sent(p_limit int default 50) returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
begin
  perform announcement_guard();
  return coalesce((
    select jsonb_agg(row_to_json(s))
      from (
        select a.id, a.title_ar, a.title_en, a.body_ar, a.body_en, a.image_url,
               a.target_count, a.scheduled_for, a.created_at, a.canceled_at,
               u.display_name as created_by,
               d.state, d.sent_count, d.dropped_count, d.failed_count, d.note
          from announcements a
          left join push_dispatches d on d.id = a.dispatch_id
          left join users u on u.id = a.created_by
         order by a.created_at desc
         limit greatest(1, least(coalesce(p_limit, 50), 200))
      ) s), '[]'::jsonb);
end $$;

revoke execute on function announcement_guard() from public, anon;
revoke execute on function announcement_reach() from public, anon;
revoke execute on function send_announcement(text, text, text, text, text, int, boolean) from public, anon;
revoke execute on function cancel_announcement(uuid) from public, anon;
revoke execute on function dispatch_due_announcements() from public, anon, authenticated;
revoke execute on function announcements_sent(int) from public, anon;
grant execute on function announcement_reach() to authenticated;
grant execute on function send_announcement(text, text, text, text, text, int, boolean) to authenticated;
grant execute on function cancel_announcement(uuid) to authenticated;
grant execute on function announcements_sent(int) to authenticated;
