import Link from 'next/link';
import { ArrowRight, Building2 } from 'lucide-react';
import { requirePortal } from '../../src/composition/portal';
import { roleLabels, selectBranch, visibleRoles } from '../../src/modules/acceso/application/portal';
import { Button, Empty, Field, Heading, Notice, Status } from '../ui';

export default async function Dashboard({ searchParams }: { searchParams: Promise<{ sucursal?: string }> }) {
  const { portal } = await requirePortal();
  const requested = (await searchParams).sucursal;
  const branch = selectBranch(portal, requested);
  const branches = requested ? (branch ? [branch] : []) : portal.branches;
  const roles = visibleRoles(portal, branch).map(role => roleLabels[role]);
  return <>
    <Heading title="Panel de control" description={`Bienvenido, ${portal.name}.`} />
    <section className="scope-bar" aria-label="Alcance de acceso">
      <div><span className="eyebrow">Ámbito de trabajo</span><strong>{branch?.name ?? 'Sucursales autorizadas'}</strong><p>{roles.join(' · ') || 'Sin rol operativo asignado'}</p></div>
      {portal.branches.length > 0 && <form className="filter-row" action="/panel">
        <Field label="Consultar sucursal"><select name="sucursal" defaultValue={branch?.id ?? ''}>
          <option value="">Todas las autorizadas</option>{portal.branches.map(item => <option key={item.id} value={item.id}>{item.name}</option>)}
        </select></Field><Button>Consultar</Button>
      </form>}
    </section>
    {requested && !branch && <Notice error>No tienes acceso a la sucursal seleccionada.</Notice>}
    <div className="section-heading"><h2>Sucursales</h2><Link className="text-link" href="/panel/sucursales">Ver directorio <ArrowRight size={16} aria-hidden /></Link></div>
    {branches.length ? <div className="location-grid">{branches.map(item => <article className="card location" key={item.id}>
      <div><Building2 size={22} aria-hidden /><Status active={item.active} feminine /></div><h3>{item.name}</h3><p>{item.code} · {item.address}</p>
    </article>)}</div> : <Empty>No hay sucursales disponibles para esta vista.</Empty>}
  </>;
}
