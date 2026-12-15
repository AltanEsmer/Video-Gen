import { readFile, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { chromium } from 'playwright';

const [directory, output] = process.argv.slice(2);
if (!directory || !output) throw new Error('Usage: node compare.mjs FRAME_DIRECTORY OUTPUT.png');

const titles = ['The sign lights', 'Aisle reveal', 'Closing card'];
const looks = [
  { id: 'lantern', label: 'A · Lantern' },
  { id: 'enamel', label: 'B · Enamel' },
];
const rows = await Promise.all(looks.map(async ({ id, label }) => {
  const figures = await Promise.all(titles.map(async (title, index) => {
    const frame = await readFile(join(directory, `${id}-${index + 1}.png`), 'base64');
    return `<figure>
      <img alt="${label} · ${title}" src="data:image/png;base64,${frame}">
      <figcaption>${title}</figcaption>
    </figure>`;
  }));
  return `<section><h2>${label}</h2><div class="frames">${figures.join('')}</div></section>`;
}));

const browser = await chromium.launch();
try {
  const page = await browser.newPage({ offline: true, viewport: { width: 1160, height: 800 } });
  await page.setContent(`<!doctype html><meta charset="utf-8"><title>Esmer Market style frames</title>
    <style>
      * { box-sizing: border-box }
      body { margin: 0; padding: 28px 24px; background: #10191a; color: #faf6eb; font: 16px system-ui, sans-serif }
      h1 { margin: 0 0 20px; font-size: 29px; font-weight: 630 }
      h2 { margin: 0 0 10px; font-size: 19px; font-weight: 600 }
      section + section { margin-top: 21px }
      .frames { display: grid; grid-template-columns: repeat(3, 1fr); gap: 12px }
      figure { margin: 0; background: #1d2727 }
      img { display: block; width: 100%; aspect-ratio: 9 / 16; object-fit: contain }
      figcaption { padding: 8px 10px; color: #dfd6bf }
    </style>
    <h1>Esmer Market · Style frames</h1>${rows.join('')}`);
  await page.evaluate(() => Promise.all(Array.from(document.images, image => image.decode())));
  const png = await page.screenshot({ fullPage: true });
  await writeFile(output, png, { flag: 'wx' });
} finally {
  await browser.close();
}
