import React from 'react';
import { clave, etiqueta } from '../../../dominio/productos.mjs';
import { paymentLabels } from '../../../dominio/pos.mjs';

export const fiscalLabels = { factura_electronica: 'Factura electrónica de venta', pos_electronico: 'Tiquete POS electrónico' };
export const fiscalStatus = { registrado: 'Vinculado por el restaurante', validado: 'Validado según el proveedor', pendiente: 'Pendiente de validación', rechazado: 'Rechazado por el proveedor' };
export const clock = new Intl.DateTimeFormat('es-CO', { dateStyle: 'short', timeStyle: 'short', timeZone: 'America/Bogota' });

const digits = new Intl.NumberFormat('es-CO', { useGrouping: 'always' });
const ticketMoney = value => '$ ' + digits.format(value);
const channels = { mesa: 'Mesa', domicilio: 'Domicilio', mostrador: 'Mostrador' };

export function Receipt({ receipt, printable, preview }) {
  const { issuer, logo, buyer, number, items, base, taxes, total, payment, cashReceived, change, orderId, channel, table, cashier, issuedAt, fiscal } = receipt;
  const taxTotal = taxes.reduce((sum, tax) => sum + tax.value, 0);
  const units = items.reduce((sum, item) => sum + item.quantity, 0);
  const address = [issuer.address, issuer.city].filter(Boolean).join(' · ');

  return <article className={'pos-receipt' + (printable ? ' printable-ticket' : '')} data-paper={issuer.paper}>
    <header>
      {logo && <img className="ticket-logo" src={logo} alt=""/>}
      <h3>{issuer.tradeName || issuer.legalName || 'Nombre del negocio'}</h3>
      {issuer.legalName && issuer.legalName !== issuer.tradeName && <p>{issuer.legalName}</p>}
      {issuer.taxId && <p>NIT {issuer.taxId}</p>}
      {issuer.branch && <p>Sede {issuer.branch}</p>}
      {address && <p>{address}</p>}
      {issuer.phone && <p>Tel. {issuer.phone}</p>}
      {issuer.email && <p>{issuer.email}</p>}
      {issuer.responsibilities && <p>{issuer.responsibilities}</p>}
    </header>
    <div className="ticket-meta ticket-heading">
      <strong>Comprobante de venta</strong>
      <p>Consecutivo interno <b>{number}</b></p>
      {preview && <p>Muestra de impresión</p>}
    </div>
    <dl className="ticket-meta ticket-pairs">
      {issuedAt && <><dt>Fecha y hora</dt><dd>{clock.format(new Date(issuedAt))}</dd></>}
      {cashier && <><dt>Cajero</dt><dd>{cashier}</dd></>}
      {orderId && <><dt>Pedido</dt><dd>#{orderId}</dd></>}
      {channel && <><dt>Canal</dt><dd>{channels[channel]}{table && ' ' + table}</dd></>}
      {buyer && <><dt>Comprador</dt><dd>{buyer.name}</dd>
        {buyer.id && <><dt>{buyer.idType || 'Documento'}</dt><dd>{buyer.id}</dd></>}
      </>}
    </dl>
    <div className="ticket-meta">
      <table className="ticket-items">
        <caption className="visually-hidden">Detalle de productos en pesos colombianos</caption>
        <thead><tr><th scope="col">Cant.</th><th scope="col">Unitario</th><th scope="col">Importe</th></tr></thead>
        {items.map(item => <tbody key={clave(item.id, item.variantId)}>
          <tr><th colSpan="3" scope="rowgroup">{etiqueta(item.name, item.variantName)}
            <small className="ticket-sku">
              {[
                issuer.showSku && (item.sku || item.productSku) && 'SKU ' + (item.sku || item.productSku),
                item.taxType && item.taxType !== 'ninguno' && item.taxType + ' ' + (item.taxRate || 0) / 100 + '%'
              ].filter(Boolean).join(' · ')}
            </small>
          </th></tr>
          <tr><td>{item.quantity} ud.</td><td>{ticketMoney(item.price)}</td><td>{ticketMoney(item.price * item.quantity)}</td></tr>
        </tbody>)}
      </table>
      <p>Unidades vendidas {units}</p>
    </div>
    <dl className="ticket-meta ticket-pairs">
      <dt>Subtotal sin impuestos</dt><dd>{ticketMoney(base)}</dd>
      {taxes.map(tax => <React.Fragment key={tax.type + tax.rate}>
        <dt>{tax.type} {tax.rate / 100}%<small className="ticket-sku">Base {ticketMoney(tax.base)}</small></dt><dd>{ticketMoney(tax.value)}</dd>
      </React.Fragment>)}
      <dt>Total impuestos</dt><dd>{ticketMoney(taxTotal)}</dd>
      <dt className="ticket-total">Total COP</dt><dd className="ticket-total">{ticketMoney(total)}</dd>
    </dl>
    {payment && <dl className="ticket-meta ticket-pairs">
      <dt>Medio de pago</dt><dd>{paymentLabels[payment]}</dd>
      {Number.isSafeInteger(cashReceived) && <><dt>Efectivo recibido</dt><dd>{ticketMoney(cashReceived)}</dd><dt>Cambio</dt><dd>{ticketMoney(change)}</dd></>}
    </dl>}
    {fiscal && <div className="ticket-meta">
      <strong>Documento electrónico asociado</strong>
      <p>{fiscalLabels[fiscal.type]}</p>
      <p>{fiscalStatus[fiscal.status]}</p>
      {fiscal.number && <p>Número fiscal {fiscal.number}</p>}
      {fiscal.code && <p className="fiscal-code"><b>{fiscal.type === 'pos_electronico' ? 'CUDE' : 'CUFE'}</b> {fiscal.code}</p>}
    </div>}
    <footer className="ticket-meta ticket-heading">
      {issuer.footer && <p>{issuer.footer}</p>}
      <p><strong>Comprobante interno · Sin validez fiscal</strong></p>
    </footer>
  </article>;
}
