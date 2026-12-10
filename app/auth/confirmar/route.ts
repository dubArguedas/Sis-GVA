import { NextResponse } from 'next/server';
import { sessionClient } from '../../../src/composition/portal';

export async function GET(request: Request) {
  const url = new URL(request.url);
  const origin = process.env.APP_URL ?? url.origin;
  const code = url.searchParams.get('code');
  if (code) {
    const supabase = await sessionClient();
    const { error } = await supabase.auth.exchangeCodeForSession(code);
    if (!error) return NextResponse.redirect(new URL('/restablecer', origin));
  }
  return NextResponse.redirect(new URL('/recuperar?error=1', origin));
}
