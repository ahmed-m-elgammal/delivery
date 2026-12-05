// A repository a test controls: it answers with what the test queued, in order,
// and a queued Error is thrown instead. A screen can therefore be made to fail
// its second read and nothing else, which is the shape of a refresh that broke.
export interface StubReads<T> {
  read: () => Promise<T>;
  /** How many times the screen asked, so a test can prove it did not ask twice. */
  calls: number;
}

export function stubReads<T>(...answers: (T | Error)[]): StubReads<T> {
  let next = 0;
  const stub: StubReads<T> = {
    calls: 0,
    read: () => {
      stub.calls += 1;
      const answer = answers[Math.min(next, answers.length - 1)];
      next += 1;
      return answer instanceof Error ? Promise.reject(answer) : Promise.resolve(answer);
    },
  };
  return stub;
}
