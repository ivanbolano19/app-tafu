import { randomBytes } from 'node:crypto';
import { fail, field, slug } from '../../compartido/http.mjs';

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
