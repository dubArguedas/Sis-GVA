# Base de datos

| Área | Tablas en `gym` |
|---|---|
| Identidad y sucursales | branches, profiles, staff, staff_branches, clients, client_assignments, roles, permissions, role_permissions |
| Oferta y membresías | plans, plan_prices, promotions, memberships |
| Finanzas y acceso | payment_methods, payments, receipts, cash_sessions, cash_movements, attendance |
| Equipamiento | equipment, maintenance |
| Seguimiento físico | assessments, body_measurements, goals |
| Entrenamiento | muscle_groups, exercises, routines, routine_days, routine_exercises, workouts, workout_sets |
| Integraciones y administración | vision_detections, technique_metrics, recommendations, notifications, settings, audit_events |

El historial de SisGym y el repositorio usan las versiones `20261208205127` (esquema), `20261208205133` (RLS y privilegios), `20261208205141` (reglas, auditoría y vistas), `20261208205243` (diagnóstico) y `20261209165358` (cierre de caja, planificación, permisos y evidencia). Las vistas `membership_status`, `physical_progress` y `cash_daily` se ejecutan con permisos de quien consulta.

El esquema `private` alberga funciones auxiliares. Las funciones privilegiadas fijan `search_path`. Las políticas utilizan las asignaciones y la identidad de Auth, con acceso de dueño global, acceso operativo por sucursal y acceso de clientes a sus registros autorizados. Las escrituras están limitadas por operación. La auditoría registra actor, objeto, acción y fecha. Los valores sensibles de una fila quedan fuera del evento.

`user_branch_roles`, `routine_assignments`, `workout_exercises`, `membership_promotions` y `recommendation_decisions` derivan de las filas operativas. Las vistas de evidencia para integraciones futuras requieren sesiones confirmadas y excluyen las muestras de prueba. `technique_evidence` también exige detecciones confirmadas por el cliente. El catálogo de roles alimenta las políticas de caja y planificación.

La migración `20261210042348_gym_web_access.sql` añade estado de perfiles y sucursales, contacto de sucursales y fecha de revocación de asignaciones. Las RPC `portal_*` consultan el acceso del usuario y concentran las operaciones del dueño. La auditoría registra cambios de sucursal, perfil y asignación.

## Diagrama entidad-relación

```mermaid
erDiagram
    AUTH_USERS ||--o| PROFILES : identifica
    PROFILES ||--o| STAFF : registra
    PROFILES ||--o| CLIENTS : registra
    PROFILES ||--o{ NOTIFICATIONS : recibe
    STAFF ||--o{ STAFF_BRANCHES : trabaja
    ROLES ||--o{ STAFF_BRANCHES : clasifica
    ROLES ||--o{ ROLE_PERMISSIONS : concede
    PERMISSIONS ||--o{ ROLE_PERMISSIONS : define
    BRANCHES ||--o{ STAFF_BRANCHES : autoriza
    CLIENTS ||--o{ CLIENT_ASSIGNMENTS : historial
    BRANCHES ||--o{ CLIENT_ASSIGNMENTS : asigna
    STAFF_BRANCHES o|--o{ CLIENT_ASSIGNMENTS : entrena
    PLANS ||--o{ PLAN_PRICES : cotiza
    PLANS o|--o{ PROMOTIONS : aplica
    BRANCHES o|--o{ PROMOTIONS : publica
    CLIENTS ||--o{ MEMBERSHIPS : contrata
    BRANCHES ||--o{ MEMBERSHIPS : registra
    PLAN_PRICES ||--o{ MEMBERSHIPS : fija
    PROMOTIONS o|--o{ MEMBERSHIPS : descuenta
    MEMBERSHIPS o|--o| MEMBERSHIPS : renueva
    MEMBERSHIPS ||--o{ PAYMENTS : cobra
    PAYMENT_METHODS ||--o{ PAYMENTS : usa
    PAYMENTS ||--o| RECEIPTS : acredita
    PAYMENTS o|--o| CASH_MOVEMENTS : origina
    BRANCHES ||--o{ CASH_MOVEMENTS : contabiliza
    BRANCHES ||--o{ CASH_SESSIONS : abre
    CASH_SESSIONS o|--o{ CASH_MOVEMENTS : concilia
    MEMBERSHIPS ||--o{ ATTENDANCE : habilita
    BRANCHES ||--o{ EQUIPMENT : aloja
    EQUIPMENT ||--o{ MAINTENANCE : requiere
    CLIENTS ||--o{ ASSESSMENTS : historial
    STAFF_BRANCHES ||--o{ ASSESSMENTS : realiza
    ASSESSMENTS ||--o{ BODY_MEASUREMENTS : mide
    CLIENTS ||--o{ GOALS : persigue
    CLIENTS ||--o{ ROUTINES : recibe
    STAFF_BRANCHES ||--o{ ROUTINES : prescribe
    ROUTINES ||--|{ ROUTINE_DAYS : planifica
    ROUTINE_DAYS ||--o{ ROUTINE_EXERCISES : detalla
    MUSCLE_GROUPS ||--o{ EXERCISES : clasifica
    EXERCISES ||--o{ ROUTINE_EXERCISES : prescribe
    ROUTINES o|--o{ WORKOUTS : orienta
    CLIENTS ||--o{ WORKOUTS : ejecuta
    WORKOUTS ||--o{ WORKOUT_SETS : registra
    EXERCISES ||--o{ WORKOUT_SETS : ejecuta
    WORKOUT_SETS ||--o{ VISION_DETECTIONS : observa
    VISION_DETECTIONS ||--o{ TECHNIQUE_METRICS : cuantifica
    WORKOUTS ||--o{ RECOMMENDATIONS : aporta
    STAFF_BRANCHES o|--o{ RECOMMENDATIONS : revisa
    AUTH_USERS o|--o{ AUDIT_EVENTS : actua
    SETTINGS {
        uuid id PK
        text key UK
        jsonb value
    }
```
