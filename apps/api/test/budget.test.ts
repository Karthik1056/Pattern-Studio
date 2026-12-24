import assert from 'node:assert/strict';
import {test} from 'node:test';
import {mkdtempSync, rmSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {openBudget} from '../src/budget.ts';

test('provider reservations survive restart and roll over on a new UTC day', () => {
  const directory = mkdtempSync(join(tmpdir(), 'pattern-studio-budget-'));
  const path = join(directory, 'test.sqlite');
  const limits = {dailyGenerations: 5, dailySpend: 100, callReserve: 50};
  const today = new Date('2026-12-17T23:50:00Z');
  try {
    const first = openBudget(path, limits);
    first.beforeProviderCall(today);
    first.close();
    const second = openBudget(path, limits);
    try {
      second.beforeProviderCall(today);
      assert.throws(() => second.beforeProviderCall(today), {status: 429});
      second.beforeProviderCall(new Date('2026-12-18T00:00:00Z'));
    } finally {
      second.close();
    }
  } finally {
    rmSync(directory, {recursive: true, force: true});
  }
});

test('one request lease and two attempts per id, with stable request identity', () => {
  const db = openBudget(':memory:', {dailyGenerations: 5, dailySpend: 100, callReserve: 50});
  try {
    const now = new Date();
    const {started} = db.start('attempt-a', 'ARR.SW.9', now);
    assert.throws(() => db.start('attempt-b', 'ARR.SW.9', now), {status: 429});
    assert.throws(() => db.start('attempt-a', 'ARR.SW.1', now), {status: 409});
    db.finish('attempt-a', started, null);
    const retry = db.start('attempt-a', 'ARR.SW.9', now);
    db.finish('attempt-a', retry.started, null);
    assert.throws(() => db.start('attempt-a', 'ARR.SW.9', now), {status: 409});
  } finally {
    db.close();
  }
});
