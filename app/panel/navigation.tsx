'use client';

import Link from 'next/link';
import { usePathname } from 'next/navigation';
import { Building2, LayoutDashboard, UsersRound } from 'lucide-react';

export function Navigation({ owner, branchLabel }: { owner: boolean; branchLabel: string }) {
  const pathname = usePathname();
  const links = [
    { href: '/panel', label: 'Inicio', Icon: LayoutDashboard },
    { href: '/panel/sucursales', label: branchLabel, Icon: Building2 },
    ...(owner ? [{ href: '/panel/usuarios', label: 'Usuarios', Icon: UsersRound }] : []),
  ];
  return <nav aria-label="Menú principal">{links.map(({ href, label, Icon }) =>
    <Link key={href} href={href} aria-current={pathname === href ? 'page' : undefined}><Icon aria-hidden /> {label}</Link>)}</nav>;
}
