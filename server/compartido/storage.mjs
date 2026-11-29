import { existsSync, mkdirSync, readFileSync, renameSync, writeFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

export const project = fileURLToPath(new URL('../../', import.meta.url));
export const dataFile = resolve(process.env.TAFU_DATA_FILE || resolve(project, '.tafu', 'data-v2.json'));
export const dataDirectory = dirname(dataFile);
export const uploads = resolve(dataDirectory, 'uploads');

export function openStorage() {
  let data = existsSync(dataFile)
    ? JSON.parse(readFileSync(dataFile, 'utf8'))
    : { restaurants: [], orders: [] };

  return {
    read: () => data,
    save(next) {
      mkdirSync(dataDirectory, { recursive: true });
      const temporary = dataFile + '.tmp';
      writeFileSync(temporary, JSON.stringify(next, null, 2), { mode: 0o600 });
      renameSync(temporary, dataFile);
      data = next;
    }
  };
}
