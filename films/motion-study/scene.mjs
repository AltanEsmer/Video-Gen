import * as THREE from 'three';
import { sampleMotion } from '../../harness/view/motion.mjs';

const palettes = [
  { background: '#243c67', objects: ['#f4cf77', '#e88e58', '#d2e8de'] },
  { background: '#a44a33', objects: ['#f6dfa2', '#f7b76b', '#efc6a9'] },
  { background: '#26774c', objects: ['#f3d37e', '#e4a95c', '#dbe6ac'] },
];

function shape(geometry, color) {
  return new THREE.Mesh(geometry, new THREE.MeshBasicMaterial({ color }));
}

export async function createFilm({ width, height }) {
  const renderer = new THREE.WebGLRenderer({ antialias: true, preserveDrawingBuffer: true });
  renderer.setSize(width, height);

  const scene = new THREE.Scene();
  scene.background = new THREE.Color();
  const camera = new THREE.OrthographicCamera(-4.5, 4.5, 8, -8, 0.1, 50);
  camera.position.z = 10;

  const cards = [];
  for (let index = 0; index < 3; index++) {
    const column = -2.4 + index * 2.4;
    const guide = shape(new THREE.PlaneGeometry(0.026, 9.1), '#f8ead2');
    guide.position.set(column, 0, -0.02);
    guide.material.transparent = true;
    guide.material.opacity = 0.42;
    scene.add(guide);

    const card = shape(new THREE.CircleGeometry(0.68, 64), '#ffffff');
    card.position.x = column;
    const center = shape(new THREE.RingGeometry(0.27, 0.31, 48), '#243329');
    center.position.z = 0.02;
    card.add(center);
    scene.add(card);
    cards.push(card);
  }

  function draw({ beat, beatIndex, beatTime, beatDuration, frame = beat.startFrame + Math.round(beatTime * 30) }) {
    const palette = palettes[beatIndex % palettes.length];
    const change = beat.cues?.find(cue => cue.id === 'change');
    scene.background.set(change && frame >= change.frame ? '#e5c773' : palette.background);
    const progress = beatTime / beatDuration;
    cards.forEach((card, index) => {
      const movement = sampleMotion(beat.motion ?? { name: 'linear' }, progress, index);
      card.position.y = -4.1 + (6.2 + index * 1.05) * movement;
      card.material.color.set(palette.objects[index]);
    });
    renderer.render(scene, camera);
  }

  return { canvas: renderer.domElement, draw };
}
