begin;
set local search_path = gym, pg_catalog;

create function pg_temp.demo(kind text, n integer) returns uuid language sql immutable
as $$ select md5('gym-sprint01-demo:' || kind || ':' || n)::uuid $$;

do $$
begin
  if (select count(*) from auth.users
      where lower(email) in (select format('gym-demo-%s@example.test', i) from generate_series(1,23) i)) <> 23
  then raise exception 'Ejecuta primero el aprovisionamiento de las 23 cuentas de prueba'; end if;
end $$;

insert into branches(id,code,name,address)
values (pg_temp.demo('branch',1),'DEMO-CEN','Centro','Av. Demo 100'),
       (pg_temp.demo('branch',2),'DEMO-SUR','Zona Sur','Av. Demo 200'),
       (pg_temp.demo('branch',3),'DEMO-ALT','El Alto','Av. Demo 300')
on conflict (id) do nothing;

create temp table demo_accounts on commit drop as
select i as account_number, u.id from generate_series(1,23) i
join auth.users u on lower(u.email) = format('gym-demo-%s@example.test', i);

insert into profiles(id, full_name, is_owner)
select id, case when account_number=1 then 'Administración Demo'
  when account_number<=4 then 'Recepción Demo '||(account_number-1)
  when account_number<=8 then 'Entrenador Demo '||(account_number-4)
  else 'Cliente Demo '||(account_number-8) end, account_number=1
from demo_accounts on conflict (id) do nothing;

insert into staff(id,profile_id,job_title)
select pg_temp.demo('staff',account_number), id, case when account_number<=4 then 'Recepción' else 'Entrenamiento' end
from demo_accounts where account_number between 2 and 8 on conflict (id) do nothing;

insert into staff_branches(id,staff_id,branch_id,role,started_on)
select pg_temp.demo('staff_branch',i),pg_temp.demo('staff',i),pg_temp.demo('branch',((i-2)%3)+1),
  case when i<=4 then 'reception' else 'trainer' end, private.today()-365
from generate_series(2,8) i on conflict (id) do nothing;

insert into clients(id,profile_id)
select pg_temp.demo('client',account_number-8), id from demo_accounts where account_number>=9 on conflict (id) do nothing;

insert into client_assignments(id,client_id,branch_id,trainer_assignment_id,started_on)
select pg_temp.demo('assignment',i),pg_temp.demo('client',i),pg_temp.demo('branch',((i-1)%3)+1),
  pg_temp.demo('staff_branch',5+((i-1)%3)),private.today()-365
from generate_series(1,15) i on conflict (id) do nothing;

insert into plans(id,name,duration_unit,duration_count)
select pg_temp.demo('plan',i), name, unit, quantity from (values
  (1,'Diario','day',1),(2,'Mensual','month',1),(3,'Bimestral','month',2),
  (4,'Trimestral','month',3),(5,'Semestral','month',6),(6,'Anual','month',12)
) p(i,name,unit,quantity) on conflict (id) do nothing;

insert into plan_prices(id,plan_id,amount,valid_from)
select pg_temp.demo('price',i),pg_temp.demo('plan',i),amount,date '2020-01-01'
from (values (1,20),(2,150),(3,280),(4,400),(5,750),(6,1400)) p(i,amount) on conflict (id) do nothing;

insert into promotions(id,code,branch_id,starts_on,ends_on,discount_pct)
select pg_temp.demo('promotion',i),'DEMO-'||i,pg_temp.demo('branch',i),private.today()-30,private.today()+30,i*5
from generate_series(1,3) i on conflict (id) do nothing;

insert into payment_methods(id,name)
select pg_temp.demo('method',i),name from (values
  (1,'Efectivo'),(2,'Transferencia'),(3,'Tarjeta'),(4,'QR')
) p(i,name) on conflict (id) do nothing;

insert into memberships(id,client_id,branch_id,plan_id,starts_on,status)
select pg_temp.demo('membership',i),pg_temp.demo('client',i),pg_temp.demo('branch',((i-1)%3)+1),
  pg_temp.demo('plan',case when i=1 then 1 else 2 end),
  private.today() + case when i=1 then 0 when i<=7 then -5 when i<=11 then -65 else 7 end,
  case when i<=11 then 'approved' else 'pending' end
from generate_series(1,15) i
where not exists (select 1 from memberships where id=pg_temp.demo('membership',i))
on conflict (id) do nothing;

insert into memberships(id,client_id,branch_id,plan_id,starts_on,status,renewed_from,promotion_id)
select pg_temp.demo('membership',16),pg_temp.demo('client',8),pg_temp.demo('branch',2),
       pg_temp.demo('plan',2),private.today()-2,'approved',pg_temp.demo('membership',8),pg_temp.demo('promotion',2)
where not exists (select 1 from memberships where id=pg_temp.demo('membership',16));

insert into payments(id,membership_id,client_id,branch_id,received_by,method_id,amount)
select pg_temp.demo('payment',i),m.id,m.client_id,m.branch_id,a.id,pg_temp.demo('method',((i-1)%4)+1),m.contracted_amount
from generate_series(1,11) i join memberships m on m.id=pg_temp.demo('membership',i)
join demo_accounts a on a.account_number=((i-1)%3)+2 on conflict (id) do nothing;

insert into receipts(id,payment_id,receipt_number)
select pg_temp.demo('receipt',i),pg_temp.demo('payment',i),'DEMO-R-'||i
from generate_series(1,11) i on conflict (id) do nothing;

insert into cash_sessions(id,branch_id,opened_by,opened_at,opening_amount)
select pg_temp.demo('cash_session',i),pg_temp.demo('branch',i),a.id,
  least(now(), (select min(m.occurred_at) from cash_movements m
    where m.branch_id=pg_temp.demo('branch',i) and m.description in ('Cobro demo','Insumos demo'))),100
from generate_series(1,3) i join demo_accounts a on a.account_number=i+1
where not exists (select 1 from cash_sessions s where s.id=pg_temp.demo('cash_session',i))
on conflict (id) do nothing;

update cash_movements m set cash_session_id=pg_temp.demo('cash_session',i)
from generate_series(1,3) i
where m.cash_session_id is null and m.branch_id=pg_temp.demo('branch',i)
  and (m.id=pg_temp.demo('expense',i) or m.id in (
    select pg_temp.demo('movement',payment_number) from generate_series(1,11) payment_number
  ));

insert into cash_movements(id,branch_id,responsible_id,payment_id,direction,amount,description,cash_session_id)
select pg_temp.demo('movement',i),p.branch_id,p.received_by,p.id,'income',p.amount,'Cobro demo',
  pg_temp.demo('cash_session',((i-1)%3)+1)
from generate_series(1,11) i join payments p on p.id=pg_temp.demo('payment',i)
where not exists (select 1 from cash_movements where id=pg_temp.demo('movement',i))
on conflict (id) do nothing;

insert into cash_movements(id,branch_id,responsible_id,direction,amount,description,cash_session_id)
select pg_temp.demo('expense',i),pg_temp.demo('branch',i),a.id,'expense',25,'Insumos demo',pg_temp.demo('cash_session',i)
from generate_series(1,3) i join demo_accounts a on a.account_number=i+1
where not exists (select 1 from cash_movements where id=pg_temp.demo('expense',i))
on conflict (id) do nothing;

update cash_sessions s
set closed_by=a.id, closed_at=clock_timestamp(), counted_amount=b.expected_amount
from demo_accounts a, cash_session_balances b
where s.id=pg_temp.demo('cash_session',3) and s.id=b.id and a.account_number=4 and s.closed_at is null;

insert into attendance(id,membership_id,client_id,branch_id,recorded_by,attended_on)
select pg_temp.demo('attendance',i),m.id,m.client_id,m.branch_id,a.id,m.starts_on
from generate_series(1,7) i join memberships m on m.id=pg_temp.demo('membership',i)
join demo_accounts a on a.account_number=((i-1)%3)+2 on conflict (id) do nothing;

insert into equipment(id,branch_id,inventory_code,name,status)
select pg_temp.demo('equipment',i),pg_temp.demo('branch',((i-1)%3)+1),'DEMO-E-'||i,
  case when i<=3 then 'Bicicleta estática' else 'Banco ajustable' end,'operational'
from generate_series(1,6) i on conflict (id) do nothing;

insert into maintenance(id,equipment_id,performed_by,performed_on,description,cost)
select pg_temp.demo('maintenance',i),pg_temp.demo('equipment',i),a.id,private.today()-20,'Inspección demo',30
from generate_series(1,3) i cross join demo_accounts a where a.account_number=1 on conflict (id) do nothing;

insert into assessments(id,client_id,branch_id,trainer_assignment_id,assessed_on,weight_kg,height_cm,body_fat_pct,notes)
select pg_temp.demo('assessment',2*i+j),a.client_id,a.branch_id,a.trainer_assignment_id,
  private.today()-40+25*j,70+i-2*j,175,22,'Evaluación ficticia'
from generate_series(1,15) i cross join generate_series(0,1) j
join client_assignments a on a.id=pg_temp.demo('assignment',i) on conflict (id) do nothing;

insert into body_measurements(id,assessment_id,site,circumference_cm)
select pg_temp.demo('measurement',i),pg_temp.demo('assessment',i),'Cintura',75+i/10.0
from generate_series(2,31) i on conflict (id) do nothing;

insert into goals(id,client_id,branch_id,description,target_on,status)
select pg_temp.demo('goal',i),pg_temp.demo('client',i),pg_temp.demo('branch',((i-1)%3)+1),
  'Mejorar fuerza general',private.today()+90,'open'
from generate_series(1,15) i on conflict (id) do nothing;

insert into muscle_groups(name)
values ('Piernas'),('Pecho'),('Cadena posterior'),('Espalda'),('Hombros'),
  ('Bíceps'),('Tríceps'),('Glúteos'),('Pantorrillas'),('Abdomen')
on conflict (name) do nothing;

insert into exercises(id,name,muscle_group)
select pg_temp.demo('exercise',i),name,muscle_group from (values
  (1,'Sentadilla','Piernas'),(2,'Press de banca','Pecho'),(3,'Peso muerto','Cadena posterior'),
  (4,'Remo con barra','Espalda'),(5,'Press militar','Hombros'),(6,'Zancada','Piernas'),
  (7,'Dominada','Espalda'),(8,'Curl de bíceps','Bíceps'),(9,'Extensión de tríceps','Tríceps'),
  (10,'Elevación lateral','Hombros'),(11,'Prensa de piernas','Piernas'),(12,'Puente de glúteos','Glúteos'),
  (13,'Elevación de talones','Pantorrillas'),(14,'Flexión','Pecho'),(15,'Encogimiento abdominal','Abdomen')
) e(i,name,muscle_group) on conflict (id) do nothing;

insert into routines(id,client_id,branch_id,trainer_assignment_id,name,assigned_from)
select pg_temp.demo('routine',i),a.client_id,a.branch_id,a.trainer_assignment_id,'Rutina demo '||i,private.today()-7
from generate_series(1,5) i join client_assignments a on a.id=pg_temp.demo('assignment',i)
on conflict (id) do nothing;

insert into routine_days(id,routine_id,day_number,label)
select pg_temp.demo('routine_day',i),pg_temp.demo('routine',i),2,'Día 2'
from generate_series(1,5) i on conflict (id) do nothing;

update routine_exercises e set routine_day_id=pg_temp.demo('routine_day',i),position=1
from generate_series(1,5) i
where e.id=pg_temp.demo('prescription',3*i) and e.routine_day_id=pg_temp.demo('routine',i);

insert into routine_exercises(id,routine_id,exercise_id,position,prescribed_sets,prescribed_reps,prescribed_weight_kg,routine_day_id)
select pg_temp.demo('prescription',3*(i-1)+j),pg_temp.demo('routine',i),
  pg_temp.demo('exercise',3*(i-1)+j),case when j=3 then 1 else j end,3,8,20,
  case when j=3 then pg_temp.demo('routine_day',i) else pg_temp.demo('routine',i) end
from generate_series(1,5) i cross join generate_series(1,3) j on conflict (id) do nothing;

insert into workouts(id,routine_id,client_id,branch_id,performed_at,is_test)
select pg_temp.demo('workout',i),r.id,r.client_id,r.branch_id,now()-interval '1 day',true
from generate_series(1,5) i join routines r on r.id=pg_temp.demo('routine',i) on conflict (id) do nothing;

insert into workout_sets(id,workout_id,exercise_id,set_number,actual_reps,actual_weight_kg,rir,rpe)
select pg_temp.demo('set',2*(i-1)+j),pg_temp.demo('workout',i),pg_temp.demo('exercise',3*(i-1)+1),j,8+j,20,2,8
from generate_series(1,5) i cross join generate_series(1,2) j
where not exists (select 1 from workout_sets where id=pg_temp.demo('set',2*(i-1)+j))
on conflict (id) do nothing;

insert into vision_detections(id,workout_set_id,model_version,detected_reps,confidence,is_test)
values (pg_temp.demo('detection',1),pg_temp.demo('set',1),'demo-fixture',9,0.92,true)
on conflict (id) do nothing;

insert into technique_metrics(id,detection_id,metric_code,measured_value,unit)
values (pg_temp.demo('technique',1),pg_temp.demo('detection',1),'knee_flexion',92.5,'deg')
on conflict (id) do nothing;

insert into recommendations(id,workout_id,client_id,branch_id,model_version,recommendation,evidence,is_test)
select pg_temp.demo('recommendation',1),id,client_id,branch_id,'demo-fixture','Revisar carga',
  '{"simulated":true}'::jsonb,true from workouts where id=pg_temp.demo('workout',1)
on conflict (id) do nothing;

insert into notifications(id,profile_id,subject,message)
select pg_temp.demo('notification',account_number),id,'Bienvenida de prueba','Notificación ficticia'
from demo_accounts where account_number>=9 on conflict (id) do nothing;

insert into settings(id,key,value) values (pg_temp.demo('setting',1),'business_timezone','"America/La_Paz"')
on conflict (id) do nothing;

drop function pg_temp.demo(text,integer);
commit;
