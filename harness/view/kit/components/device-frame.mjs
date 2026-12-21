import * as THREE from 'three';
import { createImage, fit, image } from '../image.mjs';
import { createFootage, footage } from '../footage.mjs';
import { choice, number, text } from '../settings.mjs';

export const settings = {
  device: choice(['phone', 'browser'], 'phone'),
  image: image(),
  footage: footage(),
  start: number(0, 36000, 0),
  fit: fit(),
  caption: text({ optional: true }),
};

const clamp = value => Math.min(1, Math.max(0, value));

// A phone: a body with a screen of 9 to 19.5 inside an even bezel, and a
// speaker pill over the top of the screen.
function phone(kit, box) {
  const { colours, spacing } = kit;
  const bezel = spacing / 2;
  const aspect = 9 / 19.5;
  const screenHeight = Math.min(box.height - 2 * bezel, (box.width - 2 * bezel) / aspect);
  const screenWidth = screenHeight * aspect;
  const width = screenWidth + 2 * bezel;
  const height = screenHeight + 2 * bezel;
  const radius = width * 0.14;
  const pill = { width: screenWidth * 0.3, height: screenWidth * 0.07 };
  return {
    width,
    height,
    radius,
    // `clear` is how far the speaker reaches down into the screen.
    screen: { x: bezel, y: bezel, width: screenWidth, height: screenHeight, radius: radius - bezel, clear: pill.height * 1.6 },
    parts: [{
      ...kit.rect({ ...pill, radius: pill.height / 2, colour: colours.surface }),
      x: (width - pill.width) / 2,
      y: bezel + pill.height * 0.6,
    }],
  };
}

// A browser window: a bar with three dots and an address field over a screen
// of 16 to 10. The window takes the brand kit's corner radius.
function browser(kit, box) {
  const { colours, spacing, cornerRadius } = kit;
  const bar = spacing * 2;
  const aspect = 16 / 10;
  const width = Math.min(box.width, (box.height - bar) * aspect);
  const screenHeight = width / aspect;
  const dot = spacing / 2;
  const field = { width: width * 0.5, height: bar / 2 };
  return {
    width,
    height: bar + screenHeight,
    radius: cornerRadius,
    screen: { x: 0, y: bar, width, height: screenHeight, radius: [0, 0, cornerRadius, cornerRadius] },
    parts: [
      ...[0, 1, 2].map(index => ({
        ...kit.rect({ width: dot, height: dot, radius: dot / 2, colour: colours.mutedText }),
        x: spacing + index * dot * 1.6,
        y: (bar - dot) / 2,
      })),
      {
        ...kit.rect({ ...field, radius: field.height / 2, colour: colours.background }),
        x: (width - field.width) / 2,
        y: (bar - field.height) / 2,
      },
    ],
  };
}

const devices = { phone, browser };

// A phone or a browser window holding an image, as large as the content box
// allows, with an optional caption under it. The device fades in while it
// rises into place, and the caption follows.
export async function create(kit, { device, image: asset, footage: recording, start, fit, caption }, beat) {
  const { content, colours, spacing } = kit;
  const line = caption && kit.text({
    copy: caption, size: 34, colour: colours.mutedText, width: content.width, weight: 600, align: 'center', lineHeight: 1.3,
  });
  const room = { width: content.width, height: content.height - (line ? line.height + spacing : 0) };
  const outline = spacing / 12;
  const shape = devices[device](kit, { width: room.width - 2 * outline, height: room.height - 2 * outline });

  // The body sits on a thin outline in the muted text colour, which keeps
  // its edge readable on a background close to the surface colour.
  const body = new THREE.Group();
  const materials = [];
  function add({ object }, x, y, z) {
    kit.place(object, x, y, z);
    body.add(object);
    materials.push(object.material);
  }
  add(kit.rect({
    width: shape.width + 2 * outline, height: shape.height + 2 * outline, radius: shape.radius + outline, colour: colours.mutedText,
  }), 0, 0, 0);
  add(kit.rect({ width: shape.width, height: shape.height, radius: shape.radius, colour: colours.surface }), outline, outline, 0.1);
  // The screen. Its content is set by the image box's show(), so a screen
  // that plays a frame sequence shows each frame's picture through it.
  const screen = await createImage(kit, { asset, fit, ...shape.screen });
  add(screen, outline + shape.screen.x, outline + shape.screen.y, 0.2);
  for (const part of shape.parts) add(part, outline + part.x, outline + part.y, 0.3);

  // A recording is drawn into the screen frame by frame. Its frames are
  // loaded by prepare() before each draw.
  const playing = recording && createFootage({ asset: recording, start }, beat, kit.fps);
  let shown = null;

  const group = new THREE.Group();
  group.add(body);
  if (line) group.add(line.object);
  const size = { width: shape.width + 2 * outline, height: shape.height + 2 * outline };
  const left = content.x + (content.width - size.width) / 2;
  const top = content.y + (room.height - size.height) / 2;
  const rise = spacing * 2;

  function update(context) {
    if (playing) {
      const { index, source } = playing.at(context);
      if (index !== shown) screen.show(source);
      shown = index;
    }
    const arrived = kit.entry(context, 0);
    kit.place(body, left, top + (1 - arrived) * rise);
    for (const material of materials) material.opacity = clamp(arrived);
    if (line) {
      const followed = kit.entry(context, 1);
      kit.place(line.object, content.x, top + size.height + spacing + (1 - followed) * rise);
      line.object.material.opacity = clamp(followed);
    }
  }

  return { object: group, update, prepare: playing && (context => playing.prepare(context)) };
}
