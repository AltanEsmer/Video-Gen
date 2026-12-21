// The outgoing beat dissolves into the incoming one.
export const settings = {};

export const motion = { name: 'linear' };

export const fragment = `
  vec4 transition(vec2 uv, float progress) {
    return mix(outgoing(uv), incoming(uv), progress);
  }
`;
