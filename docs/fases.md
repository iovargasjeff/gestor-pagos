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

## Avance de la versión 0.2.4

Se compararon cuatro giros entre marzo y abril de 2027 en un Galaxy S24, dos en cada sentido. Se midió el intervalo desde el primer cambio visible en la flecha hasta el último cambio de la cuadrícula en la grabación original.

| Versión | Duraciones observadas (ms) | Media aproximada |
|---|---|---|
| 0.2.3 | 850, 834, 850, 823 | 839 ms |
| 0.2.4 | 274, 268, 268, 276 | 272 ms |

La medición corresponde a meses cercanos ya preparados y al escritorio de este teléfono. Una página que se tenga que generar desde cero puede tardar más. Los tiempos de la grabación incluyen la presentación del escritorio y no miden el instante físico de contacto.

En otra prueba se recorrieron cinco meses en cada sentido con diez toques a intervalos de unos 420 ms. Se comprobó la apertura de un mes desde su título y de una fecha desde su celda. Los vídeos se conservan fuera de Git.

## Avance de la versión 0.2.2

En un Samsung Galaxy S24 se actualizó el widget existente sin retirarlo. Se verificó el recorrido diciembre de 2026 → enero de 2027 → diciembre de 2026 → noviembre de 2026 → Hoy. El escritorio siguió en primer plano. Enero mostró los vencimientos y el saldo, y el regreso a diciembre con Hoy produjo la misma imagen que al volver con la flecha. Las capturas del teléfono se guardan fuera del repositorio.

Dos toques rápidos en la flecha derecha avanzaron de diciembre a febrero. La prueba de renderizado compara la misma hoja generada por separado y en conjunto con otras páginas. También verifica que un cambio individual de mes no genere la agenda.

## Avance de la versión 0.2.1

Android incorpora avisos locales configurables, exportación y restauración manual de copias y dos widgets de inicio. En un Galaxy S24 se comprobó la entrega del aviso de prueba, la programación, la creación y lectura del archivo y la visualización de ambos widgets. Se canceló el reemplazo de datos en el dispositivo. Las pruebas de SQLite cubren la restauración y la reversión ante fallos. Las vistas previas del selector usan datos de ejemplo.

Quedan pendientes la integración de estas funciones en iOS, la comprobación de avisos tras reiniciar un dispositivo y la preparación de la distribución.

## Avance de la versión 0.1.3

Se verificó la actualización desde 0.1.2 en un Samsung Galaxy S24. Se probaron gestos horizontales y verticales entre marzo, abril y mayo de 2027, incluido el paso de cinco a seis semanas. En los 760 fotogramas de la grabación, el encabezado de próximos pagos conservó su altura. El saldo se mantuvo a la misma altura cuando estaba visible. La hoja lo cubre brevemente durante el giro.

Se revisaron el acceso al pago personalizado, el selector de fecha y las búsquedas de Canva Pro y Xbox Game Pass. La prueba física se realizó sin guardar pagos nuevos. Las capturas y la grabación se conservan fuera del repositorio.

Las 21 pruebas automatizadas pasaron y el análisis estático terminó sin incidencias. La [revisión de arquitectura](arquitectura.md) documenta la separación de SQLite, el controlador y las estadísticas. El esquema sigue en la versión 2.

## Avance de la versión 0.1.1

Se revisaron las fases 2 a 5 en un Samsung Galaxy S24. La [galería de la versión](revision-0.1.1.md) recoge el cambio de catálogo, los controles de pago y la adaptación del gráfico. La prueba física cubrió navegación e interacción. Aún quedan las mediciones de rendimiento y la validación en iOS.

## Avance de la versión 0.1.0

Las fases 0 a 5 cuentan con una primera implementación y [pruebas reproducibles](validacion.md). Se compiló el APK de prueba para Android ARM64. La siguiente revisión visual debe comparar el giro en meses de distinta altura, la entrada y salida de las tarjetas de arrastre, la tipografía y las marcas con un dispositivo físico.

En la versión 0.1.0 quedaba pendiente la fase 6. Antes de usar la app como único registro de vencimientos se deben implementar el respaldo, la restauración y los avisos locales. La distribución requiere probar Android e iOS y preparar las firmas de publicación.
