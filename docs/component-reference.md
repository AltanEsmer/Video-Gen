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

Lengths are in frame units. The frame is 720 × 1280 at both profiles, and the master draws it one and a half times larger.

No setting takes a colour or a font. Colours, fonts, spacing and motion come from the [brand kit](harness-design.md#brand-kit). A timeline may name one of the brand kit's accents for all its beats with a top-level `"accent": "ember"`. Without one it takes the brand kit's first accent.

## Entry motion

A component enters from the start of its beat with the brand kit's entry motion, over the brand kit's motion duration. Its parts start in turn. Each part waits one more stagger delay than the part before it, measured as a share of the duration.

A beat's own `motion` replaces the brand kit's entry motion for that beat and keeps the brand kit's duration. When the beat's motion is `stagger`, its own `delay` sets the wait between parts.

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

A template is a timeline that is not finished yet. It wraps placeholder copy in one pair of square brackets, such as `"title": "[Başlık]"`, and leaves out the `image` of a slot. The preview profile renders a template for review. It draws the copy with its brackets and draws an empty slot as a dashed outline with a cross through it. The master profile rejects a template before drawing and names the beat, for example `Beat 2 (Product) component device-frame slot "image" has no asset. The master profile needs one`. Copy that only contains brackets, such as `[Yeni] sürüm`, is final copy.

## Safe area

Every component places its type and logos inside the frame's [safe area](harness-design.md#safe-area), the part that a platform's controls do not cover, and keeps them at least two spacing units from each edge of the frame. In the 9:16 frame that box runs from 180 to 832 down. No setting moves a component outside it. A film changes the insets in its manifest.

## Card row

Not built yet.

## Device frame

`"name": "device-frame"`

A phone or a browser window that holds an image, with an optional caption under it. The device is as large as the [safe area](#safe-area) allows and is centred in it with its caption. It fades in while it rises two spacing units into place, and the caption follows.

| Setting | Type | Range | Default |
| --- | --- | --- | --- |
| `device` | Choice | `phone`, `browser` | `phone` |
| `image` | Image slot | The name of an image asset | Empty slot, rejected at master |
| `fit` | Choice | `cover`, `contain` | `cover` |
| `caption` | Text | Nonempty | No caption |

The phone's screen is 9 to 19.5 inside a bezel of half a spacing unit, with a speaker pill over its top edge. The browser window's screen is 16 to 10 under a bar two spacing units high, which carries three dots and an address field. The caption is 34 units high and centred.

From the brand kit it reads the surface colour for the device and for the part of the screen a contained image leaves free, the muted text colour for the outline, the dots and the caption, the background colour for the address field, the spacing unit, the corner radius for the browser window, the fonts and the motion style. The phone's corners follow its width.

## Headline

`"name": "headline"`

A short accent rule with a label, a title and a supporting line, stacked in the middle of the safe area. Copy wraps to the width of the safe area inside the frame's margins. The rule and label enter first, then the title, then the supporting line. Each part fades in while it rises two spacing units into place.

| Setting | Type | Range | Default |
| --- | --- | --- | --- |
| `title` | Text | Nonempty | Required |
| `label` | Text | Nonempty | No label |
| `supporting` | Text | Nonempty | No supporting line |
| `align` | Choice | `left`, `center` | `left` |
| `titleSize` | Number | 40–160 | 88 |

The label is 28 units high and the supporting line is 38.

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

Not built yet.

## Progress marker

Not built yet.

## Stat counter

Not built yet.

## Transitions

Not built yet. Beats cut from one to the next.

## What each entry records

- What the component shows and the content a beat gives it
- Each setting with its type, range and default
- Which brand kit values it reads
