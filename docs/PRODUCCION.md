# Desarrollo remoto y producción

## Codespace

Abre el Codespace de la rama `tafu-pos` en VS Code. El contenedor instala las dependencias con `npm ci`. Pulsa **F5** o ejecuta `npm run dev -- --host 0.0.0.0` y abre el puerto privado 5173 de VS Code. Usa **Commit** y **Push** desde Control de código fuente para publicar tus cambios. GitHub también acepta cambios en otros equipos o ramas. Si alguien cambia la misma rama desde otro equipo, integra esos cambios antes de publicar los tuyos.

El Codespace es un entorno de desarrollo. La web pública se ejecuta en un servicio de producción independiente.

## Firebase

1. Crea o elige un proyecto de Firebase. Activa **Cloud Firestore** en edición Standard y **Cloud Storage**. Selecciona la región antes de provisionar y habilita facturación para el bucket.
2. Despliega las reglas con `firebase deploy --project <id> --only firestore:rules,storage`. El navegador accede exclusivamente por la API de Tafu. Las reglas deniegan las operaciones directas de clientes de Firebase.
3. Usa una cuenta de servicio dedicada para Cloud Run. Asígnale `roles/datastore.user` en el proyecto y `roles/storage.objectUser` solo en el bucket de Tafu. La API usa Application Default Credentials y la identidad del servicio.
4. Configura `TAFU_FIREBASE_PROJECT`, `TAFU_STORAGE_BUCKET` con el nombre exacto del bucket y `TAFU_PUBLIC_URL` con el origen HTTPS definitivo. En producción el arranque exige Firebase y un origen HTTPS exacto. `TAFU_TRUSTED_PROXY_HOPS` queda en 0 hasta verificar cuántos proxies controlados añaden IP a `X-Forwarded-For`.
5. Activa TTL en el grupo `tafuSesiones`, campo `expiresAt`, para eliminar sesiones caducadas. El servidor valida la expiración incluso mientras Firestore espera para retirarlas. Activa copias programadas de Firestore y recuperación de objetos en el bucket. Prueba una restauración en un proyecto de prueba.

| Ruta | Datos |
| --- | --- |
| `restaurantes/{id}` | Perfil, ajustes del negocio y revisión de escritura |
| `restaurantes/{id}/categorias` | Categorías y orden |
| `restaurantes/{id}/productos` | Productos, categoría, SKU, variantes y referencia de foto |
| `restaurantes/{id}/pedidos` | Pedidos e historial |
| `restaurantes/{id}/comprobantes`, `turnos` | POS, documentos y caja |
| `tafuSlugs`, `tafuLogins`, `tafuSesiones` | Reserva de enlaces, acceso privado y sesiones |
| Bucket `restaurantes/{id}/productos/{archivo}.webp` | Fotos privadas, servidas por la API según publicación y pertenencia |

El backend verifica el restaurante de la sesión antes de consultar sus datos privados. Las escrituras se confirman en transacciones y rechazan versiones antiguas. El contador POS y el pedido se guardan en el mismo cambio. La instalación local conserva `.tafu/data-v2.json`; conectar Firebase empieza con los datos del proyecto seleccionado. La migración de pedidos y fotos locales debe realizarse con respaldo y autorización del dueño de los datos.

## Verificar con datos de prueba

La prueba local corre con `node scripts/test-persistence.mjs`. Para comprobar también Firestore y Storage, inicia `firebase emulators:start --project demo-tafu --only firestore,storage`, configura `FIRESTORE_EMULATOR_HOST=127.0.0.1:8082` y `FIREBASE_STORAGE_EMULATOR_HOST=127.0.0.1:9199` y ejecuta `node scripts/test-persistence.mjs --firebase-emulator`.

## Publicar la web

El `Dockerfile` compila el frontend y arranca Node detrás de HTTPS en Cloud Run. Sirve la app y su API bajo el mismo origen. Configura las variables en Cloud Run y guarda credenciales de terceros en Secret Manager. El servicio usa el puerto publicado por Cloud Run. Para llevar la app a un dominio propio, configura el HTTPS y el origen exacto antes de distribuir enlaces o imprimir QR.

Antes de abrir al público, configura presupuesto, alertas, límites de instancias, copias de seguridad y política de retención. Prueba un registro, una carta, una foto, un pedido y un cierre POS en staging con Firebase. Los límites de solicitudes actuales son por instancia. Para protección distribuida frente a abuso, aplica límites en el perímetro y valida la cadena de proxies antes de confiar en la IP reenviada. [Admin SDK y credenciales](https://firebase.google.com/docs/admin/setup) · [Planes de Storage](https://firebase.google.com/docs/storage/faqs-storage-changes-announced-sept-2024) · [Identidad de servicio en Cloud Run](https://cloud.google.com/run/docs/securing/service-identity)
