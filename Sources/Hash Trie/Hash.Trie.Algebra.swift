public import Hash

extension Hash.Trie {

    @inlinable
    public var algebra: Algebra { Algebra(self) }

    public struct Algebra {

        @usableFromInline
        let trie: Hash.Trie<Key, Value>

        @inlinable
        init(_ trie: Hash.Trie<Key, Value>) {
            self.trie = trie
        }
    }
}

extension Hash.Trie.Algebra: Sendable where Key: Sendable, Value: Sendable {}

extension Hash.Trie.Algebra {

    @inlinable
    public var symmetric: Symmetric { Symmetric(trie) }

    @inlinable
    public func union(_ other: Hash.Trie<Key, Value>) -> Hash.Trie<Key, Value> {
        .init(root: Hash.Trie<Key, Value>.Selection.union.merge(trie.root, other.root, at: 0))
    }

    @inlinable
    public func intersection(_ other: Hash.Trie<Key, Value>) -> Hash.Trie<Key, Value> {
        .init(root: Hash.Trie<Key, Value>.Selection.intersection.merge(trie.root, other.root, at: 0))
    }

    @inlinable
    public func subtract(_ other: Hash.Trie<Key, Value>) -> Hash.Trie<Key, Value> {
        .init(root: Hash.Trie<Key, Value>.Selection.subtraction.merge(trie.root, other.root, at: 0))
    }
}

extension Hash.Trie.Algebra {

    @inlinable
    public func isDisjoint(with other: Hash.Trie<Key, Value>) -> Bool {
        trie.root.isDisjoint(with: other.root, at: 0)
    }

    @inlinable
    public func isSubset(of other: Hash.Trie<Key, Value>) -> Bool {
        trie.root.isSubset(of: other.root, at: 0)
    }
}

extension Hash.Trie.Algebra where Value: Equatable {

    @inlinable
    public func union<E: Swift::Error>(
        _ other: Hash.Trie<Key, Value>,
        resolving rule: (Key, Value, Value) throws(E) -> Value
    ) throws(E) -> Hash.Trie<Key, Value> {
        var merged = union(other)
        try trie.root.conflicts(with: other.root, at: 0) {
            (left: Hash.Trie<Key, Value>.Entry, right: Hash.Trie<Key, Value>.Entry) throws(E) in
            let value = try rule(left.key.value, left.value, right.value)
            merged.root.modify(left.key, at: 0) { $0.value = value }
        }
        return merged
    }
}

extension Hash.Trie.Algebra: Swift.Equatable where Key: Swift.Equatable, Value: Swift.Equatable {}
extension Hash.Trie.Algebra: Swift.Hashable where Key: Swift.Hashable, Value: Swift.Hashable {}
