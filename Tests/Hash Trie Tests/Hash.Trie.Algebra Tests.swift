import Hash_Trie
import Testing
import Threefry

@Suite
struct `Hash.Trie.Algebra Tests` {

    @Test(arguments: Hashing.allCases, 0..<16 as Range<UInt64>)
    func `each operation agrees with a dictionary`(hashing: Hashing, seed: UInt64) {
        var generator = Threefry.Generator(key: .init(seed: seed))
        let left = Pair(hashing, steps: Int(seed) * 12, &generator)
        var right = Pair(hashing, steps: 90, &generator)
        if seed.isMultiple(of: 2) {
            right = left
            for _ in 0..<seed { _ = right.step(hashing, &generator) }
        }
        let algebra = left.trie.algebra
        let united = left.model.merging(right.model) { left, _ in left }
        let common = left.model.filter { right.model[$0.key] != nil }
        let rest = left.model.filter { right.model[$0.key] == nil }
        let apart = united.filter { common[$0.key] == nil }
        for (trie, model) in [
            (algebra.union(right.trie), united),
            (algebra.intersection(right.trie), common),
            (algebra.subtract(right.trie), rest),
            (algebra.symmetric.difference(right.trie), apart),
        ] {
            var built = Hash.Trie<Key, Int>()
            for (key, value) in model { built.insert(key: key, value: value) }
            #expect(Pair(trie: trie, model: model).holds)
            #expect(trie == built)
        }
    }

    @Test(arguments: Hashing.allCases)
    func `a result that holds all of the trie is the trie`(hashing: Hashing) {
        var generator = Threefry.Generator(key: .init(seed: 21))
        let trie = Pair(hashing, steps: 100, &generator).trie
        var larger = trie
        larger.insert(key: hashing.key(1_000), value: 0)
        #expect(Nodes(of: larger.algebra.union(trie), notIn: larger).fresh == 0)
        #expect(Nodes(of: trie.algebra.intersection(larger), notIn: trie).fresh == 0)
        #expect(Nodes(of: trie.algebra.subtract(.init()), notIn: trie).fresh == 0)
    }

    @Test
    func `each operation skips what two copies share`() {
        let comparisons = Comparisons()
        var trie = Hash.Trie<Key, Int>()
        for id in 0..<1_000 { trie.insert(key: Hashing.spread.key(id, comparisons: comparisons), value: id) }
        var copy = trie
        copy.insert(key: Hashing.spread.key(1_000), value: 0)
        copy.remove(key: Hashing.spread.key(500))
        comparisons.count = 0
        #expect(trie.algebra.union(copy).count == 1_001)
        #expect(trie.algebra.intersection(copy).count == 999)
        #expect(trie.algebra.subtract(copy).count == 1)
        #expect(trie.algebra.symmetric.difference(copy).count == 2)
        #expect(comparisons.count < 512)
    }
}
