import { createServerClient } from '@supabase/ssr';

export function createSessionClient(cookies: Parameters<typeof createServerClient>[2]['cookies']) {
  const url = process.env.SUPABASE_URL;
  const key = process.env.SUPABASE_PUBLISHABLE_KEY;
  if (!url || !key) throw new Error('Falta la configuración de Supabase');
  return createServerClient(url, key, {
    cookies,
    cookieOptions: { httpOnly: true, sameSite: 'lax', secure: (process.env.APP_URL ?? 'http://localhost:3000').startsWith('https://') },
  });
}
