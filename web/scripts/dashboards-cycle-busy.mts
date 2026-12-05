// The shared test project is busy. A statement that runs while another
// workflow is seeding or cleaning up comes back as 57014 ("canceling statement
// due to statement timeout"), which says nothing about the product: the order
// was never placed, so every Realtime step after it reads a silence that is not
// a bug. place_order is the one call that matters here, so it is retried on
// that code alone; any other error is returned on the first try, and a retried
// call that succeeds is printed so the run shows the project was loaded.
export const isBusyDb = (e: { code?: string; message?: string } | null | undefined) =>
  !!e && (e.code === '57014' || /statement timeout|canceling statement/i.test(e.message ?? ''));

interface RpcResult<T> {
  data: T;
  error: { code?: string; message?: string } | null;
}

export async function withBusyRetry<T>(
  label: string,
  run: () => PromiseLike<RpcResult<T>>,
  attempts = 3,
): Promise<RpcResult<T>> {
  let result = await run();
  for (let attempt = 1; attempt < attempts && isBusyDb(result.error); attempt += 1) {
    console.log(
      `retry ${attempt}/${attempts - 1} for ${label}: the test project was busy (${result.error?.code ?? 'timeout'})`,
    );
    await new Promise((resolve) => setTimeout(resolve, 2000 * attempt));
    result = await run();
  }
  return result;
}
