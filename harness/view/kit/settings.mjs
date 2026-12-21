// The kinds of setting a component can declare. Each kind checks one value
// and returns the problem with it, or null. A component may declare a kind
// of its own in the same shape: { required, fallback, check }.

export function text({ optional = false } = {}) {
  return {
    required: !optional,
    fallback: '',
    check: value => typeof value === 'string' && value.trim() ? null : 'must be a nonempty string',
  };
}

export function number(min, max, fallback) {
  return {
    required: false,
    fallback,
    check: value => Number.isFinite(value) && value >= min && value <= max
      ? null
      : `must be between ${min} and ${max}`,
  };
}

export function choice(options, fallback) {
  return {
    required: false,
    fallback,
    check: value => options.includes(value) ? null : `must be one of ${options.join(', ')}`,
  };
}

// The problem with a beat's component settings, or null. The caller adds the
// beat's label and the component's name.
export function validateSettings(declaration, values) {
  for (const [name, value] of Object.entries(values)) {
    if (name === 'name') continue;
    if (!Object.hasOwn(declaration, name)) return `has unknown setting "${name}"`;
    const problem = declaration[name].check(value);
    if (problem) return `setting "${name}" ${problem}`;
  }
  const missing = Object.keys(declaration).find(name => declaration[name].required && !Object.hasOwn(values, name));
  return missing ? `requires setting "${missing}"` : null;
}

export function resolveSettings(declaration, values) {
  return Object.fromEntries(Object.entries(declaration).map(([name, { fallback }]) => [name, values[name] ?? fallback]));
}
