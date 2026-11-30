import './perfil.css';
import React, { useEffect, useMemo, useState } from 'react';
import { Clock3, Download, ExternalLink, Link2, MapPin, MessageCircle, QrCode, ReceiptText, Save, Store } from 'lucide-react';
import QRCode from 'qrcode';
import PhotoInput from '../catalogo/PhotoInput.jsx';
import Billing from '../pos/Billing.jsx';

function ShareLinks({ restaurant, links }) {
  const [selectedBase, setBase] = useState('');
  const base = links.includes(selectedBase) ? selectedBase : links[0];
  const [table, setTable] = useState('');
  const [image, setImage] = useState('');
  const [copied, setCopied] = useState('');
  const [error, setError] = useState('');
  const path = '/carta/' + restaurant.slug;
  const url = useMemo(() => {
    if (!base) return '';
    const link = new URL(path, base);
    if (table.trim()) link.searchParams.set('mesa', table.trim());
    else link.searchParams.set('origen', 'qr');
    return link.href;
  }, [base, path, table]);
  const general = base ? new URL(path, base).href : '';
  const published = restaurant.published;
  const validTable = !table.trim() || /^[\p{L}\p{N}][\p{L}\p{N} -]{0,11}$/u.test(table.trim());

  useEffect(() => {
    let active = true;
    setImage('');
    setError('');
    if (published && url && validTable) QRCode.toDataURL(url, { width: 450, margin: 4, errorCorrectionLevel: 'M' })
      .then(result => { if (active) setImage(result); })
      .catch(() => { if (active) setError('No pudimos generar el QR.'); });
    return () => { active = false; };
  }, [url, published, validTable]);

  async function copy(text, label, event) {
    const input = event.currentTarget.closest('.share-entry').querySelector('input[readonly]');
    try { await navigator.clipboard.writeText(text); }
    catch {
      input.focus();
      input.select();
      if (!document.execCommand('copy')) { setCopied('Selecciona y copia el enlace.'); return; }
    }
    setCopied(label);
  }

  return <section className="admin-card settings share-card">
    <h2><QrCode size={23}/> QR y enlaces</h2>
    {!published ? <p className="muted">Publica la carta para generar el QR y compartir el enlace.</p> : <>
      <a className="secondary" href={path}><ExternalLink size={17}/> Abrir carta en este equipo</a>
      {!base ? <p className="muted">Abre Tafu en modo Wi-Fi o configura una dirección pública para crear enlaces que funcionen en otros dispositivos.</p> : <>
        {links.length > 1 && <label>Dirección de la carta<select value={base} onChange={event => { setBase(event.target.value); setCopied(''); }}>{links.map(link => <option key={link}>{link}</option>)}</select></label>}
        {/^http:\/\/(?:10\.|172\.(?:1[6-9]|2\d|3[01])\.|192\.168\.)/.test(base) && <p className="muted">Este enlace funciona en la misma red Wi-Fi que este equipo.</p>}
        <div className="share-entry">
          <label>Enlace general para WhatsApp<input readOnly value={general} onFocus={event => event.target.select()}/></label>
          <div className="form-actions">
            <button className="secondary" onClick={event => copy(general, 'Enlace general copiado.', event)}><Link2 size={16}/> Copiar enlace</button>
            <a className="secondary" href={'https://wa.me/?text=' + encodeURIComponent('Esta es nuestra carta: ' + general)}><MessageCircle size={17}/> Compartir</a>
          </div>
        </div>
        <div className="share-entry">
          <label>Mesa para el QR<input value={table} maxLength="12" placeholder="Vacío para un QR general" onChange={event => { setTable(event.target.value); setCopied(''); }}/></label>
          {!validTable && <p className="error" role="alert">Escribe un número o nombre de mesa válido.</p>}
          {table.trim() && validTable && <><label>Enlace de mesa<input readOnly value={url} onFocus={event => event.target.select()}/></label>
            <button className="secondary" onClick={event => copy(url, 'Enlace de mesa copiado.', event)}>Copiar enlace de mesa</button></>}
          {image && <div className="share-qr">
            <img src={image} alt={table.trim() ? 'Código QR para la mesa ' + table.trim() : 'Código QR general de la carta'}/>
            <a className="primary" href={image} download={restaurant.slug + (table.trim() ? '-mesa-' + table.trim() : '-carta') + '-qr.png'}><Download size={17}/> Descargar QR</a>
          </div>}
        </div>
        {copied && <p className="saved" role="status">{copied}</p>}
        {error && <p className="error" role="alert">{error}</p>}
      </>}
    </>}
  </section>;
}

export default function Profile({ restaurant, links, busy, mutate }) {
  const [form, setForm] = useState(restaurant);
  const [uploading, setUploading] = useState(false);
  const [tab, setTab] = useState('local');
  const bind = key => ({ value: form[key] ?? '', onChange: event => setForm(old => ({ ...old, [key]: event.target.value })) });
  const toggle = key => ({ checked: form[key], onChange: event => setForm(old => ({ ...old, [key]: event.target.checked })) });
  const canPublish = restaurant.dishes.some(dish => dish.available);
  const address = [form.location, form.city].filter(Boolean).join(' · ');

  return <>
    <div className="filters pos-nav" aria-label="Configuración del restaurante">
      <button className={tab === 'local' ? 'selected' : ''} aria-pressed={tab === 'local'} onClick={() => setTab('local')}><Store size={17}/> Datos y carta</button>
      <button className={tab === 'facturacion' ? 'selected' : ''} aria-pressed={tab === 'facturacion'} onClick={() => setTab('facturacion')}><ReceiptText size={17}/> Facturación y caja</button>
      <button className={tab === 'enlaces' ? 'selected' : ''} aria-pressed={tab === 'enlaces'} onClick={() => setTab('enlaces')}><QrCode size={17}/> QR y enlaces</button>
    </div>
    {tab === 'facturacion' && <Billing restaurant={restaurant} busy={busy} mutate={mutate}/>}
    {tab === 'enlaces' && <div className="profile-sharing panel-enter"><ShareLinks restaurant={restaurant} links={links}/></div>}
    {tab === 'local' && <div className="editor-layout panel-enter">
      <section className="admin-card settings">
        <form onSubmit={async event => {
          event.preventDefault();
          if (busy || uploading) return;
          const { name, location, city, hours, description, image, whatsapp, delivery, published } = form;
          const updated = await mutate('/perfil', 'PUT', { name, location, city, hours, description, image, whatsapp, delivery, published });
          if (updated) setForm(updated);
        }}>
          <h2>Perfil del restaurante</h2>
          <fieldset className="settings-group">
            <legend>Información pública</legend>
            <label>Nombre del local<input required maxLength="80" {...bind('name')}/></label>
            <div className="pos-form-grid">
              <label>Dirección o ubicación<input maxLength="100" {...bind('location')}/></label>
              <label>Ciudad o municipio<input maxLength="90" {...bind('city')}/></label>
            </div>
            <label>Horarios de atención<textarea rows="2" maxLength="220" placeholder="Lun a sáb, 12:00 m. a 9:00 p. m." {...bind('hours')}/></label>
            <label>Descripción del local<textarea rows="3" maxLength="220" {...bind('description')}/></label>
            <PhotoInput type="perfil" image={form.image} busy={uploading} onBusy={setUploading} onChange={image => setForm(old => ({ ...old, image }))}/>
          </fieldset>
          <fieldset className="settings-group">
            <legend>Pedidos y publicación</legend>
            <label>WhatsApp con indicativo<input type="tel" placeholder="+57 3XX XXX XXXX" maxLength="27" required={form.delivery} {...bind('whatsapp')}/></label>
            <label className="pos-check"><input type="checkbox" {...toggle('delivery')}/>Habilitar pedidos a domicilio por WhatsApp</label>
            <label className="pos-check"><input type="checkbox" disabled={!canPublish && !form.published} {...toggle('published')}/>Publicar la carta</label>
            {!canPublish && !form.published && <p className="muted">Agrega al menos un producto visible en Catálogo para publicar.</p>}
          </fieldset>
          <button className="primary" disabled={busy || uploading || (form.published && !canPublish)}><Save size={17}/> Guardar perfil</button>
        </form>
      </section>
      <section className="admin-card profile-preview">
        <h2>Vista previa de la carta</h2>
        {form.image && <img className="profile-preview-image" src={form.image} alt="Imagen del restaurante en la carta"/>}
        <h3>{form.name || 'Nombre del restaurante'}</h3>
        {address && <p><MapPin size={17}/><span>{address}</span></p>}
        {form.description && <p>{form.description}</p>}
        {form.hours && <p><Clock3 size={17}/><span>{form.hours}</span></p>}
        <span className={'status' + (restaurant.published ? ' listo' : '')}>{restaurant.published ? 'Carta publicada' : 'Carta sin publicar'}</span>
      </section>
    </div>}
  </>;
}
