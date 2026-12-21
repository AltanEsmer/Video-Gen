import { from, side } from '../transitions.mjs';

// A hard edge crosses the frame from one side and uncovers the incoming
// beat behind it. Neither beat moves.
export const settings = { from: from('left') };

export const motion = { name: 'ease-in-out-cubic' };

export const uniforms = values => ({ side: { value: side(values.from) } });

export const fragment = `
  uniform vec2 side;
  vec4 transition(vec2 uv, float progress) {
    float crossed = 0.5 - dot(uv - 0.5, side);
    return crossed < progress ? incoming(uv) : outgoing(uv);
  }
`;
