import { stat } from 'node:fs/promises';
import { readBrandKit } from './brand.mjs';
import { isRecord } from './files.mjs';
import { validateSettings } from './view/kit/settings.mjs';

// A component is a module in this folder, named as beats name it.
const componentFolder = new URL('./view/kit/components/', import.meta.url);

async function loadComponent(name) {
  if (!/^[a-z][a-z0-9-]*$/.test(name)) return null;
  const module = new URL(`${name}.mjs`, componentFolder);
  if (!(await stat(module).catch(() => null))?.isFile()) return null;
  return import(module);
}

async function validateComponents(beats, context) {
  for (const [index, beat] of beats.entries()) {
    const { component } = beat;
    if (component === undefined) continue;
    const label = `Beat ${index + 1} (${beat.title})`;
    if (!isRecord(component) || typeof component.name !== 'string' || !component.name) {
      throw new Error(`${label} component must be an object with a name`);
    }
    const module = await loadComponent(component.name);
    if (!module) throw new Error(`${label} has unknown component "${component.name}"`);
    const problem = validateSettings(module.settings, component, context);
    if (problem) throw new Error(`${label} component ${component.name} ${problem}`);
  }
}

// What a timeline takes from the kit: checked components, the film folder's
// brand kit with its assets, and the accent the timeline names. A film
// without a brand kit, components or the kit's scene takes nothing. The
// context is what a component's settings are checked against: the timeline's
// own assets by name, and whether the render is for delivery.
export async function readKit(directory, timeline, film, beats, context) {
  await validateComponents(beats, context);
  const kit = await readBrandKit(directory);
  if (!kit) {
    const user = film.kitScene ? 'The kit\'s standard scene needs'
      : beats.some(beat => beat.component !== undefined) ? 'A component needs'
        : timeline.accent !== undefined ? 'An accent needs' : null;
    if (user) throw new Error(`${user} a brand kit. Missing brand.json next to the timeline`);
    return { assets: {}, settings: {} };
  }

  const accents = Object.keys(kit.brand.colours.accents);
  const accent = timeline.accent ?? accents[0];
  if (!accents.includes(accent)) {
    throw new Error(`Timeline accent must name one of the brand kit's accents: ${accents.join(', ')}`);
  }
  return { assets: kit.assets, settings: { brand: kit.brand, accent } };
}
