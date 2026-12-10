# Gestión de gimnasios · Sprint 01

Base administrativa y deportiva para un gimnasio con varias sucursales. Next.js consulta la base remota de Supabase.

## Arranque local

Con Node.js 22 y npm, copia `.env.example` a `.env.local` y configura `SUPABASE_URL` y `SUPABASE_PUBLISHABLE_KEY` para el proyecto de desarrollo. Después ejecuta:

```powershell
npm ci
npm run dev
```

Abre [localhost:3000](http://localhost:3000/) e inicia sesión. El endpoint `/api/diagnostico` consulta el estado de Supabase y, con un JWT enviado como `Authorization: Bearer <token>`, devuelve un resumen limitado por RLS. Las pruebas SQL usan PostgreSQL embebido en un entorno aislado.

Para recuperación por correo, configura `APP_URL` con la URL que se usa en el navegador y añade `APP_URL/auth/confirmar` a las URL de redirección permitidas en Supabase Auth. En producción usa una URL HTTPS. Las cuentas ficticias con dominio `example.test` sirven para verificar sesión y permisos. La entrega de correos requiere una cuenta de prueba con buzón accesible y transporte de correo configurado.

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
2. El diagnóstico usa dos funciones en `public`. La aplicación puede mantener los esquemas `gym` y `private` fuera de Data API.
3. Para aprovisionar las cuentas ficticias, configura una clave secreta de desarrollo en `SUPABASE_SECRET_KEY`, `SUPABASE_SEED_ENV=development` y una contraseña de demostración local de 16 o más caracteres. La aplicación solo necesita la clave publicable.
4. Ejecuta `npm run seed:auth` para crear las cuentas a través de Supabase Auth. Aplica `supabase/seed.sql` como operador de base de datos después de crear las cuentas.
5. Verifica autenticación y acceso por rol con sesiones reales. Las pruebas locales usan identidades SQL simuladas e inspeccionan las políticas en PostgreSQL. `supabase/local-auth-fixture.sql` se reserva para PGlite.

[Arquitectura](docs/ARCHITECTURE.md) · [Base de datos](docs/DATABASE.md) · [Reglas de negocio](docs/BUSINESS-RULES.md) · [Backlog](docs/PRODUCT-BACKLOG.md) · [Estado del sprint](docs/SPRINTS.md)
