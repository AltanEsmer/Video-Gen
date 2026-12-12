# Stowe corner HDR comparison

The HDR and SDR samples cover the same five seconds of the first overtake,
with the same timeline, camera movement, shutter sampling and spatial audio.
Compare the two around the apex at 2.5 seconds, when both cars are visible.
Use the same Metal-capable Mac as for the SDR study and an FFmpeg build
with libx265 enabled.

```sh
mkdir -p renders/final-lap
./concepts/final-lap/render concepts/final-lap/animatic.json corner renders/final-lap/corner-sdr.mp4
./concepts/final-lap/render concepts/final-lap/animatic.json corner-hdr renders/final-lap/corner-hdr.mp4
./tests/final-lap-hdr.sh
```

The HDR profile renders geometry at 3840 × 2160. It averages motion samples
in linear light before converting the Rec.709 scene primaries to BT.2020. Exposure
maps diffuse white to 203 cd/m² and rolls brighter RGB values toward a
1,000 cd/m² mastering target before applying PQ. The two profiles share the
linear scene but use separate tone curves for their outputs. The HDR grade
follows the reference-white convention in [ITU-R BT.2408](https://www.itu.int/dms_pub/itu-r/opb/rep/R-REP-BT.2408-8-2024-PDF-E.pdf)
and uses the PQ transfer in [ITU-R BT.2100](https://www.itu.int/dms_pubrec/itu-r/rec/bt/R-REC-BT.2100-3-202502-I%21%21PDF-E.pdf).

FFmpeg encodes the HDR sample as HEVC Main 10, 10-bit 4:2:0, BT.2020,
PQ and non-constant luminance. The mastering metadata describes a
BT.2020/D65 target with a range of 0.005–1,000 cd/m². Both clips have 300
progressive frames at 60 fps and 48 kHz stereo AAC.

## Director review

Play the HDR file on an HDR playback path and compare it with the SDR file.
Look for separation between warm paint glints and the sky at the apex, and
for visible carbon and detail under the floor. The Mac used for testing
reports a built-in Liquid Retina XDR display. HDR display comparison and
calibration remain unverified. The current clip has illustrative race
geometry and temporary sound, as described in the [corner study](corner.md).

## Local verification

The 5-second HDR render and its format checks took 28.56 seconds on an M4
Pro with the network disabled. The output was 16.8 MB and fully decoded
without errors. A 30-second render at the same rate would take roughly
three minutes. Scene complexity, playback verification and encoder load
can change that estimate.

At 2.5 seconds the decoded 10-bit signal had a peak luma code of 668.
Neutral 203 cd/m² white is code 573 in narrow-range PQ. This confirms
highlight headroom in the encoded picture. The playback display still
determines how it appears. The decoded stereo mix measured −12.0 LUFS
integrated and −2.9 dB true peak.
