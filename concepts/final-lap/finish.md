# Hamilton Straight finish

The final five seconds resolve the race in a three-quarter view from the
grandstand, then follow the three cars toward Abbey. The timing bridge, start
grid, painted stripe and moving marshal flag are original geometric details.
The Wing and the main grandstand sit on opposite sides of the straight. The
setting uses approximate geometry based on the [Silverstone references](treatments.md).

```sh
mkdir -p renders/final-lap
./concepts/final-lap/render concepts/final-lap/animatic.json finish renders/final-lap/finish-sdr.mp4
./tests/final-lap-shots.sh finish
```

- **26.4 s, frame 1584.** Orange reaches the stripe ahead of red and white.
  Decoded frames immediately before and after the crossing show the orange nose
  moving past the painted line. The first near-stand claps begin in this frame.
- **27.0 s, frame 1620.** The aerial continues toward Abbey as it rises and
  moves left. Orange remains ahead of red and white as all three pull away.
- **28.24 s to the end.** The engines recede under the last bass note. The note
  decays and the remaining mix fades inside the final frame boundary.

The offline check decodes the rendered MP4, verifies 300 frames at 60 fps and
compares frame-length audio windows before and at the crossing. It also checks
the low-frequency decay. The inspected 720p SDR beat measured −15.2 LUFS
integrated and −3.4 dBTP. The crowd, engines and bass are synthesized from
original code and use no recorded broadcast audio. Final review in context
should assess track likeness, crowd and engine realism, and spatial sound.
