import React, { useRef } from 'react';
import { Plus, X } from 'lucide-react';

export default function Variants({ rows, change, disabled }) {
  const sequence = useRef(0);
  function update(index, key, value) {
    change(rows.map((row, position) => position === index ? { ...row, [key]: value } : row));
  }

  return <fieldset className="variant-editor" disabled={disabled}>
    <legend>Variantes del producto</legend>
    {rows.map((row, index) => <div className="variant-row" key={row.id || row.localId}>
      <label>Nombre<input required maxLength="45" placeholder="Ej. Mediana" value={row.nombre} onChange={event => update(index, 'nombre', event.target.value)}/></label>
      <label>Precio COP<input required type="number" min="1" max="10000000" step="1" value={row.precio} onChange={event => update(index, 'precio', event.target.value)}/></label>
      <label>SKU<input maxLength="32" placeholder="Automático" value={row.sku || ''} onChange={event => update(index, 'sku', event.target.value)}/></label>
      <button type="button" className="icon plain" onClick={() => change(rows.filter((_, position) => position !== index))} aria-label={'Quitar variante ' + (row.nombre || index + 1)}><X size={18}/></button>
    </div>)}
    <button type="button" className="secondary" disabled={rows.length >= 16} onClick={() => change([...rows, { localId: ++sequence.current, nombre: '', sku: '', precio: '' }])}><Plus size={17}/> Agregar variante</button>
  </fieldset>;
}
