# Tafu App

Carta móvil y gestión de pedidos para restaurantes. Cada negocio registra su cuenta y empieza con una carta vacía.

## Abrir en Windows

Haz doble clic en **Abrir Tafu.cmd**. Para depurar en VS Code, abre **tafu-app.code-workspace**, instala las dependencias con `npm ci` y pulsa **F5** con **Tafu · Desarrollo**. El launcher de Windows usa Node.js 22.12 o superior, instala las dependencias cuando hace falta, compila el proyecto y abre el navegador en `http://127.0.0.1:4180`. Mantén abierta la terminal mientras usas la app. Para servir solo en tu equipo, ejecuta `"Abrir Tafu.cmd" --local` desde CMD.

1. Registra tu restaurante con correo y contraseña. El enlace queda bajo `/carta/<nombre>`.
2. En **Catálogo**, crea las categorías, ordénalas y agrega tus productos con nombre, descripción, precio y foto. Tafu procesa la foto y muestra una vista previa con el fondo transparente. Puedes cambiarla o subir un PNG con transparencia.
3. En **Perfil y QR**, completa el perfil, configura el WhatsApp con indicativo y publica la carta. Descarga el QR general o el de una mesa. Copia el enlace general para ponerlo directamente en el chat o en la respuesta automática de WhatsApp del negocio.
4. Prueba ambos accesos desde el celular. El QR abre la carta para pedir en mesa. El enlace general muestra la misma carta y prioriza domicilio si está habilitado.
5. Los pedidos en mesa llegan al panel. En domicilio, el CRM genera un número y registra una solicitud pendiente antes de abrir WhatsApp. El cliente envía el mensaje en el chat y el personal confirma la solicitud con el mismo número en **Pedidos**. En **Clientes** se agrupan los contactos de domicilios confirmados.

## Compartir desde un celular

El launcher habilita pruebas en la misma red Wi-Fi. **Perfil y QR** genera el enlace con la dirección local del equipo. Si Windows pide permiso para Node en redes privadas, habilítalo para que los celulares de esa red puedan llegar al servidor. La dirección Wi-Fi puede cambiar y el equipo debe seguir encendido.

Para usar la carta desde casa y conservar los QR impresos necesitas alojar la app en una dirección pública estable con HTTPS. Configura `TAFU_PUBLIC_URL` con esa dirección antes de generar los QR. El enlace local sirve en el equipo y el enlace Wi-Fi sirve dentro de esa red. El panel abre el chat de WhatsApp mediante un enlace y la confirmación la hace el personal.

## Desarrollo y alojamiento

- `npm ci` instala dependencias. `npm run dev` abre Vite y la API. `npm run build` y `npm start` sirven la versión compilada.
- `HOST` y `PORT` controlan la escucha del servidor. `TAFU_PUBLIC_URL` define el origen HTTPS que usa el generador de enlaces y protege la cookie con la marca Secure.
- `TAFU_DATA_FILE` permite poner la base JSON en un disco persistente. Por defecto es `.tafu/data-v2.json`. Las fotos y el modelo se guardan junto a ese archivo. Ejecuta una instancia por archivo y respalda la carpeta de datos. Las sesiones del panel se reinician cuando para el servidor.
- El recorte corre en Tafu con U²-Net y ONNX Runtime. La primera foto opaca descarga el modelo de 4,6 MB y valida su SHA-256. Las fotos se procesan en el servidor de Tafu y quedan guardadas en WebP. El recorte automático se revisa en el editor antes de publicar. [U²-Net](https://github.com/xuebinqin/U-2-Net) · [Archivo ONNX](https://github.com/danielgatis/rembg/blob/main/rembg/sessions/u2netp.py)

## Directorio y POS

La portada lista las cartas publicadas. Un enlace de mesa abre la carta directamente, y el área de negocios está en `/restaurante`. Los productos pueden tener tamaños u otras variantes con precio y SKU propios. El POS liga los comprobantes a pedidos de la carta y ventas de mostrador.

- [Carpetas del workspace](docs/ESTRUCTURA.md)
- [Caja, plantilla POS y conexión de facturación electrónica](docs/FACTURACION.md)

## Desarrollo remoto y web pública

- [Codespaces, Firebase, Cloud Run y operación](docs/PRODUCCION.md)
- [Controles y revisión de seguridad](docs/SEGURIDAD.md)
