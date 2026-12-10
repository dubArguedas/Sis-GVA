import Link from 'next/link';
import { requirePortal } from '../../../src/composition/portal';
import { roleLabels, type Branch, type DirectoryUser } from '../../../src/modules/acceso/application/portal';
import { assignStaff, revokeStaff, saveUser } from '../../actions';
import { Modal, Submit } from '../../form-controls';
import { Button, Empty, Field, Heading, Notice, SaveFeedback, Status } from '../../ui';

function EditUser({ user, branches, self }: { user: DirectoryUser; branches: Branch[]; self: boolean }) {
  return <Modal trigger={`Gestionar ${user.name}`} title={user.name}>
    <form action={saveUser} className="form-stack">
      <input type="hidden" name="id" value={user.id} />
      <Field label="Nombre"><input name="name" defaultValue={user.name} minLength={2} maxLength={120} required /></Field>
      {self ? <><input type="hidden" name="active" value="true" /><input type="hidden" name="owner" value="true" /></> : <>
        <Field label="Estado de la cuenta"><select name="active" defaultValue={String(user.active)}><option value="true">Activa</option><option value="false">Inactiva</option></select></Field>
        <Field label="Acceso de administración"><select name="owner" defaultValue={String(user.owner)}><option value="false">Sin acceso global</option><option value="true">Dueño</option></select></Field>
      </>}
      <Submit>Guardar usuario</Submit>
    </form>
    <section className="assignment-section"><h3>Asignaciones de personal</h3>
      {user.assignments.length ? <ul>{user.assignments.map(item => <li key={item.id}><span>{branches.find(branch => branch.id === item.branch_id)?.name ?? 'Sucursal'} · {roleLabels[item.role]}</span>
        <form action={revokeStaff}><input type="hidden" name="assignment" value={item.id} /><Button className="secondary">Quitar asignación</Button></form></li>)}</ul> : <p>Sin asignaciones operativas.</p>}
      {user.active && branches.some(branch => branch.active) && <form action={assignStaff} className="form-stack">
        <input type="hidden" name="id" value={user.id} />
        <Field label="Sucursal"><select name="branch" required>{branches.filter(branch => branch.active).map(branch => <option value={branch.id} key={branch.id}>{branch.name}</option>)}</select></Field>
        <Field label="Rol de personal"><select name="role"><option value="reception">Recepción</option><option value="trainer">Entrenador</option></select></Field>
        <Submit>Asignar sucursal</Submit>
      </form>}
    </section>
  </Modal>;
}

export default async function Users({ searchParams }: { searchParams: Promise<{ q?: string; rol?: string; estado?: string; pagina?: string; guardado?: string; error?: string }> }) {
  const { portal, supabase } = await requirePortal(true);
  const p = await searchParams;
  const q = (p.q ?? '').slice(0, 120).trim();
  const role = Object.hasOwn(roleLabels, p.rol ?? '') ? p.rol! : '';
  const state = p.estado === 'active' || p.estado === 'inactive' ? p.estado : '';
  const page = Math.max(1, Math.min(10000, parseInt(p.pagina ?? '1', 10) || 1));
  const { data, error } = await supabase.rpc('portal_users', { query_text: q, role_filter: role, state_filter: state, page_number: page });
  const directory = data as { rows: DirectoryUser[]; total: number } | null;
  const pageHref = (number: number) => `/panel/usuarios?${new URLSearchParams({ q, rol: role, estado: state, pagina: String(number) })}`;
  return <>
    <Heading title="Usuarios" description="Consulta las cuentas y administra sus permisos y asignaciones." />
    <SaveFeedback saved={p.guardado} error={p.error} />
    <form className="filter-row" action="/panel/usuarios">
      <Field label="Buscar usuario"><input name="q" type="search" defaultValue={q} maxLength={120} placeholder="Nombre o correo" /></Field>
      <Field label="Rol"><select name="rol" defaultValue={role}><option value="">Todos</option>{Object.entries(roleLabels).map(([code, label]) => <option key={code} value={code}>{label}</option>)}</select></Field>
      <Field label="Estado"><select name="estado" defaultValue={state}><option value="">Todos</option><option value="active">Activos</option><option value="inactive">Inactivos</option></select></Field>
      <Button>Filtrar</Button>
    </form>
    {error ? <Notice error>No se pudo cargar el directorio.</Notice> : directory?.rows.length ? <>
      <div className="table-wrap"><table><thead><tr><th scope="col">Usuario</th><th scope="col">Roles</th><th scope="col">Estado</th><th scope="col">Acciones</th></tr></thead><tbody>
        {directory.rows.map(user => {
          const roles = [...new Set([...(user.owner ? [roleLabels.owner] : []), ...(user.client ? [roleLabels.client] : []), ...user.assignments.map(item => roleLabels[item.role])])];
          return <tr key={user.id}><th scope="row"><div>{user.name}</div><small>{user.email}</small></th><td>{roles.join(' · ') || 'Sin rol'}</td><td><Status active={user.active} /></td>
            <td><EditUser user={user} branches={portal.branches} self={user.id === portal.id} /></td></tr>;
        })}
      </tbody></table></div>
      <nav className="pagination" aria-label="Paginación">{page > 1 && <Link href={pageHref(page - 1)}>Anterior</Link>}<span>{directory.total} usuarios</span>{page * 25 < directory.total && <Link href={pageHref(page + 1)}>Siguiente</Link>}</nav>
    </> : <Empty>No hay usuarios que coincidan con los filtros.</Empty>}
  </>;
}
