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
  layout: choice(['auto', 'row', 'column'], 'auto'),
};

// One card: a panel in the surface colour with an accent rule, a title and
// an optional body. Its height follows its copy.
function createCard(kit, { title, body }, width, snap) {
  const { colours, spacing } = kit;
  const inner = width - 2 * spacing;
  const group = new THREE.Group();
  let bottom = spacing;

  function add(part, gap) {
    bottom = snap(bottom + gap);
    kit.place(part.object, spacing, bottom, 1);
    group.add(part.object);
    bottom += part.height;
  }

  add(kit.rect({ width: spacing * 1.5, height: spacing / 4, radius: spacing / 8, colour: colours.accent }), 0);
  add(kit.text({ copy: title, size: 40, colour: colours.text, width: inner, weight: 700, lineHeight: 1.15 }), spacing / 2);
  if (body) {
    add(kit.text({ copy: body, size: 28, colour: colours.mutedText, width: inner, weight: 400, lineHeight: 1.3 }), spacing / 4);
  }
  return { group, height: bottom + spacing };
}

// A title and a row of cards in the middle of the content box. Unless the
// content box is clearly wider than it is tall, which a progress marker taking
// a line from a square box must not decide, the cards stand one below the other.
// The title enters first and the cards follow in the order they are listed.
export function create(kit, { title, cards, layout }, beat) {
  const { content, colours, spacing, cornerRadius } = kit;
  const group = new THREE.Group();
  const parts = [];
  // Parts rest on whole output pixels, so their type is drawn sharp.
  const snap = length => Math.round(length * kit.density) / kit.density;
  const sideBySide = layout === 'row' || (layout === 'auto' && content.width > content.height * 1.25);
  const cardWidth = sideBySide ? (content.width - (cards.length - 1) * spacing) / cards.length : content.width;
  let bottom = 0;

  if (title) {
    const heading = kit.text({ copy: title, size: 56, colour: colours.text, width: content.width, weight: 700, lineHeight: 1.1 });
    parts.push({ object: heading.object, x: 0, y: 0 });
    bottom = heading.height + spacing * 1.5;
  }

  const drawn = cards.map(card => createCard(kit, card, cardWidth, snap));
  const cardHeight = Math.max(...drawn.map(card => card.height));
  drawn.forEach(({ group: card }, index) => {
    const panel = kit.rect({ width: cardWidth, height: cardHeight, radius: cornerRadius, colour: colours.surface });
    card.add(panel.object);
    const step = sideBySide ? cardWidth + spacing : cardHeight + spacing;
    parts.push({ object: card, x: snap(sideBySide ? index * step : 0), y: snap(bottom + (sideBySide ? 0 : index * step)) });
  });
  bottom += sideBySide ? cardHeight : cards.length * (cardHeight + spacing) - spacing;
  if (bottom > content.height) {
    throw new Error(`component card-row is ${Math.ceil(bottom - content.height)} units taller than the frame allows`);
  }
  for (const part of parts) group.add(part.object);

  const top = snap(content.y + (content.height - bottom) / 2);
  const rise = spacing * 2;
  // The vocabulary's stagger at the brand kit's delay, unless the beat names a motion.
  const motion = beat.motion ?? { name: 'stagger', delay: kit.motion.stagger };

  function update(context) {
    parts.forEach(({ object, x, y }, order) => {
      const arrived = kit.entry({ ...context, beat: { ...context.beat, motion } }, order);
      kit.place(object, content.x + x, top + y + (1 - arrived) * rise);
      fade(object, arrived);
    });
  }

  return { object: group, update };
}
