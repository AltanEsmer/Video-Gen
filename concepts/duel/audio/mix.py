#!/usr/bin/env python3
"""Mix arena recordings against one-based picture cues at 24 fps."""

import argparse
import json
from pathlib import Path
import subprocess
import tempfile

SAMPLE_RATE = 48000
SAMPLES_PER_FRAME = 2000
FRAMES = 192
SAMPLE_COUNT = SAMPLES_PER_FRAME * FRAMES


def event_filter(index, event):
    frame = event['frame']
    start = event['source_start']
    duration = event['duration']
    gain = event['gain']
    chain = f'atrim=start={start}:duration={duration},asetpts=PTS-STARTPTS'
    if 'pan' in event:
        pan = event['pan']
        if 'pan_end' in event:
            end = event['pan_end']
            position = f"({pan}+({end}-{pan})*min(t/{duration},1))"
            chain += (
                ",aformat=channel_layouts=mono,"
                f"aeval=exprs='val(0)*sqrt((1-{position})/2)|val(0)*sqrt((1+{position})/2)':c=stereo"
            )
        else:
            left = ((1 - pan) / 2) ** 0.5
            right = ((1 + pan) / 2) ** 0.5
            chain += f',aformat=channel_layouts=mono,pan=stereo|c0={left:.6f}*c0|c1={right:.6f}*c0'
        chain += ',aecho=1:1:39|83|151:0.11|0.075|0.037'
    else:
        chain += ',aformat=channel_layouts=stereo'
    if 'lowpass' in event:
        chain += f',lowpass=f={event["lowpass"]}'
    fade = event.get('fade_in', 0.002)
    chain += f',volume={gain}dB,afade=t=in:d={fade},afade=t=out:st={duration - 0.04}:d=0.04'
    delay = (frame - 1) * SAMPLES_PER_FRAME
    return f'[{index}:a]{chain},aresample={SAMPLE_RATE},adelay={delay}S:all=1[event{index}]'


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('timeline', type=Path)
    parser.add_argument('output', type=Path)
    parser.add_argument('--cue', action='append', default=[], metavar='NAME=FRAME')
    args = parser.parse_args()
    events = json.loads(args.timeline.read_text())
    named = {event['name']: event for event in events}
    try:
        for override in args.cue:
            name, frame = override.split('=', 1)
            named[name]['frame'] = int(frame)
    except (ValueError, KeyError) as error:
        parser.error(f'invalid cue override {override!r}: {error}')
    if args.output.exists() or args.output.is_symlink():
        parser.error(f'output already exists: {args.output}')
    command = ['ffmpeg', '-nostdin', '-hide_banner', '-v', 'error']
    filters = []
    for index, event in enumerate(events):
        if type(event['frame']) is not int or not 1 <= event['frame'] <= FRAMES:
            parser.error(f'{event["name"]} must be on frame 1 through {FRAMES}')
        recording = Path(__file__).resolve().parent / 'recordings' / event['recording']
        if not recording.is_file():
            parser.error(f'missing audio recording: {recording}')
        command += ['-i', str(recording)]
        filters.append(event_filter(index, event))
    bus = ''.join(f'[event{i}]' for i in range(len(events)))
    filters.append(
        f'{bus}amix=inputs={len(events)}:normalize=0,apad,atrim=end_sample={SAMPLE_COUNT},'
        'alimiter=limit=0.75:level=0:latency=1[out]'
    )
    command += ['-filter_complex', ';'.join(filters), '-map', '[out]', '-c:a', 'pcm_s16le']
    with tempfile.TemporaryDirectory(dir=args.output.parent) as temp:
        rendered = Path(temp) / 'mix.wav'
        subprocess.run(command + [str(rendered)], check=True)
        args.output.hardlink_to(rendered)


if __name__ == '__main__':
    main()
