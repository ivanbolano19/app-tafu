import React, { useState } from 'react';
import { ShoppingBag } from 'lucide-react';
import { clave, opciones } from '../../../dominio/productos.mjs';
import { money } from '../../compartido/api.js';
import { Modal, Photo, Stepper } from '../../compartido/ui.jsx';

export default function ProductDetail({ dish, cart, add, close }) {
  const [quantity, setQuantity] = useState(1);
  const variants = opciones(dish);
  const [selected, setSelected] = useState(variants[0].id);
  const variant = variants.find(option => option.id === selected);
  const key = clave(dish.id, variant.id);
  const remaining = 20 - (cart[key] || 0);
  return <Modal title={dish.name} onClose={close} kind="dish-modal">
    <div className={dish.image ? "product-stage" : "product-stage product-no-photo"}><Photo className="product-floating" src={dish.image} alt={dish.name}/></div>
    <div className="modal-body">
      <h2>{dish.name}</h2>
      <p className="price">{money(variant.precio)}</p>
      {dish.variantes?.length > 0 && <fieldset className="product-variants">
        <legend>Elige una variante</legend>
        <div className="filters">{variants.map(option => <button className={selected === option.id ? 'selected' : ''} key={option.id}
          aria-pressed={selected === option.id} onClick={() => { setSelected(option.id); setQuantity(1); }}>{option.nombre}</button>)}</div>
      </fieldset>}
      {dish.description && <p className="dish-description">{dish.description}</p>}
      {remaining > 0 ? <>
        <p className="control-title">Cantidad</p>
        <Stepper value={quantity} min={1} max={remaining} onChange={setQuantity} label={dish.name}/>
      </> : <p>Ya agregaste el máximo de este plato.</p>}
      <button className="primary full detail-add" disabled={remaining <= 0} onClick={() => add(key, quantity)}><ShoppingBag size={19}/> Agregar al pedido <span>{money(variant.precio * quantity)}</span></button>
    </div>
  </Modal>;
}
