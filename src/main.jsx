import React from 'react';
import { createRoot } from 'react-dom/client';
import './compartido/style.css';
import Directory from './cliente/directorio/Directory.jsx';
import Menu from './cliente/carta/Menu.jsx';
import Restaurant from './restaurante/Restaurant.jsx';

const path = window.location.pathname;
const menu = /^\/carta\/([a-z0-9-]+)\/?$/.exec(path);
const legacy = path === '/' && new URLSearchParams(window.location.search).get('restaurante');
const handle = menu?.[1] || (/^[a-z0-9-]+$/.test(legacy || '') ? legacy : '');

createRoot(document.getElementById('root')).render(
  handle ? <Menu slug={handle}/> : ['/restaurante', '/admin'].includes(path.replace(/\/$/, '')) ? <Restaurant/> : <Directory/>
);
