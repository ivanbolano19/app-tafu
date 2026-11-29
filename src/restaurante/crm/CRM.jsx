import './crm.css';
import React, { useState } from 'react';
import { ClipboardList, MessageCircle, Users } from 'lucide-react';
import { clean, money } from '../../compartido/api.js';

import { clave, etiqueta } from '../../../dominio/productos.mjs';

const labels = { pendiente: 'Pendiente de WhatsApp', recibido: 'Recibido', preparando: 'Preparando', listo: 'Listo', entregado: 'Entregado', cancelado: 'Cancelado' };
const next = { pendiente: ['recibido', 'Confirmar desde el chat'], recibido: ['preparando', 'Empezar preparación'], preparando: ['listo', 'Marcar listo'], listo: ['entregado', 'Marcar entregado'] };
const clock = new Intl.DateTimeFormat('es-CO', { timeStyle: 'short', dateStyle: 'short', timeZone: 'America/Bogota' });

export function Orders({ orders, mutate, busy }) {
  const [query, setQuery] = useState('');
  const [mode, setMode] = useState('all');
  const [status, setStatus] = useState('all');
  const term = clean(query).replace(/^#/, '');
  const visible = orders.filter(order => (mode === 'all' || order.mode === mode) && (status === 'all' || order.status === status)
    && (!term || clean(`${order.id} ${order.name}     `).includes(term)));

  return <>
    <div className="crm-filters">
      <label>Buscar pedido<input type="search" placeholder="Número, nombre, teléfono o mesa" value={query} onChange={event => setQuery(event.target.value)}/></label>
      <label>Modalidad<select value={mode} onChange={event => setMode(event.target.value)}><option value="all">Todas</option><option value="mesa">En mesa</option><option value="domicilio">Domicilio</option><option value="mostrador">Mostrador</option></select></label>
      <label>Estado<select value={status} onChange={event => setStatus(event.target.value)}><option value="all">Todos</option>{Object.entries(labels).map(([key, label]) => <option key={key} value={key}>{label}</option>)}</select></label>
    </div>
    {!visible.length ? <div className="admin-card admin-empty"><ClipboardList size={38}/><h2>{orders.length ? 'No hay pedidos con esos filtros' : 'Aún no hay pedidos'}</h2><p>Los pedidos de la carta aparecerán aquí.</p></div>
      : <div className="orders-grid">{visible.map(order => <article className="admin-card admin-order" key={order.id}>
        <div className="section-bar"><h2>{order.mode === 'mesa' ? 'Mesa ' + order.table : order.mode === 'mostrador' ? 'Mostrador' : 'Domicilio'}</h2><span className={`status ${order.status}`}>{labels[order.status]}</span></div>
        <p className="muted">{order.name} · {clock.format(new Date(order.createdAt))}</p>
        {order.phone && <div className="customer-address"><p>{order.address} · {order.neighborhood}</p><p>{order.phone}</p></div>}
        <ul>{order.items.map(item => <li key={clave(item.id, item.variantId)}><span>{item.quantity} × {etiqueta(item.name, item.variantName)}{item.sku && <small className="sku-line">{item.sku}</small>}</span><span>{money(item.price * item.quantity)}</span></li>)}</ul>
        {order.notes && <p className="order-note">{order.notes}</p>}
        <div className="order-total"><span>Pedido #{order.id}</span><strong>{money(order.total)}</strong></div>
        {order.receiptNumber && <p className="muted">Comprobante {order.receiptNumber}{order.fiscalNumber ? ' · Documento fiscal ' + order.fiscalNumber : ''}</p>}
        {next[order.status] && <div className="form-actions">
          <button className="primary" disabled={busy} onClick={() => mutate('/pedidos/' + order.id, 'PATCH', { status: next[order.status][0] })}>{next[order.status][1]}</button>
          {!order.receiptNumber && <button className="secondary" disabled={busy} onClick={() => mutate('/pedidos/' + order.id, 'PATCH', { status: 'cancelado' })}>Cancelar pedido</button>}
        </div>}
      </article>)}</div>}
  </>;
}

export function Contacts({ contacts }) {
  return contacts.length ? <div className="orders-grid">{contacts.map(contact => <article className="admin-card contact-card" key={contact.phone}>
    <h2>{contact.name}</h2>
    <p>{contact.orders} {contact.orders === 1 ? 'pedido confirmado' : 'pedidos confirmados'}</p>
    <p className="muted">Último pedido · {clock.format(new Date(contact.lastOrder))}</p>
    <a className="secondary" href={'https://wa.me/' + contact.phone} target="_blank" rel="noreferrer"><MessageCircle size={18}/> {contact.phone}</a>
  </article>)}</div> : <div className="admin-card admin-empty"><Users size={38}/><h2>Aún no hay clientes registrados</h2><p>Los contactos aparecen al confirmar pedidos de domicilio.</p></div>;
}
