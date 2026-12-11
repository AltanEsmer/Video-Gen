import AppKit

// Standalone animatic. Logical coordinates stay the same for previews and stills.
enum Look: String { case afterglow, ink, signal }
struct Story: Decodable {
  struct Beat: Decodable {
    enum Motion: String, Decodable { case type, trace, rise, retime, hold, resolve }
    let motion: Motion
    let duration: Double
  }
  let brief, edit, product, promise: String
  let beats: [Beat]
}

func smooth(_ x: Double) -> Double {
  let u = min(1, max(0, x))
  return u * u * (3 - 2 * u)
}
func ramp(_ a: Double, _ b: Double, _ t: Double) -> Double { smooth((t - a) / (b - a)) }
func mix(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }
func color(_ hex: Int, _ a: Double = 1) -> CGColor {
  CGColor(
    srgbRed: Double(hex >> 16) / 255, green: Double(hex >> 8 & 255) / 255,
    blue: Double(hex & 255) / 255, alpha: a)
}
func hash(_ index: Int) -> Double {
  var n = UInt32(truncatingIfNeeded: index) &* 0x45d9f3b
  n = (n ^ (n >> 16)) &* 0x45d9f3b
  return Double(n ^ (n >> 16)) / Double(UInt32.max)
}
func noise(_ x: Double) -> Double {
  let i = Int(floor(x))
  return mix(hash(i), hash(i + 1), smooth(x - Double(i)))
}

let space = CGColorSpace(name: CGColorSpace.sRGB)!
let dark = 0x060a11
struct Canvas {
  let c: CGContext
  func layer(_ alpha: Double = 1, _ draw: () -> Void) {
    guard alpha > 0 else { return }
    c.saveGState()
    c.setAlpha(alpha)
    if alpha < 1 { c.beginTransparencyLayer(auxiliaryInfo: nil) }
    draw()
    if alpha < 1 { c.endTransparencyLayer() }
    c.restoreGState()
  }
  func rect(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ fill: CGColor) {
    c.setFillColor(fill)
    c.fill(CGRect(x: x, y: y, width: w, height: h))
  }
  func stroke(_ pts: [CGPoint], _ tint: CGColor, _ width: Double = 1) {
    c.setStrokeColor(tint)
    c.setLineWidth(width)
    c.addLines(between: pts)
    c.strokePath()
  }
  func disc(_ x: Double, _ y: Double, _ r: Double, _ tint: CGColor) {
    c.setFillColor(tint)
    c.fillEllipse(in: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
  }
  func gradient(_ colors: [CGColor], _ top: Double, _ bottom: Double) {
    let gradient = CGGradient(colorsSpace: space, colors: colors as CFArray, locations: nil)!
    c.drawLinearGradient(
      gradient, start: CGPoint(x: 0, y: top), end: CGPoint(x: 0, y: bottom),
      options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
  }
  func glow(_ x: Double, _ y: Double, _ radius: Double, _ rgb: Int, _ strength: Double) {
    let center = CGPoint(x: x, y: y)
    let colors = [color(rgb, strength), color(rgb, strength * 0.26), color(rgb, 0)]
    let g = CGGradient(colorsSpace: space, colors: colors as CFArray, locations: [0, 0.35, 1])!
    c.drawRadialGradient(
      g, startCenter: center, startRadius: 0, endCenter: center, endRadius: radius, options: [])
  }
  func label(
    _ text: String, _ y: Double, _ size: Double, _ alpha: Double = 1,
    x: Double = 640, weight: NSFont.Weight = .regular, reserve: String? = nil
  ) {
    let s = NSAttributedString(
      string: text,
      attributes: [
        .font: NSFont.systemFont(ofSize: size, weight: weight),
        .kern: -0.035 * size, .foregroundColor: NSColor(white: 0.98, alpha: alpha),
      ])
    let width =
      reserve.map {
        NSAttributedString(string: $0, attributes: s.attributes(at: 0, effectiveRange: nil)).size()
          .width
      } ?? s.size().width
    s.draw(at: CGPoint(x: x - width / 2, y: y - s.size().height / 2))
  }
  func horizon(_ extent: Double, _ y: Double) {
    let radius = 660 * extent
    rect(640 - radius, y, 2 * radius, 1.3, color(0xffe6be))
    glow(640 + radius, y, 26, 0xffbb60, 0.74)
    glow(640 - radius, y, 26, 0xffbb60, 0.74)
  }
}

extension Canvas {
  func compose(_ story: Story, _ motion: Story.Beat.Motion, _ t: Double, _ look: Look) {
    rect(0, 0, 1280, 720, color(dark))
    switch motion {
    case .type:
      glow(640, 430, 480, 0x354968, 0.27 * (1 - ramp(0.7, 1, t)))
      let words = String(story.brief.prefix(Int(Double(story.brief.count) * ramp(0.06, 0.72, t))))
      if !words.isEmpty { label(words, 345, 48, 1 - ramp(0.82, 1, t), reserve: story.brief) }
      horizon(0.001 + 0.999 * ramp(0.6, 1, t), 424)
    case .trace:
      layer(ramp(0.02, 0.28, t)) { landscape(0, .signal, outline: 1 - ramp(0.06, 0.79, t)) }
      layer(1 - ramp(0.15, 0.6, t)) { horizon(1, 424) }
      layer(ramp(0.62, 1, t)) { landscape(0, look) }
    case .rise:
      landscape(t * 0.79, look)
    case .retime:
      let pull = ramp(0, 0.26, t) - ramp(0.78, 1, t)
      layer {
        c.translateBy(x: 640, y: 360 - 32 * pull)
        c.scaleBy(x: 1 - 0.42 * pull, y: 1 - 0.42 * pull)
        c.translateBy(x: -640, y: -360)
        c.clip(to: CGRect(x: 0, y: 0, width: 1280, height: 720))
        landscape(0.79 + t * 0.08, look)
      }
      layer(pull) {
        label(story.edit, 66, 34)
        let change = ramp(0.38, 0.65, t)
        let end = 690 + 155 * change
        rect(269, 590, 160, 40, color(0x263344))
        rect(437, 590, end - 437, 40, color(0xf7ca92))
        rect(end + 8, 590, 1003 - end, 40, color(0x263344))
        rect(end - 3, 582, 5, 56, color(0xfffcf7))
        label("Shape", 661, 19, 0.8, x: 350)
        label("Sunrise", 661, 19, 1, x: (437 + end) / 2)
        label("Title", 661, 19, 0.8, x: (end + 1011) / 2)
      }
    case .hold:
      landscape(0.87 + t * 0.13, look)
    case .resolve:
      let close = ramp(0, 0.35, t)
      layer {
        c.clip(to: CGRect(x: 0, y: 424 * close, width: 1280, height: 720 * (1 - close)))
        landscape(1, look)
      }
      layer(1 - ramp(0.34, 0.6, t)) {
        horizon(1 - 0.999 * ramp(0.31, 0.59, t), 424)
      }
      label(story.product, 327, 81, ramp(0.27, 0.55, t), weight: .medium)
      label(story.promise, 414, 28, ramp(0.57, 0.75, t) * 0.82)
    }
  }
}

let story = try JSONDecoder().decode(
  Story.self, from: Data(contentsOf: URL(fileURLWithPath: "storyboard.json")))
guard CommandLine.arguments.count == 2 || CommandLine.arguments.count == 3,
  let look = Look(rawValue: CommandLine.arguments[1]),
  !story.beats.isEmpty, story.beats.allSatisfy({ (0.1...300).contains($0.duration) })
else {
  throw NSError(
    domain: "Launch", code: 1,
    userInfo: [NSLocalizedDescriptionKey: "Choose a valid look and beats of 0.1 to 300 seconds."])
}
let still = CommandLine.arguments.count > 2
let width = still ? 1920 : 1280
let height = width * 9 / 16
let graphics = CGContext(
  data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
  space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
graphics.translateBy(x: 0, y: CGFloat(height))
graphics.scaleBy(x: Double(width) / 1280, y: -Double(width) / 1280)
NSGraphicsContext.current = NSGraphicsContext(cgContext: graphics, flipped: true)
let canvas = Canvas(c: graphics)
if still {
  canvas.landscape(0.8, look)
  let png = NSBitmapImageRep(cgImage: graphics.makeImage()!).representation(
    using: .png, properties: [:])!
  try png.write(to: URL(fileURLWithPath: CommandLine.arguments[2]))
} else {
  for beat in story.beats {
    let count = Int((beat.duration * 24).rounded())
    for i in 0..<count {
      try autoreleasepool {
        canvas.compose(story, beat.motion, Double(i) / Double(count - 1), look)
        try FileHandle.standardOutput.write(
          contentsOf: Data(
            bytesNoCopy: graphics.data!, count: width * height * 4, deallocator: .none))
      }
    }
  }
}
