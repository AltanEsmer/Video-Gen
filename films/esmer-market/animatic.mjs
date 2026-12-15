import { MathUtils } from 'three';
import { sampleMotion } from '/harness/view/motion.mjs';
import { makeStyleFilm } from './style/scene.mjs';

const { lerp, clamp } = MathUtils;

export function animate({ beat, beats, beatIndex, time, fps, beatTime, beatDuration }, stage, cutProfile) {
  const { camera, poses, sign, art, lamp, local, food, pavement, wallWash, logoGroup } = stage;
  const [opening, aisle, closing] = poses;
  const eventAt = (index, id) => beats[index].cues.find(event => event.id === id);
  const cue = id => (eventAt(beatIndex, id).frame - beat.startFrame) / fps;
  const ramp = (start, end) => clamp((beatTime - start) / (end - start), 0, 1);
  const ease = (start, end) => sampleMotion(beat.motion, ramp(start, end));
  const first = beatIndex === 0;
  const last = beatIndex === 2;
  // At onset the master's three shutter samples see 0, 0 and ¼ frame of light.
  // Approximate that exposure in the cut preview without moving the camera.
  const digits = first && cue('digits');
  const exposure = cutProfile === 'preview' && beatTime === digits ? 1 / (12 * fps) : 0;
  const lit = first ? sampleMotion(beat.motion, (beatTime + exposure - digits) / (cue('spill') - digits)) : 1;
  const spill = first ? ease(cue('spill'), cue('glide')) : 1;

  // Each beat boundary lies mid-dolly. Ease away from the sign, pass the
  // counter on an arc, then coast into the straight-on lockup.
  const dolly = (index, from, to) => {
    const { frame, motion } = eventAt(index, from);
    const end = eventAt(index + 1, to).frame;
    return cutProfile ? sampleMotion(motion, (time * fps - frame) / (end - frame))
      : MathUtils.smoothstep(time * fps, frame, end);
  };
  const approach = dolly(0, 'glide', 'counter');
  const leave = dolly(1, 'rise', 'settle');
  const drift = first ? 0 : last ? 1 : ease(0, beatDuration);
  const arc = first ? 1 - ease(0, cue('glide')) : 0;
  const mix = (a, b, c) => lerp(lerp(a, b, approach), c, leave);
  const coords = key => opening[key].map((v, i) => mix(v, aisle[key][i], closing[key][i]));
  camera.position.fromArray(coords('eye'));
  camera.position.x += 0.6 * arc - 1.08 * drift * (1 - leave);
  camera.position.z += 0.48 * arc - 0.23 * Math.sin(Math.PI * drift);
  camera.lookAt(...coords('aim'));
  camera.fov = mix(opening.fov, aisle.fov, closing.fov);
  camera.updateProjectionMatrix();

  sign.rotation.y = 0.09 * (1 - approach);
  art.material.color.setScalar(lerp(0.08, 1, lit));
  lamp.material.color.set('#ffcb82').multiplyScalar(spill);
  local.intensity = mix(19, 13, 13) * spill;
  const sweep = first ? 0 : last ? 1 : ease(cue('counter'), cue('produce'));
  food.position.x = lerp(-0.74, 1.37, sweep);
  food.intensity = mix(6, 24, 6) * spill;
  pavement.material.opacity = mix(0.32, 0.20, 0.20) * spill;
  wallWash.material.opacity = mix(0.42, 0.42, 0.22) * spill;

  const reveal = last ? ease(cue('plaque'), cue('settle')) : 0;
  logoGroup.visible = reveal > 0;
  logoGroup.position.y = 2.19 + 0.46 * (1 - reveal);
  logoGroup.scale.setScalar(reveal);
}

export const createFilm = config => makeStyleFilm(config, 'lantern', animate);
