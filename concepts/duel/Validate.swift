import CoreFoundation
import Foundation

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}

let args = CommandLine.arguments
let timeline = URL(fileURLWithPath: args[1])
guard let data = try? Data(contentsOf: timeline) else {
    fail("Missing or unreadable timeline: \(timeline.path)")
}
guard let document = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
      let beats = document["beats"] as? [[String: Any]], !beats.isEmpty else {
    fail("Timeline must contain an ordered list of beats.")
}

func jsonNumber(_ value: Any?) -> NSNumber? {
    guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() else {
        return nil
    }
    return number
}

var start = 1
var firstCue = 0
for (index, beat) in beats.enumerated() {
    let label = "Beat \(index + 1)"
    guard let title = beat["title"] as? String, !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
        fail("\(label) requires a title.")
    }
    guard let duration = jsonNumber(beat["duration"])?.doubleValue,
          duration > 0, duration <= 8, (duration * 24).rounded() >= 1,
          abs(duration * 24 - (duration * 24).rounded()) < 0.000001 else {
        fail("\(label) (\(title)) duration must be positive and align with the 24 fps frame clock.")
    }
    guard let motion = beat["motion"] as? String,
          ["approach", "block", "reversal", "finish"].contains(motion) else {
        fail("\(label) (\(title)) has an unsupported motion.")
    }
    let end = start + Int((duration * 24).rounded())
    if let rawCue = beat["cue"] {
        guard let cue = jsonNumber(rawCue) as? Int, cue >= start, cue < end else {
            fail("\(label) (\(title)) cue must fall within that beat.")
        }
        if firstCue == 0 { firstCue = cue }
    }
    start = end
}
guard start == 193 else { fail("Timeline must span exactly 192 frames.") }

func asset(_ value: Any?, named name: String, required: Bool = false) -> String {
    if value == nil && !required { return "" }
    guard let path = value as? String, !path.isEmpty, !path.hasPrefix("/"), !path.contains(where: \.isNewline) else {
        fail("Invalid path for timeline resource \(name).")
    }
    let resolved = timeline.deletingLastPathComponent().appendingPathComponent(path).standardizedFileURL.path
    var isDirectory: ObjCBool = false
    guard FileManager.default.fileExists(atPath: resolved, isDirectory: &isDirectory),
          !isDirectory.boolValue, FileManager.default.isReadableFile(atPath: resolved) else {
        fail("Missing or unreadable \(name) resource: \(resolved)")
    }
    return resolved
}

let scene = asset(document["scene"], named: "scene", required: true)
guard document["script"] == nil else { fail("The timeline cannot specify executable code.") }
let audio = asset(document["audio"], named: "audio")
if let rawAssets = document["assets"] {
    guard let assets = rawAssets as? [String] else { fail("Assets must be a list of relative paths.") }
    for path in assets { _ = asset(path, named: "additional") }
}
print(scene)
print(audio)
print(firstCue)
