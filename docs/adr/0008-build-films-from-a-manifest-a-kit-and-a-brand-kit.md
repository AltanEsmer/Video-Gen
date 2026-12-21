# Build films from a manifest, a kit and a brand kit

**Status** — Accepted

## Decision

**Film manifest.** Each film folder holds a film manifest that declares the named films in that folder. For each film it gives the scene module, an optional validation module, the required asset names, the maximum duration and the supported formats. A timeline keeps naming its film as before, and the harness finds the manifest in the timeline's own folder. The shared harness names no film and imports no film's validation code. A manifest path that resolves outside its film folder is refused. The maximum duration defaults to 15 seconds and a film may raise it to a ceiling of 60 seconds.

**Kit.** The kit is shared view code in the harness, beside the motion vocabulary and finishing effects. It holds components (headline, device frame, image panel, card row, stat counter and logo end card) and transitions between beats (cut, crossfade, push and wipe). A timeline turns the progress marker on for all its beats with a top-level `progressMarker` setting, drawn once over the finished picture. A beat may name one component with its settings and the transition that brings it in. A component declares its settings and their ranges in the same way a motion declares its parameters. An unknown component or setting is rejected before drawing with the beat's label. The kit offers a standard scene, and a film whose manifest names it needs no scene module. A film with its own scene module can use components beside its own objects.

**Brand kit.** One brand kit is saved per film folder and shared by every timeline in it. It is data and is validated before drawing. It holds colour roles (background, surface, text, muted text and named accents), font assets with their weights, the logo asset, a spacing unit, a corner radius and a motion style. A timeline chooses an accent by name and carries no colour values. Validation computes the contrast of each text role against each background role and rejects a brand kit that falls below 4.5 to 1 for body text. Components draw type only from the font assets the brand kit names. Fonts and the logo follow [ADR 0006](0006-use-original-and-freely-licensed-assets.md).

## Why

Each film started from nothing. A scene module redrew its own text, boxes and fitting logic, so nothing a film learned about type, layout or transitions reached the next one. Colours and type sizes were constants in scene code, so films in a series could drift apart without any check noticing. Adding a film meant editing a list in shared code, and that code imported one film's validator.

[ADR 0004](0004-choose-how-to-review-a-film.md) keeps an experiment isolated until a real brief shows the need for a shared feature. A series of four Instagram reels in one look is that brief.

A general layer-and-keyframe schema in JSON was considered. Components in code with a small set of settings cover the need at far lower cost, and the timeline stays data that never executes code.

## Consequences

This extends the split in [ADR 0005](0005-render-new-films-with-three-js.md). The film folder still owns its scene modules. It now also owns the film manifest, its own validation rules and the brand kit. The shared harness still owns timing, motion functions, capture, encoding and verification. It now also owns the kit, and it learns about a film only from that film's folder. Drawing stays on three.js.

A new film needs no change to shared code. A film in an established look is a brief, a brand kit, timelines and assets, with no new scene code. A distinctive shot still belongs in the film's own scene module.

A brand kit change restyles every film in its folder on the next render. A timing-only revision still changes only the timeline, as in [ADR 0003](0003-verify-a-timing-only-revision.md).

Existing timelines are not edited. Esmer Market keeps its own scenes and is not rebuilt on the kit.
