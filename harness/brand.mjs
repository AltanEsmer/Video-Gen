import { readFile } from 'node:fs/promises';
import { isRecord, resolveLocalFile } from './files.mjs';
import { readGlyphRanges } from './glyphs.mjs';
import { validateMotion } from './view/motion.mjs';

const brandName = 'brand.json';
const settings = ['colours', 'fonts', 'logo', 'spacing', 'cornerRadius', 'motion'];
const backgroundRoles = ['background', 'surface'];
const textRoles = ['text', 'mutedText'];
const minimumContrast = 4.5;

function fail(problem) {
  throw new Error(`${brandName} ${problem}`);
}

function rejectUnknown(label, record, known) {
  const unknown = Object.keys(record).find(setting => !known.includes(setting));
  if (unknown) fail(`${label}has unknown setting "${unknown}"`);
}

function checkRange(label, value, min, max) {
  if (!Number.isFinite(value) || value < min || value > max) fail(`${label} must be between ${min} and ${max}`);
}

function checkColour(label, value) {
  if (typeof value !== 'string' || !/^#[0-9a-f]{6}$/i.test(value)) fail(`${label} must be a colour written as #rrggbb`);
}

// Relative luminance and contrast ratio as WCAG 2 defines them.
function luminance(colour) {
  const [red, green, blue] = [1, 3, 5].map(at => {
    const level = parseInt(colour.slice(at, at + 2), 16) / 255;
    return level <= 0.04045 ? level / 12.92 : ((level + 0.055) / 1.055) ** 2.4;
  });
  return 0.2126 * red + 0.7152 * green + 0.0722 * blue;
}

function contrast(first, second) {
  const [light, dark] = [luminance(first), luminance(second)].sort((a, b) => b - a);
  return (light + 0.05) / (dark + 0.05);
}

function checkColours(colours) {
  if (!isRecord(colours)) fail('colours must map colour roles to colours');
  rejectUnknown('colours ', colours, [...backgroundRoles, ...textRoles, 'accents']);
  for (const role of [...backgroundRoles, ...textRoles]) checkColour(`colour "${role}"`, colours[role]);
  if (!isRecord(colours.accents) || Object.keys(colours.accents).length === 0) {
    fail('colours accents must name at least one accent');
  }
  for (const [name, colour] of Object.entries(colours.accents)) {
    if (!/^[\w-]+$/.test(name)) fail(`accent "${name}" must be named with letters, digits, hyphens or underscores`);
    checkColour(`accent "${name}"`, colour);
  }
  for (const text of textRoles) {
    for (const background of backgroundRoles) {
      const ratio = contrast(colours[text], colours[background]);
      if (ratio < minimumContrast) {
        fail(`colour "${text}" has a contrast of ${ratio.toFixed(2)} to 1 against "${background}". Text needs at least ${minimumContrast} to 1`);
      }
    }
  }
}

function checkMotion(motion) {
  if (!isRecord(motion)) fail('motion must give the entry motion, its duration and the stagger delay');
  rejectUnknown('motion ', motion, ['entry', 'duration', 'stagger']);
  const problem = motion.entry === undefined ? 'motion must be an object with a name' : validateMotion(motion.entry);
  if (problem) fail(`entry ${problem}`);
  checkRange('motion duration', motion.duration, 0.1, 5);
  if (validateMotion({ name: 'stagger', delay: motion.stagger })) fail('motion stagger must be between 0 and 0.45');
}

// The brand kit saved in a film folder, or null when the folder has none.
// The fonts and the logo join the timeline's assets under names that no
// timeline can use, so they are served and checked against the credits.
// Each font file carries the characters it has glyphs for, so the kit can
// refuse copy that none of the brand kit's fonts can draw.
export async function readBrandKit(directory) {
  const path = await resolveLocalFile(directory, brandName);
  if (!path) return null;
  let brand;
  try {
    brand = JSON.parse(await readFile(path, 'utf8'));
  } catch (error) {
    throw new Error(`Cannot read ${brandName}. ${error.message}`);
  }
  if (!isRecord(brand)) fail('must be an object');
  rejectUnknown('', brand, settings);
  checkColours(brand.colours);
  checkRange('spacing', brand.spacing, 1, 200);
  checkRange('cornerRadius', brand.cornerRadius, 0, 200);
  checkMotion(brand.motion);

  const assets = Object.create(null);
  async function addAsset(label, name, file) {
    const asset = await resolveLocalFile(directory, file);
    if (!asset) fail(`${label} ${JSON.stringify(file ?? null)} is not a file inside the film folder`);
    assets[name] = asset;
    return { path: file, asset: name };
  }

  if (!Array.isArray(brand.fonts) || brand.fonts.length === 0) fail('fonts must list at least one font');
  const fonts = [];
  for (const [index, font] of brand.fonts.entries()) {
    const label = `font ${index + 1}`;
    if (!isRecord(font)) fail(`${label} must give a weight and its files`);
    rejectUnknown(`${label} `, font, ['weight', 'files']);
    if (!Number.isInteger(font.weight) || font.weight < 100 || font.weight > 900) {
      fail(`${label} weight must be a whole number between 100 and 900`);
    }
    if (fonts.some(({ weight }) => weight === font.weight)) fail(`${label} repeats weight ${font.weight}`);
    if (!Array.isArray(font.files) || font.files.length === 0) fail(`${label} files must list at least one font file`);
    const files = [];
    for (const [at, file] of font.files.entries()) {
      const entry = await addAsset(`${label} file`, `brand.font.${font.weight}.${at}`, file);
      files.push({ ...entry, glyphs: await readGlyphRanges(assets[entry.asset]) });
    }
    fonts.push({ weight: font.weight, files });
  }
  const logo = await addAsset('logo', 'brand.logo', brand.logo);

  return {
    assets,
    brand: {
      colours: brand.colours,
      fonts,
      logo,
      spacing: brand.spacing,
      cornerRadius: brand.cornerRadius,
      motion: brand.motion,
    },
  };
}
