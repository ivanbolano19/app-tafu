export function opciones(producto) {
  if (producto.variantes?.length) return producto.variantes;
  return [{ id: '', nombre: '', sku: producto.sku || producto.id.toUpperCase(), precio: producto.price }];
}

export const clave = (producto, variante = '') => variante ? producto + ':' + variante : producto;

export function etiqueta(nombre, variante) {
  return variante ? nombre + ' · ' + variante : nombre;
}

export function precioDesde(producto) {
  return Math.min(...opciones(producto).map(opcion => opcion.precio));
}
