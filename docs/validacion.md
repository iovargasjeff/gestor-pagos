# Revisión de la versión 0.1.0

[Ver el recorrido de Flutter](capturas/recorrido.mp4) · [Volver al proyecto](../README.md)

Las imágenes son renderizados de widgets de la aplicación con datos de prueba. El vídeo encadena tres escenarios independientes a 30 cuadros por segundo. No mide el rendimiento de un teléfono. Las barras de sistema, el marco del dispositivo y la cámara del anuncio quedan fuera del diseño.

## Pantalla móvil

<p>
  <img src="capturas/inicio.png" width="31%" alt="Diciembre con cuatro pagos pendientes">
  <img src="capturas/giro.png" width="31%" alt="Reverso de la hoja a mitad del cambio">
  <img src="capturas/enero.png" width="31%" alt="Enero con seis pagos pendientes">
</p>

La referencia A usa una superficie lógica de 390 × 848, con margen de 24 y tarjeta de 342 × 306 para cinco semanas. Las anillas se dibujan con gradientes. La parte impresa se deforma en 36 franjas usando posiciones muestreadas de la referencia. El ciclo de la hoja dura 783 ms y el cambio de cifra se escalona por dígitos. La separación entre filas es de 42 puntos. Noviembre de 2026 ocupa seis filas al comenzar la semana en lunes.

<p>
  <img src="capturas/grupo.png" width="31%" alt="Panel del 24 de diciembre">
  <img src="capturas/catalogo.png" width="31%" alt="Catálogo de marcas y servicios">
  <img src="capturas/alta.png" width="31%" alt="Recibo de luz por 85,70 soles">
</p>

El panel de B se abre en 533 ms desde la coordenada de la celda. Se invierte hacia abajo si hay más espacio allí. Las filas permiten abrir un vencimiento individual. El estado pagado aparece en la ficha y en el listado.

## Bienvenida y disposición ancha

<p>
  <img src="capturas/bienvenida.png" width="31%" alt="Once servicios sobre el botón Poner en orden">
  <img src="capturas/organizando.png" width="31%" alt="Fichas en tránsito a sus días">
  <img src="capturas/ejemplo.png" width="31%" alt="Vista de ejemplo antes de guardar">
</p>

Las fichas llegan durante 2 s y viajan a sus fechas durante 1,13 s. La pila usa destinos fijos y rebote animado. El ejemplo se basa en once servicios del vídeo C y usa el día del dispositivo. Por eso el saldo pendiente cambia según la fecha de apertura.

![Calendario ancho y lista independiente](capturas/ancho.png)

[Catálogo ancho](capturas/catalogo-ancho.png) · [Transición de Apple Music al editor](capturas/transicion-alta.png) · [Alta confirmada](capturas/alta-confirmada.png) · [Arrastre a Cancelar](capturas/arrastre.png)

En pantallas de al menos 760 puntos, el calendario comienza en domingo, igual que la referencia C. En móvil comienza en lunes. Las fichas de la cuadrícula destacada del catálogo se desplazan y crecen hasta el encabezado del editor. Los recibos domésticos tienen acceso directo y permiten ajustar el importe de cada vencimiento.

![Gráfico de importes por servicio](capturas/estadisticas.png)

[Distribución por categorías](capturas/categorias.png) · [Detalle por meses](capturas/meses.png)

El resumen proyecta doce meses desde el mes abierto y calcula el promedio. La comparación con el período anterior se muestra solo si tiene datos. Las columnas de servicios y categorías usan el mes abierto. El gráfico mensual incluye nueve meses anteriores, el seleccionado al entrar y dos posteriores. Los meses sin cargos se mantienen en cero.

## Pruebas reproducibles

| Caso | Resultado esperado y observado |
|---|---|
| A0 → A202 | Cuatro pendientes por USD 58,97 en diciembre y seis por USD 73,96 en enero |
| B0 → B160 | Tres cargos del día 24 por USD 46,98 sin alterar los USD 58,97 del mes |
| C854 y alta | USD 75,95 pendientes y USD 86,94 tras añadir Apple Music |
| C854 y cancelación independiente | USD 57,96 al cancelar Netflix y USD 75,95 al deshacer |
| Recibo de luz | Entrada con coma decimal, persistencia de 8570 céntimos en PEN y marca de pago |
| SQLite | Reapertura de una base temporal, historial pagado, importe variable, borrado en cascada y monedas separadas |
| Adaptación | Pantalla de 320 × 590, rotación simulada, texto al 135 %, movimiento reducido y espacio reservado para el teclado |
| Recursos | Carga simultánea de 21 SVG de marcas en Flutter |

Ejecuta estas órdenes desde la raíz. Se requiere FFmpeg solo para codificar el vídeo. La última orden escribe el recorrido en la carpeta de capturas.

```sh
flutter test --dart-define=CAPTURE=true
flutter test --dart-define=RECORD=true --plain-name "Vídeo" test/app_test.dart
ffmpeg -hide_banner -loglevel error -y -framerate 30 -i artifacts/frames/%04d.png -c:v libx264 -crf 16 -pix_fmt yuv420p -movflags +faststart -an docs/capturas/recorrido.mp4
```

## Alcance de la comprobación

- El análisis de Dart y las once pruebas de dominio, persistencia y widgets se ejecutaron en Windows. Tres pruebas adicionales generan los 483 fotogramas del recorrido.
- El APK Android identifica el paquete `com.iovargasjeff.gestor_pagos`, versión 0.1.0, código 1, API mínima 24 y arquitectura arm64-v8a. Se comprobó la firma APK v2 de prueba, el contenido del paquete y la ausencia del permiso INTERNET.
- Falta probar en dispositivos físicos, medir los tiempos de renderizado, validar las áreas seguras reales y compilar iOS. La similitud se revisó visualmente. No existe certificación de igualdad píxel a píxel.
- Las [marcas](recursos.md), la fuente Inter, el giro por franjas, el cierre del panel y la caída de fichas son aproximaciones. El idioma, los accesos del encabezado móvil, los recibos domésticos y las monedas se adaptaron al gestor de pagos.

