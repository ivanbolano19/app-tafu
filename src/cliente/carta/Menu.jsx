import './carta.css';
import ProductDetail from './ProductDetail.jsx';
import React, { useEffect, useRef, useState } from 'react';
import { ArrowRight, Check, Clock3, LayoutGrid, MapPin, Plus, Search, ShoppingBag, Pizza } from 'lucide-react';
import { api, clean, money } from '../../compartido/api.js';
import { Brand, Photo } from '../../compartido/ui.jsx';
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

export default function Menu({ slug }) {
  const params = new URLSearchParams(window.location.search);
  const table = params.get('mesa')?.slice(0, 12) || '';
  const key = 'tafu-cart-' + slug;
  const [restaurant, setRestaurant] = useState(null);
  const [category, setCategory] = useState('all');
  const [query, setQuery] = useState('');
  const [cart, setCart] = useState(() => getCart(key));
  const [detail, setDetail] = useState(null);
  const [checkout, showCheckout] = useState(false);
  const [notice, setNotice] = useState(null);
  const [error, setError] = useState('');
  const search = useRef(null);
  const [welcome, setWelcome] = useState(() => {
    if (table || params.get('origen') === 'qr' || !window.matchMedia('(max-width: 649px)').matches) return false;
    try { return !localStorage.getItem('tafu-menu-opened-' + slug) && !Object.keys(getCart(key)).length; }
    catch { return true; }
  });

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
  if (welcome) return <main className="customer-menu customer-welcome">
    <div className="welcome-photo"><Photo src={restaurant.dishes.find(dish => dish.image)?.image || restaurant.image} placeholder={Pizza}/></div>
    <p>Pizzería · Carta digital</p><h1>{restaurant.name}</h1>
    {restaurant.description && <p className="muted">{restaurant.description}</p>}
    <button className="primary" onClick={() => {
      try { localStorage.setItem('tafu-menu-opened-' + slug, '1'); } catch { /* Storage can be disabled. */ }
      setWelcome(false);
    }}>Ver la carta <ArrowRight size={19}/></button>
  </main>;
  const lines = restaurant.dishes.flatMap(dish => opciones(dish).map(variant => {
    const key = clave(dish.id, variant.id);
    return { dish, variant, key, quantity: cart[key] };
  })).filter(line => line.quantity);
  const count = lines.reduce((sum, line) => sum + line.quantity, 0);
  const total = lines.reduce((sum, { variant, quantity }) => sum + variant.precio * quantity, 0);
  const term = clean(query);
  const location = [restaurant.location, restaurant.city].filter(Boolean).join(' · ');
  const categories = restaurant.categories.map(group => ({ ...group, dishes: restaurant.dishes.filter(dish => dish.category === group.id) }));
  const visibleDishes = categories.flatMap(group => group.dishes.filter(dish => term
    ? clean(dish.name + ' ' + dish.description + ' ' + group.name).includes(term)
    : category === 'all' || category === group.id));

  return <div className="customer-menu">
    <header className="customer-header page-shell">
      {restaurant.image && <Photo className="venue-logo" src={restaurant.image} alt=""/>}
      <div className="customer-identity"><a href="/">{restaurant.name}</a>
        {location && <p className="location"><MapPin size={15}/>{location}</p>}
      </div>
      {table && <span className="table-indicator"><MapPin size={17}/> Mesa {table}</span>}
    </header>
    <main className="page-shell">
      <section id="carta" className="menu-section" aria-labelledby="menu-title">
        <h1 id="menu-title">La carta</h1>
        {restaurant.description && <p className="venue-description">{restaurant.description}</p>}
        {restaurant.hours && <p className="venue-hours"><Clock3 size={16}/><span>{restaurant.hours}</span></p>}
        <div className="search-box"><Search size={20}/><input ref={search} aria-label="Buscar en la carta" type="search" value={query} onChange={event => setQuery(event.target.value)} placeholder="Buscar pizza"/></div>
        <div className="filters customer-filters" aria-label="Categorías">
          {[{ id: 'all', name: 'Todos', dishes: [] }, ...categories].map(item => {
            const image = item.dishes.find(dish => dish.image)?.image;
            return <button className={!term && category === item.id ? 'selected' : ''} key={item.id} aria-pressed={!term && category === item.id} onClick={() => { setQuery(''); setCategory(item.id); }}>
              <span className="category-icon">{image ? <Photo src={image}/> : item.id === 'all' ? <LayoutGrid size={18}/> : <Pizza size={18}/>}</span>{item.name}
            </button>;
          })}
        </div>
        {visibleDishes.length ? <div className="dish-grid" key={term || category}>
            {visibleDishes.map(dish => <article className="dish-card cutout-card" key={dish.id}>
              <button className="dish-link" onClick={() => setDetail(dish)} aria-label={`Ver ${dish.name}`}>
                <div className="card-stage"><Photo className="cutout-photo" src={dish.image} placeholder={Pizza}/></div>
                <span className="card-caption"><strong>{dish.name}</strong><span className="price">{dish.variantes?.length > 0 ? 'Desde ' : ''}{money(precioDesde(dish))}</span></span>
              </button>
              <button className="icon add" aria-label={`Agregar ${dish.name}`} onClick={() => setDetail(dish)}><Plus size={19}/></button>
            </article>)}
          </div> : <p className="empty-menu" role="status">{term ? 'No encontramos resultados para esa búsqueda.' : 'La pizzería todavía no tiene productos disponibles.'}</p>}
      </section>
    </main>
    <footer className="footer page-shell">Tafu · Carta digital</footer>
    <nav className="mobile-dock" aria-label="Navegación principal">
      <a href="#carta" aria-label="Carta"><Pizza size={19}/></a>
      <button aria-label="Buscar pizza" onClick={() => search.current?.focus()}><Search size={20}/></button>
      <button onClick={() => showCheckout(true)}><ShoppingBag size={20}/>Mi pedido <span className="dock-count" key={count}>{count}</span></button>
    </nav>
    {notice && <div className="toast" role="status"><Check size={18}/>Agregado a tu pedido</div>}
    {detail && <ProductDetail dish={detail} cart={cart} add={(id, quantity) => {
      update(id, value => value + quantity); setDetail(null); setNotice({});
    }} close={() => setDetail(null)}/>}
    {checkout && <Checkout restaurant={restaurant} lines={lines} total={total} initialTable={table} close={() => showCheckout(false)} refresh={refresh}
      setQuantity={(id, value) => update(id, () => value)} clear={() => setCart({})}/>}
  </div>;
}
