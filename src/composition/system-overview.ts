import { getSystemOverview } from '../modules/diagnostico/application/get-system-overview';
import { supabaseOverviewReader } from '../modules/diagnostico/infrastructure/supabase-overview-reader';
export { checkSupabaseConnection, SupabaseDiagnosticError } from '../modules/diagnostico/infrastructure/supabase-overview-reader';

export function readSystemOverview(token: string) {
  return getSystemOverview(supabaseOverviewReader(token));
}
