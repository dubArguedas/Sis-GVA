import { redirect } from 'next/navigation';

export default async function Home({ searchParams }: { searchParams: Promise<{ code?: string }> }) {
  const { code } = await searchParams;
  if (typeof code === 'string' && code.length <= 512) redirect(`/auth/confirmar?code=${encodeURIComponent(code)}`);
  redirect('/panel');
}
