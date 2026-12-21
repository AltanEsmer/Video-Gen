import { from, side } from '../transitions.mjs';

// The incoming beat slides in from one edge and pushes the outgoing beat
// out through the opposite edge.
export const settings = { from: from('right') };

export const motion = { name: 'ease-in-out-cubic' };

export const uniforms = values => ({ side: { value: side(values.from) } });

export const fragment = `
  uniform vec2 side;
  vec4 transition(vec2 uv, float progress) {
    vec2 at = uv + side * progress;
    bool pushedOut = any(lessThan(at, vec2(0.0))) || any(greaterThanEqual(at, vec2(1.0)));
    return pushedOut ? incoming(at - side) : outgoing(at);
  }
`;
