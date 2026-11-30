import './catalogo.css';
import React, { useState } from 'react';
import { ArrowDown, ArrowUp, Plus } from 'lucide-react';
import { money } from '../../compartido/api.js';
import PhotoInput from './PhotoInput.jsx';

import Variants from './Variants.jsx';

const emptyDish = { name: '', description: '', category: '', price: '', sku: '', taxType: 'ninguno', taxPercent: '', variantes: [], image: '', available: true };

export default function Catalog({ restaurant, busy, mutate }) {
  const [edited, setEdited] = useState(null);
  const [category, setCategory] = useState({ name: '' });
  const [uploading, setUploading] = useState(false);
  const disabled = busy || uploading;
  const bind = key => ({ value: edited[key] ?? '', onChange: event => setEdited(old => ({ ...old, [key]: event.target.value })) });

  return <div className="editor-layout catalog-layout">
    <section className="admin-card">
      <div className="section-bar"><h2>Carta de la pizzería</h2><button className="primary" disabled={disabled || !restaurant.categories.length} onClick={() => setEdited({ ...emptyDish, category: restaurant.categories[0].id })}><Plus size={18}/> Agregar a la carta</button></div>
      {!restaurant.categories.length && <p className="muted section-note">Crea una categoría para añadir tu primer producto.</p>}
      <ul className="admin-dishes">{restaurant.dishes.map(dish => <li key={dish.id}>
        {dish.image && <img src={dish.image} alt=""/>}
        <div><strong>{dish.name}</strong><p>{restaurant.categories.find(c => c.id === dish.category)?.name} · {dish.variantes?.length ? 'Desde ' : ''}{money(dish.price)} · {dish.sku || dish.id.toUpperCase()} · {dish.available ? 'Visible' : 'Oculto'}</p></div>
        <button className="secondary" disabled={disabled} onClick={() => setEdited({ ...emptyDish, ...dish, taxPercent: (dish.taxRate || 0) / 100 })} aria-label={`Editar ${dish.name}`}>Editar</button>
      </li>)}</ul>
      {edited && <form className="dish-editor" onSubmit={async event => {
        event.preventDefault();
        if (disabled) return;
        const saved = await mutate('/productos' + (edited.id ? '/' + edited.id : ''), edited.id ? 'PUT' : 'POST', { ...edited, price: Number(edited.price), taxRate: edited.taxType === 'ninguno' ? 0 : Math.round(Number(edited.taxPercent) * 100), variantes: edited.variantes.map(({ localId, ...row }) => ({ ...row, precio: Number(row.precio) })) });
        if (saved) setEdited(null);
      }}>
        <h3>{edited.id ? 'Editar producto' : 'Agregar a la carta'}</h3>
        <PhotoInput key={edited.id || 'new'} type="producto" image={edited.image} busy={uploading} onBusy={setUploading} onChange={image => setEdited(old => ({ ...old, image }))}/>
        <label>Nombre del producto<input placeholder="Ej. Pizza margarita" {...bind('name')} maxLength="75" required/></label>
        <div className="form-columns">
          {!edited.variantes.length && <label>Precio en COP<input type="number" min="1" max="10000000" step="1" {...bind('price')} required/></label>}
          <label>Categoría<select {...bind('category')}>{restaurant.categories.map(c => <option key={c.id} value={c.id}>{c.name}</option>)}</select></label>
        </div>
        <label>SKU del producto<input maxLength="32" placeholder="Automático si lo dejas vacío" {...bind('sku')}/></label>
        <Variants key={edited.id || 'new'} rows={edited.variantes} disabled={disabled} change={variantes => setEdited(old => ({ ...old, variantes }))}/>
        <div className="form-columns">
          <label>Impuesto incluido<select {...bind('taxType')}><option value="ninguno">Sin desglose</option><option value="IVA">IVA</option><option value="INC">Impuesto al consumo</option></select></label>
          {edited.taxType !== 'ninguno' && <label>Tarifa (%)<input required type="number" min="0" max="100" step=".01" {...bind('taxPercent')}/></label>}
        </div>
        <label>Descripción<textarea rows="3" {...bind('description')} maxLength="350"/></label>
        <div className="checks"><label><input type="checkbox" checked={edited.available} onChange={event => setEdited(old => ({ ...old, available: event.target.checked }))}/>Visible en la carta</label></div>
        <div className="form-actions"><button className="primary" disabled={disabled}>Guardar producto</button><button className="secondary" type="button" onClick={() => setEdited(null)} disabled={disabled}>Cancelar</button></div>
      </form>}
    </section>
    <section className="admin-card settings categories-panel">
      <h2>Categorías</h2>
      <ul className="category-list">{restaurant.categories.map((item, index) => <li key={item.id}>
        <button type="button" className="category-name" onClick={() => setCategory(item)} aria-label={'Editar categoría ' + item.name}>{item.name}</button>
        <div>{[
          ['up', 'Subir', ArrowUp, index === 0],
          ['down', 'Bajar', ArrowDown, index === restaurant.categories.length - 1]
        ].map(([direction, label, Icon, end]) => <button type="button" className="icon plain" key={direction} aria-label={label + ' ' + item.name}
          disabled={busy || end} onClick={() => mutate('/categorias/' + item.id + '/mover', 'PATCH', { direction })}><Icon size={16}/></button>)}</div>
      </li>)}</ul>
      <form onSubmit={async event => {
        event.preventDefault();
        if (busy) return;
        if (await mutate('/categorias' + (category.id ? '/' + category.id : ''), category.id ? 'PUT' : 'POST', category)) setCategory({ name: '' });
      }}>
        <label>{category.id ? 'Editar categoría' : 'Nueva categoría'}<input required maxLength="45" value={category.name} placeholder="Ej. Pizzas clásicas" onChange={event => setCategory({ ...category, name: event.target.value })}/></label>
        <div className="form-actions">
          <button className="primary" disabled={busy}>{category.id ? 'Guardar categoría' : 'Agregar categoría'}</button>
          {category.id && <button className="secondary" type="button" onClick={() => setCategory({ name: '' })}>Cancelar</button>}
        </div>
      </form>
    </section>
  </div>;
}
