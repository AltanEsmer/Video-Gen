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

## Safe area

Every component places its type and logos inside the frame's [safe area](harness-design.md#safe-area), the part that a platform's controls do not cover, and keeps them at least two spacing units from each edge of the frame. In the 9:16 frame that box runs from 180 to 832 down. No setting moves a component outside it. A film changes the insets in its manifest.

A component lays out against the frame and safe area of the cut's [format](harness-design.md#formats), so the same beat reflows at 4:5, 1:1 and 16:9. Copy wraps to the width of the format's content box, which is 624 units in the three upright formats and 1152 at 16:9 with the fixture's brand kit.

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
