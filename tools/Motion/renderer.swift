import Foundation
import Metal

let args = CommandLine.arguments
guard args.count == 7, let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else {
    fputs("Requires Metal. Usage: renderer file.metal width height framesPerLoop frameCount firstFrame\n", stderr)
    exit(1)
}
let source = try String(contentsOfFile: args[1], encoding: .utf8)
let library = try device.makeLibrary(source: source, options: nil)
let pipeline = try device.makeComputePipelineState(function: library.makeFunction(name: "render")!)
let width = Int(args[2])!, height = Int(args[3])!, loop = Int(args[4])!
let count = Int(args[5])!, first = Int(args[6])!
let length = width * height * 4
let buffer = device.makeBuffer(length: length, options: .storageModeShared)!
for frame in first ..< first + count {
    try autoreleasepool {
        let cmd = queue.makeCommandBuffer()!
        let encoder = cmd.makeComputeCommandEncoder()!
        var params = SIMD4<Float>(Float(width), Float(height), Float(frame) / Float(loop), 0)
        encoder.setComputePipelineState(pipeline)
        encoder.setBuffer(buffer, offset: 0, index: 0)
        encoder.setBytes(&params, length: 16, index: 1)
        encoder.dispatchThreads(MTLSize(width: width, height: height, depth: 1), threadsPerThreadgroup: MTLSize(width: 16, height: 16, depth: 1))
        encoder.endEncoding()
        cmd.commit()
        cmd.waitUntilCompleted()
        if let error = cmd.error { throw error }
        try FileHandle.standardOutput.write(contentsOf: Data(bytesNoCopy: buffer.contents(), count: length, deallocator: .none))
    }
}
