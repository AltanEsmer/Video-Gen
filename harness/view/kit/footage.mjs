// Footage in a component: a recording the timeline names, played frame by
// frame. The browser never plays a recording. The render command decodes the
// frames it needs with FFmpeg at 30 fps into its staging area and serves them
// at /footage/<start frame of the beat>/<footage frame>.png, where footage
// frame n is the n-th frame of the recording conformed to 30 fps. The film
// frame f of a beat that starts at film frame s shows footage frame
// round(start * 30) + f - s, so every shutter sample of one film frame shows
// the same footage frame.

export const footageExtensions = ['.mp4', '.mov', '.webm'];

// The first footage frame a beat shows, for a start offset in seconds.
export const firstFootageFrame = (start, fps) => Math.round((start ?? 0) * fps);

// A slot for one of the timeline's recordings, named as the timeline's assets
// name it. `start` names the component's setting that holds the offset in
// seconds, which the render command reads to decode the right range.
export function footage({ start = 'start' } = {}) {
  return {
    required: false,
    slot: true,
    group: 'picture',
    footage: { start },
    fallback: null,
    check(value, { assets = {} } = {}) {
      if (typeof value !== 'string' || !Object.hasOwn(assets, value)) return 'must name one of the timeline\'s assets';
      const file = assets[value].toLowerCase();
      return footageExtensions.some(extension => file.endsWith(extension)) ? null : 'must name an MP4, MOV or WebM recording';
    },
  };
}

// The footage a beat plays. `prepare(context)` loads the frame that the
// context's film frame shows, and `at(context)` returns it for a synchronous
// draw. A frame that was not prepared is an error, never a stale picture.
export function createFootage({ asset, start = 0 }, beat, fps) {
  const first = firstFootageFrame(start, fps);
  const loaded = new Map();
  const number = ({ frame }) => first + frame - beat.startFrame;

  return {
    async prepare(context) {
      const index = number(context);
      if (loaded.has(index)) return;
      const source = new Image();
      source.src = `/footage/${beat.startFrame}/${index}.png`;
      try {
        await source.decode();
      } catch {
        throw new Error(`footage "${asset}" frame ${index} cannot be loaded`);
      }
      loaded.set(index, source);
      // A transition draws a beat at a frame and the outgoing beat at its
      // last frame, so a few frames are kept and the rest are released.
      while (loaded.size > 4) loaded.delete(loaded.keys().next().value);
    },

    at(context) {
      const index = number(context);
      const source = loaded.get(index);
      if (!source) throw new Error(`footage "${asset}" frame ${index} was drawn before it was prepared`);
      return { index, source };
    },
  };
}
