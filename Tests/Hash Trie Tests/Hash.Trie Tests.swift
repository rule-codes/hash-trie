import Hash_Trie
import Testing
import Threefry

@Suite
struct `Hash.Trie Tests` {

    @Test
    func `an empty trie holds nothing`() {
        let trie = Hash.Trie<String, Int>()
        #expect(trie.isEmpty)
        #expect(trie.count == 0)
        #expect(trie["a"] == nil)
        #expect(!trie.contains(key: "a"))
    }

    @Test
    func `insert gives the value it replaced and remove the value it took`() {
        var trie = Hash.Trie<String, Int>()
        #expect(trie.insert(key: "a", value: 1) == nil)
        #expect(trie.insert(key: "a", value: 2) == 1)
        #expect(trie.contains(key: "a"))
        #expect(trie.remove(key: "b") == nil)
        #expect(trie.remove(key: "a") == 2)
        #expect(trie.isEmpty)
    }

    @Test
    func `a value that is nil is still held`() {
        var trie = Hash.Trie<Int, Int?>()
        trie.insert(key: 1, value: nil)
        trie.insert(key: 1, value: nil)
        #expect(trie.count == 1)
        #expect(trie.contains(key: 1))
        #expect(trie.remove(key: 1) == .some(nil))
        #expect(trie.isEmpty)
    }

    @Test(arguments: Hashing.allCases, 0..<8 as Range<UInt64>)
    func `every step agrees with a dictionary`(hashing: Hashing, seed: UInt64) {
        var generator = Threefry.Generator(key: .init(seed: seed))
        var pair = Pair()
        for _ in 0..<300 {
            #expect(pair.step(hashing, &generator))
            #expect(pair.holds)
        }
    }

    @Test(arguments: Hashing.allCases)
    func `a copy is unchanged after the other is edited`(hashing: Hashing) {
        var generator = Threefry.Generator(key: .init(seed: 11))
        var pair = Pair()
        var copies: [Pair] = []
        for _ in 0..<200 {
            copies.append(pair)
            #expect(pair.step(hashing, &generator))
        }
        #expect(copies.allSatisfy { $0.holds })
    }

    @Test(arguments: Hashing.allCases)
    func `an edit of a copy makes at most as many nodes as the trie is deep`(hashing: Hashing) {
        var generator = Threefry.Generator(key: .init(seed: 12))
        var pair = Pair(hashing, steps: 100, &generator)
        for _ in 0..<300 {
            let copy = pair.trie
            #expect(pair.step(hashing, &generator))
            let nodes = Nodes(of: pair.trie, notIn: copy)
            #expect(nodes.fresh <= nodes.depth)
        }
    }

    @Test(arguments: Hashing.allCases)
    func `removing an absent key makes no node`(hashing: Hashing) {
        var generator = Threefry.Generator(key: .init(seed: 13))
        let pair = Pair(hashing, steps: 100, &generator)
        var copy = pair.trie
        copy.remove(key: hashing.key(1_000))
        #expect(Nodes(of: copy, notIn: pair.trie).fresh == 0)
    }

    @Test(arguments: Hashing.allCases, 0..<8 as Range<UInt64>)
    func `tries built in different orders are equal and hash equally`(hashing: Hashing, seed: UInt64) {
        var generator = Threefry.Generator(key: .init(seed: seed))
        let pair = Pair(hashing, steps: 200, &generator)
        var other = Hash.Trie<Key, Int>()
        for id in 200..<240 { other.insert(key: hashing.key(id), value: 0) }
        for (key, value) in pair.model.shuffled(using: &generator) { other.insert(key: key, value: value) }
        for id in 200..<240 { other.remove(key: hashing.key(id)) }
        #expect(other == pair.trie)
        #expect(other.hashValue == pair.trie.hashValue)
    }

    @Test(arguments: Hashing.allCases)
    func `tries that differ in one value or one key are not equal`(hashing: Hashing) {
        var generator = Threefry.Generator(key: .init(seed: 14))
        let pair = Pair(hashing, steps: 200, &generator)
        for (key, value) in pair.model {
            var changed = pair.trie
            changed.insert(key: key, value: value + 1)
            #expect(changed != pair.trie)
            changed.remove(key: key)
            #expect(changed != pair.trie)
            changed.insert(key: hashing.key(key.id + 1_000), value: value)
            #expect(changed != pair.trie)
        }
    }

    @Test
    func `equality skips what two copies share`() {
        let comparisons = Comparisons()
        var trie = Hash.Trie<Key, Int>()
        for id in 0..<1_000 { trie.insert(key: Hashing.spread.key(id, comparisons: comparisons), value: id) }
        var copy = trie
        copy.insert(key: Hashing.spread.key(500), value: 500)
        comparisons.count = 0
        #expect(copy == trie)
        #expect(comparisons.count < 64)
    }

    @Test
    func `entry gives the key that is held and not the one asked with`() {
        let held = Comparisons()
        var trie = Hash.Trie<Key, Int>()
        trie.insert(key: Hashing.spread.key(1, comparisons: held), value: 7)
        #expect(trie.entry(key: Hashing.spread.key(1))?.key.comparisons === held)
        #expect(trie.entry(key: Hashing.spread.key(1))?.value == 7)
        #expect(trie.entry(key: Hashing.spread.key(2)) == nil)
    }

    @Test(arguments: Hashing.allCases, 0..<4 as Range<UInt64>)
    func `modify changes the value of a held key and no copy`(hashing: Hashing, seed: UInt64) {
        var generator = Threefry.Generator(key: .init(seed: seed))
        var pair = Pair(hashing, steps: 200, &generator)
        let copy = pair
        for id in 0..<96 {
            let key = hashing.key(id)
            let before = pair.model[key]
            pair.model[key]? += 10
            #expect(
                pair.trie.modify(key: key) {
                    $0 += 10
                    return $0 - 10
                } == before
            )
        }
        #expect(pair.holds)
        #expect(copy.holds)
    }

    @Test(arguments: Hashing.allCases)
    func `modify makes no node for an absent key and at most one per level for a held one`(hashing: Hashing) {
        var generator = Threefry.Generator(key: .init(seed: 15))
        let pair = Pair(hashing, steps: 100, &generator)
        for id in 0..<96 {
            var copy = pair.trie
            let found = copy.modify(key: hashing.key(id)) { $0 += 1 } != nil
            let nodes = Nodes(of: copy, notIn: pair.trie)
            #expect(nodes.fresh <= (found ? nodes.depth : 0))
        }
    }

    @Test(arguments: Hashing.allCases)
    func `modify works on the value in its place`(hashing: Hashing) {
        var trie = Hash.Trie<Key, [Int]>()
        for id in 0..<20 {
            var value: [Int] = []
            value.reserveCapacity(1_000)
            trie.insert(key: hashing.key(id), value: value)
        }
        for id in 0..<20 {
            let capacity = trie.modify(key: hashing.key(id)) { value in
                value.append(id)
                return value.capacity
            }
            #expect(capacity.map { $0 >= 1_000 } == true)
        }
    }

    @Test(arguments: Hashing.allCases, 0..<4 as Range<UInt64>)
    func `an edit through the subscript agrees with a dictionary`(hashing: Hashing, seed: UInt64) {
        var generator = Threefry.Generator(key: .init(seed: seed))
        var pair = Pair(hashing, steps: 120, &generator)
        for step in 0..<300 {
            let key = hashing.key(Int.random(in: 0..<96, using: &generator))
            let value = step.isMultiple(of: 3) ? nil : step
            let copy = pair
            pair.trie[key]?.negate()
            pair.model[key]?.negate()
            pair.trie[key] = value
            pair.model[key] = value
            #expect(pair.holds)
            #expect(copy.holds)
            var built = Hash.Trie<Key, Int>()
            for (key, value) in pair.model { built.insert(key: key, value: value) }
            #expect(built == pair.trie)
        }
    }

    @Test(arguments: Hashing.allCases)
    func `an edit through the subscript does not share the value it edits`(hashing: Hashing) {
        var trie = Hash.Trie<Key, Held>()
        for id in 0..<20 { trie[hashing.key(id)] = Held() }
        for id in 0..<20 {
            var isUnique = false
            func check(_ value: inout Held?) {
                guard var held = value.take() else { return }
                isUnique = isKnownUniquelyReferenced(&held.mark)
                value = held
            }
            check(&trie[hashing.key(id)])
            #expect(isUnique)
        }
    }

    @Test(arguments: Hashing.allCases)
    func `an edit through a default inserts it once and shares no value`(hashing: Hashing) {
        var trie = Hash.Trie<Key, Held>()
        var made = 0
        func fresh() -> Held {
            made += 1
            return Held()
        }
        for _ in 0..<2 {
            for id in 0..<20 {
                var isUnique = false
                func check(_ value: inout Held) { isUnique = isKnownUniquelyReferenced(&value.mark) }
                check(&trie[hashing.key(id), default: fresh()])
                #expect(isUnique)
            }
        }
        #expect(made == 20)
        #expect(trie.count == 20)
    }

    @Test(arguments: Hashing.allCases)
    func `a read through a default inserts nothing`(hashing: Hashing) {
        var trie = Hash.Trie<Key, Int>()
        trie.insert(key: hashing.key(1), value: 10)
        let read = trie
        #expect(read[hashing.key(1), default: 0] == 10)
        #expect(read[hashing.key(2), default: 0] == 0)
        #expect(read.count == 1)
    }

    @Test(arguments: Hashing.allCases)
    func `an edit that throws keeps what it changed`(hashing: Hashing) {
        var trie = Hash.Trie<Key, Int>()
        for id in 0..<40 { trie.insert(key: hashing.key(id), value: id) }
        #expect(throws: Stopped.self) {
            try trie.modify(key: hashing.key(7)) { (value: inout Int) throws(Stopped) in
                value = 70
                throw Stopped()
            }
        }
        #expect(trie[hashing.key(7)] == 70)
        #expect(trie.count == 40)
    }
}

private struct Stopped: Swift.Error {}

private final class Mark {}

private struct Held {
    var mark = Mark()
}
