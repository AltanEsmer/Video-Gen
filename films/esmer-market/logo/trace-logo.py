"""Trace the supplied Esmer Market logo using two source-derived colour masks."""
import argparse
from pathlib import Path
from statistics import median
from tempfile import TemporaryDirectory
import xml.etree.ElementTree as ET

from PIL import Image
import vtracer

SVG_NS = "http://www.w3.org/2000/svg"
UPSCALE = 4


def trace_logo(source, output, opacity_threshold):
    source_image = Image.open(source).convert("RGBA")
    width, height = source_image.size
    enlarged = source_image.resize((width * UPSCALE, height * UPSCALE), Image.Resampling.BICUBIC)
    source_pixels = list(source_image.get_flattened_data())
    enlarged_pixels = list(enlarged.get_flattened_data())

    ET.register_namespace("", SVG_NS)
    svg = ET.Element(f"{{{SVG_NS}}}svg", viewBox=f"0 0 {width} {height}",
                     width=str(width), height=str(height))
    paths = ET.SubElement(svg, f"{{{SVG_NS}}}g", transform=f"scale({1 / UPSCALE})")
    with TemporaryDirectory() as work:
        mask_file = Path(work) / "mask.png"
        trace_file = Path(work) / "mask.svg"
        for red_layer in (True, False):
            opaque_colours = [(r, g, b) for r, g, b, a in source_pixels
                              if a >= 250 and (r > g) == red_layer]
            fill = "#" + "".join(f"{round(median(channel)):02x}" for channel in zip(*opaque_colours))
            mask = Image.new("L", enlarged.size)
            mask.putdata([0 if a >= opacity_threshold and (r > g) == red_layer else 255
                          for r, g, _, a in enlarged_pixels])
            mask.save(mask_file)
            vtracer.convert_image_to_svg_py(
                str(mask_file), str(trace_file), colormode="binary", mode="spline",
                filter_speckle=4, corner_threshold=55, length_threshold=4.0,
                max_iterations=10, splice_threshold=45, path_precision=3,
            )
            for path in ET.parse(trace_file).getroot().findall(f"{{{SVG_NS}}}path"):
                path.set("fill", fill)
                paths.append(path)
    ET.indent(svg)
    ET.ElementTree(svg).write(output, encoding="utf-8", xml_declaration=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--opacity-threshold", type=int, default=128)
    arguments = parser.parse_args()
    trace_logo(arguments.source, arguments.output, arguments.opacity_threshold)
