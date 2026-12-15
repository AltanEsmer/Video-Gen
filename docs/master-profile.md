# Preview and master profiles

Use the preview for iteration and the master for delivery. Both profiles use the
same composition, 30 fps timeline and 48 kHz stereo mix. Preview is 720 × 1280.
Master is 1080 × 1920. Both write progressive, square-pixel, SDR BT.709 H.264
with AAC in MP4.

```sh
mkdir -p renders
./render-film films/esmer-market/end-card.json master renders/end-card-master.mp4
./verify-film films/esmer-market/end-card.json master renders/end-card-master.mp4
./render-film films/esmer-market/end-card.json master renders/end-card-finish.png --still 0.075
```

The renderer writes to a staging directory beside the requested destination.
It checks both stream formats and lengths, fully decodes both streams, and
counts the decoded picture frames before publishing the verified file. The
standalone command repeats the same checks against the timeline and profile.
For example, it rejects a 720 × 1280 preview when asked to verify a master.
The MP4 movie timescale is 48 kHz, so a one-frame cut has exactly 1,600 audio
samples in its presentation interval.

## Finishing in scene modules

Master capture averages three samples in a centred half-frame exposure.
Preview takes one sample. Shutter samples stay within the output frame's
beat, which keeps cuts on the same frames in both profiles. Scene code uses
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

A fixture extended to 15 seconds and 450 frames rendered and verified on an
Apple M4 Pro in 11.39 seconds for preview and 140.13 seconds for master. Both
runs include full verification. The budgets are 120 seconds for preview and
1,200 seconds for master. These are end-card measurements. Each production
cut needs its own timed render.

To repeat, save a new one-beat copy of the end-card timeline beside its local
assets with the duration set to 15 seconds. Run the same render command under
`/usr/bin/time -p` for each profile, with a fresh destination each time.

Run `./tests/master-film.sh` for format, standalone verification and failed
staged publication coverage. `./tests/render-film.sh` covers offline preview
and repeatability.
