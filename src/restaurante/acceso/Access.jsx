import './acceso.css';
import React, { useState } from 'react';
import { LockKeyhole, Store } from 'lucide-react';
import { slug } from '../../compartido/api.js';

export default function Access({ busy, run }) {
  const [register, setRegister] = useState(new URLSearchParams(window.location.search).has('registro'));
  const [form, setForm] = useState({ name: '', slug: '', email: '', password: '' });
  const bind = key => ({ value: form[key], onChange: event => setForm(old => ({ ...old, [key]: event.target.value })) });

  return <form className="admin-card login" onSubmit={event => {
    event.preventDefault();
    run(register, { ...form, slug: slug(form.slug || form.name) });
  }}>
    {register ? <Store size={28}/> : <LockKeyhole size={28}/>}
    <h1>{register ? 'Registra tu restaurante' : 'Panel del restaurante'}</h1>
    {register && <>
      <label>Nombre del restaurante<input required maxLength="80" autoComplete="organization" {...bind('name')}/></label>
      <label>Nombre para el enlace<input placeholder={slug(form.name) || 'mi-restaurante'} maxLength="65" {...bind('slug')}/></label>
      {(form.slug || form.name) && <p className="muted">/carta/{slug(form.slug || form.name)}</p>}
    </>}
    <label>Correo<input type="email" required maxLength="160" autoComplete="username" {...bind('email')}/></label>
    <label>Contraseña<input type="password" required minLength={register ? 10 : undefined} maxLength="128" autoComplete={register ? 'new-password' : 'current-password'} {...bind('password')}/></label>
    {register && <p className="muted">Usa al menos 10 caracteres.</p>}
    <button className="primary full" disabled={busy}>{register ? 'Crear restaurante' : 'Entrar'}</button>
    <button className="secondary full" type="button" disabled={busy} onClick={() => setRegister(!register)}>{register ? 'Ya tengo una cuenta' : 'Registrar mi restaurante'}</button>
  </form>;
}
