import Metal

/// One versioned reflection boundary for the renderers' constant-buffer ABI checks.
enum HUDMetalReflection {
    enum Stage { case vertex, fragment }
    struct Buffer {
        let index: Int
        let byteCount: Int
        let structure: MTLStructType?
    }

    static var options: MTLPipelineOption {
        if #available(macOS 13.0, *) { return .bindingInfo }
        return legacyOptions
    }

    static func buffers(_ reflection: MTLRenderPipelineReflection, stage: Stage) -> [Buffer] {
        if #available(macOS 13.0, *) {
            let bindings = stage == .vertex ? reflection.vertexBindings : reflection.fragmentBindings
            return bindings.compactMap { binding in
                guard let buffer = binding as? MTLBufferBinding else { return nil }
                return Buffer(index: buffer.index, byteCount: buffer.bufferDataSize,
                              structure: buffer.bufferStructType)
            }
        }
        return legacyBuffers(reflection, stage: stage)
    }

    @available(macOS, introduced: 10.15, deprecated: 13.0)
    private static var legacyOptions: MTLPipelineOption { .argumentInfo }

    @available(macOS, introduced: 10.15, deprecated: 13.0)
    private static func legacyBuffers(_ reflection: MTLRenderPipelineReflection, stage: Stage) -> [Buffer] {
        let arguments = stage == .vertex ? reflection.vertexArguments : reflection.fragmentArguments
        return (arguments ?? []).filter { $0.type == .buffer }.map {
            Buffer(index: $0.index, byteCount: $0.bufferDataSize, structure: $0.bufferStructType)
        }
    }
}
