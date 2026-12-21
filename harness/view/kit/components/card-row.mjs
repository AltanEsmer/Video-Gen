import * as THREE from 'three';
import { fade } from '../fade.mjs';
import { choice, text } from '../settings.mjs';

const fewest = 2;
const most = 4;
const cardSettings = ['title', 'body'];
const filled = value => typeof value === 'string' && value.trim() !== '';

// The cards of a row: each a record with a title and an optional body.
const cards = {
  required: true,
  fallback: [],
  check(value) {
    if (!Array.isArray(value) || value.length < fewest || value.length > most) {
      return `must list ${fewest} to ${most} cards`;
    }
    for (const [index, card] of value.entries()) {
      const label = `card ${index + 1}`;
      if (card === null || typeof card !== 'object' || Array.isArray(card)) return `${label} must be an object with a title`;
      const unknown = Object.keys(card).find(setting => !cardSettings.includes(setting));
      if (unknown) return `${label} has unknown setting "${unknown}"`;
      if (!filled(card.title)) return `${label} title must be a nonempty string`;
      if (card.body !== undefined && !filled(card.body)) return `${label} body must be a nonempty string`;
    }
    return null;
  },
};

export const settings = {
  title: text({ optional: true }),
  cards,
  layout: choice(['auto', 'row', 'column', 'grid'], 'auto'),
};

// How far the type, padding and gaps may come down from their full size to
// make a row fit, as shares of that size. A row stays at the first share
// that fits, and below the smallest it is refused.
const scales = [1, 0.95, 0.9, 0.85, 0.8, 0.75, 0.7, 0.65, 0.6];
// An arrangement that fits at this share or more is taken in the order the
// box's shape prefers. Below it, the arrangement that keeps the most size wins.
const comfortable = 0.8;
const full = { heading: 56, title: 40, body: 28 };
const columnsOf = { row: cards => cards, column: () => 1, grid: () => 2 };
const tooLong = /is too long for its place/;

// One card: a panel in the surface colour with an accent rule, a title and
// an optional body. Its height follows its copy. Everything is measured in
// frame units, so the preview and the master agree on what fits.
function createCard(kit, { title, body }, number, width, scale, parts) {
  const { colours, spacing } = kit;
  // Positions rest on whole output pixels, which never changes what fits.
  const snap = length => Math.round(length * kit.density) / kit.density;
  const pad = spacing * scale;
  const inner = width - 2 * pad;
  const group = new THREE.Group();
  let bottom = pad;

  function add(part, gap) {
    parts.push(part.object);
    bottom += gap;
    kit.place(part.object, snap(pad), snap(bottom), 1);
    group.add(part.object);
    bottom += part.height;
  }

  const size = name => Math.round(full[name] * scale);
  add(kit.rect({ width: spacing * 1.5, height: spacing / 4, radius: spacing / 8, colour: colours.accent }), 0);
  add(kit.text({ name: `card ${number} title`, copy: title, size: size('title'), width: inner, colour: colours.text, weight: 700, lineHeight: 1.15, maxLines: 2 }), pad / 2);
  if (body) {
    add(kit.text({ name: `card ${number} body`, copy: body, size: size('body'), width: inner, colour: colours.mutedText, weight: 400, lineHeight: 1.3, maxLines: 3 }), pad / 4);
  }
  return { group, height: bottom + pad };
}

// The row's title and cards drawn in an arrangement at a share of their full
// size, with the height they need. The pieces to throw away are listed in parts.
function attempt(kit, { title, cards }, arrangement, scale) {
  const { content, colours, spacing, cornerRadius } = kit;
  const parts = [];
  const pad = spacing * scale;
  const columns = columnsOf[arrangement](cards.length);
  const cardWidth = (content.width - (columns - 1) * pad) / columns;
  const placed = [];
  let bottom = 0;

  if (title) {
    const heading = kit.text({ name: 'title', copy: title, size: Math.round(full.heading * scale), width: content.width, colour: colours.text, weight: 700, lineHeight: 1.1, maxLines: 2 });
    parts.push(heading.object);
    placed.push({ object: heading.object, x: 0, y: 0 });
    bottom = heading.height + pad * 1.5;
  }

  const drawn = cards.map((card, index) => createCard(kit, card, index + 1, cardWidth, scale, parts));
  const cardHeight = Math.max(...drawn.map(card => card.height));
  const rows = Math.ceil(cards.length / columns);
  drawn.forEach(({ group }, index) => {
    const panel = kit.rect({ width: cardWidth, height: cardHeight, radius: cornerRadius, colour: colours.surface });
    parts.push(panel.object);
    group.add(panel.object);
    placed.push({ object: group, x: (index % columns) * (cardWidth + pad), y: bottom + Math.floor(index / columns) * (cardHeight + pad) });
  });
  bottom += rows * cardHeight + (rows - 1) * pad;
  return { arrangement, scale, height: bottom, placed, parts };
}

function discard({ parts }) {
  for (const object of parts) {
    object.geometry.dispose();
    object.material.map?.dispose();
    object.material.dispose();
  }
}

// The largest share of full size at which an arrangement fits the content box.
// A word wider than its place only means that this share is too large.
function fit(kit, values, arrangement) {
  let tallest = null;
  let problem = null;
  for (const scale of scales) {
    let drawn;
    try {
      drawn = attempt(kit, values, arrangement, scale);
    } catch (error) {
      if (!tooLong.test(error.message)) throw error;
      problem ??= error;
      continue;
    }
    if (drawn.height <= kit.content.height) return { drawn };
    discard(drawn);
    tallest = drawn;
  }
  return { tallest, problem };
}

// A title and two to four cards in the middle of the content box. The cards
// stand in a column in a tall box, in a row in a wide one and in a grid of
// two columns between them. The type, padding and gaps come down together to
// 60 % of their full size, and the first arrangement that fits wins. The
// title enters first and the cards follow in the order they are listed.
export function create(kit, values, beat) {
  const { content, spacing } = kit;
  const wide = content.width > content.height * 1.25;
  const order = values.layout !== 'auto' ? [values.layout] : wide ? ['row', 'grid', 'column'] : ['column', 'grid', 'row'];
  const group = new THREE.Group();
  // Parts rest on whole output pixels, so their type is drawn sharp.
  const snap = length => Math.round(length * kit.density) / kit.density;

  const found = order.map(arrangement => fit(kit, values, arrangement));
  const fits = found.filter(({ drawn }) => drawn);
  const chosen = fits.find(({ drawn }) => drawn.scale >= comfortable) ?? fits.sort((a, b) => b.drawn.scale - a.drawn.scale)[0];
  if (!chosen) {
    const measured = found.find(({ tallest }) => tallest);
    if (!measured) throw found[0].problem;
    throw new Error(`component card-row is ${Math.ceil(measured.tallest.height - content.height)} units taller than the frame allows`);
  }
  for (const { drawn } of fits) if (drawn !== chosen.drawn) discard(drawn);

  const { placed, height } = chosen.drawn;
  const entries = placed.map(({ object, x, y }) => {
    group.add(object);
    return { object, x: snap(x), y: snap(y) };
  });
  const top = snap(content.y + (content.height - height) / 2);
  const rise = spacing * 2;
  // The vocabulary's stagger at the brand kit's delay, unless the beat names a motion.
  const motion = beat.motion ?? { name: 'stagger', delay: kit.motion.stagger };

  function update(context) {
    entries.forEach(({ object, x, y }, order) => {
      const arrived = kit.entry({ ...context, beat: { ...context.beat, motion } }, order, entries.length);
      kit.place(object, content.x + x, top + y + (1 - arrived) * rise);
      fade(object, arrived);
    });
  }

  return { object: group, update };
}
