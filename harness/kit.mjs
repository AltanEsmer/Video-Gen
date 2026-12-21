import { stat } from 'node:fs/promises';
import { readBrandKit } from './brand.mjs';
import { isRecord } from './files.mjs';
import { FPS } from './timeline.mjs';
import { validateSettings } from './view/kit/settings.mjs';
import { validateTransition } from './view/kit/transitions.mjs';

// A component or a transition is a module in its folder, named as beats name it.
const componentFolder = new URL('./view/kit/components/', import.meta.url);
const transitionFolder = new URL('./view/kit/transitions/', import.meta.url);

async function loadModule(folder, name) {
  if (!/^[a-z][a-z0-9-]*$/.test(name)) return null;
  const module = new URL(`${name}.mjs`, folder);
  if (!(await stat(module).catch(() => null))?.isFile()) return null;
  return import(module);
}

// The placeholder copy in a value, or null: copy a template still wraps in
// one pair of square brackets, also inside a list or an object of settings.
function findPlaceholder(value) {
  if (typeof value === 'string') return /^\[[^[\]]*\]$/.test(value.trim()) ? value.trim() : null;
  if (value === null || typeof value !== 'object') return null;
  for (const inner of Object.values(value)) {
    const found = findPlaceholder(inner);
    if (found) return found;
  }
  return null;
}

// A template may be previewed and is never delivered: for delivery, a
// beat's on-screen text and its component's copy must be final.
function rejectPlaceholders(beat, label) {
  const report = (where, copy) => {
    throw new Error(`${label} ${where} is still the placeholder copy "${copy}". The master profile needs the final copy`);
  };
  for (const [index, line] of (beat.text ?? []).entries()) {
    if (findPlaceholder(line)) report(`text line ${index + 1}`, findPlaceholder(line));
  }
  for (const [name, value] of Object.entries(beat.component ?? {})) {
    if (name !== 'name' && findPlaceholder(value)) {
      report(`component ${beat.component.name} setting "${name}"`, findPlaceholder(value));
    }
  }
}

async function validateComponent(component, label, context) {
  if (!isRecord(component) || typeof component.name !== 'string' || !component.name) {
    throw new Error(`${label} component must be an object with a name`);
  }
  const module = await loadModule(componentFolder, component.name);
  if (!module) throw new Error(`${label} has unknown component "${component.name}"`);
  const problem = validateSettings(module.settings, component, context);
  if (problem) throw new Error(`${label} component ${component.name} ${problem}`);
}

async function validateComponents(beats, context) {
  for (const [index, beat] of beats.entries()) {
    const label = `Beat ${index + 1} (${beat.title})`;
    if (beat.component !== undefined) await validateComponent(beat.component, label, context);
    if (context.delivery) rejectPlaceholders(beat, label);
  }
}

// The progress marker is the one component that a timeline turns on for all
// its beats. Its settings are checked like those of a beat's component.
async function validateProgressMarker(values) {
  if (values === undefined) return;
  if (!isRecord(values)) throw new Error('Timeline progressMarker must be an object of settings');
  const { settings } = await import('./view/kit/progress-marker.mjs');
  const problem = validateSettings(settings, values);
  if (problem) throw new Error(`Timeline progressMarker ${problem}`);
}

async function validateTransitions(beats, film) {
  for (const [index, beat] of beats.entries()) {
    const { transition } = beat;
    if (transition === undefined) continue;
    const label = `Beat ${index + 1} (${beat.title})`;
    if (!isRecord(transition) || typeof transition.name !== 'string' || !transition.name) {
      throw new Error(`${label} transition must be an object with a name`);
    }
    const module = await loadModule(transitionFolder, transition.name);
    if (!module) throw new Error(`${label} has unknown transition "${transition.name}"`);
    if (module.fragment && !film.kitScene) {
      throw new Error(`${label} transition ${transition.name} needs the kit's standard scene, which is the only scene that draws transitions`);
    }
    const problem = validateTransition(module, transition, beat, FPS);
    if (problem) throw new Error(`${label} ${problem}`);
  }
}

// What a timeline takes from the kit: checked components, the film folder's
// brand kit with its assets, the accent the timeline names and its progress
// marker. A film without a brand kit, components or the kit's scene takes
// nothing. The context is what a component's settings are checked against:
// the timeline's own assets by name, and whether the render is for delivery.
export async function readKit(directory, timeline, film, beats, context) {
  await validateComponents(beats, context);
  await validateProgressMarker(timeline.progressMarker);
  await validateTransitions(beats, film);
  const kit = await readBrandKit(directory);
  if (!kit) {
    const user = film.kitScene ? 'The kit\'s standard scene needs'
      : beats.some(beat => beat.component !== undefined) ? 'A component needs'
        : timeline.accent !== undefined ? 'An accent needs'
          : timeline.progressMarker !== undefined ? 'A progress marker needs' : null;
    if (user) throw new Error(`${user} a brand kit. Missing brand.json next to the timeline`);
    return { assets: {}, settings: {} };
  }

  const accents = Object.keys(kit.brand.colours.accents);
  const accent = timeline.accent ?? accents[0];
  if (!accents.includes(accent)) {
    throw new Error(`Timeline accent must name one of the brand kit's accents: ${accents.join(', ')}`);
  }
  return { assets: kit.assets, settings: { brand: kit.brand, accent, progressMarker: timeline.progressMarker } };
}
