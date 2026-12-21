// The kinds of setting a component can declare. Each kind checks one value
// and returns the problem with it, or null. A component may declare a kind
// of its own in the same shape: { required, fallback, check }. A check also
// receives the context of the timeline being read: its assets by name. A
// kind marked as a slot may be left out of a template and must be filled
// for delivery. Slots that name the same `group` fill one place together:
// either one fills it and a beat may not name both.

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
// beat's label and the component's name. The context carries the timeline's
// assets and whether the render is for delivery.
export function validateSettings(declaration, values, context = {}) {
  for (const [name, value] of Object.entries(values)) {
    if (name === 'name') continue;
    if (!Object.hasOwn(declaration, name)) return `has unknown setting "${name}"`;
    const problem = declaration[name].check(value, context);
    if (problem) return `setting "${name}" ${problem}`;
    const group = declaration[name].group;
    const other = group && Object.keys(values).find(inner => inner !== name && declaration[inner]?.group === group);
    if (other) return `setting "${name}" cannot be used together with "${other}"`;
  }
  const names = Object.keys(declaration).filter(name => !Object.hasOwn(values, name));
  const missing = names.find(name => declaration[name].required);
  if (missing) return `requires setting "${missing}"`;
  const filled = group => group && Object.keys(values).some(name => declaration[name]?.group === group);
  const empty = context.delivery && names.find(name => declaration[name].slot && !filled(declaration[name].group));
  // Slots of one group fill one place, so the message names all of them.
  const places = empty && Object.keys(declaration).filter(name => name === empty
    || (declaration[empty].group && declaration[name].slot && declaration[name].group === declaration[empty].group));
  return empty ? `slot "${places.join(' or ')}" has no asset. The master profile needs one` : null;
}

export function resolveSettings(declaration, values) {
  return Object.fromEntries(Object.entries(declaration).map(([name, { fallback }]) => [name, values[name] ?? fallback]));
}
