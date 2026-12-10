# Arquitectura

Next.js y TypeScript alojan la API conectada a Supabase. Tailwind queda instalado como base para interfaces futuras. Las migraciones de PostgreSQL definen el modelo canónico. Supabase Auth aporta la identidad y `gym.profiles` la enlaza con el dominio. Los roles por sucursal se determinan en PostgreSQL.

La aplicación consulta Supabase con la clave publicable y el JWT del usuario cuando corresponde. El diagnóstico anónimo devuelve únicamente el estado de conexión. El resumen autenticado ejecuta una función con permisos del usuario y respeta RLS. PostgreSQL embebido y las identidades SQL simuladas se usan en las pruebas automatizadas.

## Monolito modular por capas

La aplicación se despliega como una unidad. Cada módulo agrupa sus casos de uso y agrega dominio propio cuando tiene reglas de negocio. Los flujos comparten PostgreSQL y sus transacciones.

| Capa | Ubicación | Responsabilidad |
|---|---|---|
| Presentación | `app/api/` | HTTP, validación de entrada y respuesta. En rutas privadas verifica la sesión. |
| Aplicación | `src/modules/<módulo>/application/` | Casos de uso, autorización específica y contratos de persistencia. |
| Dominio | `src/modules/<módulo>/domain/` cuando corresponda | Reglas de negocio independientes de Next.js y Supabase. |
| Infraestructura | `src/modules/<módulo>/infrastructure/` | Implementaciones de persistencia y adaptadores externos. |
| Composición | `src/composition/` | Conecta los casos de uso con sus adaptadores concretos. |

```mermaid
flowchart LR
    Web["Web Next.js"] --> API["Presentación · app/api"]
    Expo["Expo futuro"] --> API
    API --> Compose["Composición"]
    Compose --> App["Aplicación · casos de uso"]
    Compose --> Infra["Infraestructura · adaptadores"]
    App --> Domain["Dominio · reglas"]
    Infra -. implementa contratos .-> App
    Infra --> DB["PostgreSQL · transacciones y RLS"]
    API -. verifica sesión en rutas privadas .-> Auth["Supabase Auth"]
```

El módulo de diagnóstico implementa esta división con un lector intercambiable y un adaptador Supabase. `GET /api/diagnostico` conserva el contrato técnico. La raíz redirige al panel, que pide sesión al entrar.

La web del Sprint 02 usa Server Components y Server Actions. La sesión de Supabase Auth se persiste en cookies HTTP-only y SameSite. El proxy renueva la sesión y el servidor verifica al usuario antes de mostrar las páginas privadas. Las operaciones administrativas comprueban el rol nuevamente en PostgreSQL y las políticas restrictivas excluyen cuentas inactivas.

Las evaluaciones y los entrenamientos son series históricas independientes de las prescripciones. Los reportes derivan de las tablas operativas. Visión y ML tienen entidades de integración y metadatos de versión y procedencia. Expo y los algoritmos se reservan para futuros sprints.
