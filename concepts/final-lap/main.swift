import Foundation

do {
  let arguments = CommandLine.arguments
  if arguments.count == 4 && arguments[1] == "--publish" {
    guard link(arguments[2], arguments[3]) == 0 else {
      throw RenderError(
        "Could not publish cut at \(arguments[3]): \(String(cString: strerror(errno)))")
    }
    exit(0)
  }
  guard arguments.count == 7,
    let width = Int(arguments[2]), let height = Int(arguments[3])
  else {
    throw RenderError(
      "Expected a timeline, frame size, sound destination, selection and colour mode.")
  }

  let timeline = try Timeline.read(from: arguments[1])
  let beatIndices: Range<Int>
  switch arguments[5] {
  case "all":
    beatIndices = timeline.beats.indices
  default:
    guard let index = Timeline.cameras.firstIndex(of: arguments[5]) else {
      throw RenderError("Unknown render selection: \(arguments[5])")
    }
    beatIndices = index..<(index + 1)
  }
  let picture = try Picture(width: width, height: height, hdr: arguments[6] == "hdr")
  try renderSound(for: timeline, beats: beatIndices, to: URL(fileURLWithPath: arguments[4]))
  for index in beatIndices {
    let beat = timeline.beats[index]
    let frameCount = Int(beat.duration) * Timeline.framesPerSecond
    for frame in 0..<frameCount {
      let data = try picture.frame(
        beat: index, time: Float(frame) / Float(Timeline.framesPerSecond),
        cut: beat.cameraCut, cue: index == 5 ? beat.crowdCue : beat.slowRate)
      try FileHandle.standardOutput.write(contentsOf: data)
    }
  }
} catch {
  let diagnostic = "The Final Lap: \(error.localizedDescription)\n"
  try? FileHandle.standardError.write(contentsOf: Data(diagnostic.utf8))
  exit(1)
}
