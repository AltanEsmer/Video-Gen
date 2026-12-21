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
// The label keeps to one line and the title and supporting line to three
// each. The title takes the height the other parts leave in the box.
export function create(kit, { label, title, supporting, align, titleSize }) {
  const { content, colours, spacing } = kit;
  const copy = { width: content.width, align };
  const gap = spacing / 2;
  const stack = [];
  let left = content.height;

  function add(part, order, gapAbove = 0) {
    if (!part) return;
    stack.push({ part, order, gapAbove });
    left -= part.height + gapAbove;
  }

  add(kit.rect({ width: spacing * 3, height: spacing / 3, radius: spacing / 6, colour: colours.accent }), 0);
  add(label && kit.text({
    ...copy, name: 'label', copy: label, size: 28, minSize: 22, maxLines: 1,
    colour: colours.mutedText, weight: 600, tracking: 0.08,
  }), 0, gap);
  const below = supporting && kit.text({
    ...copy, name: 'supporting', copy: supporting, size: 38, minSize: 30, maxLines: 3,
    colour: colours.mutedText, weight: 400, lineHeight: 1.3,
  });
  if (below) left -= below.height + gap;
  add(kit.text({
    ...copy, name: 'title', copy: title, size: titleSize, minSize: Math.round(titleSize * minTitleShare),
    maxLines: 3, height: left, colour: colours.text, weight: 700, lineHeight: 1.08,
  }), 1);
  if (below) stack.push({ part: below, order: 2, gapAbove: gap });

  const group = new THREE.Group();
  const rows = [];
  let bottom = 0;
  for (const { part, order, gapAbove } of stack) {
    const x = align === 'center' ? (content.width - part.width) / 2 : 0;
    rows.push({ part, order, x, y: bottom + gapAbove });
    group.add(part.object);
    bottom += gapAbove + part.height;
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
