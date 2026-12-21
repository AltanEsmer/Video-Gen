import { chromium } from 'playwright';
import { realpath, stat } from 'node:fs/promises';
import { basename, extname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { isInside } from './files.mjs';
import { FPS } from './profiles.mjs';

const root = fileURLToPath(new URL('../', import.meta.url));
const origin = 'http://film.test';
const types = {
  '.html': 'text/html',
  '.mjs': 'text/javascript',
  '.js': 'text/javascript',
  '.json': 'application/json',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.webp': 'image/webp',
  '.svg': 'image/svg+xml',
  '.woff2': 'font/woff2',
};

// A local file below one of the served folders. The harness view and three.js
// come from the repository. The film folder is served from wherever it is on
// disk, two levels deep as in the repository, so a scene module reaches the
// harness view by the same relative path from any location.
async function findModule(name, mounts) {
  for (const [prefix, directory] of mounts) {
    if (!name.startsWith(prefix)) continue;
    const path = await realpath(resolve(directory, name.slice(prefix.length))).catch(() => null);
    if (path && isInside(directory, path) && (await stat(path)).isFile()) return path;
  }
  return null;
}

async function serve(route, configuration, assets, mounts, footage) {
  const url = new URL(route.request().url());
  if (url.origin !== origin || route.request().method() !== 'GET') return route.abort();
  if (url.pathname === '/configuration.json') return route.fulfill({ json: configuration });
  if (url.pathname === '/') {
    return route.fulfill({ path: resolve(root, 'harness/view/index.html'), contentType: 'text/html' });
  }

  const name = decodeURIComponent(url.pathname.slice(1));
  // Decoded footage frames: /footage/<first frame of the beat>/<frame>.png
  // in the render's staging area.
  if (name.startsWith('footage/')) {
    if (!footage || !/^footage\/\d+\/\d+\.png$/.test(name)) return route.abort();
    const frame = resolve(footage, name.slice(8));
    // A frame that was never decoded fails the page's load, which the page
    // reports by name, instead of failing here.
    if (!(await stat(frame).catch(() => null))?.isFile()) return route.abort();
    return route.fulfill({ path: frame, contentType: 'image/png' });
  }
  const path = name.startsWith('assets/') && Object.hasOwn(assets, name.slice(7))
    ? assets[name.slice(7)]
    : await findModule(name, mounts);
  if (!path) return route.abort();
  return route.fulfill({ path, contentType: types[extname(path)] ?? 'application/octet-stream' });
}

// Opens the page that draws a timeline. The profile is the picture to draw:
// a profile in the timeline's chosen format. The footage directory holds the
// decoded footage frames that the page may ask for.
export async function openFilm(timeline, profile, live = false, footage = null) {
  const browser = await chromium.launch({ headless: !live });
  try {
    const context = await browser.newContext({
      offline: true,
      serviceWorkers: 'block',
      viewport: live ? null : { width: profile.width, height: profile.height },
    });
    const assetUrls = Object.fromEntries(Object.keys(timeline.assets).map(name => [name, `/assets/${name}`]));
    const filmFolder = `films/${basename(timeline.directory)}/`;
    const mounts = [
      ['harness/view/', await realpath(resolve(root, 'harness/view'))],
      ['node_modules/three/', await realpath(resolve(root, 'node_modules/three'))],
      [filmFolder, timeline.directory],
    ];
    const configuration = {
      ...profile,
      fps: FPS,
      scene: timeline.kitScene ?? `/${filmFolder}${timeline.scene}`.split('/').map(encodeURIComponent).join('/'),
      beats: timeline.beats,
      assets: assetUrls,
      frames: timeline.frames,
      live,
      safeArea: timeline.safeAreas[profile.format],
      brand: timeline.brand,
      accent: timeline.accent,
      progressMarker: timeline.progressMarker,
    };
    await context.route('**/*', route => serve(route, configuration, timeline.assets, mounts, footage));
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

// One frame as PNG or JPEG data. A still for a look review can carry the
// safe-area guides, which are drawn over a copy and never into the film.
export async function captureFrame(page, framePosition, format, guides = false) {
  const data = await page.evaluate(async ({ framePosition, format, guides }) => {
    const mark = guides && await (await import('/harness/view/guides.mjs')).createGuides();
    await window.drawFilmFrame(framePosition);
    const mime = format === 'png' ? 'image/png' : 'image/jpeg';
    const canvas = mark ? mark(window.filmCanvas) : window.filmCanvas;
    return canvas.toDataURL(mime, 0.97).split(',')[1];
  }, { framePosition, format, guides });
  return Buffer.from(data, 'base64');
}
