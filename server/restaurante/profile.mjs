import { randomBytes } from 'node:crypto';
import { existsSync } from 'node:fs';
import { resolve } from 'node:path';
import { uploads } from '../compartido/storage.mjs';
import { digits, fail, field, phonePattern, photoPattern, slug } from '../compartido/http.mjs';

import { productOptions } from './catalogo/productos.mjs';

function photo(value, restaurant) {
  if (!value) return '';
  const match = photoPattern.exec(value);
  if (!match || match[1] !== restaurant.id || !existsSync(resolve(uploads, match[1], match[2] + '.webp'))) {
    fail(400, 'Sube una foto desde este restaurante.');
  }
  return value;
}

export function updateProfile(restaurant, input) {
  const name = field(input.name, 80);
  const whatsapp = digits(input.whatsapp);
  const delivery = input.delivery === true;
  const published = input.published === true;
  if (!name) fail(400, 'Escribe el nombre del restaurante.');
  if ((whatsapp && !phonePattern.test(whatsapp)) || (delivery && !whatsapp)) {
    fail(400, 'Escribe un WhatsApp válido con indicativo internacional para habilitar domicilio.');
  }
  if (published && !restaurant.dishes.some(d => d.available)) fail(400, 'Agrega al menos un plato visible para publicar la carta.');
  return {
    ...restaurant, name, whatsapp, delivery, published,
    location: field(input.location, 100), description: field(input.description, 220), image: photo(input.image, restaurant)
  };
}

export function editCategory(restaurant, id, input) {
  const previous = restaurant.categories.find(item => item.id === id);
  const name = field(input.name, 45);
  if (id && !previous) fail(404, 'Categoría no encontrada.');
  if (!slug(name)) fail(400, 'Escribe el nombre de la categoría.');
  if (restaurant.categories.some(c => c.id !== id && slug(c.name) === slug(name))) fail(409, 'Ya existe una categoría con ese nombre.');
  if (!id && restaurant.categories.length >= 40) fail(409, 'Ya agregaste el máximo de categorías.');
  const category = { id: id || randomBytes(7).toString('hex'), name };
  const categories = id ? restaurant.categories.map(c => c.id === id ? category : c) : [...restaurant.categories, category];
  return { ...restaurant, categories };
}

export function moveCategory(restaurant, id, direction) {
  const categories = [...restaurant.categories];
  const index = categories.findIndex(c => c.id === id);
  const target = index + (direction === 'up' ? -1 : 1);
  if (index < 0 || !['up', 'down'].includes(direction) || target < 0 || target >= categories.length) fail(400, 'No se pudo mover esa categoría.');
  [categories[index], categories[target]] = [categories[target], categories[index]];
  return { ...restaurant, categories };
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
