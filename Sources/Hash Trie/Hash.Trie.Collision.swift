public import Hash

extension Hash.Trie {

    @usableFromInline
    package struct Collision {

        @usableFromInline
        package let hash: Int

        @usableFromInline
        package var entries: [Entry]

        @inlinable
        package init(hash: Int, entries: [Entry]) {
            self.hash = hash
            self.entries = entries
        }
    }
}

extension Hash.Trie.Collision: Sendable where Key: Sendable, Value: Sendable {}

extension Hash.Trie.Collision {

    @inlinable
    package func entry(for key: Hash.Once<Key>) -> Hash.Trie<Key, Value>.Entry? {
        entries.first { $0.key == key }
    }

    @inlinable
    package mutating func insert(_ entry: Hash.Trie<Key, Value>.Entry) -> Value? {
        guard let index = entries.firstIndex(where: { $0.key == entry.key }) else {
            entries.append(entry)
            return nil
        }
        let present = entries[index]
        entries[index] = .init(key: present.key, value: entry.value)
        return present.value
    }

    @inlinable
    package mutating func modify<R, E: Swift::Error>(
        _ key: Hash.Once<Key>,
        _ body: (inout Hash.Trie<Key, Value>.Entry) throws(E) -> R
    ) throws(E) -> R? {
        guard let index = entries.firstIndex(where: { $0.key == key }) else { return nil }
        return try body(&entries[index])
    }
}

extension Hash.Trie.Collision: Equatable where Value: Equatable {

    @inlinable
    package static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.entries.isTriviallyIdentical(to: rhs.entries)
            || lhs.hash == rhs.hash
                && lhs.entries.count == rhs.entries.count
                && lhs.entries.allSatisfy { rhs.entry(for: $0.key)?.value == $0.value }
    }
}
