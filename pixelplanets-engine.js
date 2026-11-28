/*
 * PixelPlanets web engine: a small Canvas 2D port of Deep-Fold's pixel
 * planet noise, sphere projection, and layered palette approach.
 * Upstream: https://github.com/Deep-Fold/PixelPlanets
 * Copyright (c) 2020 Deep-Fold. MIT license: third_party/PixelPlanets-LICENSE
 * The life, mineral, singularity, and asteroid profiles are game-specific layers.
 */
(function (root) {
  'use strict';

  const SIZE = 112;
  const profiles = {
    life: { kind: 'sphere', water: '#092640', shallow: '#17658a', coast: '#78d7cb', land: '#368b66', high: '#b2dc8c', detail: '#e8fff0' },
    minerals: { kind: 'sphere', water: '#101923', shallow: '#273540', coast: '#6d7883', land: '#66717c', high: '#d99c46', detail: '#7ce5dc' },
    home: { kind: 'sphere', water: '#0a2a50', shallow: '#1e6990', coast: '#c7ad70', land: '#347649', high: '#8dbb5c', detail: '#e1f2ad' },
    singularity: { kind: 'blackhole', core: '#010208', disk: '#36caff', hot: '#f4d477', edge: '#9d7aff' },
    drifter: { kind: 'asteroids', rock: '#74889a', dark: '#29394c', ore: '#58d2e6', hot: '#ffc66d' }
  };

  const clamp = (value, min, max) => Math.max(min, Math.min(max, value));
  const fract = value => value - Math.floor(value);
  const color = hex => [parseInt(hex.slice(1, 3), 16), parseInt(hex.slice(3, 5), 16), parseInt(hex.slice(5, 7), 16)];
  const mix = (a, b, amount) => a.map((value, i) => Math.round(value * (1 - amount) + b[i] * amount));

  function seedNumber(seed) {
    if (typeof seed === 'number' && Number.isFinite(seed)) return Math.abs(Math.trunc(seed)) >>> 0;
    let value = 2166136261;
    for (const char of String(seed)) value = Math.imul(value ^ char.charCodeAt(0), 16777619);
    return value >>> 0;
  }

  function rand(x, y, seed) {
    // Port of the hash used by Deep-Fold's tiled landmass shader.
    const n = Math.sin(x * 12.9898 + y * 78.233 + seed * 0.000013) * 43758.5453;
    return fract(n);
  }

  function noise(x, y, seed) {
    const ix = Math.floor(x), iy = Math.floor(y);
    const fx = fract(x), fy = fract(y);
    const a = rand(ix, iy, seed), b = rand(ix + 1, iy, seed);
    const c = rand(ix, iy + 1, seed), d = rand(ix + 1, iy + 1, seed);
    const sx = fx * fx * (3 - 2 * fx), sy = fy * fy * (3 - 2 * fy);
    return a * (1 - sx) * (1 - sy) + b * sx * (1 - sy) + c * (1 - sx) * sy + d * sx * sy;
  }

  function fbm(x, y, seed, octaves = 5) {
    let total = 0, weight = 0.5;
    for (let i = 0; i < octaves; i++) {
      total += noise(x, y, seed + i * 137) * weight;
      x *= 2; y *= 2; weight *= 0.5;
    }
    return total;
  }

  function makeCanvas() {
    const canvas = document.createElement('canvas');
    canvas.width = SIZE;
    canvas.height = SIZE;
    return canvas;
  }

  function spherePoint(x, y) {
    const z = Math.sqrt(Math.max(0, 1 - x * x - y * y));
    // Deep-Fold's spherify projection, translated from the Godot shader.
    const divisor = z + 1;
    return { x: x / divisor + 0.5, y: y / divisor + 0.5, z };
  }

  function renderSphere(type, seed) {
    const canvas = makeCanvas();
    const context = canvas.getContext('2d', { willReadFrequently: true });
    const image = context.createImageData(SIZE, SIZE);
    const p = profiles[type];
    const palette = Object.fromEntries(Object.entries(p).filter(([key]) => key !== 'kind').map(([key, value]) => [key, color(value)]));
    const light = { x: -0.48, y: -0.58, z: 0.66 };
    const offset = (seed % 100000) * 0.00017;

    for (let py = 0; py < SIZE; py++) {
      for (let px = 0; px < SIZE; px++) {
        const x = ((px + 0.5) / SIZE) * 2 - 1;
        const y = ((py + 0.5) / SIZE) * 2 - 1;
        const radius = x * x + y * y;
        if (radius > 0.985) continue;

        const point = spherePoint(x, y);
        const u = point.x * 5 + offset;
        const v = point.y * 5 + offset * 0.73;
        const continent = fbm(u, v, seed);
        const detail = fbm(u * 2.7 + 21, v * 2.7 - 13, seed + 1103, 4);
        const fine = noise(u * 13 + 4, v * 13 + 9, seed + 271);
        const lightDot = clamp(x * light.x + y * light.y + point.z * light.z, 0, 1);
        let shade = clamp(0.27 + lightDot * 0.83 - Math.max(0, Math.sqrt(radius) - 0.72) * 0.45, 0.12, 1);
        shade = Math.round(shade * 5) / 5;
        let tone;

        if (type === 'life') {
          const coast = 0.492;
          if (continent < coast - 0.055) tone = mix(palette.shallow, palette.water, detail * 0.7);
          else if (continent < coast + 0.018) tone = palette.coast;
          else if (continent > coast + 0.19) tone = palette.high;
          else tone = palette.land;
          if (detail > 0.73 && fine > 0.7) tone = palette.detail;
        } else if (type === 'home') {
          const coast = 0.465;
          if (continent < coast - 0.07) tone = mix(palette.shallow, palette.water, detail * 0.7);
          else if (continent < coast + 0.025) tone = palette.coast;
          else if (continent > coast + 0.2) tone = palette.high;
          else tone = palette.land;
          if (fine > 0.82 && continent > coast) tone = palette.detail;
        } else {
          const deposit = fbm(u * 1.7 + 17, v * 1.7 - 5, seed + 809, 4);
          const vein = Math.abs(noise(u * 7, v * 10, seed + 46) - noise(u * 7 + 0.17, v * 10 - 0.2, seed + 46));
          if (deposit > 0.69 && vein < 0.17) tone = palette.detail;
          else if (deposit > 0.58 || (vein < 0.08 && detail > 0.52)) tone = palette.high;
          else if (continent > 0.52) tone = mix(palette.land, palette.coast, detail * 0.72);
          else tone = palette.water;
        }

        if (Math.sqrt(radius) > 0.88) tone = mix(tone, palette.water, 0.35);
        const i = (py * SIZE + px) * 4;
        image.data[i] = Math.round(tone[0] * shade);
        image.data[i + 1] = Math.round(tone[1] * shade);
        image.data[i + 2] = Math.round(tone[2] * shade);
        image.data[i + 3] = 255;
      }
    }
    context.putImageData(image, 0, 0);
    return canvas;
  }

  function renderBlackHole(seed) {
    const canvas = makeCanvas();
    const context = canvas.getContext('2d');
    const image = context.createImageData(SIZE, SIZE);
    const p = profiles.singularity;
    const palette = { core: color(p.core), disk: color(p.disk), hot: color(p.hot), edge: color(p.edge) };
    const center = (SIZE - 1) / 2;
    const twist = (seed % 997) / 997 * 0.8 - 0.4;
    for (let y = 0; y < SIZE; y++) for (let x = 0; x < SIZE; x++) {
      const dx = x - center, dy = y - center;
      const angle = Math.atan2(dy, dx);
      const warpedY = dy + Math.sin(angle * 3 + twist) * 2;
      const r = Math.sqrt(dx * dx + warpedY * warpedY * 2.4);
      let tone = null;
      if (r < 15) tone = palette.core;
      else if (r < 18) tone = palette.edge;
      else if (Math.abs(warpedY) < 9 + Math.max(0, 24 - Math.abs(dx)) * 0.17 && Math.abs(dx) < 49) {
        const turbulence = fbm(dx * 0.09 + twist, warpedY * 0.17, seed, 4);
        tone = turbulence > 0.62 ? palette.hot : turbulence > 0.38 ? palette.disk : palette.edge;
        if (Math.abs(warpedY) > 6 && turbulence < 0.44) tone = palette.core;
      } else if (Math.abs(r - 22) < 1.5 && rand(x, y, seed) > 0.35) tone = palette.disk;
      if (!tone) continue;
      const i = (y * SIZE + x) * 4;
      image.data[i] = tone[0]; image.data[i + 1] = tone[1]; image.data[i + 2] = tone[2]; image.data[i + 3] = 255;
    }
    context.putImageData(image, 0, 0);
    return canvas;
  }

  function renderAsteroids(seed) {
    const canvas = makeCanvas();
    const context = canvas.getContext('2d');
    const image = context.createImageData(SIZE, SIZE);
    const p = profiles.drifter;
    const palette = { rock: color(p.rock), dark: color(p.dark), ore: color(p.ore), hot: color(p.hot) };
    const random = (() => { let s = seed || 1; return () => { s = (Math.imul(s, 1664525) + 1013904223) >>> 0; return s / 4294967296; }; })();
    const rocks = Array.from({ length: 7 }, (_, i) => ({
      x: 15 + random() * (SIZE - 30), y: 15 + random() * (SIZE - 30),
      rx: 5 + random() * (i === 0 ? 12 : 7), ry: 5 + random() * (i === 0 ? 10 : 6),
      phase: random() * 6, seed: seed + i * 917
    }));
    for (let y = 0; y < SIZE; y++) for (let x = 0; x < SIZE; x++) {
      let tone = null;
      for (const rock of rocks) {
        const nx = (x - rock.x) / rock.rx, ny = (y - rock.y) / rock.ry;
        const edge = 0.84 + noise(nx * 3 + rock.phase, ny * 3, rock.seed) * 0.3;
        if (nx * nx + ny * ny > edge) continue;
        const light = clamp(0.28 + (-nx * 0.5 - ny * 0.52 + 0.68) * 0.75, 0.15, 1);
        const seam = noise(nx * 7 + rock.phase, ny * 8, rock.seed + 19);
        tone = seam > 0.79 ? palette.ore : seam > 0.68 && rand(x, y, rock.seed) > 0.56 ? palette.hot : seam < 0.38 ? palette.dark : palette.rock;
        tone = tone.map(channel => Math.round(channel * light));
        break;
      }
      if (!tone) continue;
      const i = (y * SIZE + x) * 4;
      image.data[i] = tone[0]; image.data[i + 1] = tone[1]; image.data[i + 2] = tone[2]; image.data[i + 3] = 255;
    }
    context.putImageData(image, 0, 0);
    return canvas;
  }

  function generate(type, seed) {
    const numericSeed = seedNumber(seed);
    const selected = profiles[type] ? type : 'life';
    let canvas;
    if (profiles[selected].kind === 'blackhole') canvas = renderBlackHole(numericSeed);
    else if (profiles[selected].kind === 'asteroids') canvas = renderAsteroids(numericSeed);
    else canvas = renderSphere(selected, numericSeed);
    canvas.dataset.worldType = selected;
    canvas.dataset.seed = String(numericSeed);
    return canvas;
  }

  root.PixelPlanets = Object.freeze({ generate, profiles: Object.freeze(Object.keys(profiles)), version: 'web-port-1' });
})(window);
