import { clave, opciones } from '../../dominio/productos.mjs';
import { fail } from '../compartido/http.mjs';

export function lineas(restaurant, input) {
  if (!Array.isArray(input) || !input.length || input.length > 60) fail(400, 'Revisa los productos del pedido.');
  const seen = new Set();
  return input.map(item => {
    const dish = restaurant.dishes.find(entry => entry.id === item?.id && entry.available);
    const variant = dish && opciones(dish).find(option => option.id === (item.variantId || ''));
    if (!variant || variant.precio !== item.price) fail(409, 'La carta cambió. Revisa el producto, la variante y el precio.');
    const key = clave(dish.id, variant.id);
    if (seen.has(key) || !Number.isInteger(item.quantity) || item.quantity < 1 || item.quantity > 20) fail(400, 'Revisa las cantidades de cada variante.');
    seen.add(key);
    return {
      id: dish.id, name: dish.name, sku: variant.sku, productSku: dish.sku || dish.id.toUpperCase(),
      variantId: variant.id, variantName: variant.nombre, price: variant.precio, quantity: item.quantity,
      taxType: dish.taxType || 'ninguno', taxRate: dish.taxRate || 0
    };
  });
}

export const total = items => items.reduce((sum, item) => sum + item.price * item.quantity, 0);
