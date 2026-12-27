# Fases de desarrollo

Cada etapa deja un cambio revisable en Git. La columna de salida describe cómo comprobar el trabajo, no un estado de entrega.

| Fase | Entrega | Verificación |
|---|---|---|
| 0 | Requerimientos, arquitectura y referencias | Revisar alcance y escenarios de la skill |
| 1 | Proyecto Flutter, dominio y SQLite | Reabrir la base y comprobar excepciones, pagos, totales y fin de mes |
| 2 | Catálogo SVG y componentes | Comprobar procedencia, carga sin red y aspecto en lista y calendario |
| 3 | Inicio y movimiento | Comparar teléfono y vista ancha, giro, cifras y panel anclado con A y B |
| 4 | Alta, detalle y gestión | Crear un servicio, editar un recibo, marcarlo pagado, reabrir, arrastrar y deshacer |
| 5 | Estadísticas | Contrastar servicios, categorías y meses con el histórico local |
| 6 | Preparación de lanzamiento | Avisos locales, respaldo y restauración, accesibilidad, mediciones en teléfonos Android e iOS y firma de distribución |

Una cuenta opcional y sincronización requerirían una decisión posterior. No son dependencias de las fases anteriores.

## Avance de la versión 0.1.1

Se revisaron las fases 2 a 5 en un Samsung Galaxy S24. La [galería de la versión](revision-0.1.1.md) recoge el cambio de catálogo, los controles de pago y la adaptación del gráfico. La prueba física cubrió navegación e interacción. Aún quedan las mediciones de rendimiento y la validación en iOS.

## Avance de la versión 0.1.0

Las fases 0 a 5 cuentan con una primera implementación y [pruebas reproducibles](validacion.md). Se compiló el APK de prueba para Android ARM64. La siguiente revisión visual debe comparar el giro en meses de distinta altura, la entrada y salida de las tarjetas de arrastre, la tipografía y las marcas con un dispositivo físico.

La fase 6 queda pendiente. Antes de usar la app como único registro de vencimientos se deben implementar el respaldo, la restauración y los avisos locales. La distribución requiere probar Android e iOS y preparar las firmas de publicación.
