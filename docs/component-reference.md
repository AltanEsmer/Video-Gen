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

## Safe area

Every component places its type and logos inside the frame's [safe area](harness-design.md#safe-area), the part that a platform's controls do not cover, and keeps them at least two spacing units from each edge of the frame. In the 9:16 frame that box runs from 180 to 832 down. No setting moves a component outside it. A film changes the insets in its manifest.

A component lays out against the frame and safe area of the cut's [format](harness-design.md#formats), so the same beat reflows at 4:5, 1:1 and 16:9. Copy wraps to the width of the format's content box, which is 624 units in the three upright formats and 1152 at 16:9 with the fixture's brand kit.

## Card row

Not built yet.

## Device frame

Not built yet.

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

Not built yet.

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
