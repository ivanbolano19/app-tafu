import './fotos.css';
import React, { useState } from 'react';
import { ImagePlus, X } from 'lucide-react';
import { api } from '../../compartido/api.js';

export default function PhotoInput({ image, onChange, type, busy, onBusy }) {
  const [error, setError] = useState('');
  const cutout = type === 'producto';

  async function upload(event) {
    const file = event.target.files?.[0];
    event.target.value = '';
    if (!file) return;
    if (file.size > 12 * 1024 * 1024) { setError('La foto debe pesar hasta 12 MB.'); return; }
    setError('');
    onBusy(true);
    try {
      const result = await api('/restaurante/fotos?tipo=' + type, { method: 'POST', file });
      onChange(result.image);
    } catch (problem) { setError(problem.message); }
    finally { onBusy(false); }
  }

  return <div className="photo-input">
    {image && <div className={cutout ? 'photo-preview cutout-preview' : 'photo-preview'}>
      <img src={image} alt={cutout ? 'Vista previa de la pizza sin fondo' : 'Vista previa de la foto del restaurante'}/>
    </div>}
    <div className="photo-actions">
      <label className="secondary file-button">
        <ImagePlus size={18}/>{busy ? (cutout ? 'Aislando la pizza…' : 'Procesando foto…') : image ? 'Cambiar foto' : cutout ? 'Subir foto de la pizza' : 'Subir foto'}
        <input className="visually-hidden" type="file" accept="image/jpeg,image/png,image/webp,image/avif" disabled={busy} onChange={upload}
          aria-label={cutout ? 'Foto de la pizza' : 'Foto del restaurante'}/>
      </label>
      {image && <button className="secondary" type="button" disabled={busy} onClick={() => { onChange(''); setError(''); }}><X size={18}/> Quitar</button>}
    </div>
    {cutout && <p className="muted">Usa una foto cenital con una sola pizza, entera y bien iluminada. Revisa el recorte antes de guardar. También puedes subir un PNG transparente.</p>}
    {error && <p className="error" role="alert">{error}</p>}
  </div>;
}
