import { redirect } from 'next/navigation';
import { LogOut } from 'lucide-react';
import { readSession } from '../../src/composition/portal';
import { roleLabels, visibleRoles } from '../../src/modules/acceso/application/portal';
import { logout } from '../actions';
import { Brand, Button } from '../ui';
import { Navigation } from './navigation';

export default async function PanelLayout({ children }: { children: React.ReactNode }) {
  const { user, portal } = await readSession();
  if (!user) redirect('/login');
  const available = portal ? visibleRoles(portal) : [];
  const roles = available.map(role => roleLabels[role]).join(' · ');
  const branchLabel = portal?.owner ? 'Sucursales' : available.includes('reception') ? 'Sucursales asignadas' :
    available.includes('trainer') ? 'Mis sedes' : 'Mi sucursal';
  return <div className="workspace"><aside className="sidebar"><Brand />
    {portal && <Navigation owner={portal.owner} branchLabel={branchLabel} />}
    <div className="sidebar-account"><strong>{portal?.name ?? user.email}</strong><small>{roles || 'Cuenta SisGym'}</small>
      <form action={logout}><Button className="secondary"><LogOut size={16} aria-hidden /> Cerrar sesión</Button></form>
    </div>
  </aside><main className="panel-content">{children}</main></div>;
}
