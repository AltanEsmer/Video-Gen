import { chromium } from 'playwright';
import { realpath, stat } from 'node:fs/promises';
import { dirname, extname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { FPS, isInside } from './timeline.mjs';

const root = fileURLToPath(new URL('../', import.meta.url));
const origin = 'http://film.test';
const types = {
  '.html': 'text/html',
  '.mjs': 'text/javascript',
  '.js': 'text/javascript',
  '.json': 'application/json',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.webp': 'image/webp',
  '.svg': 'image/svg+xml',
  '.woff2': 'font/woff2',
};

async function serve(route, configuration, assets) {
  const url = new URL(route.request().url());
  if (url.origin !== origin || route.request().method() !== 'GET') return route.abort();
  if (url.pathname === '/configuration.json') return route.fulfill({ json: configuration });
  if (url.pathname === '/') {
    return route.fulfill({ path: resolve(root, 'harness/view/index.html'), contentType: 'text/html' });
  }

  const name = decodeURIComponent(url.pathname.slice(1));
  let path;
  if (name.startsWith('assets/') && Object.hasOwn(assets, name.slice(7))) {
    path = assets[name.slice(7)];
  } else {
    const moduleRoots = ['harness/view/', 'node_modules/three/', `${dirname(configuration.scene.slice(1))}/`];
    const allowed = moduleRoots.find(prefix => name.startsWith(prefix));
    if (!allowed) return route.abort();
    const directory = resolve(root, allowed);
    path = await realpath(resolve(root, name)).catch(() => null);
    if (!path || !isInside(directory, path) || !(await stat(path)).isFile()) return route.abort();
  }
  return route.fulfill({ path, contentType: types[extname(path)] ?? 'application/octet-stream' });
}

export async function openFilm(timeline, profile, live = false) {
  const browser = await chromium.launch({ headless: !live });
  try {
    const context = await browser.newContext({
      offline: true,
      serviceWorkers: 'block',
      viewport: live ? null : { width: profile.width, height: profile.height },
    });
    const assetUrls = Object.fromEntries(Object.keys(timeline.assets).map(name => [name, `/assets/${name}`]));
    const configuration = {
      ...profile,
      fps: FPS,
      scene: `/${timeline.scene}`,
      beats: timeline.beats,
      assets: assetUrls,
      frames: timeline.frames,
      live,
    };
    await context.route('**/*', route => serve(route, configuration, timeline.assets));
    const page = await context.newPage();
    await page.goto(origin);
    await page.waitForFunction(() => window.filmReady || window.filmError);
    const error = await page.evaluate(() => window.filmError);
    if (error) throw new Error(error);
    return { browser, page };
  } catch (error) {
    await browser.close();
    throw error;
  }
}

export async function captureFrame(page, framePosition, format) {
  const data = await page.evaluate(({ framePosition, format }) => {
    window.drawFilmFrame(framePosition);
    const mime = format === 'png' ? 'image/png' : 'image/jpeg';
    return window.filmCanvas.toDataURL(mime, 0.97).split(',')[1];
  }, { framePosition, format });
  return Buffer.from(data, 'base64');
}
