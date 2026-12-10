'use server';

import { revalidatePath } from 'next/cache';
import { redirect } from 'next/navigation';
import { requirePortal, sessionClient } from '../src/composition/portal';

const field = (form: FormData, key: string) => String(form.get(key) ?? '').trim();

export async function login(form: FormData) {
  const email = field(form, 'email');
  const password = String(form.get('password') ?? '');
  const supabase = await sessionClient();
  if (!email || !password || email.length > 254 || password.length > 512) redirect('/login?error=1');
  const { error } = await supabase.auth.signInWithPassword({ email, password });
  if (error) redirect('/login?error=1');
  redirect('/panel');
}

export async function logout() {
  const supabase = await sessionClient();
  const { error } = await supabase.auth.signOut({ scope: 'local' });
  if (error) redirect('/panel/acceso?error=sesion');
  redirect('/login');
}

export async function recover(form: FormData) {
  const email = field(form, 'email');
  const origin = process.env.APP_URL ?? 'http://localhost:3000';
  const supabase = await sessionClient();
  if (email && email.length <= 254) {
    await supabase.auth.resetPasswordForEmail(email, { redirectTo: new URL('/auth/confirmar', origin).href });
  }
  redirect('/recuperar?enviado=1');
}

export async function reset(form: FormData) {
  const password = String(form.get('password') ?? '');
  if (password.length < 12 || password.length > 72 || password !== form.get('confirmation')) redirect('/restablecer?error=1');
  const supabase = await sessionClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) redirect('/recuperar?error=1');
  const { error } = await supabase.auth.updateUser({ password });
  if (error) redirect('/restablecer?error=1');
  await supabase.auth.signOut({ scope: 'local' });
  redirect('/login?restablecida=1');
}

const errorQuery = (code?: string) => code === '23505' ? 'duplicado' : code === '42501' ? 'permisos' : 'datos';

export async function saveBranch(form: FormData) {
  const { supabase } = await requirePortal(true);
  const { error } = await supabase.rpc('portal_save_branch', {
    branch_id: field(form, 'id') || null, branch_code: field(form, 'code'),
    branch_name: field(form, 'name'), branch_address: field(form, 'address'),
    branch_contact: field(form, 'contact'), branch_active: field(form, 'active') === 'true',
  });
  revalidatePath('/panel', 'layout');
  redirect(error ? `/panel/sucursales?error=${errorQuery(error.code)}` : '/panel/sucursales?guardado=1');
}

export async function saveUser(form: FormData) {
  const { supabase } = await requirePortal(true);
  const { error } = await supabase.rpc('portal_update_user', {
    target_id: field(form, 'id'), target_name: field(form, 'name'),
    target_active: field(form, 'active') === 'true', target_owner: field(form, 'owner') === 'true',
  });
  revalidatePath('/panel', 'layout');
  redirect(error ? `/panel/usuarios?error=${errorQuery(error.code)}` : '/panel/usuarios?guardado=1');
}

export async function assignStaff(form: FormData) {
  const { supabase } = await requirePortal(true);
  const { error } = await supabase.rpc('portal_assign_staff', {
    target_id: field(form, 'id'), location_id: field(form, 'branch'), staff_role: field(form, 'role'),
  });
  revalidatePath('/panel', 'layout');
  redirect(error ? `/panel/usuarios?error=${errorQuery(error.code)}` : '/panel/usuarios?guardado=1');
}

export async function revokeStaff(form: FormData) {
  const { supabase } = await requirePortal(true);
  const { error } = await supabase.rpc('portal_revoke_assignment', { assignment_id: field(form, 'assignment') });
  revalidatePath('/panel', 'layout');
  redirect(error ? `/panel/usuarios?error=${errorQuery(error.code)}` : '/panel/usuarios?guardado=1');
}
