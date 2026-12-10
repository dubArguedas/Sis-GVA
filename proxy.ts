import { NextResponse, type NextRequest } from 'next/server';
import { createSessionClient } from './src/modules/acceso/infrastructure/session';

export async function proxy(request: NextRequest) {
  let response = NextResponse.next({ request });
  const supabase = createSessionClient({
    getAll: () => request.cookies.getAll(),
    setAll(cookies, headers) {
      for (const { name, value } of cookies) request.cookies.set(name, value);
      response = NextResponse.next({ request });
      for (const { name, value, options } of cookies) response.cookies.set(name, value, options);
      for (const [name, value] of Object.entries(headers ?? {})) response.headers.set(name, value);
    },
  });
  await supabase.auth.getUser();
  response.headers.set('Cache-Control', 'private, no-store');
  return response;
}

export const config = { matcher: ['/panel/:path*', '/restablecer'] };
