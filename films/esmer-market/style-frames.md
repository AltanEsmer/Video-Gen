# Esmer Market style frames

## A · Lantern

An amber lamp picks out a brass-edged sign set into a plaster arch. Cooler blue-green fill gives the arch depth while the niches and wooden counter keep the shop feeling open. The aisle view moves lower and closer to the warm materials. This direction has the stronger sense of a real late-night corner shop. The warm back wall needs careful control to keep the hours and groceries distinct.

## B · Enamel

A pine-green enamel sign hangs under rust and paper canvas stripes. A blue night sky and cool tiles give the warm light more contrast. A steep diagonal view puts the grooves on the hellim, the scored loaf, and the tomato stems in view together. This direction gives the three moments more visual variety at phone size. After two send-backs the reviewer still found that the steep tilt looks like a separate overhead shot. If the creator chooses Enamel, lower the angle and carry a shelf edge across the reveal.

**Recommendation.** A · Lantern passed all five checks in the [independent look review](reviews/style-frames.md). The warm shop window feels welcoming, its aisle angle makes the bread, hellim and produce legible, and the camera can move through its three positions without a steep tilt.

**Director decision.** On 15 December 2026 the creator replied “approved” to the recommendation of A · Lantern. Proceed with Lantern for the animatic. No adjustments were requested. Timing will be reviewed separately.

## Render the comparison

The two JSON timelines define three static poses at the sign, the aisle, and the close. Both use the creator-approved vector logo, original groceries and set geometry, and the local Turkish Noto Sans font. The one-second beat lengths are preview inputs for selecting each pose.

```sh
dir=renders/esmer/style
mkdir -p "$dir"
for direction in lantern enamel; do
  for beat in 1 2 3; do
    ./render-film "films/esmer-market/style-$direction.json" master \
      "$dir/$direction-$beat.png" --beat "$beat" --still 0.25
  done
done
node films/esmer-market/style/compare.mjs "$dir" "$dir/comparison.png"
```

`./tests/esmer-style.sh` verifies that the six preview stills decode as distinct vertical PNGs at the expected resolution. A still review can judge composition, light, type, and visual continuity. Camera motion and timing require an animatic.
