public import Hash

extension Hash.Trie {

    @usableFromInline
    package enum Slot {
        case entry(Entry)
        case collision(Collision)
        case branch(Branch)
    }
}

extension Hash.Trie.Slot: Sendable where Key: Sendable, Value: Sendable {}

extension Hash.Trie.Slot: Equatable where Value: Equatable {}

extension Hash.Trie.Slot {

    @inlinable
    package init?(_ entries: [Hash.Trie<Key, Value>.Entry]) {
        guard let first = entries.first else { return nil }
        self = entries.count == 1 ? .entry(first) : .collision(.init(hash: first.key.hash, entries: entries))
    }

    @inlinable
    package var count: Int {
        switch self {
        case .entry: 1
        case .collision(let collision): collision.entries.count
        case .branch(let branch): branch.count
        }
    }

    @inlinable
    package var hash: Int? {
        switch self {
        case .entry(let entry): entry.key.hash
        case .collision(let collision): collision.hash
        case .branch: nil
        }
    }

    @inlinable
    package var entries: [Hash.Trie<Key, Value>.Entry] {
        switch self {
        case .entry(let entry): [entry]
        case .collision(let collision): collision.entries
        case .branch: []
        }
    }

    @inlinable
    package func branch(at level: Int) -> Hash.Trie<Key, Value>.Branch {
        switch self {
        case .entry(let entry): .init(self, bit: .init(hash: entry.key.hash, level: level))
        case .collision(let collision): .init(self, bit: .init(hash: collision.hash, level: level))
        case .branch(let branch): branch
        }
    }
}

extension Hash.Trie.Slot {

    @inlinable
    package mutating func insert(_ entry: Hash.Trie<Key, Value>.Entry, at level: Int) -> Value? {
        let taken = exchange(&self, with: .branch(.init()))
        switch consume taken {
        case .branch(var branch):
            let replaced = branch.insert(entry, at: level)
            self = .branch(branch)
            return replaced

        case .entry(let present) where present.key == entry.key:
            self = .entry(.init(key: present.key, value: entry.value))
            return present.value

        case .collision(var collision) where collision.hash == entry.key.hash:
            let replaced = collision.insert(entry)
            self = .collision(collision)
            return replaced

        case .entry(let present) where present.key.hash == entry.key.hash:
            self = .collision(.init(hash: entry.key.hash, entries: [present, entry]))
            return nil

        case let other:
            self = .branch(
                Hash.Trie<Key, Value>.Selection.union.merge(
                    other.branch(at: level),
                    Self.entry(entry).branch(at: level),
                    at: level
                )
            )
            return nil
        }
    }

    @inlinable
    package mutating func modify<R, E: Swift::Error>(
        _ key: Hash.Once<Key>,
        at level: Int,
        _ body: (inout Hash.Trie<Key, Value>.Entry) throws(E) -> R
    ) throws(E) -> R? {
        let taken = exchange(&self, with: .branch(.init()))
        switch consume taken {
        case .entry(var entry):
            defer { self = .entry(entry) }
            return try body(&entry)

        case .collision(var collision):
            defer { self = .collision(collision) }
            return try collision.modify(key, body)

        case .branch(var branch):
            defer { self = .branch(branch) }
            return try branch.modify(key, at: level, body)
        }
    }

    @inlinable
    package mutating func remove(_ key: Hash.Once<Key>, at level: Int) -> Bool {
        let taken = exchange(&self, with: .branch(.init()))
        switch consume taken {
        case .entry:
            return false

        case .collision(let collision):
            guard let rest = Self(collision.entries.filter { $0.key != key }) else { return false }
            self = rest

        case .branch(var branch):
            branch.remove(key, at: level)
            guard let rest = branch.slot else { return false }
            self = rest
        }
        return true
    }
}

extension Hash.Trie.Slot {

    @inlinable
    package func entry(for key: Hash.Once<Key>) -> Hash.Trie<Key, Value>.Entry? {
        entries.first { $0.key == key }
    }

    @inlinable
    package func isDisjoint(with other: Self, at level: Int) -> Bool {
        if case .entry(let left) = self, case .entry(let right) = other { return left.key != right.key }
        if let hash, let known = other.hash {
            return hash != known || entries.allSatisfy { other.entry(for: $0.key) == nil }
        }
        return branch(at: level).isDisjoint(with: other.branch(at: level), at: level)
    }

    @inlinable
    package func isSubset(of other: Self, at level: Int) -> Bool {
        if case .entry(let left) = self, case .entry(let right) = other { return left.key == right.key }
        if let known = other.hash {
            return hash == known && entries.allSatisfy { other.entry(for: $0.key) != nil }
        }
        return branch(at: level).isSubset(of: other.branch(at: level), at: level)
    }
}

extension Hash.Trie.Slot where Value: Equatable {

    @inlinable
    package func conflicts<E: Swift::Error>(
        with other: Self,
        at level: Int,
        _ body: (Hash.Trie<Key, Value>.Entry, Hash.Trie<Key, Value>.Entry) throws(E) -> Void
    ) throws(E) {
        guard let hash, let known = other.hash else {
            return try branch(at: level).conflicts(with: other.branch(at: level), at: level, body)
        }
        let entries = entries
        guard hash == known, !entries.isTriviallyIdentical(to: other.entries) else { return }
        for entry in entries {
            if let match = other.entry(for: entry.key), match.value != entry.value { try body(entry, match) }
        }
    }
}

extension Hash.Trie.Slot {

    @inlinable
    package var isEntry: Bool {
        if case .entry = self { true } else { false }
    }
}

extension Hash.Trie.Slot {

    @inlinable
    package mutating func take(
        _ key: Hash.Once<Key>,
        at level: Int
    ) -> (key: Hash.Once<Key>, value: Value, offset: Int) {
        let taken = exchange(&self, with: .branch(.init()))
        switch consume taken {
        case .entry:
            preconditionFailure("A branch takes its own entries")

        case .collision(var collision):
            defer { self = .collision(collision) }
            guard let offset = collision.entries.firstIndex(where: { $0.key == key }) else {
                preconditionFailure("The key is in the trie")
            }
            let entry = collision.entries.remove(at: offset)
            return (entry.key, entry.value, offset)

        case .branch(var branch):
            defer { self = .branch(branch) }
            return branch.take(key, at: level)
        }
    }

    @inlinable
    package mutating func put(_ entry: Hash.Trie<Key, Value>.Entry, at offset: Int, level: Int) {
        let taken = exchange(&self, with: .branch(.init()))
        switch consume taken {
        case .entry:
            preconditionFailure("A branch puts its own entries")

        case .collision(var collision):
            collision.entries.insert(entry, at: offset)
            self = .collision(collision)

        case .branch(var branch):
            branch.put(entry, at: offset, level: level)
            self = .branch(branch)
        }
    }

    @inlinable
    package mutating func discard(_ key: Hash.Once<Key>, at level: Int) -> Bool {
        let taken = exchange(&self, with: .branch(.init()))
        switch consume taken {
        case .entry:
            return false

        case .collision(let collision):
            guard let rest = Self(collision.entries) else { return false }
            self = rest

        case .branch(var branch):
            branch.discard(key, at: level)
            guard let rest = branch.slot else { return false }
            self = rest
        }
        return true
    }
}
