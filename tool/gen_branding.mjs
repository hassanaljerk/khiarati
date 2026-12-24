#!/usr/bin/env node
/**
 * Generates Khiarati's original brand assets as PNGs, with no external
 * dependencies (Node's zlib encodes the PNG stream).
 *
 * The mark reads as "the chosen answer": a white card holding a check in a
 * teal circle, with three answer-option dots beside it. Teal carries learning
 * and progress; amber marks the chosen option.
 *
 * Outputs:
 *   assets/branding/logo.png                  (1024, rounded, transparent corners)
 *   assets/branding/logo_foreground.png       (1024, transparent, adaptive fg)
 *   assets/branding/icon_legacy.png           (1024, full-bleed square)
 *   android_assets/mipmap-<density>/ic_launcher.png
 *   android_assets/mipmap-<density>/ic_launcher_foreground.png
 *   android_assets/mipmap-<density>/ic_launcher_background.png
 *
 * Usage: node tool/gen_branding.mjs
 */
import { mkdirSync, writeFileSync } from 'node:fs';
import path from 'node:path';
import process from 'node:process';
import zlib from 'node:zlib';
import { fileURLToPath } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const root = path.resolve(here, '..');

// ---------------------------------------------------------------------------
// PNG encoding
// ---------------------------------------------------------------------------
const CRC_TABLE = (() => {
  const table = new Uint32Array(256);
  for (let n = 0; n < 256; n++) {
    let c = n;
    for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
    table[n] = c >>> 0;
  }
  return table;
})();

function crc32(buffer) {
  let c = 0xffffffff;
  for (let i = 0; i < buffer.length; i++) {
    c = CRC_TABLE[(c ^ buffer[i]) & 0xff] ^ (c >>> 8);
  }
  return (c ^ 0xffffffff) >>> 0;
}

function chunk(type, data) {
  const length = Buffer.alloc(4);
  length.writeUInt32BE(data.length, 0);
  const typeBuffer = Buffer.from(type, 'ascii');
  const crc = Buffer.alloc(4);
  crc.writeUInt32BE(crc32(Buffer.concat([typeBuffer, data])), 0);
  return Buffer.concat([length, typeBuffer, data, crc]);
}

function encodePng(width, height, rgba) {
  const signature = Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]);
  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(width, 0);
  ihdr.writeUInt32BE(height, 4);
  ihdr[8] = 8; // bit depth
  ihdr[9] = 6; // RGBA
  ihdr[10] = 0;
  ihdr[11] = 0;
  ihdr[12] = 0;

  const raw = Buffer.alloc((width * 4 + 1) * height);
  for (let y = 0; y < height; y++) {
    const rowStart = y * (width * 4 + 1);
    raw[rowStart] = 0; // filter: none
    rgba.copy(raw, rowStart + 1, y * width * 4, (y + 1) * width * 4);
  }
  const idat = zlib.deflateSync(raw, { level: 9 });
  return Buffer.concat([
    signature,
    chunk('IHDR', ihdr),
    chunk('IDAT', idat),
    chunk('IEND', Buffer.alloc(0)),
  ]);
}

// ---------------------------------------------------------------------------
// Tiny software rasterizer (float RGBA, composited with source-over)
// ---------------------------------------------------------------------------
class Canvas {
  constructor(width, height) {
    this.width = width;
    this.height = height;
    this.data = new Float32Array(width * height * 4);
  }

  blend(x, y, r, g, b, a) {
    if (a <= 0 || x < 0 || y < 0 || x >= this.width || y >= this.height) return;
    const i = (y * this.width + x) * 4;
    const dstA = this.data[i + 3];
    const outA = a + dstA * (1 - a);
    if (outA <= 0) return;
    this.data[i] = (r * a + this.data[i] * dstA * (1 - a)) / outA;
    this.data[i + 1] = (g * a + this.data[i + 1] * dstA * (1 - a)) / outA;
    this.data[i + 2] = (b * a + this.data[i + 2] * dstA * (1 - a)) / outA;
    this.data[i + 3] = outA;
  }
}

function hex(value) {
  const v = value.replace('#', '');
  return [
    parseInt(v.slice(0, 2), 16) / 255,
    parseInt(v.slice(2, 4), 16) / 255,
    parseInt(v.slice(4, 6), 16) / 255,
  ];
}

function lerp(a, b, t) {
  return a + (b - a) * t;
}

function fillGradient(canvas, x0, y0, w, h, c0, c1, mask) {
  const [r0, g0, b0] = hex(c0);
  const [r1, g1, b1] = hex(c1);
  for (let y = Math.floor(y0); y < Math.ceil(y0 + h); y++) {
    for (let x = Math.floor(x0); x < Math.ceil(x0 + w); x++) {
      if (mask && !mask(x + 0.5, y + 0.5)) continue;
      const t = Math.min(1, Math.max(0, (x - x0 + (y - y0)) / (w + h)));
      canvas.blend(
        x,
        y,
        lerp(r0, r1, t),
        lerp(g0, g1, t),
        lerp(b0, b1, t),
        1,
      );
    }
  }
}

function fillRoundRect(canvas, x, y, w, h, radius, color) {
  const [r, g, b] = hex(color);
  const cx = x + w / 2;
  const cy = y + h / 2;
  const innerX = w / 2 - radius;
  const innerY = h / 2 - radius;
  for (let py = Math.floor(y); py < Math.ceil(y + h); py++) {
    for (let px = Math.floor(x); px < Math.ceil(x + w); px++) {
      const qx = Math.max(Math.abs(px + 0.5 - cx) - innerX, 0);
      const qy = Math.max(Math.abs(py + 0.5 - cy) - innerY, 0);
      if (qx * qx + qy * qy <= radius * radius) canvas.blend(px, py, r, g, b, 1);
    }
  }
}

function fillCircle(canvas, cx, cy, radius, color) {
  const [r, g, b] = hex(color);
  for (let py = Math.floor(cy - radius); py < Math.ceil(cy + radius); py++) {
    for (let px = Math.floor(cx - radius); px < Math.ceil(cx + radius); px++) {
      const dx = px + 0.5 - cx;
      const dy = py + 0.5 - cy;
      if (dx * dx + dy * dy <= radius * radius) canvas.blend(px, py, r, g, b, 1);
    }
  }
}

function strokeLine(canvas, x1, y1, x2, y2, width, color) {
  const [r, g, b] = hex(color);
  const half = width / 2;
  const minX = Math.floor(Math.min(x1, x2) - width);
  const maxX = Math.ceil(Math.max(x1, x2) + width);
  const minY = Math.floor(Math.min(y1, y2) - width);
  const maxY = Math.ceil(Math.max(y1, y2) + width);
  const vx = x2 - x1;
  const vy = y2 - y1;
  const lenSq = vx * vx + vy * vy || 1;
  for (let py = minY; py < maxY; py++) {
    for (let px = minX; px < maxX; px++) {
      const wx = px + 0.5 - x1;
      const wy = py + 0.5 - y1;
      const t = Math.min(1, Math.max(0, (wx * vx + wy * vy) / lenSq));
      const dx = wx - vx * t;
      const dy = wy - vy * t;
      if (dx * dx + dy * dy <= half * half) canvas.blend(px, py, r, g, b, 1);
    }
  }
}

function insideRoundRect(px, py, x, y, w, h, radius) {
  const cx = x + w / 2;
  const cy = y + h / 2;
  const innerX = w / 2 - radius;
  const innerY = h / 2 - radius;
  const qx = Math.max(Math.abs(px - cx) - innerX, 0);
  const qy = Math.max(Math.abs(py - cy) - innerY, 0);
  return qx * qx + qy * qy <= radius * radius;
}

/** Draws the card + check + option dots inside a normalised composition box. */
function drawComposition(canvas, size, compScale) {
  const compSize = size * compScale;
  const ox = (size - compSize) / 2;
  const X = (p) => ox + p * compSize;

  // White card.
  fillRoundRect(canvas, X(0.16), X(0.16), compSize * 0.68, compSize * 0.68, compSize * 0.17, '#FFFFFF');

  // Teal circle holding the check.
  fillCircle(canvas, X(0.40), X(0.50), compSize * 0.155, '#0F766E');
  strokeLine(canvas, X(0.345), X(0.505), X(0.385), X(0.55), compSize * 0.028, '#FFFFFF');
  strokeLine(canvas, X(0.385), X(0.55), X(0.465), X(0.44), compSize * 0.028, '#FFFFFF');

  // Answer-option dots.
  fillCircle(canvas, X(0.63), X(0.375), compSize * 0.036, '#F59E0B');
  fillCircle(canvas, X(0.63), X(0.50), compSize * 0.036, '#CBD5D1');
  fillCircle(canvas, X(0.63), X(0.625), compSize * 0.036, '#CBD5D1');
}

function downsample(canvas, scale) {
  const outW = Math.round(canvas.width / scale);
  const outH = Math.round(canvas.height / scale);
  const out = Buffer.alloc(outW * outH * 4);
  for (let y = 0; y < outH; y++) {
    for (let x = 0; x < outW; x++) {
      let r = 0;
      let g = 0;
      let b = 0;
      let a = 0;
      let count = 0;
      for (let sy = 0; sy < scale; sy++) {
        for (let sx = 0; sx < scale; sx++) {
          const px = x * scale + sx;
          const py = y * scale + sy;
          if (px >= canvas.width || py >= canvas.height) continue;
          const i = (py * canvas.width + px) * 4;
          const pa = canvas.data[i + 3];
          r += canvas.data[i] * pa;
          g += canvas.data[i + 1] * pa;
          b += canvas.data[i + 2] * pa;
          a += pa;
          count++;
        }
      }
      const o = (y * outW + x) * 4;
      if (a > 0) {
        out[o] = Math.round((r / a) * 255);
        out[o + 1] = Math.round((g / a) * 255);
        out[o + 2] = Math.round((b / a) * 255);
      }
      out[o + 3] = Math.round((a / count) * 255);
    }
  }
  return { width: outW, height: outH, rgba: out };
}

function render(size, mode) {
  const scale = size >= 256 ? 2 : 4;
  const big = size * scale;
  const canvas = new Canvas(big, big);

  const roundedMask =
    mode === 'logo'
      ? (px, py) => insideRoundRect(px, py, 0, 0, big, big, big * 0.23)
      : null;

  if (mode !== 'foreground') {
    fillGradient(canvas, 0, 0, big, big, '#14B8A6', '#0F766E', roundedMask);
  }

  if (mode === 'legacy-bg') {
    return downsample(canvas, scale);
  }

  const compScale = mode === 'foreground' ? 0.60 : 0.84;
  drawComposition(canvas, big, compScale);

  return downsample(canvas, scale);
}

function write(pathname, size, mode) {
  const { width, height, rgba } = render(size, mode);
  mkdirSync(path.dirname(pathname), { recursive: true });
  writeFileSync(pathname, encodePng(width, height, rgba));
  console.log(`  ${path.relative(root, pathname)} (${width}x${height})`);
}

console.log('Generating brand assets:');
write(path.join(root, 'assets/branding/logo.png'), 1024, 'logo');
write(path.join(root, 'assets/branding/logo_foreground.png'), 1024, 'foreground');
write(path.join(root, 'assets/branding/icon_legacy.png'), 1024, 'legacy');

const densities = {
  mdpi: { launcher: 48, adaptive: 108 },
  hdpi: { launcher: 72, adaptive: 162 },
  xhdpi: { launcher: 96, adaptive: 216 },
  xxhdpi: { launcher: 144, adaptive: 324 },
  xxxhdpi: { launcher: 192, adaptive: 432 },
};

for (const [density, sizes] of Object.entries(densities)) {
  const dir = path.join(root, 'android_assets', `mipmap-${density}`);
  write(path.join(dir, 'ic_launcher.png'), sizes.launcher, 'legacy');
  write(path.join(dir, 'ic_launcher_foreground.png'), sizes.adaptive, 'foreground');
  write(path.join(dir, 'ic_launcher_background.png'), sizes.adaptive, 'legacy-bg');
}

console.log('Done.');