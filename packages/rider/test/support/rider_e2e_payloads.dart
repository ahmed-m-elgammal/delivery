/// The server's own payloads. Not hand-written figures: each string below is
/// rider_statement(...) or rider_order_history(...) exactly as the function
/// returned it, captured from PostgreSQL 16 with
/// 0147_rider_statement_order_totals and 0148_rider_order_history applied, over
/// the fixture in supabase/tests/0150_tester_money_history_presence.sql.
///
/// One split order: 2 x 8000 (vendor A) + 1 x 6000 (vendor B), fee 3125,
/// commission 20 percent, so the earning is 2500. The money tab's figures below
/// are the database's, and a change to the arithmetic that does not change
/// these strings has changed nothing a rider sees.

library;

/// `st1`
const String statementOneBag = r'''{"rows":[{"id":410,"net":16625,"note":null,"amount":-2500,"earned":2500,"ended_at":"2026-12-08T06:29:27.766586+02:00","collected":19125,"created_at":"2026-12-08T06:29:27.766586+02:00","entry_type":"rider_earning","order_code":"MK-000284"}],"earned":2500,"balance":16625,"paid_out":0,"collected":19125,"handed_in":0,"is_online":true}''';

/// `st2a`
const String statementPageOne = r'''{"rows":[{"id":413,"net":22625,"note":null,"amount":6000,"earned":2500,"ended_at":"2026-12-08T06:29:27.766586+02:00","collected":25125,"created_at":"2026-12-08T06:38:27.766586+02:00","entry_type":"cash_collected","order_code":"MK-000284"},{"id":410,"net":22625,"note":null,"amount":-2500,"earned":2500,"ended_at":"2026-12-08T06:29:27.766586+02:00","collected":25125,"created_at":"2026-12-08T06:38:27.766586+02:00","entry_type":"rider_earning","order_code":"MK-000284"}],"earned":2500,"balance":22625,"paid_out":0,"collected":25125,"handed_in":0,"is_online":true}''';

/// `st2b`
const String statementPageTwo = r'''{"rows":[{"id":409,"net":22625,"note":null,"amount":19125,"earned":2500,"ended_at":"2026-12-08T06:29:27.766586+02:00","collected":25125,"created_at":"2026-12-08T06:38:27.766586+02:00","entry_type":"cash_collected","order_code":"MK-000284"}],"earned":2500,"balance":22625,"paid_out":0,"collected":25125,"handed_in":0,"is_online":true}''';

/// `st4`
const String statementSettled = r'''{"rows":[{"id":416,"net":null,"note":null,"amount":2500,"earned":null,"ended_at":null,"collected":null,"created_at":"2026-12-08T06:29:27.766586+02:00","entry_type":"settlement","order_code":null},{"id":415,"net":null,"note":"a delivery credited after the hand-in","amount":-2500,"earned":null,"ended_at":null,"collected":null,"created_at":"2026-12-08T06:29:27.766586+02:00","entry_type":"rider_earning","order_code":null},{"id":414,"net":null,"note":null,"amount":-22625,"earned":null,"ended_at":null,"collected":null,"created_at":"2026-12-08T06:29:27.766586+02:00","entry_type":"settlement","order_code":null},{"id":413,"net":22625,"note":null,"amount":6000,"earned":2500,"ended_at":"2026-12-08T06:29:27.766586+02:00","collected":25125,"created_at":"2026-12-08T06:38:27.766586+02:00","entry_type":"cash_collected","order_code":"MK-000284"},{"id":410,"net":22625,"note":null,"amount":-2500,"earned":2500,"ended_at":"2026-12-08T06:29:27.766586+02:00","collected":25125,"created_at":"2026-12-08T06:38:27.766586+02:00","entry_type":"rider_earning","order_code":"MK-000284"},{"id":409,"net":22625,"note":null,"amount":19125,"earned":2500,"ended_at":"2026-12-08T06:29:27.766586+02:00","collected":25125,"created_at":"2026-12-08T06:38:27.766586+02:00","entry_type":"cash_collected","order_code":"MK-000284"}],"earned":5000,"balance":0,"paid_out":2500,"collected":25125,"handed_in":22625,"is_online":true}''';

/// `h1`
const String historyWhileLive = r'''{"rows":[]}''';

/// `h2`
const String historyWhenDone = r'''{"rows":[{"at":"2026-12-08T06:29:27.766586+02:00","id":461,"order_code":"MK-000284","status_code":"delivered"}]}''';
