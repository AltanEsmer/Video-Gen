# Colosseum 4K master

The master uses the approved Direction A shot and the audited scene with the corrected sandal insoles. Open `renders/duel/delivery/performance.blend` with `guide.wav` beside it. The [scene audit](scene-audit.md) records the original checksums, alternate views and correction evidence. The delivery keeps that geometry and timing with the revised sound described below. The earlier mix is preserved in `renders/duel/master/`.

## Offline render

Run from the repository root with the prepared files in place. The production Mac used macOS 27.0, Blender 5.3.1, Swift 6.4, FFmpeg and ffprobe 8.1 and Python 3.14.7. Use a fresh output name to preserve any existing cut. The first command includes verification. The second runs the same checks independently.

```sh
concepts/duel/render renders/duel/delivery/timeline.json master renders/duel/delivery/rebuilt.mp4
concepts/duel/verify-master renders/duel/delivery/rebuilt.mp4
```

The render command loads the saved Blender project, draws through Cycles Metal and encodes the numbered images and local WAV. It converts the full-range sRGB PNGs to limited-range BT.709 and writes the corresponding MP4 tags. The encode uses H.264 CRF 15 with 8-bit 4:2:0 and 256 kb/s AAC stereo at 48 kHz. Fast start places the file index before the media. Blender, the harness and the verifier work offline.

To regenerate the stage from its source, use `concepts/duel/render-animatic NEW_DIRECTORY --production --finish`. That command builds the scene and mix and saves the eight-second preview and native inspection frames. Repeat the scene audit on a rebuilt stage before using it as master input. The original audited artifacts remain available for reproducing the current cut.

## Verification

The standalone verifier requires one progressive, square-pixel, 3840 × 2160 BT.709 video stream and one stereo AAC audio stream. It checks all 192 picture presentation timestamps at exact 1/24-second intervals from zero. Both tracks must present 8.000 seconds. It fully decodes the MP4, measures integrated loudness and true peak below −1 dBTP, checks for silence lasting at least 100 ms below −55 dB, and verifies the 16 decoded contact cues against `guide.json`. Use `--cues DIRECTORY` if the cue sheet sits outside the movie folder.

A command regression uses the finished 768 × 432 preview to confirm that the master verifier rejects it.

```sh
tests/duel-master.sh renders/duel/finish/performance.mp4
```

The independent Blender audit and native samples establish the corrected geometry and saved settings. The project uses five Cycles samples with denoising. Contact poses and reactions are animated, with keyed cloth and volumetric dust. The overlap checks cover selected contact ranges. They cannot establish that every moving surface has physically accurate dynamics.

## Standards

The Swift validator now rejects beats shorter than one frame. A prepared scene must match the saved markers, guide strip, cue sheet and timeline before Blender draws. Production exports must pass the complete verifier while staged, and Python optimization cannot bypass the tests. The unused hook was removed. The scene builder owns timing edits and the prepared renderer checks the saved result.

Review found three violations and two maintainability concerns. The most serious was the possibility of publishing an invalid master. The fixes are in `a86a7cc` with staged test coverage corrected in `2cad094`.

## Spec

An edited timeline could export unchanged motion, a recording could be placed on time while its audible transient arrived late, and publication could precede full verification. The regression checks now exercise stale scene inputs, audible onset timing and output staging. The original frame 84 footstep was about 190 ms late.

Review found three implementation defects, all addressed. The largest timing error was audible across several frames. Artistic realism and physical playback review remain separate acceptance questions.

## Integration record

The integration branch is `codex/duel-23`. Its milestones include the Director decision (`205bcb2`), arena (`3382f0d`), characters (`d1ed009`, `0de409c`), motion (`ef03bd6`), audio (`cf6160e`), finishing (`08f94c5`), independent audit (`847d352`) and master command (`0eb917c`). The sound revision is in `c7276e9` and the prepared-scene checks are in `4aef826`.

## Audio credits

The audience bed uses [Crowd Cheering - Ambience.wav by GregorQuendel](https://freesound.org/people/GregorQuendel/sounds/481774/) under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). The recording was trimmed, filtered and mixed with other local sounds. Keep this credit with any distribution of the video. The [audio provenance and licenses](audio/README.md#recording-credits-and-rights) list every source and the [production mix notes](audio/README.md#production-mix) list the additional armor and body recordings.

## Delivery sound revision

The first production verification correlated each decoded contact against its
source event. That established placement but allowed quiet lead-in before
the actual transient. The updated verifier independently checks a strong
transient in the decoded cue residual. It measures 5 ms RMS windows and
requires an onset within the intended 41.667 ms picture frame. The threshold
is 60% of the strongest local RMS, with minimum signal and pre-cue noise
checks. For impacts with layered body sound, both source layers contribute.
Correlation and timing checks still run with Python optimization enabled.

Revised source trims reduce lead-in on the sand cues, including Iron's frame
84 step at source time 7.09 seconds. Several very quiet layers were raised
without changing overall headroom. The pan positions, scene, timeline and
approved frames did not change. The original renders and sound inputs are
preserved. The main checkout's `renders/duel/delivery/` directory holds a
byte-identical copy of the audited scene and timeline, the revised cue sheet
and WAV, and the remuxed `cue-audition.mp4`.

| Revised delivery file | SHA-256 |
| --- | --- |
| `guide.json` | `e461dafe1b4e26ac93133b6e19401c738078308cd493e90bba470da68b402704` |
| `guide.wav` | `f951bc48e47ebdfff7fec6fd9012ca388068f6ca258c167b41e5c8c42aea0111` |

The remuxed 256 kbps stereo AAC audition decoded in full. All 16 cues
correlated with zero sample placement offset at 12 kHz and strong transient
onsets 5–30 ms after their cue frame began. The frame 84 transient arrived
15 ms after its frame began. Both revised WAV and AAC audition measured
−22.7 LUFS and −3.9 dBTP without a detected dropout at −55 dB for at least
100 ms. The signal measurements do not certify physical listening quality.

## Delivered cut

On 12 December 2026 the local master command completed in 3,833.1 seconds on a 16-core M4 Pro GPU. Blender saved the last frame at 1 h 3 min 30.5 s. The command at the time of the run used the master renderer from the ticket branch at `d7dad3e` with these arguments from the main checkout.

```sh
concepts/duel/render renders/duel/master/timeline.json master renders/duel/master/Colosseum-4K.mp4
```

The audio revision finished during rendering. FFmpeg copied the encoded picture and encoded the revised WAV as 256 kb/s AAC. The encoded picture stream had the same SHA-256 before and after the remux. The staged file passed the integration branch verifier before publication. The delivered file passed it again. The offline render command above uses the revised mix directly.

| Local result under `renders/duel/delivery/` | Contents |
| --- | --- |
| `Colosseum-4K.mp4` | Verified movie, SHA-256 `248bf01a27aedf2b74fa73a665d15b52d39d85d5c6689de501cfeab2802574b9` |
| `verification.txt` | Decoded cue and stream results with the absolute output path |
| `Colosseum-Blender.zip` | Scene, WAV, both JSON files, mixer, nine recordings, credits and opening instructions. Extracted and tested by rebuilding the WAV byte for byte. Windows performance remains untested. |

### Automated checks

Both streams start at zero and present exactly 8.000 seconds. The progressive 3840 × 2160 BT.709 video has 192 distinct decoded frames, square pixels and exact 24 fps cadence. FFmpeg reported no scene changes at threshold 8. The 48 kHz stereo AAC measured −22.7 LUFS and −3.9 dBTP with no detected dropout. All 16 direct transients fell within their intended frames. The frame 76, 116 and 160 transients arrived 25, 15 and 30 ms into their respective frames.

Passed the shared render, validation and first-cut checks, the duel fixture, audio, animatic, characters, directions, feasibility, finishing, prepared-input rejection, final mix, master rejection and staged publication tests. The standalone Blender sandal, scene and finishing checks passed on the delivery project. Shell and Python syntax checks and Git whitespace checks passed.

### Picture and sound review

I reviewed all 192 decoded frames in order on four contact sheets, inspected native detail at both impacts and the knee landing, and auditioned the full decoded soundtrack as a mono fold-down. The approach, block, reversal and kneeling finish read in one continuous view. The clash rings out above the crowd, the second contact sounds lower and the closing cheer competes with the breath.

The characters still look stylized. Rounded joints, simplified hands and faces, repeated spectators and stiff clothing fall short of live-action realism. The dust is faint. Final human review at normal speed with synchronized picture and sound, fine flicker assessment and listening on physical headphones and speakers remain open. Stereo perspective uses panning and shared reflections. The Director approval covered the direction and animatic timing only.
