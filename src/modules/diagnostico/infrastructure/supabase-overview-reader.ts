import { createClient } from '@supabase/supabase-js';
import type { SystemOverview, SystemOverviewReader } from '../application/get-system-overview';

export class SupabaseDiagnosticError extends Error {
  constructor(readonly status: number) {
    super('Supabase no pudo completar la consulta de diagnóstico.');
  }
}

function diagnosticClient(token?: string) {
  const { SUPABASE_URL: url, SUPABASE_PUBLISHABLE_KEY: key } = process.env;
  if (!url || !key) throw new SupabaseDiagnosticError(503);

  return createClient(url, key, {
    auth: { persistSession: false, autoRefreshToken: false, detectSessionInUrl: false },
    global: token ? { headers: { Authorization: `Bearer ${token}` } } : undefined,
  });
}

export async function checkSupabaseConnection() {
  const { data, error } = await diagnosticClient().rpc('gym_connection_status').abortSignal(AbortSignal.timeout(7000));
  if (error || data?.status !== 'ok' || data?.database !== 'supabase') {
    throw new SupabaseDiagnosticError(503);
  }
  return { status: 'ok', database: 'supabase' };
}

export function supabaseOverviewReader(token: string): SystemOverviewReader {
  return {
    async read() {
      const { data, error, status } = await diagnosticClient(token).rpc('gym_system_overview')
        .abortSignal(AbortSignal.timeout(7000));
      if (error || !data) {
        throw new SupabaseDiagnosticError(status === 401 || status === 403 ? status : 503);
      }
      return data as SystemOverview;
    },
  };
}
