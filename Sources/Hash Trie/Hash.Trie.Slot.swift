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
    package consuming func removing(_ key: Hash.Once<Key>, at level: Int) -> Self? {
        switch consume self {
        case .entry:
            return nil

        case .collision(let collision):
            return Self(collision.entries.filter { $0.key != key })

        case .branch(var branch):
            branch.remove(key, at: level)
            return branch.slot
        }
    }
}
