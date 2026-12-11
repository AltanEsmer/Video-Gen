import AppKit
import Metal

// Bake one world-space height map. All camera positions, looks, reflections and shadows
// sample the same terrain so the silhouette survives the transition from lines to light.
final class AlpineScene {
  private let queue: MTLCommandQueue
  private let pipeline: MTLComputePipelineState
  private let heights: MTLTexture
  private let pixels: MTLBuffer
  let width: Int
  let height: Int

  init(width: Int, height: Int) throws {
    guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else {
      throw NSError(
        domain: "Launch", code: 2,
        userInfo: [NSLocalizedDescriptionKey: "This study requires Metal."])
    }
    self.queue = queue
    self.width = width
    self.height = height
    let source = try String(contentsOfFile: "Alpine.metal", encoding: .utf8)
    let library = try device.makeLibrary(source: source, options: nil)
    pipeline = try device.makeComputePipelineState(function: library.makeFunction(name: "expose")!)
    let bake = try device.makeComputePipelineState(function: library.makeFunction(name: "relief")!)
    let map = MTLTextureDescriptor.texture2DDescriptor(
      pixelFormat: .r32Float, width: 4096, height: 4096, mipmapped: false)
    map.usage = [.shaderRead, .shaderWrite]
    map.storageMode = .private
    heights = device.makeTexture(descriptor: map)!
    pixels = device.makeBuffer(length: width * height * 4, options: .storageModeShared)!
    run(bake, width: map.width, height: map.height) { _ in }
  }

  private func run(
    _ state: MTLComputePipelineState, width: Int, height: Int,
    configure: (MTLComputeCommandEncoder) -> Void
  ) {
    let job = queue.makeCommandBuffer()!
    let encoder = job.makeComputeCommandEncoder()!
    encoder.setComputePipelineState(state)
    encoder.setTexture(heights, index: 0)
    configure(encoder)
    encoder.dispatchThreads(
      MTLSize(width: width, height: height, depth: 1),
      threadsPerThreadgroup: MTLSize(width: 16, height: 8, depth: 1))
    encoder.endEncoding()
    job.commit()
    job.waitUntilCompleted()
    precondition(job.status == .completed, job.error?.localizedDescription ?? "Metal failed")
  }

  func frame(_ time: Double, _ look: Look, _ growth: Double) -> CGImage {
    var camera = SIMD4<Float>(Float(width), Float(height), Float(time), Float(growth))
    var treatment: UInt32 = look == .signal ? 1 : (look == .ink ? 2 : 0)
    run(pipeline, width: width, height: height) { encoder in
      encoder.setBuffer(pixels, offset: 0, index: 0)
      encoder.setBytes(&camera, length: MemoryLayout.size(ofValue: camera), index: 1)
      encoder.setBytes(&treatment, length: 4, index: 2)
    }
    let bytes = Data(bytes: pixels.contents(), count: pixels.length)
    return CGImage(
      width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
      bytesPerRow: width * 4, space: space,
      bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
      provider: CGDataProvider(data: bytes as CFData)!, decode: nil, shouldInterpolate: true,
      intent: .defaultIntent)!
  }
}

extension Canvas {
  func landscape(_ t: Double, _ look: Look, outline: Double = 0) {
    let image = alpine.frame(t, look, 1 - outline)
    layer {
      c.translateBy(x: 0, y: 720)
      c.scaleBy(x: 1, y: -1)
      c.interpolationQuality = .high
      c.draw(image, in: CGRect(x: 0, y: 0, width: 1280, height: 720))
    }
  }
}
