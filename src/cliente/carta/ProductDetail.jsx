import React, { useRef, useState } from 'react';
import { Pizza, ShoppingBag } from 'lucide-react';
import { clave, opciones } from '../../../dominio/productos.mjs';
import { money } from '../../compartido/api.js';
import { Modal, Photo, Stepper } from '../../compartido/ui.jsx';

export default function ProductDetail({ dish, cart, add, close }) {
  const [quantity, setQuantity] = useState(1);
  const [selected, setSelected] = useState(0);
  const [flying, setFlying] = useState(false);
  const picture = useRef(null);
  const variants = opciones(dish);
  const variant = variants[selected];
  const key = clave(dish.id, variant.id);
  const remaining = 20 - (cart[key] || 0);

  async function addProduct(event) {
    if (flying || remaining <= 0) return;
    const image = picture.current;
    if (dish.image && image && !window.matchMedia('(prefers-reduced-motion: reduce)').matches) {
      const origin = image.getBoundingClientRect();
      const destination = event.currentTarget.getBoundingClientRect();
      const moveX = destination.x + (destination.width - origin.width) / 2;
      const moveY = destination.y + (destination.height - origin.height) / 2;
      setFlying(true);
      const flight = image.cloneNode(true);
      flight.className = 'flying-product';
      flight.style.cssText = `left:${origin.x}px;top:${origin.y}px;width:${origin.width}px;height:${origin.height}px;`;
      image.closest('dialog').append(flight);
      try {
        await flight.animate([
          { transform: 'translate(0, 0) scale(1)', opacity: 1 },
          { transform: `translate(${moveX - origin.x}px, ${moveY - origin.y}px) rotate(26deg) scale(.13)`, opacity: .8 }
        ], { duration: 520, easing: 'cubic-bezier(.59,.04,.26,1)', fill: 'forwards' }).finished;
      } catch { /* An interrupted transition still adds the product. */ }
      finally { flight.remove(); }
    }
    add(key, quantity);
  }

  return <Modal title={dish.name} toolbarTitle="Detalle" onClose={() => { if (!flying) close(); }} kind="dish-modal customer-flow">
    <div className="modal-body product-body" aria-busy={flying}>
      <h2>{dish.name}</h2>
      <p className="price" key={variant.id}>{money(variant.precio)}</p>
      <div className="product-stage">
        <div ref={picture} className={'product-picture' + (flying ? ' in-flight' : '')} style={{ '--product-turn': Math.min(selected * 5, 20) + 'deg', '--product-scale': 1 + Math.min(selected * .04, .12) }}>
          <Photo src={dish.image} alt={dish.name} placeholder={Pizza}/>
        </div>
      </div>
      {dish.variantes?.length > 0 && <fieldset className="product-variants" disabled={flying}>
        <legend>Elige el tamaño o la variante</legend>
        <div className="filters">{variants.map((option, index) => <button className={selected === index ? 'selected' : ''} key={option.id}
          aria-pressed={selected === index} onClick={() => { setSelected(index); setQuantity(1); }}>{option.nombre}</button>)}</div>
      </fieldset>}
      {dish.description && <p className="dish-description">{dish.description}</p>}
      {remaining <= 0 && <p className="dish-description">Ya agregaste el máximo de esta opción.</p>}
    </div>
    <div className="customer-actions product-actions">
      {remaining > 0 && <Stepper value={quantity} min={1} max={remaining} onChange={setQuantity} label={dish.name} disabled={flying}/>}
      <button className="primary" disabled={remaining <= 0 || flying} onClick={addProduct}><ShoppingBag size={18}/> Agregar al pedido</button>
    </div>
  </Modal>;
}
