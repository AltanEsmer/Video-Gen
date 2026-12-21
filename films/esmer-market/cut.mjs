import * as THREE from 'three';
import { sampleMotion } from '/harness/view/motion.mjs';
import { animate } from './animatic.mjs';
import { makeStyleFilm } from './style/scene.mjs';
import { plate, radialMap, seeded, texture } from './style/mesh.mjs';

function dress({ scene, sign, counter }) {
  // Thin, bowed growth rings on the boards and crate lip.
  const random = seeded(503);
  const wood = texture((ctx, w, h) => {
    ctx.fillStyle = '#fff8ef';
    ctx.fillRect(0, 0, w, h);
    for (let i = 0; i < 160; i++) {
      const y = random()*h;
      const bend = 5*Math.sin(y*0.08);
      ctx.strokeStyle = `rgba(77,34,10,${0.04+random()*0.13})`;
      ctx.lineWidth = 0.4 + random()*2.2;
      ctx.beginPath();
      ctx.moveTo(0, y);
      ctx.bezierCurveTo(w*0.37, y+bend, w*0.72, y-2*bend, w, y+random()*2);
      ctx.stroke();
    }
  }, 512, 256);
  for (const paint of [counter.top.material, counter.breadBoard, counter.crate]) paint.map = wood;

  const contact = plate(scene, 5.3, 3.5, radialMap('20,11,8'), 0, 0.018, 1.94,
    { opacity: 0.8, depthWrite: false });
  contact.rotation.x = -Math.PI/2;
  const glow = plate(sign, 3.6, 0.52, radialMap('255,172,78'), 0, -0.721, 0.19,
    { depthWrite: false, blending: THREE.AdditiveBlending });
  return { glow, leaves: counter.leaves };
}

function draw(clock, stage, profile) {
  animate(clock, stage, profile);
  const { glow, leaves } = stage.detail;
  glow.material.opacity = stage.wallWash.material.opacity * 0.75;
  const [ , aisle ] = clock.beats;
  const produce = aisle.cues.find(cue => cue.id === 'produce');
  const end = aisle.cues.find(cue => cue.id === 'rise').frame;
  const progress = (clock.time*clock.fps - produce.frame) / (end - produce.frame);
  // A small wave along the crate as the warm light reaches the produce.
  const { delay, duration } = produce.stagger;
  leaves.forEach((leaf, i) => {
    const t = THREE.MathUtils.clamp((progress - i*delay)/duration, 0, 1);
    const lift = sampleMotion(produce.motion, t) - THREE.MathUtils.smoothstep(t, 0, 0.82);
    leaf.rotation.x = -1.18 + (i%2 ? 0.17 : -0.12)*lift;
  });
}

export const createFilm = config => makeStyleFilm(config, 'lantern',
  (clock, stage) => draw(clock, stage, config.name), dress);
