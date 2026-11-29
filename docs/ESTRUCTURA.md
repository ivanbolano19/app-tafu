# Mapa del workspace de Tafu

## Cliente

| Carpeta | Qué cambiar allí |
| --- | --- |
| `src/cliente/directorio` | Portada pública, buscador y tarjetas de los restaurantes publicados |
| `src/cliente/carta` | Carta por QR, detalle del producto, variantes y carrito |
| `src/cliente/pedido` | Formulario y confirmación del pedido |
| `server/cliente` | Rutas públicas, validación de productos y creación de pedidos |

## Restaurante

| Área | Pantalla y estilos | Servidor |
| --- | --- | --- |
| Acceso | `src/restaurante/acceso` | `server/restaurante/acceso` |
| Catálogo y variantes | `src/restaurante/catalogo` | `server/restaurante/catalogo` |
| Fotos | `src/restaurante/catalogo/PhotoInput.jsx` | `server/restaurante/fotos` |
| Perfil y QR | `src/restaurante/perfil` | `server/restaurante/perfil` |
| CRM y estados del pedido | `src/restaurante/crm` | `server/restaurante/crm` |
| Caja y facturación | `src/restaurante/pos` | `server/restaurante/pos` |

## Compartido y arranque

- `src/compartido` contiene los controles, estilos base y cliente HTTP reutilizados entre pantallas.
- `dominio` contiene reglas de producto que usan el navegador y el servidor.
- `server/compartido` contiene las utilidades HTTP y la persistencia. `server/api.mjs` dirige cada solicitud a su módulo.
- `.vscode`, `scripts` y el archivo **Abrir Tafu.cmd** gestionan el arranque. **tafu-app.code-workspace** abre la raíz del repositorio en VS Code.
- `.tafu` guarda datos, fotos y modelo local fuera de Git. `dist` y `node_modules` se regeneran al compilar o instalar.
- [Diseño y referencia visual](DISENO.md) · [Caja y facturación](FACTURACION.md)
