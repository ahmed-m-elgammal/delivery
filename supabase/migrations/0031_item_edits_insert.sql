-- 0031: a vendor member can queue a proposed item (menu import, new item).
-- Live items stay approved content (0018, rules-v1 13.1): this only lets the
-- vendor's own session add a PENDING row to item_edits. Approving it is the
-- server function in 0032. Reading their own queue is item_edits_vendor (0017).
--
-- The check pins everything a vendor must not choose: the row is pending,
-- authored by the caller, for a vendor they belong to, with no reviewer, and
-- if it edits an existing item (item_id not null) that item is the same
-- vendor's. No update or delete policy exists, so a queued row cannot be
-- changed or withdrawn by the client; withdraw is a later decision.
create policy item_edits_vendor_insert on item_edits for insert
  with check (
    is_vendor_member(vendor_id)
    and status = 'pending'
    and submitted_by = (select auth.uid())
    and reviewed_by is null
    and reviewed_at is null
    and review_note is null
    and (item_id is null
         or exists (select 1 from items i
                    where i.id = item_edits.item_id
                      and i.vendor_id = item_edits.vendor_id))
  );
