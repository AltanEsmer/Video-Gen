import { createShutter } from './shutter.mjs';

function addSeekControl(draw, fps, frames) {
  document.body.classList.add('live');
  const label = document.createElement('label');
  label.textContent = 'Seek to seconds';
  const input = document.createElement('input');
  input.type = 'number';
  input.min = '0';
  input.max = String((frames - 1) / fps);
  input.step = 'any';
  input.value = '0.000';
  input.addEventListener('input', () => {
    if (input.validity.valid && input.value !== '') draw(input.valueAsNumber * fps);
  });
  label.append(input);
  document.body.append(label);
}

async function run() {
  const config = await (await fetch('/configuration.json')).json();
  const { fps, scene, beats, frames, live, shutterSamples, ...settings } = config;
  const { createFilm } = await import(scene);
  const film = await createFilm({ ...settings, beats, fps });

  const findBeat = position => beats.findIndex(beat => position < beat.startFrame + beat.frameCount);

  function contextAt(position, anchor = position) {
    const beatIndex = findBeat(anchor);
    const beat = beats[beatIndex];
    return {
      beats, fps,
      time: position / fps,
      frame: Math.floor(anchor),
      beatTime: (position - beat.startFrame) / fps,
      beatDuration: beat.frameCount / fps,
      beatIndex,
      beat,
    };
  }

  function draw(position, anchor = position) {
    film.draw(contextAt(position, anchor));
  }

  // A film may prepare a frame before it is drawn: load the footage or the
  // image that the frame shows. The step is asynchronous and the draw is
  // not, and a frame is prepared once for all its shutter samples, which
  // differ from it only in time within the same beat.
  async function drawFrame(position) {
    await film.prepare?.(contextAt(position));
    shutter.capture(position);
  }

  const shutter = createShutter(film, draw, shutterSamples, position => beats[findBeat(position)]);
  document.body.append(shutter.canvas);
  window.filmCanvas = shutter.canvas;
  window.drawFilmFrame = drawFrame;
  await drawFrame(0);
  if (live) addSeekControl(drawFrame, fps, frames);
  window.filmReady = true;
}

run().catch(error => {
  window.filmError = error.message;
});
