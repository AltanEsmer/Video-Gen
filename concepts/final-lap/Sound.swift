import Foundation

private let sampleRate = 48_000
private let cycle = 2 * Double.pi

private func bounded(_ value: Double) -> Double {
  min(max(value, 0), 1)
}

private func envelope(_ time: Double, attack: Double, fall: Double) -> Double {
  guard time >= 0 else { return 0 }
  return bounded(time / attack) * exp(-time / fall)
}

private struct Air {
  var seed: UInt64
  private var low: Double = 0
  private var room: Double = 0

  init(seed: UInt64) { self.seed = seed }

  mutating func next() -> (high: Double, warm: Double, low: Double) {
    seed = seed &* 2_862_933_555_777_941_757 &+ 3_037_000_493
    let white = Double(seed >> 40) / 8_388_608 - 1
    low += (white - low) * 0.045
    room += (low - room) * 0.035
    return (white - low, low, room)
  }
}

private struct Stereo {
  var left = 0.0
  var right = 0.0

  mutating func add(_ sample: Double, pan: Double) {
    let angle = (min(max(pan, -1), 1) + 1) * Double.pi / 4
    left += sample * cos(angle)
    right += sample * sin(angle)
  }
}

private struct Engine {
  var phase = 0.0
  var spool = 0.0
  var intake = 0.0
  var turboLoad = 0.0
  var resonant = 0.0
  var pressure = [Double](repeating: 0, count: 53)
  var exhaustHead = 0
  var delay = [Double](repeating: 0, count: 40)
  var head = 0

  mutating func sample(rpm: Double, load: Double, doppler: Double, filtered: Bool, air: Double)
    -> Double
  {
    let revolution = cycle * (rpm / 60) * doppler / Double(sampleRate)
    // Keep both revolutions of a four-stroke cycle for cylinder variations.
    phase += revolution
    if phase >= 2 * cycle { phase -= 2 * cycle }
    let firingPhase = 3 * phase
    let imbalance = 1 + 0.076 * sin(phase * 0.5) + 0.045 * sin(phase + 0.92)
    let pulse =
      0.60 * sin(firingPhase) + 0.24 * sin(2 * firingPhase + 0.61)
      + 0.13 * sin(3 * firingPhase + 1.53) + 0.081 * sin(4 * firingPhase + 2.2)
      + 0.044 * sin(6 * firingPhase + 2.9)
    let blowdown = max(0, sin(firingPhase + 0.33))
    let rasp = air * (0.023 + 0.13 * blowdown * blowdown) * load
    let crank = 0.15 * sin(phase - 0.39) + 0.11 * sin(phase * 1.5 + 0.38)
    let exhaust = tanh((pulse * imbalance + crank + rasp) * (1.0 + load * 0.85))
    let runner = 0.82 * exhaust - 0.31 * pressure[exhaustHead]
    pressure[exhaustHead] = exhaust
    exhaustHead = (exhaustHead + 1) % pressure.count

    // Compressor inertia keeps the high whine running across ignition cuts.
    turboLoad += (load - turboLoad) * 0.0016
    spool += cycle * (910 + rpm * 0.106 + turboLoad * 250) * doppler / Double(sampleRate)
    if spool >= cycle { spool -= cycle }
    let turbo = (0.046 * sin(spool) + 0.008 * sin(2 * spool)) * turboLoad
    intake += (air - intake) * 0.08
    let engine = runner * (0.28 + load * 0.79) + turbo + intake * 0.18 * load
    resonant += (engine - resonant) * 0.056
    return filtered ? resonant : engine * 0.88 + resonant * 0.12
  }

  mutating func place(_ sample: Double, pan: Double, in mix: inout Stereo) {
    // Small interaural delays reinforce panning on headphones.
    delay[head] = sample
    let lag = Int(min(abs(pan), 1) * 26)
    let far = delay[(head + delay.count - lag) % delay.count]
    let angle = (min(max(pan, -1), 1) + 1) * Double.pi / 4
    mix.left += (pan > 0 ? far : sample) * cos(angle)
    mix.right += (pan < 0 ? far : sample) * sin(angle)
    head = (head + 1) % delay.count
  }
}

private func shiftState(_ time: Double, at shifts: [Double]) -> (rpm: Double, load: Double) {
  var rpm = 7_750 + 690 * time
  var load = 0.97
  for shift in shifts where time >= shift {
    let elapsed = time - shift
    rpm -= 690 * bounded(elapsed / 0.038)
    if elapsed < 0.12 {
      load *= 0.23 + 0.77 * bounded(elapsed / 0.101)
    }
  }
  return (rpm, load)
}

private func trackside(along: Double, speed: Double, lane: Double)
  -> (pan: Double, gain: Double, doppler: Double)
{
  let range = hypot(along, lane)
  let radialSpeed = speed * along / range
  return (-along / range, min(1.0, lane / range), 343 / (343 + radialSpeed))
}

private func samples(for beat: Timeline.Beat, index: Int) -> [Float] {
  let count = Int(beat.duration) * sampleRate
  var frames = [Float]()
  frames.reserveCapacity(count * 2)
  var hero = Engine()
  var rival = Engine()
  var leader = Engine()
  var air = Air(seed: 40_121 + UInt64(index) * 21_469)
  var wash = Air(seed: 153_903 + UInt64(index) * 652)
  let cut = Double(beat.cameraCut)
  let crowdCue = Double(beat.crowdCue)
  let shifts = [0.74, 1.66, 2.71, 3.92]

  for sampleIndex in 0..<count {
    let time = Double(sampleIndex) / Double(sampleRate)
    let noise = air.next()
    let other = wash.next()
    var mix = Stereo()
    switch index {
    case 0:
      // The camera is beside the front left slick at 67 m/s.
      let wheelPhase = time * 67 / 0.36
      let motor = hero.sample(
        rpm: 7_950 + 195 * time, load: 0.86,
        doppler: 1, filtered: true, air: noise.high)
      let tread = 0.62 + 0.18 * cos(wheelPhase) + 0.08 * cos(2 * wheelPhase)
      let judder = 0.09 * sin(wheelPhase) + 0.04 * sin(wheelPhase * 2.7)
      mix.add(0.68 * motor + judder + 0.37 * other.low, pan: -0.31)
      mix.add((0.18 * noise.high + 0.83 * noise.warm) * tread, pan: 0.43)

    case 1:
      let state = shiftState(time, at: shifts)
      let rpm = state.rpm + 580 + 270 * time
      let motor = hero.sample(
        rpm: rpm, load: state.load, doppler: 1,
        filtered: false, air: noise.high)
      let wake = rival.sample(
        rpm: 9_170 + 120 * time + 170 * sin(time * 2.2), load: 0.83, doppler: 1.009,
        filtered: true, air: other.high)
      let distant = leader.sample(
        rpm: 9_480 + 158 * time, load: 0.90, doppler: 1.011,
        filtered: true, air: noise.high)
      hero.place(motor * 0.62, pan: -0.07, in: &mix)
      let whiteGap = hypot(21 - 3.22 * time, 2.78)
      let redGap = hypot(30 - 3.85 * time, 2.65)
      rival.place(wake * min(0.39, 2.25 / whiteGap), pan: 0.51, in: &mix)
      leader.place(distant * min(0.27, 1.88 / redGap), pan: -0.48, in: &mix)

      let recentShift = shifts.last(where: { $0 <= time }) ?? -1
      let restart = time - recentShift - 0.041
      let ignition = noise.high * 0.38 * envelope(restart, attack: 0.002, fall: 0.017)
      let rushingAir = (noise.warm + other.high * 0.20) * (0.39 + 0.041 * time)
      mix.add(rushingAir + ignition, pan: 0.15)

    case 2:
      let slow = Double(beat.slowRate)
      let centre = time - 2.5
      // Match the corner's time warp in Race.metal. Differentiate it for radial velocity.
      let blend = abs(centre) / 3.2
      let eased = blend * blend * (3 - 2 * blend)
      let warped = centre * (slow + (0.8 - slow) * eased)
      let speed = slow + (0.8 - slow) * (eased + 6 * blend * blend * (1 - blend))
      let heroPosition = trackside(along: 47 * warped, speed: 47 * speed, lane: 12)
      let rivalPosition = trackside(along: 41.5 * warped - 1, speed: 41.5 * speed, lane: 14.7)
      let heroSlip = exp(-pow(warped * 4.2 + 0.14, 2))
      let rivalSlip = exp(-pow(warped * 4.0 - 0.09, 2))
      let heroCoast = exp(-pow(warped * 2.4 + 0.43, 2))
      let rivalCoast = exp(-pow(warped * 2.25 + 0.28, 2))
      let orangeShift = envelope(time - 3.64, attack: 0.005, fall: 0.072)
      let whiteShift = envelope(time - 3.88, attack: 0.005, fall: 0.078)
      let orangeRPM =
        9_550 - 820 * heroCoast + 540 * max(0, warped)
        - 680 * bounded((time - 3.64) / 0.034)
      let whiteRPM =
        9_400 - 770 * rivalCoast + 480 * max(0, warped)
        - 730 * bounded((time - 3.88) / 0.043)
      let heroSample = hero.sample(
        rpm: orangeRPM, load: 0.91 - 0.37 * heroCoast - 0.43 * orangeShift,
        doppler: heroPosition.doppler, filtered: false, air: noise.high)
      let rivalSample = rival.sample(
        rpm: whiteRPM, load: 0.84 - 0.34 * rivalCoast - 0.48 * whiteShift,
        doppler: rivalPosition.doppler, filtered: false, air: other.high)
      hero.place(heroSample * 0.67 * heroPosition.gain, pan: heroPosition.pan, in: &mix)
      rival.place(rivalSample * 0.59 * rivalPosition.gain, pan: rivalPosition.pan, in: &mix)

      // Independent, momentary scrub and turbulent air follow each car.
      let orangeScrub = 0.043 * sin(cycle * (834 + warped * 29) * centre) + 0.084 * noise.high
      let whiteScrub = 0.028 * sin(cycle * (794 - warped * 22) * centre) + 0.063 * other.high
      let orangeAir = noise.warm * 0.55 + noise.low * 0.42
      let whiteAir = other.warm * 0.48 + other.low * 0.35
      mix.add(
        (orangeScrub * heroSlip + orangeAir - orangeShift * other.high * 0.038)
          * heroPosition.gain,
        pan: heroPosition.pan)
      mix.add(
        (whiteScrub * rivalSlip + whiteAir - whiteShift * noise.high * 0.035)
          * rivalPosition.gain,
        pan: rivalPosition.pan)

    case 3:
      let offset = time - cut
      let state = shiftState(time, at: [cut])
      let motor = hero.sample(
        rpm: state.rpm, load: state.load, doppler: 1,
        filtered: true, air: noise.high)
      let inhale = pow(0.5 + 0.5 * sin(cycle * 0.72 * time - 0.41), 3)
      let exhale = envelope(offset - 0.47, attack: 0.140, fall: 0.22)
      let breathing = (noise.warm + noise.low * 0.34) * (0.25 + 0.80 * inhale + 0.59 * exhale)
      mix.add(motor * (0.38 + 0.14 * bounded(offset / 1.08)) + breathing, pan: -0.07)

      let click = sin(cycle * 3_200 * offset) * envelope(offset, attack: 0.0015, fall: 0.027)
      let spring = sin(cycle * 1_360 * offset) * envelope(offset, attack: 0.0007, fall: 0.013)
      mix.add(click * 0.56 + spring * 0.27, pan: 0.55)

      let interference = offset - 0.347
      let squelch =
        sin(cycle * 1_850 * interference)
        * envelope(
          interference, attack: 0.003, fall: 0.021)
      let staticGate =
        envelope(interference, attack: 0.014, fall: 0.077)
        + envelope(interference - 0.078, attack: 0.009, fall: 0.038)
      mix.add(squelch * 0.22 + (noise.high + other.warm * 1.6) * staticGate * 0.22, pan: -0.47)

    case 4:
      // Longitudinal separation follows the paired tracking shot in Race.metal.
      let lead = 11.2 - 4.9 * time
      let pan = tanh(lead * 0.18) * 0.77
      let heroSample = hero.sample(
        rpm: 8_790 + time * 235, load: 1, doppler: 1 + 0.032 * pan,
        filtered: false, air: noise.high)
      let leaderSample = leader.sample(
        rpm: 8_570 + time * 173, load: 0.97, doppler: 1 - 0.038 * pan,
        filtered: false, air: other.high)
      hero.place(heroSample * (0.50 - 0.07 * pan), pan: 0.83 * pan + 0.02, in: &mix)
      leader.place(leaderSample * (0.40 + 0.08 * pan), pan: -0.91 * pan - 0.03, in: &mix)
      let stands = bounded((time - 0.14) / 4.40)
      let voices = other.warm * 0.83 + other.low * 0.32
      mix.add(voices * (0.14 + 0.72 * stands), pan: 0.59)
      mix.add(noise.warm * 0.42, pan: -0.38)

    default:
      let after = time - crowdCue
      let flight = bounded((time - cut + 0.032) / 0.093)
      let frontCar = trackside(along: 77 * after - 62, speed: 77, lane: 17)
      let redCar = trackside(along: 75.5 * after - 74, speed: 75.5, lane: 18.5)
      let blueCar = trackside(along: 76 * after - 83, speed: 76, lane: 16)
      let retreat = exp(-1.22 * max(0, time - cut))
      let orangeRPM = 10_085 + 145 * time
      let orange = hero.sample(
        rpm: orangeRPM, load: 0.98,
        doppler: frontCar.doppler * (1 - flight) + 0.91 * flight,
        filtered: false, air: noise.high)
      let red = leader.sample(
        rpm: 9_750 + 126 * time, load: 0.96,
        doppler: redCar.doppler * (1 - flight) + 0.92 * flight,
        filtered: false, air: other.high)
      let blue = rival.sample(
        rpm: 9_560 + 153 * time, load: 0.97,
        doppler: blueCar.doppler * (1 - flight) + 0.93 * flight,
        filtered: true, air: noise.high)
      let ground = 1 - flight
      hero.place(
        orange * (0.72 * frontCar.gain * ground + 0.30 * retreat * flight),
        pan: frontCar.pan * ground - flight * 0.19, in: &mix)
      leader.place(
        red * (0.53 * redCar.gain * ground + 0.29 * retreat * flight),
        pan: redCar.pan * ground + 0.32 * flight, in: &mix)
      rival.place(
        blue * (0.42 * blueCar.gain * ground + 0.27 * retreat * flight),
        pan: blueCar.pan * ground + 0.05 * flight, in: &mix)

      // The first near-row claps land in the crossing frame. Offset the
      // opposite stand and build the wider response over the next half-second.
      let firstClap = 0.46 * envelope(after - 0.002, attack: 0.003, fall: 0.028)
      let farClap = 0.23 * envelope(after - 0.019, attack: 0.005, fall: 0.032)
      let nearStand = envelope(after - 0.018, attack: 0.13, fall: 1.02)
      let farStand = envelope(after - 0.082, attack: 0.22, fall: 1.17)
      mix.add(
        noise.high * (firstClap + 0.098 * nearStand)
          + noise.warm * (0.17 + 1.37 * nearStand),
        pan: -0.67)
      mix.add(
        other.high * (farClap + 0.089 * farStand)
          + other.warm * (0.14 + 1.08 * farStand),
        pan: 0.68)
      for fan in 0..<8 {
        let n = Double(fan)
        let shoutTime = after - (0.038 + 0.039 * n)
        let pitch = 385 + 47 * n + 21 * sin(n * 4.12)
        let vowel =
          0.68 * sin(cycle * (pitch * shoutTime + 2.4 * shoutTime * shoutTime))
          + 0.21 * sin(cycle * (pitch * 2.04 * shoutTime + n))
        let throat = 0.82 + 0.18 * sin(cycle * (4.4 + n * 0.84) * shoutTime)
        let shout =
          0.050 * vowel * throat
          * envelope(
            shoutTime, attack: 0.077 + n * 0.008, fall: 0.27 + n * 0.019)
        mix.add(shout, pan: fan.isMultiple(of: 2) ? -0.77 + 0.046 * n : 0.74 - 0.054 * n)
      }
      let coda = time - 3.24
      let bass = 0.81 * sin(cycle * 48 * coda) + 0.19 * sin(cycle * 73 * coda + 0.28)
      mix.add(bass * 0.59 * envelope(coda, attack: 0.083, fall: 0.38), pan: 0)

    }

    let fade = bounded(time / 0.009) * bounded((beat.duration - time) / (index == 5 ? 0.22 : 0.009))
    frames.append(Float(tanh(mix.left * 1.42) * 0.83 * fade))
    frames.append(Float(tanh(mix.right * 1.42) * 0.83 * fade))
  }
  return frames
}

func renderSound(for timeline: Timeline, beats: Range<Int>, to url: URL) throws {
  var stereo = Data()
  for index in beats {
    let frames = samples(for: timeline.beats[index], index: index)
    frames.withUnsafeBytes { stereo.append(contentsOf: $0) }
  }
  try stereo.write(to: url)
}
