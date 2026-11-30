import { spawn } from 'node:child_process';
import { createHash } from 'node:crypto';
import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';

const isWin = process.platform === 'win32';
const viteBin = isWin ? 'node_modules/.bin/vite.cmd' : 'node_modules/.bin/vite';
const marker = '.tafu/npm-lock.sha256';

function checkNodeVersion() {
  const [major, minor] = process.versions.node.split('.').map(Number);
  if (major < 22 || (major === 22 && minor < 12)) {
    console.error(`Tafu requiere Node.js 22.12 o superior (actual: ${process.versions.node}).`);
    return false;
  }
  return true;
}

function runNpmCi() {
  const env = { ...process.env, ONNXRUNTIME_NODE_INSTALL_CUDA: 'skip' };
  const child = isWin
    ? spawn(process.env.ComSpec || 'cmd.exe', ['/d', '/c', 'npm.cmd', 'ci'], { stdio: 'inherit', windowsHide: true, env })
    : spawn('npm', ['ci'], { stdio: 'inherit', env });
  return new Promise(resolve => {
    child.once('exit', code => resolve(code ?? 1));
    child.once('error', error => { console.error(error.message); resolve(1); });
  });
}

async function main() {
  if (!checkNodeVersion()) return 1;
  const lock = createHash('sha256').update(readFileSync('package-lock.json')).digest('hex');
  const hasDeps = existsSync(viteBin);
  const hasMarker = existsSync(marker);
  const markerMatches = hasMarker && readFileSync(marker, 'utf8').trim() === lock;

  if (!hasDeps || (hasMarker && !markerMatches)) {
    console.log('Instalando dependencias de Tafu (npm ci)...');
    const code = await runNpmCi();
    if (code !== 0) return code;
  }

  if (!markerMatches) {
    mkdirSync('.tafu', { recursive: true });
    writeFileSync(marker, lock);
  }
  return 0;
}

process.exitCode = await main();
