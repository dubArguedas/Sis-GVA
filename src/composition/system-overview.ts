import { getSystemOverview } from '../modules/diagnostico/application/get-system-overview';
import { postgresOverviewReader } from '../modules/diagnostico/infrastructure/postgres-overview-reader';

export function readSystemOverview() {
  return getSystemOverview(postgresOverviewReader);
}
