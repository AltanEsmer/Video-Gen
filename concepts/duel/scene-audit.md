# Independent Blender scene audit

Audited the corrected scene in a fresh Blender 5.3.1 session. The files are
together in `renders/duel/master/` in the main checkout.

| File | SHA-256 |
| --- | --- |
| `performance.blend` | `c8ae95d67364c48130a055aded5745fab341899fe89d1f8895a3bdba45f0d09a` |
| `timeline.json` | `2fcec6967cd280416940643f540a153214d011d155d3da7f7869e4c91eec77de` |
| `guide.wav` | `ef4547782eaa9d5537dbb002f00d88f17ec4a1770c948c29e2e29aba03499a12` |

## Change and evidence

The first audit found a visible gap between skin and outsole in the kneeling
pose at frame 166. A contoured leather insole now fills the gap on all four
feet. The outsole geometry stays at the same height. A surface test failed
on the prior project and passed on the rebuilt one. It verified contact
from sole through insole to skin at four samples on each foot. The
`audit-insole-detail.png` crop from the corrected native frame shows the
padded surface and its contact shadow.

## Checks

- The project reopens with one camera, 1–192 frames at 24 fps and 3840 × 2160,
  motion blur enabled and the 76, 116 and 160 cue markers. The eight-second
  sound strip resolves beside the scene. The WAV matches the verified final
  mix at 48 kHz stereo. No linked libraries, external image files or caches
  are needed to reproduce the shot.
- Evaluated the camera and both performers on every frame. Full performer
  bounds stayed within x 0.1421–0.8556 and y 0.0449–0.9750 in normalized
  camera coordinates. Camera travel ranged from 0.0155 to 0.0551 m per frame.
  At least one outsole was planted on each frame using a 5 mm world-height
  threshold. Lowest outsole was −2.9 mm against the sand plane at −2 mm.
- Inspected opposite-side views of the strike and shield contact and a
  low side view of the landing. The surfaces showed no intersection
  between the two performers at frames 73–79 and 112–120 in the evaluated
  overlap check. The Bronze right knee was above the plane at frame 159
  and at −2.56 mm on frame 160. It remained within 1.3 mm of the plane in
  the checked landing and hold frames.
- Sun direction stayed fixed across all evaluations. Inspected sharp contact
  edges, soft shadow transitions, material highlights, cloth, and atmosphere
  in frames 76 and 166 rendered from the shot camera at native size. The
  landing reads through the localized dust without obscuring the performers.
  There were no active knee wisps before or on frame 160, seven visible by
  frame 166. Total visible wisps decayed from 16 at 166 to seven at 188.
- Repeating frames 76, 116, 160 and 166 in reverse order reproduced the
  sampled camera, sun, feet, fabric shape values, dust transforms and
  densities exactly. The scene uses deterministic animation rather than
  an external dynamics cache.

The complete logs and alternate contact views sit beside the scene.
Run the camera, dependency and sandal checks with the local Blender app.

```sh
/Applications/Blender.app/Contents/MacOS/Blender --background \
  renders/duel/master/performance.blend --disable-autoexec --python-exit-code 1 \
  --python tests/duel-sandal-audit.py --python tests/duel-scene-audit.py
```

## Limitations

This is an evaluated scene and selected-frame inspection. The overlap scan
around contact covers cross-performer geometry in the examined ranges.
Anatomical realism and uniform temporal quality still require playback
review. The procedural likeness and crowd remain visibly rendered in the
native samples. The audit does not certify live-action photorealism.
The encoded master, its full decode and final viewing and listening checks
are separate work.
