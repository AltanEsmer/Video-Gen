# Arena audio study

Run the guide mix locally from the repository root with Python 3 and FFmpeg.
Create the destination directory first and choose an unused output name.

```sh
python3 concepts/duel/audio/mix.py concepts/duel/audio/guide.json renders/duel/arena-audio-study.wav
```

The mix is 8.000 seconds, 48 kHz stereo PCM. Each cue starts from a one-based
picture frame at 24 fps. A picture frame contains 2,000 audio samples. Frame
1 begins at time zero. Each event defines its recording, trim, gain, frame and
optional pan or low-pass frequency. Use a copy of the JSON to preserve prior
decisions. Use `--cue clash=81` to audition a cue revision with no JSON edit.

The original guide places the clash on frame 76, the second impact on 116
and the knee landing on 160. The crowd bed runs for eight seconds. A separate
cheer rises after contact while a close breath remains audible. Foreground
perspective changes through event panning and a shared set of decaying early
reflections. The bed stays stereo.

## Recording credits and rights

The repository includes Freesound’s compressed preview versions of the listed
recordings so the audition rebuilds offline. The mixer trims, filters, pans,
applies gain and, for foreground sounds, adds early reflections. Credit the
crowd bed in any distributed cut using its recording.

| Local recording | Source and author | License |
| --- | --- | --- |
| crowd.mp3 | [Crowd Cheering - Ambience.wav by GregorQuendel](https://freesound.org/people/GregorQuendel/sounds/481774/) | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| cheer.mp3 | [Crowd Cheering by SoundBiterSFX / VoiceBosch](https://freesound.org/people/SoundBiterSFX/sounds/730908/) | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| sand.mp3 | [Footsteps in Sand by kessir](https://freesound.org/people/kessir/sounds/264124/) | CC0 1.0 |
| clash.mp3 | [Metal Hit Clang by dslrguide](https://freesound.org/people/dslrguide/sounds/321481/) | CC0 1.0 |
| bash.mp3 | [Metal Hit by NachtmahrTV](https://freesound.org/people/NachtmahrTV/sounds/556708/) | CC0 1.0 |
| breath.mp3 | [heavy breathing.wav by simone_ds](https://freesound.org/people/simone_ds/sounds/366077/) | CC0 1.0 |
| cloth.mp3 | [Clothes Rustling Movement 13_22 by Joao_Janz](https://freesound.org/people/Joao_Janz/sounds/493505/) | CC0 1.0 |

## Verification and gaps

Run `./tests/duel-audio.sh` to verify decoded sample count, channel layout,
headroom, continuous signal, a changed cue and an invalid cue at the command
boundary. FFmpeg measured −21.9 LUFS integrated and −7.5 dBTP for the guide.
The audition uses time and level cues in stereo. An HRTF binaural mix and
physical headphone and speaker listening checks remain pending. The guide
uses a struck metal plate for the second impact and a lower-passed sand
step for the knee. Final production needs picture-specific armor movement
and knee foley, plus picture-locked sync and spatial listening checks.

## Production mix

Render the adjustable production cue sheet against the approved performance.

```sh
mkdir -p renders/duel/sound
python3 concepts/duel/audio/mix.py concepts/duel/audio/final.json renders/duel/sound/mix.wav
./tests/duel-final-audio.sh renders/duel/performance/performance.mp4
```

The source trims, cue frames, gain and pan can be adjusted per event. The
optional `pan_end` gradually moves a mono source to a second position in the
stereo field. The closing breath moves slightly right as the camera settles
on Iron. Foreground recordings share the same reflection delays. The bed stays
stereo and the cheer rises after the knee lands. The closing breath is tested
as an independently adjustable source. Spatial delivery uses stereo panning
and arena perspective. It has no HRTF processing.

The final sheet includes 13 footsteps. Frame 126 has separate left and right
performer cues. Iron lands on frames 14, 33, 84, 108, 118, 126 and 142.
Bronze lands on frames 24, 44, 66, 126, 136 and 148. The clash, shield contact
and knee land on 76, 116 and 160. The lower-frequency body layers at the shield
and knee contacts use the following additional licensed recordings. The
source files are compressed previews and are available locally.

| Local recording | Source and author | License |
| --- | --- | --- |
| body.mp3 | [bodyfall on carpet.wav by kooust](https://freesound.org/people/kooust/sounds/455536/) | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| armor.mp3 | [chainmail on metal by itinerantmonk108](https://freesound.org/people/itinerantmonk108/sounds/740037/) | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |

The audition remuxes the original performance picture unchanged with the
final mix. The source WAV starts at zero and lasts 8.000 seconds, with 384,000
PCM samples per channel at 48 kHz. FFmpeg measured −22.7 LUFS integrated and
−3.9 dBTP on the WAV, and −22.8 LUFS and −3.9 dBTP on the AAC audition.
Neither track showed a dropout at −55 dB for at least 100 ms. All 16 contact
cues correlated at the expected frame with zero measured residual at the
12 kHz verification rate. The digital checks do not substitute for assessing
naturalism, breath intelligibility and perspective on physical headphones
and speakers. Those listening checks remain pending.
