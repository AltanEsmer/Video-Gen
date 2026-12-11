# The Final Lap

**Director mode · 30 seconds · 16:9 · six beats · 60 fps**

A fictional Silverstone finish for motorsport fans. Follow the papaya car from
third to first using the shape of the track, the racing order and the direction
of the engine sounds. The animatic uses temporary cars and sound for judging
timing, continuity and camera placement. The director approved the hybrid look and timing for production. See the [approval and continuity notes](director-approval.md) and [visual treatments](treatments.md).

| Time | Picture | Temporary sound |
| --- | --- | --- |
| 0–5 s | Close alongside the papaya slick and carbon bodywork. | Engine vibration and tyre friction. |
| 5–10 s | Cockpit view with the white and cobalt rival and red leader ahead. | Rising RPM, shifts and wind. |
| 10–15 s | The papaya car passes the white rival at corner exit to take second. Slow briefly around peak load. | Separate passes, Doppler, tyre scrub and moving air. |
| 15–20 s | Eyes behind the visor, then a paddle shift and steering correction. | Muffled engine, breathing, paddle click and radio interference. |
| 20–25 s | The papaya car clears the red leader. | Engines change places in the mix and the grandstand grows louder. |
| 25–30 s | Cross the stripe first, then pull away into the aerial. | Crowd rise at the stripe, receding engine and bass decay. |

## Render an SDR animatic

Use a Metal-capable Mac with Swift, FFmpeg and ffprobe. The command renders
offline from the checked-in timeline and local Swift and Metal sources.
Choose `preview` for 1280 × 720 or `draft` for a faster 640 × 360 render. Both
encode H.264 video at 60 fps and 48 kHz stereo AAC. The destination directory
must already exist and the filename must be fresh. The command prints the
absolute path after decoding and verifying the MP4.

```sh
mkdir -p renders/final-lap
./concepts/final-lap/render concepts/final-lap/animatic.json preview renders/final-lap/animatic-sdr.mp4
```

The six five-second beats stay in order. The corner's `slow` factor controls
the slowdown around the apex. In the driver beat, `cut` controls the switch
from the visor to the wheel and schedules the paddle click at the same time.
The finish beat sets the aerial cut and the crowd cue separately. Edit a copy
of the JSON and choose a new destination to keep both cuts.

The sound is synthesized from the timeline. The engine model uses three
firing pulses per crank revolution, with load, shift dips, turbo harmonics and
a muffled mix through the helmet. Trackside passes combine Doppler shifts,
distance attenuation and stereo placement with small interaural delays. Tyre,
wind, radio and crowds are synthesized textures. Listen on headphones for
directional separation. The engine and crowd are timing references pending
comparison with authentic recordings.

Run `./tests/final-lap.sh` to check the offline command and timing revision.

The study builds original open-wheel car meshes and track scenery locally.
The camera tracks one scene in metres. The visor uses the 1536 × 1024
fictional driver eye plate generated with ImageGen for this study. Moving sky
reflections sit over the eye plate, and the wheel and gloves are local 3D geometry.
Keep the local JPEG assets beside the shader.
The 720p preview samples motion across each shutter interval in linear light.
Draft renders sample once per frame. The scenery, silhouettes, tyre loading,
face and steering poses are approximations for review.

See the [corner motion study](corner.md) to render the first pass on its own.
