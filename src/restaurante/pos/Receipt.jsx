import React from 'react';
import { clave, etiqueta } from '../../../dominio/productos.mjs';
import { money } from '../../compartido/api.js';

export const paymentLabels = { efectivo: 'Efectivo', tarjeta: 'Tarjeta', transferencia: 'Transferencia' };
export const fiscalLabels = { factura_electronica: 'Factura electrónica', pos_electronico: 'POS electrónico' };
export const fiscalStatus = { registrado: 'Registrado por el restaurante', validado: 'Validado según proveedor', pendiente: 'Pendiente de validación', rechazado: 'Rechazado' };
export const clock = new Intl.DateTimeFormat('es-CO', { dateStyle: 'short', timeStyle: 'short', timeZone: 'America/Bogota' });

export function Receipt({ receipt, printable }) {
  const { issuer, buyer, number, items, base, taxes, total, payment, orderId, issuedAt, fiscal } = receipt;
  return <article className={'pos-receipt' + (printable ? ' printable-ticket' : '')} data-paper={issuer.paper}>
    <header>
      <h3>{issuer.legalName || issuer.tradeName || 'Nombre del negocio'}</h3>
      {issuer.taxId && <p>NIT {issuer.taxId}</p>}
      {issuer.address && <p>{issuer.address}{issuer.city && ' · ' + issuer.city}</p>}
      {issuer.phone && <p>{issuer.phone}</p>}
    </header>
    <div className="ticket-meta">
      <strong>Comprobante interno de venta</strong><p>{number}</p>
      {issuedAt && <p>{clock.format(new Date(issuedAt))}</p>}
      {orderId && <p>Pedido #{orderId}</p>}
      {buyer && <p>{buyer.name}{buyer.id && ' · ' + buyer.id}</p>}
    </div>
    <ul>{items.map(item => <li key={clave(item.id, item.variantId)}>
      <span>{item.quantity} × {etiqueta(item.name, item.variantName)}{issuer.showSku && item.sku && <small className="sku-line">{item.sku}</small>}</span>
      <span>{money(item.price * item.quantity)}</span>
    </li>)}</ul>
    <div className="ticket-meta">
      <p>Base {money(base)}</p>
      {taxes.map(tax => <p key={tax.type + tax.rate}>{tax.type} {tax.rate / 100}% · {money(tax.value)}</p>)}
      <p><strong>Total {money(total)}</strong></p>
      {payment && <p>Pago · {paymentLabels[payment]}</p>}
    </div>
    {fiscal && <div className="ticket-meta">
      <strong>{fiscalLabels[fiscal.type]}</strong><p>{fiscalStatus[fiscal.status]}</p>
      {fiscal.number && <p>{fiscal.number}</p>}
      {fiscal.code && <details><summary>{fiscal.type === 'pos_electronico' ? 'CUDE' : 'CUFE'}</summary><p className="fiscal-code">{fiscal.code}</p></details>}
    </div>}
    {issuer.footer && <p>{issuer.footer}</p>}
    <p className="muted">Comprobante de caja de uso interno.</p>
  </article>;
}
