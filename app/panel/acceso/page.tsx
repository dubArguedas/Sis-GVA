import { Heading, Notice } from '../../ui';

export default async function Access({ searchParams }: { searchParams: Promise<{ error?: string }> }) {
  return <><Heading title="Acceso restringido" description="Consulta con tu administrador si necesitas acceso a esta sección." />
    {(await searchParams).error === 'sesion' && <Notice error>No se pudo cerrar la sesión. Inténtalo otra vez.</Notice>}</>;
}
