import Link from 'next/link';
import { login } from '../actions';
import { AuthFrame } from '../auth-frame';
import { Field, Notice } from '../ui';
import { Submit } from '../form-controls';

export default async function Login({ searchParams }: { searchParams: Promise<{ error?: string; restablecida?: string }> }) {
  const result = await searchParams;
  return <AuthFrame title="Iniciar sesión" description="Ingresa con tu cuenta de SisGym.">
    {result.error && <Notice error>Correo o contraseña incorrectos.</Notice>}
    {result.restablecida && <Notice>Contraseña actualizada. Ya puedes iniciar sesión.</Notice>}
    <form action={login} className="form-stack">
      <Field label="Correo electrónico"><input name="email" type="email" autoComplete="username" placeholder="nombre@ejemplo.com" required maxLength={254} /></Field>
      <Field label="Contraseña"><input name="password" type="password" autoComplete="current-password" required /></Field>
      <Link className="text-link self-end" href="/recuperar">¿Olvidaste tu contraseña?</Link>
      <Submit pendingLabel="Verificando…">Entrar al panel</Submit>
    </form>
  </AuthFrame>;
}
