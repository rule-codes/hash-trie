public import Hash

extension Hash.Trie.Algebra {

    public struct Symmetric {

        @usableFromInline
        let trie: Hash.Trie<Key, Value>

        @inlinable
        init(_ trie: Hash.Trie<Key, Value>) {
            self.trie = trie
        }
    }
}

extension Hash.Trie.Algebra.Symmetric: Sendable where Key: Sendable, Value: Sendable {}

extension Hash.Trie.Algebra.Symmetric {

    @inlinable
    public func difference(_ other: Hash.Trie<Key, Value>) -> Hash.Trie<Key, Value> {
        .init(root: Hash.Trie<Key, Value>.Selection.difference.merge(trie.root, other.root, at: 0))
    }
}

extension Hash.Trie.Algebra.Symmetric: Swift.Equatable where Key: Swift.Equatable, Value: Swift.Equatable {}
extension Hash.Trie.Algebra.Symmetric: Swift.Hashable where Key: Swift.Hashable, Value: Swift.Hashable {}
