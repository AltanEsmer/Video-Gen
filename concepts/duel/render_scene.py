"""Render the verified timeline's Blender scene to a numbered image sequence."""

import os
import json
import sys
from pathlib import Path

import bpy

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from animatic_clock import BASE_CUES, contact_events, contact_frames, cues_from


def validate_prepared(scene, timeline):
    finishing = bool(scene.get("duel_finishing"))
    markers = {marker.name: marker.frame for marker in scene.timeline_markers if marker.name in BASE_CUES}
    strips = scene.sequence_editor.strips if scene.sequence_editor else ()
    audio_strips = [strip for strip in strips if strip.type == "SOUND" and strip.name == "Arena guide"]
    prepared = finishing or markers or audio_strips
    if not prepared:
        return
    try:
        cues = cues_from(timeline)
        if markers != cues:
            raise ValueError("Saved scene markers do not match timeline.")
        clock = (scene.frame_start, scene.frame_end, scene.frame_step, scene.render.fps, scene.render.fps_base)
        if clock != (1, 192, 1, 24, 1):
            raise ValueError("Saved scene clock must span frames 1–192 at 24 fps.")
        guide = json.loads(timeline.with_name("guide.json").read_text())
        contact_events(guide, contact_frames(cues, all_contacts=finishing))
        document = json.loads(timeline.read_text())
        if len(audio_strips) != 1 or not document.get("audio"):
            raise ValueError("Prepared scene requires a local Arena guide strip and timeline audio.")
        strip = audio_strips[0]
        if (strip.frame_final_start, strip.frame_final_end) != (1, 193):
            raise ValueError("Saved guide strip must present exactly frames 1–192.")
        if Path(bpy.path.abspath(strip.sound.filepath)).resolve() != (timeline.parent / document["audio"]).resolve():
            raise ValueError("Saved guide strip does not match timeline audio.")
        if finishing:
            Path(os.environ["DUEL_FINISH_FLAG"]).touch()
    except (OSError, ValueError, KeyError, TypeError) as error:
        raise ValueError(f"{error} Rebuild with render-animatic --timeline TIMELINE.json in a fresh directory.") from None


scene = bpy.context.scene
validate_prepared(scene, Path(os.environ["DUEL_TIMELINE"]))
if scene.render.engine == "CYCLES" and scene.cycles.device == "GPU":
    from cycles_device import configure_metal

    configure_metal(scene)
if scene.camera is None:
    raise ValueError("The scene must have an active camera.")
scene.frame_start = 1
scene.frame_end = 192
scene.frame_step = 1
scene.render.fps = 24
scene.render.fps_base = 1
scene.render.resolution_x = int(os.environ["DUEL_WIDTH"])
scene.render.resolution_y = int(os.environ["DUEL_HEIGHT"])
scene.render.resolution_percentage = 100
if scene.get("duel_finishing") and os.environ.get("DUEL_PROFILE") == "preview":
    scene.cycles.samples = 3
scene.render.pixel_aspect_x = scene.render.pixel_aspect_y = 1
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGB"
scene.render.image_settings.color_depth = "8"
scene.render.filepath = os.environ["DUEL_FRAME_PREFIX"]
scene.render.use_file_extension = True
bpy.ops.render.render(animation=True)
