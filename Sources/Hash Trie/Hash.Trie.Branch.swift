public import Hash

extension Hash.Trie {

    @usableFromInline
    package struct Branch {

        @usableFromInline
        package var occupied: Bits

        @usableFromInline
        package var children: Bits

        @usableFromInline
        package var count: Int

        @usableFromInline
        package var slots: [Slot]

        @inlinable
        package init() {
            occupied = .none
            children = .none
            count = 0
            slots = []
        }
    }
}

extension Hash.Trie.Branch: Sendable where Key: Sendable, Value: Sendable {}

extension Hash.Trie.Branch: Equatable where Value: Equatable {

    @inlinable
    package static func == (lhs: Self, rhs: Self) -> Bool {
        if lhs.slots.isTriviallyIdentical(to: rhs.slots) { return true }
        guard lhs.count == rhs.count, lhs.occupied == rhs.occupied, lhs.children == rhs.children else { return false }
        for index in lhs.slots.indices {
            switch (lhs.slots[index], rhs.slots[index]) {
            case (.entry(let entry), .entry(let match)):
                guard entry.key == match.key, entry.value == match.value else { return false }

            case (.branch(let branch), .branch(let match)):
                guard branch == match else { return false }

            case (.collision(let collision), .collision(let match)):
                guard collision == match else { return false }

            default:
                return false
            }
        }
        return true
    }
}

extension Hash.Trie.Branch {

    @inlinable
    package init(reserving capacity: Int) {
        self.init()
        slots.reserveCapacity(capacity)
    }

    @inlinable
    package func prefix(_ length: Int) -> Self {
        var result = Self(reserving: length == 0 ? 0 : slots.count)
        var remaining = occupied
        for slot in slots.prefix(length) {
            guard let bit = remaining.pop() else { break }
            result.append(slot, bit: bit)
        }
        return result
    }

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
        if !slot.isEntry { children.pattern |= bit.pattern }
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
        if !slots[rank].isEntry { children.pattern |= bit.pattern }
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
        count -= 1
        if slots[rank].remove(key, at: level + 1) {
            if slots[rank].isEntry { children.pattern &= ~bit.pattern } else { children.pattern |= bit.pattern }
        } else {
            slots.remove(at: rank)
            occupied.pattern ^= bit.pattern
            children.pattern &= ~bit.pattern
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
        if occupied == other.occupied {
            for index in slots.indices {
                switch (slots[index], other.slots[index]) {
                case (.entry(let entry), .entry(let match)):
                    guard entry.key == match.key else { return false }

                case (let slot, let match):
                    guard slot.isSubset(of: match, at: level + 1) else { return false }
                }
            }
            return true
        }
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

extension Hash.Trie.Branch {

    @inlinable
    package var isCollision: Bool {
        guard slots.count == 1, case .collision = slots[0] else { return false }
        return true
    }

    @inlinable
    package func location(of rank: Int) -> Hash.Trie<Key, Value>.Location {
        var location = Hash.Trie<Key, Value>.Location(path: 0, route: 0, offset: 0)
        var remaining = rank
        var branch = self
        var level = 0
        descending: while true {
            let own = branch.slots.count - branch.children.count
            if remaining < own {
                var entries = 0
                for index in branch.slots.indices where branch.slots[index].isEntry {
                    if entries == remaining {
                        location.turn(to: index, at: level)
                        location.place = remaining
                        return location
                    }
                    entries += 1
                }
            }
            remaining -= own
            var child = 0
            for index in branch.slots.indices where !branch.slots[index].isEntry {
                let count = branch.slots[index].count
                guard remaining >= count else {
                    location.turn(to: index, at: level)
                    if !branch.isCollision { location.descend(into: child, at: level) }
                    guard case .branch(let below) = branch.slots[index] else {
                        location.place = remaining
                        return location
                    }
                    branch = below
                    level += 1
                    continue descending
                }
                remaining -= count
                child += 1
            }
            preconditionFailure("position out of bounds")
        }
    }

    @inlinable
    package func location(of key: Hash.Once<Key>) -> Hash.Trie<Key, Value>.Location? {
        var location = Hash.Trie<Key, Value>.Location(path: 0, route: 0, offset: 0)
        var branch = self
        var level = 0
        var routed = 0
        var descended = 122
        while true {
            let bit = Hash.Trie<Key, Value>.Bits(hash: key.hash, level: level)
            guard branch.occupied.contains(bit) else { return nil }
            let index = branch.occupied.rank(of: bit)
            location.route |= UInt128(truncatingIfNeeded: index) &<< routed
            switch branch.slots[index] {
            case .entry(let entry):
                guard entry.key == key else { return nil }
                location.place = index - branch.children.rank(of: bit)
                return location

            case .collision(let collision):
                guard let offset = collision.entries.firstIndex(where: { $0.key == key }) else { return nil }
                if !branch.isCollision {
                    location.path |= UInt128(truncatingIfNeeded: branch.children.rank(of: bit) + 1) &<< descended
                }
                location.place = offset
                return location

            case .branch(let below):
                location.path |= UInt128(truncatingIfNeeded: branch.children.rank(of: bit) + 1) &<< descended
                branch = below
                level += 1
                routed += 5
                descended -= 6
            }
        }
    }

    @inlinable
    package func entry(at location: Hash.Trie<Key, Value>.Location) -> Hash.Trie<Key, Value>.Entry {
        var branch = self
        var route = location.route
        while true {
            switch branch.slots[Int(truncatingIfNeeded: route) & 31] {
            case .entry(let entry): return entry
            case .collision(let collision): return collision.entries[location.place]

            case .branch(let below):
                branch = below
                route &>>= 5
            }
        }
    }

    @inlinable
    package func rank(at location: Hash.Trie<Key, Value>.Location) -> Int {
        var branch = self
        var level = 0
        var rank = 0
        while true {
            let index = location.slot(at: level)
            guard case .entry = branch.slots[index] else {
                rank += branch.slots.count - branch.children.count
                for other in 0..<index where !branch.slots[other].isEntry {
                    rank += branch.slots[other].count
                }
                guard case .branch(let below) = branch.slots[index] else { return rank + location.place }
                branch = below
                level += 1
                continue
            }
            return rank + location.place
        }
    }

    @inlinable
    package func advance(_ location: inout Hash.Trie<Key, Value>.Location, at level: Int) -> Bool {
        let index = location.slot(at: level)
        switch slots[index] {
        case .entry:
            var next = index + 1
            while next < slots.count {
                if slots[next].isEntry {
                    location.turn(to: next, at: level)
                    location.place += 1
                    return true
                }
                next += 1
            }
            return enter(&location, from: 0, child: 0, at: level)

        case .collision(let collision):
            if location.place + 1 < collision.entries.count {
                location.place += 1
                return true
            }
            guard !isCollision else { return false }

        case .branch(let below):
            if below.advance(&location, at: level + 1) { return true }
        }
        return enter(&location, from: index + 1, child: location.child(at: level) + 1, at: level)
    }

    @inlinable
    package func enter(
        _ location: inout Hash.Trie<Key, Value>.Location,
        from start: Int,
        child: Int,
        at level: Int
    ) -> Bool {
        var index = start
        while index < slots.count, slots[index].isEntry { index += 1 }
        guard index < slots.count else { return false }
        location.turn(to: index, at: level)
        location.descend(into: child, at: level)
        location.place = 0
        guard case .branch(let below) = slots[index] else { return true }
        var first = 0
        while first < below.slots.count, !below.slots[first].isEntry { first += 1 }
        guard first < below.slots.count else {
            return below.enter(&location, from: 0, child: 0, at: level + 1)
        }
        location.turn(to: first, at: level + 1)
        return true
    }
}

extension Hash.Trie.Branch {

    @inlinable
    package mutating func take(
        _ key: Hash.Once<Key>,
        at level: Int
    ) -> (key: Hash.Once<Key>, value: Value, offset: Int) {
        let bit = Hash.Trie<Key, Value>.Bits(hash: key.hash, level: level)
        let rank = occupied.rank(of: bit)
        guard !children.contains(bit), case .entry(let entry) = slots[rank] else {
            return slots[rank].take(key, at: level + 1)
        }
        slots.remove(at: rank)
        return (entry.key, entry.value, 0)
    }

    @inlinable
    package mutating func put(_ entry: Hash.Trie<Key, Value>.Entry, at offset: Int, level: Int) {
        let bit = Hash.Trie<Key, Value>.Bits(hash: entry.key.hash, level: level)
        let rank = occupied.rank(of: bit)
        guard children.contains(bit) else { return slots.insert(.entry(entry), at: rank) }
        slots[rank].put(entry, at: offset, level: level + 1)
    }

    @inlinable
    package mutating func discard(_ key: Hash.Once<Key>, at level: Int) {
        let bit = Hash.Trie<Key, Value>.Bits(hash: key.hash, level: level)
        let rank = occupied.rank(of: bit)
        count -= 1
        guard children.contains(bit) else {
            occupied.pattern ^= bit.pattern
            return
        }
        if slots[rank].discard(key, at: level + 1) {
            if slots[rank].isEntry { children.pattern &= ~bit.pattern }
        } else {
            slots.remove(at: rank)
            occupied.pattern ^= bit.pattern
            children.pattern &= ~bit.pattern
        }
    }
}
