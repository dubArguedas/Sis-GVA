import { PGlite } from '@electric-sql/pglite';
import { readFile, readdir } from 'node:fs/promises';
import { join } from 'node:path';

export async function createLocalDatabase() {
  const db = new PGlite();
  const root = join(process.cwd(), 'supabase');

  try {
    await db.exec(await readFile(join(root, 'local-auth-fixture.sql'), 'utf8'));
    const directory = join(root, 'migrations');
    for (const name of (await readdir(directory)).filter(name => name.endsWith('.sql')).sort()) {
      try {
        await db.transaction(async transaction => {
          await transaction.exec(await readFile(join(directory, name), 'utf8'));
        });
      } catch (cause) {
        throw new Error(`Error en la migración ${name}`, { cause });
      }
    }
    const seed = await readFile(join(root, 'seed.sql'), 'utf8');
    await db.exec(seed);
    return db;
  } catch (error) {
    await db.close();
    throw error;
  }
}
