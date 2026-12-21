import * as THREE from 'three';
import { createKit } from './kit.mjs';

// The kit's standard scene. It draws each beat's component on the brand
// kit's background, so a film that names it needs no scene module.
export async function createFilm(settings) {
  const kit = await createKit(settings);
  const renderer = new THREE.WebGLRenderer({ antialias: true, preserveDrawingBuffer: true });
  renderer.setSize(settings.width, settings.height);
  const scene = new THREE.Scene();
  scene.background = new THREE.Color(kit.colours.background);
  const camera = kit.camera();

  const layers = await Promise.all(settings.beats.map((beat, index) => kit.component(beat, index)));
  for (const layer of layers) {
    if (layer) scene.add(layer.object);
  }

  function draw(context) {
    layers.forEach((layer, index) => {
      if (layer) layer.object.visible = index === context.beatIndex;
    });
    layers[context.beatIndex]?.update(context);
    renderer.render(scene, camera);
  }

  return { canvas: renderer.domElement, draw };
}
