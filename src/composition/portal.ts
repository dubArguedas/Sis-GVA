import { cookies } from 'next/headers';
import { redirect } from 'next/navigation';
import { cache } from 'react';
import type { Portal } from '../modules/acceso/application/portal';
import { createSessionClient } from '../modules/acceso/infrastructure/session';

export async function sessionClient() {
  const jar = await cookies();
  return createSessionClient({
    getAll: () => jar.getAll(),
    setAll(values) {
      try { for (const { name, value, options } of values) jar.set(name, value, options); }
      catch { /* La renovación en páginas la persiste proxy.ts. */ }
    },
  });
}

export const readSession = cache(async () => {
  const supabase = await sessionClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) return { user: null, portal: null, supabase };
  const { data, error } = await supabase.rpc('portal_context');
  if (error) throw new Error('No se pudo consultar el perfil de acceso.');
  return { user, portal: data as Portal | null, supabase };
});

export async function requirePortal(admin = false) {
  const session = await readSession();
  if (!session.user) redirect('/login');
  if (!session.portal || (admin && !session.portal.owner)) redirect('/panel/acceso');
  return { ...session, portal: session.portal };
}
