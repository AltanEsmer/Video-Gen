const clamp = (value, min, max) => Math.min(max, Math.max(min, value));
const easeOutCubic = progress => 1 - (1 - progress) ** 3;

const motions = new Map([
  ['linear', { options: {}, sample: progress => progress }],
  ['smoothstep', { options: {}, sample: t => t * t * (3 - 2 * t) }],
  ['ease-in-cubic', { options: {}, sample: progress => progress ** 3 }],
  ['ease-out-cubic', { options: {}, sample: easeOutCubic }],
  ['ease-in-out-cubic', {
    options: {},
    sample: progress => progress < 0.5 ? 4 * progress ** 3 : 1 - (-2 * progress + 2) ** 3 / 2,
  }],
  ['spring-critical', {
    options: { frequency: [0.5, 6, 2] },
    sample: (progress, { frequency }) => {
      const phase = 2 * Math.PI * frequency * progress;
      return 1 - (1 + phase) * Math.exp(-phase);
    },
  }],
  ['spring-underdamped', {
    options: { frequency: [0.5, 6, 2], dampingRatio: [0.1, 0.95, 0.45] },
    sample: (progress, { frequency, dampingRatio }) => {
      const phase = 2 * Math.PI * frequency * progress;
      const dampedRatio = Math.sqrt(1 - dampingRatio ** 2);
      const angle = dampedRatio * phase;
      const displacement = Math.cos(angle) + dampingRatio / dampedRatio * Math.sin(angle);
      return 1 - Math.exp(-dampingRatio * phase) * displacement;
    },
  }],
  ['overshoot', {
    options: { amount: [0, 3, 1.7] },
    sample: (progress, { amount }) => {
      const tail = progress - 1;
      return 1 + (amount + 1) * tail ** 3 + amount * tail ** 2;
    },
  }],
  ['anticipation', {
    options: { amount: [0, 3, 1.7] },
    sample: (progress, { amount }) => (amount + 1) * progress ** 3 - amount * progress ** 2,
  }],
  ['follow-through', {
    options: { damping: [1, 120, 6], frequency: [0, 36, 1.5] },
    sample: (progress, { damping, frequency }) => (
      1 - Math.exp(-damping * progress) * Math.cos(2 * Math.PI * frequency * progress)
    ),
  }],
  ['stagger', {
    options: { delay: [0, 0.45, 0.15] },
    sample: (progress, { delay }, index) => {
      const offset = index * delay;
      if (offset >= 1) return 0;
      return easeOutCubic(clamp((progress - offset) / (1 - offset), 0, 1));
    },
  }],
]);

export function validateMotion(motion) {
  if (motion === undefined) return null;
  if (motion === null || typeof motion !== 'object' || Array.isArray(motion)) {
    return 'motion must be an object with a name';
  }

  if (typeof motion.name !== 'string' || !motion.name) return 'motion must have a nonempty name';
  const definition = motions.get(motion.name);
  if (!definition) return `has unknown motion "${motion.name}"`;
  for (const [option, value] of Object.entries(motion)) {
    if (option === 'name') continue;
    if (!Object.hasOwn(definition.options, option)) return `motion ${motion.name} has unknown parameter "${option}"`;

    const [min, max] = definition.options[option];
    if (!Number.isFinite(value) || value < min || value > max) {
      return `motion ${motion.name} parameter "${option}" must be between ${min} and ${max}`;
    }
  }
  return null;
}

export function sampleMotion(motion, progress, index = 0) {
  const definition = motions.get(motion.name);
  const options = Object.fromEntries(Object.entries(definition.options).map(([name, [, , fallback]]) => [
    name, motion[name] ?? fallback,
  ]));
  return definition.sample(clamp(progress, 0, 1), options, index);
}
