# POS y documentos electrónicos

## Caja y comprobante interno

El negocio configura razón social, NIT, dirección, contacto, prefijo, inicio de numeración, ancho de papel y pie del ticket. La vista previa se actualiza al editar. Desde Caja y ventas se abre un turno con responsable y base. Se puede cobrar un pedido confirmado o registrar una venta de mostrador. El cierre compara el efectivo contado con la base más las ventas en efectivo y muestra tarjeta y transferencia por separado.

El comprobante de caja tiene un consecutivo por restaurante y prefijo. Un reintento de cobro con la misma clave devuelve la venta existente. El CRM conserva número de pedido, comprobante, SKU, variante, cantidad y precio al momento de la venta. Para productos con un impuesto incluido en el precio, el POS separa la base y el valor a partir de la tarifa configurada en el catálogo. Los valores y la numeración de estos comprobantes son de uso interno.

## Factura electrónica y POS electrónico

**Comprobantes** permite vincular un documento ya emitido con su número oficial y CUFE o CUDE. Esa vinculación queda marcada como registro del restaurante. La vista imprimible en Tafu es el comprobante interno de caja. El emisor o proveedor debe entregar el documento electrónico y su representación oficial.

La DIAN exige habilitación para factura electrónica de venta y para los documentos equivalentes electrónicos que se utilicen. El entorno de habilitación y la numeración autorizada corresponden a la solución de emisión. [Requisitos del facturador electrónico](https://micrositios.dian.gov.co/sistema-de-facturacion-electronica/requerimientos-para-ser-facturador-electronico/) · [Marco del Documento Equivalente Electrónico](https://micrositios.dian.gov.co/sistema-de-facturacion-electronica/marco-normativo-y-documentacion-tecnica-del-doc-equivalente-electronico/)

## Conectar una solución de emisión

Un servicio adaptador conecta Tafu con el proveedor habilitado que el negocio elija. Configura `TAFU_DIAN_BRIDGE_URL` y `TAFU_DIAN_BRIDGE_TOKEN` en el servidor. La URL debe usar HTTPS. En producción, configura `TAFU_DIAN_ISSUERS` como una lista `idRestaurante=NIT` separada por comas, con emisores aprobados por el operador. Mantén el token fuera del repo. Tafu activa **Solicitar emisión al proveedor** al detectar ambas variables.

Tafu envía un POST JSON con autorización Bearer y encabezado `Idempotency-Key`. El cuerpo contiene `reference`, `type`, `restaurantId`, `issuer`, `buyer`, `items`, `issuedAt`, `orderId`, `payment`, `base`, `taxes` y `total`. El campo `type` admite `factura_electronica` o `pos_electronico`. Los importes se expresan en COP y las tarifas de impuestos en puntos básicos. La referencia se conserva al reintentar.

El adaptador debe identificar al emisor autorizado, traducir al formato del proveedor, gestionar la numeración fiscal, enviar a validación y entregar el documento oficial según el flujo de ese proveedor. Debe responder de forma idempotente a una misma referencia, incluso si cambia el estado entre llamadas. Respuestas JSON válidas:

- `{"status":"pendiente"}` mientras se procesa.
- `{"status":"rechazado","message":"Motivo informado por el proveedor"}` cuando el proveedor rechaza.
- `{"status":"validado","number":"CONSECUTIVO-OFICIAL","code":"CUFE o CUDE hexadecimal de 96 caracteres"}` después de la validación.

El workspace incluye el cliente de este contrato. Falta seleccionar el proveedor, configurar sus credenciales y probar la habilitación real para emisión electrónica.
