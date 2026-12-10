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
    return (await tx.query<Record<string, unknown>>(sql)).rows;
  });
}

test('las migraciones crean tablas con RLS y el seed es idempotente', async () => {
  assert.equal(await count(`select count(*)::int total from pg_tables where schemaname='gym'`), 37);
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

test('caja restringe la sucursal, concilia el importe y conserva el cierre', async () => {
  const cash = demo('cash_session', 1);
  assert.equal((await asUser('select id from gym.cash_sessions', 2)).length, 1);
  assert.equal((await asUser('select id from gym.cash_sessions', 5)).length, 0);
  assert.equal((await asUser('select id from gym.cash_sessions', 9)).length, 0);
  assert.deepEqual(await asUser(`select role_code from gym.user_branch_roles`, 2), [{ role_code: 'reception' }]);
  await assert.rejects(asUser(`select gym.close_cash_session(${cash},0)`, 3), { code: '42501' });
  await assert.rejects(asUser(`insert into gym.cash_sessions(branch_id,opened_by)
    values (${demo('branch',1)},${account(2)})`, 2), { code: '23505' });
  const [balance] = await asUser(`select expected_amount from gym.cash_session_balances where id=${cash}`, 2);
  assert.deepEqual(balance, { expected_amount: '545.00' });
  await assert.rejects(asUser(`insert into gym.cash_movements(branch_id,responsible_id,payment_id,direction,amount,description,cash_session_id)
    values (${demo('branch',1)},${account(2)},${demo('payment',1)},'income',1,'Prueba',${cash})`, 2),
  { code: '23514' });
  await asUser(`select gym.close_cash_session(${cash},545)`, 2);
  await assert.rejects(asUser(`select gym.close_cash_session(${cash},0)`, 2), { code: '42501' });
  await assert.rejects(asUser(`insert into gym.cash_movements(branch_id,responsible_id,direction,amount,description,cash_session_id)
    values (${demo('branch',1)},${account(2)},'expense',1,'Prueba',${cash})`, 2), { code: '23514' });
});

test('la rutina tiene días con posiciones propias y una asignación visible para el cliente', async () => {
  const rows = await asUser(`select d.day_number, count(e.id)::int as total
    from gym.routine_days d join gym.routine_exercises e on e.routine_day_id=d.id
    group by d.day_number order by d.day_number`, 9);
  assert.deepEqual(rows, [{ day_number: 1, total: 2 }, { day_number: 2, total: 1 }]);
  assert.equal((await asUser('select routine_id from gym.routine_assignments', 9)).length, 1);
  assert.equal((await asUser('select id from gym.routine_days', 2)).length, 0);
  await assert.rejects(db.query(`insert into gym.routine_exercises(routine_id,exercise_id,
    position,prescribed_sets,prescribed_reps,routine_day_id)
    values (${demo('routine',1)},${demo('exercise',1)},9,2,8,${demo('routine',2)})`), { code: '23503' });
});

test('las métricas conservan el aislamiento y las fuentes excluyen datos ficticios', async () => {
  assert.equal((await asUser('select id from gym.technique_metrics', 9)).length, 1);
  assert.equal((await asUser('select id from gym.technique_metrics', 10)).length, 0);
  await assert.rejects(asUser('select * from gym.training_evidence', 9), { code: '42501' });
  const workout = demo('workout', 2);
  await asUser(`select gym.confirm_workout(${workout})`, 10);
  assert.equal(await count('select count(*)::int total from gym.training_evidence'), 0);
  assert.equal(await count('select count(*)::int total from gym.technique_evidence'), 0);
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

test('el portal aplica permisos en la base y audita sucursales y asignaciones', async () => {
  const firstBranch = demo('branch', 1);
  const secondBranch = demo('branch', 2);
  const employee = account(2);
  const context = async (user: number) => {
    const result = await asUser('select public.portal_context() as portal', user);
    return result[0].portal as { branches: { code: string }[] } | null;
  };
  assert.equal((await context(1))?.branches.length, 3);
  assert.deepEqual((await context(2))?.branches.map(b => b.code), ['DEMO-CEN']);
  assert.deepEqual((await context(10))?.branches.map(b => b.code), ['DEMO-SUR']);
  await assert.rejects(asUser("select public.portal_users('','','',1)", 2), { code: '42501' });
  await assert.rejects(asUser("select public.portal_save_branch(null,'AUDIT','Sede QA','Av. QA','',true)", 5), { code: '42501' });
  const [saved] = await asUser("select public.portal_save_branch(null,'AUDIT','Sede QA','Av. QA','1234',true) as id", 1);
  const branch = saved.id as string;
  assert.equal((await context(2))?.branches.length, 1);
  await asUser(`select public.portal_save_branch('${branch}','AUDIT','Sede QA editada','Av. QA','5678',false)`, 1);
  assert.equal(await count(`select count(*)::int total from gym.audit_events where table_name='branches' and row_id='${branch}'`), 2);
  await asUser(`select public.portal_assign_staff(${employee},${secondBranch},'reception')`, 1);
  assert.equal((await context(2))?.branches.length, 2);
  const { rows } = await db.query<{ id: string }>(`select a.id from gym.staff_branches a join gym.staff s on s.id=a.staff_id
    where s.profile_id=${employee} and a.branch_id=${secondBranch}`);
  await asUser(`select public.portal_revoke_assignment('${rows[0].id}')`, 1);
  assert.equal((await context(2))?.branches.length, 1);
  await assert.rejects(asUser(`select public.portal_update_user(${account(1)},'Dueño',false,false)`, 1), { code: '23514' });
  await asUser(`select public.portal_update_user(${employee},'Recepción QA',false,false)`, 1);
  assert.equal(await context(2), null);
  assert.equal((await asUser(`select id from gym.branches where id=${firstBranch}`, 2)).length, 0);
  const [directory] = await asUser("select public.portal_users('Recepción QA','reception','inactive',1) as result", 1);
  assert.equal((directory.result as { total: number }).total, 1);
});
