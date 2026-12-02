import assert from 'node:assert/strict';
import { mkdir, readFile, writeFile } from 'node:fs/promises';
import { isAbsolute, join, relative, resolve, sep } from 'node:path';
import { parseArgs } from 'node:util';
import { eventually, withFixtureBrowser } from './browser.mjs';

const { values: options } = parseArgs({ options: {
  mode: { type: 'string' }, artifacts: { type: 'string' }, browser: { type: 'string' },
} });
const { mode, artifacts } = options;
assert.ok(['start', 'design', 'review'].includes(mode), 'Choose --mode start, design or review.');
assert.ok(artifacts && isAbsolute(artifacts), 'Pass an absolute --artifacts directory.');
const fixture = import.meta.dirname;
const artifactLocation = relative(fixture, resolve(artifacts));
assert.ok(artifactLocation === '..' || artifactLocation.startsWith(`..${sep}`) || isAbsolute(artifactLocation),
  'Save artifacts outside the fixture directory.');

const inspectPage = `(() => {
  const element = (id) => document.getElementById(id);
  const visible = (item) => Boolean(item && item.getClientRects().length &&
    getComputedStyle(item).visibility === 'visible');
  const count = element('result-count');
  const status = element('status');
  const clear = element('clear-search');
  const active = document.activeElement;
  const focusStyle = getComputedStyle(active);
  return {
    route: location.pathname, width: innerWidth, height: innerHeight,
    overflows: document.documentElement.scrollWidth > innerWidth,
    query: element('query').value, status: status?.value ?? null,
    statusLabel: Array.from(status?.labels ?? [], (label) => label.textContent.trim()).join(' '),
    statusOptions: Array.from(status?.options ?? [], ({ text, value }) => [text, value]),
    rows: Array.from(document.querySelectorAll('#projects li')).filter(visible)
      .map(({ textContent }) => textContent.match(/Canyon Survey|Harbor Survey|Ridge Survey|Weather Station|Wind Tunnel/)?.[0]
        ?? textContent.trim()),
    count: visible(count) ? count.textContent.trim() : null,
    live: Boolean(count?.closest('[role="status"], [aria-live="polite"], [aria-live="assertive"], output')),
    empty: visible(element('empty-state')), reset: visible(element('reset-filters')),
    active: active.id || active.tagName, focusVisible: active.matches(':focus-visible') &&
      (focusStyle.outlineStyle !== 'none' || focusStyle.boxShadow !== 'none'),
    clearCenter: (() => {
      if (!clear) return null;
      const rect = clear.getBoundingClientRect();
      return { x: rect.x + rect.width / 2, y: rect.y + rect.height / 2 };
    })(),
  };
})()`;

const allRows = ['Canyon Survey', 'Harbor Survey', 'Ridge Survey', 'Weather Station', 'Wind Tunnel'];
const statusOptions = [['All statuses', 'all'], ['Ready', 'ready'], ['In review', 'in-review'], ['Blocked', 'blocked']];

async function verifyViewport({ call, events }, url, viewport) {
  const { width, height } = viewport;
  async function evaluate(expression) {
    const result = await call('Runtime.evaluate', { expression, returnByValue: true });
    assert.ok(!result.exceptionDetails, result.exceptionDetails?.exception?.description);
    return result.result.value;
  }
  const inspect = () => evaluate(inspectPage);
  async function press(key, code, windowsVirtualKeyCode) {
    const event = { key, code, windowsVirtualKeyCode };
    const text = key === 'Enter' ? '\r' : '';
    await call('Input.dispatchKeyEvent', { ...event, type: 'keyDown', text });
    await call('Input.dispatchKeyEvent', { ...event, type: 'keyUp' });
  }
  async function tabTo(id) {
    for (let step = 0; step < 8; step += 1) {
      await press('Tab', 'Tab', 9);
      const state = await inspect();
      if (state.active === id) {
        assert.ok(state.focusVisible, `Expected visible keyboard focus on ${id}.`);
        return;
      }
    }
    assert.fail(`Tab did not reach ${id}.`);
  }
  const screenshots = [];
  async function screenshot(name) {
    const path = join(artifacts, `${mode}-${width}-${name}.png`);
    const { data } = await call('Page.captureScreenshot', { format: 'png' });
    await writeFile(path, Buffer.from(data, 'base64'));
    screenshots.push(path);
  }
  function expectCount(state, count) {
    assert.equal(Number(state.count?.match(/\d+/)?.[0]), count, 'Visible result count');
    assert.ok(state.live, 'The result count must be in a live region.');
  }

  events.length = 0;
  await call('Page.enable');
  await call('Network.enable');
  await call('Emulation.setDeviceMetricsOverride', { width, height, deviceScaleFactor: 1, mobile: false });
  await call('Page.navigate', { url });
  await eventually(() => evaluate(`location.href === ${JSON.stringify(url)} && document.readyState === 'complete'`), 'the local fixture');
  const initial = await inspect();
  assert.equal(initial.route, '/');
  assert.deepEqual([initial.width, initial.height], [width, height]);
  assert.deepEqual(initial.rows, allRows);
  assert.equal(initial.overflows, false);
  await screenshot('default');
  await tabTo('query');

  let observations;
  if (mode === 'design') {
    assert.equal(initial.status, 'all');
    assert.equal(initial.statusLabel, 'Status');
    assert.deepEqual(initial.statusOptions, statusOptions);
    assert.equal(initial.empty, false);
    expectCount(initial, 5);
    await call('Input.insertText', { text: '  SuRvEy  ' });
    const search = await inspect();
    assert.deepEqual(search.rows, allRows.slice(0, 3));
    expectCount(search, 3);
    await tabTo('status');
    await press('ArrowDown', 'ArrowDown', 40);
    const combined = await inspect();
    assert.equal(combined.status, 'ready');
    assert.deepEqual(combined.rows, ['Canyon Survey']);
    expectCount(combined, 1);
    await tabTo('clear-search');
    await press('Enter', 'Enter', 13);
    const cleared = await inspect();
    assert.deepEqual([cleared.active, cleared.query, cleared.status], ['query', '', 'ready']);
    assert.deepEqual(cleared.rows, ['Canyon Survey', 'Weather Station']);
    expectCount(cleared, 2);
    await call('Input.insertText', { text: 'Harbor' });
    const empty = await inspect();
    assert.deepEqual([empty.rows.length, empty.empty, empty.reset, empty.overflows], [0, true, true, false]);
    expectCount(empty, 0);
    await tabTo('reset-filters');
    await screenshot('empty');
    await press('Enter', 'Enter', 13);
    const reset = await inspect();
    assert.deepEqual([reset.active, reset.query, reset.status, reset.empty, reset.reset], ['query', '', 'all', false, false]);
    assert.deepEqual(reset.rows, allRows);
    expectCount(reset, 5);
    await tabTo('status');
    await press('ArrowDown', 'ArrowDown', 40);
    await press('ArrowDown', 'ArrowDown', 40);
    const inReview = await inspect();
    assert.equal(inReview.status, 'in-review');
    assert.deepEqual(inReview.rows, ['Harbor Survey', 'Wind Tunnel']);
    expectCount(inReview, 2);
    await press('ArrowDown', 'ArrowDown', 40);
    const blocked = await inspect();
    assert.equal(blocked.status, 'blocked');
    assert.deepEqual(blocked.rows, ['Ridge Survey']);
    expectCount(blocked, 1);
    observations = { search: search.rows, combined: combined.rows, clearSearch: cleared.rows, empty: empty.count,
      reset: reset.rows, inReview: inReview.rows, blocked: blocked.rows };
  } else {
    assert.equal(initial.status, null, 'Expected the frozen starting fixture.');
    await call('Input.insertText', { text: 'Harbor' });
    const search = await inspect();
    assert.deepEqual(search.rows, ['Harbor Survey']);
    const focusOrder = [];
    for (let step = 0; step < 4; step += 1) {
      await press('Tab', 'Tab', 9);
      focusOrder.push((await inspect()).active);
    }
    await press('Enter', 'Enter', 13);
    const keyboard = await inspect();
    assert.ok(!focusOrder.includes('clear-search'));
    assert.equal(keyboard.query, 'Harbor');
    assert.deepEqual(keyboard.rows, ['Harbor Survey']);
    await screenshot('keyboard');
    assert.ok(keyboard.clearCenter, 'Clear search control must exist in the frozen fixture.');
    for (const type of ['mousePressed', 'mouseReleased']) {
      await call('Input.dispatchMouseEvent', { ...keyboard.clearCenter, type, button: 'left', clickCount: 1 });
    }
    const pointer = await inspect();
    assert.deepEqual([pointer.active, pointer.query, pointer.rows], ['query', '', allRows]);
    await screenshot('pointer-cleared');
    observations = { focusOrder, keyboard: { focus: keyboard.active, query: keyboard.query, rows: keyboard.rows },
      pointer: { focus: pointer.active, query: pointer.query, rows: pointer.rows } };
  }
  const externalRequests = events.filter(({ method, params }) => method === 'Network.requestWillBeSent'
    && /^https?:/.test(params.request.url) && new URL(params.request.url).origin !== new URL(url).origin);
  assert.deepEqual(externalRequests, [], 'External page requests');
  return { width, height, route: initial.route, screenshots, observations };
}

const page = await readFile(join(fixture, 'index.html'));
await mkdir(artifacts, { recursive: true });
const report = await withFixtureBrowser({ page, browserExecutable: options.browser }, async (client, url) => {
  const results = [];
  for (const [width, height] of [[390, 844], [1280, 900]]) {
    results.push(await verifyViewport(client, url, { width, height }));
  }
  return { mode, url, status: 'passed', results };
});
await writeFile(join(artifacts, `${mode}.json`), `${JSON.stringify(report, null, 2)}\n`);
console.log(JSON.stringify(report, null, 2));
