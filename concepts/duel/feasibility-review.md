# Gladiator duel feasibility review

## Render evidence

The local benchmark saved the editable Blender project, native 4K frame 28, a silent motion sample covering frames 24–35, and a render log. The sample contains 12 decoded frames at 768 × 432 and 24 fps. Its duration is 0.500 seconds, and all 12 decoded frames are distinct. FFmpeg decoded the entire clip successfully.

| Check | Result |
| --- | --- |
| Configuration | Blender 5.3.1, Cycles Metal, Apple M4 Pro with 16 GPU cores and 24 GiB unified memory |
| Native frame | 3840 × 2160, 16 samples with denoising, 14.324 seconds including render initialization and image output |
| Motion sample | 12 frames, 4 samples with denoising, 5.337 seconds including image output |
| Blender wall time | 20.84 seconds |
| Maximum resident set size | 6.15 GiB |
| Peak memory footprint | 12.84 GiB, reported by macOS process accounting |
| Rough 192-frame estimate | About 46 minutes at the measured 4K still time per frame |

Metal kernels had already warmed in an earlier run. The estimate uses one frame and represents the current geometry, lighting, and sample count. It excludes the separate cost of a cold kernel compile, denser character assets, moving crowd, cloth, dust, and final verification. The system memory metrics describe the Blender process. They do not measure separate GPU allocation or establish the memory required for the final film.

## Image and motion review

The native image shows the bronze and iron costumes clearly under the same warm light. Surface grain, metal highlights, sand detail and contact shadows hold up in a native-pixel crop. Both performers remain distinguishable across the 12-frame approach sample. The sampled poses, lighting and camera motion progress continuously in the sequence. These frames cover the approach. The contacts and the kneeling finish require separate review in the animatic.

The artwork still reads as stylized. The characters use segmented procedural bodies. Rounded hands and limbs lack the deformation needed for convincing anatomy, helmets largely obscure faces, and procedural skin grain does not reproduce skin and sweat at native resolution. Costume pieces remain rigid. In the sample, stepping feet and shadow transitions are visible. A convincing transfer of weight and planted contact throughout the complete performance remain open. The crowd uses static, visibly simplified figures and the close camera crops the upper arcades. Dust and volumetric light remain open.

The render establishes that this machine can produce the requested frame size with the current study. The polished historical-film look remains unproven with these assets. It will require more detailed deforming characters, more convincing costume and crowd motion, an approved composition, and another benchmark after those changes.

## Assets and reproduction

The arena geometry, crowd stand-ins, banners, procedural surface materials and character geometry and animation were authored for this study using local Blender Python and the Blender MCP. The files are generated from the saved source without external models, image textures, sound files, or network calls. Recreate the deliverables with the feasibility command in the study README. The guide mix and recording availability are covered by the separate audio study.
