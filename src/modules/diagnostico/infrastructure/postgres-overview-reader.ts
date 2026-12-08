import type { SystemOverview, SystemOverviewReader } from '../application/get-system-overview';
import { createLocalDatabase } from './local-database';

const local = globalThis as typeof globalThis & {
  gymDatabase?: ReturnType<typeof createLocalDatabase>;
};

export const postgresOverviewReader: SystemOverviewReader = {
  async read() {
    local.gymDatabase ??= createLocalDatabase().catch(error => {
      delete local.gymDatabase;
      throw error;
    });
    const db = await local.gymDatabase;
    const { rows: catalog } = await db.query<{ table_name: string }>(`
      select table_name from information_schema.tables
      where table_schema = 'gym' and table_type = 'BASE TABLE' order by table_name
    `);
    const counts = Object.fromEntries(await Promise.all(catalog.map(async ({ table_name }) => {
      const identifier = '"' + table_name.replaceAll('"', '""') + '"';
      const { rows } = await db.query<{ total: number }>(`select count(*)::int as total from gym.${identifier}`);
      return [table_name, rows[0].total];
    })));
    const [branches, plans, memberships] = await Promise.all([
      db.query<SystemOverview['branches'][number]>('select code, name from gym.branches order by code'),
      db.query<SystemOverview['plans'][number]>('select name, duration_unit, duration_count from gym.plans order by duration_unit, duration_count'),
      db.query<SystemOverview['memberships'][number]>('select effective_status, count(*)::int as total from gym.membership_status group by 1 order by 1'),
    ]);
    return {
      sprint: '01', database: 'PostgreSQL local', synthetic_data: true,
      timezone: 'America/La_Paz', counts, branches: branches.rows,
      plans: plans.rows, memberships: memberships.rows,
    };
  },
};
