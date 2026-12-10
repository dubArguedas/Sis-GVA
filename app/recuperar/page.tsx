import Link from 'next/link';
import { recover } from '../actions';
import { AuthFrame } from '../auth-frame';
import { Field, Notice } from '../ui';
import { Submit } from '../form-controls';

export default async function Recover({ searchParams }: { searchParams: Promise<{ error?: string; enviado?: string }> }) {
  const result = await searchParams;
  return <AuthFrame title="Recuperar contraseña" description="Solicita un enlace para crear una contraseña nueva.">
    {result.error && <Notice error>El enlace no es válido o expiró. Solicita otro.</Notice>}
    {result.enviado && <Notice>Si el correo está registrado, recibirás un enlace. Ábrelo en este navegador.</Notice>}
    <form action={recover} className="form-stack">
      <Field label="Correo electrónico"><input name="email" type="email" autoComplete="email" required maxLength={254} /></Field>
      <Submit pendingLabel="Solicitando enlace…">Enviar enlace</Submit>
      <Link className="text-link" href="/login">Volver a iniciar sesión</Link>
    </form>
  </AuthFrame>;
}
