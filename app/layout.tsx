import type { Metadata } from 'next';
import './globals.css';

export const metadata: Metadata = { title: 'SisGym', description: 'Administración de sucursales y acceso de SisGym' };

export default function RootLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  return <html lang="es"><body>{children}</body></html>;
}
