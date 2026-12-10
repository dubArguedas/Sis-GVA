import { Building2, LockKeyhole, UsersRound } from 'lucide-react';
import { Brand } from './ui';
import type { ReactNode } from 'react';

export function AuthFrame({ title, description, children }: { title: string; description: string; children: ReactNode }) {
  return <main className="auth-shell">
    <section className="auth-story" aria-label="SisGym">
      <Brand />
      <div className="auth-story-copy"><h2>Tu gimnasio,<br />en control<span>.</span></h2>
        <p>Organiza el acceso de tu equipo y mantén tus sucursales al día.</p>
        <div className="auth-features"><span><Building2 aria-hidden /> Sucursales</span><span><UsersRound aria-hidden /> Equipo</span><span><LockKeyhole aria-hidden /> Acceso seguro</span></div>
      </div>
    </section>
    <section className="auth-form"><div><div className="mobile-brand"><Brand /></div><h1>{title}</h1><p>{description}</p>{children}</div></section>
  </main>;
}
