# Reglas de negocio

- La fecha de negocio se calcula en `America/La_Paz`. Los eventos conservan instantes con `timestamptz`.
- Los cambios de sucursal o entrenador se representan cerrando la asignación anterior y creando una fila nueva. Cada cliente admite una asignación abierta.
- La vigencia se cuenta con ambos extremos incluidos. El 5 de enero más un mes cubre hasta el 4 de febrero. El pase diario cubre la misma fecha y la clave única permite una asistencia por membresía y fecha.
- **Política provisional de fin de mes.** Si el día de inicio falta en el mes de destino, PostgreSQL ajusta al último día de ese mes y después se resta un día. El 31 de enero de 2026 termina el 27 de febrero y el 31 de enero de 2028 termina el 28 de febrero. La validez comercial de esos casos requiere decisión del dueño del producto antes de fijar la regla definitiva.
- El contrato conserva duración, fecha final y precio histórico. En el alta se toma el precio vigente al comienzo y se valida la cobertura de la promoción. Una renovación enlaza la membresía anterior del mismo cliente y comienza después de su vencimiento.
- Los importes se registran en bolivianos con precisión decimal de dos cifras. Los métodos de pago se administran desde el catálogo. Comprobantes y movimientos conservan la referencia al pago original.
- Una sucursal admite una caja abierta. Los movimientos nuevos pertenecen a esa caja y, si derivan de un pago, conservan su importe. El cierre registra quién contó el efectivo, a qué hora y cuánto contó. El saldo esperado se deriva de la apertura y los movimientos.
- El IMC se genera como peso en kg dividido entre la estatura en metros al cuadrado, redondeado a dos decimales. Las medidas corporales son filas por sitio y evaluación. La evaluación se registra cuando corresponda.
- Una sesión en borrador puede guardar repeticiones reales superiores a las prescritas. El cliente confirma su sesión con al menos una serie. Las series quedan bloqueadas al confirmar.
- Cada rutina tiene al menos un día de planificación y la posición del ejercicio es única dentro del día. La asignación al cliente conserva sus fechas de vigencia. Los ejercicios ejecutados se obtienen de las series realizadas.
- El entrenador decide la aprobación o rechazo de recomendaciones desde su sucursal. Las decisiones no cambian la rutina. Los entrenamientos, detecciones y recomendaciones del seed se marcan como prueba. Las vistas de evidencia filtran entrenamientos ficticios y detecciones ficticias o pendientes de confirmación.
