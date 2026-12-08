import assert from 'node:assert/strict';
import { readdirSync, readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { test } from 'node:test';
import ts from 'typescript';
import { getSystemOverview } from '../src/modules/diagnostico/application/get-system-overview.ts';

test('el caso de uso admite sustituir el lector por un adaptador de prueba', async () => {
  const overview = {
    sprint: '01', database: 'fixture', synthetic_data: true, timezone: 'America/La_Paz',
    counts: {}, branches: [], plans: [], memberships: [],
  };
  assert.deepEqual(await getSystemOverview({ read: async () => overview }), overview);
});

test('dominio y aplicación respetan la dirección de dependencias', () => {
  const root = resolve('src/modules');
  for (const entry of readdirSync(root, { recursive: true })) {
    if (typeof entry !== 'string' || !entry.endsWith('.ts')) continue;
    const segments = entry.split(/[\\/]/);
    const [module, layer] = segments;
    if (layer !== 'domain' && layer !== 'application') continue;
    const source = resolve(root, entry);
    const imports = ts.preProcessFile(readFileSync(source, 'utf8'), true, true).importedFiles;
    const allowed = [resolve(root, module, 'domain')];
    if (layer === 'application') allowed.push(resolve(root, module, 'application'));
    for (const { fileName } of imports) {
      if (fileName.startsWith('node:')) continue;
      const dependency = ts.resolveModuleName(fileName, source, {
        moduleResolution: ts.ModuleResolutionKind.Bundler,
      }, ts.sys).resolvedModule?.resolvedFileName.replaceAll('/', process.platform === 'win32' ? '\\' : '/');
      assert.ok(dependency && allowed.some(folder => dependency.startsWith(folder + (process.platform === 'win32' ? '\\' : '/'))),
        `${entry} importa ${fileName} fuera de sus capas permitidas`);
    }
  }
});
