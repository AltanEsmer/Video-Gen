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
  const film = await createFilm({ ...settings, beats });

  const findBeat = position => beats.findIndex(beat => position < beat.startFrame + beat.frameCount);

  function draw(position, anchor = position) {
    const beatIndex = findBeat(anchor);
    const beat = beats[beatIndex];
    film.draw({
      beats, fps,
      time: position / fps,
      frame: Math.floor(anchor),
      beatTime: (position - beat.startFrame) / fps,
      beatDuration: beat.frameCount / fps,
      beatIndex,
      beat,
    });
  }

  const shutter = createShutter(film, draw, shutterSamples, position => beats[findBeat(position)]);
  document.body.append(shutter.canvas);
  window.filmCanvas = shutter.canvas;
  window.drawFilmFrame = shutter.capture;
  shutter.capture(0);
  if (live) addSeekControl(shutter.capture, fps, frames);
  window.filmReady = true;
}

run().catch(error => {
  window.filmError = error.message;
});
