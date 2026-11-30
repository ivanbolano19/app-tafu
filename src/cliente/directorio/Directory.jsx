import React, { useEffect, useState } from 'react';
import { MapPin, Search, Store, Utensils } from 'lucide-react';
import { api, clean } from '../../compartido/api.js';
import { Brand, Photo } from '../../compartido/ui.jsx';
import './directory.css';

export default function Directory() {
  const [cards, setCards] = useState(null);
  const [query, setQuery] = useState('');
  const [error, setError] = useState('');

  useEffect(() => {
    const controller = new AbortController();
    api('/cartas', { signal: controller.signal }).then(setCards)
      .catch(problem => { if (problem.name !== 'AbortError') setError(problem.message); });
    return () => controller.abort();
  }, []);

  const term = clean(query);
  const matches = cards?.filter(item => clean([item.name, item.location, item.city, item.description].join(' ')).includes(term));
  return <>
    <header className="site-header page-shell"><Brand/><a className="secondary restaurant-entry" href="/restaurante"><Store size={17}/> Soy restaurante</a></header>
    <main className="page-shell">
      <section className="directory-header">
        <h1>Explora pizzerías</h1>
        <div className="search-box"><Search size={20}/><input aria-label="Buscar pizzerías" type="search" value={query} onChange={event => setQuery(event.target.value)} placeholder="Nombre o ubicación"/></div>
      </section>
      {error && <p className="error" role="alert">{error}</p>}
      {!cards && !error && <p role="status">Cargando cartas…</p>}
      {matches?.length > 0 && <div className="directory-grid">{matches.map(item => <a className="directory-card" key={item.slug} href={'/carta/' + item.slug}>
        <div className="directory-media"><Photo src={item.image}/></div>
        <div className="directory-card-content">
          <h2>{item.name}</h2>
          {(item.location || item.city) && <p className="directory-location"><MapPin size={15}/>{[item.location, item.city].filter(Boolean).join(' · ')}</p>}
          {item.description && <p>{item.description}</p>}
          <span className="directory-link">Ver carta</span>
        </div>
      </a>)}</div>}
      {matches?.length === 0 && <div className="admin-empty directory-empty"><Utensils size={27}/><p>{cards.length ? 'No hay cartas con esa búsqueda.' : 'Todavía no hay pizzerías con carta publicada.'}</p></div>}
      <section className="directory-business">
        <div><h2>Área de restaurantes</h2><p>Gestiona tu carta, tus pedidos y tu caja.</p></div>
        <a className="secondary" href="/restaurante">Entrar al panel</a>
        <a className="primary restaurant-entry" href="/restaurante?registro=1">Registrar restaurante</a>
      </section>
    </main>
  </>;
}
