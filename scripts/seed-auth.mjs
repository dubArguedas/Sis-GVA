import { createClient } from '@supabase/supabase-js';

const { SUPABASE_URL, SUPABASE_SECRET_KEY, SUPABASE_SEED_ENV, SUPABASE_DEMO_PASSWORD } = process.env;
if (SUPABASE_SEED_ENV !== 'development' || !SUPABASE_URL || !SUPABASE_SECRET_KEY || !SUPABASE_DEMO_PASSWORD) {
  throw new Error('Configura el entorno de desarrollo y las credenciales locales antes de crear usuarios.');
}
if (SUPABASE_DEMO_PASSWORD.length < 16) {
  throw new Error('La contraseña local de demostración debe tener al menos 16 caracteres.');
}

const supabase = createClient(SUPABASE_URL, SUPABASE_SECRET_KEY, {
  auth: { autoRefreshToken: false, persistSession: false },
});
const existing = new Set();
for (let page = 1; ; page += 1) {
  const { data, error } = await supabase.auth.admin.listUsers({ page, perPage: 100 });
  if (error) throw new Error(`Inventario de Auth falló (${error.status})`);
  for (const user of data.users) existing.add(user.email?.toLowerCase());
  if (data.users.length < 100) break;
}

let created = 0;
for (let i = 1; i <= 23; i += 1) {
  const email = `gym-demo-${i}@example.test`;
  if (existing.has(email)) continue;
  const { error } = await supabase.auth.admin.createUser({
    email, password: SUPABASE_DEMO_PASSWORD, email_confirm: true,
  });
  if (error) throw new Error(`Creación de la cuenta demo ${i} falló (${error.status})`);
  created += 1;
}
console.log(`Auth de desarrollo: ${created} cuentas creadas, ${23 - created} existentes.`);
