import Foundation

// Original instrumental cue. Each note is synthesized locally, with no samples.
// Beat-relative cues stay with the image when the storyboard is retimed.
struct Score {
  let rate = 48000
  typealias Stereo = SIMD2<Double>
  var samples: [Stereo]
  var seed: UInt64 = 74

  init(_ story: Story) {
    samples = .init(
      repeating: .zero,
      count: story.beats.reduce(0) {
        $0 + Int(($1.duration * 24).rounded()) * 2000
      })
    var start = 0.0
    for beat in story.beats {
      let length = (beat.duration * 24).rounded() / 24
      let notes: [Int]
      switch beat.motion {
      case .type:
        notes = [38, 45, 57, 64, 65]
        // Key taps follow the same easing as the sentence on screen.
        for i in 1...max(1, story.brief.count) {
          let u = Double(i) / Double(max(story.brief.count, 1))
          let time = 0.5 - sin(asin(1 - 2 * u) / 3)
          texture(start + length * (0.06 + 0.66 * time), 0.041, 0.062, attack: 0.03, cutoff: 0.5)
        }
        bell(start + length * 0.61, 74, 0.12)
      case .trace:
        notes = [34, 41, 53, 57, 62, 65]
        swell(start, length)
        for (i, key) in [62, 69, 76, 77, 81].enumerated() {
          bell(start + Double(i) * length * 0.16, key, 0.07)
        }
      case .rise:
        notes = [29, 41, 48, 57, 60, 67, 69]
        impact(start + 0.04)
        texture(start, length, 0.084, attack: 0.45, cutoff: 0.055)
        bell(start + length * 0.31, 72, 0.12)
        bell(start + length * 0.53, 69, 0.095)
        bell(start + length * 0.68, 67, 0.08)
      case .retime:
        notes = [36, 43, 55, 62, 64]
        texture(start, length * 0.27, 0.12, attack: 0.32, cutoff: 0.055)
        for u in [0.38, 0.65] {
          texture(start + length * u, 0.095, 0.14, attack: 0.015, cutoff: 0.48)
        }
        bell(start + length * 0.65, 79, 0.08)
        swell(start + length * 0.77, length * 0.23)
      case .hold:
        notes = [34, 41, 53, 57, 60, 65]
        impact(start)
        bell(start, 77, 0.1)
        bell(start + length * 0.37, 76, 0.07)
        texture(start, length, 0.07, attack: 0.22, cutoff: 0.05)
      case .resolve:
        notes = [29, 41, 48, 57, 60, 65]
        texture(start, length * 0.4, 0.086, attack: 0.6, cutoff: 0.04)
        bell(start + length * 0.34, 65, 0.15)
        bell(start + length * 0.48, 72, 0.085)
      }
      for (i, key) in notes.enumerated() {
        pad(start, length + 1.6, key, i)
      }
      start += length
    }
    room()
  }

  mutating func add(
    _ start: Double, _ length: Double, _ pan: Double,
    _ tone: (Double) -> Double
  ) {
    let first = Int(start * Double(rate))
    let last = min(first + Int(length * Double(rate)), samples.count)
    let placement = Stereo(sqrt(1 - pan), sqrt(1 + pan))
    guard last > first else { return }
    for i in first..<last {
      samples[i] += placement * tone(Double(i - first) / 48000)
    }
  }

  func omega(_ key: Int) -> Double { 2 * Double.pi * 440 * pow(2, Double(key - 69) / 12) }

  mutating func pad(_ start: Double, _ length: Double, _ key: Int, _ part: Int) {
    let w = omega(key)
    let gain = part == 0 ? 0.115 : 0.071
    for side in [-1.0, 1.0] {
      add(start, length, side * 0.45) { s in
        let phase = w * s * (1 + side * 0.0017) + 0.19 * sin(3.1 * s + Double(part))
        let string =
          sin(phase) + 0.26 * sin(2 * phase) + 0.09 * sin(3 * phase) + 0.04 * sin(5 * phase)
        return gain * string * ramp(0, 1.75, s) * ramp(length, length - 2.55, s)
      }
    }
  }

  mutating func bell(_ start: Double, _ note: Int, _ gain: Double) {
    let w = omega(note)
    add(start, 4.6, note.isMultiple(of: 2) ? -0.29 : 0.29) { s in
      let body = sin(w * s) + 0.38 * sin(w * 2.002 * s) * exp(-2.5 * s)
      let transient = 0.2 * sin(w * 3.012 * s) * exp(-6 * s)
      return gain * (body + transient) * ramp(0, 0.009, s) * exp(-1.28 * s) * ramp(4.6, 4.2, s)
    }
  }

  mutating func texture(
    _ start: Double, _ length: Double, _ gain: Double, attack: Double, cutoff: Double
  ) {
    for side in [-0.74, 0.74] {
      var low = 0.0
      var bass = 0.0
      var state = seed
      add(start, length, side) { s in
        state = state &* 6_364_136_223_846_793_005 &+ 1
        low += (Double(state >> 32) / 2_147_483_648 - 1 - low) * cutoff
        bass += (low - bass) * cutoff * 0.22
        let f = s / length
        return gain * (low - bass) * ramp(0, attack, f) * ramp(1, attack, f)
      }
      seed = state
    }
  }

  mutating func swell(_ start: Double, _ length: Double) {
    texture(start, length, 0.18, attack: 0.86, cutoff: 0.082)
    add(start, length, 0) { s in
      let u = s / length
      return 0.045 * sin(2 * .pi * (55 * s + 27.5 * s * u)) * ramp(0, 0.8, u) * ramp(1, 0.85, u)
    }
  }

  mutating func impact(_ start: Double) {
    add(start, 2.4, 0) { s in
      0.29 * sin(2 * .pi * (43.65 * s - 4 * exp(-19 * s))) * ramp(0, 0.008, s) * exp(-2.8 * s)
    }
  }

  mutating func room() {
    // Cross-channel reflections with different delay lengths keep the tails diffuse.
    for delay in [1951, 2833, 4373, 7001] {
      var tail = Stereo.zero
      for i in delay..<samples.count {
        let echo = samples[i - delay]
        tail += (Stereo(echo.y, echo.x) - tail) * 0.16
        samples[i] += tail * 0.135
      }
    }
  }

  func write(to url: URL) throws {
    let pcm = samples.enumerated().map { i, sample -> SIMD2<Float> in
      let fade = ramp(0, Double(rate) * 1.12, Double(samples.count - i))
      return SIMD2<Float>(Float(tanh(sample.x) * 0.9 * fade), Float(tanh(sample.y) * 0.9 * fade))
    }
    try pcm.withUnsafeBytes { try Data($0).write(to: url) }
  }
}
