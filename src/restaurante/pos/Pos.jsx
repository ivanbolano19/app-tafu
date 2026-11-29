import React, { useEffect, useRef, useState } from 'react';
import { Banknote, FileText, Printer, Settings2 } from 'lucide-react';
import { clave, etiqueta, opciones } from '../../../dominio/productos.mjs';
import { api, money, requestId } from '../../compartido/api.js';
import Billing from './Billing.jsx';
import { Receipt, clock, fiscalLabels, fiscalStatus, paymentLabels } from './Receipt.jsx';
import './pos.css';

function Cash({ active, busy, send }) {
  return <section className="admin-card pos-stack">
    <h2>Turno de caja</h2>
    {active ? <>
      <p>{active.cashier} · {clock.format(new Date(active.openedAt))}</p>
      <dl className="pos-totals">
        <dt>Base de apertura</dt><dd>{money(active.opening)}</dd>
        {Object.entries(active.payments).map(([key, value]) => <React.Fragment key={key}><dt>{paymentLabels[key]}</dt><dd>{money(value)}</dd></React.Fragment>)}
        <dt>Efectivo esperado</dt><dd><strong>{money(active.expected)}</strong></dd>
      </dl>
      <form className="pos-stack" key={active.id} onSubmit={event => {
        event.preventDefault();
        send('/pos/caja/' + active.id, 'PATCH', { counted: Number(new FormData(event.currentTarget).get('counted')) });
      }}>
        <label>Efectivo contado al cierre<input name="counted" type="number" min="0" max="1000000000" step="1" required/></label>
        <button className="secondary" disabled={busy}>Cerrar turno</button>
      </form>
    </> : <form className="pos-stack" onSubmit={event => {
      event.preventDefault();
      const form = new FormData(event.currentTarget);
      send('/pos/caja', 'POST', { cashier: form.get('cashier'), opening: Number(form.get('opening')) });
    }}>
      <label>Responsable<input name="cashier" maxLength="60" required/></label>
      <label>Base en efectivo<input name="opening" type="number" min="0" max="1000000000" step="1" required defaultValue="0"/></label>
      <button className="primary" disabled={busy}>Abrir caja</button>
    </form>}
  </section>;
}

function Sale({ orders, restaurant, active, busy, send, show }) {
  const [orderId, setOrder] = useState('');
  const [itemKey, setItemKey] = useState('');
  const [cart, setCart] = useState({});
  const [payment, setPayment] = useState('efectivo');
  const pending = useRef(null);
  const eligible = orders.filter(order => !order.receiptNumber && !['pendiente', 'cancelado'].includes(order.status));
  const order = eligible.find(entry => entry.id === orderId);
  const options = restaurant.dishes.filter(dish => dish.available).flatMap(dish =>
    opciones(dish).map(variant => ({ key: clave(dish.id, variant.id), id: dish.id,
      variantId: variant.id, label: etiqueta(dish.name, variant.nombre), sku: variant.sku, price: variant.precio })));
  const items = options.filter(item => cart[item.key]).map(item => ({ ...item, quantity: cart[item.key] }));
  const amount = order?.total ?? items.reduce((sum, line) => sum + line.price * line.quantity, 0);

  return <section className="admin-card pos-stack">
    <h2>Registrar venta</h2>
    {!active ? <p className="muted">Abre un turno de caja para cobrar.</p> : <form className="pos-stack" onSubmit={async event => {
      event.preventDefault();
      const form = new FormData(event.currentTarget);
      const draft = { shiftId: active.id, orderId, payment, items,
        buyerName: form.get('buyerName'), buyerId: form.get('buyerId'), buyerEmail: form.get('buyerEmail') };
      const signature = JSON.stringify(draft);
      if (pending.current?.signature !== signature) pending.current = { signature, id: requestId() };
      const result = await send('/pos/ventas', 'POST', { ...draft, requestId: pending.current.id });
      if (result) { setCart({}); setOrder(''); pending.current = null; show(result.id); }
    }}>
      <label>Origen de la venta<select value={orderId} onChange={event => setOrder(event.target.value)}>
        <option value="">Venta de mostrador</option>
        {eligible.map(entry => <option key={entry.id} value={entry.id}>Pedido #{entry.id} · {entry.name} · {money(entry.total)}</option>)}
      </select></label>
      {!orderId && <>
        <div className="pos-add">
          <label>Producto o variante<select value={itemKey} onChange={event => setItemKey(event.target.value)}>
            <option value="">Selecciona un producto</option>
            {options.map(item => <option key={item.key} value={item.key}>{item.label} · {item.sku} · {money(item.price)}</option>)}
          </select></label>
          <button className="secondary" type="button" disabled={!itemKey || (cart[itemKey] || 0) >= 20}
            onClick={() => setCart(previous => ({ ...previous, [itemKey]: (previous[itemKey] || 0) + 1 }))}>Agregar</button>
        </div>
        <ul className="pos-lines">{items.map(item => <li key={item.key}><span>{item.quantity} × {item.label}</span>
          <button type="button" className="secondary" onClick={() => setCart(previous => ({ ...previous, [item.key]: previous[item.key] - 1 }))} aria-label={'Quitar una unidad de ' + item.label}>Quitar</button></li>)}</ul>
      </>}
      <label>Medio de pago<select value={payment} onChange={event => setPayment(event.target.value)}>{Object.entries(paymentLabels).map(([key, label]) => <option key={key} value={key}>{label}</option>)}</select></label>
      <div className="pos-form-grid" key={orderId}>
        <label>Nombre del comprador<input name="buyerName" defaultValue={order?.name} maxLength="100"/></label>
        <label>Documento del comprador<input name="buyerId" maxLength="24"/></label>
        <label>Correo del comprador<input name="buyerEmail" type="email" maxLength="160"/></label>
      </div>
      <p><strong>Total {money(amount)}</strong></p>
      <button className="primary" disabled={busy || !amount}>Cobrar y generar comprobante</button>
    </form>}
  </section>;
}

function Electronic({ receipt, bridgeReady, busy, send }) {
  const [type, setType] = useState(receipt.fiscal?.type || 'factura_electronica');
  if (receipt.fiscal?.number) return <p>{fiscalLabels[receipt.fiscal.type]} · {receipt.fiscal.number} · {fiscalStatus[receipt.fiscal.status]}</p>;
  return <form className="pos-stack" onSubmit={event => {
    event.preventDefault();
    const values = new FormData(event.currentTarget, event.nativeEvent.submitter);
    send('/pos/ventas/' + receipt.id + '/electronico', 'POST', { type, action: values.get('action'), number: values.get('number'), code: values.get('code') });
  }}>
    <h3>Documento electrónico</h3>
    <label>Tipo<select value={type} disabled={receipt.fiscal?.status === 'pendiente'} onChange={event => setType(event.target.value)}>
      {Object.entries(fiscalLabels).map(([key, name]) => <option key={key} value={key}>{name}</option>)}
    </select></label>
    {receipt.fiscal && <p role="status">{fiscalStatus[receipt.fiscal.status]}{receipt.fiscal.message && ' · ' + receipt.fiscal.message}</p>}
    {bridgeReady ? <button className="primary" name="action" value="enviar" formNoValidate disabled={busy}>
      {receipt.fiscal?.status === 'pendiente' ? 'Consultar o reintentar' : 'Solicitar emisión al proveedor'}
    </button> : <p className="muted">La emisión desde Tafu requiere un proveedor habilitado y conectado.</p>}
    <label>Número emitido externamente<input name="number" maxLength="45" required/></label>
    <label>{type === 'pos_electronico' ? 'CUDE' : 'CUFE'}<input name="code" maxLength="96" pattern="[0-9a-fA-F]{96}" required/></label>
    <button className="secondary" name="action" value="registrar" disabled={busy}>Vincular documento ya emitido</button>
  </form>;
}

export default function Pos({ restaurant, orders, busy, mutate }) {
  const [tab, setTab] = useState('caja');
  const [pos, setPos] = useState(null);
  const [error, setError] = useState('');
  const [selected, select] = useState('');
  const receipt = pos?.receipts.find(item => item.id === selected);
  const load = async signal => {
    try { setPos(await api('/restaurante/pos', { signal })); setError(''); }
    catch (problem) { if (problem.name !== 'AbortError') setError(problem.message); }
  };

  useEffect(() => {
    const controller = new AbortController();
    load(controller.signal);
    return () => controller.abort();
  }, []);

  async function send(path, method, payload) {
    const result = await mutate(path, method, payload);
    await load();
    return result;
  }
  return <>
    <div className="filters pos-nav" aria-label="Funciones POS">
      {[['caja', 'Caja y ventas', Banknote], ['recibos', 'Comprobantes', FileText], ['plantilla', 'Plantilla POS', Settings2]].map(([id, name, Icon]) =>
        <button className={tab === id ? 'selected' : ''} aria-pressed={tab === id} onClick={() => setTab(id)} key={id}><Icon size={17}/>{name}</button>)}
    </div>
    {error && <p className="error" role="alert">{error}</p>}
    {!pos && !error && <p role="status">Abriendo el POS…</p>}
    {pos && tab === 'caja' && <>
      <div className="editor-layout pos-workspace">
        <Sale orders={orders} restaurant={restaurant} active={pos.active} busy={busy} send={send} show={id => { select(id); setTab('recibos'); }}/>
        <Cash active={pos.active} busy={busy} send={send}/>
      </div>
      {pos.shifts.some(shift => shift.closedAt) && <section className="admin-card pos-stack">
        <h2>Cierres de caja</h2><ul className="pos-lines">{pos.shifts.filter(shift => shift.closedAt).map(shift =>
          <li key={shift.id}><span>{clock.format(new Date(shift.closedAt))} · {shift.cashier}</span><span>Contado {money(shift.counted)} · Diferencia {money(shift.difference)}</span></li>)}</ul>
      </section>}
    </>}
    {pos && tab === 'recibos' && <div className="editor-layout">
      <section className="admin-card pos-stack"><h2>Comprobantes de venta</h2>
        {pos.receipts.length ? <ul className="pos-lines">{pos.receipts.map(item => <li key={item.id}>
          <span><strong>{item.number}</strong><small className="sku-line">Pedido #{item.orderId} · {money(item.total)}</small></span>
          <button className="secondary" type="button" onClick={() => select(item.id)}>Ver {item.number}</button>
        </li>)}</ul> : <p className="muted">Las ventas de caja aparecerán aquí.</p>}
      </section>
      {receipt && <section className="admin-card pos-stack">
        <Receipt receipt={receipt} printable/>
        <button className="primary" type="button" onClick={() => window.print()}><Printer size={17}/> Imprimir comprobante</button>
        <Electronic key={receipt.id} receipt={receipt} bridgeReady={pos.bridgeReady} busy={busy} send={send}/>
      </section>}
    </div>}
    {tab === 'plantilla' && <Billing restaurant={restaurant} busy={busy} mutate={mutate}/>}
  </>;
}
