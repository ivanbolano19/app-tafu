import { networkInterfaces } from 'node:os';

export const publicAddress = process.env.TAFU_PUBLIC_URL ? new URL(process.env.TAFU_PUBLIC_URL).origin : '';
const configuredLan = process.env.TAFU_LAN === '1';

export function sharedAddresses(req) {
  const host = new URL('http://' + req.headers.host);
  if (publicAddress) return [publicAddress];
  if (!['localhost', '127.0.0.1', '[::1]'].includes(host.hostname)) return [(req.socket.encrypted ? 'https://' : 'http://') + host.host];
  if (!configuredLan) return [];
  return [...new Set(Object.values(networkInterfaces()).flat().filter(device => device.family === 'IPv4' && !device.internal && !device.address.startsWith('169.254.'))
    .map(device => `http://${device.address}${host.port ? ':' + host.port : ''}`))];
}
