import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { once } from 'node:events';
import { existsSync } from 'node:fs';
import { mkdtemp, readFile, rm } from 'node:fs/promises';
import { createServer } from 'node:http';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { setTimeout as delay } from 'node:timers/promises';

export async function eventually(get, description) {
  for (let attempt = 0; attempt < 100; attempt += 1) {
    const result = await get();
    if (result) return result;
    await delay(100);
  }
  throw new Error(`Timed out waiting for ${description}.`);
}

async function connect(url) {
  const socket = new WebSocket(url);
  await once(socket, 'open', { signal: AbortSignal.timeout(10_000) });
  let commandId = 0;
  const pending = new Map();
  const events = [];
  socket.addEventListener('message', ({ data }) => {
    const message = JSON.parse(data);
    if (message.id) pending.get(message.id)?.(message);
    else events.push(message);
  });
  function call(method, params = {}) {
    return new Promise((resolveCommand, rejectCommand) => {
      const id = ++commandId;
      const timer = setTimeout(() => {
        pending.delete(id);
        rejectCommand(new Error(`Browser command timed out: ${method}.`));
      }, 5_000);
      pending.set(id, (message) => {
        clearTimeout(timer);
        pending.delete(id);
        if (message.error) rejectCommand(new Error(`${method}: ${message.error.message}`));
        else resolveCommand(message.result);
      });
      socket.send(JSON.stringify({ id, method, params }));
    });
  }
  return { call, events, close: () => socket.close() };
}

export async function withFixtureBrowser({ page, browserExecutable }, run) {
  const executable = browserExecutable ?? join(process.env['ProgramFiles(x86)'] ?? 'C:/Program Files (x86)',
    'Microsoft/Edge/Application/msedge.exe');
  assert.ok(existsSync(executable), 'Pass --browser with the installed Edge or Chromium executable.');

  const profile = await mkdtemp(join(tmpdir(), 'efes-queue-edge-'));
  const server = createServer((request, response) => {
    if (request.url === '/') {
      response.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8' }).end(page);
    } else {
      response.writeHead(404).end();
    }
  });

  let browser;
  let client;
  try {
    server.listen(0, '127.0.0.1');
    await once(server, 'listening');
    const url = `http://127.0.0.1:${server.address().port}/`;
    browser = spawn(executable, ['--headless=new', '--disable-background-networking', '--no-first-run',
      '--disable-default-apps', '--proxy-server=http://127.0.0.1:9', '--remote-debugging-port=0',
      `--user-data-dir=${profile}`, 'about:blank'], { stdio: 'ignore', windowsHide: true });
    await once(browser, 'spawn');
    const debuggerFile = join(profile, 'DevToolsActivePort');
    const debuggerPort = await eventually(async () => {
      if (browser.exitCode !== null) throw new Error(`Browser exited with ${browser.exitCode}.`);
      if (existsSync(debuggerFile)) return (await readFile(debuggerFile, 'utf8')).split(/\r?\n/)[0];
      return null;
    }, 'the browser debugger');
    const response = await fetch(`http://127.0.0.1:${debuggerPort}/json/list`, { signal: AbortSignal.timeout(5_000) });
    const tabs = await response.json();
    client = await connect(tabs.find(({ type }) => type === 'page').webSocketDebuggerUrl);
    return await run(client, url);
  } finally {
    client?.close();
    server.close();
    if (browser?.pid && browser.exitCode === null) {
      const exited = once(browser, 'exit', { signal: AbortSignal.timeout(5_000) });
      browser.kill();
      await exited;
    }
    await rm(profile, { recursive: true, force: true, maxRetries: 10, retryDelay: 100 });
  }
}
