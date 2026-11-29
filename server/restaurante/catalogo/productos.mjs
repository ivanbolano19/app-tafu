import { randomBytes } from 'node:crypto';
import { fail, field, slug } from '../../compartido/http.mjs';

import { photo } from '../fotos/archivos.mjs';

const taxTypes = ['ninguno', 'IVA', 'INC'];
const priceOk = value => Number.isInteger(value) && value > 0 && value <= 10000000;
const fallbackSku = id => id.toUpperCase();

function sku(value, fallback) {
  const code = field(value, 32).toUpperCase() || fallback;
  if (!/^[A-Z0-9][A-Z0-9._-]{0,31}$/.test(code)) fail(400, 'El SKU admite letras, números, puntos, guiones y guiones bajos.');
  return code;
}

function productOptions(restaurant, productId, input, previous) {
  const code = sku(input.sku ?? previous?.sku, fallbackSku(productId));
  const raw = input.variantes ?? previous?.variantes ?? [];
  if (!Array.isArray(raw) || raw.length > 16) fail(400, 'Agrega hasta 16 variantes por producto.');
  const known = new Set(previous?.variantes?.map(item => item.id) ?? []);
  const usedIds = new Set();
  const variants = raw.map(item => {
    const id = item?.id || randomBytes(6).toString('hex');
    if ((item?.id && !known.has(id)) || usedIds.has(id)) fail(400, 'Revisa las variantes del producto.');
    usedIds.add(id);
    const nombre = field(item?.nombre, 45);
    if (!slug(nombre) || !priceOk(item?.precio)) fail(400, 'Cada variante necesita nombre y precio en pesos.');
    return { id, nombre, sku: sku(item.sku, fallbackSku(id)), precio: item.precio };
  });
  if (new Set(variants.map(item => slug(item.nombre))).size !== variants.length) fail(400, 'Cada variante debe tener un nombre distinto.');
  const otherCodes = restaurant.dishes.filter(item => item.id !== productId).flatMap(item =>
    [item.sku || fallbackSku(item.id), ...(item.variantes ?? []).map(variant => variant.sku)]);
  const codes = [code, ...variants.map(variant => variant.sku)];
  if (new Set(codes).size !== codes.length || codes.some(value => otherCodes.includes(value))) fail(409, 'Cada producto y variante necesita un SKU distinto en tu restaurante.');
  const taxType = input.taxType ?? previous?.taxType ?? 'ninguno';
  const taxRate = input.taxRate ?? previous?.taxRate ?? 0;
  if (!taxTypes.includes(taxType) || !Number.isInteger(taxRate) || (taxType === 'ninguno' ? taxRate !== 0 : taxRate < 0 || taxRate > 10000)) {
    fail(400, 'Revisa el impuesto incluido en el precio.');
  }
  const price = variants.length ? Math.min(...variants.map(variant => variant.precio)) : input.price;
  if (!priceOk(price)) fail(400, 'Ingresa un precio válido en pesos.');
  return { sku: code, variantes: variants, taxType, taxRate, price };
}

export function editDish(restaurant, id, input) {
  const previous = restaurant.dishes.find(item => item.id === id);
  if (id && !previous) fail(404, 'Plato no encontrado.');
  if (!id && restaurant.dishes.length >= 300) fail(409, 'Ya agregaste el máximo de platos.');
  const productId = id || randomBytes(8).toString('hex');
  const dish = {
    id: productId, name: field(input.name, 75), description: field(input.description, 350),
    category: input.category, ...productOptions(restaurant, productId, input, previous), image: photo(input.image, restaurant),
    available: input.available === true
  };
  if (!dish.name || !restaurant.categories.some(c => c.id === dish.category)) {
    fail(400, 'Completa el nombre, la categoría y un precio en pesos.');
  }
  const dishes = id ? restaurant.dishes.map(item => item.id === id ? dish : item) : [...restaurant.dishes, dish];
  return { ...restaurant, dishes };
}
