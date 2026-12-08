# Sprint 01 · Arquitectura y base de datos

## Verificación local

Tres migraciones aplicadas a una base PostgreSQL embebida. La suite ejecuta el seed dos veces y verifica RLS con identidades simuladas de dueño, recepción, entrenador y cliente en diferentes sucursales. Comprueba además vigencia, IMC, asistencia, claves foráneas, confirmación de sesiones, auditoría y revisión de recomendaciones.

La compilación de Next.js terminó correctamente. La ruta local respondió HTTP 200 y devolvió 30 tablas con este inventario de datos ficticios:

| Área | Registros |
|---|---|
| Identidad | 3 sucursales, 1 dueño, 3 recepcionistas, 4 entrenadores y 15 clientes |
| Oferta | 6 planes, 6 precios, 3 promociones y 4 métodos de pago |
| Operación | 16 membresías (8 activas, 4 vencidas y 4 pendientes al cargar), 11 pagos, 11 comprobantes, 14 movimientos y 7 asistencias |
| Equipamiento | 6 equipos y 3 mantenimientos |
| Seguimiento | 30 evaluaciones, 30 mediciones y 15 objetivos |
| Entrenamiento | 15 ejercicios, 5 rutinas, 15 prescripciones, 5 sesiones y 10 series |
| Integraciones | 1 detección ficticia, 1 recomendación ficticia y 15 notificaciones |

## Pendientes de aceptación

- SisGym es el entorno de desarrollo confirmado. Las migraciones se aplicaron y se verificaron 30 tablas con RLS. El aprovisionamiento de cuentas ficticias y la validación con sus JWT requieren la clave de administración de desarrollo.
- La política provisional de fin de mes queda documentada para confirmación del dueño del producto.
- La arquitectura futura conserva Expo, visión y ML en el backlog.

# Sprint 02 · Arquitectura por capas y calidad

- La API de diagnóstico, su caso de uso, la composición y el lector PostgreSQL están separados por responsabilidad.
- Las pruebas verifican que el lector se pueda sustituir y que las dependencias de aplicación y dominio apunten hacia dentro del módulo.
- GitHub Actions ejecuta instalación reproducible, tipos, pruebas, compilación y una prueba HTTP contra la aplicación compilada.
- El flujo corre en cada push y en pull requests hacia `codex/desarrollo` y `main`. La aprobación funcional y el resto de principios SOLID se revisan en el pull request.
- La API consulta SisGym en ejecución y el entorno embebido se reserva para pruebas. El conector registró las migraciones por nombre con versiones remotas `20261208205127` (esquema), `20261208205133` (acceso), `20261208205141` (reglas) y `20261208205243` (diagnóstico). Sus versiones de archivo se conservan en el repositorio.
