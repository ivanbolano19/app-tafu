# Diseño de la carta Tafu

La carta de la pizzería usa marfil, carbón y terracota. En celular, el primer acceso general muestra una portada con la foto de una pizza o del local. Los enlaces de mesa y los QR abren la carta directamente. El buscador y las categorías filtran la misma cuadrícula, y la barra inferior mantiene disponible el carrito. El cliente puede hacer el pedido como invitado. La pizzería inicia sesión para gestionar su carta y recibir pedidos.

Desde Catálogo, la pizzería carga una foto cenital de la pizza entera. El servidor usa la detección del primer plano para conservar el sujeto principal, recortarlo y guardar un WebP transparente de 960 × 960. La vista previa permite revisar el resultado antes de guardar. En Flutter sin servidor se puede cargar un PNG ya transparente.

La foto sobresale de la tarjeta y se amplía en la ficha. Flota suavemente, gira al cambiar de tamaño o variante y se desplaza hacia el botón al agregar. El carrito, los datos del pedido, la confirmación y el resumen tienen vistas propias. El modo de movimiento reducido omite las transiciones y el desplazamiento de la foto.

En mesa, la confirmación muestra el número del pedido que recibió el restaurante. En domicilio, el cliente abre WhatsApp y envía el mensaje para que el restaurante confirme la solicitud.

El recorrido toma como referencia el MP4 de DailyFlutterUI en `docs`. La interfaz usa la identidad de Tafu y las imágenes de cada catálogo. Se implementa tanto en la vista Flutter como en la vista React que compila Vite.
