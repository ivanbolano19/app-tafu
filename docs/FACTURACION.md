# POS y documentos electrónicos

## Caja y comprobante interno

En **Perfil y QR → Facturación y caja**, configura los datos del emisor con el RUT y el formato de la tirilla. Puedes indicar la sede, el cajero habitual, el ancho de papel de 58 u 80 mm, el prefijo interno, el inicio de numeración y el mensaje al pie. La vista previa usa productos de muestra y se actualiza al editar. Los recibos guardan los datos del emisor y de los productos que existían al momento del cobro.

En **Punto de venta → Caja y ventas**, abre un turno con el responsable y el efectivo que ya hay en el cajón. Carga un pedido confirmado o agrega productos para vender en mostrador. Al cobrar en efectivo puedes registrar cuánto entregó el cliente y ver el cambio. El POS abre el comprobante para imprimirlo o gestionar el documento electrónico.

Para cerrar, cuenta todo el efectivo del cajón, incluida la base. El efectivo esperado es la base más las ventas en efectivo. Los pagos por tarjeta y transferencia aparecen separados. El sistema muestra faltantes o sobrantes antes de confirmar y guarda el cierre en el historial.

El comprobante de caja tiene un consecutivo por restaurante y prefijo. Un reintento de cobro con la misma clave devuelve la venta existente. El CRM conserva número de pedido, comprobante, SKU, variante, cantidad y precio al momento de la venta. Para productos con un impuesto incluido en el precio, el POS separa la base y el valor a partir de la tarifa configurada en el catálogo. Los valores y la numeración de estos comprobantes son de uso interno.

## Factura electrónica y POS electrónico

**Comprobantes** permite vincular un documento ya emitido con su número oficial y CUFE o CUDE. Esa vinculación queda marcada como registro del restaurante. La vista imprimible en Tafu es el comprobante interno de caja. El emisor o proveedor debe entregar el documento electrónico y su representación oficial.

La DIAN exige habilitación para factura electrónica de venta y para los documentos equivalentes electrónicos que se utilicen. La solución de emisión gestiona la numeración autorizada, los códigos fiscales y el QR. [Resolución 227 de 2025 de la DIAN](https://normograma.dian.gov.co/dian/compilacion/docs/resolucion_dian_0227_2025.htm) · [Requisitos del facturador electrónico](https://micrositios.dian.gov.co/sistema-de-facturacion-electronica/requerimientos-para-ser-facturador-electronico/)

El formato interno de Tafu tomó como referencia la distribución del emisor, las líneas, los totales y el pago en varias tirillas. [Modelos térmicos de The Factory HKA](https://felcowiki.thefactoryhka.com.co/index.php/Modelos_de_referencia_de_representaciones_gr%C3%A1ficas_de_factura_electr%C3%B3nica_(impresi%C3%B3n_tirilla_POS_y_tama%C3%B1o_carta)) · [Ejemplo visual de Alegra](https://ayuda.alegra.com/col/conoce-como-imprimir-tus-facturas) · [Ejemplo de Siigo](https://siigopyme2.portaldeclientes.siigo.com/facturacion-electronica-desde-el-pos/)

## Conectar una solución de emisión

Un servicio adaptador conecta Tafu con el proveedor habilitado que el negocio elija. Configura `TAFU_DIAN_BRIDGE_URL` y `TAFU_DIAN_BRIDGE_TOKEN` en el servidor. La URL debe usar HTTPS. En producción, configura `TAFU_DIAN_ISSUERS` como una lista `idRestaurante=NIT` separada por comas, con emisores aprobados por el operador. Mantén el token fuera del repo. Tafu activa **Solicitar emisión al proveedor** al detectar ambas variables.

Tafu envía un POST JSON con autorización Bearer y encabezado `Idempotency-Key`. El cuerpo contiene `reference`, `type`, `restaurantId`, `issuer`, `buyer`, `items`, `issuedAt`, `orderId`, `payment`, `base`, `taxes` y `total`. El campo `type` admite `factura_electronica` o `pos_electronico`. Los importes se expresan en COP y las tarifas de impuestos en puntos básicos. La referencia se conserva al reintentar.

El adaptador debe identificar al emisor autorizado, traducir al formato del proveedor, gestionar la numeración fiscal, enviar a validación y entregar el documento oficial según el flujo de ese proveedor. Debe responder de forma idempotente a una misma referencia, incluso si cambia el estado entre llamadas. Respuestas JSON válidas:

- `{"status":"pendiente"}` mientras se procesa.
- `{"status":"rechazado","message":"Motivo informado por el proveedor"}` cuando el proveedor rechaza.
- `{"status":"validado","number":"CONSECUTIVO-OFICIAL","code":"CUFE o CUDE hexadecimal de 96 caracteres"}` después de la validación.

En una respuesta `validado`, `representationUrl` es opcional. Si el proveedor devuelve un enlace HTTPS accesible al PDF o a la representación gráfica oficial, el panel muestra **Abrir documento oficial**. Para ventas con comprador identificado, `buyer.idType` lleva el tipo elegido cuando está disponible. Para ventas sin identificación, el adaptador debe aplicar el tratamiento de consumidor final que corresponda al documento solicitado.

El proyecto incluye el cliente de este contrato. La emisión a través de un proveedor requiere configurar el adaptador y probar la habilitación del emisor.

## Emitir desde Tafu con conexión directa a la DIAN

Tafu puede implementar un motor fiscal propio y conectarlo directamente a la DIAN, sin integrar otro POS. Para ofrecerlo a varias pizzerías, hay que confirmar el modo de operación que corresponde a cada emisor y al servicio que se les presta. La DIAN distingue entre desarrollo propio o adquirido y prestación de servicios como proveedor tecnológico. La DIAN asocia el ID de software al NIT del facturador. [Concepto 13246 de 2025](https://normograma.dian.gov.co/dian/compilacion/docs/oficio_dian_13246_2025.htm) · [Oficio 15968 de 2025](https://normograma.dian.gov.co/dian/compilacion/docs/oficio_dian_15968_2025.htm)

1. **Preparar un emisor piloto.** Identificar la pizzería y sus sedes, actualizar el RUT, confirmar con su contador las responsabilidades, impuestos y documentos que debe emitir. La persona autorizada registra el modo de operación y obtiene el ID, PIN y datos del set de pruebas. Se requiere un certificado válido para la firma. El PIN y la clave privada se guardan en el gestor de secretos del servidor. [Habilitación de factura electrónica](https://micrositios.dian.gov.co/sistema-de-facturacion-electronica/proceso-de-registro-y-habilitacion-como-facturador-electronico/) · [Habilitación del POS electrónico](https://www.dian.gov.co/impuestos/factura-electronica/Documents/Paso-a-paso-registro-y-seleccion-modo-de-operacion.pdf)
2. **Construir el motor fiscal.** Generar y validar XML según los anexos de factura y documento equivalente. Firmar y transmitir, calcular CUFE o CUDE, asignar el consecutivo fiscal de la resolución autorizada y vincularlo a una venta en forma idempotente. Guardar la respuesta de validación y emitir notas de crédito, débito o ajuste según corresponda. [Marco del Documento Equivalente Electrónico](https://micrositios.dian.gov.co/sistema-de-facturacion-electronica/marco-normativo-y-documentacion-tecnica-del-doc-equivalente-electronico/) · [Anexo técnico del documento equivalente](https://www.dian.gov.co/impuestos/factura-electronica/Documents/Anexo-Tecnico-Documento-Equivalente-Electronico-V1-0-final.pdf)
3. **Operar y entregar.** Gestionar reintentos, rechazos y contingencias con trazabilidad por NIT y resolución. Conservar el XML y la respuesta de validación, entregar el documento al comprador y producir una representación gráfica con el QR y los campos fiscales del documento. Superar los sets de pruebas correspondientes antes de activar emisión en producción. [Resolución 227 de 2025 de la DIAN](https://normograma.dian.gov.co/dian/compilacion/docs/resolucion_dian_0227_2025.htm)

El POS de Tafu ya registra el cobro, el turno y el comprobante interno. El motor de emisión directa y la habilitación del emisor son trabajo pendiente. Si se quiere cobrar en línea con tarjeta, la integración de ese pago es un proyecto distinto del envío de documentos fiscales.
