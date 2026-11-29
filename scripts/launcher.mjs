import { spawn } from 'node:child_process';
import { createHash } from 'node:crypto';
import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { setTimeout as wait } from 'node:timers/promises';

const base = process.env.TAFU_OPEN_URL || 'http://127.0.0.1:4180';
const noOpen = process.argv.includes('--no-open');

async function healthy() {
  try {
    const response = await fetch(base + '/api/health', { signal: AbortSignal.timeout(1200) });
    return response.ok && (await response.json()).version === 3;
  } catch { return false; }
}

function launch(command, args) {
  return spawn(command, args, { stdio: 'inherit', windowsHide: true });
}

function waitForExit(child) {
  return new Promise(resolve => {
    child.once('exit', code => resolve(code ?? 1));
    child.once('error', error => { console.error(error.message); resolve(1); });
  });
}

function open() {
  if (!noOpen) spawn(process.env.ComSpec || 'cmd.exe', ['/d', '/c', 'start', '', base], { windowsHide: true, stdio: 'ignore' })
    .once('error', () => console.log(base));
}

async function main() {
  if (await healthy()) { open(); console.log('Tafu ya está activo en ' + base); return; }
  const lock = createHash('sha256').update(readFileSync('package-lock.json')).digest('hex');
  const marker = '.tafu/npm-lock.sha256';
  const npm = args => launch(process.env.ComSpec || 'cmd.exe', ['/d', '/c', 'npm.cmd', ...args]);
  if (!existsSync('node_modules/.bin/vite.cmd') || !existsSync(marker) || readFileSync(marker, 'utf8') !== lock) {
    if (await waitForExit(npm(['ci']))) return 1;
    mkdirSync('.tafu', { recursive: true });
    writeFileSync(marker, lock);
  }
  if (await waitForExit(npm(['run', 'build']))) return 1;
  const server = launch(process.execPath, ['server.mjs']);
  const exit = waitForExit(server);
  for (let tries = 0; tries < 50 && server.exitCode === null; tries++) {
    if (await healthy()) {
      console.log('Abre Tafu en ' + base);
      open();
      return exit;
    }
    await wait(250);
  }
  console.error('El servidor no respondió en ' + base);
  server.kill();
  return 1;
}

process.exitCode = await main();
