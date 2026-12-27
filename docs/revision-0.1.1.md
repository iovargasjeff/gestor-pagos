# Gestor de pagos 0.1.1

[Volver al proyecto](../README.md) · [Recursos SVG](recursos.md) · [Revisión anterior](validacion.md)

## Agenda y controles

<p>
<img src="capturas/0.1.1/mismo-dia.png" width="30%" alt="Una fila por pago">
<img src="capturas/0.1.1/orden.png" width="30%" alt="Menú de orden con marca activa">
<img src="capturas/0.1.1/detalle.png" width="30%" alt="Ficha del pago">
</p>

El día puede contener varios pagos en el calendario. Cada fila de la agenda abre un vencimiento individual. Los menús de orden, frecuencia y moneda comparten la cápsula, la flecha y el indicador de selección. Ajustes, detalle, cambio de importe, confirmación de borrado y fechas usan un panel blanco con esquinas redondeadas.

<p>
<img src="capturas/0.1.1/ajustes.png" width="30%" alt="Ajustes">
<img src="capturas/0.1.1/plan.png" width="30%" alt="Plan de ChatGPT y próximos cobros">
<img src="capturas/0.1.1/fecha.png" width="30%" alt="Calendario de selección de fecha">
</p>

## Catálogo y estadísticas

El catálogo contiene 65 marcas SVG locales que ocupan 98 279 bytes en conjunto. La búsqueda de ChatGPT admite espacios. Los botones Go, Plus y Pro cambian el nombre del plan. El usuario indica el importe de su recibo. Los planes no se importan de una cuenta externa.

<p>
<img src="capturas/0.1.1/streaming.png" width="30%" alt="Streaming">
<img src="capturas/0.1.1/ia.png" width="30%" alt="Inteligencia artificial">
<img src="capturas/0.1.1/estadisticas-movil.png" width="30%" alt="Estadísticas en formato vertical">
</p>

Las columnas conservan un ancho mínimo. Cuando faltan puntos para mostrarlas todas se pueden deslizar y aparece una barra de desplazamiento. Se omiten los nombres verticales que no caben y se conservan los importes en el detalle. Las barras de [categorías](capturas/0.1.1/categorias-movil.png) y [meses](capturas/0.1.1/meses-movil.png) se pueden comparar con la [vista ancha](capturas/0.1.1/estadisticas.png).

## Pruebas

- Las 14 pruebas de SQLite y Flutter pasaron y el análisis de Dart terminó sin incidencias. Para regenerar las capturas usa `flutter test --dart-define=CAPTURE=true`.
- Se actualizó el APK ARM64 sobre la versión 0.1.0 por USB en un Galaxy S24. Se verificaron la firma de prueba, los datos preexistentes y el funcionamiento de los controles. El esquema de SQLite sigue en la versión 1.
- Se revisaron la transición de mes con A70–A153, la apertura del grupo con B94–B165, el alta con C1248–C1313 y los cambios de gráfico con C1936–C2011 y C2038–C2113. Las capturas de este documento se generaron con datos ficticios. Las grabaciones del teléfono se conservan fuera de Git.
- La curva y la sombra del papel son aproximadas. La referencia presenta un relevo de barras más escalonado. El diseño de los paneles secundarios sigue el lenguaje visual de las escenas disponibles. No se han medido los cuadros por segundo ni validado iOS.

