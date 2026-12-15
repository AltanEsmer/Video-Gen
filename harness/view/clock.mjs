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
  const { fps, scene, beats, frames, live, ...settings } = config;
  const { createFilm } = await import(scene);
  const film = await createFilm(settings);

  function draw(position) {
    const beatIndex = beats.findIndex(beat => position < beat.startFrame + beat.frameCount);
    const beat = beats[beatIndex];
    film.draw({
      time: position / fps,
      beatTime: (position - beat.startFrame) / fps,
      beatDuration: beat.frameCount / fps,
      beatIndex,
      beat,
    });
  }

  document.body.append(film.canvas);
  window.filmCanvas = film.canvas;
  window.drawFilmFrame = draw;
  draw(0);
  if (live) addSeekControl(draw, fps, frames);
  window.filmReady = true;
}

run().catch(error => {
  window.filmError = error.message;
});
