import AppKit

let width = 1280
let height = 720
let framesPerSecond = 30

struct RenderError: LocalizedError {
  let message: String
  var errorDescription: String? { message }

  init(_ message: String) {
    self.message = message
  }
}

func writeFrame(_ url: URL, beat: Beat, progress: Double, nextMotion: String?) throws {
  guard
    let bitmap = NSBitmapImageRep(
      bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height,
      bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
      colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    ), let bitmapContext = NSGraphicsContext(bitmapImageRep: bitmap)
  else {
    throw RenderError("Could not allocate an image for the cut.")
  }
  let graphics = bitmapContext.cgContext
  graphics.translateBy(x: 0, y: CGFloat(height))
  graphics.scaleBy(x: 1, y: -1)

  NSGraphicsContext.saveGraphicsState()
  NSGraphicsContext.current = NSGraphicsContext(cgContext: graphics, flipped: true)
  drawArtwork(title: beat.title, motion: beat.motion, progress: progress, nextMotion: nextMotion)
  NSGraphicsContext.restoreGraphicsState()

  guard let png = bitmap.representation(using: .png, properties: [:]) else {
    throw RenderError("Could not encode a frame.")
  }
  try png.write(to: url)
}

do {
  let timelineURL = URL(fileURLWithPath: CommandLine.arguments[1])
  let directory = URL(fileURLWithPath: CommandLine.arguments[2], isDirectory: true)
  let timeline = try JSONDecoder().decode(Timeline.self, from: Data(contentsOf: timelineURL))
  var outputFrame = 0
  for (index, beat) in timeline.beats.enumerated() {
    let nextMotion = timeline.beats.dropFirst(index + 1).first?.motion
    let frameCount = beat.frameCount
    for frame in 0..<frameCount {
      try autoreleasepool {
        let progress = Double(frame) / Double(max(1, frameCount - 1))
        try writeFrame(
          directory.appendingPathComponent(String(format: "frame-%09d.png", outputFrame)),
          beat: beat, progress: progress, nextMotion: nextMotion
        )
      }
      outputFrame += 1
    }
  }
  print(outputFrame)
} catch {
  FileHandle.standardError.write(Data("Render: \(error.localizedDescription)\n".utf8))
  exit(1)
}
