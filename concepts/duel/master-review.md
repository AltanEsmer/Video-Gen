# Colosseum 4K master

The master uses the approved Direction A shot and the audited scene with the corrected sandal insoles. The project, timeline, stereo WAV and cue sheet live together under `renders/duel/master/` in the main checkout. The [scene audit](scene-audit.md) records the source checksums and correction evidence.

## Offline render

Run from the repository root on the Mac that has Blender 5.3.1, the Swift command-line tools, FFmpeg, ffprobe and Python 3. Use a fresh output name to preserve any existing cut.

```sh
concepts/duel/render renders/duel/master/timeline.json master renders/duel/master/Colosseum-4K.mp4
concepts/duel/verify-master renders/duel/master/Colosseum-4K.mp4
```

The render command loads the saved Blender project, draws through Cycles Metal and encodes the numbered images and local WAV. It converts the full-range sRGB PNGs to limited-range BT.709 and writes the corresponding MP4 tags. The encode uses H.264 CRF 15 with 8-bit 4:2:0 and 256 kb/s AAC stereo at 48 kHz. Fast start places the file index before the media. Blender, the harness and the verifier work offline.

To regenerate the stage from its source, use `concepts/duel/render-animatic NEW_DIRECTORY --production --finish`. That command builds the scene and mix and saves the eight-second preview and native inspection frames. Repeat the scene audit on a rebuilt stage before using it as master input. The original audited artifacts remain available for reproducing the current cut.

## Verification

The standalone verifier requires one progressive, square-pixel, 3840 × 2160 BT.709 video stream and one stereo AAC audio stream. It checks all 192 picture presentation timestamps at exact 1/24-second intervals from zero. Both tracks must present 8.000 seconds. It fully decodes the MP4, measures integrated loudness and true peak below −1 dBTP, checks for silence lasting at least 100 ms below −55 dB, and verifies the 16 decoded contact cues against `guide.json`. Use `--cues DIRECTORY` if the cue sheet sits outside the movie folder.

A command regression uses the finished 768 × 432 preview to confirm that the master verifier rejects it.

```sh
tests/duel-master.sh renders/duel/finish/performance.mp4
```

The independent Blender audit and native samples establish the corrected geometry and saved settings. The native samples still read as procedural in the crowd, anatomy and some material surfaces. Final playback and physical headphone and speaker checks require separate observations from the file measurements.

## Audio credits

The audience bed uses [Crowd Cheering - Ambience.wav by GregorQuendel](https://freesound.org/people/GregorQuendel/sounds/481774/) under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). The recording was trimmed, filtered and mixed with other local sounds. Keep this credit with any distribution of the video. The [audio provenance and licenses](audio/README.md#recording-credits-and-rights) list every source and the [production mix notes](audio/README.md#production-mix) list the additional armor and body recordings.
