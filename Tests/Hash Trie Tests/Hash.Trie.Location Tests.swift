import Cardinal
import Hash_Trie
import Index
import Ordinal
import Tagged
import Testing

@Suite
struct `Hash.Trie.Location Tests` {

    @Test(arguments: Hashing.allCases)
    func `positions follow the order of iteration`(hashing: Hashing) {
        var trie = Hash.Trie<Key, Int>()
        for id in 0..<200 {
            trie.insert(key: hashing.key(id), value: id)
        }
        var rank: UInt = 0
        for (key, value) in trie {
            let position = Index<Key>(Ordinal(rank))
            #expect(trie.position(of: key) == position)
            #expect(trie[position: position].value == value)
            #expect(!trie.location(of: position).isEnd)
            rank += 1
        }
        #expect(rank == 200)
        #expect(trie.location(of: Index<Key>(Ordinal(rank))).isEnd)
    }

    @Test(arguments: Hashing.allCases)
    func `filter and compactMap keep what a fresh trie holds`(hashing: Hashing) {
        var trie = Hash.Trie<Key, Int>()
        var expected = Hash.Trie<Key, Int>()
        for id in 0..<200 {
            trie.insert(key: hashing.key(id), value: id)
            if id % 7 == 0 { expected.insert(key: hashing.key(id), value: id) }
        }
        #expect(trie.filter { $0.value % 7 == 0 } == expected)
        #expect(trie.compactMap(values: { _, value in value % 7 == 0 ? value : nil }) == expected)
        #expect(trie.filter { _ in true } == trie)
    }

    @Test
    func `a root of equal hashes is one node`() {
        var trie = Hash.Trie<Key, Int>()
        for id in 0..<3 {
            trie.insert(key: Key(id: id, hashValue: 5, comparisons: nil), value: id)
        }
        var nodes: [Hash.Trie<Key, Int>.Node] = []
        trie.visit { nodes.append($0) }
        #expect(nodes.count == 1)
        #expect(nodes.first?.isCollision == true)
        #expect(trie.location(of: 2).descents == [])
        #expect(trie.location(of: 2).offset == 2)
    }

    @Test(arguments: Hashing.allCases)
    func `the visited nodes hold every entry and every node but the root once`(hashing: Hashing) {
        var trie = Hash.Trie<Key, Int>()
        for id in 0..<600 {
            trie.insert(key: hashing.key(id), value: id)
        }
        var nodes: [Hash.Trie<Key, Int>.Node] = []
        trie.visit { nodes.append($0) }
        #expect(nodes.map(\.elements).reduce(0, +) == 600)
        #expect(nodes.map(\.children).reduce(1, +) == nodes.count)
        #expect(nodes.first?.depth == 0)
    }

    @Test(arguments: Hashing.allCases)
    func `a location found by key, by position and by stepping is one`(hashing: Hashing) {
        var trie = Hash.Trie<Key, Int>()
        for id in 0..<600 {
            trie.insert(key: hashing.key(id), value: id)
        }
        for id in stride(from: 0, to: 600, by: 3) {
            trie.remove(key: hashing.key(id))
        }
        var location = trie.location(of: Index<Key>(Ordinal(0)))
        var rank: UInt = 0
        for (key, value) in trie {
            let position = Index<Key>(Ordinal(rank))
            #expect(trie.location(key: key) == location)
            #expect(trie.location(of: position) == location)
            #expect(trie.position(at: location) == position)
            #expect(trie[location: location].value == value)
            let next = trie.location(after: location)
            #expect(location < next)
            location = next
            rank += 1
        }
        #expect(rank == 400)
        #expect(location.isEnd)
        #expect(location == trie.location(of: Index<Key>(Ordinal(rank))))
        #expect(trie.position(at: location) == Index<Key>(Ordinal(rank)))
        #expect(trie.location(key: hashing.key(0)) == nil)
    }

    @Test
    func `a location is bitwise copyable whatever the trie holds`() {
        func require(_: (some BitwiseCopyable).Type) {}
        require(Hash.Trie<Key, [Int]>.Location.self)
    }

    @Test
    func `exchange puts the given key in place of the equal one`() {
        var trie = Hash.Trie<Key, Int>()
        let first = Comparisons()
        let second = Comparisons()
        trie.insert(key: Key(id: 1, hashValue: 1, comparisons: first), value: 1)
        let replaced = trie.exchange(key: Key(id: 1, hashValue: 1, comparisons: second))
        #expect(replaced?.comparisons === first)
        #expect(trie.entry(key: Key(id: 1, hashValue: 1, comparisons: nil))?.key.comparisons === second)
    }
}
