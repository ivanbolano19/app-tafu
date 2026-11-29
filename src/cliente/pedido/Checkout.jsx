import './pedido.css';
import React, { useRef, useState } from 'react';
import { CircleCheck, MessageCircle, ShoppingBag, Table2 } from 'lucide-react';
import { api, money, requestId } from '../../compartido/api.js';
import { Modal, Photo, Stepper } from '../../compartido/ui.jsx';

import { etiqueta } from '../../../dominio/productos.mjs';

export default function Checkout({ restaurant, lines, total, initialTable, close, setQuantity, clear, refresh }) {
  const [mode, setMode] = useState(!initialTable && restaurant.delivery && new URLSearchParams(location.search).get('origen') !== 'qr' ? 'domicilio' : 'mesa');
  const [fields, setFields] = useState({ name: '', table: initialTable, phone: '', address: '', neighborhood: '', notes: '' });
  const [error, setError] = useState('');
  const [busy, setBusy] = useState(false);
  const [receipt, setReceipt] = useState(null);
  const pending = useRef(null);
  const bind = key => ({ value: fields[key], onChange: event => setFields(previous => ({ ...previous, [key]: event.target.value })) });
  const delivery = mode === 'domicilio';

  async function submit(event) {
    event.preventDefault();
    if (busy || !lines.length) return;
    setError('');
    setBusy(true);
    const data = { mode, ...fields, items: lines.map(({ dish, variant, quantity }) => ({ id: dish.id, variantId: variant.id, price: variant.precio, quantity })) };
    const fingerprint = JSON.stringify(data);
    if (pending.current?.fingerprint !== fingerprint) pending.current = { fingerprint, id: requestId() };
    try {
      const result = await api('/cliente/' + restaurant.slug + '/pedidos', { method: 'POST', data: { ...data, requestId: pending.current.id } });
      setReceipt(result);
      clear();
      if (result.whatsappUrl) window.location.assign(result.whatsappUrl);
    } catch (requestError) {
      setError(requestError.message);
      if (requestError.status === 409) await refresh();
    } finally {
      setBusy(false);
    }
  }

  return <Modal title="Tu pedido" onClose={() => { if (!busy) close(); }} kind="checkout-modal">
    <div className="modal-body">
      {receipt ? <div className="receipt">
        {receipt.whatsappUrl ? <MessageCircle size={53}/> : <CircleCheck size={53}/>}
        <h2>{receipt.whatsappUrl ? 'Confirma por WhatsApp' : 'Pedido recibido'}</h2>
        <p className="receipt-id">Pedido #{receipt.id}</p>
        <p>{receipt.whatsappUrl ? 'Envía el mensaje en el chat para que el restaurante pueda confirmarlo.' : `Tu pedido llegó a ${restaurant.name} para la mesa ${receipt.table}.`}</p>
        {receipt.whatsappUrl && <a className="primary full" href={receipt.whatsappUrl}>Abrir WhatsApp</a>}
        <button className="secondary full" onClick={close}>Volver a la carta</button>
      </div> : <>
        <h2>Tu pedido</h2>
        {error && <p className="error" role="alert">{error}</p>}
        {!lines.length ? <div className="empty-order"><ShoppingBag size={38}/><p>Agrega un plato para empezar.</p><button className="primary" onClick={close}>Ver la carta</button></div> : <>
          <ul className="order-lines">{lines.map(({ dish, variant, key, quantity }) => <li key={key}>
            <Photo src={dish.image}/>
            <div><strong>{etiqueta(dish.name, variant.nombre)}</strong><span className="price">{money(variant.precio * quantity)}</span></div>
            <Stepper value={quantity} min={0} onChange={value => setQuantity(key, value)} label={etiqueta(dish.name, variant.nombre)} disabled={busy}/>
          </li>)}</ul>
          <div className="order-total"><strong>{delivery ? 'Subtotal' : 'Total'}</strong><strong className="price">{money(total)}</strong></div>
          <form className="checkout-form" onSubmit={submit}>
            <fieldset disabled={busy}>
              <legend>¿Cómo quieres tu pedido?</legend>
              <div className="mode-options">
                <label><input type="radio" name="mode" checked={!delivery} onChange={() => { setMode('mesa'); setError(''); }}/><Table2 size={21}/>En mesa</label>
                {restaurant.delivery && <label><input type="radio" name="mode" checked={delivery} onChange={() => { setMode('domicilio'); setError(''); }}/><MessageCircle size={21}/>Domicilio</label>}
              </div>
              {!delivery && <label>Mesa<input required maxLength="12" placeholder="Ej. 5" {...bind('table')}/></label>}
              <label>Nombre<input required autoComplete="name" maxLength="80" {...bind('name')}/></label>
              {delivery && <>
                <label>Teléfono<input required type="tel" autoComplete="tel" maxLength="24" {...bind('phone')}/></label>
                <label>Dirección<input required autoComplete="street-address" maxLength="140" {...bind('address')}/></label>
                <label>Barrio<input required maxLength="80" {...bind('neighborhood')}/></label>
              </>}
              <label>Observaciones<textarea rows="2" maxLength="350" {...bind('notes')}/></label>
              {delivery && <p className="muted">El restaurante confirma la disponibilidad, el costo de envío y el plazo por chat.</p>}
              <button className="primary full" type="submit">
                {delivery ? <MessageCircle size={19}/> : <ShoppingBag size={19}/>}
                {busy ? 'Preparando pedido…' : delivery ? 'Continuar a WhatsApp' : 'Confirmar pedido'}
              </button>
            </fieldset>
          </form>
        </>}
      </>}
    </div>
  </Modal>;
}
