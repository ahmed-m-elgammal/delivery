-- 0072: vendor sales insights. One read for the vendor dashboard's insights
-- screen: top items, orders by Cairo hour and weekday, the average basket and
-- the reject and cancel rates, for today, 7d or 30d.
--   vendor_sales_insights(p_vendor, p_period default '7d')
-- The vendor reads only their own numbers (is_vendor_member); an admin may read
-- any vendor, like vendor_payouts (0059). The window comes from admin_kpi_range
-- (0068): Cairo days, an unknown period raises admin_kpi:invalid_period.
--
-- Counting rules. A part counts by its created_at day. Held parts (is_held) are
-- in no figure. A part is "sold" unless its step is a reject or a cancel; sales
-- are the items_total of sold parts, the basket is sales / sold parts, rounded
-- to whole piasters. The reject and cancel rates are shares of all parts that
-- came in, in percent with one decimal. Top items count the lines of sold
-- parts that were not cancelled, by item, at the final price when there is one.
-- Rows with nothing in them are left out; the screen fills the empty hours.
-- Errors are P0001: vendor_insights:not_signed_in / not_your_vendor.

create or replace function vendor_sales_insights(p_vendor uuid, p_period text default '7d')
returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_from timestamptz; v_to timestamptz; v_days int;
begin
  if auth.uid() is null then
    raise exception using errcode = 'P0001', message = 'vendor_insights:not_signed_in';
  end if;
  if p_vendor is null or not (is_admin() or is_vendor_member(p_vendor)) then
    raise exception using errcode = 'P0001', message = 'vendor_insights:not_your_vendor';
  end if;
  select r.from_at, r.to_at, r.days into v_from, v_to, v_days from admin_kpi_range(p_period) r;
  return (
    with parts as (
      select p.id, p.items_total, p.created_at, s.kind
        from order_parts p
        join status_steps s on s.flow_code = p.flow_code and s.code = p.status_code
       where p.vendor_id = p_vendor and not p.is_held
         and p.created_at >= v_from and p.created_at <= v_to
    ), sold as (
      select * from parts where kind = 'normal'
    ), hr as (
      select extract(hour from created_at at time zone 'Africa/Cairo')::int as hour,
             count(*) as orders, sum(items_total)::bigint as sales
        from sold group by 1
    ), wd as (
      select extract(dow from created_at at time zone 'Africa/Cairo')::int as dow,
             count(*) as orders, sum(items_total)::bigint as sales
        from sold group by 1
    ), it as (
      select i.item_id, (array_agg(i.item_name order by p.created_at desc))[1] as name,
             sum(i.quantity)::bigint as quantity,
             sum(coalesce(i.final_total, i.line_total))::bigint as sales
        from order_items i join sold p on p.id = i.part_id
       where i.cancelled_at is null
       group by i.item_id
       order by sum(i.quantity) desc, sum(coalesce(i.final_total, i.line_total)) desc, i.item_id
       limit 10
    )
    select jsonb_build_object(
      'period', p_period, 'from_at', v_from, 'to_at', v_to, 'days', v_days,
      'received', (select count(*) from parts),
      'orders', (select count(*) from sold),
      'sales', (select coalesce(sum(items_total), 0)::bigint from sold),
      'avg_basket', (select coalesce(round(avg(items_total)), 0)::bigint from sold),
      'rejected', (select count(*) from parts where kind = 'reject'),
      'cancelled', (select count(*) from parts where kind = 'cancel'),
      'reject_rate', (select round(100.0 * count(*) filter (where kind = 'reject')
                                   / nullif(count(*), 0), 1) from parts),
      'cancel_rate', (select round(100.0 * count(*) filter (where kind = 'cancel')
                                   / nullif(count(*), 0), 1) from parts),
      'top_items', coalesce((select jsonb_agg(jsonb_build_object('item_id', t.item_id, 'name', t.name,
                       'quantity', t.quantity, 'sales', t.sales) order by t.quantity desc, t.sales desc, t.item_id)
                               from it t), '[]'::jsonb),
      'by_hour', coalesce((select jsonb_agg(to_jsonb(h) order by h.hour) from hr h), '[]'::jsonb),
      'by_weekday', coalesce((select jsonb_agg(to_jsonb(w) order by w.dow) from wd w), '[]'::jsonb))
  );
end $$;

revoke execute on function vendor_sales_insights(uuid, text) from public, anon;
grant execute on function vendor_sales_insights(uuid, text) to authenticated;
