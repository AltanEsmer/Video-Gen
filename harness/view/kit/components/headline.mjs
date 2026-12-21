import * as THREE from 'three';
import { choice, number, text } from '../settings.mjs';

export const settings = {
  label: text({ optional: true }),
  title: text(),
  supporting: text({ optional: true }),
  align: choice(['left', 'center'], 'left'),
  titleSize: number(40, 160, 88),
};

// A title too long for its place comes down to this share of its size.
const minTitleShare = 0.6;

const clamp = value => Math.min(1, Math.max(0, value));

// An accent rule and a label, a title and a supporting line, stacked in the
// middle of the content box. The three enter in turn and rise into place.
export function create(kit, { label, title, supporting, align, titleSize }) {
  const { content, colours, spacing } = kit;
  const group = new THREE.Group();
  const rows = [];
  let bottom = 0;

  function add(part, order, gap) {
    const y = rows.length ? bottom + gap : 0;
    const x = align === 'center' ? (content.width - part.width) / 2 : 0;
    rows.push({ part, order, x, y });
    group.add(part.object);
    bottom = y + part.height;
  }

  const copy = { width: content.width, align };
  add(kit.rect({ width: spacing * 3, height: spacing / 3, radius: spacing / 6, colour: colours.accent }), 0, 0);
  if (label) {
    add(kit.text({ ...copy, copy: label, size: 28, colour: colours.mutedText, weight: 600, tracking: 0.08 }), 0, spacing / 2);
  }
  add(kit.text({
    ...copy, name: 'title', copy: title, size: titleSize, minSize: Math.round(titleSize * minTitleShare),
    colour: colours.text, weight: 700, lineHeight: 1.08,
  }), 1, 0);
  if (supporting) {
    add(kit.text({ ...copy, copy: supporting, size: 38, colour: colours.mutedText, weight: 400, lineHeight: 1.3 }), 2, spacing / 2);
  }

  const top = content.y + (content.height - bottom) / 2;
  const rise = spacing * 2;

  function update(context) {
    for (const { part, order, x, y } of rows) {
      const arrived = kit.entry(context, order);
      kit.place(part.object, content.x + x, top + y + (1 - arrived) * rise);
      part.object.material.opacity = clamp(arrived);
    }
  }

  return { object: group, update };
}
