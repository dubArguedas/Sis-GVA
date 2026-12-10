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

- La política provisional de fin de mes queda documentada para confirmación del dueño del producto.
- La arquitectura futura conserva Expo, visión y ML en el backlog.

## Cierre de la base en desarrollo

SisGym tiene 37 tablas con RLS y 5 migraciones. El seed conserva 23 cuentas, 15 clientes y 16 membresías. Añade 3 sesiones de caja, 1 cierre, 14 movimientos vinculados, 10 días de rutina, 10 grupos musculares y 1 métrica técnica ficticia. Las vistas de evidencia para producción devuelven cero filas con el seed.

La revisión defensiva cubrió permisos de caja por sucursal, alcance de la vista de asignación de roles, separación de evidencia ficticia y privilegios de las vistas. `npm audit` informó cero vulnerabilidades. El aviso de Supabase sobre la protección contra contraseñas filtradas sigue vigente porque SisGym está en el plan Free y esa función se habilita desde Pro. La revocación de credenciales compartidas en chats requiere gestión desde la cuenta propietaria.

# Sprint 02 · Autenticación, roles y sucursales

La web incorpora inicio y cierre de sesión, recuperación de contraseña, panel adaptable, administración de usuarios y un directorio de sucursales. El dueño puede registrar, editar y dar de baja una sucursal, y asignar o retirar permisos de recepción y entrenamiento por sede. Cada rol recibe las opciones de navegación de su ámbito.

El acceso se valida en el servidor y los cambios administrativos quedan en auditoría. La migración de acceso web mantiene las cuentas ficticias del Sprint 01. El envío de recuperación de extremo a extremo se verifica con un buzón de prueba y una redirección configurada en Supabase.

## Arquitectura y calidad existentes

- La API de diagnóstico, su caso de uso, la composición y el lector PostgreSQL están separados por responsabilidad.
- Las pruebas verifican que el lector se pueda sustituir y que las dependencias de aplicación y dominio apunten hacia dentro del módulo.
- GitHub Actions ejecuta instalación reproducible, tipos, pruebas, compilación y una prueba HTTP contra la aplicación compilada.
- El flujo corre en cada push y en pull requests hacia `codex/desarrollo` y `main`. La aprobación funcional y el resto de principios SOLID se revisan en el pull request.
- La API consulta SisGym en ejecución y el entorno embebido se reserva para pruebas. En desarrollo se verificaron 30 tablas con RLS, 23 cuentas ficticias y seis sesiones reales de distintos roles y sucursales.
- Los nombres de los archivos de migración se alinearon con el historial registrado en SisGym. Se verificó que el contenido SQL de los cuatro archivos se conserva.
