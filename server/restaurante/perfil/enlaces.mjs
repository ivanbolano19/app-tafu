import { networkInterfaces } from 'node:os';

import { publicAddress } from '../../compartido/security.mjs';
const configuredLan = process.env.TAFU_LAN === '1';

export function sharedAddresses(req) {
  if (publicAddress) return [publicAddress];
  const host = new URL('http://' + req.headers.host);
  if (!['localhost', '127.0.0.1', '[::1]'].includes(host.hostname)) return [(req.socket.encrypted ? 'https://' : 'http://') + host.host];
  if (!configuredLan) return [];
  return [...new Set(Object.values(networkInterfaces()).flat().filter(device => device.family === 'IPv4' && !device.internal && !device.address.startsWith('169.254.'))
    .map(device => `http://${device.address}${host.port ? ':' + host.port : ''}`))];
}
