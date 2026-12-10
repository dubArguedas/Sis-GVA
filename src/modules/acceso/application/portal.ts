export const roleLabels = { owner: 'Administración', reception: 'Recepción', trainer: 'Entrenador', client: 'Cliente' } as const;
export type Role = keyof typeof roleLabels;
export type Branch = { id: string; code: string; name: string; address: string; contact: string | null; active: boolean; roles: Role[] };
export type Portal = { id: string; name: string; active: boolean; owner: boolean; client: boolean; branches: Branch[] };
export type DirectoryUser = { id: string; name: string; email: string | null; active: boolean; owner: boolean; client: boolean;
  assignments: { id: string; branch_id: string; role: Role }[] };

export function visibleRoles(portal: Portal, branch?: Branch): Role[] {
  if (portal.owner) return ['owner'];
  const assigned = (branch ? branch.roles : portal.branches.flatMap(item => item.roles));
  const roles = new Set<Role>(assigned);
  if (portal.client) roles.add('client');
  return [...roles];
}

export function selectBranch(portal: Portal, branchId?: string) {
  return branchId ? portal.branches.find(branch => branch.id === branchId) : undefined;
}
