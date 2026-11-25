/// Random bytes for certificate serials, salts and pairing nonces. Swift's system generator is the
/// kernel's cryptographic one on Apple platforms (arc4random_buf).
enum SecureRandom {
    static func bytes(_ count: Int) -> [UInt8] {
        var generator = SystemRandomNumberGenerator()
        return (0..<count).map { _ in UInt8.random(in: .min ... .max, using: &generator) }
    }
}
