// The one line per check, and the count the exit code is built from. Every leg
// module reports through this, so a split across files still fails the run the
// same way a single file did.

let failures = 0;

export function report(step, ok, observed) {
  if (!ok) failures++;
  console.log(`${ok ? 'PASS' : 'FAIL'} | ${step} | ${observed}`);
}

export const failureCount = () => failures;
