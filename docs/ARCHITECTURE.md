# Arquitectura

Next.js y TypeScript alojan el punto de inspección local. Tailwind queda instalado como base para interfaces futuras. Las migraciones de PostgreSQL definen el modelo canónico para Supabase. Supabase Auth aporta la identidad y `gym.profiles` la enlaza con el dominio. Roles operativos por sucursal se determinan en PostgreSQL.

La alternativa de arrancar Supabase completo localmente requiere Docker o un runtime compatible. Este equipo carecía de Docker y el conector no enumeró proyectos. Se eligió PostgreSQL embebido para poder revisar el mismo SQL de manera reproducible. El arranque local instala un esquema Auth mínimo con identificadores ficticios y expone un resumen sin datos personales. En Supabase los usuarios se aprovisionan mediante la API administrativa de Auth.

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

El módulo de diagnóstico implementa esta división con un lector intercambiable y el adaptador PostgreSQL local. `GET /api/diagnostico` devuelve el inventario sintético y `GET /` conserva el punto de entrada del Sprint 01.

Las evaluaciones y los entrenamientos son series históricas independientes de las prescripciones. Los reportes derivan de las tablas operativas. Visión y ML tienen entidades de integración y metadatos de versión y procedencia. Expo, las interfaces y los algoritmos se reservan para futuros sprints.
