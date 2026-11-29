# Carpetas del workspace

| Área | Carpetas | Contenido |
| --- | --- | --- |
| Cliente | `src/cliente/directorio` | Portada pública y tarjetas de restaurantes |
| Cliente | `src/cliente/carta` | Carta anónima, QR, detalle, variantes y carrito |
| Cliente | `src/cliente/pedido` | Confirmación y entrega de pedidos |
| Restaurante | `src/restaurante/acceso` | Registro e inicio de sesión |
| Restaurante | `src/restaurante/catalogo` | Categorías, productos, fotos y variantes |
| Restaurante | `src/restaurante/perfil` | Perfil, publicación de carta y códigos QR |
| Restaurante | `src/restaurante/crm` | Pedidos, clientes, SKU y referencias de ventas |
| Restaurante | `src/restaurante/pos` | Caja, cobros, plantilla, impresión y documentos electrónicos |
| Compartido | `src/compartido`, `dominio` | UI, API cliente y reglas de productos reutilizadas por el servidor |
| Servidor | `server/cliente` | Pedidos y resolución de líneas desde el catálogo |
| Servidor | `server/restaurante/catalogo`, `server/restaurante/pos` | Validación de catálogo, caja, numeración y emisión |
| Servidor | `server/compartido` | HTTP y persistencia |
| Herramientas | `.vscode`, `scripts` | Arranque del workspace |
