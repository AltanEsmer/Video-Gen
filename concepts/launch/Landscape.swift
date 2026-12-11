import AppKit

extension Canvas {
  // Perspective comes from parallax between ridges and the changing scale of the ripples.
  func landscape(_ t: Double, _ look: Look, outline: Double = 0) {
    let ink = look == .ink
    let wire = look == .signal
    let sunX = 731.0 - 74 * t
    let sunY = 399 - 209 * smooth(t)
    let water = 424.0
    let sky = ink ? [0xd9d3c3, 0xfff6df, 0xe9e5d8] : [0x12263f, 0x647893, 0xeaa994, 0xffda91]
    let accent = wire ? 0x84f8ff : (ink ? 0xb93521 : 0xffc577)
    let ridge =
      ink
      ? [0xd5cdbf, 0xb6b0a5, 0x979994, 0x767d7b, 0x4f5657, 0x292f33, 0x13181c]
      : [0xf3b480, 0xdb8d70, 0xad6d64, 0x764d54, 0x433849, 0x242739, 0x101a2a]
    if wire {
      gradient([color(0x020817), color(0x123655)], 0, water)
    } else {
      gradient(sky.map { color($0) }, 0, water + 20)
    }
    if !ink {
      glow(sunX, sunY, 520, accent, 0.7)
      glow(sunX, sunY, 180, accent, 0.86)
      for i in 1...105 {
        let x = hash(i + 423) * 1280
        let y = hash(i + 81) * 235
        disc(x, y, 0.35 + hash(i) * 0.7, color(0xffffff, 0.45 * (1 - t)))
      }
    }
    disc(sunX, sunY, ink ? 68 : 46, color(ink ? accent : 0xfffadb))
    for k in 0..<ridge.count {
      let depth = Double(k)
      let base = 276 + depth * 28
      var edge: [CGPoint] = []
      for x in stride(from: 0.0, through: 1280.0, by: 2.0) {
        let u = x + 24 * depth * t + 831 * depth
        var height = 0.0
        for (f, a) in [
          (0.004, 127.0), (0.011, 39.0), (0.026, 18.0), (0.08, 8.0), (0.18, 5.0), (0.44, 3.0),
        ] {
          height += a * (noise(u * f + 33) - 0.5)
        }
        let side = k.isMultiple(of: 2) ? x / 1280 : 1 - x / 1280
        let slope = pow(side, 2.4) * (190 + depth * 7)
        let valley = 1 - ramp(0, 360, abs(x - sunX))
        let y = base - slope + height + 80 * valley
        edge.append(CGPoint(x: x, y: mix(y, water, outline)))
      }
      layer {
        c.addLines(between: edge)
        c.addLine(to: CGPoint(x: 1280, y: 720))
        c.addLine(to: CGPoint(x: 0, y: 720))
        c.closePath()
        c.clip()
        let tint = wire ? 0x071429 : ridge[k]
        let fog = wire ? 0x10385c : (ink ? 0xdcd9cc : 0xefaf87)
        gradient([color(tint), color(tint), color(fog)], base - 240, base + 108)
        if !wire && !ink {
          // Catch the light on the side of each ridge facing the sun.
          for i in 2..<edge.count {
            let p = edge[i]
            let sideLight = min(1, max(0, (p.y - edge[i - 2].y) * (sunX - p.x) / 1800))
            let run = (sunX - p.x) * 0.12
            let length = 30 + noise(p.x * 0.04 + depth) * 120
            stroke(
              [
                p, CGPoint(x: p.x - run * 0.3, y: p.y + length * 0.5),
                CGPoint(x: p.x - run, y: p.y + length),
              ], color(0xffc798, 0.085 * sideLight), 2.5)
          }
        }
        if !ink && !wire { glow(sunX, sunY, 400 - depth * 36, 0xffbe66, 0.55) }
        if wire {
          for j in 1...16 {
            c.translateBy(x: 0, y: 5)
            stroke(edge, color(accent, 0.28 - Double(j) * 0.016), 0.7)
          }
        }
      }
      if wire { stroke(edge, color(accent, 0.8), 1.2) }
    }
    if !ink { glow(sunX, sunY, 140, accent, 0.45) }
    layer {
      c.clip(to: CGRect(x: 0, y: water, width: 1280, height: 720 - water))
      let sea =
        ink
        ? [0xf2e9d8, 0xbcbeb7, 0x555f63]
        : (wire ? [0x14425b, 0x071a30, 0x030916] : [0x997571, 0x364354, 0x081528])
      gradient(sea.map { color($0) }, water, 745)
      if !ink {
        for side in [0.0, 1280.0] {
          glow(side, water, 485, 0x041224, 0.8)
        }
      }
      glow(sunX, water, 370, accent, ink ? 0.07 : 0.9)
      for i in 1...4800 {
        let depth = hash(i * 5)
        let y = water + 300 * depth * depth
        let x = 1380 * hash(i + 1701) - 50 + sin(t * 11 + Double(i)) * depth * 14
        let w = 3 + (6 + depth * 47) * hash(i * 9)
        let distance = abs(x - sunX) / (32 + depth * 95)
        let glint = distance < 1 && hash(i * 79) < (1 - distance) * 0.88
        let tint =
          glint ? (ink || wire ? accent : 0xfff3b0) : (i.isMultiple(of: 2) ? 0x091427 : 0xc5e7ee)
        let opacity = glint ? 0.65 + 0.32 * cos(t * 25 + Double(i)) : 0.03 + 0.11 * hash(i * 7)
        rect(x - w / 2, y, w, 0.5 + depth * depth * 2, color(tint, opacity))
      }
    }
    // A small flock crosses the light on a slower path than the foreground.
    for i in 0..<7 {
      let x = 145 + t * 810 - Double(i) * 39
      let y = 174 - 68 * t + 19 * sin(Double(i) * 2.1) + 10 * cos(t * 9 + Double(i))
      let wing = sin(53 * t + Double(i) * 2) * 5
      stroke(
        [
          CGPoint(x: x - 8, y: y - wing), CGPoint(x: x - 3, y: y - 2), CGPoint(x: x, y: y + 1),
          CGPoint(x: x + 3, y: y - 2), CGPoint(x: x + 8, y: y - wing),
        ], color(wire ? accent : 0x151925, 0.86), 1.7)
    }
  }
}
