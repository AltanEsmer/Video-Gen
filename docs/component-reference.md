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

## Copy

Copy is drawn only from the brand kit's fonts. Every component fits its copy to a place with a width, a limit of lines or a height, and a minimum size.

1. Copy wraps between words to the width of its place.
2. While a word is wider than the place, or the lines are more than it holds, the size comes down one unit at a time to the minimum.
3. Copy that does not fit at the minimum size stops the command before the first frame. The error names the beat and the line, such as `Beat 2 (Proof) title "…" is too long for its place. It does not fit at the minimum size of 53`. Shorten the copy or split it over two beats.

A character with no glyph in the brand kit's fonts stops the command in the same way, with the beat and the character, such as `Beat 1 (Promise) title "Fikirden → yayına" uses "→" (U+2192), which has no glyph in the brand kit's fonts`. No other font stands in for it. A letter typed with a combining mark counts as the single letter it spells.

Both checks cover every beat of the timeline, also when the command renders one beat or a still. Nothing is published when one fails. Each component's entry lists the place and minimum size of its copy.

## Safe area

Every component places its type and logos inside the frame's [safe area](harness-design.md#safe-area), the part that a platform's controls do not cover, and keeps them at least two spacing units from each edge of the frame. In the 9:16 frame that box runs from 180 to 832 down. No setting moves a component outside it. A film changes the insets in its manifest.

## Card row

Not built yet.

## Device frame

Not built yet.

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
- The place and minimum size of each piece of copy
- Which brand kit values it reads
