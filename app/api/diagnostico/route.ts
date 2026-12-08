import { checkSupabaseConnection, readSystemOverview, SupabaseDiagnosticError } from '../../../src/composition/system-overview';

export const runtime = 'nodejs';
export const dynamic = 'force-dynamic';

export async function GET(request: Request) {
  const headers = { 'Cache-Control': 'no-store' };
  const authorization = request.headers.get('authorization');
  const token = authorization?.match(/^Bearer (\S+)$/i)?.[1];
  if (authorization !== null && !token) {
    return Response.json({ error: 'Autorización inválida.' }, { status: 401, headers });
  }

  try {
    return Response.json(token ? await readSystemOverview(token) : await checkSupabaseConnection(), { headers });
  } catch (error) {
    const status = error instanceof SupabaseDiagnosticError ? error.status : 503;
    const message = status === 401 || status === 403 ? 'Acceso denegado.' : 'Supabase no disponible.';
    return Response.json({ error: message }, { status, headers });
  }
}
