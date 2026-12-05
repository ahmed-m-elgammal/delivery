// The demo build has no backend, so the failed-refresh state can only be reached
// through the fixture: `?demoFail=1` makes every read after the first one throw.
import assert from 'node:assert/strict';
import test from 'node:test';
import { demoReadDenied, demoReadFailed } from '../src/lib/demo-fail.ts';
import { demoSettlementsRepository } from '../src/features/admin-settlements/data/demo-settlements-repository.ts';
import { MoneyError } from '../src/features/admin-money/domain/money-error.ts';

const fakeWindow = (search: string) => {
  (globalThis as { window?: unknown }).window = { location: { search } };
};

const clearWindow = () => {
  delete (globalThis as { window?: unknown }).window;
};

test('a read succeeds once, then fails, with the parameter set', () => {
  fakeWindow('?demoFail=1');
  try {
    assert.equal(demoReadFailed('t.one'), false);
    assert.equal(demoReadFailed('t.one'), true);
    assert.equal(demoReadFailed('t.one'), true);
  } finally {
    clearWindow();
  }
});

test('each screen counts on its own, so one failure does not make another', () => {
  fakeWindow('?demoFail=1');
  try {
    assert.equal(demoReadFailed('t.a'), false);
    assert.equal(demoReadFailed('t.b'), false);
    assert.equal(demoReadFailed('t.a'), true);
    assert.equal(demoReadFailed('t.b'), true);
  } finally {
    clearWindow();
  }
});

test('without the parameter nothing fails', () => {
  fakeWindow('');
  try {
    assert.equal(demoReadFailed('t.plain'), false);
    assert.equal(demoReadFailed('t.plain'), false);
  } finally {
    clearWindow();
  }
});

test('the first read can be made to fail too, which is the load that never arrived', () => {
  fakeWindow('?demoFail=first');
  try {
    assert.equal(demoReadFailed('t.first'), true);
    assert.equal(demoReadFailed('t.first'), true);
  } finally {
    clearWindow();
  }
});

test('nothing fails where there is no window', () => {
  assert.equal(demoReadFailed('t.server'), false);
});

test('the refusal is its own mode, and it is not a broken read', () => {
  fakeWindow('?demoFail=denied');
  try {
    assert.equal(demoReadDenied(), true);
    assert.equal(demoReadFailed('t.denied'), false);
  } finally {
    clearWindow();
  }
});

test('the settlements demo answers a refused read with a not-allowed failure', async () => {
  fakeWindow('?demoFail=denied');
  try {
    await assert.rejects(
      demoSettlementsRepository.accounts('rider'),
      (error) => error instanceof MoneyError && error.failure === 'notAdmin',
    );
  } finally {
    clearWindow();
  }
});

test('a plain demo read is not denied', () => {
  fakeWindow('');
  try {
    assert.equal(demoReadDenied(), false);
  } finally {
    clearWindow();
  }
});
