import React, { useEffect, useRef, useState } from 'react';
import { ArrowUpRight, Banknote, CircleCheck, FileText, LockKeyhole, Plus, Printer, Settings2 } from 'lucide-react';
import { clave, etiqueta, opciones } from '../../../dominio/productos.mjs';
import { buyerIdLabels, paymentLabels, requiredIssuerFields } from '../../../dominio/pos.mjs';
import { api, money, requestId } from '../../compartido/api.js';
import { Modal, Stepper } from '../../compartido/ui.jsx';
import Billing from './Billing.jsx';
import { Receipt, clock, fiscalLabels, fiscalStatus } from './Receipt.jsx';
import './pos.css';

const when = value => clock.format(new Date(value));
const differenceLabel = value => value === 0 ? 'Caja cuadrada' : (value < 0 ? 'Faltante ' : 'Sobrante ') + money(Math.abs(value));

function CloseShift({ active, busy, mutationError, send, cancel }) {
  const [counted, setCounted] = useState('');
  const difference = counted === '' ? null : Number(counted) - active.expected;
  return <Modal title="Cerrar turno de caja" onClose={cancel} kind="close-shift">
    <form className="modal-body pos-stack" onSubmit={async event => {
      event.preventDefault();
      if (await send('/pos/caja/' + active.id, 'PATCH', { counted: Number(counted) })) cancel();
    }}>
      <h2>Cerrar turno de caja</h2>
      {mutationError && <p className="error" role="alert">{mutationError}</p>}
      <p className="muted">Cuenta todo el efectivo del cajón, incluida la base. Al confirmar, tendrás que abrir un nuevo turno para seguir cobrando.</p>
      <dl className="pos-totals"><dt>Efectivo esperado</dt><dd><strong>{money(active.expected)}</strong></dd></dl>
      <label>Efectivo contado<input type="number" min="0" step="1" inputMode="numeric" required value={counted} onChange={event => setCounted(event.target.value)}/></label>
      {difference !== null && <output className="pos-guide">{differenceLabel(difference)}</output>}
      <button className="primary" disabled={busy || counted === ''}><LockKeyhole size={16}/> Confirmar cierre</button>
    </form>
  </Modal>;
}

function Cash({ active, latest, cashier, busy, mutationError, send }) {
  const [closing, setClosing] = useState(false);
  return <section className="admin-card pos-stack cash-card">
    <div className="cash-heading">
      <div><h2>Turno de caja</h2>{active && <p className="muted">{active.cashier} · Abrió {when(active.openedAt)}</p>}</div>
      <span className={'cash-status' + (active ? ' cash-status-open' : '')}>
        {active ? <CircleCheck size={16}/> : <LockKeyhole size={16}/>} {active ? 'Caja abierta' : 'Caja cerrada'}
      </span>
    </div>
    {active ? <>
      <div className="cash-expected"><span>Efectivo esperado en el cajón</span><strong>{money(active.expected)}</strong>
        <small>Base de apertura + ventas en efectivo</small>
      </div>
      <dl className="pos-totals">
        <dt>Base de apertura</dt><dd>{money(active.opening)}</dd>
        {Object.entries(active.payments).map(([key, value]) => <React.Fragment key={key}><dt>Ventas · {paymentLabels[key]}</dt><dd>{money(value)}</dd></React.Fragment>)}
        <dt><strong>Ventas del turno ({active.sales})</strong></dt><dd><strong>{money(active.gross)}</strong></dd>
      </dl>
      <button className="secondary" type="button" disabled={busy} onClick={() => setClosing(true)}><LockKeyhole size={16}/> Cerrar turno</button>
      {closing && <CloseShift active={active} busy={busy} mutationError={mutationError} send={send} cancel={() => setClosing(false)}/>}
    </> : <form className="pos-stack" onSubmit={event => {
      event.preventDefault();
      const form = new FormData(event.currentTarget);
      send('/pos/caja', 'POST', { cashier: form.get('cashier'), opening: Number(form.get('opening')) });
    }}>
      <p className="muted">Abre un turno para cobrar ventas de mostrador y pedidos confirmados.</p>
      <label>Responsable del turno<input name="cashier" maxLength="60" defaultValue={cashier} required/></label>
      <label>Base de apertura en efectivo<input name="opening" type="number" min="0" step="1" inputMode="numeric" required defaultValue="0"/>
        <span>Dinero que hay en el cajón al empezar. Escribe 0 si está vacío.</span>
      </label>
      <button className="primary" disabled={busy}><Banknote size={17}/> Abrir caja</button>
      {latest && <p className="pos-guide">Último cierre · {when(latest.closedAt)} · {differenceLabel(latest.difference)}</p>}
    </form>}
  </section>;
}

function Sale({ orders, restaurant, active, busy, send, show }) {
  const [orderId, setOrder] = useState('');
  const [itemKey, setItemKey] = useState('');
  const [cart, setCart] = useState({});
  const [payment, setPayment] = useState('efectivo');
  const [received, setReceived] = useState('');
  const [buyerIdType, setBuyerIdType] = useState('');
  const pending = useRef(null);
  const eligible = orders.filter(order => !order.receiptNumber && !['pendiente', 'cancelado'].includes(order.status));
  const order = eligible.find(entry => entry.id === orderId);
  const options = restaurant.dishes.filter(dish => dish.available).flatMap(dish =>
    opciones(dish).map(variant => ({ key: clave(dish.id, variant.id), id: dish.id,
      variantId: variant.id, label: etiqueta(dish.name, variant.nombre), sku: variant.sku, price: variant.precio })));
  const items = options.filter(item => cart[item.key]).map(item => ({ ...item, quantity: cart[item.key] }));
  const amount = order?.total ?? (orderId ? 0 : items.reduce((sum, line) => sum + line.price * line.quantity, 0));
  const cashReceived = payment === 'efectivo' && received !== '' ? Number(received) : undefined;
  const short = cashReceived !== undefined && cashReceived < amount;

  return <section className="admin-card pos-stack">
    <h2>Registrar venta</h2>
    {!active ? <div className="pos-guide"><LockKeyhole size={18}/> La venta se habilita al abrir la caja.</div> :
      <form className="pos-stack" onSubmit={async event => {
        event.preventDefault();
        if (!amount || short) return;
        const form = new FormData(event.currentTarget);
        const draft = { shiftId: active.id, orderId, payment, items: orderId ? [] : items, cashReceived,
          buyerName: form.get('buyerName'), buyerIdType, buyerId: form.get('buyerId'), buyerEmail: form.get('buyerEmail') };
        const signature = JSON.stringify(draft);
        if (pending.current?.signature !== signature) pending.current = { signature, id: requestId() };
        const result = await send('/pos/ventas', 'POST', { ...draft, requestId: pending.current.id });
        if (result) show(result.id);
      }}>
      <label>Origen de la venta<select value={orderId} onChange={event => { setOrder(event.target.value); setBuyerIdType(''); }}>
        <option value="">Venta de mostrador</option>
        {orderId && !order && <option value={orderId}>Pedido ya no disponible</option>}
        {eligible.map(entry => <option key={entry.id} value={entry.id}>Pedido #{entry.id} · {entry.name || entry.table || entry.mode} · {money(entry.total)}</option>)}
      </select></label>
      {!orderId && <>
        {options.length ? <div className="pos-add">
          <label>Producto o variante<select value={itemKey} onChange={event => setItemKey(event.target.value)}>
            <option value="">Selecciona un producto</option>
            {options.map(item => <option key={item.key} value={item.key}>{item.label} · {item.sku} · {money(item.price)}</option>)}
          </select></label>
          <button className="secondary" type="button" disabled={!itemKey || (cart[itemKey] || 0) >= 20 || (items.length >= 60 && !cart[itemKey])}
            onClick={() => setCart(previous => ({ ...previous, [itemKey]: (previous[itemKey] || 0) + 1 }))}><Plus size={17}/> Agregar</button>
        </div> : <p className="muted">Agrega un producto visible en Catálogo para vender en mostrador.</p>}
        {items.length > 0 && <ul className="pos-lines">{items.map(item => <li key={item.key}><span>{item.label}<small className="sku-line">{money(item.price * item.quantity)}</small></span>
          <Stepper label={item.label} value={item.quantity} min={0} onChange={quantity => setCart(previous => ({ ...previous, [item.key]: quantity }))}/>
        </li>)}</ul>}
      </>}
      <fieldset className="settings-group">
        <legend>Pago</legend>
        <div className="pos-form-grid">
          <label>Medio de pago<select value={payment} onChange={event => setPayment(event.target.value)}>{Object.entries(paymentLabels).map(([key, label]) => <option key={key} value={key}>{label}</option>)}</select></label>
          {payment === 'efectivo' && <label>Efectivo recibido<input type="number" min={amount} step="1" inputMode="numeric" value={received} onChange={event => setReceived(event.target.value)}/>
            <span>Déjalo vacío si el cliente paga el valor exacto.</span>
          </label>}
        </div>
        {amount > 0 && cashReceived !== undefined && <output className="pos-guide">
          {short ? 'Falta ' + money(amount - cashReceived) : 'Cambio ' + money(cashReceived - amount)}
        </output>}
      </fieldset>
      <details className="pos-buyer" key={orderId}>
        <summary>Datos del comprador <span className="muted">Opcional</span></summary>
        <div className="pos-form-grid">
          <label>Nombre o razón social<input name="buyerName" defaultValue={order?.name} maxLength="100" required={Boolean(buyerIdType)}/></label>
          <label>Tipo de documento<select value={buyerIdType} onChange={event => setBuyerIdType(event.target.value)}>
            <option value="">Sin identificar</option>
            {Object.entries(buyerIdLabels).map(([key, name]) => <option value={key} key={key}>{name}</option>)}
          </select></label>
          {buyerIdType && <label>Número de documento<input name="buyerId" maxLength="24" required/></label>}
          <label>Correo del comprador<input name="buyerEmail" type="email" maxLength="160"/></label>
        </div>
      </details>
      <div className="sale-total"><span>Total a cobrar</span><strong>{money(amount)}</strong></div>
      <button className="primary" disabled={busy || !amount || short}><Banknote size={17}/> Cobrar y generar comprobante</button>
    </form>}
  </section>;
}

function Electronic({ receipt, bridgeReady, busy, send }) {
  const [type, setType] = useState(receipt.fiscal?.type || 'factura_electronica');
  const pending = receipt.fiscal?.status === 'pendiente';
  const completeIssuer = requiredIssuerFields.every(field => receipt.issuer[field]);
  if (receipt.fiscal?.number) return <div className="pos-stack">
    <h3>Documento electrónico</h3>
    <p>{fiscalLabels[receipt.fiscal.type]} · {receipt.fiscal.number}</p>
    <p className="muted">{fiscalStatus[receipt.fiscal.status]}</p>
    {receipt.fiscal.representationUrl && <a className="secondary fiscal-link" href={receipt.fiscal.representationUrl} target="_blank" rel="noreferrer">
      <ArrowUpRight size={17}/> Abrir documento oficial
    </a>}
  </div>;

  return <div className="pos-stack">
    <h3>Facturar esta venta</h3>
    {receipt.fiscal && <p role="status">{fiscalStatus[receipt.fiscal.status]}{receipt.fiscal.message && ' · ' + receipt.fiscal.message}</p>}
    <form className="pos-stack" onSubmit={event => {
      event.preventDefault();
      send('/pos/ventas/' + receipt.id + '/electronico', 'POST', { type, action: 'enviar' });
    }}>
      <label>Tipo de documento<select value={type} disabled={pending} onChange={event => setType(event.target.value)}>
        {Object.entries(fiscalLabels).map(([key, name]) => <option key={key} value={key}>{name}</option>)}
      </select></label>
      {bridgeReady && completeIssuer ? <button className="primary" disabled={busy}>
        {pending ? 'Consultar estado de emisión' : 'Solicitar emisión'}
      </button> : <p className="muted">{!bridgeReady
        ? 'Conecta un proveedor habilitado para emitir desde Tafu.'
        : 'Esta venta se registró sin todos los datos del emisor. Puedes vincular el documento emitido por tu proveedor.'}</p>}
    </form>
    {!pending && <details className="pos-buyer">
      <summary>Vincular documento ya emitido</summary>
      <form className="pos-stack" onSubmit={event => {
        event.preventDefault();
        const values = new FormData(event.currentTarget);
        send('/pos/ventas/' + receipt.id + '/electronico', 'POST', { type, action: 'registrar', number: values.get('number'), code: values.get('code') });
      }}>
        <label>Número oficial<input name="number" maxLength="45" required/></label>
        <label>{type === 'pos_electronico' ? 'CUDE' : 'CUFE'}<input name="code" maxLength="96" pattern="[0-9a-fA-F]{96}" required/></label>
        <button className="secondary" disabled={busy}>Vincular documento</button>
      </form>
    </details>}
  </div>;
}

export default function Pos({ restaurant, orders, busy, mutationError, mutate }) {
  const [tab, setTab] = useState('caja');
  const [pos, setPos] = useState(null);
  const [error, setError] = useState('');
  const [selected, select] = useState('');
  const request = useRef(0);
  const receiptView = useRef(null);
  const receipt = pos?.receipts.find(item => item.id === selected);
  const closed = pos?.shifts.filter(shift => shift.closedAt).sort((a, b) => b.closedAt.localeCompare(a.closedAt)) ?? [];
  const load = async signal => {
    const id = ++request.current;
    try {
      const result = await api('/restaurante/pos', { signal });
      if (id === request.current) { setPos(result); setError(''); }
    } catch (problem) {
      if (id === request.current && problem.name !== 'AbortError') setError(problem.message);
    }
  };

  useEffect(() => {
    if (busy) return;
    const controller = new AbortController();
    const refresh = () => load(controller.signal);
    refresh();
    const timer = setInterval(refresh, 8000);
    return () => { controller.abort(); clearInterval(timer); };
  }, [busy]);

  useEffect(() => { receiptView.current?.focus(); }, [selected, tab]);

  async function send(path, method, payload) {
    const result = await mutate(path, method, payload);
    if (result?.issuer) {
      setPos(previous => previous && { ...previous, receipts: [result, ...previous.receipts.filter(item => item.id !== result.id)] });
    }
    return result;
  }

  return <>
    <div className="filters pos-nav" aria-label="Funciones POS">
      {[['caja', 'Caja y ventas', Banknote], ['recibos', 'Comprobantes', FileText], ['plantilla', 'Facturación y caja', Settings2]].map(([id, name, Icon]) =>
        <button className={tab === id ? 'selected' : ''} aria-pressed={tab === id} onClick={() => setTab(id)} key={id}><Icon size={17}/>{name}</button>)}
    </div>
    {error && <p className="error" role="alert">{error} <button className="secondary" type="button" onClick={() => load()}>Reintentar</button></p>}
    {!pos && !error && tab !== 'plantilla' && <p role="status">Abriendo el POS…</p>}
    {pos && tab === 'caja' && <div className="pos-stack panel-enter">
      {requiredIssuerFields.some(field => !restaurant.billing?.[field]) && <aside className="pos-guide pos-setup">
        <span>Completa los datos del emisor antes de cobrar las ventas que vas a facturar.</span>
        <button className="secondary" type="button" onClick={() => setTab('plantilla')}>Configurar facturación</button>
      </aside>}
      <div className="editor-layout pos-workspace">
        <Cash key={'cash-' + (pos.active?.id || 'closed')} active={pos.active} latest={closed[0]} cashier={restaurant.billing?.cashier} busy={busy} mutationError={mutationError} send={send}/>
        <Sale key={'sale-' + (pos.active?.id || 'closed')} orders={orders} restaurant={restaurant} active={pos.active} busy={busy} send={send}
          show={id => { select(id); setTab('recibos'); }}/>
      </div>
      {closed.length > 0 && <section className="admin-card pos-stack">
        <h2>Historial de cierres</h2>
        <ul className="pos-lines">{closed.map(shift => <li key={shift.id} className="shift-summary">
          <span><strong>{shift.cashier}</strong><small className="sku-line">Cerró {when(shift.closedAt)}</small></span>
          <span><small className="sku-line">Esperado / contado</small>{money(shift.expected)} / {money(shift.counted)}</span>
          <strong>{differenceLabel(shift.difference)}</strong>
        </li>)}</ul>
      </section>}
    </div>}
    {pos && tab === 'recibos' && <div className="editor-layout panel-enter">
      <section className="admin-card pos-stack"><h2>Comprobantes de venta</h2>
        {pos.receipts.length ? <ul className="pos-lines">{pos.receipts.map(item => <li key={item.id}>
          <span><strong>{item.number}</strong><small className="sku-line">{when(item.issuedAt)} · {money(item.total)}</small></span>
          <button className="secondary" type="button" aria-pressed={item.id === selected} onClick={() => select(item.id)}>Ver {item.number}</button>
        </li>)}</ul> : <p className="muted">Las ventas de caja aparecerán aquí.</p>}
      </section>
      {receipt && <section className="admin-card pos-stack ticket-preview panel-enter" aria-label="Detalle del comprobante" tabIndex={-1} ref={receiptView} key={receipt.id}>
        <Receipt receipt={receipt} printable/>
        <button className="secondary" type="button" onClick={() => window.print()}><Printer size={17}/> Imprimir comprobante interno</button>
        <Electronic receipt={receipt} bridgeReady={pos.bridgeReady} busy={busy} send={send}/>
      </section>}
    </div>}
    {tab === 'plantilla' && <Billing restaurant={restaurant} busy={busy} mutate={mutate}/>}
  </>;
}
