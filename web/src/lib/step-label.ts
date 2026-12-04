// Status codes are snake_case in the database ('on_the_way', 'ready_for_pickup')
// and camelCase in the step labels ('admin.orders.step.onTheWay').
export function stepLabelKey(code: string): string {
  const camel = code.replace(/_([a-z])/g, (_, letter: string) => letter.toUpperCase());
  return `admin.orders.step.${camel}`;
}
