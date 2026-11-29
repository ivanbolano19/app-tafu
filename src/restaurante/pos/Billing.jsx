import React, { useState } from 'react';
import { Receipt } from './Receipt.jsx';

const initial = { legalName: '', taxId: '', address: '', city: '', phone: '', prefix: 'POS', start: 1, paper: '80', footer: '', showSku: true };
const fields = [
  ['legalName', 'Razón social', 100], ['taxId', 'NIT', 24], ['address', 'Dirección fiscal', 120],
  ['city', 'Ciudad', 90], ['phone', 'Teléfono', 24], ['prefix', 'Prefijo interno', 10], ['footer', 'Pie del comprobante', 140]
];

export default function Billing({ restaurant, busy, mutate }) {
  const [draft, setDraft] = useState({ ...initial, ...restaurant.billing });
  const bind = key => ({ value: draft[key], onChange: event => setDraft(previous => ({ ...previous, [key]: event.target.value })) });
  const preview = {
    issuer: { ...draft, tradeName: restaurant.name }, number: (draft.prefix || 'POS') + '-' + String(draft.start || 1).padStart(6, '0'),
    base: 0, total: 0, taxes: [], items: []
  };
  return <div className="editor-layout">
    <form className="admin-card pos-stack" onSubmit={async event => {
      event.preventDefault();
      const result = await mutate('/pos/configuracion', 'PUT', { ...draft, start: Number(draft.start) });
      if (result) setDraft(result.billing);
    }}>
      <h2>Plantilla del comprobante</h2>
      <div className="pos-form-grid">{fields.map(([key, label, length]) => <label key={key}>{label}<input maxLength={length} required={key === 'prefix'} {...bind(key)}/></label>)}
        <label>Inicio de numeración interna<input min="1" max="999999999" step="1" required type="number" {...bind('start')}/></label>
        <label>Ancho del ticket<select {...bind('paper')}><option value="80">80 mm</option><option value="58">58 mm</option></select></label>
      </div>
      <label className="pos-check"><input type="checkbox" checked={draft.showSku} onChange={event => setDraft(previous => ({ ...previous, showSku: event.target.checked }))}/>Mostrar SKU en el comprobante</label>
      <button className="primary" disabled={busy}>Guardar plantilla</button>
    </form>
    <section className="admin-card pos-stack">
      <h2>Vista previa</h2>
      <Receipt receipt={preview}/>
    </section>
  </div>;
}
