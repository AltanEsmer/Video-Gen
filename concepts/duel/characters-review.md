# Production cast study

```sh
mkdir -p renders/duel
concepts/duel/render-characters renders/duel/characters
```

The command saves an editable cast project in the approved lighting on a neutral sand floor. It produces a native 3840 × 2160 portrait of each performer at frame 28 and a 768 × 432 motion preview of frames 67–78. The short clip plays at 24 fps and keeps the approved pose and scale through the first contact. The standalone scene spans the approved 192-frame clock.

The two performers use original geometry and materials. The bronze performer wears oxblood cloth, a red crest and a long oval face. The iron performer has brown leather, a plain ridge helmet and a broader jaw. Both have individually sculpted eyelids, irises, nose profiles and healed cheek scars beneath perforated face guards with narrow eye openings and padded interiors. The metal has procedural oxidation and surface scratches. The skin shader models subsurface color, fine pores and patchy sweat. Leather straps, sandals, cloth folds and separate hands carry forward the original prop placements.

Each limb uses a continuous weighted surface spanning two bones, driven by the existing performance controls. The skirt alternates leather pieces and flexible cloth panels with editable fold keys. The visible cloth motion uses authored deformation. It needs shot-specific collision and physical settling in the integrated scene.

The save resolves offline with no external modeling libraries or image textures. The scene test opens both the production cast and approved animatic, checks identical head, chest, hand and sandal transforms at eight frames, and verifies that the skin joints follow their performance controls. See the [Director record](director-approval.md) for the approved source.

```sh
tests/duel-characters.sh
/Applications/Blender.app/Contents/MacOS/Blender --background --factory-startup --disable-autoexec \
  --python-exit-code 1 --python tests/duel-character-scene.py -- \
  renders/duel/characters/production-cast.blend renders/duel/animatic/recommended/animatic.blend
```

The procedural anatomy remains visibly simplified at close range. Faces beneath the guards lack performance-driven expressions, and fingers and armor plates can still look rigid. Fine helmet aperture edges and armour-to-limb intersections deserve another check at the final approved camera distance. The Iron inspection camera approaches from the open side so the shield leaves the visor visible. Only the pre-contact stretch and first contact were sampled here. Reversal, kneeling motion, cloth collision, final lighting and overall photorealism remain open for the integrated performance and finishing passes.
