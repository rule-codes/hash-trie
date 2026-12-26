public import Hash

extension Hash.Trie {

    @usableFromInline
    package struct Selection {

        @usableFromInline
        package let left: Bool

        @usableFromInline
        package let right: Bool

        @usableFromInline
        package let both: Bool

        @inlinable
        package init(left: Bool, right: Bool, both: Bool) {
            self.left = left
            self.right = right
            self.both = both
        }
    }
}

extension Hash.Trie.Selection {

    @inlinable
    package static var union: Self { Self(left: true, right: true, both: true) }

    @inlinable
    package static var intersection: Self { Self(left: false, right: false, both: true) }

    @inlinable
    package static var subtraction: Self { Self(left: true, right: false, both: false) }

    @inlinable
    package static var difference: Self { Self(left: true, right: true, both: false) }

    @inlinable
    package var nests: Bool { both || !right }

    @inlinable
    package func positions(
        _ left: Hash.Trie<Key, Value>.Bits,
        _ right: Hash.Trie<Key, Value>.Bits
    ) -> Hash.Trie<Key, Value>.Bits {
        var kept = left.pattern & right.pattern
        if self.left { kept |= left.pattern }
        if self.right { kept |= right.pattern }
        return .init(pattern: kept)
    }
}

extension Hash.Trie.Selection {

    @inlinable
    package func merge(
        _ left: Hash.Trie<Key, Value>.Collision,
        _ right: Hash.Trie<Key, Value>.Collision
    ) -> [Hash.Trie<Key, Value>.Entry] {
        if left.entries.isTriviallyIdentical(to: right.entries) { return both ? left.entries : [] }
        var merged = left.entries.filter { right.entry(for: $0.key) == nil ? self.left : both }
        if self.right { merged += right.entries.filter { left.entry(for: $0.key) == nil } }
        return nests && merged.count == left.entries.count ? left.entries : merged
    }

    @inlinable
    package func merge(
        _ left: Hash.Trie<Key, Value>.Slot,
        _ right: Hash.Trie<Key, Value>.Slot,
        at level: Int
    ) -> Hash.Trie<Key, Value>.Slot? {
        if case .entry(let present) = left, case .entry(let other) = right, present.key == other.key {
            return both ? left : nil
        }
        if let hash = left.hash, hash == right.hash {
            return .init(merge(.init(hash: hash, entries: left.entries), .init(hash: hash, entries: right.entries)))
        }
        return merge(left.branch(at: level), right.branch(at: level), at: level).slot
    }

    @inlinable
    package func merge(
        _ left: Hash.Trie<Key, Value>.Branch,
        _ right: Hash.Trie<Key, Value>.Branch,
        at level: Int
    ) -> Hash.Trie<Key, Value>.Branch {
        if left.slots.isTriviallyIdentical(to: right.slots) { return both ? left : .init() }
        var remaining = positions(left.occupied, right.occupied)
        var merged: Hash.Trie<Key, Value>.Branch? =
            nests && remaining == left.occupied ? nil : .init(reserving: remaining.count)
        var kept = 0
        while let bit = remaining.pop() {
            let present = left[bit]
            let slot: Hash.Trie<Key, Value>.Slot? =
                switch (present, right[bit]) {
                case (let left?, let right?): merge(left, right, at: level + 1)
                case (let left, nil): left
                case (nil, let right): right
                }
            if merged == nil {
                if slot?.count == present?.count {
                    kept += 1
                    continue
                }
                merged = left.prefix(kept)
            }
            if let slot { merged?.append(slot, bit: bit) }
        }
        guard let merged else { return left }
        return nests && merged.count == left.count ? left : merged
    }
}
