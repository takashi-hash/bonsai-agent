import MLX

/// GPU memory held by MLX in this process.
public struct MemoryUsage: Sendable {
    public let activeBytes: Int
    public let peakBytes: Int

    public static func current() -> MemoryUsage {
        MemoryUsage(activeBytes: Memory.activeMemory, peakBytes: Memory.peakMemory)
    }
}
