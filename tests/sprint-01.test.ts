import assert from 'node:assert/strict';
import { after, test } from 'node:test';
import { readFile } from 'node:fs/promises';
import { createLocalDatabase } from './support/local-database.ts';

const db = await createLocalDatabase();
after(() => db.close());

const demo = (kind: string, number: number) => `md5('gym-sprint01-demo:${kind}:${number}')::uuid`;
const account = (number: number) => `md5('gym-sprint01-local:${number}')::uuid`;
const count = async (query: string) => (await db.query<{ total: number }>(query)).rows[0].total;

async function asUser(sql: string, number: number) {
  return db.transaction(async tx => {
    await tx.exec('set local role authenticated');
    await tx.query(`select set_config('request.jwt.claim.sub', ${account(number)}::text, true)`);
    return (await tx.query(sql)).rows;
  });
}

test('las migraciones crean tablas con RLS y el seed es idempotente', async () => {
  assert.equal(await count(`select count(*)::int total from pg_tables where schemaname='gym'`), 30);
  assert.equal(await count(`select count(*)::int total from pg_tables where schemaname='gym' and not rowsecurity`), 0);
  const totals = async () => (await db.query(`
    select (select count(*) from gym.profiles) profiles,
      (select count(*) from gym.audit_events) audit,
      (select count(*) from gym.workout_sets) sets
  `)).rows;
  const first = await totals();
  await db.exec(await readFile('supabase/seed.sql', 'utf8'));
  assert.deepEqual(await totals(), first);
  assert.equal(await count('select count(*)::int total from gym.clients'), 15);
});

test('la vigencia es inclusiva y respeta el calendario y el pase diario', async () => {
  const { rows } = await db.query(`
    select private.membership_end('2026-01-05','month',1)::text standard,
      private.membership_end('2026-01-31','month',1)::text month_end,
      private.membership_end('2028-01-31','month',1)::text leap,
      private.membership_end('2026-12-02','day',1)::text daily
  `);
  assert.deepEqual(rows, [{ standard: '2026-02-04', month_end: '2026-02-27', leap: '2028-02-28', daily: '2026-12-02' }]);
  assert.deepEqual((await db.query(`select effective_status, count(*)::int total from gym.membership_status group by 1 order by 1`)).rows, [
    { effective_status: 'active', total: 8 }, { effective_status: 'expired', total: 4 },
    { effective_status: 'pending', total: 4 },
  ]);
  const value = (await db.query(`select contracted_amount from gym.memberships where id=${demo('membership',16)}`)).rows[0];
  assert.deepEqual(value, { contracted_amount: '135.00' });
});

test('IMC generado e historial con diferencias de peso', async () => {
  const result = await db.query(`select bmi, weight_change_kg from gym.physical_progress
    where client_id=${demo('client',1)} order by assessed_on`);
  assert.deepEqual(result.rows, [{ bmi: '23.18', weight_change_kg: null }, { bmi: '22.53', weight_change_kg: '-2.00' }]);
});

test('acceso de dueño, recepción, entrenadores y clientes por sucursal', async () => {
  assert.equal((await asUser('select id from gym.branches', 1)).length, 3);
  assert.equal((await asUser('select id from gym.branches', 2)).length, 1);
  assert.equal((await asUser('select id from gym.payments', 2)).length, 4);
  assert.equal((await asUser('select id from gym.payments', 5)).length, 0);
  assert.equal((await asUser('select id from gym.assessments', 5)).length, 10);
  assert.equal((await asUser(`select id from gym.assessments where branch_id=${demo('branch',1)}`, 6)).length, 0);
  assert.equal((await asUser('select id from gym.membership_status', 9)).length, 1);
  assert.equal((await asUser('select id from gym.assessments', 9)).length, 2);
  assert.equal((await asUser('select id from gym.assessments', 2)).length, 0);
  await assert.rejects(db.transaction(async tx => {
    await tx.exec('set local role anon');
    await tx.query('select id from gym.branches');
  }), { code: '42501' });
});

test('el diagnóstico público solo informa el estado y el resumen aplica RLS', async () => {
  await db.transaction(async tx => {
    await tx.exec('set local role anon');
    const { rows } = await tx.query('select public.gym_connection_status() as result');
    assert.deepEqual(rows, [{ result: { status: 'ok', database: 'supabase' } }]);
  });
  await assert.rejects(db.transaction(async tx => {
    await tx.exec('set local role anon');
    await tx.query('select public.gym_system_overview()');
  }), { code: '42501' });
  const owner = (await asUser('select (public.gym_system_overview())->\'counts\' as counts', 1))[0];
  const client = (await asUser('select (public.gym_system_overview())->\'counts\' as counts', 9))[0];
  assert.deepEqual(owner, { counts: { branches: 3, clients: 15, plans: 6, memberships: 16 } });
  assert.deepEqual(client, { counts: { branches: 1, clients: 1, plans: 6, memberships: 1 } });
});

test('pase diario admite una sola asistencia y las FK conservan la sucursal', async () => {
  const attendance = `insert into gym.attendance(membership_id,client_id,branch_id,recorded_by,attended_on)
    values (${demo('membership',1)},${demo('client',1)},${demo('branch',1)},${account(2)},`;
  await assert.rejects(db.query(attendance + 'private.today())'), { code: '23505' });
  await assert.rejects(db.query(attendance + 'private.today()+1)'), { code: '23514' });
  await assert.rejects(db.query(`insert into gym.payments(membership_id,client_id,branch_id,received_by,method_id,amount)
    values (${demo('membership',1)},${demo('client',1)},${demo('branch',2)},${account(3)},${demo('method',1)},20)`), { code: '23503' });
});

test('el cliente confirma su sesión y las series pasan a ser definitivas', async () => {
  const confirm = `select gym.confirm_workout(${demo('workout',1)})`;
  await assert.rejects(asUser(confirm, 10), { code: '42501' });
  const first = await asUser(confirm, 9);
  assert.deepEqual(await asUser(confirm, 9), first);
  await assert.rejects(db.query(`update gym.workout_sets set actual_reps=10 where id=${demo('set',1)}`), { code: '23514' });
  assert.equal(await count(`select count(*)::int total from gym.audit_events where table_name='workouts' and action='UPDATE' and actor_id=${account(9)}`), 1);
});

test('solo el entrenador autorizado revisa la recomendación sin modificar la rutina', async () => {
  const review = `select gym.review_recommendation(${demo('recommendation',1)},'approved')`;
  await assert.rejects(asUser(review, 6), { code: '42501' });
  await assert.rejects(asUser(review, 9), { code: '42501' });
  const before = (await db.query('select * from gym.routine_exercises order by id')).rows;
  await asUser(review, 5);
  assert.deepEqual(await asUser('select status from gym.recommendations', 9), [{ status: 'approved' }]);
  assert.deepEqual((await db.query('select * from gym.routine_exercises order by id')).rows, before);
});
