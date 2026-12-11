import Foundation
import MetalKit
import simd

private typealias V = SIMD3<Float>
private typealias Q = SIMD4<Float>

// Metres. The origin follows the orange car, with +z down the straight.
private struct Geometry {
  var data = [Q]()
  var group: Float = 0
  let black = V(0.027, 0.032, 0.038)
  let steel = V(0.28, 0.30, 0.34)
  let white = V(0.87, 0.86, 0.78)
  let paint = V(1, 0.20, 0.006)

  mutating func quad(
    _ a: V, _ b: V, _ c: V, _ d: V, _ color: V, _ surface: Float = 0, normals: [V]? = nil
  ) {
    let n = simd_normalize(simd_cross(b - a, d - a))
    let points = [a, b, c, d]
    for i in [0, 1, 2, 0, 2, 3] {
      data.append(Q(points[i], surface))
      data.append(Q(normals?[i] ?? n, group))
      data.append(Q(color, 0))
    }
  }

  mutating func box(_ p: V, _ size: V, _ color: V, _ surface: Float = 0) {
    let x = V(size.x / 2, 0, 0)
    let y = V(0, size.y / 2, 0)
    let z = V(0, 0, size.z / 2)
    for (a, b, c) in [(x, y, z), (y, z, x), (z, x, y)] {
      let u = p + c
      let v = p - c
      quad(u - a - b, u + a - b, u + a + b, u - a + b, color, surface)
      quad(v - a - b, v + a - b, v + a + b, v - a + b, color, surface)
    }
  }

  mutating func rod(_ a: V, _ b: V, _ r: Float, _ color: V, _ mat: Float = 0) {
    let axis = simd_normalize(b - a)
    let u = simd_normalize(simd_cross(axis, abs(axis.x) > 0.9 ? V(0, 1, 0) : V(1, 0, 0))) * r
    let v = simd_cross(axis, u)
    var prev = u
    for i in 1...8 {
      let k = Float(i) * Float.pi / 4
      let q = u * cos(k) + v * sin(k)
      quad(a + prev, b + prev, b + q, a + q, color, mat)
      prev = q
    }
  }

  // Each cross section gives longitudinal position, height, half width and half height.
  mutating func shell(_ rings: [Q], _ color: V, _ surface: Float = 1, _ dx: Float = 0) {
    for (a, b) in zip(rings, rings.dropFirst()) {
      func point(_ r: Q, _ k: Int) -> (V, V) {
        let t = Float(k) * Float.pi / 16
        let n = V(cos(t), sin(t), 0)
        let slope =
          ((a.z - b.z) * abs(n.x) + (a.w - b.w) * abs(n.y) + (a.y - b.y) * n.y) / (b.x - a.x)
        return (
          V(dx + n.x * r.z, r.y + n.y * r.w, r.x), simd_normalize(V(n.x, n.y * r.z / r.w, slope))
        )
      }
      for i in 0..<32 {
        let (p, n) = point(a, i)
        let (q, m) = point(a, i + 1)
        let (r, l) = point(b, i + 1)
        let (s, h) = point(b, i)
        quad(p, q, r, s, color, surface, normals: [n, m, l, h])
      }
    }
  }

  mutating func wheel(_ side: Float, _ axle: Float) {
    let cx: Float = side * 0.815
    let width: Float = axle > 0 ? 0.153 : 0.185
    let c = V(cx, 0.36, axle)
    let rings: [SIMD2<Float>] = [
      [-0.76, 0.025], [-0.76, 0.185], [-0.84, 0.213], [-1.04, 0.221],
      [-1.06, 0.235], [-0.99, 0.247], [-1.025, 0.273], [-1.04, 0.298],
      [-0.99, 0.322], [-0.94, 0.338], [-0.84, 0.351], [-0.73, 0.357],
      [-0.47, 0.359], [0, 0.36], [0.47, 0.359], [0.73, 0.357],
      [0.84, 0.351], [0.94, 0.338], [0.99, 0.322], [1.04, 0.298],
      [1.025, 0.273], [0.99, 0.247], [1.06, 0.235], [1.04, 0.221],
      [0.84, 0.213], [0.76, 0.185], [0.76, 0.025],
    ]
    for (a, b) in zip(rings, rings.dropFirst()) {
      func point(_ r: SIMD2<Float>, _ k: Int) -> (V, V) {
        let angle = Float(k) * Float.pi / 32
        let p = V(0, cos(angle), sin(angle))
        let tangent = simd_normalize(V((a.y - b.y) * side, 0, 0) + p * (b.x - a.x) * width)
        return (c + V(r.x * side * width, 0, 0) + p * r.y, tangent)
      }
      for i in 0..<64 {
        let (p, n) = point(a, i)
        let (q, m) = point(a, i + 1)
        let (r, l) = point(b, i + 1)
        let (s, h) = point(b, i)
        quad(p, q, r, s, black, 2, normals: [n, m, l, h])
      }
    }
    rod(c, c + V(side * (width + 0.013), 0, 0), 0.041, steel)
    for y: Float in [0.20, 0.45] {
      for dir: Float in [-1, 1] {
        rod(V(side * 0.19, y, axle + 0.54 * dir), V(cx, y, axle), 0.021, black, 8)
      }
    }
    rod(V(side * 0.15, 0.58, axle - 0.18), V(cx, 0.21, axle), 0.022, black, 8)
  }

  mutating func steering() {
    // Layer a machined lip behind the carbon face. Both use the same wheel pivot.
    let rim: [SIMD2<Float>] = [
      [-0.133, 0.714], [-0.151, 0.727], [-0.159, 0.751], [-0.164, 0.811],
      [-0.153, 0.839], [-0.135, 0.853], [-0.112, 0.856], [-0.088, 0.847],
      [0.088, 0.847], [0.112, 0.856], [0.135, 0.853], [0.153, 0.839],
      [0.164, 0.811], [0.159, 0.751], [0.151, 0.727], [0.133, 0.714],
      [0.101, 0.706], [0, 0.697], [-0.101, 0.706],
    ]
    for (index, edge) in rim.enumerated() {
      let next = rim[(index + 1) % rim.count]
      let front = V(edge.x * 0.98, 0.78 + (edge.y - 0.78) * 0.95, 0.209)
      let frontNext = V(next.x * 0.98, 0.78 + (next.y - 0.78) * 0.95, 0.209)
      let shoulder = V(edge.x, edge.y, 0.217)
      let shoulderNext = V(next.x, next.y, 0.217)
      let back = V(edge.x * 0.93, 0.78 + (edge.y - 0.78) * 0.92, 0.253)
      let backNext = V(next.x * 0.93, 0.78 + (next.y - 0.78) * 0.92, 0.253)
      quad(front, frontNext, shoulderNext, shoulder, V(0.063, 0.068, 0.076), 4)
      quad(shoulder, shoulderNext, backNext, back, black, 4)
      for point in [V(0, 0.78, 0.209), frontNext, front] {
        data.append(Q(point, 4))
        data.append(Q(V(0, 0, -1), group))
        data.append(Q(black, 0))
      }
    }
    box(V(0, 0.783, 0.207), V(0.146, 0.083, 0.009), V(0.013, 0.016, 0.018), 4)
    quad(
      V(-0.066, 0.746, 0.202), V(0.066, 0.746, 0.202), V(0.066, 0.818, 0.202),
      V(-0.066, 0.818, 0.202), black, 5)
    for i in -7...7 {
      let rgb: V = i > 4 ? [0.18, 0.35, 1] : i > 0 ? [1, 0.04, 0.016] : [0.12, 1, 0.33]
      box(V(Float(i) * 0.0095, 0.834, 0.205), V(0.0061, 0.0040, 0.003), rgb, 6)
    }
    for side: Float in [-1, 1] {
      shell(
        [
          Q(0.166, 0.775, 0.013, 0.036), Q(0.182, 0.779, 0.028, 0.054),
          Q(0.209, 0.784, 0.024, 0.060), Q(0.239, 0.784, 0.012, 0.050),
        ], V(0.026, 0.029, 0.034), 18, side * 0.164)
      for finger in 0..<4 {
        let y = 0.738 + 0.024 * Float(finger)
        let x = side * (0.157 - 0.005 * sin(Float(finger)))
        shell(
          [
            Q(0.161, y + 0.005, 0.0097, 0.0083),
            Q(0.174, y + 0.008, 0.020, 0.0089),
            Q(0.197, y + 0.004, 0.0203, 0.0093),
            Q(0.221, y, 0.0173, 0.0092),
            Q(0.243, y + 0.007, 0.0068, 0.0054),
          ], V(0.036, 0.038, 0.041), 18, x)
      }
      rod(V(side * 0.192, 0.631, -0.003), V(side * 0.170, 0.746, 0.177), 0.033, black, 18)
      rod(V(side * 0.167, 0.788, 0.184), V(side * 0.125, 0.817, 0.191), 0.013, black, 18)
      rod(V(side * 0.084, 0.774, 0.267), V(side * 0.158, 0.784, 0.256), 0.009, black, 20)
      let controls: [(Float, Float, Float, V)] = [
        (0.108, 0.814, 0.0075, V(0.72, 0.048, 0.019)),
        (0.123, 0.780, 0.0075, V(0.085, 0.31, 0.55)),
        (0.108, 0.746, 0.0075, V(0.56, 0.43, 0.09)),
        (0.089, 0.730, 0.012, V(0.032, 0.036, 0.043)),
        (0.089, 0.836, 0.0035, steel),
      ]
      for (position, y, radius, rgb) in controls {
        let x = side * position
        rod(V(x, y, 0.195), V(x, y, 0.213), radius, rgb, 19)
        let hub = V(x, y, 0.192)
        for index in 0..<8 {
          let angle = Float(index) * .pi / 4
          let next = Float(index + 1) * .pi / 4
          let first = V(x + radius * cos(angle), y + radius * sin(angle), 0.195)
          let second = V(x + radius * cos(next), y + radius * sin(next), 0.195)
          for point in [hub, second, first] {
            data.append(Q(point, 19))
            data.append(Q(V(0, 0, -1), group))
            data.append(Q(rgb, 0))
          }
        }
      }
    }
  }

  mutating func car() {
    group = 1
    box(V(0, 0.085, -0.41), V(1.54, 0.067, 3.10), black)
    shell(
      [
        Q(-2.18, 0.30, 0.08, 0.10), Q(-1.32, 0.42, 0.33, 0.30), Q(-0.74, 0.45, 0.43, 0.36),
        Q(0.28, 0.43, 0.38, 0.32), Q(0.95, 0.405, 0.28, 0.24), Q(1.85, 0.34, 0.16, 0.13),
        Q(2.64, 0.20, 0.083, 0.074), Q(2.73, 0.19, 0.01, 0.01),
      ], paint)
    shell(
      [
        Q(-2.16, 0.45, 0.04, 0.05), Q(-1.5, 0.59, 0.12, 0.16), Q(-0.79, 0.72, 0.22, 0.35),
        Q(-0.55, 0.80, 0.16, 0.34), Q(-0.48, 0.80, 0.12, 0.30),
      ], paint)
    shell(
      [Q(-0.51, 0.994, 0.12, 0.107), Q(-0.45, 0.994, 0.113, 0.10), Q(-0.44, 0.994, 0.001, 0.001)],
      black, 0)
    box(V(0, 0.69, 0), V(0.49, 0.132, 0.82), black)
    // Helmet shell and reflective visor
    shell(
      [
        Q(-0.355, 0.868, 0.01, 0.02), Q(-0.31, 0.87, 0.123, 0.13), Q(-0.21, 0.865, 0.159, 0.17),
        Q(-0.084, 0.859, 0.13, 0.14), Q(-0.027, 0.84, 0.014, 0.018),
      ], paint, 21)
    shell(
      [
        Q(-0.216, 0.893, 0.16, 0.053), Q(-0.10, 0.893, 0.15, 0.066), Q(-0.038, 0.893, 0.106, 0.06),
        Q(-0.013, 0.893, 0.055, 0.052), Q(-0.003, 0.893, 0.00001, 0.00001),
      ], black, 3)
    steering()
    for s: Float in [-1, 1] {
      shell(
        [
          Q(-1.58, 0.265, 0.09, 0.10), Q(-1.01, 0.29, 0.235, 0.155), Q(-0.44, 0.352, 0.32, 0.217),
          Q(0.21, 0.422, 0.34, 0.205), Q(0.41, 0.46, 0.295, 0.146), Q(0.44, 0.465, 0.012, 0.015),
        ], paint, 1, 0.422 * s)
      shell(
        [Q(0.36, 0.47, 0.24, 0.10), Q(0.445, 0.465, 0.266, 0.086), Q(0.45, 0.465, 0.002, 0.003)],
        black, 0, 0.419 * s)
      rod(V(s * 0.27, 0.71, -0.39), V(s * 0.285, 0.989, -0.10), 0.025, black, 16)
      let segments = 22
      let sides = 12
      func haloPoint(_ segment: Int, _ side: Int) -> (V, V) {
        let arc = Float(segment) * .pi / (2 * Float(segments))
        let angle = Float(side) * 2 * .pi / Float(sides)
        let centre = V(s * 0.285 * cos(arc), 0.989 - 0.033 * sin(arc), -0.10 + 0.60 * sin(arc))
        let radial = simd_normalize(V(s * 0.60 * cos(arc), 0, 0.285 * sin(arc)))
        let normal = radial * cos(angle) + V(0, sin(angle), 0)
        return (centre + radial * (0.024 * cos(angle)) + V(0, 0.015 * sin(angle), 0), normal)
      }
      for segment in 0..<segments {
        for side in 0..<sides {
          let (a, na) = haloPoint(segment, side)
          let (b, nb) = haloPoint(segment + 1, side)
          let (c, nc) = haloPoint(segment + 1, side + 1)
          let (d, nd) = haloPoint(segment, side + 1)
          quad(a, b, c, d, black, 16, normals: [na, nb, nc, nd])
        }
      }
      rod(V(0.27 * s, 0.65, 0.51), V(0.533 * s, 0.765, 0.46), 0.013, black, 16)
      shell(
        [
          Q(0.410, 0.779, 0.088, 0.027), Q(0.432, 0.778, 0.096, 0.036),
          Q(0.481, 0.776, 0.081, 0.033), Q(0.530, 0.770, 0.013, 0.009),
        ], paint, 1, 0.557 * s)
      shell(
        [
          Q(0.402, 0.779, 0.001, 0.001), Q(0.407, 0.779, 0.077, 0.023),
          Q(0.412, 0.779, 0.085, 0.026), Q(0.417, 0.779, 0.086, 0.027),
        ], black, 17, 0.557 * s)
      box(V(s * 0.956, 0.168, 2.44), V(0.029, 0.213, 0.56), paint, 1)
      box(V(s * 0.555, 0.72, -2.16), V(0.041, 0.45, 0.47), paint, 1)
      rod(V(s * 0.19, 0.22, -1.85), V(s * 0.19, 0.78, -2.11), 0.026, black)
      box(V(s * 0.759, 0.143, -0.32), V(0.025, 0.101, 1.91), black)
      wheel(s, 1.745)
      wheel(s, -1.805)
    }
    rod(V(0, 0.65, 0.54), V(0, 0.954, 0.50), 0.023, black, 16)
    for i in 0..<4 {
      let j = Float(i)
      box(
        V(0, 0.083 + 0.045 * j, 2.68 - 0.131 * j), V(1.92, 0.031, 0.17), i == 2 ? paint : black,
        i == 2 ? 1 : 0)
    }
    box(V(0, 0.80, -2.084), V(1.11, 0.086, 0.31), black)
    box(V(0, 0.913, -2.265), V(1.135, 0.106, 0.135), paint, 1)
    box(V(0, 0.29, -2.27), V(0.107, 0.131, 0.031), V(1, 0.005, 0), 7)
    for i in -4...4 { box(V(Float(i) * 0.135, 0.169, -2.05), V(0.012, 0.145, 0.45), black) }
  }
  mutating func track() {
    group = 0
    // Tiny incandescent streaks leave the floor only while the suspension is loaded.
    for i in 0..<18 {
      let x = Float(i) * 0.01
      quad(V(x, 0, 0), V(x, 0.008, 0), V(x, 0.008, 0.16), V(x, 0, 0.16), white, 14)
    }
    for i in -60..<84 {
      let a = Float(i) * 5
      let b = a + 5
      for side: Float in [-1, 1] {
        let w = side * 75
        quad(V(0, 0, a), V(w, 0, a), V(w, 0, b), V(0, 0, b), steel, 10)
        func point(_ x: Float, _ y: Float, _ z: Float) -> V { V(x * side, y, z) }
        let edge: Float = side > 0 ? 13 : 15
        quad(point(edge, 0, a), point(edge, 0, b), point(edge, 4, b), point(edge, 4, a), white, 11)
        quad(point(18, 1, a), point(18, 1, b), point(39, 12, b), point(39, 12, a), steel, 12)
        quad(point(16, 12, a), point(16, 12, b), point(39, 14, b), point(39, 14, a), steel, 13)
        quad(point(16, 12, a), point(16, 12, b), point(16, 12.5, b), point(16, 12.5, a), white, 13)
        rod(point(27, 4, a), point(27, 13, a), 0.093, steel, 13)
      }
    }
  }
}

final class Picture {
  private let queue: MTLCommandQueue
  private let exposure: MTLComputePipelineState
  private let light: MTLTexture
  private let accumulated: MTLTexture
  private let pipeline: MTLRenderPipelineState
  private let depth: MTLDepthStencilState
  private let mesh: MTLBuffer
  private let roadCount: Int
  private let carCount: Int
  private let visor: MTLTexture
  private let output: MTLTexture
  private let hdr: Bool
  private let pass = MTLRenderPassDescriptor()
  private let width: Int
  private let height: Int

  init(width: Int, height: Int, hdr: Bool) throws {
    guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else {
      throw NSError(
        domain: "Race", code: 1,
        userInfo: [NSLocalizedDescriptionKey: "Metal is required for the study."])
    }
    visor = try MTKTextureLoader(device: device).newTexture(
      URL: URL(fileURLWithPath: "driver-eyes.jpg"),
      options: [.SRGB: true, .origin: MTKTextureLoader.Origin.topLeft])
    self.queue = queue
    self.width = width
    self.height = height
    self.hdr = hdr
    let lib = try device.makeLibrary(
      source: String(contentsOfFile: "Race.metal", encoding: .utf8), options: nil)
    exposure = try device.makeComputePipelineState(function: lib.makeFunction(name: "exposeRace")!)
    let desc = MTLRenderPipelineDescriptor()
    desc.vertexFunction = lib.makeFunction(name: "projectRace")
    desc.fragmentFunction = lib.makeFunction(name: "shadeRace")
    desc.colorAttachments[0].pixelFormat = .rgba16Float
    desc.depthAttachmentPixelFormat = .depth32Float
    desc.rasterSampleCount = 4
    pipeline = try device.makeRenderPipelineState(descriptor: desc)
    let z = MTLDepthStencilDescriptor()
    z.depthCompareFunction = .less
    z.isDepthWriteEnabled = true
    depth = device.makeDepthStencilState(descriptor: z)!
    let tex = MTLTextureDescriptor.texture2DDescriptor(
      pixelFormat: hdr ? .rgba16Unorm : .bgra8Unorm, width: width, height: height, mipmapped: false)
    tex.usage = .shaderWrite
    tex.storageMode = .shared
    guard let output = device.makeTexture(descriptor: tex) else {
      throw RenderError("Metal could not allocate the output texture for the selected profile.")
    }
    self.output = output
    tex.storageMode = .private
    tex.pixelFormat = .rgba16Float
    tex.usage = [.renderTarget, .shaderRead]
    light = device.makeTexture(descriptor: tex)!
    tex.usage = [.shaderRead, .shaderWrite]
    accumulated = device.makeTexture(descriptor: tex)!
    tex.usage = .renderTarget
    tex.textureType = .type2DMultisample
    tex.sampleCount = 4
    tex.storageMode = .memoryless
    let target = pass.colorAttachments[0]!
    target.texture = device.makeTexture(descriptor: tex)!
    target.resolveTexture = light
    target.storeAction = .multisampleResolve
    target.loadAction = .clear
    tex.pixelFormat = .depth32Float
    pass.depthAttachment.texture = device.makeTexture(descriptor: tex)!
    pass.depthAttachment.loadAction = .clear
    pass.depthAttachment.storeAction = .dontCare
    var g = Geometry()
    g.track()
    roadCount = g.data.count / 3
    g.car()
    carCount = g.data.count / 3 - roadCount
    mesh = device.makeBuffer(bytes: g.data, length: g.data.count * MemoryLayout<Q>.stride)!
  }

  func frame(beat: Int, time: Float, cut: Float, slow: Float) throws -> Data {
    let job = queue.makeCommandBuffer()!
    // Average sub-frame geometry samples in linear light. Stay on this side of a cut.
    let samples = width < 900 ? 1 : (beat == 2 ? 6 : 4)
    for i in 0..<samples {
      let dt = (Float(i) + 0.5) / Float(samples) - 0.5
      let shutter = time >= cut ? max(cut, time + dt / 120) : min(cut - 0.00001, time + dt / 120)
      let e = job.makeRenderCommandEncoder(descriptor: pass)!
      e.setRenderPipelineState(pipeline)
      e.setDepthStencilState(depth)
      var params = Q(Float(beat), max(0, shutter), cut, slow)
      e.setVertexBytes(&params, length: 16, index: 1)
      e.setFragmentTexture(visor, index: 0)
      e.setFragmentBytes(&params, length: 16, index: 1)
      e.setVertexBuffer(mesh, offset: 0, index: 0)
      e.drawPrimitives(
        type: .triangle, vertexStart: 0, vertexCount: 3, instanceCount: 1, baseInstance: 4)
      e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: roadCount)
      e.drawPrimitives(
        type: .triangle, vertexStart: roadCount, vertexCount: carCount, instanceCount: 3,
        baseInstance: 1)
      e.endEncoding()
      let meter = job.makeComputeCommandEncoder()!
      meter.setComputePipelineState(exposure)
      meter.setTexture(light, index: 0)
      meter.setTexture(accumulated, index: 1)
      meter.setTexture(output, index: 2)
      var sample = SIMD4<UInt32>(UInt32(i), UInt32(samples), hdr ? 1 : 0, 0)
      meter.setBytes(&sample, length: MemoryLayout.size(ofValue: sample), index: 0)
      meter.dispatchThreads(
        MTLSize(width: width, height: height, depth: 1),
        threadsPerThreadgroup: MTLSize(width: 16, height: 8, depth: 1))
      meter.endEncoding()
    }
    job.commit()
    job.waitUntilCompleted()
    if let error = job.error { throw error }
    let bytesPerRow = width * (hdr ? 8 : 4)
    var bytes = Data(count: bytesPerRow * height)
    bytes.withUnsafeMutableBytes { b in
      output.getBytes(
        b.baseAddress!, bytesPerRow: bytesPerRow, from: MTLRegionMake2D(0, 0, width, height),
        mipmapLevel: 0)
    }
    return bytes
  }
}
