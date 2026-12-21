import * as THREE from 'three';
import { sampleMotion } from '../../motion.mjs';
import { fade } from '../fade.mjs';
import { choice, number, text } from '../settings.mjs';

const largest = 999999999;
const mostDecimals = 3;

// How a notation writes the thousands and the decimals, named by an example.
const notations = {
  '1234.5': { group: '', decimal: '.' },
  '1234,5': { group: '', decimal: ',' },
  '1,234.5': { group: ',', decimal: '.' },
  '1.234,5': { group: '.', decimal: ',' },
  '1 234,5': { group: ' ', decimal: ',' },
};

const decimalsOf = value => (String(value).split('.')[1] ?? '').length;

// The number the counter ends on. It is shown with the decimal places it is
// written with in the timeline.
const value = {
  required: true,
  fallback: 0,
  check: amount => Number.isFinite(amount) && amount >= 0 && amount <= largest
    && /^\d+(\.\d+)?$/.test(String(amount)) && decimalsOf(amount) <= mostDecimals
    ? null
    : `must be a number from 0 to ${largest} with at most ${mostDecimals} decimal places`,
};

export const settings = {
  value,
  prefix: text({ optional: true }),
  suffix: text({ optional: true }),
  label: text({ optional: true }),
  countDuration: number(0.2, 10, 1.2),
  notation: choice(Object.keys(notations), '1234.5'),
  size: number(80, 320, 200),
};

function write(units, decimals, { group, decimal }) {
  const digits = String(units).padStart(decimals + 1, '0');
  const whole = digits.slice(0, digits.length - decimals).replace(/\B(?=(\d{3})+$)/g, group);
  return decimals ? `${whole}${decimal}${digits.slice(-decimals)}` : whole;
}

// A number that counts up from zero to its value, with a label under it, in
// the middle of the content box. Every digit has a place of one width, set
// out for the final value from the right, so the digits that are showing
// never shift while the number grows.
export function create(kit, { value, prefix, suffix, label, countDuration, notation, size }, beat) {
  const { content, colours, spacing, density } = kit;
  if (countDuration >= beat.duration) {
    throw new Error(`component stat-counter setting "countDuration" must be shorter than the beat's ${beat.duration} seconds`);
  }

  const decimals = decimalsOf(value);
  const scale = 10 ** decimals;
  const final = write(Math.round(value * scale), decimals, notations[notation]);
  const measure = document.createElement('canvas').getContext('2d');
  const widthOf = (copy, at) => {
    measure.font = kit.font(700, at);
    return measure.measureText(copy).width;
  };
  // The width of the whole number at a size: the places of the final value
  // are as wide as the widest digit, and the marks and affixes are their own.
  const widthAt = at => {
    const digitWidth = Math.max(...'0123456789'.split('').map(digit => widthOf(digit, at)));
    return [...final].reduce((sum, character) => sum + (/\d/.test(character) ? digitWidth : widthOf(character, at)), 0)
      + (prefix ? widthOf(prefix, at) : 0) + (suffix ? widthOf(suffix, at) : 0);
  };
  // The number comes down from its size to 60 % of it to fit the content box.
  const smallest = Math.round(size * 0.6);
  let drawn = size;
  while (drawn > smallest && widthAt(drawn) > content.width) drawn -= 2;
  drawn = Math.max(drawn, smallest);
  const type = { size: drawn, colour: colours.text, weight: 700, lineHeight: 1 };
  measure.font = kit.font(type.weight, drawn);
  const widthOfDrawn = copy => measure.measureText(copy).width;
  const snap = length => Math.round(length * density) / density;

  // One drawing of each digit, shared by every place that shows it.
  const digitWidth = Math.max(...'0123456789'.split('').map(widthOfDrawn));
  const digits = '0123456789'.split('').map(digit => kit.text({ ...type, copy: digit, width: digitWidth, align: 'center' }));
  const row = new THREE.Group();
  const fixed = copy => {
    const part = kit.text({ ...type, copy, width: widthOfDrawn(copy) + 1 });
    row.add(part.object);
    return { ...part, advance: widthOfDrawn(copy) };
  };
  const before = prefix ? fixed(prefix) : null;
  const after = suffix ? fixed(suffix) : null;

  // The places of the final value, measured from the left of the number.
  let right = 0;
  const places = final.split('').map(character => {
    const isDigit = /\d/.test(character);
    const place = isDigit
      ? { object: new THREE.Mesh(digits[0].object.geometry, new THREE.MeshBasicMaterial({ map: digits[0].object.material.map, transparent: true })) }
      : fixed(character);
    if (isDigit) row.add(place.object);
    const left = right;
    right += isDigit ? digitWidth : place.advance;
    return { ...place, isDigit, left };
  });
  const width = (before?.advance ?? 0) + right + (after?.advance ?? 0);
  if (width > content.width) {
    throw new Error(`component stat-counter is ${Math.ceil(width - content.width)} units wider than the frame allows even at 60 % of its size. Reduce setting "size"`);
  }

  const group = new THREE.Group();
  group.add(row);
  let height = digits[0].height;
  let caption = null;
  if (label) {
    caption = kit.text({ name: 'label', copy: label, size: 38, minSize: 28, maxLines: 2, colour: colours.mutedText, width: content.width, weight: 400, lineHeight: 1.3, align: 'center' });
    group.add(caption.object);
    height += spacing / 2 + caption.height;
  }

  const top = snap(content.y + (content.height - height) / 2);
  const start = content.x + (content.width - width) / 2 + (before?.advance ?? 0);
  for (const place of places) kit.place(place.object, snap(start + place.left), 0);
  if (after) kit.place(after.object, snap(start + right), 0);
  const rise = spacing * 2;

  function update(context) {
    // The number changes with the film frame, so every shutter sample of a
    // frame shows the same digits. The beat's last frame always shows the value.
    const countFrames = Math.min(Math.round(countDuration * context.fps), beat.frameCount - 1);
    const elapsed = (context.frame - beat.startFrame) / countFrames;
    const shown = elapsed >= 1
      ? final
      : write(Math.floor(value * scale * sampleMotion({ name: 'ease-out-cubic' }, elapsed)), decimals, notations[notation]);
    const hidden = final.length - shown.length;
    places.forEach((place, index) => {
      place.object.visible = index >= hidden;
      if (place.isDigit && index >= hidden) place.object.material.map = digits[Number(shown[index - hidden])].object.material.map;
    });
    if (before) kit.place(before.object, snap(start + places[hidden].left - before.advance), 0);

    const arrived = kit.entry(context, 0, 2);
    kit.place(row, 0, top + (1 - arrived) * rise);
    fade(row, arrived);
    if (caption) {
      const captionArrived = kit.entry(context, 1, 2);
      kit.place(caption.object, content.x, top + digits[0].height + spacing / 2 + (1 - captionArrived) * rise);
      fade(caption.object, captionArrived);
    }
  }

  return { object: group, update };
}
