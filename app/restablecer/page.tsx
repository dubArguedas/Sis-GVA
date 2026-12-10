import { redirect } from 'next/navigation';
import { sessionClient } from '../../src/composition/portal';
import { reset } from '../actions';
import { AuthFrame } from '../auth-frame';
import { Button, Field, Notice } from '../ui';

export default async function Reset({ searchParams }: { searchParams: Promise<{ error?: string }> }) {
  const supabase = await sessionClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) redirect('/recuperar');
  return <AuthFrame title="Nueva contraseña" description="Usa al menos 12 caracteres.">
    {(await searchParams).error && <Notice error>Las contraseñas deben coincidir y tener entre 12 y 72 caracteres.</Notice>}
    <form action={reset} className="form-stack">
      <Field label="Nueva contraseña"><input type="password" name="password" autoComplete="new-password" minLength={12} maxLength={72} required /></Field>
      <Field label="Confirmar contraseña"><input type="password" name="confirmation" autoComplete="new-password" minLength={12} maxLength={72} required /></Field>
      <Button>Guardar contraseña</Button>
    </form>
  </AuthFrame>;
}
