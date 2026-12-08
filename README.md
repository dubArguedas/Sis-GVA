# Gestión de gimnasios · Sprint 01

Base administrativa y deportiva para un gimnasio con varias sucursales. La ruta raíz de Next.js devuelve un inventario JSON de la base local con datos ficticios.

## Arranque local

Con Node.js 22 y npm, ejecuta:

```powershell
npm ci
npm run dev
```

Abre [127.0.0.1:3000](http://127.0.0.1:3000/). La primera consulta ejecuta las migraciones y el seed en PostgreSQL embebido (PGlite). La base de demostración vive en memoria y se carga de nuevo cuando reinicia el servidor.

```powershell
npm test
npm run build
npm start
```

`npm start` usa la compilación. Ejecuta solo uno de los dos servidores a la vez.

## Calidad y ramas

`codex/desarrollo` integra los sprints y `main` se reserva para producción. El flujo **Calidad SisGym** valida cada push y los pull requests hacia ambas ramas con `npm run typecheck`, `npm test`, `npm run build` y `npm run test:http`. El último comando usa el puerto 3100 de forma predeterminada y prueba la compilación local.

En la revisión del pull request, comprueba que las rutas se ocupen de HTTP, los casos de uso coordinen el negocio y los adaptadores implementen contratos pequeños. La suite automatiza la dirección de dependencias, la sustitución del lector y los casos funcionales definidos.

## Supabase de desarrollo

1. Confirma que el proyecto visible en el conector corresponde a desarrollo. Inspecciona sus esquemas, extensiones, roles, usuarios (solo conteos) e historial. Aplica los archivos de `supabase/migrations` en orden.
2. Si el cliente usará Data API, añade `gym` a los esquemas expuestos. Mantén `private` fuera de Data API.
3. Copia `.env.example` a `.env.local` y configura la URL, una clave secreta de desarrollo, `SUPABASE_SEED_ENV=development` y una contraseña de demostración local de 16 o más caracteres.
4. Ejecuta `npm run seed:auth` para crear las cuentas a través de Supabase Auth. Aplica `supabase/seed.sql` como operador de base de datos después de crear las cuentas.
5. Verifica autenticación y acceso por rol con sesiones reales. Las pruebas locales usan identidades SQL simuladas e inspeccionan las políticas en PostgreSQL. `supabase/local-auth-fixture.sql` se reserva para PGlite.

[Arquitectura](docs/ARCHITECTURE.md) · [Base de datos](docs/DATABASE.md) · [Reglas de negocio](docs/BUSINESS-RULES.md) · [Backlog](docs/PRODUCT-BACKLOG.md) · [Estado del sprint](docs/SPRINTS.md)
