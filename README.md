# Gestor de pagos

Calendario de suscripciones y recibos en español para Android e iOS. Los pagos se registran manualmente en SQLite. La app funciona sin conexión, sin cuenta y sin acceso a bancos.

[Galería 0.1.1 y pruebas en Android](docs/revision-0.1.1.md) · [Requerimientos](docs/requerimientos.md) · [Arquitectura](docs/arquitectura.md) · [Fases](docs/fases.md) · [Fuentes de los SVG](docs/recursos.md)

<p>
  <img src="docs/capturas/0.1.1/mismo-dia.png" width="30%" alt="Vencimientos del mismo día en filas separadas">
  <img src="docs/capturas/0.1.1/grupo.png" width="30%" alt="Detalle del día 24">
  <img src="docs/capturas/0.1.1/estadisticas-movil.png" width="30%" alt="Gráfico de servicios en móvil">
</p>

[Descargar el APK firmado](https://github.com/iovargasjeff/gestor-pagos/releases/latest) · [Publicación automática y migración desde la versión USB](docs/publicaciones.md)

## Cambiar un vencimiento

- Mantén pulsado un icono individual y suéltalo sobre el nuevo día. El calendario resalta el destino. Puedes soltarlo en un día que ya tenga pagos.
- Para elegir otro mes o año, arrastra el icono a **Fecha** y pulsa **Confirmar fecha** en el selector. También puedes tocar un pago y elegir **Editar fecha**.
- En los pagos mensuales, al mover el recibo dentro de su mes, el día elegido se aplica a ese mes y a los siguientes. Si eliges el 31, los meses más cortos usan su último día.
- Para mover solo un recibo, desactiva **Aplicar a los próximos meses** en **Editar fecha**. Cambiar el mes de destino también mueve solo ese recibo. Se conservan los importes, el estado de pago y las fechas de los otros recibos ya pagados.
- Si hay varios pagos el mismo día, abre el grupo y selecciona uno. **Deshacer** revierte el último cambio de fecha.

## Android

En **Ajustes → Avisos de vencimiento**, elige de 0 a 30 días de anticipación y una hora local. Activa el interruptor y pulsa **Guardar**. Los avisos agrupan pagos pendientes de ambas monedas, incluso si aún no tienen importe. La prueba se programa por separado. Android puede retrasar la entrega si el permiso de alarmas exactas está desactivado. Al forzar la detención de la app hay que volver a abrirla.

En **Copias de seguridad**, guarda un archivo JSON manualmente en una carpeta privada. Incluye los servicios, sus estados, el historial, las reglas de importe y la moneda. El archivo está sin cifrar. Para trasladarlo a otro teléfono, copia el archivo y usa **Restaurar desde archivo**. Confirma solo si quieres sustituir todos los registros. Los permisos y preferencias de aviso son propios de cada dispositivo. No hay sincronización automática.

En **Widgets**, toca **Calendario** o **Próximos pagos** y confirma en el escritorio de Android. También puedes añadirlos desde el selector de widgets del teléfono. Usan la moneda seleccionada y muestran información personal en la pantalla de inicio. Usa las flechas del calendario para consultar el mes anterior o el siguiente desde el escritorio. El saldo y los iconos corresponden al mes elegido. Pulsa **Hoy** para volver al mes actual. Toca el título para abrir ese mes en la app o toca un día para ver sus pagos.

Cada calendario conserva su propia selección. La tarjeta **Próximos pagos** muestra hasta tres pagos desde hoy, con icono, fecha e importe, independientemente del mes que estés mirando.

<p>
 <img src="android/app/src/main/res/drawable-nodpi/widget_calendar.png" width="47%" alt="Calendario de ejemplo">
 <img src="android/app/src/main/res/drawable-nodpi/widget_agenda.png" width="30%" alt="Próximos pagos de ejemplo">
</p>

## Pagos y gestos de la versión 0.1.3

Desliza el dedo **de derecha a izquierda o hacia arriba** para avanzar un mes. Para volver, desliza **de izquierda a derecha o hacia abajo**. La hoja reserva seis semanas para que el saldo y la agenda se mantengan en su sitio. Las flechas siguen disponibles. Mantén pulsada una ficha individual antes de arrastrarla para gestionar el servicio.

El catálogo incluye 67 marcas con iconos locales, entre ellas Canva Pro y Xbox Game Pass. Para crear un pago personalizado, busca su nombre o pulsa **Crear pago personalizado** al inicio de la lista de servicios.

Elige la frecuencia y el tipo de monto por separado.

- **Monto fijo** repite el importe de una suscripción en cada fecha.
- **Monto variable** genera un vencimiento por período. Si introduces una cifra al crear el servicio, se guarda solo para el primer recibo. Luz y agua usan este modo de forma predeterminada.
- **Una vez** crea un único pago y requiere un importe.

Los recibos sin monto aparecen como **Por definir**. Se cuentan aparte hasta que registres el importe. Toca un recibo y pulsa **Ingresar monto**. Después puedes marcarlo pagado. Para cambiar un servicio existente, abre **Tipo de monto** desde el vencimiento a partir del que deba aplicarse la nueva regla. Se conservan los recibos que ya tienen importes registrados.

<p>
  <img src="docs/capturas/0.1.2/frecuencia.png" width="30%" alt="Opciones de frecuencia">
  <img src="docs/capturas/0.1.2/sin-monto.png" width="30%" alt="Alta de luz con monto variable">
  <img src="docs/capturas/0.1.2/pendiente-variable.png" width="30%" alt="Recibo por definir en la agenda">
</p>

## Primera prueba

1. Pulsa **Poner en orden** para ver cómo se distribuyen las once fichas en el calendario. Los importes de esa presentación son ilustrativos. **Omitir** abre la agenda vacía.
2. Elige **Añadir mi primer pago** para comenzar con tus propios datos o **Usar datos de ejemplo** para guardar los once servicios de la demostración. Puedes quitar los ejemplos desde el engranaje sin borrar los pagos personales.
3. Usa **+** o toca un día libre para añadir una suscripción, un recibo o un pago personalizado. Elige soles o dólares y una frecuencia única, semanal, mensual o anual. El selector de moneda del engranaje cambia qué pagos se muestran.
4. Cada vencimiento tiene su propia fila. Tócala para modificar el importe o registrar el pago. Si coinciden varios en un día, toca el grupo en el calendario para desglosarlo. Mantén pulsado un icono individual del calendario para arrastrarlo a Pausar, Cancelar o Eliminar.
5. Abre **Estadísticas** desde el engranaje o el botón de barras en pantalla ancha. Toca un mes en el gráfico para consultar su detalle.

Cancelar en la app solo cambia el calendario local. El proveedor seguirá cobrando hasta que gestiones la baja con él. Si desinstalas la app puedes perder tus datos.

## Desarrollo

La versión 0.2.5 se preparó con Flutter 3.35.4, Dart 3.9.2 y JDK 21 para Android. El proyecto incluye la configuración de iOS y requiere macOS con Xcode para compilar y probar ese destino.

```sh
flutter pub get
dart analyze
flutter test
flutter run
```

Para construir un APK de prueba para Android de 64 bits, configura el SDK de Android y un JDK compatible con Gradle. La compilación local utiliza la firma de depuración. GitHub Actions publica el APK universal firmado de **Mis pagos** al fusionar un PR en `main`.

```sh
flutter build apk --release --target-platform android-arm64
```

## Estructura

- [lib/domain.dart](lib/domain.dart) calcula fechas, grupos y totales con importes en céntimos.
- [lib/store.dart](lib/store.dart) guarda servicios, excepciones y preferencias mediante sqflite.
- [lib/home.dart](lib/home.dart), [lib/calendar.dart](lib/calendar.dart) y [lib/group.dart](lib/group.dart) coordinan la navegación y dibujan la hoja y el panel de cada día.
- [lib/editor.dart](lib/editor.dart), [lib/actions.dart](lib/actions.dart) y [lib/insights.dart](lib/insights.dart) gestionan altas, cambios y gráficos.
- [test/fixtures](test/fixtures) reúne los datos de prueba de las tres referencias. El visor y las capturas originales de la skill gestor-pagos-ui se conservan localmente y no son dependencias del proyecto.

