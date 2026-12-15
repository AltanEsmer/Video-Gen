# Esmer Market logo approval

[Open the side-by-side comparison](comparison.png). The supplied PNG is on the left and the vector trace is on the right. Each is shown at 760 pixels wide on the same paper background. Compare the letter shapes, both leaves, and the cart's handle, basket and wheels.

**Approved on 15 December 2026.** The creator chose “Approve the trace” after reviewing the comparison above for [issue #40](https://github.com/AltanEsmer/Video-Gen/issues/40). Use the right-hand version from `93e99f3` in the style frames and film, preserving the original colours and proportions.

## Source and tracing

The [supplied PNG](original.png) is 459 × 110 pixels. It is byte-identical to `esmer-market-website/public/images/MarketLogo.png` in the Esmer Market website checkout. Its SHA-1 is `9bca3937311c9890f03bb21567880ba51e96d6df`.

[The SVG](trace.svg) keeps the PNG's full bounds and transparent background. The trace script uses Pillow to enlarge the source fourfold, then separates the red wordmark, green artwork and darker cart ink. It fits layered opacity masks with VTracer using fills sampled from the source. The cart masks use source luminance as well as transparency to retain the lighter wheel centres and hairlines. The trace smooths the PNG's fine colour variation. The hairlines behind the green letter remain soft, as they are in the small source.

Install Python 3.11 and the pinned tracing packages once. Tracing and comparison rendering then run locally against the saved files.

```sh
python3.11 -m venv /tmp/esmer-logo-trace
/tmp/esmer-logo-trace/bin/python -m pip install Pillow==12.1.1 vtracer==0.6.15
/tmp/esmer-logo-trace/bin/python trace-logo.py original.png trace.svg
```

Open [the comparison source](comparison.html) locally to view both files in a browser. The saved 1610 × 298 PNG was captured from that page in headless Chromium at a device scale of 1.
