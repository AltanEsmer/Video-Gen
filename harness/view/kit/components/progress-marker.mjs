import * as THREE from 'three';
import { choice } from '../settings.mjs';

export const settings = {
  position: choice(['top', 'bottom'], 'top'),
};

const clamp = value => Math.min(1, Math.max(0, value));

// A line of one segment for each beat along the top or the bottom of the
// content box. The segments up to the beat that is playing are in the
// accent, and that beat's own segment fills as the beat enters. A timeline
// turns the marker on for all its beats, and the marker returns the content
// box that is left for their components.
export function create(kit, { position }) {
  const { content, colours, spacing } = kit;
  const height = spacing / 4;
  const gap = spacing / 3;
  const band = height + spacing;
  const y = position === 'top' ? content.y : content.y + content.height - height;
  const group = new THREE.Group();
  let fills;

  function build(count) {
    const width = (content.width - (count - 1) * gap) / count;
    const segment = colour => kit.rect({ width, height, radius: height / 2, colour }).object;
    return Array.from({ length: count }, (_, index) => {
      const track = segment(colours.mutedText);
      track.material.opacity = 0.3;
      const fill = segment(colours.accent);
      for (const [layer, part] of [track, fill].entries()) {
        kit.place(part, content.x + index * (width + gap), y, 2 + layer);
        group.add(part);
      }
      return fill;
    });
  }

  function update(context) {
    fills ??= build(context.beats.length);
    fills.forEach((fill, index) => {
      const filled = index < context.beatIndex ? 1 : index > context.beatIndex ? 0 : clamp(kit.entry(context));
      fill.visible = filled > 0;
      fill.scale.x = filled;
    });
  }

  return {
    object: group,
    update,
    content: { ...content, y: content.y + (position === 'top' ? band : 0), height: content.height - band },
  };
}
