// One shape for every list the server caps (en); merged into en.ts.
// The number that is a total stays a total, and the list says which way it was
// cut, in the same words on every screen.
export const enLists: Record<string, string> = {
  'list.capped.oldest': 'The list shows the oldest {shown}.',
  'list.capped.of': 'The list shows {shown} of {total}, oldest first.',
};
