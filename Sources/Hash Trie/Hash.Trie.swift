public import Cardinal
public import Hash
public import Index
public import Ordinal
public import Tagged

extension Hash {

    public struct Trie<Key: Swift::Hashable, Value> {

        @usableFromInline
        package var root: Branch

        @inlinable
        public init() {
            root = Branch()
        }

        @inlinable
        package init(root: Branch) {
            self.root = root
        }
    }
}

extension Hash.Trie: Sendable where Key: Sendable, Value: Sendable {}

extension Hash.Trie {

    @inlinable
    public var count: Tagged<Key, Cardinal> { Tagged(Cardinal(UInt(root.count))) }

    @inlinable
    public var isEmpty: Bool { root.count == 0 }

    @inlinable
    public func contains(key: Key) -> Bool {
        root.entry(for: Hash.Once(key), at: 0) != nil
    }

    @inlinable
    public subscript(key: Key) -> Value? {
        get {
            root.entry(for: Hash.Once(key), at: 0)?.value
        }
        @inline(__always)
        _modify {
            var value: Value? = nil
            var offset: Int32 = -1
            var held = key
            do {
                let key = Hash.Once(key)
                if root.entry(for: key, at: 0) != nil {
                    let taken = root.take(key, at: 0)
                    held = taken.key.value
                    value = taken.value
                    offset = Int32(truncatingIfNeeded: taken.offset)
                }
            }
            defer {
                if let value {
                    if offset < 0 {
                        _ = root.insert(Entry(key: Hash.Once(held), value: value), at: 0)
                    } else {
                        root.put(Entry(key: Hash.Once(held), value: value), at: Int(offset), level: 0)
                    }
                } else if offset >= 0 {
                    root.discard(Hash.Once(held), at: 0)
                }
            }
            yield &value
        }
    }

    @inlinable
    public subscript(key: Key, default defaultValue: @autoclosure () -> Value) -> Value {
        get {
            root.entry(for: Hash.Once(key), at: 0)?.value ?? defaultValue()
        }
        @inline(__always)
        _modify {
            let key = Hash.Once(key)
            if root.entry(for: key, at: 0) == nil {
                _ = root.insert(Entry(key: key, value: defaultValue()), at: 0)
            }
            let (held, taken, offset) = root.take(key, at: 0)
            var value = consume taken
            defer { root.put(Entry(key: held, value: value), at: offset, level: 0) }
            yield &value
        }
    }

    @inlinable
    public func entry(key: Key) -> (key: Key, value: Value)? {
        root.entry(for: Hash.Once(key), at: 0).map { ($0.key.value, $0.value) }
    }
}

extension Hash.Trie {

    @inlinable
    @discardableResult
    public mutating func insert(key: Key, value: Value) -> Value? {
        root.insert(Entry(key: Hash.Once(key), value: value), at: 0)
    }

    @inlinable
    @discardableResult
    public mutating func remove(key: Key) -> Value? {
        let key = Hash.Once(key)
        guard let entry = root.entry(for: key, at: 0) else { return nil }
        root.remove(key, at: 0)
        return entry.value
    }

    @inlinable
    @discardableResult
    public mutating func exchange(key: Key) -> Key? {
        let key = Hash.Once(key)
        guard root.entry(for: key, at: 0) != nil else { return nil }
        return root.modify(key, at: 0) { entry in
            let replaced = entry.key.value
            entry = Entry(key: key, value: entry.value)
            return replaced
        }
    }

    @inlinable
    public mutating func modify<R, E: Swift::Error>(
        key: Key,
        _ body: (inout Value) throws(E) -> R
    ) throws(E) -> R? {
        let key = Hash.Once(key)
        guard root.entry(for: key, at: 0) != nil else { return nil }
        return try root.modify(key, at: 0) { (entry: inout Entry) throws(E) -> R in
            try body(&entry.value)
        }
    }
}

extension Hash.Trie: Equatable where Value: Equatable {

    @inlinable
    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.root == rhs.root
    }
}

extension Hash.Trie: Hashable where Value: Swift::Hashable {

    @inlinable
    public func hash(into hasher: inout Hasher) {
        var combined = 0
        for (key, value) in self {
            var element = Hasher()
            element.combine(key)
            element.combine(value)
            combined ^= element.finalize()
        }
        hasher.combine(root.count)
        hasher.combine(combined)
    }
}

extension Hash.Trie: Swift::Sequence {

    @inlinable
    public var underestimatedCount: Int { root.count }

    @inlinable
    public func makeIterator() -> Iterator {
        Iterator(root)
    }
}

extension Hash.Trie {

    @inlinable
    public func position(of key: Key) -> Index<Key>? {
        root.rank(of: Hash.Once(key), at: 0).map { Tagged(Ordinal(UInt($0))) }
    }

    @inlinable
    public subscript(position position: Index<Key>) -> (key: Key, value: Value) {
        let rank = Int(bitPattern: position)
        precondition(rank >= 0 && rank < root.count, "position out of bounds")
        let entry = root.entry(at: rank)
        return (entry.key.value, entry.value)
    }
}

extension Hash.Trie {

    @inlinable
    public func filter<E: Swift::Error>(
        _ isIncluded: ((key: Key, value: Value)) throws(E) -> Bool
    ) throws(E) -> Self {
        let kept = try compactMap(values: { (key: Key, value: Value) throws(E) -> Value? in
            try isIncluded((key, value)) ? value : nil
        })
        return kept.root.count == root.count ? self : kept
    }

    @inlinable
    public func compactMap<T, E: Swift::Error>(
        values transform: (Key, Value) throws(E) -> T?
    ) throws(E) -> Hash.Trie<Key, T> {
        .init(root: try root.compactMap(values: transform))
    }
}

extension Hash.Trie {

    @inlinable
    public func location(of position: Index<Key>) -> Location {
        let rank = Int(bitPattern: position)
        precondition(rank >= 0 && rank <= root.count, "position out of bounds")
        guard rank < root.count else { return end }
        return root.location(of: rank)
    }

    @inlinable
    public func location(key: Key) -> Location? {
        root.location(of: Hash.Once(key))
    }

    @inlinable
    public func location(after location: Location) -> Location {
        precondition(!location.isEnd, "location out of bounds")
        var next = location
        return root.advance(&next, at: 0) ? next : end
    }

    @inlinable
    public func position(at location: Location) -> Index<Key> {
        let rank = location.isEnd ? root.count : root.rank(at: location)
        return Tagged(Ordinal(UInt(rank)))
    }

    @inlinable
    public subscript(location location: Location) -> (key: Key, value: Value) {
        precondition(!location.isEnd, "location out of bounds")
        let entry = root.entry(at: location)
        return (entry.key.value, entry.value)
    }

    @inlinable
    package var end: Location {
        Location(path: .max, route: 0, offset: root.children.count)
    }
}
