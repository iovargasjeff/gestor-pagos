# APK de Android

## Flujo

El trabajo diario se sube a `development`. Abre un PR hacia `main` y revisa los cambios. Al actualizarse `main`, [Publicar APK](../.github/workflows/release-android.yml) consulta en GitHub si el commit corresponde a un PR fusionado en esa rama. Solo entonces se compila el commit integrado. Cerrar un PR sin fusionar y hacer un push directo no publican versiones. Para repetir una ejecución fallida, usa **Re-run failed jobs**. Para lanzar una versión nueva a mano, usa **Run workflow** sobre `main`.

1. Un ejecutor con permiso de lectura prepara Flutter 3.35.4 y JDK 21, respeta el archivo de dependencias, ejecuta el análisis y las pruebas y compila un APK universal sin firma con `GESTOR_DISTRIBUTION=true`.
2. El entorno `android-release`, restringido a `main`, recibe el APK en otro ejecutor. Comprueba paquete, versión, firma y huella del certificado antes de publicar. El archivo intermedio expira en un día.
3. [Releases](https://github.com/iovargasjeff/gestor-pagos/releases) contiene el APK firmado y su suma SHA-256. El repositorio es privado. Inicia sesión con acceso al proyecto para descargarlos.

El nombre de versión sale de `pubspec.yaml`. El número de compilación se calcula sumando 9 al número de ejecución de este flujo. Cada fusión obtiene un número nuevo aunque el nombre se mantenga. Las ejecuciones omitidas o fallidas pueden dejar saltos entre números. Si se sustituye el flujo por otro, ajusta la base para que los números sigan creciendo.

## Primera instalación

**Mis pagos** (`com.iovargasjeff.gestorpagos`) usa la firma de publicación. **Gestor de pagos** (`com.iovargasjeff.gestor_pagos`) conserva la firma y la base local de las pruebas por USB. Ambas pueden coexistir.

1. Guarda una copia JSON actual desde **Copias de seguridad** en Gestor de pagos. Conserva ese archivo en privado.
2. Instala el APK de la versión elegida, abre Mis pagos y restaura la copia desde los ajustes. Restaurar reemplaza los datos que hubiera en la aplicación de destino.
3. Revisa saldos y pagos antes de dejar de usar la versión anterior. Configura widgets y avisos en Mis pagos. Si las dos aplicaciones tienen avisos activos puedes recibir duplicados.

Para las siguientes versiones instala el APK encima de Mis pagos. La base de datos permanece en el mismo paquete. Las copias con fechas reprogramadas requieren la versión 0.2.5 o posterior.

## Firma

Se usa un almacén PKCS12 exclusivo del proyecto con alias `gestor-pagos`. Los dos secretos del entorno son `ANDROID_KEYSTORE_BASE64` y `ANDROID_KEYSTORE_PASSWORD`. La clave privada y su contraseña no se guardan en Git. Conserva una copia cifrada y recuperable fuera del repositorio. Si cambia el certificado por error, el flujo se detiene al contrastar su huella. Revisa el origen del cambio antes de aceptar otra huella.
