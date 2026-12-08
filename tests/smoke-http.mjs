import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { setTimeout as delay } from 'node:timers/promises';

const port = process.env.GYM_TEST_PORT ?? '3100';
const base = `http://127.0.0.1:${port}`;
const server = spawn(process.execPath, ['node_modules/next/dist/bin/next', 'start', '-H', '127.0.0.1', '-p', port], {
  stdio: ['ignore', 'inherit', 'inherit'],
});

try {
  let response;
  for (let attempt = 0; attempt < 30; attempt += 1) {
    if (server.exitCode !== null) throw new Error('Next.js se cerró antes de la comprobación.');
    response = await fetch(`${base}/api/diagnostico`, { signal: AbortSignal.timeout(10000) }).catch(() => undefined);
    if (response) break;
    await delay(1000);
  }
  assert.equal(response?.status, 200);
  assert.match(response.headers.get('content-type'), /application\/json/);
  const data = await response.json();
  assert.equal(data.synthetic_data, true);
  assert.equal(data.counts.branches, 3);
  assert.equal(data.counts.clients, 15);
  const root = await fetch(base, { signal: AbortSignal.timeout(10000) });
  assert.equal(root.status, 200);
  assert.deepEqual(await root.json(), data);
  console.log('API HTTP y ruta raíz verificadas.');
} finally {
  server.kill();
}
