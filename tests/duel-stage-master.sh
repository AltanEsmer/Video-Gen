#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
picture=$1
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir "$work/bin"
export TEST_STAGE_PICTURE="$picture"
export TEST_STAGE_FFMPEG
export TEST_STAGE_FFPROBE
TEST_STAGE_FFMPEG=$(command -v ffmpeg)
TEST_STAGE_FFPROBE=$(command -v ffprobe)
cat > "$work/bin/blender" <<'STUB'
#!/bin/bash
# Exercise the command boundary without drawing a 192-frame 4K test movie.
touch "$DUEL_FINISH_FLAG"
STUB
cat > "$work/bin/ffmpeg" <<'STUB'
#!/bin/bash
for arg in "$@"; do
    if [[ "$arg" == -start_number ]]; then
        cp "$TEST_STAGE_PICTURE" "${@: -1}"
        exit
    fi
done
exec "$TEST_STAGE_FFMPEG" "$@"
STUB
cat > "$work/bin/ffprobe" <<'STUB'
#!/bin/bash
for arg in "$@"; do
    case "$arg" in
        stream=width,height,sample_aspect_ratio,avg_frame_rate,start_time,duration,nb_read_frames)
            echo 3840,2160,1:1,24/1,0.000000,8.000000,192
            exit ;;
    esac
done
exec "$TEST_STAGE_FFPROBE" "$@"
STUB
chmod +x "$work/bin/"*
if PATH="$work/bin:$PATH" BLENDER_BIN="$work/bin/blender" concepts/duel/render \
        "$(dirname "$picture")/timeline.json" master "$work/should-not-exist.mp4" \
        >"$work/stdout" 2>"$work/error"; then
    echo "Expected the staged full verifier to reject a preview." >&2
    exit 1
fi
grep -Fq 'Expected 3840 × 2160 master picture' "$work/error"
grep -Fq 'Staged production master did not pass verification' "$work/error"
[[ ! -s "$work/stdout" && ! -e "$work/should-not-exist.mp4" ]]
