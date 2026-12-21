# Timeline validation

Before drawing, `render-film` checks the saved timeline. Give each beat a
nonempty title and at least one frame of duration at 30 fps. Durations round
to whole frames and the combined cut can run up to its film's maximum
duration. That is 15 seconds unless the
[film manifest](harness-design.md#film-manifest) sets `maxDuration`, which
may be at most 60. The error names the beat that crosses the maximum. If present,
on-screen text is an array of strings and motion must name a supported
curve with settings within its documented ranges.

Each cue's `time` is measured in seconds from the start of its beat. Time
zero is valid. The timestamp must precede the end of the beat, and its
rounded frame must belong to that beat.

The timeline's `film` must be declared by the
[film manifest](harness-design.md#film-manifest), `film.json`, in the
timeline's folder. The command rejects an undeclared film and a manifest whose
scene or validation module is outside the film folder. A film's own
validation module runs after the beat and cue checks. A manifest's
[`safeArea`](harness-design.md#safe-area) must name known formats and give
insets that leave room in the frame.

A manifest's [`formats`](harness-design.md#formats) must be a list of known
formats, each named once. The command renders in the first of them unless
`--format` names another, and it rejects a format the film does not support.
A film that declares none supports 9:16 only. Run `./tests/film-formats.sh`
for these checks.

When the film loads and before the first frame, the kit fits every beat's
copy. [Copy that cannot fit its place](component-reference.md#copy) at its
minimum size, or that uses a character the brand kit's fonts have no glyph
for, stops the command with the beat and the line or character. Run
`./tests/kit-fit-copy.sh` for these checks.

A beat may name a [kit component](component-reference.md). The command
rejects an unknown component, an unknown setting and a value outside its
range, and names the beat. The folder's [brand kit](harness-design.md#brand-kit),
`brand.json`, is checked whenever it is present, including the contrast of its
text colours and the presence of its font and logo files. A timeline's
`accent` must name one of the brand kit's accents. A timeline's
`progressMarker` must be an object of the
[progress marker's](component-reference.md#progress-marker) settings.

A component's `image` setting must name one of the timeline's assets, and the
file must be a PNG, JPEG, WebP or SVG image. The master profile also rejects a
[template](component-reference.md#images-and-templates): on-screen text or
component copy still wrapped in one pair of square brackets, and an image
slot with no asset. The preview profile renders the same timeline. Run
`./tests/kit-images.sh` and `./tests/kit-template.sh` for these checks.

Store `credits.json` beside the timeline with an `assets` array. Use an empty
array for a film without assets. Each credit records a relative `path`,
`author`, `source`, and `licence`. Use `Original`, `CC0-1.0`, or a supported
`CC-BY` version for artwork and sound. Font files can use `OFL-1.1` with
a relative `licenceFile` pointing to the retained licence. The command
checks that all credited files are present and that the timeline's assets
are represented in the credits. Confirm the source and licence terms when
collecting the assets.

Choose a fresh output path in an existing directory. Invalid inputs
produce an error on standard error and leave standard output empty. An
existing cut is preserved.

Run the command-level checks with `./tests/validate-film.sh`,
`./tests/film-manifest.sh`, `./tests/film-duration.sh`,
`./tests/kit-headline.sh`, `./tests/kit-cards-counter-end-card.sh`, `./tests/kit-components-fit.sh`,
`./tests/brand-kit.sh` and `./tests/kit-safe-area.sh`.
