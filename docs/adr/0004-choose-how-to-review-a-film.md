# Choose how to review a film

**Status** — Accepted for creative work. Director is the starting mode for the Video-Gen launch.

## Decision

The creator chooses how involved to be in each project. Record that choice in the brief. The modes describe collaboration in Codex. They share the same local rendering workflow.

| Mode | What Astra prepares | When the creator reviews |
| --- | --- | --- |
| Autonomous | A complete cut from the brief | At the first cut, unless the brief sets earlier checkpoints |
| Director | Alternative concepts, representative style frames and a timed storyboard for the recommended direction | Approve a direction and the timing before full production, then review the cut |
| Studio | One scene at a time, with its purpose, timing and preview | Review each scene before moving to the next, then review the assembled cut |

Record the selected direction and requested changes alongside the brief. When the creator changes modes, carry forward accepted work. No mode gives permission to publish externally.

## Why

Rendering a long film before checking its premise can waste work across many scenes. Director mode makes the creative choice inexpensive. Studio gives the creator closer control. Autonomous suits a brief with an established look.

## Implementation boundary

Keep editable timing separate from drawing as in [ADR 0001](0001-save-timelines-separately-from-rendering.md). Prefer reusable motion and composition where they fit. Allow custom scene code for a distinctive shot. Keep experiments isolated until a real brief demonstrates the need for a shared feature. JSON describes data and never executes arbitrary code.

Continue using [local rendering](0002-render-locally-on-macos.md) within the existing allowance. No replacement renderer or new dependency has been selected. The modes do not add command-line flags.
