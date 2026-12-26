extension Hash.Trie {

    public struct Location: Hashable, Sendable, BitwiseCopyable {

        @usableFromInline
        package var path: UInt128

        @usableFromInline
        package var route: UInt128

        @usableFromInline
        package var place: Int

        @inlinable
        package init(path: UInt128, route: UInt128, offset: Int) {
            self.path = path
            self.route = route
            self.place = offset
        }
    }
}

extension Hash.Trie.Location {

    @inlinable
    public var offset: Int { place }

    @inlinable
    public var isEnd: Bool { path == .max }

    public var descents: [Int] {
        guard !isEnd else { return [] }
        var descents: [Int] = []
        var rest = path
        while rest != 0 {
            descents.append(Int(truncatingIfNeeded: rest >> 122) - 1)
            rest <<= 6
        }
        return descents
    }

    @inlinable
    @inline(__always)
    package func slot(at level: Int) -> Int {
        Int(truncatingIfNeeded: route >> (level * 5)) & 31
    }

    @inlinable
    @inline(__always)
    package func child(at level: Int) -> Int {
        Int(truncatingIfNeeded: path >> (122 - level * 6)) & 63 - 1
    }

    @inlinable
    @inline(__always)
    package mutating func turn(to slot: Int, at level: Int) {
        route &= (1 << (level * 5)) &- 1
        route |= UInt128(truncatingIfNeeded: slot) << (level * 5)
        path &= .max << (128 - level * 6)
    }

    @inlinable
    @inline(__always)
    package mutating func descend(into child: Int, at level: Int) {
        path |= UInt128(truncatingIfNeeded: child + 1) << (122 - level * 6)
    }
}

extension Hash.Trie.Location: Comparable {

    @inlinable
    public static func < (lhs: Self, rhs: Self) -> Bool {
        lhs.path == rhs.path ? lhs.place < rhs.place : lhs.path < rhs.path
    }
}
