import * as THREE from 'three';
import { createImage, fit, image } from '../image.mjs';
import { number, text } from '../settings.mjs';

export const settings = {
  image: image(),
  fit: fit(),
  aspect: number(0.5, 2, 1),
  caption: text({ optional: true }),
};

const clamp = value => Math.min(1, Math.max(0, value));

// An image on a panel in the surface colour, as large as the content box
// allows, with an optional caption under it. The image sits one spacing unit
// inside the panel, and both take the brand kit's corner radius. The panel
// fades in while it rises into place, and the caption follows.
export async function create(kit, { image: asset, fit, aspect, caption }) {
  const { content, colours, spacing, cornerRadius } = kit;
  const line = caption && kit.text({
    copy: caption, size: 34, colour: colours.mutedText, width: content.width, weight: 600, align: 'center', lineHeight: 1.3,
  });
  const room = { width: content.width, height: content.height - (line ? line.height + spacing : 0) };
  const height = Math.min(room.height - 2 * spacing, (room.width - 2 * spacing) / aspect);
  const picture = await createImage(kit, { asset, fit, width: height * aspect, height, radius: cornerRadius });
  const panel = kit.rect({
    width: picture.width + 2 * spacing, height: height + 2 * spacing, radius: cornerRadius, colour: colours.surface,
  });

  const body = new THREE.Group();
  body.add(panel.object, picture.object);
  kit.place(picture.object, spacing, spacing, 0.1);
  const group = new THREE.Group();
  group.add(body);
  if (line) group.add(line.object);
  const left = content.x + (content.width - panel.width) / 2;
  const top = content.y + (room.height - panel.height) / 2;
  const rise = spacing * 2;

  function update(context) {
    const arrived = kit.entry(context, 0);
    kit.place(body, left, top + (1 - arrived) * rise);
    panel.object.material.opacity = clamp(arrived);
    picture.object.material.opacity = clamp(arrived);
    if (line) {
      const followed = kit.entry(context, 1);
      kit.place(line.object, content.x, top + panel.height + spacing + (1 - followed) * rise);
      line.object.material.opacity = clamp(followed);
    }
  }

  return { object: group, update };
}
