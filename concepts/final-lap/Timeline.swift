import Foundation

struct RenderError: LocalizedError {
  var errorDescription: String?
  init(_ message: String) { errorDescription = message }
}

struct Timeline: Decodable {
  static let framesPerSecond = 60
  static let cameras = ["tyre", "cockpit", "corner", "driver", "pass", "finish"]

  struct Beat: Decodable {
    let camera: String
    let duration: Double
    var slow: Float?
    var cut: Float?
    var crowd: Float?

    var cameraCut: Float { cut ?? 0 }
    var slowRate: Float { slow ?? 1 }
    var crowdCue: Float { crowd ?? 0 }
  }

  let beats: [Beat]

  static func read(from path: String) throws -> Timeline {
    let timeline: Timeline
    do {
      let bytes = try Data(contentsOf: URL(fileURLWithPath: path, isDirectory: false))
      timeline = try JSONDecoder().decode(Self.self, from: bytes)
    } catch {
      throw RenderError("Invalid timeline: \(error)")
    }
    guard timeline.beats.count == cameras.count else {
      throw RenderError("Expected six ordered beats for the 30-second animatic.")
    }
    for (index, beat) in timeline.beats.enumerated() {
      let label = "Beat \(index + 1) (\(cameras[index]))"
      guard beat.camera == cameras[index] else {
        throw RenderError("\(label) must use the \(cameras[index]) camera.")
      }
      guard beat.duration == 5 else {
        throw RenderError("\(label) duration must be 5 seconds.")
      }
      if index == 2 {
        guard let rate = beat.slow, (0.1...1).contains(rate) else {
          throw RenderError("\(label) slow-motion rate must be between 0.1 and 1.")
        }
      } else if beat.slow != nil {
        throw RenderError("\(label) does not support a slow-motion rate.")
      }
      if index == 3 || index == 5 {
        guard let cut = beat.cut, (0.25...4.75).contains(cut) else {
          throw RenderError("\(label) cut must be between 0.25 and 4.75 seconds.")
        }
      } else if beat.cut != nil {
        throw RenderError("\(label) does not support an internal cut.")
      }
      if index == 5 {
        guard let crowd = beat.crowd, (0.1..<beat.cameraCut).contains(crowd) else {
          throw RenderError("\(label) crowd cue must fall before the aerial cut.")
        }
      } else if beat.crowd != nil {
        throw RenderError("\(label) does not support a crowd cue.")
      }
    }
    return timeline
  }
}
