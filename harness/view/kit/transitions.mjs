import * as THREE from 'three';
import { sampleMotion, validateMotion } from '../motion.mjs';
import { choice, resolveSettings, validateSettings } from './settings.mjs';

// A transition is a module in the transitions folder, named as beats name
// it. It exports its own settings, its default motion and a GLSL function
//   vec4 transition(vec2 uv, float progress)
// that returns the colour at a point of the frame from outgoing(uv) and
// incoming(uv). uv runs from the bottom left of the frame to the top right,
// and progress from 0, the outgoing beat alone, to 1, the incoming beat
// alone. A module without that function is a cut.

// The edge of the frame that an incoming beat comes in from, as a setting
// for transitions that have one and as the direction that points at it.
const sides = { left: [-1, 0], right: [1, 0], top: [0, 1], bottom: [0, -1] };
export const from = fallback => choice(Object.keys(sides), fallback);
export const side = name => new THREE.Vector2(...sides[name]);

// The frames a transition takes from the start of its beat.
export function transitionFrames(transition, fps) {
  return Math.round(transition.duration * fps);
}

// The problem with the transition that brings a beat in, or null. The
// caller adds the beat's label. Every drawn transition takes a duration in
// seconds and may name a motion, and a cut takes neither.
export function validateTransition(module, transition, beat, fps) {
  const { name } = transition;
  if (!module.fragment) {
    const problem = validateSettings(module.settings, transition);
    return problem && `transition ${name} ${problem}`;
  }
  if (beat.startFrame === 0) return 'is the first beat, so no transition can bring it in';

  const { duration, motion, ...own } = transition;
  if (duration === undefined) return `transition ${name} requires a duration`;
  if (!Number.isFinite(duration) || duration <= 0) return `transition ${name} duration must be positive`;
  if (transitionFrames(transition, fps) < 1) return `transition ${name} duration must be at least one frame`;
  if (duration > beat.duration) {
    return `transition ${name} lasts ${duration} seconds, longer than its beat of ${beat.duration} seconds`;
  }
  const problem = validateMotion(motion) ?? validateSettings(module.settings, own);
  return problem && `transition ${name} ${problem}`;
}

const vertexShader = `
  varying vec2 uvAtPixel;
  void main() {
    uvAtPixel = uv;
    gl_Position = vec4(position.xy, 0.0, 1.0);
  }
`;

const fragmentShader = fragment => `
  varying vec2 uvAtPixel;
  uniform sampler2D outgoingPicture;
  uniform sampler2D incomingPicture;
  uniform float progress;
  vec4 outgoing(vec2 uv) { return texture2D(outgoingPicture, uv); }
  vec4 incoming(vec2 uv) { return texture2D(incomingPicture, uv); }
  ${fragment}
  void main() {
    gl_FragColor = vec4(transition(uvAtPixel, progress).rgb, 1.0);
  }
`;

// Draws the transitions that a film's beats name. A scene hands it the
// renderer it draws with, and in place of drawing a frame's beat itself it
// calls draw with a function that draws one beat alone.
export async function createTransitions(renderer, beats) {
  const size = renderer.getDrawingBufferSize(new THREE.Vector2());
  const picture = () => {
    const texture = new THREE.FramebufferTexture(size.x, size.y);
    texture.minFilter = texture.magFilter = THREE.LinearFilter;
    return texture;
  };
  const pictures = { outgoingPicture: { value: picture() }, incomingPicture: { value: picture() } };
  const camera = new THREE.Camera();
  const quad = new THREE.Mesh(new THREE.PlaneGeometry(2, 2));

  const drawn = await Promise.all(beats.map(async ({ transition }) => {
    if (!transition) return null;
    const module = await import(`./transitions/${transition.name}.mjs`);
    if (!module.fragment) return null;
    return {
      motion: transition.motion ?? module.motion,
      material: new THREE.ShaderMaterial({
        depthTest: false,
        depthWrite: false,
        uniforms: {
          ...pictures,
          progress: { value: 0 },
          ...module.uniforms?.(resolveSettings(module.settings, transition)),
        },
        vertexShader,
        fragmentShader: fragmentShader(module.fragment),
      }),
    };
  }));

  // The pictures are copied from the canvas as the scene drew them, so a
  // beat looks the same during a transition as it does on its own.
  function capture(texture, drawBeat, index, context) {
    drawBeat(index, context);
    renderer.copyFramebufferToTexture(texture);
  }

  // The context of the beat that goes out, drawn at its last frame, when
  // the output frame is one of the frames of the incoming beat's transition.
  // Whether a frame belongs to the transition is decided by the output
  // frame, so every shutter sample of a frame stays on one side of its end.
  function outgoingOf(context) {
    const { beat, beatIndex, frame, fps } = context;
    const transition = drawn[beatIndex];
    const frames = transition ? transitionFrames(beat.transition, fps) : 0;
    if (frame - beat.startFrame >= frames) return null;
    const outgoing = beats[beatIndex - 1];
    const last = outgoing.startFrame + outgoing.frameCount - 1;
    return {
      ...context,
      beat: outgoing,
      beatIndex: beatIndex - 1,
      beatTime: (outgoing.frameCount - 1) / fps,
      beatDuration: outgoing.frameCount / fps,
      frame: last,
      time: last / fps,
    };
  }

  // A transition of N frames mixes the beats on each of them and reaches
  // neither end: frame k of the beat shows (k + 1) / (N + 1) of the way.
  function draw(context, drawBeat) {
    const { beat, beatIndex, beatTime, fps } = context;
    const outgoing = outgoingOf(context);
    if (!outgoing) return drawBeat(beatIndex, context);

    capture(pictures.outgoingPicture.value, drawBeat, outgoing.beatIndex, outgoing);
    capture(pictures.incomingPicture.value, drawBeat, beatIndex, context);

    const transition = drawn[beatIndex];
    const frames = transitionFrames(beat.transition, fps);
    const along = (beatTime * fps + 1) / (frames + 1);
    transition.material.uniforms.progress.value = Math.min(1, Math.max(0, sampleMotion(transition.motion, along)));
    quad.material = transition.material;
    renderer.render(quad, camera);
  }

  // Prepares what draw will draw for a frame: the frame's beat and, during a
  // transition, the outgoing beat at its last frame.
  async function prepare(context, prepareBeat) {
    const outgoing = outgoingOf(context);
    if (outgoing) await prepareBeat(outgoing.beatIndex, outgoing);
    await prepareBeat(context.beatIndex, context);
  }

  return { draw, prepare };
}
