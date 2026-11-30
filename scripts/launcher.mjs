import { spawn } from 'node:child_process';
import { createHash } from 'node:crypto';
import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { setTimeout as wait } from 'node:timers/promises';

const isWin = process.platform === 'win32';
const isMac = process.platform === 'darwin';
const isCodespace = process.env.CODESPACES === 'true';
const port = Number(process.env.PORT || 4180);
const host = process.env.HOST || (isCodespace ? '0.0.0.0' : '127.0.0.1');
const base = process.env.TAFU_OPEN_URL || `http://127.0.0.1:${port}`;
const openTarget = base;
const noOpen = process.argv.includes('--no-open');

async function healthy() {
  try {
    const response = await fetch(base + '/api/health', { signal: AbortSignal.timeout(1200) });
    return response.ok && (await response.json()).version === 3;
  } catch { return false; }
}

function launch(command, args, extraEnv = {}) {
  return spawn(command, args, {
    stdio: 'inherit',
    windowsHide: true,
    env: { ...process.env, ...extraEnv }
  });
}

function runNpm(args) {
  const env = { ONNXRUNTIME_NODE_INSTALL_CUDA: 'skip' };
  return isWin
    ? launch(process.env.ComSpec || 'cmd.exe', ['/d', '/c', 'npm.cmd', ...args], env)
    : launch('npm', args, env);
}

function waitForExit(child) {
  return new Promise(resolve => {
    child.once('exit', code => resolve(code ?? 1));
    child.once('error', error => { console.error(error.message); resolve(1); });
  });
}

function open() {
  if (noOpen) return;
  let child;
  if (isWin) {
    child = spawn(process.env.ComSpec || 'cmd.exe', ['/d', '/c', 'start', '', openTarget], { windowsHide: true, stdio: 'ignore' });
  } else if (process.env.BROWSER && process.env.BROWSER.toLowerCase() !== 'none') {
    child = spawn(process.env.BROWSER, [openTarget], { stdio: 'ignore', detached: true });
    child.unref();
  } else if (isMac) {
    child = spawn('open', [openTarget], { stdio: 'ignore', detached: true });
    child.unref();
  } else {
    child = spawn('xdg-open', [openTarget], { stdio: 'ignore', detached: true });
    child.unref();
  }
  child.once('error', () => console.log('Abre Tafu manualmente en ' + openTarget));
}

async function main() {
  if (await healthy()) { open(); console.log('Tafu ya está activo en ' + base); return 0; }
  const lock = createHash('sha256').update(readFileSync('package-lock.json')).digest('hex');
  const marker = '.tafu/npm-lock.sha256';
  const viteBin = isWin ? 'node_modules/.bin/vite.cmd' : 'node_modules/.bin/vite';
  if (!existsSync(viteBin) || (existsSync(marker) && readFileSync(marker, 'utf8').trim() !== lock)) {
    if (await waitForExit(runNpm(['ci']))) return 1;
  }
  mkdirSync('.tafu', { recursive: true });
  writeFileSync(marker, lock);
  if (await waitForExit(runNpm(['run', 'build']))) return 1;
  const server = launch(process.execPath, ['server.mjs'], { HOST: host, PORT: String(port) });
  const stopServer = () => { if (server.exitCode === null) server.kill(); };
  process.once('SIGINT', stopServer);
  process.once('SIGTERM', stopServer);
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
