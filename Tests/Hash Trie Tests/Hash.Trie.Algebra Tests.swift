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

    @Test(arguments: Hashing.allCases, 0..<16 as Range<UInt64>)
    func `each relation agrees with a dictionary`(hashing: Hashing, seed: UInt64) {
        var generator = Threefry.Generator(key: .init(seed: seed))
        let left = Pair(hashing, steps: Int(seed) * 4, &generator)
        let right = Pair(hashing, steps: 60, &generator)
        let common = left.trie.algebra.intersection(right.trie)
        let rest = left.trie.algebra.subtract(right.trie)
        for (first, second) in [
            (left.trie, right.trie), (common, left.trie), (common, right.trie), (left.trie, common),
            (rest, right.trie), (rest, left.trie), (rest, common), (left.trie, left.trie),
        ] {
            let keys = Set(first.map(\.key))
            let others = Set(second.map(\.key))
            #expect(first.algebra.isSubset(of: second) == keys.isSubset(of: others))
            #expect(first.algebra.isDisjoint(with: second) == keys.isDisjoint(with: others))
        }
    }

    @Test(arguments: Hashing.allCases, 0..<16 as Range<UInt64>)
    func `union asks the rule where two values differ`(hashing: Hashing, seed: UInt64) {
        var generator = Threefry.Generator(key: .init(seed: seed))
        let left = Pair(hashing, steps: Int(seed) * 12, &generator)
        var right = Pair(hashing, steps: 90, &generator)
        if seed.isMultiple(of: 2) {
            right = left
            for _ in 0..<seed { _ = right.step(hashing, &generator) }
        }
        var asked: [Int] = []
        let merged = left.trie.algebra.union(right.trie) { key, left, right in
            asked.append(key.id)
            return left * 10 + right
        }
        let differing = left.model.filter { right.model[$0.key, default: $0.value] != $0.value }
        let model = left.model.merging(right.model) { $0 == $1 ? $0 : $0 * 10 + $1 }
        #expect(Pair(trie: merged, model: model).holds)
        #expect(asked.sorted() == differing.keys.map(\.id).sorted())
    }

    @Test
    func `union gives the error of its rule`() {
        struct Refusal: Swift.Error {}
        var left = Hash.Trie<Int, Int>()
        left.insert(key: 1, value: 1)
        var right = left
        right.insert(key: 1, value: 2)
        #expect(throws: Refusal.self) {
            try left.algebra.union(right) { _, _, _ throws(Refusal) in throw Refusal() }
        }
    }

    @Test
    func `each relation and a union with a rule skip what two copies share`() {
        let comparisons = Comparisons()
        var trie = Hash.Trie<Key, Int>()
        for id in 0..<1_000 { trie.insert(key: Hashing.spread.key(id, comparisons: comparisons), value: id) }
        var copy = trie
        copy.insert(key: Hashing.spread.key(500), value: 0)
        copy.insert(key: Hashing.spread.key(1_000), value: 0)
        comparisons.count = 0
        #expect(trie.algebra.isSubset(of: copy))
        #expect(!trie.algebra.isDisjoint(with: copy))
        #expect(trie.algebra.union(copy) { _, left, right in left + right }[Hashing.spread.key(500)] == 500)
        #expect(comparisons.count < 384)
    }
}
