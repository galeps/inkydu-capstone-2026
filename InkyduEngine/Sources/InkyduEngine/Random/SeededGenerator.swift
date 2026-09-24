/// Injectable, deterministic RNG so tests can assert on specific draws without depending
/// on `SystemRandomNumberGenerator`'s non-determinism. xorshift64*, not cryptographic —
/// this is for reproducible test seeding, not security.
public struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    public init(seed: UInt64) {
        self.state = seed &+ 0x9E37_79B9_7F4A_7C15
    }

    public mutating func next() -> UInt64 {
        state ^= state << 13
        state ^= state >> 7
        state ^= state << 17
        return state
    }
}
