import { fail, json } from '../../compartido/http.mjs';
import { editCategory, moveCategory } from './categorias.mjs';
import { editDish } from './productos.mjs';

const editPath = /^\/api\/restaurante\/(categorias|productos)(?:\/([a-f0-9]+)(\/mover)?)?$/;

export async function catalogRoutes(persist, restaurant, input, method, path, res) {
  const edit = editPath.exec(path);
  if (!edit) fail(404, 'Ruta no encontrada.');
  const [, resource, id, action] = edit;
  if (action && method === 'PATCH' && resource === 'categorias') {
    return json(res, 200, await persist(moveCategory(restaurant, id, input.direction)));
  }
  if (!action && ((!id && method === 'POST') || (id && method === 'PUT'))) {
    const save = resource === 'categorias' ? editCategory : editDish;
    return json(res, 200, await persist(save(restaurant, id, input)));
  }
  fail(404, 'Ruta no encontrada.');
}
