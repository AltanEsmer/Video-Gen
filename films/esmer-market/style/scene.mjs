import * as THREE from 'three';
import { createFinishing, enableSoftShadows } from '/harness/view/finishing.mjs';
import { ball, box, brand, material, mesh, panel, plate, texture } from './mesh.mjs';
import { buildSet, directions } from './set.mjs';

const signY = 3.46;
const signZ = 0.18;

async function loadNotoSans(assets) {
  const fonts = [
    [assets.fontLatin, 'U+0000-00FF,U+0131,U+0152-0153,U+2000-206F'],
    [assets.fontLatinExtended, 'U+0100-0130,U+0132-0151,U+0154-02BA,U+02BD-02C5,U+02C7-02CC,U+02CE-02D7,U+02DD-02FF,U+0304,U+0308,U+0329,U+1D00-1DBF,U+1E00-1E9F,U+2020,U+20A0-20AB,U+20AD-20C0,U+2113'],
  ];
  await Promise.all(fonts.map(async ([url, unicodeRange]) => {
    const face = new FontFace('Noto Sans', `url("${url}")`, { weight: '100 900', unicodeRange });
    document.fonts.add(await face.load());
  }));
}

function centered(context, copy, x, y, { size, weight, color, tracking = 0, maxWidth }) {
  context.font = `${weight} ${size}px "Noto Sans"`;
  context.fillStyle = color;
  context.textAlign = 'center';
  context.letterSpacing = `${tracking}px`;
  context.fillText(copy, x, y, maxWidth);
}

function hoursMap(style, lines) {
  return texture((context, w, h) => {
    const corner = style.tiles ? 48 : 92;
    const gradient = context.createLinearGradient(0, 0, 0, h);
    gradient.addColorStop(0, style.tiles ? '#224e44' : '#275441');
    gradient.addColorStop(0.58, brand.pine);
    gradient.addColorStop(1, '#133829');
    context.fillStyle = gradient;
    context.beginPath();
    context.roundRect(0, 0, w, h, corner);
    context.fill();
    context.strokeStyle = style.line;
    context.lineWidth = 3.2;
    context.beginPath();
    context.roundRect(20, 20, w - 40, h - 40, corner - 12);
    context.stroke();

    const [opening = 'Her gece', hours = '01:00’e kadar açık'] = lines;
    centered(context, opening, w / 2, 132, {
      size: style.tiles ? 64 : 57, weight: 710, color: '#f5e1ba',
      tracking: style.tiles ? 3 : 6, maxWidth: w - 160,
    });
    const time = hours.match(/^(\d{2}:\d{2})(.*)$/u);
    if (!time) {
      centered(context, hours, w / 2, 320, { size: 105, weight: 780, color: brand.paper, maxWidth: w - 150 });
      return;
    }
    const [, digits, suffix] = time;
    const digitStyle = `790 ${style.tiles ? 184 : 192}px "Noto Sans"`;
    const suffixStyle = '690 102px "Noto Sans"';
    context.letterSpacing = '0px';
    context.font = digitStyle;
    const digitsWidth = context.measureText(digits).width;
    context.font = suffixStyle;
    const suffixWidth = context.measureText(suffix).width;
    const scale = Math.min(1, (w - 144) / (digitsWidth + suffixWidth));
    context.save();
    context.translate(w / 2, 353);
    context.scale(scale, scale);
    context.textAlign = 'left';
    context.fillStyle = brand.paper;
    context.font = digitStyle;
    const left = -(digitsWidth + suffixWidth) / 2;
    context.fillText(digits, left, 0);
    context.font = suffixStyle;
    context.fillText(suffix, left + digitsWidth, 0);
    context.restore();
  }, 1280, 494);
}

function hangers(scene, style) {
  const metal = material(style.trim, 0.42, { metalness: 0.46 });
  for (const x of [-1.04, 1.04]) {
    const anchor = box(scene, 0.13, 0.11, 0.3, metal, x, 4.43, -0.42);
    anchor.rotation.x = -0.14;
    for (let index = 0; index < 6; index++) {
      const ring = mesh(scene, new THREE.TorusGeometry(0.047, 0.013, 8, 24), metal,
        x, 4.38 - index * 0.052, signZ - 0.065);
      ring.rotation.y = Math.PI / 2 * (index % 2);
    }
    box(scene, 0.057, 0.08, 0.76, metal, x, 4.43, -0.16);
  }
  return metal;
}

function buildSign(scene, style) {
  const sign = new THREE.Group();
  sign.position.set(0, signY, signZ);
  scene.add(sign);
  const metal = hangers(scene, style);
  const pine = material(brand.pine, style.tiles ? 0.37 : 0.72);
  const edge = style.tiles ? 0.15 : 0.29;
  panel(sign, 3.64, 1.44, edge + 0.02, 0.16, metal, 0, 0, 0);
  panel(sign, 3.50, 1.30, edge, 0.018, pine, 0, 0, 0.164);
  const art = plate(sign, 3.49, 1.29, null, 0, 0, 0.184, { depthWrite: true });
  for (const x of [-1.68, 1.68]) {
    for (const y of [-0.515, 0.515]) ball(sign, metal, x, y, 0.187, 0.021, 0.021, 0.016);
  }
  if (style.tiles) {
    box(sign, 3.06, 0.025, 0.025, material(brand.rust), 0, -0.686, 0.168);
  }
  const lamp = box(sign, 1.68, 0.041, 0.085,
    new THREE.MeshBasicMaterial({ color: style.warm }), 0, -0.708, 0.092);
  return { sign, art, lamp };
}

function buildLogo(scene, image, style) {
  const logoGroup = new THREE.Group();
  scene.add(logoGroup);
  logoGroup.position.set(0, 2.19, 0.41);
  const edge = style.tiles ? 0.052 : 0.17;
  panel(logoGroup, 2.97, 0.83, edge, 0.064, new THREE.MeshBasicMaterial({ color: style.trim }), 0, 0, 0);
  const textureWidth = 1080;
  const textureHeight = 285;
  const plateWidth = 2.91;
  const brandMap = texture((context, w, h) => {
    context.fillStyle = brand.paper;
    context.beginPath();
    context.roundRect(0, 0, w, h, style.tiles ? 17 : 51);
    context.fill();
    const logoWidth = w * 0.94;
    const logoHeight = logoWidth * image.naturalHeight / image.naturalWidth;
    context.drawImage(image, (w - logoWidth) / 2, (h - logoHeight) / 2, logoWidth, logoHeight);
    context.fillStyle = brand.rust;
    context.fillRect(w * 0.38, h - 10, w * 0.24, 4);
  }, textureWidth, textureHeight);
  plate(logoGroup, plateWidth, plateWidth * textureHeight / textureWidth, brandMap, 0, 0, 0.066);

  const place = plate(logoGroup, style.tiles ? 3.12 : 3.38, 0.39, null, 0, style.tiles ? -0.68 : -0.81, 0.082);
  return { logoGroup, place };
}

function lights(scene, renderer, style, master) {
  scene.add(new THREE.HemisphereLight(style.fill, '#554234', style.tiles ? 0.94 : 0.81));
  const blue = new THREE.DirectionalLight(style.fill, style.tiles ? 1.5 : 0.94);
  blue.position.set(-5.1, 5.2, 3.7);
  scene.add(blue);

  const local = new THREE.PointLight(style.warm, 34, 8.3, 2);
  local.position.set(0, 2.71, 0.98);
  scene.add(local);

  const food = new THREE.SpotLight(style.warm, 15, 8, 0.74, 0.72, 2);
  food.position.set(1.37, 3.8, 2.5);
  food.target.position.set(-0.15, 0.7, 2.16);
  scene.add(food, food.target);
  if (master) {
    enableSoftShadows(renderer, food, { size: 1024, radius: 4 });
    food.shadow.camera.near = 0.28;
    food.shadow.camera.far = 7;
  }
  return { local, food };
}

const cameras = {
  lantern: [
    { eye: [1.68, 2.43, 7.65], aim: [0.03, 3.13, 0.0], fov: 52 },
    { eye: [1.56, 3.28, 5.15], aim: [0.00, 0.79, 2.01], fov: 67 },
    { eye: [0.02, 2.96, 7.55], aim: [0.00, 3.05, 0.08], fov: 51 },
  ],
  enamel: [
    { eye: [-1.46, 2.55, 7.76], aim: [-0.08, 3.19, 0], fov: 52 },
    { eye: [-0.70, 5.23, 4.93], aim: [0.06, 0.70, 2.06], fov: 64, roll: 0.095 },
    { eye: [-0.03, 3.42, 6.49], aim: [0, 3.10, 0.02], fov: 58 },
  ],
};

export async function makeStyleFilm({ width, height, assets, name }, direction, animate, dress) {
  await loadNotoSans(assets);
  const image = new Image();
  image.src = assets.logo;
  await image.decode();

  const style = directions[direction];
  const renderer = new THREE.WebGLRenderer({ antialias: true, preserveDrawingBuffer: true });
  renderer.setSize(width, height);
  const scene = new THREE.Scene();
  const camera = new THREE.PerspectiveCamera(51, width / height, 0.04, 40);
  const { floor, pavement, wallWash, counter } = buildSet(scene, style);
  const { sign, art, lamp } = buildSign(scene, style);
  const detail = dress?.({ scene, sign, counter });
  const logoOverlay = animate || name === 'master' ? new THREE.Scene() : scene;
  const { logoGroup, place } = buildLogo(logoOverlay, image, style);
  const { local, food } = lights(scene, renderer, style, name === 'master');
  if (name === 'master') {
    floor.receiveShadow = true;
    scene.traverse(object => {
      if (object.isMesh && object.material instanceof THREE.MeshStandardMaterial) {
        object.castShadow = true;
        object.receiveShadow = true;
      }
    });
  }
  const finish = createFinishing(renderer, camera, name, {
    overlay: name === 'master' ? logoOverlay : undefined,
    focusDistance: 6.25, focusTolerance: 2.0, focusRange: 3.2, maxBlur: 3.5,
    bloomStrength: 0.27, bloomThreshold: 0.50, grain: 0.014,
  });
  let activeBeat;

  function draw(clock) {
    const { beat, beatIndex, frame } = clock;
    const moment = Math.min(beatIndex, 2);
    if (activeBeat !== beat) {
      activeBeat = beat;
      const lines = beat.text ?? [];
      art.material.map?.dispose();
      art.material.map = hoursMap(style, lines);
      art.material.needsUpdate = true;
      place.material.map?.dispose();
      place.material.map = texture((context, w, h) => {
        context.fillStyle = '#17372d';
        context.beginPath();
        context.roundRect(0, 0, w, h, style.tiles ? 12 : 22);
        context.fill();
        centered(context, lines[2] ?? '', w / 2, 100, {
          size: 95, weight: 640, color: brand.paper, maxWidth: w - (style.tiles ? 140 : 40),
        });
      }, 1280, 136);
      place.material.needsUpdate = true;
    }
    if (animate) {
      animate(clock, { detail, camera, poses: cameras[direction], sign, art, lamp, local, food, pavement, wallWash, logoGroup });
      finish(scene, frame);
      if (name !== 'master' && logoGroup.visible) {
        renderer.autoClear = false;
        renderer.clearDepth();
        renderer.render(logoOverlay, camera);
        renderer.autoClear = true;
      }
      return;
    }
    const pose = cameras[direction][moment];
    camera.position.fromArray(pose.eye);
    camera.lookAt(...pose.aim);
    camera.rotateZ(pose.roll ?? 0);
    camera.fov = pose.fov;
    camera.updateProjectionMatrix();
    logoGroup.visible = moment === 2;
    sign.rotation.y = moment === 0 ? (style.tiles ? -0.04 : 0.09) : 0;
    local.intensity = moment === 0 ? 19 : 13;
    lamp.visible = true;
    food.intensity = moment === 1 ? 24 : 6;
    pavement.material.opacity = moment === 0 ? 0.32 : 0.20;
    wallWash.material.opacity = moment === 2 ? 0.22 : 0.42;
    finish(scene, frame);
  }

  return { canvas: renderer.domElement, draw };
}
