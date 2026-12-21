# Component reference

This is the one place that lists each kit component with its settings and their ranges, so a timeline can be authored without reading a component's code. [ADR 0008](adr/0008-build-films-from-a-manifest-a-kit-and-a-brand-kit.md) records the kit and the brand kit that styles it. The [harness design](harness-design.md#kit) describes the standard scene and how a component is added.

## Name a component in a beat

A beat names one component in a `component` object, with the component's `name` and its settings.

```json
{
  "title": "Promise",
  "duration": 2,
  "component": {
    "name": "headline",
    "label": "KİT ÖRNEĞİ",
    "title": "Fikirden yayına",
    "supporting": "Her karede aynı marka, aynı ışık."
  }
}
```

Before drawing, the command rejects an unknown component, an unknown setting, a value outside its range and a missing required setting. Each error starts with the beat's label, such as `Beat 2 (Proof) component headline setting "titleSize" must be between 40 and 160`.

Lengths are in frame units. The frame is the preview size of the cut's [format](harness-design.md#formats) at both profiles, 720 × 1280 at 9:16, and the master draws it one and a half times larger.

No setting takes a colour or a font. Colours, fonts, spacing and motion come from the [brand kit](harness-design.md#brand-kit). A timeline may name one of the brand kit's accents for all its beats with a top-level `"accent": "ember"`. Without one it takes the brand kit's first accent.

## Entry motion

A component enters from the start of its beat with the brand kit's entry motion, over the brand kit's motion duration. Its parts start in turn. Each part waits one more stagger delay than the part before it, measured as a share of the duration.

A beat's own `motion` replaces the brand kit's entry motion for that beat and keeps the brand kit's duration. When the beat's motion is `stagger`, its own `delay` sets the wait between parts.

## Copy

Copy is drawn only from the brand kit's fonts. Every component fits its copy to a place with a width, a limit of lines or a height, and a minimum size.

1. Copy wraps between words to the width of its place.
2. While a word is wider than the place, or the lines are more than it holds, the size comes down one unit at a time to the minimum.
3. Copy that does not fit at the minimum size stops the command before the first frame. The error names the beat and the line, such as `Beat 2 (Proof) title "…" is too long for its place. It does not fit at the minimum size of 53`. Shorten the copy or split it over two beats.

A character with no glyph in the brand kit's fonts stops the command in the same way, with the beat and the character, such as `Beat 1 (Promise) title "Fikirden → yayına" uses "→" (U+2192), which has no glyph in the brand kit's fonts`. No other font stands in for it. A letter typed with a combining mark counts as the single letter it spells.

Both checks cover every beat of the timeline, also when the command renders one beat or a still. Nothing is published when one fails. Each component's entry lists the place and minimum size of its copy.

## Images and templates

An `image` setting is a slot for one of the timeline's own assets. It names the asset as the timeline's `assets` name it, and the file must be a PNG, JPEG, WebP or SVG image that is listed in `credits.json` like every other asset. `fit` states how the image fills a slot of another shape. `cover` fills the slot and crops what does not fit. `contain` shows the whole image and leaves the rest of the slot in the surface colour.

```json
{
  "assets": { "screen": "images/screen.png" },
  "beats": [
    { "title": "Phone", "duration": 1.5, "component": { "name": "device-frame", "image": "screen" } }
  ]
}
```

A template is a timeline that is not finished yet. It wraps placeholder copy in one pair of square brackets, such as `"title": "[Başlık]"`, and leaves out the `image` or `footage` of a slot. The preview profile renders a template for review. It draws the copy with its brackets and draws an empty slot as a dashed outline with a cross through it. The master profile rejects a template before drawing and names the beat, for example `Beat 2 (Product) component device-frame slot "image" has no asset. The master profile needs one`. Copy that only contains brackets, such as `[Yeni] sürüm`, is final copy.

## Footage

A `footage` setting plays a screen recording in a component's screen, as the device frame's `footage` does. It names a recording in the timeline's `assets` with an `.mp4`, `.mov` or `.webm` file, and `start` says where in the recording the beat begins. The recording plays at 30 fps from that point for the length of the beat, with `fit` as for an image. The picture that the beat shows on each film frame is the same in every render, in the preview and the master.

```json
{
  "assets": { "demo": "footage/demo.mp4" },
  "beats": [
    { "title": "Product", "duration": 3, "component": { "name": "device-frame", "footage": "demo", "start": 0.5 } }
  ]
}
```

1. A recording of another frame rate is conformed to 30 fps: each film frame shows the recording's frame nearest that time.
2. A recording that cannot be decoded, or that ends before the beat needs it, stops the command before anything is drawn. The error names the beat, such as `Beat 2 (Product) footage "demo" is too short: the beat needs footage frames 135 to 194 at 30 fps and the recording has 150`.
3. Sound in a recording is ignored. Add the film's sound as [sound cues](sound-cues.md).
4. A recording is credited in `credits.json` like every other asset. The creator's own recordings are credited as `Original`.
5. Decoding adds about 0.9 seconds of render time per second of 1080p footage, at the preview and at the master, measured on an Apple M4 Pro.

## Safe area

Every component places its type and logos inside the frame's [safe area](harness-design.md#safe-area), the part that a platform's controls do not cover, and keeps them at least two spacing units from each edge of the frame. In the 9:16 frame that box runs from 180 to 832 down. No setting moves a component outside it. A film changes the insets in its manifest.

A component lays out against the frame and safe area of the cut's [format](harness-design.md#formats), so the same beat reflows at 4:5, 1:1 and 16:9. Copy wraps to the width of the format's content box, which is 624 units in the three upright formats and 1152 at 16:9 with the fixture's brand kit.

## Card row

`"name": "card-row"`

Two to four cards on the surface colour, each with a short accent rule, a title and an optional body, under an optional title for the row. The block sits in the middle of the content box. The row's title enters first and the cards follow in the order the beat lists them. Each fades in while it rises two spacing units into place.

```json
{
  "name": "card-row",
  "title": "Neler yapıyoruz",
  "cards": [
    { "title": "Tasarım", "body": "Marka ve arayüz" },
    { "title": "Yazılım", "body": "Web ve mobil ürünler" }
  ]
}
```

| Setting | Type | Range | Default |
| --- | --- | --- | --- |
| `cards` | List of cards | 2–4 cards | Required |
| `cards[].title` | Text | Nonempty | Required |
| `cards[].body` | Text | Nonempty | No body |
| `title` | Text | Nonempty | No title |
| `layout` | Choice | `auto`, `row`, `column`, `grid` | `auto` |

The row arranges itself to fit the content box. A `column` stands the cards one below the other at the full width of the box, a `row` stands them side by side, and a `grid` sets them in two columns. `auto` prefers a row when the box is more than a quarter wider than it is tall, and a column otherwise, with the grid between them. It takes the first preferred arrangement that fits at 80 % of full size or more, and otherwise the arrangement that keeps the most size. All cards take the height of the tallest one.

Copy comes down in size to make the row fit. The row's title, the cards' titles and bodies, and the padding and gaps all come down together in steps of 5 % to 60 % of their full size. Below that the command refuses the row. A row title and a card title keep to two lines and a body to three, and a word wider than its card is refused with an error that names the card, such as `Beat 1 (Services) card 2 body "…" is too long for its place`. A row that is too tall even at 60 % is refused with `component card-row is N units taller than the frame allows`. Two, three or four cards with titles and one-line bodies under a row title fit the content box of every format, with the progress marker on.

The cards enter with the vocabulary's `stagger` motion at the brand kit's stagger delay, over the brand kit's motion duration. The brand kit's entry motion does not apply to this component. A beat's own `motion` replaces the stagger, as for any component. Every part is fully in when the entry ends: when the delay times the number of parts would pass the end of the entry, the delay is shortened so that the last part starts at nine tenths of the entry at the latest.

Full sizes are 56 units for the row's title, 40 for a card's title and 28 for its body. A card has one spacing unit of padding, and one spacing unit separates the cards.

From the brand kit it reads the surface colour for the cards, the text colour for titles, the muted text colour for bodies, the timeline's accent for the rules, the spacing unit, the corner radius, the fonts and the motion style.

## Device frame

`"name": "device-frame"`

A phone or a browser window that holds an image or plays a screen recording, with an optional caption under it. The device is as large as the [safe area](#safe-area) allows and is centred in it with its caption. It fades in while it rises two spacing units into place, and the caption follows.

| Setting | Type | Range | Default |
| --- | --- | --- | --- |
| `device` | Choice | `phone`, `browser` | `phone` |
| `image` | Image slot | The name of an image asset | Empty slot, rejected at master |
| `footage` | Footage slot | The name of an MP4, MOV or WebM asset, not together with `image` | Empty slot, rejected at master |
| `start` | Number | 0–36000 seconds into the recording | 0 |
| `fit` | Choice | `cover`, `contain` | `cover` |
| `caption` | Text | Nonempty | No caption |

The phone's screen is 9 to 19.5 inside a bezel of half a spacing unit, with a speaker pill over its top edge. The browser window's screen is 16 to 10 under a bar two spacing units high, which carries three dots and an address field. The caption is 34 units high and centred.

From the brand kit it reads the surface colour for the device and for the part of the screen a contained image leaves free, the muted text colour for the outline, the dots and the caption, the background colour for the address field, the spacing unit, the corner radius for the browser window, the fonts and the motion style. The phone's corners follow its width.

## Headline

`"name": "headline"`

A short accent rule with a label, a title and a supporting line, stacked in the middle of the safe area. Copy wraps to the width of the safe area inside the frame's margins and is [fitted](#copy) to its place. The rule and label enter first, then the title, then the supporting line. Each part fades in while it rises two spacing units into place.

| Setting | Type | Range | Default |
| --- | --- | --- | --- |
| `title` | Text | Nonempty | Required |
| `label` | Text | Nonempty | No label |
| `supporting` | Text | Nonempty | No supporting line |
| `align` | Choice | `left`, `center` | `left` |
| `titleSize` | Number | 40–160 | 88 |

| Copy | Size | Lines | Minimum size |
| --- | --- | --- | --- |
| `label` | 28 | 1 | 22 |
| `title` | `titleSize` | 3 | Six tenths of `titleSize`, rounded |
| `supporting` | 38 | 3 | 30 |

The stack stays inside the safe area. When it would be taller, the title comes down in size to the height the other parts leave, to no less than its minimum.

From the brand kit it reads the text colour for the title, the muted text colour for the label and supporting line, the timeline's accent for the rule, the spacing unit for margins, gaps and the rise, the fonts and the motion style.

## Image panel

`"name": "image-panel"`

An image on a panel in the surface colour, with an optional caption under it. The image sits one spacing unit inside the panel, and both have the brand kit's corner radius. The panel is as wide as the [safe area](#safe-area) allows, or as tall when the shape is narrow, and is centred in it with its caption. It fades in while it rises two spacing units into place, and the caption follows.

| Setting | Type | Range | Default |
| --- | --- | --- | --- |
| `image` | Image slot | The name of an image asset | Empty slot, rejected at master |
| `fit` | Choice | `cover`, `contain` | `cover` |
| `aspect` | Number | 0.5–2 | 1 |
| `caption` | Text | Nonempty | No caption |

`aspect` is the width of the image area divided by its height, so 0.8 is a 4 to 5 panel and 1.6 is a 16 to 10 panel. The caption is 34 units high and centred.

From the brand kit it reads the surface colour for the panel, the muted text colour for the caption, the spacing unit, the corner radius, the fonts and the motion style.

## Logo end card

`"name": "logo-end-card"`

The brand kit's logo over an accent rule, a call to action and a supporting line, centred in the content box. The logo is drawn from the logo file the brand kit names, at its own proportions, and no setting can name another file. The logo enters first, then the rule and the call to action, then the supporting line. Each fades in while it rises two spacing units into place.

| Setting | Type | Range | Default |
| --- | --- | --- | --- |
| `callToAction` | Text | Nonempty | Required |
| `supporting` | Text | Nonempty | No supporting line |
| `logoWidth` | Number | 80–480 | 240 |

The entry ends with the brand kit's motion duration, and from then to the end of the beat no pixel changes, so the card can be read. The command rejects a beat that leaves less than 1 second of that stillness. With a brand kit that enters in 0.8 seconds, the beat must last at least 1.8 seconds.

The call to action is 56 units high and comes down to 40 before it is refused, in up to three lines. The supporting line is 34, down to 26, in up to two lines. A long call to action shrinks first, and the command refuses one that does not fit at 40 with an error that names `callToAction`. It rejects a card whose logo leaves no room for the call to action, so reduce `logoWidth`. The logo file needs a width and a height of its own, which an SVG gives with its `width` and `height` attributes.

From the brand kit it reads the logo, the text colour for the call to action, the muted text colour for the supporting line, the timeline's accent for the rule, the spacing unit, the fonts and the motion style.

## Progress marker

A line of one segment for each beat, along the top or the bottom of the content box. The segments up to the beat that is playing are in the accent, and the rest are in the muted text colour at a third of its strength. The segment of the beat that is playing fills from the left with the brand kit's entry motion, over the brand kit's motion duration, and then holds until the next beat.

The marker shows on every beat, so a beat does not name it, and naming it as a component is refused as an unknown component. The timeline turns it on with a top-level `progressMarker` object of settings. An empty object takes the defaults.

```json
{
  "film": "kit-fixture",
  "progressMarker": { "position": "top" },
  "beats": []
}
```

| Setting | Type | Range | Default |
| --- | --- | --- | --- |
| `position` | Choice | `top`, `bottom` | `top` |

The line is a quarter of a spacing unit high, and a third of a spacing unit separates its segments. The marker takes that line and one spacing unit below or above it from the content box, so the components of all beats lay out in the rest and never touch it.

The marker is drawn inside each beat's picture, so a beat's [transition](#transitions) carries it. The outgoing beat's marker, with its own last frame's fill, leaves with that beat while the incoming beat's marker, filling from its start, arrives with it, and the picture is whole again when the transition ends. A timeline needs nothing more than the `progressMarker` setting, and a beat does not name the marker or opt out of it.

Before drawing, the command rejects a `progressMarker` that is not an object, an unknown setting and a value outside its range, with an error such as `Timeline progressMarker setting "position" must be one of top, bottom`.

From the brand kit it reads the timeline's accent, the muted text colour, the spacing unit and the motion style.

## Stat counter

`"name": "stat-counter"`

A number that counts up from zero to its value, with an optional prefix, suffix and label, in the middle of the content box. The number and the label fade in while they rise two spacing units into place.

| Setting | Type | Range | Default |
| --- | --- | --- | --- |
| `value` | Number | 0–999999999, at most 3 decimal places | Required |
| `prefix` | Text | Nonempty | No prefix |
| `suffix` | Text | Nonempty | No suffix |
| `label` | Text | Nonempty | No label |
| `countDuration` | Number | 0.2–10 seconds, shorter than the beat | 1.2 |
| `notation` | Choice | `1234.5`, `1234,5`, `1,234.5`, `1.234,5`, `1 234,5` | `1234.5` |
| `size` | Number | 80–320 | 200 |

The count starts with the beat and takes `countDuration`. It follows `ease-out-cubic` from the vocabulary and shows only steps that are complete, so the value first appears on the frame where `countDuration` ends, written exactly as the timeline gives it. From then on the number does not change. A `value` of `4.9` counts in tenths and one of `128` in whole numbers. The number changes on whole film frames, so the shutter samples of one master frame show the same digits.

Each `notation` is named by how it writes one thousand two hundred and thirty-four and a half: the mark between thousands, if any, and the decimal mark.

Every digit has a place of one width, the width of the widest digit in the font. The places are set out for the final value and filled from the right, so the digits, the marks and the suffix stay where they are while the number grows. A prefix stays against the first digit that is showing. The number comes down from its `size` to 60 % of it when it is wider than the content box, and the command rejects one that is wider even then.

The label is 38 units high, down to 28, in up to two lines.

From the brand kit it reads the text colour for the number, the muted text colour for the label, the spacing unit, the fonts and the motion style.

## Transitions

A beat may name the transition that brings it in. Without one it comes in on a cut.

```json
{
  "title": "Proof",
  "duration": 2,
  "transition": { "name": "push", "duration": 0.5, "from": "right", "motion": { "name": "ease-in-out-cubic" } },
  "component": { "name": "headline", "title": "Tek kit, dört film" }
}
```

| Transition | What it shows | Own settings | Default motion |
| --- | --- | --- | --- |
| `cut` | The incoming beat replaces the outgoing beat on its first frame | None | None |
| `crossfade` | The outgoing beat dissolves into the incoming beat | None | `linear` |
| `push` | The incoming beat slides in from one edge and pushes the outgoing beat out through the opposite edge | `from` | `ease-in-out-cubic` |
| `wipe` | A hard edge crosses the frame from one side and uncovers the incoming beat. Neither beat moves | `from` | `ease-in-out-cubic` |

Every transition except `cut` takes these settings. A `cut` takes none.

| Setting | Type | Range | Default |
| --- | --- | --- | --- |
| `duration` | Seconds | Above 0, at least one frame, at most the beat's duration | Required |
| `motion` | Motion from the [shared vocabulary](../films/motion-study/README.md#name-a-motion-in-a-timeline) | Any motion with its parameters in range | The transition's default motion |
| `from` (`push`, `wipe`) | Choice | `left`, `right`, `top`, `bottom` | `right` for `push`, `left` for `wipe` |

`from` is the edge of the frame that the incoming beat comes in from.

**Timing.** A transition runs inside the incoming beat's first frames, so adding, removing or retiming one never changes the length of the film or the start of any beat. A duration is rounded to whole frames. A transition of N frames mixes the two beats on each of those frames. Frame k of the beat, counted from 0, shows the motion's value at (k + 1) / (N + 1). The frame before the beat shows the outgoing beat alone and frame N shows the incoming beat alone. A motion that overshoots is held between the two beats.

**What each beat shows.** The outgoing beat holds its last frame. The incoming beat's clock starts on the transition's first frame, so its component enters while the transition runs. Shorten the transition or the brand kit's motion duration when the incoming beat should be settled before the transition ends.

**Stills, single beats and the master.** `--still` and `--beat` show a transition as the whole film does at that time. A beat exported alone starts with its transition and with the last frame of the beat before it. At master, every shutter sample of an output frame stays on one side of the end of a transition, so preview and master leave it on the same frame.

Before drawing, the command rejects a transition on the first beat, one that lasts longer than its beat, an unknown transition, an unknown setting or motion and a missing duration. Each error starts with the beat's label, such as `Beat 3 (Push) transition push lasts 0.5 seconds, longer than its beat of 0.4 seconds`.

The standard scene draws transitions. A film with its own scene module draws them with `createTransitions`, as the [harness design](harness-design.md#kit) describes.

## What each entry records

- What the component shows and the content a beat gives it
- Each setting with its type, range and default
- The place and minimum size of each piece of copy
- Which brand kit values it reads
