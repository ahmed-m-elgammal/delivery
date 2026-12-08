// The settlements screen's own refusal line (ar). A signed-out or not-allowed
// answer is not a connection problem, so it says so instead of blaming the network.
export const arSettlements: Record<string, string> = {
  'admin.settlements.error.notAllowed': 'التسويات للأدمن بس',
  'admin.settlements.error.notAllowedHint': 'ادخل بحساب أدمن عشان تشوفها.',
  'admin.settlements.dayLabel': 'اليوم',
  'admin.settlements.dayAll': 'كل الأيام',
  'admin.settlements.noEntriesOnDay': 'مفيش حركة يوم {day}.',
  'admin.settlements.movementTitle': 'إجمالي اليوم (كل الحركات)',
  'admin.settlements.lastSettledLabel': 'آخر تسوية',
  'admin.settlements.statementFailed': 'مقدرناش نقرا كشف الحساب.',
  'admin.settlements.statementFailedDay': 'مقدرناش نقرا اليوم ده.',
};
