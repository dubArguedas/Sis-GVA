import { readSystemOverview } from '../../../src/composition/system-overview';

export const runtime = 'nodejs';
export const dynamic = 'force-dynamic';

export async function GET() {
  const overview = await readSystemOverview();
  return new Response(JSON.stringify(overview, null, 2), {
    headers: { 'Content-Type': 'application/json; charset=utf-8', 'Cache-Control': 'no-store' },
  });
}
