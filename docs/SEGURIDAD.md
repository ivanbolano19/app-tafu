# Revisión de seguridad de Tafu

La revisión cubre el frontend React, el servidor Node y la configuración de Firebase. Las verificaciones comprueban controles concretos. Una puesta en producción requiere configuración de infraestructura, pruebas sobre el dominio real y mantenimiento de dependencias.

## Prioridad alta

1. **Separación de restaurantes.** La sesión se resuelve en el servidor y determina el identificador del negocio. Firestore separa las colecciones por restaurante. El directorio público proyecta solo los campos destinados a la carta. Las reglas de Firestore y Storage deniegan todo acceso directo de clientes; protege también los permisos IAM de la cuenta de servicio. `server/restaurante/rutas.mjs`, `server/compartido/persistencia/firebase.mjs`, `firestore.rules`.
2. **Cookies y solicitudes.** Las sesiones de Firebase se guardan con identificador derivado por hash y expiración. Producción exige HTTPS, cookie Secure y HttpOnly, y origen exacto más un encabezado de la SPA en los cambios de estado. `server/restaurante/acceso/accounts.mjs`, `server/compartido/security.mjs`.
3. **Fotos y secretos.** La API limita tamaño, decodifica y normaliza las fotos, valida el prefijo del dueño y decide su visibilidad. Usa identidad de servicio y Secret Manager para credenciales externas. `server/restaurante/fotos/`, `storage.rules`, `.dockerignore`.

## Prioridad media y operación

4. **Navegador y código.** CSP restringe scripts a Tafu, prohíbe incrustar la página y limita solicitudes al mismo origen. La compilación excluye mapas de código fuente. El JavaScript enviado al navegador se puede inspeccionar y el repositorio público se puede clonar. Conserva credenciales y lógica sensible del lado del servidor. `server.mjs`, `vite.config.js`.
5. **Abuso y dependencias.** Hay límites por instancia para registro, acceso, pedidos y procesamiento de fotos. CI compila y audita dependencias de producción. Configura límites globales y alertas de tráfico en el perímetro, además de monitoreo y rotación de credenciales. `server/api.mjs`, `.github/workflows/ci.yml`.
6. **Continuidad.** Activa copias, TTL, alertas y pruebas de restauración en Firebase. Revisa recuperación de cuenta y MFA antes de sumar personal con acceso administrativo. Separa las credenciales de producción y desarrollo. [Guía de producción](PRODUCCION.md)
