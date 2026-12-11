import AppKit

extension Poster {
  func bounce() {
    group(943, 360, scale: 0.65 + 0.35 * ease(0, 0.13)) {
      group(0, 0, angle: -0.18 + 0.16 * t) {
        let grid = CGRect(x: -246, y: -246, width: 492, height: 492)
        c.addEllipse(in: grid)
        c.clip()
        c.setFillColor(pink)
        c.fill(grid)
        for i in -5...5 {
          let offset = Double(i) * 48
          box(offset, -246, 2, 492, 0, cream)
          box(-246, offset, 492, 2, 0, cream)
        }
      }
      sparkle(-220, -168, 42, yellow)
      sparkle(234, 164, 47, cream)
      sparkle(196, -195, 20, coral)

      // Each flight follows the same parabola in alternating directions.
      func flight(_ u: Double) -> CGPoint {
        CGPoint(x: -156 + 312 * u, y: 121 - 1000 * u * (1 - u))
      }
      for i in 0...32 {
        let p = flight(Double(i) / 32)
        dot(p.x, p.y, 3.8, ink)
      }
      let cycle = (3.4 * t).truncatingRemainder(dividingBy: 2)
      let u = 1 - abs(cycle - 1)
      let p = flight(u)
      let squash = 0.25 * pow(max(0, 1 - min(u, 1 - u) * 9), 2)
      group(p.x, 215, scale: 0.6 + 0.4 * abs(2 * u - 1)) {
        c.scaleBy(x: 1, y: 0.13)
        dot(0, 0, 92, ink)
      }
      group(p.x, p.y + squash * 92) {
        c.scaleBy(x: 1 + squash, y: 1 - squash)
        group(0, 0, angle: (u - 0.5) * 1.3) { smile() }
      }
    }
  }

  private func smile() {
    dot(0, 0, 92, yellow, ink)
    let crescent = CGMutablePath()
    crescent.move(to: CGPoint(x: -75, y: 48))
    crescent.addCurve(
      to: CGPoint(x: 78, y: -44), control1: CGPoint(x: 22, y: 111),
      control2: CGPoint(x: 94, y: 22))
    crescent.addCurve(
      to: CGPoint(x: -75, y: 48), control1: CGPoint(x: 130, y: 55),
      control2: CGPoint(x: -1, y: 143))
    paint(crescent, Self.color(0xff9a22), nil, 0)
    for x in [-24.0, 24.0] { box(x - 8, -42, 16, 40, 8, ink) }
    let smile = CGMutablePath()
    smile.move(to: CGPoint(x: -50, y: 15))
    smile.addCurve(
      to: CGPoint(x: 50, y: 15), control1: CGPoint(x: -34, y: 65),
      control2: CGPoint(x: 34, y: 65))
    paint(smile, nil, ink, 8)
    for side in [-1.0, 1.0] {
      line([CGPoint(x: 43 * side, y: 12), CGPoint(x: 56 * side, y: 19)], ink, 7)
    }
  }

  func film() {
    group(948, 360, angle: -0.15 + 0.28 * t, scale: 0.62 + 0.38 * ease(0, 0.17)) {
      let burst = (0..<32).map { i -> CGPoint in
        let a = Double(i) * .pi / 16
        let r = i.isMultiple(of: 2) ? 282.0 : 210.0
        return CGPoint(x: r * cos(a), y: r * sin(a))
      }
      line(burst, coral, 3, fill: coral)
    }
    sparkle(707, 137, 40, ink)
    sparkle(1162, 152, 25, blue)
    sparkle(747, 574, 29, cream)
    let enter = ease(0, 0.22)
    group(
      942, 353 + (1 - enter) * 120, angle: -0.12 + (1 - enter) * 0.45, scale: 0.65 + enter * 0.35
    ) {
      box(-201, -130, 430, 296, 21, ink)
      box(-215, -148, 430, 296, 21, cream, ink, 6)
      box(-195, -100, 390, 200, 8, blue, ink, 5)
      for row in [-124.0, 124.0] {
        for i in -5...5 { box(Double(i) * 36 - 11, row - 10, 22, 20, 4, ink) }
      }
      group(6, 0, scale: 0.64 + 0.36 * ease(0.17, 0.36)) {
        let shape = [CGPoint(x: -36, y: -57), CGPoint(x: 58, y: 0), CGPoint(x: -36, y: 57)]
        line(shape, cream, 12, fill: cream)
      }
      let badge = ease(0.39, 0.58) + 0.1 * (ease(0.49, 0.58) - ease(0.58, 0.67))
      if badge > 0 {
        group(166, 142, angle: 0.12, scale: badge) {
          dot(4, 7, 77, ink)
          dot(0, 0, 77, Self.color(0x71edac), ink)
          line([CGPoint(x: -34, y: 0), CGPoint(x: -10, y: 24), CGPoint(x: 36, y: -25)], ink, 15)
        }
      }
    }
  }
}
