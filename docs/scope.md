# Video-Gen harness scope

## Creative direction

Make motion graphics and stylized 3D films, beginning with short work for social feeds. Astra 6.3 in Codex authors the film. The harness covers the tools, production stages and reviews that turn a brief into a cut. New films use three.js with fixed-clock browser capture and local FFmpeg encoding.

Use original, CC0 or CC BY assets with credits per film. Blender is available for manual asset preparation. The render runs locally after setup, without a network connection or model turn. Keep within the existing Codex allowance and use dependencies and assets that require no extra spend.

## Proving film

Esmer Market is a grocery in Yeni Boğaziçi. Make a 12–15 second, three-beat Director-mode film for locals. It should communicate in Turkish that the market is open every night until 01:00 and read with sound off. The vertical master is 1080 × 1920 at 30 fps with stereo sound.

Work through the brief, reference board, style frames, look review, animatic, creator timing approval, cut, look review and file verification. The creator selects a direction from the reviewed style frames. The timing revision should change only the timeline. A full preview should render in under two minutes and the master in under twenty minutes.

## Marketing series

The next work is marketing films in volume, starting with a studio's four Instagram reels: an introduction, a portfolio piece, a services piece and a technology piece. A film in an established look is a brief, a brand kit, timelines and assets, with no new scene code. [ADR 0008](adr/0008-build-films-from-a-manifest-a-kit-and-a-brand-kit.md) records the film manifest, the kit and the brand kit.

- **Duration** — A film may run up to 15 seconds unless its film manifest raises the maximum. The ceiling is 60 seconds. The budgets of two minutes for a preview and twenty minutes for a master hold for films up to 30 seconds. A longer film records its own measured times.
- **Footage** — A timeline may name a recording the creator supplies as MP4, MOV or WebM. FFmpeg decodes it to frames at 30 fps on the fixed clock, so the same footage frame lands on the same film frame in every render. Sound in a recording is ignored. The creator's own recordings are credited as original work, and third-party footage follows [ADR 0006](adr/0006-use-original-and-freely-licensed-assets.md).
- **Formats** — One timeline renders at 9:16 (720 × 1280 preview, 1080 × 1920 master), 4:5 (720 × 900, 1080 × 1350), 1:1 (720 × 720, 1080 × 1080) or 16:9 (1280 × 720, 1920 × 1080). A film declares the formats it supports, and a film that declares none supports 9:16 only. Each format carries a safe area, and type and logos stay inside it.
- **Sound** — Each reel reads with sound off. A film may declare a loudness target that verification enforces.

Each reel is delivered as a verified 1080 × 1920 master with sound, passes its own look review and has the creator's verdict recorded. One reel is also delivered in a second format.

## Boundaries

Keep the original Swift renderer and *From Brief to Video* fixture reproducible. The launch, Final Lap and duel studies keep their original render paths. Esmer Market keeps its own scenes and is not rebuilt on the kit. Delivery is SDR at 30 fps.

Narration, voiceover and captions are outside this work. So are synthesized voices, AI-generated footage or imagery, and live action: the harness shows recordings the creator supplies and does not make them. Photorealism, humanoid characters, 4K, HDR, other frame rates and external publication also stay out.

See the [harness design](harness-design.md) for the workflow and acceptance checks.
