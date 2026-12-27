# Gestor de pagos

Aplicación móvil en español para Android e iOS. Sirve para recordar y registrar vencimientos. El usuario registra los pagos manualmente. La aplicación no mueve dinero ni modifica contratos con proveedores.

## Funciones prioritarias

1. Abrir sin registro, sin conexión y sin datos inventados. Ofrecer un ejemplo opcional que se pueda sustituir por datos personales.
2. Mostrar el saldo pendiente del mes, calendario de papel, próximos vencimientos e historial pagado. Distinguir hoy, otros meses, vencidos y pagados. Deslizar de derecha a izquierda o hacia arriba para avanzar y al revés para volver. Mantener la altura de la hoja y la posición del saldo y la agenda al cambiar de mes. Permitir volver a hoy.
3. Crear servicios desde un catálogo de marcas o por nombre, incluyendo bancos, luz, agua, celular e internet. Centrar el acceso al pago personalizado en el catálogo y los resultados de búsqueda. Admitir pagos únicos, suscripciones y recibos de importe variable. Editar un vencimiento sin cambiar el histórico. Separar totales por moneda.
4. Agrupar por día en el calendario y desplegar el detalle desde la celda. En la agenda cada pago ocupa una fila independiente incluso al compartir fecha. Registrar o revertir un pago, pausar y cancelar una serie conservando pagos previos. Confirmar el borrado definitivo. Ofrecer acciones de toque además del arrastre.
5. Consultar distribución por servicios, categorías y meses. Mantener accesibles las cantidades cuando el gráfico no admita etiquetas.
6. Incorporar avisos locales y respaldo exportable antes de distribuir la aplicación. El acceso con cuenta y la sincronización quedan fuera del alcance actual.
7. En Android, permitir que cada calendario de inicio cambie de mes con flechas y vuelva a la fecha actual sin abrir la aplicación. Actualizar el saldo y las marcas de esa hoja sin alterar la agenda de próximos pagos ni los avisos.
8. Mantener pulsado un pago individual para soltarlo en otro día visible o sobre la tarjeta **Fecha**. Los días con varios pagos permiten elegir uno y editar su fecha desde el detalle. Conservar importe, estado y frecuencia de la serie. Ofrecer **Deshacer** y actualizar también los avisos y widgets.

## Criterios visuales y de datos

- Usar la skill gestor-pagos-ui. A0 guía el teléfono, A79–151 el papel y la cifra. B81–288 define el grupo anclado. C854 guía la disposición ancha, C1210 el alta, C1655 el arrastre y C1910–2100 las estadísticas. No dibujar el marco del dispositivo ni los rótulos publicitarios.
- Con los datos de A, los cuatro pendientes de diciembre suman 58,97 y en enero pasan a 73,96. En B el 24 suma 46,98 y el total permanece en 58,97 al abrir y cerrar. El alta y la cancelación de C parten de estados separados.
- Probar mes de seis semanas, años bisiestos, día 31, rotación, texto ampliado, movimiento reducido, teclado, arranque sin red y persistencia tras cerrar. El cambio de importe debe repercutir en todas las vistas.
- Objetivo de 60 cuadros por segundo en equipo físico de gama media. Comparar el giro y la apertura en estados intermedios con los PNG originales. La igualdad visual se revisa por captura y no se deduce de pruebas funcionales.
