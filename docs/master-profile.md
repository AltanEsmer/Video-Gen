# Preview and master profiles

Use the preview for iteration and the master for delivery. Both profiles use the
same composition, 30 fps timeline and 48 kHz stereo mix. Both write progressive,
square-pixel, SDR BT.709 H.264 with AAC in MP4. The size of the picture depends
on the [format](harness-design.md#formats) of the cut.

| Format | Preview | Master |
| --- | --- | --- |
| 9:16 | 720 × 1280 | 1080 × 1920 |
| 4:5 | 720 × 900 | 1080 × 1350 |
| 1:1 | 720 × 720 | 1080 × 1080 |
| 16:9 | 1280 × 720 | 1920 × 1080 |

A film renders in the first format its manifest declares, and a film that
declares none renders at 9:16. Add `--format` to `render-film` and to
`verify-film` for another format the film supports. In every format the master
draws the preview's frame one and a half times larger.

```sh
mkdir -p renders
./render-film films/esmer-market/end-card.json master renders/end-card-master.mp4
./verify-film films/esmer-market/end-card.json master renders/end-card-master.mp4
./render-film films/esmer-market/end-card.json master renders/end-card-finish.png --still 0.075
```

The renderer writes to a staging directory beside the requested destination.
It checks the stream formats and lengths, the picture size for the format and
profile, the display orientation and each picture frame's presentation
timestamp. It fully decodes both streams before
publishing the verified file. The standalone command repeats the same checks
against the timeline and profile. Add `--beat N` to verify a cut exported with
the same beat selection. It reports cue frames from the start of that cut.
The MP4 movie timescale is 48 kHz, so a one-frame cut has exactly 1,600 audio
samples in its presentation interval.

## Templates stay out of the master

The master profile is for delivery, so it rejects a
[template](component-reference.md#images-and-templates) before drawing. A
beat's on-screen text or component copy that is still wrapped in one pair of
square brackets fails the command, and so does a component's image slot with
no asset. The error names the beat. `verify-film` applies the same rule at
the master profile. The preview profile renders the same timeline so that a
template can be reviewed, with each empty slot drawn as a dashed outline.

## Finishing in scene modules

Master capture averages three samples in a centred half-frame exposure.
Preview takes one sample. Shutter samples stay within the output frame's
beat, which keeps cuts on the same frames in both profiles. The samples of a
frame inside a kit transition stay inside it, and those of the frame after
it show the incoming beat alone. Scene code uses
fractional `time` and `beatTime` to sample continuous motion and the integer
`frame` to place discrete switches on their intended frame.

Scene code can use `enableSoftShadows` with Three.js lights and
`createFinishing` for depth of field, bloom and frame-seeded grain. Pass a
separate scene as the overlay for elements that need to stay sharp and retain
their colours, such as a logo or caption. The Esmer Market end-card sample
renders the logo and informational text in that overlay. At 0.075 seconds,
look for the softer arch behind the sign, the cast shadow, subtle bloom
around the digits and fine grain in the green background. The sign moves
during this exposure. The footer and logo stay still.

## 15-second benchmark

Both versions of the end-card fixture were extended to 15 seconds and 450
frames on an Apple M4 Pro. The elapsed times include verification by the
render command at the listed revision.

| Fixture revision | Preview | Master |
| --- | ---: | ---: |
| Initial finishing sample (`1cba7cf`) | 11.39 s | 140.13 s |
| Revised lighting (`57e27f4`) | 12.16 s | 146.11 s |

The budgets are 120 seconds for preview and 1,200 seconds for master. Each
production cut needs its own timed render.

To repeat, save a new one-beat copy of the end-card timeline beside its local
assets with the duration set to 15 seconds. Run the same render command under
`/usr/bin/time -p` for each profile, with a fresh destination each time.

## 30-second preview

The [long motion study](../films/motion-study/README.md#thirty-second-fixture)
runs 30 seconds and 900 frames. On an Apple M4 Pro on 21 December 2026 at
revision `e1c433f`, three preview renders took 11.97, 11.62 and 12.50 seconds,
including verification by the render command. Other renders were running on
the machine at the time. That is about a tenth of the 120-second preview
budget. The fixture is flat geometry with no finishing effects, so a
production film of this length still needs its own timed render. Its master
was not timed.

```sh
mkdir -p renders/motion-study
/usr/bin/time -p ./render-film films/motion-study/thirty-seconds.json preview renders/motion-study/thirty-seconds.mp4
```

Run `./tests/film-formats.sh` for the picture size of every format at both
profiles. Run `./tests/master-film.sh` for format, standalone verification and failed
staged publication coverage and `./tests/verify-display.sh` for remux and cadence checks.
`./tests/render-film.sh` covers offline preview
and repeatability.
