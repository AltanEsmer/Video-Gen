# Video-Gen harness design

The harness is the tools, stages and review gates in which the agent works as designer and producer to turn a brief into a cut. Esmer Market is the first film through the new workflow. It is a 12–15 second vertical film with three beats and Director review.

## Production stages

1. **Brief** — Record audience, promise, duration, delivery and review mode.
2. **Reference board** — Collect links to motion work with notes on decisions that could inform this film.
3. **Style frames** — Render key moments in two or three directions for Director review.
4. **Look review** — Give a fresh high-effort reviewer the brief, the reference board and the rendered output. Resolve failures or bring remaining issues to the creator after two send-backs. In Director mode, ask the creator to choose the direction.
5. **Animatic** — Render a timed draft with guide sound. Use the preview profile for the full sequence.
6. **Creator timing approval** — Record approval or requested changes before full production in Director mode.
7. **Cut** — Produce the film using the approved timing and direction. In Autonomous mode, the creator first sees the cut. In Studio mode, the creator also reviews each scene during production.
8. **Look review** — Repeat the independent review with stills and motion contact sheets.
9. **File verification** — Verify the staged output and fully decode it before publication to its local path. Report automated checks separately from viewing and listening checks.

Keep the brief, reference board, film manifest, brand kit, timelines, scene modules, assets, credits and review records in the film folder. Track one issue per stage and keep any fixes in their stage's issue.

## Series

A series is several films in one look, kept in one film folder. It shares one brief, one reference board and one brand kit. Each film adds its own promise, copy, timeline, assets, credits and review records.

1. **First film** — Use Director mode. The creator chooses the direction after the style-frame review and approves the animatic timing. The chosen direction is saved as the series brand kit.
2. **Later films in the approved look** — Use Autonomous mode under [ADR 0004](adr/0004-choose-how-to-review-a-film.md). The creator first sees the finished cut.

Every film passes its own look review under [ADR 0007](adr/0007-require-an-independent-look-review.md) and its own file verification, whichever mode it uses. The stages and gates stay the same. Only the mode changes.

## Timeline and render

A saved JSON timeline holds ordered beats, durations, on-screen text, motion choices and relative cue times. Picture and audio cues use the same fixed clock. Save a timing-only revision as new JSON and render it to a separate path so both cuts remain available.

One local command validates the timeline and checks assets before drawing. Headless Chromium captures three.js frames against the fixed clock. In the 9:16 format the preview is 720 × 1280 and the master is 1080 × 1920, and each other [format](#formats) has its own two sizes. The profiles share framing and timing and use 30 fps SDR H.264 with 48 kHz stereo AAC. Use original, CC0 or CC BY assets and credit third-party files. Blender may prepare assets for local use.

Render and inspect one beat before expanding the film. Measure a full preview against the two-minute budget and the master against twenty minutes. Confirm a timing edit with a second render. Keep visual quality and the creator's verdict as separate acceptance checks.

## Film manifest

Each film folder holds a film manifest named `film.json` beside its timelines. It declares the films in that folder by name. A timeline names one of them in its `film` field, and the command reads the manifest from the timeline's own folder. Adding a film means adding files to its folder. The shared harness names no film. [ADR 0008](adr/0008-build-films-from-a-manifest-a-kit-and-a-brand-kit.md) records the decision.

```json
{
  "films": {
    "esmer-market-cut": {
      "scene": "cut.mjs",
      "validation": "validate-cut.mjs",
      "requiredAssets": ["logo", "fontLatin", "fontLatinExtended"]
    }
  }
}
```

| Setting | Required | Meaning |
| --- | --- | --- |
| `scene` | Yes | The scene module that draws the film, or `kit:standard` for the [kit's standard scene](#kit). |
| `validation` | No | A module with the film's own timeline rules. |
| `requiredAssets` | No | Asset names that every timeline of the film must list. The default is none. |
| `maxDuration` | No | The longest a timeline of the film may run, in seconds. The default is 15 and the ceiling is 60. |
| `loudness` | No | The [loudness target](sound-cues.md#loudness-target) of the full cut: `target` in LUFS and `tolerance` in LU. The default is no target. |
| `formats` | No | The [formats](#formats) the film supports, in the film's own order. The first is the one it renders in when the command names none. The default is 9:16 alone. |
| `safeArea` | No | The film's own [safe-area](#safe-area) insets for a format. The default is the format's safe area. |

Module paths are relative to the film folder and must resolve to files inside it, also when reached through a link. Before drawing, the command rejects a timeline that names an undeclared film, a module outside the folder and a setting it does not know. Each error names the film.

A validation module exports `validate(beats, { sampleMotion, validateMotion })`. It receives the checked beats with their resolved cue frames and throws an error that names the beat. The harness passes in the two functions of its motion vocabulary, so the module imports nothing from outside the film folder.

The film folder is served to the browser from wherever it is on disk, so a copied folder renders with its own scene modules. A scene module imports the shared view code as `/harness/view/…` and three.js as `three`.

A timeline that runs past its film's maximum is rejected before drawing. The error names the beat that crosses it, for example `Beat 6 (Rest) makes the timeline longer than 30 seconds`. A manifest that asks for more than 60 seconds is rejected too. The [long motion study](../films/motion-study/README.md#thirty-second-fixture) raises its maximum to 30 seconds.

Run `./tests/film-manifest.sh` for the manifest checks and `./tests/film-duration.sh` for the maximum duration.

## Formats

A format is the shape of a cut, named by its aspect ratio. One timeline renders in every format its film supports. The formats are data in `harness/formats.mjs`: each has the picture that each profile draws and a [safe area](#safe-area). A new format is added there.

| Format | Preview | Master |
| --- | --- | --- |
| 9:16 | 720 × 1280 | 1080 × 1920 |
| 4:5 | 720 × 900 | 1080 × 1350 |
| 1:1 | 720 × 720 | 1080 × 1080 |
| 16:9 | 1280 × 720 | 1920 × 1080 |

The frame that scenes lay out in is the format's preview size, in frame units. Both profiles draw that frame, and the master draws it one and a half times larger.

A film declares the formats it supports in its manifest. A film that declares none supports 9:16 only, so a film made before formats renders as it did. A film drawn by the kit's standard scene can declare any of them, because kit components lay out against the frame and its safe area. A film with its own scene module declares the formats that scene was built for, and no others.

```json
{
  "films": {
    "sample-film": {
      "scene": "kit:standard",
      "formats": ["9:16", "4:5", "1:1", "16:9"]
    }
  }
}
```

`render-film` and `verify-film` take `--format`. Without it they use the first format the film declares.

```sh
./render-film films/kit-fixture/formats.json preview renders/formats-4x5.mp4 --format 4:5
./verify-film films/kit-fixture/formats.json preview renders/formats-4x5.mp4 --format 4:5
./render-film films/kit-fixture/formats.json master renders/formats-16x9.png --format 16:9 --still 0.9 --guides
```

Before drawing, the command rejects a format that does not exist and a format the film does not support, for example `Film "motion-study" does not support format 16:9. It supports 9:16`. It also rejects a manifest whose `formats` is not a list of known formats, each named once. Verification checks the stream size for the chosen format and profile, so a cut of the wrong shape fails with `Expected 720 × 720 preview picture, got 720 × 1280`. Verify a cut with the same `--format` it was rendered with.

A [contact sheet](look-review.md) follows the shape of the cut it is given. Every frame is scaled to fit a 456 × 456 box, so the longer side of a thumbnail is 456 in every format.

**Laying out for every format.** A scene or component that supports more than one format follows these rules.

- Take every position and size from the frame and the safe area it is given: `kit.content` for type and logos and `kit.frame` for pictures and backgrounds. Never write 720 or 1280 into a layout.
- Size the canvas from the `width` and `height` in the settings and build the camera with `kit.camera()`, which covers the frame of the chosen format.
- Expect the content box to change shape. With the fixture's brand kit it is 624 × 652 at 9:16, 624 × 772 at 4:5, 624 × 624 at 1:1 and 1152 × 540 at 16:9. Height is the short side at 16:9, so a stack that fits a vertical frame can be too tall there. Measure the stack against `kit.content.height` in `create` and throw when it does not fit.
- Choose the arrangement from the box, not from the format's name. A component that can sit side by side does so when `kit.content.width` is greater than `kit.content.height`.
- Type sizes are frame units and are not scaled by the format. The short side of every frame is 720 units, so a size reads the same in each.
- Render a settled still with `--guides` in every format the film declares before a look review.

Run `./tests/film-formats.sh` for the format checks. Its fixture is `films/kit-fixture/formats.json`.

## Safe area

Each format carries a safe area as data: how far a platform's controls reach in from each edge of the frame, in frame units. The insets are in the table of [formats](#formats) in `harness/formats.mjs`.

| Format | Frame | Top | Right | Bottom | Left | Source |
| --- | --- | ---: | ---: | ---: | ---: | --- |
| 9:16 | 720 × 1280 | 180 | 44 | 448 | 44 | Meta's guidance for Reels, from memory |
| 4:5 | 720 × 900 | 64 | 44 | 64 | 44 | None. Placeholder |
| 1:1 | 720 × 720 | 44 | 44 | 44 | 44 | None. Placeholder |
| 16:9 | 1280 × 720 | 72 | 64 | 108 | 64 | None. Placeholder |

All of these insets are provisional. The insets for 4:5, 1:1 and 16:9 have no source at all. They are placeholder margins entered on 21 December 2026 so that the formats can be drawn and checked: about 7 % at the top and bottom of 4:5, 6 % all round 1:1, and for 16:9 a tenth at the top, 15 % at the bottom for a player's controls and 5 % at each side. Replace them with insets from a cited platform guide, recorded with its date on the series reference board, before a film is delivered in one of these formats.

The 9:16 insets follow Meta's guidance for Reels, which keeps the top 14 %, the bottom 35 % and 6 % at each side free of text and logos. The guidance was quoted from memory and not re-read when the values were entered on 21 December 2026. Platforms also change their controls. Confirm the 9:16 values against the source and date recorded on the series reference board before a film relies on them.

A film overrides any inset of a format in its manifest, and the insets it leaves out keep the format's values.

```json
{
  "films": {
    "sample-film": {
      "scene": "kit:standard",
      "safeArea": { "9:16": { "top": 120, "bottom": 320 } }
    }
  }
}
```

Before drawing, the command rejects an unknown format, an unknown inset, an inset below 0 and insets that leave no room in the frame. Each error names the film.

Every scene module receives the insets as `safeArea` in its settings, with `top`, `right`, `bottom` and `left`. Kit components place type and logos inside the safe area. `--guides` draws it over a still for the [look review](look-review.md#guided-stills):

```sh
./render-film films/kit-fixture/safe-area.json preview renders/beat-1-guides.png --beat 1 --still 1.5 --guides
```

The option is refused without `--still`, so an MP4 never carries guides. Run `./tests/kit-safe-area.sh` for the safe-area checks.

## Brand kit

A film folder that uses the kit holds one brand kit named `brand.json` beside its timelines. Every timeline in the folder shares it, so a brand kit edit restyles each of them on its next render and no timeline changes.

```json
{
  "colours": {
    "background": "#10151c",
    "surface": "#1b2430",
    "text": "#f5f1e8",
    "mutedText": "#a8b3c2",
    "accents": { "ember": "#ff7a4d", "mint": "#4fd1a5" }
  },
  "fonts": [
    { "weight": 700, "files": ["fonts/noto-sans-latin.woff2", "fonts/noto-sans-latin-ext.woff2"] }
  ],
  "logo": "logo/mark.svg",
  "spacing": 24,
  "cornerRadius": 16,
  "motion": { "entry": { "name": "ease-out-cubic" }, "duration": 0.8, "stagger": 0.15 }
}
```

| Setting | Meaning |
| --- | --- |
| `colours.background`, `colours.surface` | The background roles, written as `#rrggbb`. |
| `colours.text`, `colours.mutedText` | The text roles. Each must reach a contrast of 4.5 to 1 against both background roles. |
| `colours.accents` | One or more named accents. A timeline picks one with `"accent": "ember"` and otherwise takes the first. |
| `fonts` | One entry for each weight from 100 to 900, with its font files in order. The files of one weight act as one font. A glyph missing from the first file comes from the next. A component that asks for another weight gets the nearest one. TrueType, OpenType, WOFF and WOFF2 files are read. |
| `logo` | The approved logo file. |
| `spacing` | The spacing unit in frame units, from 1 to 200. |
| `cornerRadius` | The corner radius in frame units, from 0 to 200. |
| `motion.entry` | The motion from the shared vocabulary that components enter with. |
| `motion.duration` | How long an entry takes, from 0.1 to 5 seconds. |
| `motion.stagger` | The wait between the parts of a component, as a share of the duration from 0 to 0.45. |

All settings are required. The command checks the brand kit before drawing whenever the folder holds one. It requires one when a film names the kit's standard scene, a beat names a component or a timeline names an accent. Font and logo paths are relative to the film folder and must resolve to files inside it. They are credited in `credits.json` like a timeline's assets, under [ADR 0006](adr/0006-use-original-and-freely-licensed-assets.md). Type is drawn from these font files alone. A font file that cannot be loaded stops the render. The command reads each font file's character map, and the kit refuses [copy with a character](component-reference.md#copy) that the fonts of its weight have no glyph for.

A timeline carries no colour values. It names an accent, and its components take every colour from the brand kit.

Run `./tests/brand-kit.sh` for the brand kit checks.

## Kit

The kit is the shared view code in `harness/view/kit/`. The [component reference](component-reference.md) lists what a timeline can ask of it.

**Standard scene.** A manifest names it with `"scene": "kit:standard"`, and the film folder then needs no scene module. The scene draws each beat's component on the brand kit's background colour. When the timeline turns the [progress marker](component-reference.md#progress-marker) on, the scene draws it over every beat. `films/kit-fixture` is the fixture film for it.

**Scene settings.** `createFilm(settings)` receives the profile's `name`, `width` and `height` in pixels, the `assets`, the checked `beats`, the name of the [`format`](#formats), the `frame` that scenes lay out in, which is the format's preview size at both profiles, and the format's [`safeArea`](#safe-area) insets in the same units. In a folder with a brand kit it also receives the `brand` kit the name of the timeline's `accent` and the timeline's `progressMarker` settings, if it has any.

**Components in a film's own scene.** A scene module builds the kit from its settings and adds a beat's component beside its own objects.

```js
import { createKit } from '/harness/view/kit/kit.mjs';

export async function createFilm(settings) {
  const kit = await createKit(settings);
  const headline = await kit.component(settings.beats[0], 0);
  scene.add(headline.object);
  const camera = kit.camera();
  // In draw(context): headline.update(context), then render.
}
```

`createKit` loads the brand kit's fonts and logo. The kit works in frame units from the top left of the frame. `kit.camera()` is a camera for that frame and `kit.place(object, x, y)` puts an object in it. The kit also carries the brand kit's `colours` with the chosen `accent`, the `spacing`, `cornerRadius` and `logo`, the `safeArea` box that controls do not cover, the `content` box that type and logos stay inside, `kit.text` and `kit.rect` for drawing, and `kit.entry(context, index)` for the entry motion.

**Images.** `harness/view/kit/image.mjs` holds what the device frame and the image panel share. Its `image()` setting kind is a slot that names one of the timeline's image assets, and `createImage(kit, { asset, fit, width, height, radius })` returns a box that holds the image, fitted by cover or contain and clipped to rounded corners. The box's `show(source)` is the one place its content is drawn. The kit carries the timeline's `assets` by name, as addresses the page can load.

**Footage.** A timeline asset may be a recording in MP4, MOV or WebM, and a component setting of the `footage()` kind names it (`harness/view/kit/footage.mjs`). The browser never plays a recording. Before the browser opens, the command probes each recording and rejects one that cannot be decoded or is shorter than its beat needs, naming the beat. Then FFmpeg decodes the footage frames that drawing needs, conformed to 30 fps with the `fps` filter, into PNG files in the render's staging area. The page fetches them from `/footage/<first film frame of the beat>/<footage frame>.png`. Footage frame `n` is the `n`-th frame of the conformed recording. On film frame `f` of a beat that starts at film frame `s`, with a start offset of `t` seconds, the beat shows footage frame `round(t × 30) + f − s`. The footage frame follows the integer film frame, so all shutter samples of a master frame show the same one. A recording's sound is never read, because only sound cues are mixed.

The decoded frames are written to the staging area beside the output (a temporary folder for `--live`) and removed when the command ends, whatever the outcome. They are decoded again on every render, so there is no cache to invalidate and nothing is written to the film folder or to git. The command decodes only the film frames that the render needs, the first frame that the page draws on opening, and the last frame of the beat before a beat that a transition brings in. A recording is decoded from its start up to the last frame needed, so a late start offset costs the time to decode what precedes it.

**Preparing a frame.** A scene's `createFilm` result may carry `prepare(context)`, an asynchronous step that runs before each frame's synchronous `draw`. The clock calls it once per film frame, with the context of that frame, and the capture waits for it. A component returns `prepare(context)` beside `update(context)` to load what its frame shows, and draws it from `update`. The standard scene also prepares the outgoing beat at its last frame during a transition, because it draws that beat too. `window.drawFilmFrame` returns a promise.

**Templates.** The command reads a timeline for the profile it renders or verifies. At the master profile it rejects copy still wrapped in one pair of square brackets and a slot with no asset, before drawing and with the beat's label. This covers a beat's `text` lines and every setting of its component. The preview profile renders the same timeline and draws an empty slot as a dashed outline with a cross. `films/kit-fixture/template.json` is the fixture for it. Run `./tests/kit-images.sh` for the device frame and image panel checks and `./tests/kit-template.sh` for the template checks.

**Adding a component.** A component is one module in `harness/view/kit/components/`, named as beats name it. It exports its `settings`, declared with the kinds in `harness/view/kit/settings.mjs`, and `create(kit, settings, beat)`, which returns `{ object, update(context), prepare?(context) }` or a promise of it when the component loads an image. A kind's `check(value, context)` receives the timeline's `assets` by name and whether the render is for `delivery`, and a kind marked `slot: true` may be left out of a template. `create` runs for every beat before the first frame, so it measures its copy there and throws when the content cannot be drawn. The kit adds the beat's label to the error. `update` receives the clock's draw context. The module is also loaded by the command to check settings, so it must not touch the page when it is imported. Add the component's entry to the component reference in the same change.

A film's own scene draws the progress marker by building it from `harness/view/kit/progress-marker.mjs` with the settings it received. The marker returns the `content` box that is left beside it, and the scene gives that box to the kit before it builds the beats' components.

A component with several parts that enter in turn passes their number to `kit.entry(context, index, count)`, which shortens the stagger delay so that the last part starts by nine tenths of the entry and every part is in when the entry ends. A component measures its layout in frame units, never in pixels, so the preview and the master agree on what fits.

A component made of several shapes fades as one with `fade(object, opacity)` from `harness/view/kit/fade.mjs`.

**Content box.** `kit.content` is the box, as `x`, `y`, `width` and `height`, that a component lays type and logos out in. It lies inside the safe area and is never nearer an edge of the frame than two spacing units. A component that reads its positions from `kit.content` follows every format and every film's own insets. Pictures and backgrounds may fill `kit.frame`.

**Transitions.** A beat may name the transition that brings it in, as the [component reference](component-reference.md#transitions) lists them. The standard scene draws each beat alone, as it does on a cut. On a frame inside a transition it draws the outgoing beat on its last frame and the incoming beat on the current frame, copies each picture from the canvas and mixes the two. A beat therefore looks the same during a transition as it does on its own. Only the standard scene draws transitions: a film with its own scene module that names one is refused before drawing.

```js
import { createTransitions } from '/harness/view/kit/transitions.mjs';

const transitions = await createTransitions(renderer, settings.beats);
// In draw(context), where drawBeat(beatIndex, context) draws one beat alone on the canvas:
transitions.draw(context, drawBeat);
```

**Adding a transition.** A transition is one module in `harness/view/kit/transitions/`, named as beats name it. It exports its own `settings`, its default `motion` and a `fragment` of GLSL that defines `vec4 transition(vec2 uv, float progress)`. The function returns the colour at a point of the frame from `outgoing(uv)` and `incoming(uv)`. `uv` runs from the bottom left of the frame to the top right, and `progress` from 0 for the outgoing beat alone to 1 for the incoming beat alone. A module may export `uniforms(settings)` for the values its fragment declares. The duration and the motion belong to every transition and are checked for it. A module without a `fragment`, like `cut`, draws nothing. Add the transition to the component reference in the same change.

Run `./tests/kit-headline.sh` for the standard scene and headline checks, `./tests/kit-cards-counter-end-card.sh` and `./tests/kit-components-fit.sh` for the card row, the stat counter, the logo end card and the progress marker, and `./tests/kit-transitions.sh` for the transitions.

**Fitting copy.** `kit.text` is the one place copy is measured and drawn, so a component gets wrapping, shrinking and both [copy errors](component-reference.md#copy) by stating the place of each piece of copy.

```js
const title = kit.text({
  name: 'title', copy, size: 88, minSize: 53,
  width: kit.content.width, maxLines: 3, height: 400,
  colour: kit.colours.text, weight: 700, lineHeight: 1.08,
});
```

| Option | Meaning |
| --- | --- |
| `width` | The width copy wraps to, in frame units. |
| `maxLines`, `height` | The most lines the place holds and its height in frame units. Both are optional and both apply when given. |
| `size`, `minSize` | The size to draw at and the smallest size the copy may come down to. Without `minSize` the copy keeps its size. |
| `name` | What the error calls the copy, usually the setting's name. The default is `copy`. |

The result carries the `object` to draw, the `lines`, the `height` of the block and the `size` the copy was drawn at. Copy is measured in frame units, so the preview and the master fit it the same way. `kit.text` throws when the copy cannot fit at `minSize` or uses a character without a glyph. Inside a component's `create` the kit adds the beat's label. A scene module that calls `kit.text` itself should add its own.

Run `./tests/kit-fit-copy.sh` for the copy checks. Its fixture is `films/kit-fixture/fit-copy.json`.

## First acceptance test

The original Swift renderer and *From Brief to Video* are a frozen fixture. Use their existing command and tests to keep this baseline reproducible.

Use *From Brief to Video* for both cuts.

| Beat | First cut | Revised cut |
| --- | ---: | ---: |
| Write | 3 seconds | 3 seconds |
| Animate | 4 seconds | 3 seconds |
| Export | 3 seconds | 4 seconds |
| Total | 10 seconds | 10 seconds |

- **Before rendering** — Verify that every beat has a title, a positive duration, and a supported motion. Reject invalid timelines with an error that identifies the beat and the issue.
- **After rendering** — Use ffprobe to verify a 1280 × 720 video stream, a 10-second duration, and the absence of an audio stream. Check that the MP4 decodes successfully.
- **During review** — Watch both cuts. Check that the titles are readable, the transitions work, and Export starts one second earlier in the revision while the video ends at the same time. Keep both timelines and both MP4s for this comparison.
