public import Hash

extension Hash.Trie {

    @usableFromInline
    package struct Bits: Equatable, Sendable {

        @usableFromInline
        package var pattern: UInt32

        @inlinable
        package init(pattern: UInt32) {
            self.pattern = pattern
        }
    }
}

extension Hash.Trie.Bits {

    @inlinable
    package static var width: Int { 5 }

    @inlinable
    package static var none: Self { Self(pattern: 0) }

    @inlinable
    package init(hash: Int, level: Int) {
        let position = UInt(bitPattern: hash) >> (level * Self.width) & 31
        self.init(pattern: 1 << UInt32(position))
    }

    @inlinable
    package var count: Int { pattern.nonzeroBitCount }

    @inlinable
    package func contains(_ bit: Self) -> Bool { pattern & bit.pattern != 0 }

    @inlinable
    package func rank(of bit: Self) -> Int { (pattern & (bit.pattern &- 1)).nonzeroBitCount }

    @inlinable
    package mutating func pop() -> Self? {
        guard pattern != 0 else { return nil }
        let lowest = pattern & (0 &- pattern)
        pattern ^= lowest
        return Self(pattern: lowest)
    }
}
