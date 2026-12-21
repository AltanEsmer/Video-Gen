const colour = '255, 0, 255';

// Marks the safe area on a copy of a drawn frame for a look review. What the
// platform's controls cover is tinted, and a line runs round the safe area
// just outside it, so the picture inside the safe area stays as drawn. The
// returned function copies the frame it is given at once, in the same task
// that drew it.
export async function createGuides() {
  const { frame, safeArea } = await (await fetch('/configuration.json')).json();
  return picture => drawGuides(picture, frame, safeArea);
}

function drawGuides(picture, frame, safeArea) {
  const canvas = document.createElement('canvas');
  canvas.width = picture.width;
  canvas.height = picture.height;
  const context = canvas.getContext('2d', { alpha: false });
  context.drawImage(picture, 0, 0);

  // Whole pixels, rounded outwards from the safe area.
  const scale = picture.width / frame.width;
  const left = Math.floor(safeArea.left * scale);
  const top = Math.floor(safeArea.top * scale);
  const right = Math.ceil((frame.width - safeArea.right) * scale);
  const bottom = Math.ceil((frame.height - safeArea.bottom) * scale);
  const line = Math.round(3 * scale);

  function fillOutside(style, reach) {
    context.fillStyle = style;
    context.beginPath();
    if (reach === undefined) context.rect(0, 0, canvas.width, canvas.height);
    else context.rect(left - reach, top - reach, right - left + 2 * reach, bottom - top + 2 * reach);
    context.rect(left, top, right - left, bottom - top);
    context.fill('evenodd');
  }
  fillOutside(`rgba(${colour}, 0.3)`);
  fillOutside(`rgb(${colour})`, line);
  return canvas;
}
