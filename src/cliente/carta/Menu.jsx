import React, { useEffect, useState } from 'react';
import { Check, MapPin, Plus, Search, ShoppingBag, Utensils } from 'lucide-react';
import { api, clean, money } from '../../compartido/api.js';
import { Brand, Modal, Photo, Stepper } from '../../compartido/ui.jsx';
import { clave, opciones, precioDesde } from '../../../dominio/productos.mjs';
import Checkout from '../pedido/Checkout.jsx';

function getCart(key) {
  try {
    const value = JSON.parse(localStorage.getItem(key));
    if (value && typeof value === 'object' && !Array.isArray(value)) {
      return Object.fromEntries(Object.entries(value).filter(([, quantity]) => Number.isInteger(quantity) && quantity > 0 && quantity <= 20));
    }
  } catch { /* Storage can be disabled. */ }
  return {};
}

function Detail({ dish, cart, add, close }) {
  const [quantity, setQuantity] = useState(1);
  const variants = opciones(dish);
  const [selected, setSelected] = useState(variants[0].id);
  const variant = variants.find(option => option.id === selected);
  const key = clave(dish.id, variant.id);
  const remaining = 20 - (cart[key] || 0);
  return <Modal title={dish.name} onClose={close} kind="dish-modal">
    <div className={dish.image ? "product-stage" : "product-stage product-no-photo"}><Photo className="product-floating" src={dish.image} alt={dish.name}/></div>
    <div className="modal-body">
      <h2>{dish.name}</h2>
      <p className="price">{money(variant.precio)}</p>
      {dish.variantes?.length > 0 && <fieldset className="product-variants">
        <legend>Elige una variante</legend>
        <div className="filters">{variants.map(option => <button className={selected === option.id ? 'selected' : ''} key={option.id}
          aria-pressed={selected === option.id} onClick={() => { setSelected(option.id); setQuantity(1); }}>{option.nombre}</button>)}</div>
      </fieldset>}
      {dish.description && <p className="dish-description">{dish.description}</p>}
      {remaining > 0 ? <>
        <p className="control-title">Cantidad</p>
        <Stepper value={quantity} min={1} max={remaining} onChange={setQuantity} label={dish.name}/>
      </> : <p>Ya agregaste el máximo de este plato.</p>}
      <button className="primary full detail-add" disabled={remaining <= 0} onClick={() => add(key, quantity)}><ShoppingBag size={19}/> Agregar al pedido <span>{money(variant.precio * quantity)}</span></button>
    </div>
  </Modal>;
}

export default function Menu({ slug }) {
  const table = new URLSearchParams(window.location.search).get('mesa')?.slice(0, 12) || '';
  const key = 'tafu-cart-' + slug;
  const [restaurant, setRestaurant] = useState(null);
  const [category, setCategory] = useState('all');
  const [query, setQuery] = useState('');
  const [cart, setCart] = useState(() => getCart(key));
  const [detail, setDetail] = useState(null);
  const [checkout, showCheckout] = useState(false);
  const [notice, setNotice] = useState(null);
  const [error, setError] = useState('');

  async function refresh(signal) {
    try { setRestaurant(await api('/cliente/' + slug, { signal })); setError(''); }
    catch (problem) { if (problem.name !== 'AbortError') setError(problem.message); }
  }

  useEffect(() => {
    const controller = new AbortController();
    refresh(controller.signal);
    return () => controller.abort();
  }, [slug]);
  useEffect(() => {
    try { localStorage.setItem(key, JSON.stringify(cart)); } catch { /* Storage can be disabled. */ }
  }, [cart, key]);
  useEffect(() => {
    if (!notice) return;
    const timer = setTimeout(() => setNotice(null), 2200);
    return () => clearTimeout(timer);
  }, [notice]);

  function update(id, transform) {
    setCart(previous => {
      const items = { ...previous };
      const next = Math.min(20, transform(items[id] || 0));
      if (next > 0) items[id] = next;
      else delete items[id];
      return items;
    });
  }

  if (!restaurant) return <main className="page-shell loading"><Brand/>{error ? <p role="alert">{error}</p> : <p role="status">Cargando la carta…</p>}</main>;
  const lines = restaurant.dishes.flatMap(dish => opciones(dish).map(variant => {
    const key = clave(dish.id, variant.id);
    return { dish, variant, key, quantity: cart[key] };
  })).filter(line => line.quantity);
  const count = lines.reduce((sum, line) => sum + line.quantity, 0);
  const total = lines.reduce((sum, { variant, quantity }) => sum + variant.precio * quantity, 0);
  const term = clean(query);
  const groups = restaurant.categories.map(group => ({
    ...group, dishes: restaurant.dishes.filter(dish => dish.category === group.id &&
      (term ? clean(dish.name + ' ' + dish.description + ' ' + group.name).includes(term) : category === 'all' || category === group.id))
  })).filter(group => group.dishes.length);

  return <>
    <header className="site-header page-shell">
      <Brand/>
      <button className="primary header-order" onClick={() => showCheckout(true)}><ShoppingBag size={18}/> Mi pedido <span>({count})</span></button>
      {table && <span className="table-indicator"><MapPin size={17}/> Mesa {table}</span>}
    </header>
    <main className="page-shell">
      <section className="restaurant-hero">
        <div>
          {restaurant.location && <p className="location"><MapPin size={15}/>{restaurant.location}</p>}
          <h1>{restaurant.name}</h1>
          {restaurant.description && <p className="venue-description">{restaurant.description}</p>}
        </div>
        {restaurant.image && <Photo className="venue-logo" src={restaurant.image} alt={restaurant.name}/>}
      </section>
      <section id="carta" className="menu-section" aria-labelledby="menu-title">
        <div className="menu-heading"><h2 id="menu-title">La carta</h2>
          <div className="search-box"><Search size={20}/><input aria-label="Buscar en la carta" type="search" value={query} onChange={event => setQuery(event.target.value)} placeholder="Buscar en la carta…"/></div>
        </div>
        <div className="filters customer-filters" aria-label="Categorías">
          {[{ id: 'all', name: 'Todos' }, ...restaurant.categories].map(item => <button className={!term && category === item.id ? 'selected' : ''} key={item.id} aria-pressed={!term && category === item.id} onClick={() => { setQuery(''); setCategory(item.id); }}>{item.name}</button>)}
        </div>
        {groups.map(group => <section className="product-group" key={group.id}>
          {!term && category === 'all' && <h3>{group.name}</h3>}
          <div className="dish-grid" key={category}>
            {group.dishes.map(dish => <article className="dish-card cutout-card" key={dish.id}>
              <button className="dish-link" onClick={() => setDetail(dish)} aria-label={`Ver ${dish.name}`}>
                <div className="card-stage"><Photo className="cutout-photo" src={dish.image}/></div>
                <span className="card-caption"><strong>{dish.name}</strong><span className="price">{dish.variantes?.length > 0 ? 'Desde ' : ''}{money(precioDesde(dish))}</span></span>
              </button>
              <button className="icon add" aria-label={`Agregar ${dish.name}`} onClick={() => setDetail(dish)}><Plus size={19}/></button>
            </article>)}
          </div>
        </section>)}
        {!groups.length && <p className="empty-menu" role="status">{term ? 'No encontramos platos con esa búsqueda.' : 'Por ahora no hay platos disponibles aquí.'}</p>}
      </section>
    </main>
    <footer className="footer page-shell">Tafu · Carta digital</footer>
    <nav className="mobile-dock" aria-label="Navegación principal">
      <a href="#carta"><Utensils size={20}/>Carta</a>
      <button onClick={() => showCheckout(true)}><ShoppingBag size={20}/>Mi pedido <span className="dock-count">{count}</span></button>
    </nav>
    {notice && <div className="toast" role="status"><Check size={18}/>Agregado a tu pedido</div>}
    {detail && <Detail dish={detail} cart={cart} add={(id, quantity) => {
      update(id, value => value + quantity); setDetail(null); setNotice({});
    }} close={() => setDetail(null)}/>}
    {checkout && <Checkout restaurant={restaurant} lines={lines} total={total} initialTable={table} close={() => showCheckout(false)} refresh={refresh}
      setQuantity={(id, value) => update(id, () => value)} clear={() => setCart({})}/>}
  </>;
}
