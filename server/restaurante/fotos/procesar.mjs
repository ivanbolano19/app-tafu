import { createHash, randomBytes } from 'node:crypto';
import { mkdir, readFile, writeFile, rename } from 'node:fs/promises';
import { resolve } from 'node:path';
import sharp from 'sharp';
import { dataDirectory } from '../../compartido/storage.mjs';
import { fail } from '../../compartido/http.mjs';

const side = 320;
const modelHash = '309c8469258dda742793dce0ebea8e6dd393174f89934733ecc8b14c76f4ddd8';
const modelUrl = 'https://github.com/danielgatis/rembg/releases/download/v0.0.0/u2netp.onnx';
const modelDirectory = process.env.TAFU_MODEL_DIR || resolve(dataDirectory, 'models');
const modelPath = resolve(modelDirectory, 'u2netp.onnx');
let model;
let processing = 0;

function validModel(buffer) {
  return createHash('sha256').update(buffer).digest('hex') === modelHash;
}

export async function prepareModel() {
  try { if (validModel(await readFile(modelPath))) return modelPath; }
  catch (error) { if (error.code !== 'ENOENT') throw error; }
  const result = await fetch(modelUrl, { signal: AbortSignal.timeout(60_000) });
  if (!result.ok) throw new Error('No se pudo descargar U²-Net.');
  const buffer = Buffer.from(await result.arrayBuffer());
  if (!validModel(buffer)) throw new Error('El archivo de U²-Net no coincide con la suma esperada.');
  await mkdir(modelDirectory, { recursive: true });
  const temporary = modelPath + '.' + randomBytes(5).toString('hex') + '.tmp';
  await writeFile(temporary, buffer);
  await rename(temporary, modelPath);
  return modelPath;
}

async function openModel() {
  const ort = await import('onnxruntime-node');
  const session = await ort.InferenceSession.create(await prepareModel(), { intraOpNumThreads: 2, interOpNumThreads: 1 });
  return { ort, session };
}

function bounds(alpha, width, height) {
  let left = width, top = height, right = -1, bottom = -1;
  for (let y = 0; y < height; y++) {
    for (let x = 0; x < width; x++) {
      if (alpha[y * width + x] < 40) continue;
      left = Math.min(left, x);
      top = Math.min(top, y);
      right = Math.max(right, x);
      bottom = Math.max(bottom, y);
    }
  }
  if (right < left || bottom < top) fail(422, 'No se encontró un plato claro en la foto. Intenta con otra imagen o un PNG transparente.');
  const margin = Math.max(2, Math.round(Math.max(right - left, bottom - top) * .045));
  left = Math.max(0, left - margin);
  top = Math.max(0, top - margin);
  return { left, top, width: Math.min(width - left, right - left + margin + 1), height: Math.min(height - top, bottom - top + margin + 1) };
}

// Pick the strongest connected subject, then keep its feathered edge.
export function mainSubject(probability, width, height) {
  const visited = new Uint8Array(probability.length);
  const queue = new Int32Array(probability.length);
  let best = [];
  let bestScore = 0;

  function fill(seed, threshold, length = 1) {
    queue[0] = seed;
    visited[seed] = 1;
    for (let head = 0; head < length; head++) {
      const current = queue[head];
      const x = current % width;
      const neighbors = [x > 0 ? current - 1 : -1, x + 1 < width ? current + 1 : -1, current - width, current + width];
      for (const next of neighbors) {
        if (next < 0 || next >= probability.length || visited[next] || probability[next] < threshold) continue;
        visited[next] = 1;
        queue[length++] = next;
      }
    }
    return length;
  }

  for (let seed = 0; seed < probability.length; seed++) {
    if (visited[seed] || probability[seed] < .38) continue;
    const size = fill(seed, .38);
    let score = 0;
    for (let i = 0; i < size; i++) {
      const index = queue[i];
      const dx = (index % width + .5) / width - .5;
      const dy = (Math.floor(index / width) + .5) / height - .5;
      score += probability[index] * (1 - .5 * (dx * dx + dy * dy));
    }
    if (score > bestScore) {
      bestScore = score;
      best = queue.slice(0, size);
    }
  }
  if (best.length < probability.length * .008) fail(422, 'No se encontró una pizza clara. Usa una foto bien iluminada con una sola pizza en el centro.');

  visited.fill(0);
  queue.set(best);
  for (const pixel of best) visited[pixel] = 1;
  const size = fill(best[0], .12, best.length);
  const alpha = Buffer.alloc(probability.length);
  for (let i = 0; i < size; i++) {
    const index = queue[i];
    alpha[index] = Math.round(255 * Math.min(1, (probability[index] - .12) / .8));
  }
  return alpha;
}

async function removeBackground(source) {
  const metadata = await sharp(source).metadata();
  const { width, height } = metadata;
  let alpha;
  if (metadata.hasAlpha) {
    const channel = await sharp(source).extractChannel('alpha').raw().toBuffer();
    if (channel.some(value => value < 48)) alpha = channel;
  }
  if (!alpha) {
    model ||= openModel().catch(error => { model = undefined; throw error; });
    const { ort, session } = await model;
    const pixelCount = side * side;
    const scaled = Math.min(side / width, side / height);
    const modelWidth = Math.max(1, Math.round(width * scaled));
    const modelHeight = Math.max(1, Math.round(height * scaled));
    const left = Math.floor((side - modelWidth) / 2);
    const top = Math.floor((side - modelHeight) / 2);
    const rgb = await sharp(source).removeAlpha().resize(modelWidth, modelHeight, { fit: 'fill' })
      .extend({ left, top, right: side - modelWidth - left, bottom: side - modelHeight - top, extendWith: 'mirror' }).raw().toBuffer();
    const tensor = new Float32Array(pixelCount * 3);
    const mean = [.485, .456, .406];
    const std = [.229, .224, .225];
    for (let channel = 0; channel < 3; channel++) {
      for (let i = 0; i < pixelCount; i++) tensor[channel * pixelCount + i] = (rgb[i * 3 + channel] / 255 - mean[channel]) / std[channel];
    }
    const output = await session.run({ [session.inputNames[0]]: new ort.Tensor('float32', tensor, [1, 3, side, side]) });
    const mask = output[session.outputNames[0]].data;
    let min = Infinity, max = -Infinity;
    for (const value of mask) { min = Math.min(min, value); max = Math.max(max, value); }
    if (max - min < .04) fail(422, 'No se pudo distinguir el plato del fondo. Intenta con una foto más clara.');
    const subject = new Float32Array(modelWidth * modelHeight);
    for (let y = 0; y < modelHeight; y++) {
      for (let x = 0; x < modelWidth; x++) {
        subject[y * modelWidth + x] = (mask[(y + top) * side + x + left] - min) / (max - min);
      }
    }
    const pixels = mainSubject(subject, modelWidth, modelHeight);
    alpha = await sharp(pixels, { raw: { width: modelWidth, height: modelHeight, channels: 1 } }).resize(width, height, { fit: 'fill' })
      .toColourspace('b-w').raw().toBuffer();
  }
  const crop = bounds(alpha, width, height);
  const rgb = await sharp(source).removeAlpha().raw().toBuffer();
  const rgba = Buffer.alloc(width * height * 4);
  for (let i = 0; i < alpha.length; i++) {
    rgba[i * 4] = rgb[i * 3];
    rgba[i * 4 + 1] = rgb[i * 3 + 1];
    rgba[i * 4 + 2] = rgb[i * 3 + 2];
    rgba[i * 4 + 3] = alpha[i];
  }
  const subject = await sharp(rgba, { raw: { width, height, channels: 4 } }).extract(crop).png().toBuffer();
  const transparent = { r: 0, g: 0, b: 0, alpha: 0 };
  return sharp(subject).resize(896, 896, { fit: 'contain', background: transparent })
    .extend({ top: 32, right: 32, bottom: 32, left: 32, background: transparent }).webp({ quality: 92, alphaQuality: 100 }).toBuffer();
}

export async function savePhoto(media, owner, input, cutout) {
  if (processing >= 3) fail(429, 'Hay fotos procesándose. Intenta en unos segundos.');
  processing++;
  try {
    const file = sharp(input, { limitInputPixels: 40_000_000, failOn: 'error' });
    let metadata;
    try { metadata = await file.metadata(); }
    catch { fail(400, 'Sube un archivo JPG, PNG, WebP o AVIF válido.'); }
    if (!['jpeg', 'png', 'webp', 'heif'].includes(metadata.format) || (metadata.pages || 1) !== 1) fail(400, 'Usa una foto JPG, PNG, WebP o AVIF estática.');
    let source;
    try { source = await file.rotate().toColourspace('srgb').resize({ width: 1050, height: 1050, fit: 'inside', withoutEnlargement: true }).png().toBuffer(); }
    catch { fail(400, 'No se pudo leer la foto. Prueba con JPG o PNG.'); }
    const result = cutout ? await removeBackground(source) : await sharp(source).webp({ quality: 88 }).toBuffer();
    const name = randomBytes(12).toString('hex') + '.webp';
    await media.put(owner, name, result);
    return `/uploads/${owner}/${name}`;
  } finally {
    processing--;
  }
}
