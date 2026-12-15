export function createShutter(film, draw, samples, beatAt) {
  if (samples === 1) return { canvas: film.canvas, capture: draw };

  const canvas = document.createElement('canvas');
  canvas.width = film.canvas.width;
  canvas.height = film.canvas.height;
  const context = canvas.getContext('2d', { alpha: false });

  function capture(position) {
    const { startFrame, frameCount } = beatAt(position);
    const last = startFrame + frameCount - 1e-8;
    // A centred half-frame exposure. At a beat boundary all samples use
    // the new beat, so the first frame of a cut cannot leak the old one.
    for (let sample = 0; sample < samples; sample++) {
      const offset = (sample / (samples - 1) - 0.5) * 0.5;
      const time = Math.min(last, Math.max(startFrame, position + offset));
      draw(time, position);
      context.globalAlpha = 1 / (sample + 1);
      context.drawImage(film.canvas, 0, 0);
    }
  }

  return { canvas, capture };
}
