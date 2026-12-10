import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { createServer } from 'node:http';
import { once } from 'node:events';
import { setTimeout as delay } from 'node:timers/promises';

const port = process.env.GYM_TEST_PORT ?? '3100';
const base = `http://127.0.0.1:${port}`;
const live = process.env.GYM_TEST_LIVE === '1';
const upstream = live ? null : createServer((request, response) => {
  response.setHeader('Content-Type', 'application/json');
  if (request.url === '/rest/v1/rpc/gym_system_overview') {
    if (request.headers.authorization !== 'Bearer demo-token') {
      response.writeHead(401).end(JSON.stringify({ message: 'Token inválido' }));
      return;
    }
    response.end(JSON.stringify({ counts: { branches: 1, clients: 1, plans: 6, memberships: 1 } }));
    return;
  }
  if (request.url !== '/rest/v1/rpc/gym_connection_status') {
    response.writeHead(404).end();
    return;
  }
  response.end(JSON.stringify({ status: 'ok', database: 'supabase' }));
});
if (upstream) {
  upstream.listen(0, '127.0.0.1');
  await once(upstream, 'listening');
}
const server = spawn(process.execPath, ['node_modules/next/dist/bin/next', 'start', '-H', '127.0.0.1', '-p', port], {
  stdio: ['ignore', 'inherit', 'inherit'],
  env: upstream ? {
    ...process.env,
    SUPABASE_URL: `http://127.0.0.1:${upstream.address().port}`,
    SUPABASE_PUBLISHABLE_KEY: 'test-publishable-key',
  } : process.env,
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
  assert.deepEqual(data, { status: 'ok', database: 'supabase' });
  const root = await fetch(base, { signal: AbortSignal.timeout(10000) });
  assert.equal(root.status, 200);
  assert.equal(new URL(root.url).pathname, '/login');
  assert.match(await root.text(), /Iniciar sesión/);
  const invalid = await fetch(`${base}/api/diagnostico`, {
    headers: { Authorization: 'Bearer invalid-token' },
  });
  assert.ok([401, 403].includes(invalid.status));
  if (!live) {
    const authenticated = await fetch(`${base}/api/diagnostico`, {
      headers: { Authorization: 'Bearer demo-token' },
    });
    assert.equal(authenticated.status, 200);
    assert.equal((await authenticated.json()).counts.clients, 1);
  }
  console.log('API HTTP y ruta raíz verificadas.');
} finally {
  server.kill();
  upstream?.close();
}
