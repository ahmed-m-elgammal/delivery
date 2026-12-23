// The wallet screen's whole state, in one shape.
//
// It lives apart from the hook that fills it because the view imports the shape
// and not the logic: a component that only renders should not pull in the client,
// the repository and every action, and the hook has a line budget to keep.
import type { WithdrawalRequest } from '../domain/withdrawals';
import type { ConfirmationText } from '../domain/wallet-sends';
import type {
  CheckoutCap,
  InboundMessage,
  OrderMatch,
  WalletFailure,
  WalletFailureFrom,
  WalletOutcome,
} from '../domain/wallet';
import type { WithdrawalView } from './useWithdrawals';

export interface AdminWalletState {
  status: 'loading' | 'error' | 'ready';
  rows: InboundMessage[];
  /** Every message the filter matched, not just the page on screen. */
  total: number;
  loadingMore: boolean;
  /** what is left in each wallet, for the strip above the ledger */
  cap: CheckoutCap | null;
  /** the strip could not be read: a different thing from "no limit" */
  capFailed: boolean;
  matches: OrderMatch[];
  /** the outcome the list is narrowed to, or null for all of them */
  outcome: WalletOutcome | null;
  setOutcome: (outcome: WalletOutcome | null) => void;
  failure: WalletFailure | null;
  /** the date the server named in the refusal, when it named one */
  failureDetail: string | null;
  failureFrom: WalletFailureFrom | null;
  busy: boolean;
  reload: () => void;
  loadMore: () => void;
  findOrders: (query: string) => Promise<void>;
  clearMatches: () => void;
  attach: (messageId: string, orderId: string, amountPiasters?: number | null) => Promise<boolean>;
  /** the message whose attach sheet is open, or null */
  attaching: InboundMessage | null;
  openAttach: (message: InboundMessage) => void;
  closeAttach: () => void;
  /** the message whose dismissal is being confirmed, or null */
  dismissing: InboundMessage | null;
  openDismiss: (message: InboundMessage) => void;
  closeDismiss: () => void;
  dismiss: (reason: string) => Promise<boolean>;
  restore: (messageId: string) => Promise<boolean>;
  /**
   * The money went back to the customer's balance. `claimId` says which record
   * owes it: the claim, or the message itself when the money never had an order.
   */
  refundPaid: (messageId: string, claimId: string | null) => Promise<boolean>;
  /** what customers are waiting on: their balance, sent back in cash */
  withdrawals: WithdrawalRequest[];
  /** the withdrawals read failed: a different thing from nobody waiting */
  withdrawalsFailed: boolean;
  /** the waiting list, or the record of what has already been dealt with */
  withdrawalsView: WithdrawalView;
  setWithdrawalsView: (view: WithdrawalView) => void;
  withdrawalsHistory: WithdrawalRequest[];
  withdrawalsHistoryFailed: boolean;
  /** the record's first read is in flight: unknown, not empty */
  withdrawalsHistoryLoading: boolean;
  /** how many the record matched, when the server counts them */
  withdrawalsHistoryTotal: number | null;
  markWithdrawalSent: (id: string) => Promise<boolean>;
  cancelWithdrawal: (id: string, reason: string) => Promise<boolean>;
  /** the confirmation texts that gave up, and the way to try one again */
  sends: ConfirmationText[];
  sendsFailed: boolean;
  retrySend: (id: string) => Promise<boolean>;
}
