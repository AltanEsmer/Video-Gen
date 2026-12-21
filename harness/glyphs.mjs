import { readFile } from 'node:fs/promises';
import { brotliDecompressSync, inflateSync } from 'node:zlib';

// The table tags a WOFF2 directory names by number, in the format's order.
const woff2Tags = [
  'cmap', 'head', 'hhea', 'hmtx', 'maxp', 'name', 'OS/2', 'post', 'cvt ', 'fpgm', 'glyf', 'loca', 'prep', 'CFF ',
  'VORG', 'EBDT', 'EBLC', 'gasp', 'hdmx', 'kern', 'LTSH', 'PCLT', 'VDMX', 'vhea', 'vmtx', 'BASE', 'GDEF', 'GPOS',
  'GSUB', 'EBSC', 'JSTF', 'MATH', 'CBDT', 'CBLC', 'COLR', 'CPAL', 'SVG ', 'sbix', 'acnt', 'avar', 'bdat', 'bloc',
  'bsln', 'cvar', 'fdsc', 'feat', 'fmtx', 'fvar', 'gvar', 'hsty', 'just', 'lcar', 'mort', 'morx', 'opbd', 'prop',
  'trak', 'Zapf', 'Silf', 'Glat', 'Gloc', 'Feat', 'Sill',
];

const tagAt = (file, at) => file.toString('latin1', at, at + 4);

function sfntTable(file, wanted) {
  for (let at = 12, left = file.readUInt16BE(4); left > 0; at += 16, left--) {
    if (tagAt(file, at) !== wanted) continue;
    const offset = file.readUInt32BE(at + 8);
    return file.subarray(offset, offset + file.readUInt32BE(at + 12));
  }
  return null;
}

function woffTable(file, wanted) {
  for (let at = 44, left = file.readUInt16BE(12); left > 0; at += 20, left--) {
    if (tagAt(file, at) !== wanted) continue;
    const offset = file.readUInt32BE(at + 4);
    const stored = file.subarray(offset, offset + file.readUInt32BE(at + 8));
    return stored.length < file.readUInt32BE(at + 12) ? inflateSync(stored) : stored;
  }
  return null;
}

function woff2Table(file, wanted) {
  let at = 48;
  const number = () => {
    let value = 0;
    for (let byte = 0x80; byte & 0x80;) {
      byte = file.readUInt8(at++);
      value = value * 128 + (byte & 0x7f);
    }
    return value;
  };
  let offset = 0;
  let found = null;
  for (let left = file.readUInt16BE(12); left > 0; left--) {
    const flags = file.readUInt8(at++);
    let tag = woff2Tags[flags & 0x3f];
    if (!tag) {
      tag = tagAt(file, at);
      at += 4;
    }
    const version = flags >> 6;
    const original = number();
    const transformed = tag === 'glyf' || tag === 'loca' ? version === 0 : version !== 0;
    const length = transformed ? number() : original;
    if (tag === wanted) found = [offset, offset + length];
    offset += length;
  }
  if (!found) return null;
  return brotliDecompressSync(file.subarray(at, at + file.readUInt32BE(20))).subarray(...found);
}

function characterMap(file) {
  const kind = tagAt(file, 0);
  if (kind === 'wOF2') return tagAt(file, 4) === 'ttcf' ? null : woff2Table(file, 'cmap');
  if (kind === 'wOFF') return woffTable(file, 'cmap');
  if (kind === 'OTTO' || kind === 'true' || file.readUInt32BE(0) === 0x00010000) return sfntTable(file, 'cmap');
  return null;
}

// The code points of one Unicode subtable that map to a glyph.
function addCharacters(map, at, found) {
  const format = map.readUInt16BE(at);
  if (format === 4) {
    const span = map.readUInt16BE(at + 6);
    const ends = at + 14;
    const starts = ends + span + 2;
    const deltas = starts + span;
    const offsets = deltas + span;
    for (let segment = 0; segment < span; segment += 2) {
      const start = map.readUInt16BE(starts + segment);
      const end = map.readUInt16BE(ends + segment);
      const delta = map.readUInt16BE(deltas + segment);
      const offset = map.readUInt16BE(offsets + segment);
      for (let code = start; code <= end && code !== 0xffff; code++) {
        const listed = offset ? map.readUInt16BE(offsets + segment + offset + (code - start) * 2) : code;
        if (offset && !listed ? 0 : (listed + delta) & 0xffff) found.add(code);
      }
    }
    return true;
  }
  if (format === 12) {
    for (let group = at + 16, left = map.readUInt32BE(at + 12); left > 0; group += 12, left--) {
      const start = map.readUInt32BE(group);
      const glyph = map.readUInt32BE(group + 8);
      for (let code = start; code <= map.readUInt32BE(group + 4); code++) {
        if (glyph + code - start) found.add(code);
      }
    }
    return true;
  }
  return false;
}

// The characters a font file has glyphs for, as sorted [first, last] ranges
// of code points, read from the font's character map. TrueType, OpenType,
// WOFF and WOFF2 files are read. The result is null for anything else.
export async function readGlyphRanges(path) {
  const found = new Set();
  try {
    const map = characterMap(await readFile(path));
    let read = false;
    for (let at = 4, left = map.readUInt16BE(2); left > 0; at += 8, left--) {
      const platform = map.readUInt16BE(at);
      const encoding = map.readUInt16BE(at + 2);
      const unicode = platform === 0 ? encoding !== 5 : platform === 3 && (encoding === 1 || encoding === 10);
      if (unicode && addCharacters(map, map.readUInt32BE(at + 4), found)) read = true;
    }
    if (!read) return null;
  } catch {
    return null;
  }
  const ranges = [];
  for (const code of [...found].sort((a, b) => a - b)) {
    const last = ranges.at(-1);
    if (last && last[1] === code - 1) last[1] = code;
    else ranges.push([code, code]);
  }
  return ranges;
}
