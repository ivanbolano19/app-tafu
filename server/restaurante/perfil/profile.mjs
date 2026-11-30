import { digits, fail, field, phonePattern } from '../../compartido/http.mjs';
import { photo } from '../fotos/archivos.mjs';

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
    location: field(input.location, 100), city: field(input.city ?? restaurant.city, 90),
    hours: field(input.hours ?? restaurant.hours, 220), description: field(input.description, 220), image: photo(input.image, restaurant)
  };
}
