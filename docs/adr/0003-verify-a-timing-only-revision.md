# Prove revisions with one timing change

**Status** — Accepted for the first example

## Decision

Render *From Brief to Video* directly from text and shapes. Show the first cut to the creator and pause for feedback. For the planned revision, transfer one second from Animate to Export. Keep the titles, motion choices, renderer, and total duration fixed. Save each timeline and MP4 separately.

## Why

A playable first cut shows that encoding works. A second cut with a predictable change tests whether the creator can direct an edit through the timeline alone. With one timing change, a reviewer can check the result at a specific point in playback.

## What to look for

At 6.5 seconds the first cut should still be in Animate and the revision should be in Export. Export begins at 7 seconds in the first cut and 6 seconds in the revision. Both cuts end at 10 seconds. Watch the whole sequence as well, since stream metadata cannot establish readability or the quality of the transitions.

The [acceptance test](../harness-design.md#first-acceptance-test) defines the complete timing and file checks. Defer audio and real assets until the revision works. Use a second brief to decide which capabilities the timeline needs next.
