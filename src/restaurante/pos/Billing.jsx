import React, { useState } from 'react';
import { Save } from 'lucide-react';
import { billingDefaults, requiredIssuerFields } from '../../../dominio/pos.mjs';
import { Receipt } from './Receipt.jsx';

const fields = [
  ['legalName', 'Razón social o nombre en el RUT', 100], ['taxId', 'NIT con dígito de verificación', 24],
  ['address', 'Dirección fiscal', 120], ['city', 'Ciudad o municipio', 90], ['branch', 'Sede', 80],
  ['phone', 'Teléfono', 24, 'tel'], ['email', 'Correo de facturación', 160, 'email']
];

export default function Billing({ restaurant, busy, mutate }) {
  const [draft, setDraft] = useState({ ...billingDefaults, ...restaurant.billing });
  const bind = key => ({ value: draft[key], onChange: event => setDraft(previous => ({ ...previous, [key]: event.target.value })) });
  const missing = fields.filter(([key]) => requiredIssuerFields.includes(key) && !draft[key].trim()).map(([, label]) => label);
  const preview = {
    issuer: { ...draft, tradeName: restaurant.name }, number: (draft.prefix || 'POS').toUpperCase() + '-' + String(draft.start || 1).padStart(6, '0'),
    logo: draft.showLogo ? restaurant.image : '',
    issuedAt: '2026-11-20T18:30:00-05:00', orderId: 'MUESTRA', channel: 'mesa', table: '4', cashier: draft.cashier || 'Cajero de ejemplo',
    buyer: { name: 'Consumidor final' }, payment: 'efectivo', cashReceived: 50000, change: 15000,
    base: 33000, total: 35000, taxes: [{ type: 'INC', rate: 800, base: 25000, value: 2000 }],
    items: [{ id: 'ej1', name: 'Plato de ejemplo', sku: 'EJ-01', quantity: 1, price: 27000, taxType: 'INC', taxRate: 800 },
      { id: 'ej2', name: 'Bebida de ejemplo', sku: 'EJ-02', quantity: 2, price: 4000 }]
  };

  return <div className="editor-layout panel-enter">
    <form className="admin-card pos-stack" onSubmit={async event => {
      event.preventDefault();
      const result = await mutate('/pos/configuracion', 'PUT', { ...draft, start: Number(draft.start) });
      if (result) setDraft({ ...billingDefaults, ...result.billing });
    }}>
      <h2>Facturación y caja</h2>
      <p className="muted">Los datos guardados quedan en las ventas nuevas. Usa los datos de tu RUT para el emisor.</p>
      {missing.length > 0 && <p className="pos-guide">Para solicitar emisión, completa razón social, NIT, dirección fiscal y ciudad antes de cobrar.</p>}
      <fieldset className="settings-group">
        <legend>Datos del emisor</legend>
        <div className="pos-form-grid">{fields.map(([key, label, length, type]) =>
          <label key={key}>{label}<input type={type || 'text'} maxLength={length} {...bind(key)}/></label>)}</div>
        {((restaurant.location && !draft.address) || (restaurant.city && !draft.city)) && <button className="secondary" type="button"
          onClick={() => setDraft(previous => ({ ...previous, address: previous.address || restaurant.location || '', city: previous.city || restaurant.city || '' }))}>Completar dirección desde la carta</button>}
        <label>Responsabilidades tributarias que aplican<textarea rows="2" maxLength="160" {...bind('responsibilities')}/></label>
      </fieldset>
      <fieldset className="settings-group">
        <legend>Turno y tirilla interna</legend>
        <div className="pos-form-grid">
          <label>Cajero habitual<input maxLength="60" {...bind('cashier')}/><span>Se sugiere al abrir un nuevo turno.</span></label>
          <label>Ancho de papel<select {...bind('paper')}><option value="80">80 mm</option><option value="58">58 mm</option></select></label>
          <label>Prefijo interno<input pattern="[A-Za-z0-9]{1,10}" maxLength="10" required {...bind('prefix')}/></label>
          <label>Inicio de numeración interna<input min="1" max="999999999" step="1" required type="number" {...bind('start')}/></label>
        </div>
        <label>Mensaje al pie<input maxLength="140" {...bind('footer')}/></label>
        <label className="pos-check"><input type="checkbox" checked={draft.showLogo} onChange={event => setDraft(previous => ({ ...previous, showLogo: event.target.checked }))}/>Imprimir la imagen del perfil cuando esté disponible</label>
        <label className="pos-check"><input type="checkbox" checked={draft.showSku} onChange={event => setDraft(previous => ({ ...previous, showSku: event.target.checked }))}/>Mostrar SKU en el comprobante</label>
      </fieldset>
      <button className="primary" disabled={busy}><Save size={17}/> Guardar facturación y caja</button>
    </form>
    <section className="admin-card pos-stack ticket-preview">
      <h2>Vista previa · {draft.paper} mm</h2>
      <Receipt receipt={preview} preview/>
    </section>
  </div>;
}
