#!/bin/bash
# Helpers shared by the kit tests. A test defines work (its scratch folder) and
# fail (print a message and exit), then sources this file.

still() {
    local output="$work/$1.png"
    shift
    rm -f "$output"
    [[ "$(./render-film "$@" "$output")" == "$output" ]] || fail "No still for: $*"
}

# Copy typed as a letter followed by its combining mark is the same copy.
same_picture() {
    local name
    for name in "$1" "$2"; do
        ffmpeg -nostdin -v error -xerror -y -i "$work/$name.png" -pix_fmt rgb24 -f rawvideo "$work/$name.rgb"
    done
    cmp -s "$work/$1.rgb" "$work/$2.rgb"
}

# One pixel of a decoded still as rrggbb.
pixel() {
    ffmpeg -nostdin -v error -xerror -i "$1" -vf "crop=1:1:$2:$3,format=rgb24" -f rawvideo - | od -An -tx1 | tr -d ' \n'
}

near() {
    node -e '
        const [a, b] = process.argv.slice(1).map(hex => hex.match(/../g).map(pair => parseInt(pair, 16)));
        process.exit(a.every((level, channel) => Math.abs(level - b[channel]) <= 3) ? 0 : 1);
    ' "$1" "$2"
}

# The box round every pixel of a decoded still that is brighter than a gray
# level, as "left top right bottom" with the right and bottom edges exclusive.
bright_box() {
    ffmpeg -nostdin -v error -xerror -i "$1" -pix_fmt gray -f rawvideo - | node -e '
        const [width, level] = process.argv.slice(1).map(Number);
        const chunks = [];
        process.stdin.on("data", chunk => chunks.push(chunk)).on("end", () => {
            const pixels = Buffer.concat(chunks);
            let left = Infinity, top = Infinity, right = -1, bottom = -1;
            for (let at = 0; at < pixels.length; at++) {
                if (pixels[at] <= level) continue;
                const x = at % width, y = Math.floor(at / width);
                left = Math.min(left, x); right = Math.max(right, x);
                top = Math.min(top, y); bottom = Math.max(bottom, y);
            }
            console.log(left, top, right + 1, bottom + 1);
        });
    ' "$2" "${3:-128}"
}

# Two renders decode to the same frames.
frames() {
    ffmpeg -nostdin -v error -xerror -i "$1" -map 0:v:0 -f framemd5 "$1.md5"
}

