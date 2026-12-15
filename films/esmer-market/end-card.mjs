import * as THREE from 'three';
import { createFinishing, enableSoftShadows } from '../../harness/view/finishing.mjs';
import { sampleMotion } from '../../harness/view/motion.mjs';

const pine = '#173e30';
const paper = '#faf6eb';
const rust = '#a13c28';
const scale = 120;

async function loadFont(url, unicodeRange) {
  const face = new FontFace('Noto Sans', `url("${url}")`, {
    weight: '100 900',
    unicodeRange,
  });
  document.fonts.add(await face.load());
}

function canvasPlane(width, height, paint) {
  const canvas = document.createElement('canvas');
  canvas.width = width * scale;
  canvas.height = height * scale;
  const context = canvas.getContext('2d');
  paint(context, canvas.width, canvas.height);
  const texture = new THREE.CanvasTexture(canvas);
  texture.colorSpace = THREE.SRGBColorSpace;
  texture.anisotropy = 4;
  const face = new THREE.MeshBasicMaterial({ map: texture, transparent: true });
  const mesh = new THREE.Mesh(new THREE.PlaneGeometry(width, height), face);
  return { mesh, context, texture };
}

function label(context, copy, x, y, color, size, weight, tracking = 0) {
  context.fillStyle = color;
  context.font = `${weight} ${size}px "Noto Sans"`;
  context.textAlign = 'center';
  context.letterSpacing = `${tracking}px`;
  context.fillText(copy, x, y);
}

function roundedRect(width, height, radius) {
  const x = width / 2;
  const y = height / 2;
  const outline = new THREE.Shape();
  outline.moveTo(-x + radius, -y);
  outline.lineTo(x - radius, -y);
  outline.quadraticCurveTo(x, -y, x, -y + radius);
  outline.lineTo(x, y - radius);
  outline.quadraticCurveTo(x, y, x - radius, y);
  outline.lineTo(-x + radius, y);
  outline.quadraticCurveTo(-x, y, -x, y - radius);
  outline.lineTo(-x, -y + radius);
  outline.quadraticCurveTo(-x, -y, -x + radius, -y);
  return outline;
}

function makeBackground() {
  const { mesh } = canvasPlane(9, 16, (context, w, h) => {
    const light = context.createRadialGradient(0.52 * w, 0.35 * h, 0, 0.52 * w, 0.35 * h, 0.69 * h);
    light.addColorStop(0, '#315745');
    light.addColorStop(0.62, '#142f28');
    light.addColorStop(1, '#091917');
    context.fillStyle = light;
    context.fillRect(0, 0, w, h);

    // Let the lamp under the sign graze the wall within the arch.
    context.save();
    context.translate(w / 2, h * 0.547);
    context.scale(1, 0.37);
    const spill = context.createRadialGradient(0, 0, 0, 0, 0, w * 0.46);
    spill.addColorStop(0, '#ffdc8c');
    spill.addColorStop(0.38, '#ffbb5da6');
    spill.addColorStop(1, '#ffba5700');
    context.fillStyle = spill;
    context.fillRect(-w / 2, -w / 2, w, w);
    context.restore();

    context.strokeStyle = '#e5c79220';
    context.lineWidth = 2;
    context.beginPath();
    context.moveTo(w * 0.09, h * 0.73);
    context.lineTo(w * 0.09, h * 0.30);
    context.ellipse(w * 0.5, h * 0.30, w * 0.41, h * 0.23, 0, Math.PI, 2 * Math.PI);
    context.lineTo(w * 0.91, h * 0.73);
    context.stroke();
  });
  mesh.position.z = -0.5;
  return mesh;
}

function makeSign() {
  const sign = new THREE.Group();
  sign.position.set(0, 1.32, 0.4);

  const edge = new THREE.Mesh(
    new THREE.ExtrudeGeometry(roundedRect(7.10, 4.65, 0.24), {
      depth: 0.17, bevelThickness: 0.055, bevelSize: 0.055, bevelSegments: 3,
    }),
    new THREE.MeshStandardMaterial({ color: '#b39561', metalness: 0.38, roughness: 0.48 }),
  );
  sign.add(edge);

  const face = new THREE.Mesh(
    new THREE.ShapeGeometry(roundedRect(6.99, 4.54, 0.21)),
    new THREE.MeshBasicMaterial({ color: pine }),
  );
  face.position.z = 0.230;
  sign.add(face);

  const graphic = canvasPlane(6.99, 4.54, () => {});
  graphic.mesh.position.z = 0.235;
  sign.add(graphic.mesh);
  return { sign, graphic, edge };
}

function paintSign(graphic, text) {
  const { context, texture } = graphic;
  const { width, height } = context.canvas;
  context.clearRect(0, 0, width, height);
  context.strokeStyle = '#d1b57c72';
  context.lineWidth = 1.8;
  context.beginPath();
  context.roundRect(24, 24, width - 48, height - 48, 14);
  context.stroke();

  const time = text.match(/^(.*?)\b(\d{2}:\d{2})(.*)$/u);
  if (time) {
    const segments = [
      { copy: time[1], size: 38, weight: 560, color: paper },
      { copy: time[2], size: time[1] ? 123 : 171, weight: 760, color: paper },
      { copy: time[3], size: 38, weight: 560, color: paper },
    ];
    context.letterSpacing = '0px';
    context.textAlign = 'left';
    const widths = segments.map(({ copy, size, weight }) => {
      context.font = `${weight} ${size}px "Noto Sans"`;
      return context.measureText(copy).width;
    });
    let x = (width - widths.reduce((total, segment) => total + segment, 0)) / 2;
    segments.forEach(({ copy, size, weight, color }, index) => {
      context.font = `${weight} ${size}px "Noto Sans"`;
      context.fillStyle = color;
      context.fillText(copy, x, time[1] ? 323 : 338);
      x += widths[index];
    });
  } else {
    label(context, text, width / 2, 305, paper, 53, 650);
  }
  texture.needsUpdate = true;
}

function makeFooter(logo) {
  const footer = canvasPlane(5.45, 1.48, (context, w, h) => {
    context.beginPath();
    context.roundRect(0, 0, w, h, 22);
    context.clip();
    context.fillStyle = paper;
    context.fillRect(0, 0, w, h);
    context.fillStyle = rust;
    context.fillRect(0, h - 6, w, 6);
    const logoWidth = w - 24;
    const logoHeight = logoWidth * logo.height / logo.width;
    context.drawImage(logo, (w - logoWidth) / 2, (h - logoHeight) / 2 - 3, logoWidth, logoHeight);
  }).mesh;
  footer.position.set(0, -4.13, 0);
  return footer;
}

export async function createFilm({ width, height, assets, name }) {
  // The subsets are complementary. The Latin Extended face supplies Turkish glyphs.
  await Promise.all([
    loadFont(assets.fontLatin, 'U+0000-00FF,U+0131,U+0152-0153,U+02BB-02BC,U+02C6,U+02DA,U+02DC,U+0304,U+0308,U+0329,U+2000-206F,U+20AC,U+2122'),
    loadFont(assets.fontLatinExtended, 'U+0100-02BA,U+02BD-02C5,U+02C7-02CC,U+02CE-02D7,U+02DD-02FF,U+0304,U+0308,U+0329,U+1D00-1DBF,U+1E00-1E9F,U+2020,U+20A0-20AB,U+20AD-20C0,U+2113'),
  ]);
  const logo = new Image();
  logo.src = assets.logo;
  await logo.decode();

  const renderer = new THREE.WebGLRenderer({ antialias: true, preserveDrawingBuffer: true });
  renderer.setSize(width, height);
  const scene = new THREE.Scene();
  const camera = new THREE.OrthographicCamera(-4.5, 4.5, 8, -8, 0.1, 50);
  camera.position.z = 11;
  scene.add(makeBackground());
  // Protect the brand artwork and informational text from lens effects.
  const overlays = name === 'master' ? new THREE.Scene() : scene;
  overlays.add(makeFooter(logo));

  const key = new THREE.DirectionalLight('#f8dfaf', 2.4);
  key.position.set(-4, 5, 7);
  scene.add(key, new THREE.AmbientLight('#a0b7ad', 0.72));

  const { sign, graphic, edge } = makeSign();
  scene.add(sign);

  if (name === 'master') {
    enableSoftShadows(renderer, key, { radius: 7 });
    edge.castShadow = true;
    const receiver = new THREE.Mesh(
      new THREE.PlaneGeometry(9, 16),
      new THREE.ShadowMaterial({ opacity: 0.32 }),
    );
    receiver.position.z = -0.48;
    receiver.receiveShadow = true;
    scene.add(receiver);
  }
  const finish = createFinishing(renderer, camera, name, {
    overlay: overlays, focusDistance: 10.36, focusTolerance: 0.52,
    focusRange: 0.62, maxBlur: 5, bloomStrength: 0.22, grain: 0.022,
  });

  const captions = canvasPlane(9, 16, () => {});
  captions.mesh.position.z = 0.08;
  overlays.add(captions.mesh);
  let lastBeat;

  function draw({ beat, beatTime, beatDuration, frame }) {
    if (beat !== lastBeat) {
      const [heading = '', promise = beat.title, location = ''] = beat.text ?? [];
      paintSign(graphic, promise);
      const { context, texture } = captions;
      const { width: w, height: h } = context.canvas;
      context.clearRect(0, 0, w, h);
      label(context, heading, w / 2, 368, '#eee3cb', 42, 540, 0.5);
      label(context, location, w / 2, 1650, paper, 46, 620);
      texture.needsUpdate = true;
      lastBeat = beat;
    }

    const progress = beatTime / beatDuration;
    const motion = beat.motion ?? {
      name: 'follow-through',
      damping: 5 * beatDuration,
      frequency: 7 * beatDuration / (2 * Math.PI),
    };
    const remaining = settings => 1 - sampleMotion(settings, progress);
    const secondary = scale => motion.name === 'follow-through'
      ? { ...motion, frequency: (motion.frequency ?? 1.5) * scale }
      : motion;
    sign.rotation.y = -0.17 * remaining(motion);
    sign.rotation.z = 0.052 * remaining(secondary(9 / 7));
    sign.position.y = 1.32 - 0.27 * remaining(secondary(0));
    finish(scene, frame);
  }

  return { canvas: renderer.domElement, draw };
}
