/// One measurement of EngineBenchmark: reading a prompt of one length, then writing.
public struct EngineMeasurement: Sendable {
    public let promptTokens: Int
    public let promptSeconds: Double
    public let generatedTokens: Int
    public let generateSeconds: Double
    public let peakMemoryBytes: Int

    public var promptTokensPerSecond: Double { Double(promptTokens) / promptSeconds }
    public var generateTokensPerSecond: Double { Double(generatedTokens) / generateSeconds }
}
