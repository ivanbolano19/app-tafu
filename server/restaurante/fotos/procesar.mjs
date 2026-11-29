import { createHash, randomBytes } from 'node:crypto';
import { mkdir, readFile, writeFile, rename } from 'node:fs/promises';
import { resolve } from 'node:path';
import sharp from 'sharp';
import { dataDirectory, uploads } from '../../compartido/storage.mjs';
import { fail } from '../../compartido/http.mjs';

const side = 320;
const modelHash = '309c8469258dda742793dce0ebea8e6dd393174f89934733ecc8b14c76f4ddd8';
const modelUrl = 'https://github.com/danielgatis/rembg/releases/download/v0.0.0/u2netp.onnx';
const modelPath = resolve(dataDirectory, 'models', 'u2netp.onnx');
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
  await mkdir(resolve(dataDirectory, 'models'), { recursive: true });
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
    const rgb = await sharp(source).removeAlpha().resize(side, side, { fit: 'fill' }).raw().toBuffer();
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
    const pixels = Buffer.alloc(pixelCount);
    for (let i = 0; i < pixelCount; i++) {
      const value = (mask[i] - min) / (max - min);
      pixels[i] = value < .075 ? 0 : value > .975 ? 255 : Math.round(value * 255);
    }
    alpha = await sharp(pixels, { raw: { width: side, height: side, channels: 1 } }).resize(width, height, { fit: 'fill' })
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
  return sharp(rgba, { raw: { width, height, channels: 4 } }).extract(crop).webp({ quality: 88 }).toBuffer();
}

export async function savePhoto(restaurant, input, cutout) {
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
    const folder = resolve(uploads, restaurant.id);
    const name = randomBytes(12).toString('hex') + '.webp';
    await mkdir(folder, { recursive: true });
    await writeFile(resolve(folder, name), result, { flag: 'wx' });
    return `/uploads/${restaurant.id}/${name}`;
  } finally {
    processing--;
  }
}
