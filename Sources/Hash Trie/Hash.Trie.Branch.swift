public import Hash

extension Hash.Trie {

    @usableFromInline
    package struct Branch {

        @usableFromInline
        package var occupied: Bits

        @usableFromInline
        package var count: Int

        @usableFromInline
        package var slots: [Slot]

        @inlinable
        package init() {
            occupied = .none
            count = 0
            slots = []
        }
    }
}

extension Hash.Trie.Branch: Sendable where Key: Sendable, Value: Sendable {}

extension Hash.Trie.Branch: Equatable where Value: Equatable {}

extension Hash.Trie.Branch {

    @inlinable
    package init(_ slot: Hash.Trie<Key, Value>.Slot, bit: Hash.Trie<Key, Value>.Bits) {
        self.init()
        append(slot, bit: bit)
    }

    @inlinable
    package subscript(bit: Hash.Trie<Key, Value>.Bits) -> Hash.Trie<Key, Value>.Slot? {
        occupied.contains(bit) ? slots[occupied.rank(of: bit)] : nil
    }

    @inlinable
    package var slot: Hash.Trie<Key, Value>.Slot? {
        guard slots.count < 2 else { return .branch(self) }
        return slots.first.map { $0.hash == nil ? .branch(self) : $0 }
    }

    @inlinable
    package func entry(for key: Hash.Once<Key>, at level: Int) -> Hash.Trie<Key, Value>.Entry? {
        switch self[.init(hash: key.hash, level: level)] {
        case .branch(let branch): branch.entry(for: key, at: level + 1)
        case .collision(let collision): collision.entry(for: key)
        case .entry(let entry) where entry.key == key: entry
        case .entry, nil: nil
        }
    }
}

extension Hash.Trie.Branch {

    @inlinable
    package mutating func append(_ slot: Hash.Trie<Key, Value>.Slot, bit: Hash.Trie<Key, Value>.Bits) {
        occupied.pattern |= bit.pattern
        count += slot.count
        slots.append(slot)
    }

    @inlinable
    package mutating func insert(_ entry: Hash.Trie<Key, Value>.Entry, at level: Int) -> Value? {
        let bit = Hash.Trie<Key, Value>.Bits(hash: entry.key.hash, level: level)
        let rank = occupied.rank(of: bit)
        guard occupied.contains(bit) else {
            occupied.pattern |= bit.pattern
            count += 1
            slots.insert(.entry(entry), at: rank)
            return nil
        }
        let replaced = slots[rank].insert(entry, at: level + 1)
        if replaced == nil { count += 1 }
        return replaced
    }

    @inlinable
    package mutating func modify<R, E: Swift::Error>(
        _ key: Hash.Once<Key>,
        at level: Int,
        _ body: (inout Hash.Trie<Key, Value>.Entry) throws(E) -> R
    ) throws(E) -> R? {
        try slots[occupied.rank(of: .init(hash: key.hash, level: level))].modify(key, at: level + 1, body)
    }

    @inlinable
    package mutating func remove(_ key: Hash.Once<Key>, at level: Int) {
        let bit = Hash.Trie<Key, Value>.Bits(hash: key.hash, level: level)
        let rank = occupied.rank(of: bit)
        let slot = exchange(&slots[rank], with: .branch(.init()))
        count -= 1
        if let rest = slot.removing(key, at: level + 1) {
            slots[rank] = rest
        } else {
            slots.remove(at: rank)
            occupied.pattern ^= bit.pattern
        }
    }
}

extension Hash.Trie.Branch {

    @inlinable
    package func isDisjoint(with other: Self, at level: Int) -> Bool {
        if slots.isTriviallyIdentical(to: other.slots) { return count == 0 }
        var common = Hash.Trie<Key, Value>.Selection.intersection.positions(occupied, other.occupied)
        while let bit = common.pop() {
            guard let slot = self[bit], let match = other[bit] else { continue }
            guard slot.isDisjoint(with: match, at: level + 1) else { return false }
        }
        return true
    }

    @inlinable
    package func isSubset(of other: Self, at level: Int) -> Bool {
        if slots.isTriviallyIdentical(to: other.slots) { return true }
        guard count <= other.count else { return false }
        var remaining = occupied
        while let bit = remaining.pop() {
            guard let slot = self[bit], let match = other[bit] else { return false }
            guard slot.isSubset(of: match, at: level + 1) else { return false }
        }
        return true
    }
}

extension Hash.Trie.Branch where Value: Equatable {

    @inlinable
    package func conflicts<E: Swift::Error>(
        with other: Self,
        at level: Int,
        _ body: (Hash.Trie<Key, Value>.Entry, Hash.Trie<Key, Value>.Entry) throws(E) -> Void
    ) throws(E) {
        if slots.isTriviallyIdentical(to: other.slots) { return }
        var common = Hash.Trie<Key, Value>.Selection.intersection.positions(occupied, other.occupied)
        while let bit = common.pop() {
            guard let slot = self[bit], let match = other[bit] else { continue }
            try slot.conflicts(with: match, at: level + 1, body)
        }
    }
}

extension Hash.Trie.Branch {

    @inlinable
    package func visit(depth: Int, _ body: (Hash.Trie<Key, Value>.Node) -> Void) {
        let elements = slots.count(where: \.isEntry)
        body(.init(depth: depth, elements: elements, children: slots.count - elements, isCollision: false))
        for slot in slots {
            switch slot {
            case .entry:
                continue

            case .collision(let collision):
                body(
                    .init(depth: depth + 1, elements: collision.entries.count, children: 0, isCollision: true)
                )

            case .branch(let branch):
                branch.visit(depth: depth + 1, body)
            }
        }
    }
}

extension Hash.Trie.Branch {

    @inlinable
    package func rank(of key: Hash.Once<Key>, at level: Int) -> Int? {
        let bit = Hash.Trie<Key, Value>.Bits(hash: key.hash, level: level)
        guard occupied.contains(bit) else { return nil }
        let index = occupied.rank(of: bit)
        let below: Int?
        switch slots[index] {
        case .entry(let entry):
            return entry.key == key ? slots[..<index].count(where: \.isEntry) : nil

        case .collision(let collision):
            below = collision.entries.firstIndex { $0.key == key }

        case .branch(let branch):
            below = branch.rank(of: key, at: level + 1)
        }
        guard var rank = below else { return nil }
        for (offset, slot) in slots.enumerated() where slot.isEntry || offset < index {
            rank += slot.count
        }
        return rank
    }

    @inlinable
    package func entry(at rank: Int) -> Hash.Trie<Key, Value>.Entry {
        var remaining = rank
        for case .entry(let entry) in slots {
            if remaining == 0 { return entry }
            remaining -= 1
        }
        for slot in slots where !slot.isEntry {
            guard remaining >= slot.count else {
                switch slot {
                case .collision(let collision): return collision.entries[remaining]
                case .branch(let branch): return branch.entry(at: remaining)
                case .entry(let entry): return entry
                }
            }
            remaining -= slot.count
        }
        preconditionFailure("position out of bounds")
    }
}

extension Hash.Trie.Branch {

    @inlinable
    package func compactMap<T, E: Swift::Error>(
        values transform: (Key, Value) throws(E) -> T?
    ) throws(E) -> Hash.Trie<Key, T>.Branch {
        var mapped = [Hash.Trie<Key, T>.Slot?](repeating: nil, count: slots.count)
        for (index, slot) in slots.enumerated() {
            guard case .entry(let entry) = slot else { continue }
            if let value = try transform(entry.key.value, entry.value) {
                mapped[index] = .entry(.init(key: entry.key, value: value))
            }
        }
        for (index, slot) in slots.enumerated() {
            switch slot {
            case .entry:
                continue

            case .collision(let collision):
                var entries: [Hash.Trie<Key, T>.Entry] = []
                for entry in collision.entries {
                    if let value = try transform(entry.key.value, entry.value) {
                        entries.append(.init(key: entry.key, value: value))
                    }
                }
                mapped[index] = .init(entries)

            case .branch(let branch):
                mapped[index] = try branch.compactMap(values: transform).slot
            }
        }
        var result = Hash.Trie<Key, T>.Branch()
        var remaining = occupied
        for slot in mapped {
            guard let bit = remaining.pop() else { break }
            if let slot { result.append(slot, bit: .init(pattern: bit.pattern)) }
        }
        return result
    }
}
