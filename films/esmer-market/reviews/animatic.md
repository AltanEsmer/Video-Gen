# Lantern animatic · Director timing review

The creator chose A · Lantern at the [style-frame review](style-frames.md). **Timing approved on 15 December 2026.** The creator replied “approve” to the 13-second `lantern-v1b.mp4` animatic. Carry its three beat lengths, camera timing, sound cue positions and closing hold into production. Preserve this timeline and review copy.

## What to watch for

Watch once on a phone with sound off. Can you read the hours before the camera moves down? Can you pick out the bread, hellim and tomatoes without pausing? Does the last card stay still long enough to read “Çemberden önce, Esmer Market.” and check the hours again?

Play it again with sound. Listen for the lamp switching on, the two notes over the groceries and the bell as the logo arrives. Say which moment should move earlier or later, or approve the timing.

## Review copy

The 13-second [timeline](../animatic-v1.json) gives the sign 3.5 seconds, the aisle 4.5 seconds and the close 5 seconds. The camera settles at frame 287, leaving 103 still frames (3.43 seconds). The [guide score and accents](../guide/compose.mjs) are original local recordings.

The local review copy is `renders/esmer/49/lantern-v1b.mp4`. Its render took 23.272 seconds including verification. The earlier `lantern-v1.mp4` exposed a shelf post over the location and a velocity change at the beat boundary. The second render uses the same timeline with continuous camera easing and a clear foreground for the logo and location. The decoded contact sheet and phone-size close were inspected.

After the [local setup](../../../README.md#render-the-esmer-market-end-card), regenerate the preview from the repository root with a fresh destination.

```sh
mkdir -p renders/esmer/49 && ./render-film films/esmer-market/animatic-v1.json preview renders/esmer/49/lantern-replay.mp4
```

## Verification

The full video decoded at 720 × 1280, 30 fps, 390 frames, with 48 kHz stereo AAC. The verifier measured −21.2 LUFS integrated and −5.3 dBTP. The switch, counter, produce and plaque sounds matched frames 15, 135, 180 and 255. Automated checks cover the sign lighting, camera continuity, clear location text, closing hold and invalid timeline edits. The finished picture and mix will have a separate review.
