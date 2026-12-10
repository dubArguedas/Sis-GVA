import Link from 'next/link';
import { Dumbbell } from 'lucide-react';
import type { ComponentProps, ReactNode } from 'react';

export function Brand() {
  return <Link href="/" className="brand"><span className="brand-mark"><Dumbbell size={22} aria-hidden /></span><span>Sis<span>Gym</span></span></Link>;
}

export function Button({ className = '', ...props }: ComponentProps<'button'>) {
  return <button className={`button ${className}`} {...props} />;
}

export function Field({ label, children }: { label: string; children: ReactNode }) {
  return <label className="field"><span>{label}</span>{children}</label>;
}

export function Notice({ children, error = false }: { children: ReactNode; error?: boolean }) {
  return <p className={`notice ${error ? 'notice-error' : ''}`} role={error ? 'alert' : 'status'}>{children}</p>;
}

export function Status({ active, feminine = false }: { active: boolean; feminine?: boolean }) {
  return <span className={`status ${active ? 'is-active' : ''}`}>{active ? (feminine ? 'Activa' : 'Activo') : (feminine ? 'Inactiva' : 'Inactivo')}</span>;
}

export function Heading({ title, description, children }: { title: string; description: string; children?: ReactNode }) {
  return <header className="page-heading"><div><h1>{title}</h1><p>{description}</p></div>{children}</header>;
}

export function SaveFeedback({ saved, error }: { saved?: string; error?: string }) {
  if (saved) return <Notice>Cambios guardados.</Notice>;
  if (error) return <Notice error>{error === 'duplicado' ? 'Ya existe un registro con ese código.' : error === 'permisos' ? 'No tienes permiso para guardar el cambio.' : 'Revisa los datos o el estado del registro e inténtalo de nuevo.'}</Notice>;
  return null;
}

export function Empty({ children }: { children: ReactNode }) {
  return <div className="empty">{children}</div>;
}
