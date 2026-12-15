import * as THREE from 'three';

export function enableSoftShadows(renderer, light, { size = 1024, radius = 4 } = {}) {
  renderer.shadowMap.enabled = true;
  renderer.shadowMap.type = THREE.PCFShadowMap;
  light.castShadow = true;
  light.shadow.mapSize.set(size, size);
  light.shadow.radius = radius;
  light.shadow.normalBias = 0.02;
}

export function createFinishing(renderer, camera, profile, {
  overlay,
  focusDistance = 10,
  focusTolerance = 0.3,
  focusRange = 1,
  maxBlur = 4,
  bloomStrength = 0.2,
  bloomThreshold = 0.56,
  grain = 0.016,
} = {}) {
  if (profile !== 'master') return (scene) => renderer.render(scene, camera);

  const extent = renderer.getDrawingBufferSize(new THREE.Vector2());
  const target = new THREE.WebGLRenderTarget(extent.x, extent.y, {
    depthTexture: new THREE.DepthTexture(extent.x, extent.y),
    samples: 4,
  });
  const shader = new THREE.ShaderMaterial({
    depthTest: false,
    depthWrite: false,
    uniforms: {
      sharp: { value: target.texture },
      depth: { value: target.depthTexture },
      pixel: { value: new THREE.Vector2(1 / extent.x, 1 / extent.y) },
      cameraNear: { value: camera.near },
      cameraFar: { value: camera.far },
      perspective: { value: camera.isPerspectiveCamera ? 1 : 0 },
      focusDistance: { value: focusDistance },
      focusTolerance: { value: focusTolerance },
      focusRange: { value: focusRange },
      maxBlur: { value: maxBlur },
      bloomStrength: { value: bloomStrength },
      bloomThreshold: { value: bloomThreshold },
      grain: { value: grain },
      frame: { value: 0 },
    },
    vertexShader: `
      varying vec2 uvAtPixel;
      void main() {
        uvAtPixel = uv;
        gl_Position = vec4(position.xy, 0.0, 1.0);
      }
    `,
    fragmentShader: `
      varying vec2 uvAtPixel;
      uniform sampler2D sharp;
      uniform sampler2D depth;
      uniform vec2 pixel;
      uniform float cameraNear, cameraFar, perspective, focusDistance, focusTolerance, focusRange, maxBlur;
      uniform float bloomStrength, bloomThreshold, grain, frame;

      void main() {
        float z = texture2D(depth, uvAtPixel).r;
        float linearDepth = mix(
          mix(cameraNear, cameraFar, z),
          cameraNear * cameraFar / mix(cameraFar, cameraNear, z),
          perspective
        );
        float blur = maxBlur * smoothstep(focusTolerance, focusTolerance + focusRange, abs(linearDepth - focusDistance));
        vec3 base = texture2D(sharp, uvAtPixel).rgb;
        vec3 defocused = base * 2.0;
        vec3 glow = vec3(0.0);

        for (int i = 0; i < 8; ++i) {
          float angle = float(i) * 0.78539816;
          vec2 offset = vec2(cos(angle), sin(angle)) * pixel;
          defocused += texture2D(sharp, uvAtPixel + offset * blur).rgb;
          vec3 nearLight = texture2D(sharp, uvAtPixel + offset * 3.0).rgb;
          vec3 farLight = texture2D(sharp, uvAtPixel + offset * 6.0).rgb;
          glow += max(nearLight - bloomThreshold, 0.0) + max(farLight - bloomThreshold, 0.0);
        }

        vec2 grainSite = gl_FragCoord.xy + vec2(frame * 2.37, frame * 3.19);
        float noise = fract(52.9829189 * fract(dot(grainSite, vec2(0.06711056, 0.00583715)))) - 0.5;
        vec3 color = defocused * 0.1 + glow * (bloomStrength / 16.0);
        color += noise * grain * sqrt(max(color, vec3(0.0)));
        gl_FragColor = vec4(color, 1.0);
        #include <colorspace_fragment>
      }
    `,
  });
  const screen = new THREE.Scene();
  const quad = new THREE.Mesh(new THREE.PlaneGeometry(2, 2), shader);
  quad.frustumCulled = false;
  screen.add(quad);
  const screenCamera = new THREE.Camera();

  return (scene, frame) => {
    shader.uniforms.frame.value = frame;
    renderer.setRenderTarget(target);
    renderer.render(scene, camera);
    renderer.setRenderTarget(null);
    renderer.render(screen, screenCamera);
    if (overlay) {
      const autoClear = renderer.autoClear;
      renderer.autoClear = false;
      renderer.clearDepth();
      renderer.render(overlay, camera);
      renderer.autoClear = autoClear;
    }
  };
}
