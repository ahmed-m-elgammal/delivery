-- 0273: the wallet column, before the migration that backfills it.
--
-- 0237 landed without this column: the branch that wanted it edited a recorded
-- file, which the immutability gate refuses and the shared project never
-- re-applies. The column has to exist before 0275 recomputes it for the rows
-- already stored, so it arrives here, at the last free number before that file,
-- and the rest of the change (the indexes, the trigger, the backfill of the
-- rows written since) is in 0307.
alter table inbound_wallet_messages
  add column if not exists wallet text;

comment on column inbound_wallet_messages.wallet is
  'Which of our wallet numbers this message belongs to, decided by wallet_of_message from the text, the handset number and the SIM slot. A column rather than an expression because it depends on settings.';
