# Arquitectura de Gestor de pagos

Flutter y Dart para Android e iOS. El calendario, la lista, el panel y el resumen leen la misma proyección mensual. La base SQLite local es la única autoridad persistente. No hay API, credenciales, analítica remota ni dependencia de red al abrir la app.

## Responsabilidades

| Capa | Responsabilidad |
|---|---|
| Dominio | Servicios, categorías, importe en unidades menores, moneda y fechas civiles. Expandir recurrencias de forma determinista sin depender de widgets ni SQL |
| Datos | Repositorio SQLite con sqflite. Migraciones por versión, claves foráneas, parámetros enlazados y transacciones. Base temporal real para pruebas |
| Aplicación | Controlador observable que coordina consultas y mutaciones. Tras cada escritura publica un estado coherente y permite derivar totales y gráficos |
| Presentación | Widgets, dibujo de papel, máscaras, sombras, gestos y transiciones. Mantener el progreso de las animaciones fuera del modelo persistente |
| Recursos | SVG empaquetados con procedencia, pictogramas y tipografía local. La aplicación no necesita el visor de referencias |

Se elige sqflite para usar la implementación móvil de SQLite directamente y evitar generación de código. El contrato del repositorio permite cambiar de adaptador sin tocar el cálculo mensual.

## Revisión de la versión 0.1.3

La revisión encontró SQL en el controlador, conversión de filas en el modelo de servicio y proyecciones anuales dentro de la pantalla de estadísticas. La versión 0.1.3 separa estas responsabilidades sin cambiar el formato de los datos.

- [domain.dart](../lib/domain.dart) contiene las reglas de vencimiento y la resolución de importes. [report.dart](../lib/report.dart) calcula totales, agrupaciones y la previsión de doce meses en la moneda seleccionada. Ambos módulos funcionan con Dart puro.
- [repository.dart](../lib/repository.dart) define las operaciones de pago y la lectura conjunta del libro y la moneda. [sqlite_repository.dart](../lib/sqlite_repository.dart) traduce filas y ejecuta consultas, transacciones y migraciones.
- [bootstrap.dart](../lib/bootstrap.dart) conecta el adaptador con [PaymentStore](../lib/store.dart) al inicio. El controlador depende del contrato y notifica a la interfaz tras confirmar la escritura y leer el estado actualizado. Si falla la escritura, la interfaz conserva el estado anterior.
- [home.dart](../lib/home.dart) reutiliza los mismos vencimientos para la hoja, el saldo y la agenda. Durante el giro, el saldo y la agenda conservan el mes anterior hasta completar la transición. [insights.dart](../lib/insights.dart) representa los resultados del informe y gestiona la interacción con el gráfico.

Las [pruebas de datos](../test/ledger_test.dart) verifican la migración, la reapertura de SQLite, las notificaciones tras una escritura y las proyecciones con recibos variables y distintas monedas. Las [pruebas de interfaz](../test/app_test.dart) cubren la navegación, el tamaño de la hoja, la posición del saldo y la agenda, el alta y el catálogo.

## Persistencia

Desde el esquema SQLite 2 se permite que `services.price` sea nulo cuando el monto es variable. La tabla `rates` guarda cambios de regla con fecha de efecto. Cada vencimiento usa primero el importe explícito de `payments`, luego la última regla vigente y finalmente el valor base del servicio. Una regla nueva sustituye las reglas programadas desde la fecha elegida. Los pagos registrados se conservan. El saldo y los gráficos suman los valores conocidos y muestran cuántos faltan. Un pago sin importe no se puede marcar como pagado.

La migración desde el esquema 1 se ejecuta dentro de una transacción de sqflite. Copia los identificadores y las excepciones, conserva las preferencias y comprueba las claves foráneas antes de retirar las tablas anteriores. La prueba de migración vuelve a abrir el archivo y verifica historial, moneda, cambios de regla y borrado en cascada.

El esquema 3 añade `moves(service, due, destination)` sin reescribir los recibos de la versión 2. La clave primaria y los importes usan el servicio y la fecha original (`Charge.scheduled`). La fecha visible (`Charge.date`) determina el mes de la agenda, los saldos, los avisos y los widgets. El libro excluye el vencimiento de su fecha original y lo incorpora una sola vez en el mes de destino. Dos recibos de una misma serie pueden coincidir sin sobrescribirse. Mover otra vez actualiza la misma fila. Volver al día original elimina la excepción. Borrar la serie elimina sus cambios en cascada.

El esquema 4 añade `monthly_days(service, since, day)`. La regla cambia el día desde el vencimiento elegido y sustituye las reglas de fecha posteriores. El libro mantiene las claves originales del historial y usa el último día de los meses que son más cortos. Los movimientos de otros recibos conservan prioridad. La transacción protege las fechas de otros recibos ya pagados y guarda los cambios necesarios para deshacer la operación.

Una serie registra id estable, nombre, marca, categoría, fecha inicial, frecuencia, moneda, importe previsto y estado. Una excepción por serie y fecha registra pago, anulación o importe específico. Congelar el importe al marcar como pagado. Una serie mensual que comenzó un día 31 se ajusta al último día válido y recupera el 31 cuando existe. Resolver fechas por calendario, nunca sumando bloques de 30 días. Evitar coma flotante en importes y mezclar monedas en el saldo.

El usuario edita un borrador hasta confirmar. El repositorio guarda una sola vez y el controlador notifica el cambio después de completarse. La presentación puede retener temporalmente la imagen del mes anterior. No consultar la base en cada cuadro de animación. En una fase posterior se podría sincronizar el repositorio mediante identificadores y revisiones, conservando la experiencia sin conexión.

## Integración de Android desde 0.2.0

El canal local `pagos/device` conecta Flutter con AlarmManager, las notificaciones, los widgets y el selector de documentos de Android. Las preferencias de aviso son locales al dispositivo y se guardan en SharedPreferences. Al arrancar el dispositivo o cambiar la hora se recalcula la siguiente alarma. El receptor inicia un motor Flutter sin pantalla para consultar el libro y reutilizar las reglas de dominio. La proyección de los widgets se actualiza tras escrituras y al cambiar de día. La agenda muestra como máximo tres pagos desde hoy en los próximos doce meses y el mes actual.

Las copias sin cambios de fecha conservan el formato `gestor-pagos/1`. Si hay movimientos individuales se usa `gestor-pagos/2`. Las copias con reglas mensuales usan `gestor-pagos/3`. La restauración valida los tres formatos y reemplaza servicios, excepciones, reglas, tarifas y moneda dentro de una transacción SQLite. El selector de documentos evita pedir acceso general al almacenamiento. El límite de archivo es 16 MiB.

La aplicación dibuja los widgets con Flutter en un árbol independiente. El calendario comparte PaperMonth, RingPainter y DayMarks con la pantalla principal. El listado usa Mark para las marcas. RemoteViews muestra el resultado en una imagen y abre la aplicación al tocar la cuadrícula. Las vistas previas del selector se generan con datos de prueba. La pantalla de ajustes usa las proyecciones del usuario.

El calendario de inicio superpone tres áreas táctiles a la cabecera de la hoja de 344 × 344 puntos. Las flechas y Hoy envían un PendingIntent de difusión explícito e inmutable al receptor de la app. Android guarda el mes por identificador de widget. Al volver al mes actual se borra la selección para que la hoja siga al calendario local. También se elimina al retirar el widget.

El canal entrega a Flutter los meses necesarios. Cada página lleva su propio índice de mes para descartar respuestas de una selección anterior. Un toque de navegación solo actualiza la instancia solicitada. Los avisos y la agenda siguen basándose en la fecha real.

### Cambio de mes desde el escritorio

Desde la versión 0.2.4 Flutter prepara las hojas con los importes, fechas y marcas de cada mes. Android conserva hasta doce imágenes PNG en la caché privada. La versión de las hojas cambia al actualizar los datos, la moneda o la fecha local. Este contenido se puede regenerar a partir de SQLite.

Al tocar una flecha, CalendarPages lee la página de destino fuera del hilo principal. PageTurn dibuja el doblez en Android durante 260 ms. El progreso depende del tiempo transcurrido. Cuando faltan hojas cercanas, la preparación de las siguientes se hace por separado. Si el sistema descarta la caché, el receptor vuelve a pedir a Flutter las imágenes necesarias. Si las animaciones están desactivadas se usa directamente la hoja final.

La actualización completa instala la imagen de alta resolución junto con el destino del título y los 42 destinos de las celdas. La selección se valida antes de mostrar la hoja para que una respuesta tardía no sustituya el mes elegido. Los destinos del widget se consumen una sola vez en la aplicación.

## Interfaz

A 390 puntos de ancho, la tarjeta mide 342 × 324 con margen de 24, doce aros y siete columnas. La hoja y el selector reservan siempre seis filas. La hoja usa 38 puntos por semana. La animación de bienvenida comparte estas medidas con el calendario. Para el giro, componer el mes entrante por debajo, deformar la hoja saliente y dibujar un reverso con iluminación y sombra. El panel diario crece a partir del centro medido de la celda. Compartir la misma información en la alternativa accesible de lista. Verificar por separado los efectos y la lógica.
