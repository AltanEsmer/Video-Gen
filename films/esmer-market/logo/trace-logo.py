"""Fit vector paths to the supplied Esmer Market logo."""
import argparse
from pathlib import Path
from statistics import median
from tempfile import TemporaryDirectory
import xml.etree.ElementTree as ET

from PIL import Image
import vtracer

SVG_NS = "http://www.w3.org/2000/svg"
UPSCALE = 4
OPACITIES = (0.18, 0.38, 0.58, 0.78, 0.94, 1.0)
INKS = ("wordmark", "green", "cart")
CART_START_X = 350


def colour_group(x, red, green, blue):
    # Compare chroma along the difference between the source's red and green.
    if (red - green) * 121 <= (green - blue) * 87:
        return "green"
    return "wordmark" if x < CART_START_X else "cart"


def sampled_fills(image):
    samples = {ink: [] for ink in INKS}
    for index, (red, green, blue, alpha) in enumerate(image.get_flattened_data()):
        ink = colour_group(index % image.width, red, green, blue)
        if alpha >= (130 if ink == "cart" else 250):
            samples[ink].append((red, green, blue))
    return {
        ink: "#" + "".join(f"{round(median(channel)):02x}" for channel in zip(*pixels))
        for ink, pixels in samples.items()
    }


def mask_inputs(image):
    for index, (red, green, blue, alpha) in enumerate(image.get_flattened_data()):
        ink = colour_group(index % image.width / UPSCALE, red, green, blue)
        if ink == "cart":
            # Use source luminance as well as alpha so light pixels inside a
            # wheel read as a hole even where the PNG's alpha remains high.
            luminance = 0.2126 * red + 0.7152 * green + 0.0722 * blue
            alpha *= (246 - luminance) / (246 - 55)
        yield ink, alpha


def trace_mask(mask, mask_file, trace_file):
    mask.save(mask_file)
    vtracer.convert_image_to_svg_py(
        str(mask_file), str(trace_file), colormode="binary", mode="spline",
        filter_speckle=1, corner_threshold=55, length_threshold=2.0,
        max_iterations=10, splice_threshold=45, path_precision=3,
    )
    return ET.parse(trace_file).getroot().findall(f"{{{SVG_NS}}}path")


def trace_logo(source, output):
    image = Image.open(source).convert("RGBA")
    width, height = image.size
    enlarged = image.resize((width * UPSCALE, height * UPSCALE), Image.Resampling.BICUBIC)
    fills = sampled_fills(image)
    pixels = list(mask_inputs(enlarged))

    ET.register_namespace("", SVG_NS)
    svg = ET.Element(f"{{{SVG_NS}}}svg", viewBox=f"0 0 {width} {height}",
                     width=str(width), height=str(height))
    paths = ET.SubElement(svg, f"{{{SVG_NS}}}g", transform=f"scale({1 / UPSCALE})")
    with TemporaryDirectory() as work:
        mask_file = Path(work) / "mask.png"
        trace_file = Path(work) / "mask.svg"
        previous = 0
        for opacity in OPACITIES:
            threshold = (previous + opacity) / 2 * 255
            layer_opacity = (opacity - previous) / (1 - previous)
            for ink in INKS:
                mask = Image.new("L", enlarged.size)
                mask.putdata([0 if group == ink and coverage >= threshold else 255
                              for group, coverage in pixels])
                for path in trace_mask(mask, mask_file, trace_file):
                    path.set("fill", fills[ink])
                    path.set("fill-opacity", f"{layer_opacity:.6f}")
                    paths.append(path)
            previous = opacity

    ET.indent(svg)
    ET.ElementTree(svg).write(output, encoding="utf-8", xml_declaration=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("output", type=Path)
    arguments = parser.parse_args()
    trace_logo(arguments.source, arguments.output)
