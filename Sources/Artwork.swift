import AppKit

// The artwork uses a 1280 × 720 canvas with its origin in the upper left.
struct Poster {
  let c: CGContext
  let t: Double
  let ink = color(0x141526), cream = color(0xfff4da), blue = color(0x3441ee)
  let coral = color(0xff593a), yellow = color(0xffd12e), pink = color(0xff9aba)

  static func color(_ rgb: Int) -> CGColor {
    CGColor(
      srgbRed: Double(rgb >> 16) / 255, green: Double(rgb >> 8 & 255) / 255,
      blue: Double(rgb & 255) / 255, alpha: 1)
  }

  func group(_ x: Double, _ y: Double, angle: Double = 0, scale: Double = 1, _ draw: () -> Void) {
    c.saveGState()
    c.translateBy(x: x, y: y)
    c.rotate(by: angle)
    c.scaleBy(x: scale, y: scale)
    draw()
    c.restoreGState()
  }

  func paint(_ path: CGPath, _ fill: CGColor?, _ stroke: CGColor?, _ width: Double) {
    c.addPath(path)
    if let fill { c.setFillColor(fill) }
    if let stroke {
      c.setStrokeColor(stroke)
      c.setLineWidth(width)
      c.setLineJoin(.round)
      c.setLineCap(.round)
    }
    c.drawPath(using: stroke == nil ? .fill : fill == nil ? .stroke : .fillStroke)
  }

  func box(
    _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double,
    _ fill: CGColor, _ stroke: CGColor? = nil, _ width: Double = 5
  ) {
    paint(
      CGPath(
        roundedRect: CGRect(x: x, y: y, width: w, height: h),
        cornerWidth: r, cornerHeight: r, transform: nil), fill, stroke, width)
  }

  func dot(_ x: Double, _ y: Double, _ r: Double, _ fill: CGColor, _ stroke: CGColor? = nil) {
    paint(
      CGPath(
        ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2),
        transform: nil), fill, stroke, 5)
  }

  func line(_ points: [CGPoint], _ stroke: CGColor, _ width: Double, fill: CGColor? = nil) {
    let path = CGMutablePath()
    path.addLines(between: points)
    if fill != nil { path.closeSubpath() }
    paint(path, fill, stroke, width)
  }

  func sparkle(_ x: Double, _ y: Double, _ radius: Double, _ fill: CGColor) {
    group(x, y, angle: t * 0.6, scale: 1 + sin(t * 12 + x) * 0.16) {
      let path = CGMutablePath()
      path.move(to: CGPoint(x: 0, y: -radius))
      for p in [
        CGPoint(x: radius, y: 0), CGPoint(x: 0, y: radius),
        CGPoint(x: -radius, y: 0), CGPoint(x: 0, y: -radius),
      ] {
        path.addQuadCurve(to: p, control: .zero)
      }
      paint(path, fill, nil, 0)
    }
  }

  func ease(_ start: Double, _ end: Double) -> Double {
    let u = min(1, max(0, (t - start) / (end - start)))
    return u * u * (3 - 2 * u)
  }

  func lettering(_ title: String, foreground: CGColor, accent: CGColor) {
    func label(_ text: String, _ size: Double, _ weight: NSFont.Weight, _ spacing: Double)
      -> NSAttributedString
    {
      NSAttributedString(
        string: text,
        attributes: [
          .font: NSFont.systemFont(ofSize: size, weight: weight),
          .kern: spacing, .foregroundColor: NSColor(cgColor: foreground)!,
        ])
    }
    group(90, 90) {
      for i in 0..<3 {
        group(9 + Double(i) * 13, 0, angle: 0.36) { box(-4, -14, 8, 28, 1, accent) }
      }
      label("FROM BRIEF TO VIDEO", 18, .bold, 2.4).draw(at: CGPoint(x: 62, y: -11))
    }
    let text = label(title, 177, .black, -2)
    let size = text.size()
    let scale = min(1, 506 / max(1, size.width))
    let rise = 1 - ease(0, 0.17)
    group(80, 352 + rise * 48, scale: scale) {
      c.setAlpha(1 - 0.55 * rise)
      text.draw(at: CGPoint(x: 0, y: -size.height / 2))
      dot(size.width + 29, 49, 18, accent)
    }
  }

  func notebook() {
    let intro = ease(0, 0.19)
    group(941, 361, angle: t * 0.26, scale: 0.82 + 0.18 * intro) {
      let points = (0..<360).map { i -> CGPoint in
        let a = Double(i) * .pi / 180
        let r = 254 + 15 * cos(13 * a)
        return CGPoint(x: r * cos(a), y: r * sin(a))
      }
      line(points, blue, 2, fill: blue)
    }
    sparkle(718, 131, 43, coral)
    sparkle(1183, 555, 39, ink)
    sparkle(685, 505, 20, yellow)
    group(922, 381 + 5 * sin(t * 7), angle: -0.15 - (1 - intro) * 0.14, scale: 0.72 + 0.28 * intro)
    {
      box(-138, -161, 303, 353, 19, ink)
      box(-151, -175, 302, 354, 18, yellow, ink)
      box(-151, -181, 302, 347, 18, Self.color(0xfffdf5), ink)
      for i in 0..<7 {
        let y = Double(i) * 37 - 96
        line([CGPoint(x: -148, y: y), CGPoint(x: 148, y: y)], Self.color(0xb7c9ee), 2)
      }
      line([CGPoint(x: -105, y: -177), CGPoint(x: -105, y: 162)], pink, 2)
      for i in 0..<8 {
        let x = Double(i) * 34 - 119
        dot(x, -154, 8, ink)
        box(x - 6, -202, 12, 49, 6, cream, ink, 4)
      }
      // Trace the same parametric curve with the pencil and its graphite mark.
      let fraction = ease(0.13, 0.78)
      func mark(_ u: Double) -> CGPoint {
        let a = u * 6 * .pi
        return CGPoint(x: -94 + 215 * u + 18 * sin(a), y: 8 - 41 * cos(a) - 25 * u)
      }
      let tip = mark(fraction)
      var trace = (0...Int(220 * fraction)).map { mark(Double($0) / 220) }
      trace.append(tip)
      if fraction > 0 { line(trace, ink, 7) }
      let lift = 1 - ease(0, 0.13) + ease(0.78, 0.94)
      group(tip.x + 14 * lift, tip.y - 36 * lift, angle: -0.79 + 0.06 * sin(t * 16), scale: 0.87) {
        pencil()
      }
    }
  }

  func pencil() {
    box(259, -24, 70, 48, 16, pink, ink)
    line(
      [.zero, CGPoint(x: 63, y: -24), CGPoint(x: 63, y: 24)], ink, 5, fill: Self.color(0xffd5a5))
    line([.zero, CGPoint(x: 20, y: -7), CGPoint(x: 20, y: 7)], ink, 4, fill: ink)
    box(63, -24, 205, 48, 2, yellow, ink)
    box(66, 9, 198, 12, 0, Self.color(0xff9621))
    box(66, -21, 198, 9, 0, Self.color(0xffea7a))
    box(264, -25, 28, 50, 3, cream, ink)
    box(274, -23, 5, 46, 1, ink)
  }
}

extension Poster {
  func background(for motion: String) -> CGColor {
    switch motion {
    case "bounce": return blue
    case "play": return yellow
    default: return cream
    }
  }

  func scene(_ title: String, motion: String, nextMotion: String?) {
    box(0, 0, 1280, 720, 0, background(for: motion))
    let accent = motion == "bounce" ? yellow : (motion == "play" ? blue : coral)
    let wipe = nextMotion == nil ? 0 : ease(0.9, 1)
    group(0, 0) {
      c.setAlpha(0.72 + 0.28 * ease(0, 0.08))
      c.beginTransparencyLayer(auxiliaryInfo: nil)
      lettering(title, foreground: motion == "bounce" ? cream : ink, accent: accent)
      switch motion {
      case "bounce": bounce()
      case "play": film()
      default: notebook()
      }
      c.endTransparencyLayer()
    }
    if let nextMotion, wipe > 0 {
      dot(942, 360, 1030 * wipe, background(for: nextMotion))
    }
  }
}

func drawArtwork(title: String, motion: String, progress: Double, nextMotion: String? = nil) {
  let poster = Poster(c: NSGraphicsContext.current!.cgContext, t: progress)
  poster.scene(title, motion: motion, nextMotion: nextMotion)
}
