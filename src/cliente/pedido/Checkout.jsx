import './pedido.css';
import React, { useId, useRef, useState } from 'react';
import { CircleCheck, MessageCircle, ShoppingBag, Table2 } from 'lucide-react';
import { api, money, requestId } from '../../compartido/api.js';
import { Modal, Photo, Stepper } from '../../compartido/ui.jsx';
import { etiqueta } from '../../../dominio/productos.mjs';

const titles = { cart: 'Mi pedido', details: 'Datos del pedido', received: 'Confirmación', summary: 'Resumen del pedido' };

function OrderLines({ lines, setQuantity }) {
  return <ul className="order-lines">{lines.map(({ dish, variant, key, quantity }) => {
    const name = etiqueta(dish.name, variant.nombre);
    return <li key={key}>
      <Photo src={dish.image}/>
      <div><strong>{name}</strong><span className="price">{setQuantity ? money(variant.precio * quantity) : quantity + ' × ' + money(variant.precio)}</span></div>
      {setQuantity && <Stepper value={quantity} min={0} onChange={value => setQuantity(key, value)} label={name}/>}
    </li>;
  })}</ul>;
}

function Total({ label, value }) {
  return <div className="order-total"><strong>{label}</strong><strong>{money(value)}</strong></div>;
}

export default function Checkout({ restaurant, lines, total, initialTable, close, setQuantity, clear, refresh }) {
  const [step, setStep] = useState('cart');
  const [mode, setMode] = useState(!initialTable && restaurant.delivery && new URLSearchParams(location.search).get('origen') !== 'qr' ? 'domicilio' : 'mesa');
  const [fields, setFields] = useState({ name: '', table: initialTable, phone: '', address: '', neighborhood: '', notes: '' });
  const [error, setError] = useState('');
  const [busy, setBusy] = useState(false);
  const [receipt, setReceipt] = useState(null);
  const pending = useRef(null);
  const form = useId();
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
      setReceipt({ ...result, lines, total });
      setStep('received');
      clear();
    } catch (requestError) {
      setError(requestError.message);
      if (requestError.status === 409) await refresh();
    } finally {
      setBusy(false);
    }
  }

  return <Modal title={titles[step]} toolbarTitle={titles[step]} onClose={() => { if (!busy) close(); }}
    onBack={step === 'details' && !busy ? () => { setStep('cart'); setError(''); } : undefined} kind="checkout-modal customer-flow">
    <div className={'modal-body order-page step-' + step} key={step}>
      {step === 'cart' && (lines.length > 0 ? <>
        <p className="muted">{lines.reduce((sum, line) => sum + line.quantity, 0)} unidades en tu pedido</p>
        <OrderLines lines={lines} setQuantity={setQuantity}/>
      </> : <div className="empty-order"><ShoppingBag size={42}/><p>Tu pedido está vacío.</p><button className="primary" onClick={close}>Ver la carta</button></div>)}
      {step === 'details' && <>
        {error && <p className="error" role="alert">{error}</p>}
        {!lines.length && <p role="status">Los platos ya no están disponibles. Vuelve a la carta para elegir otros.</p>}
        <form className="checkout-form order-panel" id={form} onSubmit={submit}>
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
            {delivery && <p className="muted">El restaurante confirma el envío y el plazo por WhatsApp.</p>}
          </fieldset>
        </form>
        <section className="order-panel"><h2>Resumen</h2><Total label={delivery ? 'Subtotal' : 'Total'} value={total}/></section>
      </>}
      {step === 'received' && <div className="receipt">
        {receipt.whatsappUrl ? <MessageCircle size={76}/> : <CircleCheck size={76}/>}
        <h2>{receipt.whatsappUrl ? 'Confirma por WhatsApp' : 'Pedido recibido'}</h2>
        <p className="receipt-id">Pedido #{receipt.id}</p>
        <p>{receipt.whatsappUrl ? 'Envía el mensaje en el chat para que el restaurante confirme tu pedido.' : `Tu pedido llegó a ${restaurant.name} para la mesa ${receipt.table}.`}</p>
        {receipt.whatsappUrl && <button className="secondary" onClick={() => setStep('summary')}>Ver mi pedido</button>}
      </div>}
      {step === 'summary' && <>
        <h2>Pedido #{receipt.id}</h2>
        <p className="muted">{receipt.whatsappUrl ? 'Por confirmar en WhatsApp' : 'Recibido · Mesa ' + receipt.table}</p>
        <OrderLines lines={receipt.lines}/>
        <section className="order-panel"><Total label={receipt.whatsappUrl ? 'Subtotal' : 'Total'} value={receipt.total}/></section>
        {receipt.whatsappUrl && <a className="secondary full summary-wa" href={receipt.whatsappUrl} target="_blank" rel="noreferrer">Abrir WhatsApp</a>}
      </>}
    </div>
    {step === 'cart' && lines.length > 0 && <div className="customer-actions">
      <Total label={delivery ? 'Subtotal' : 'Total'} value={total}/>
      <button className="primary full" onClick={() => setStep('details')}>Continuar</button>
    </div>}
    {step === 'details' && <div className="customer-actions">
      <button className="primary full" type="submit" form={form} disabled={busy || !lines.length}>
        {delivery ? <MessageCircle size={19}/> : <ShoppingBag size={19}/>}
        {busy ? 'Enviando…' : delivery ? 'Preparar pedido a domicilio' : 'Confirmar pedido'}
      </button>
    </div>}
    {step === 'received' && <div className="customer-actions">
      {receipt.whatsappUrl ? <a className="primary full" href={receipt.whatsappUrl} target="_blank" rel="noreferrer">Abrir WhatsApp</a>
        : <button className="primary full" onClick={() => setStep('summary')}>Ver mi pedido</button>}
    </div>}
    {step === 'summary' && <div className="customer-actions"><button className="primary full" onClick={close}>Volver a la carta</button></div>}
  </Modal>;
}
