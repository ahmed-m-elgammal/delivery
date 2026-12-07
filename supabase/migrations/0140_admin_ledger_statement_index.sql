-- 0140: the ledger is indexed in the order the statement reads it.
--
-- 0139's statement asks for one account's entries, newest first, from a page
-- boundary, and reads one row past the page:
--
--   where account_type = p_type and account_id = p_account and id < p_before
--   order by id desc limit v_size + 1
--
-- The index that exists (0012: ledger_entries (account_type, account_id,
-- created_at)) answers the account filter but hands the rows back in
-- created_at order, so the newest page needs a sort of every entry the account
-- ever had. With the index below, the same read walks newest-first, stops after
-- the page, and the day window's created_at test filters rows it was already
-- walking.
--
-- Reasoned from the query and from 0012's index, not from a measured plan: the
-- build environment has the psql client and no server, so nothing here ran
-- explain. The db job applies this and the statement tests run against it.

create index if not exists ledger_entries_account_id_idx
  on ledger_entries (account_type, account_id, id desc);
