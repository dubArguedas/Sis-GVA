import { requirePortal } from '../../../src/composition/portal';
import type { Branch } from '../../../src/modules/acceso/application/portal';
import { saveBranch } from '../../actions';
import { Modal, Submit } from '../../form-controls';
import { Empty, Field, Heading, SaveFeedback, Status } from '../../ui';

function BranchForm({ branch }: { branch?: Branch }) {
  return <form action={saveBranch} className="form-stack">
    <input type="hidden" name="id" value={branch?.id ?? ''} />
    <Field label="Código"><input name="code" defaultValue={branch?.code} minLength={2} maxLength={24} pattern="[A-Za-z0-9_\-]{2,24}" required /></Field>
    <Field label="Nombre"><input name="name" defaultValue={branch?.name} minLength={2} maxLength={100} required /></Field>
    <Field label="Dirección"><input name="address" defaultValue={branch?.address} minLength={4} maxLength={180} required /></Field>
    <Field label="Contacto"><input name="contact" defaultValue={branch?.contact ?? ''} maxLength={120} /></Field>
    <Field label="Estado"><select name="active" defaultValue={String(branch?.active ?? true)}><option value="true">Activa</option><option value="false">Inactiva</option></select></Field>
    <Submit>{branch ? 'Guardar cambios' : 'Crear sucursal'}</Submit>
  </form>;
}

export default async function Branches({ searchParams }: { searchParams: Promise<{ guardado?: string; error?: string }> }) {
  const { portal } = await requirePortal();
  const feedback = await searchParams;
  return <>
    <Heading title="Sucursales" description={portal.owner ? 'Registra ubicaciones y administra su estado operativo.' : 'Consulta las ubicaciones a las que tienes acceso.'}>
      {portal.owner && <Modal trigger="Nueva sucursal" title="Registrar sucursal"><BranchForm /></Modal>}
    </Heading>
    <SaveFeedback saved={feedback.guardado} error={feedback.error} />
    {portal.branches.length ? <div className="table-wrap"><table><thead><tr><th scope="col">Sucursal</th><th scope="col">Dirección</th><th scope="col">Contacto</th><th scope="col">Estado</th>{portal.owner && <th scope="col">Acciones</th>}</tr></thead>
      <tbody>{portal.branches.map(branch => <tr key={branch.id}><th scope="row"><div>{branch.name}</div><small>{branch.code}</small></th><td>{branch.address}</td><td>{branch.contact || '—'}</td><td><Status active={branch.active} feminine /></td>
        {portal.owner && <td><Modal trigger={`Editar ${branch.name}`} title={`Editar ${branch.name}`}><BranchForm branch={branch} /></Modal></td>}</tr>)}</tbody></table></div> : <Empty>No hay sucursales autorizadas.</Empty>}
  </>;
}
