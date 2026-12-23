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
