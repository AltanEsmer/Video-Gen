# Stowe corner motion study

The five-second study isolates the 10–15 second beat from the animatic. It uses
the existing timeline, picture and sound sources. Camera and audio keep their
original beat index so slow motion and the pass still line up.

## Render locally

```sh
mkdir -p renders/final-lap
./concepts/final-lap/render concepts/final-lap/animatic.json corner renders/final-lap/corner-sdr.mp4
./tests/final-lap-corner.sh
```

The command creates a new 1280 × 720 SDR MP4 at 60 fps with 48 kHz stereo AAC.
It prints the verified file’s absolute path. Use a fresh destination for each
revision.

## What to review

- Near 0.6 seconds, red remains ahead of white and orange. Compare the cars’
  colour and position before the overtake.
- Near 2.5 seconds, review the tyres and body settling at the apex. Step through
  the turn to see how quickly the side-by-side cars change position.
- Near 4 seconds, orange has cleared white, with red still ahead. Look for a
  consistent direction from entry to exit and use headphones to check the
  right-to-left engine sweep. The temporary mix models two engines at different
  distances and crossing times, with Doppler, tyre scrub and moving air.

I inspected six decoded frames including the consecutive frames at the apex.
The 300 decoded frames were all distinct from their immediate neighbours.
The right channel was louder on approach and the left channel was louder
after exit in the decoded mix. The picture check is a visual review of
the pass and the sound check measures channel direction.

This is an illustrative 3D study with procedural car geometry, approximate
Silverstone surroundings and synthesized sound. It shows the race order,
slower action at the apex and the direction of the pass. Photoreal tyre and
suspension behaviour, natural motion blur, restrained sparks, engine
authenticity and convincing trackside detail still need creative review.
Geometry, painting and sound are original to the study. For the visual
reference and concept-image provenance, see the [visual treatments](treatments.md).

See the [HDR comparison](hdr.md) for a native 4K HDR render of the same beat.

## Production pass

The same command renders the complete Stowe beat. Orange approaches alongside
white and clears it on exit with red still ahead. The lower broadcast camera
keeps both passing cars in frame. A short hold at peak load gives way to full
speed out of the corner.

Track-space asphalt detail includes aggregate, deposited rubber along the racing
line and loose rubber marbles near the edges. Warm sunlight casts separate body
and wheel shadows, with tighter contact shading immediately under the tyres.
The body pitches forward with braking, rolls toward the outside tyres and
recovers under acceleration. The front tyres steer into the right-hand corner.
A brief floor scrape sends small sparks along the road behind the car.

Ten decoded views across the beat show the approach, overlap and clearance.
The render check verifies 300 frames at 60 fps, 31 distinct consecutive decoded
frames through the apex and the direction of the stereo sweep. The inspected
720p SDR pass measured −12.8 LUFS integrated and −3.2 dBTP. Both engines have
separate throttle, shift, distance and tyre scrub cues. Audio uses synthesis,
and the assets and suspension are procedural. The realism of the assembled cut
and audio still need creative assessment against the approved direction.
