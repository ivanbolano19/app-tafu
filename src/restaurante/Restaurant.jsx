import './panel.css';
import Pos from './pos/Pos.jsx';
import Access from './acceso/Access.jsx';
import React, { useEffect, useState } from 'react';
import { ClipboardList, ReceiptText, RefreshCw, Store, Users, Utensils } from 'lucide-react';
import { api } from '../compartido/api.js';
import { Brand } from '../compartido/ui.jsx';
import Catalog from './catalogo/Catalog.jsx';
import Profile from './perfil/Profile.jsx';
import { Contacts, Orders } from './crm/CRM.jsx';

const tabs = [
  ['pedidos', 'Pedidos', ClipboardList], ['clientes', 'Clientes', Users],
  ['catalogo', 'Catálogo', Utensils], ['pos', 'Punto de venta', ReceiptText], ['perfil', 'Perfil y QR', Store]
];

export default function Restaurant() {
  const [data, setData] = useState(null);
  const [access, setAccess] = useState('loading');
  const [tab, setTab] = useState('pedidos');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const [notice, setNotice] = useState('');

  async function refresh(signal) {
    try { setData(await api('/restaurante/panel', { signal })); setAccess('ready'); }
    catch (problem) {
      if (problem.name === 'AbortError') return;
      if (problem.status === 401) { setData(null); setAccess('login'); }
      else { setError(problem.message); setAccess(previous => previous === 'ready' ? 'ready' : 'retry'); }
    }
  }

  useEffect(() => {
    const controller = new AbortController();
    refresh(controller.signal);
    return () => controller.abort();
  }, []);

  useEffect(() => {
    if (busy || access !== 'ready' || !['pedidos', 'clientes', 'pos'].includes(tab)) return;
    const controller = new AbortController();
    const timer = setInterval(() => refresh(controller.signal), 8000);
    return () => { clearInterval(timer); controller.abort(); };
  }, [access, tab, busy]);

  async function run(action) {
    if (busy) return;
    setBusy(true);
    setError('');
    setNotice('');
    try { return await action(); }
    catch (problem) {
      setError(problem.message);
      if (access === 'ready' && problem.status === 401) { setData(null); setAccess('login'); }
      if (access === 'ready' && problem.status === 409) await refresh();
    } finally { setBusy(false); }
  }

  function mutate(path, method, payload) {
    return run(async () => {
      const result = await api('/restaurante' + path, { method, data: payload });
      await refresh();
      setNotice('Cambios guardados.');
      return result;
    });
  }

  const restaurant = data?.restaurant;
  return <>
    <div className="restaurant-header"><header className="site-header page-shell"><Brand/>
      {restaurant && <button className="secondary" onClick={() => run(async () => {
        await api('/restaurante/sesion', { method: 'DELETE' });
        setData(null); setAccess('login'); setTab('pedidos');
      })}>Salir</button>}
    </header></div>
    <main className="page-shell admin">
      {error && <p className="error" role="alert">{error}</p>}
      {notice && <p className="saved" role="status">{notice}</p>}
      {access === 'loading' && <p role="status">Abriendo el panel…</p>}
      {access === 'retry' && <button className="primary" onClick={() => run(() => refresh())}>Reintentar</button>}
      {access === 'login' && <Access busy={busy} run={(register, values) => run(async () => {
        await api('/restaurante/' + (register ? 'registro' : 'sesion'), { method: 'POST', data: values });
        if (register) setTab('catalogo');
        await refresh();
      })}/>}
      {restaurant && <>
        <div className="admin-heading">
          <h1>{restaurant.name}</h1>
          <span className={`status ${restaurant.published ? 'listo' : ''}`}>{restaurant.published ? 'Carta publicada' : 'Carta en borrador'}</span>
        </div>
        {!restaurant.published && <p className="muted section-note">Agrega una categoría y un producto visible. Luego publica la carta en Perfil y QR.</p>}
        <div className="admin-tabs section-bar">
          <div className="filters" aria-label="Secciones del restaurante">
            {tabs.map(([id, name, Icon]) => <button key={id} className={tab === id ? 'selected' : ''} aria-pressed={tab === id} onClick={() => {
              setTab(id); setError(''); setNotice('');
            }}><Icon size={18}/> {name}</button>)}
          </div>
          {tab === 'pedidos' && <button className="icon plain" aria-label="Actualizar pedidos" onClick={() => run(() => refresh())} disabled={busy}><RefreshCw size={20}/></button>}
        </div>
        {tab === 'pedidos' && <Orders orders={data.orders} mutate={mutate} busy={busy}/>}
        {tab === 'clientes' && <Contacts contacts={data.contacts}/>}
        {tab === 'catalogo' && <Catalog restaurant={restaurant} busy={busy} mutate={mutate}/>}
        {tab === 'pos' && <Pos restaurant={restaurant} orders={data.orders} busy={busy} mutationError={error} mutate={mutate}/>}
        {tab === 'perfil' && <Profile restaurant={restaurant} links={data.links} busy={busy} mutate={mutate}/>}
      </>}
    </main>
  </>;
}
