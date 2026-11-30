import React, { useEffect, useRef } from 'react';
import { ArrowLeft, Minus, Plus, Soup, X } from 'lucide-react';

export function Brand() {
  return <a className="brand" href="/" aria-label="Tafu, carta digital"><strong>Tafu</strong><small>Carta digital</small></a>;
}

export function Photo({ src, alt = '', className = '', placeholder: Placeholder = Soup }) {
  return src ? <img className={className} src={src} alt={alt} decoding="async"/> :
    <span className={`photo-placeholder ${className}`} aria-hidden="true"><Placeholder /></span>;
}

export function Stepper({ value, min, max = 20, onChange, label, disabled }) {
  return <div className="stepper" role="group" aria-label={`Cantidad de ${label}`}>
    <button type="button" disabled={disabled || value <= min} aria-label={`Quitar una unidad de ${label}`} onClick={() => onChange(value - 1)}><Minus size={16}/></button>
    <output aria-live="polite">{value}</output>
    <button type="button" disabled={disabled || value >= max} aria-label={`Añadir una unidad de ${label}`} onClick={() => onChange(value + 1)}><Plus size={16}/></button>
  </div>;
}

export function Modal({ title, children, onClose, kind, toolbarTitle, onBack }) {
  const ref = useRef(null);
  useEffect(() => {
    const dialog = ref.current;
    dialog.showModal();
    document.body.classList.add('has-modal');
    return () => {
      dialog.close();
      document.body.classList.remove('has-modal');
    };
  }, []);
  return <dialog ref={ref} className={`modal ${kind}`} aria-label={title}
    onCancel={event => { event.preventDefault(); onClose(); }}
    onClick={event => {
      if (event.target !== event.currentTarget) return;
      const box = event.currentTarget.getBoundingClientRect();
      if (event.clientX < box.left || event.clientX > box.right || event.clientY < box.top || event.clientY > box.bottom) onClose();
    }}>
    <div className="modal-toolbar">
      {onBack && <button type="button" className="icon plain" aria-label="Volver" onClick={onBack}><ArrowLeft size={21}/></button>}
      {toolbarTitle ? <strong className="modal-toolbar-title">{toolbarTitle}</strong> : <Brand/>}
      <button type="button" className="icon plain" aria-label="Cerrar" onClick={onClose} autoFocus><X size={23}/></button>
    </div>
    {children}
  </dialog>;
}
