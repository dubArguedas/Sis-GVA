export interface SystemOverview {
  sprint: string;
  database: string;
  synthetic_data: boolean;
  timezone: string;
  counts: Record<string, number>;
  branches: Array<{ code: string; name: string }>;
  plans: Array<{ name: string; duration_unit: string; duration_count: number }>;
  memberships: Array<{ effective_status: string; total: number }>;
}

export interface SystemOverviewReader {
  read(): Promise<SystemOverview>;
}

export function getSystemOverview(reader: SystemOverviewReader): Promise<SystemOverview> {
  return reader.read();
}
