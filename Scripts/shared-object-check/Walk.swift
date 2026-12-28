// The part of Scripts/shared-object-check.py that runs inside the app it judges: it starts the app, opens every builder,
// and compares the objects that each actor and the code outside it can reach. The script compiles it once per run, in
// Swift 5, and writes an app's `main.swift`, which sets the values below and calls `walk()`.

import Dispatch
import Foundation
import SafeDI

// MARK: What the script knows about the app

/// Closures that make the values the app's types forward.
nonisolated(unsafe) public var forwardedValues: [() -> Any] = []
/// The types that are `Sendable`, by their author’s word or because they are on an actor.
nonisolated(unsafe) public var sendableTypes: Set<String> = []
/// The structs and enums that aren't `Sendable` and that a type receives or is handed.
nonisolated(unsafe) public var copiedTypes: Set<String> = []
/// The place of each type on a global actor.
nonisolated(unsafe) public var globalActorPlaces: [String: Int] = [:]
/// Starts the app anew: one instance of each root.
nonisolated(unsafe) public var makeRoots: @MainActor () -> [Any] = { [] }
nonisolated(unsafe) public var usesThreads = false
nonisolated(unsafe) public var usesThreadsInTurn = false

/// A class of the app that isn't `Sendable`, with a count that two threads can raise.
public protocol Counted: AnyObject {
	var raceTally: Int { get set }
}

// MARK: Opening builders

/// A builder, or a value that is made when it's first read.
protocol Opens: AnyObject {
	/// Whether any task may open it, so that two may at once.
	var isSendable: Bool { get }
	/// Whether it keeps the one value it makes.
	var keepsItsValue: Bool { get }
	func open() -> Any?
}

func forwardedValue<Forwarded>(_: Forwarded.Type) -> Forwarded? {
	if Forwarded.self == Void.self {
		return () as? Forwarded
	}
	for make in forwardedValues {
		if let value = make() as? Forwarded {
			return value
		}
	}
	return nil
}

extension Instantiator: Opens {
	var isSendable: Bool {
		false
	}

	var keepsItsValue: Bool {
		false
	}

	func open() -> Any? {
		forwardedValue(T.ForwardedProperties.self).map { instantiate($0) }
	}
}

extension SendableInstantiator: Opens {
	var isSendable: Bool {
		true
	}

	var keepsItsValue: Bool {
		false
	}

	func open() -> Any? {
		forwardedValue(T.ForwardedProperties.self).map { instantiate($0) }
	}
}

extension ErasedInstantiator: Opens {
	var isSendable: Bool {
		false
	}

	var keepsItsValue: Bool {
		false
	}

	func open() -> Any? {
		forwardedValue(ForwardedProperties.self).map { instantiate($0) }
	}
}

extension SendableErasedInstantiator: Opens {
	var isSendable: Bool {
		true
	}

	var keepsItsValue: Bool {
		false
	}

	func open() -> Any? {
		forwardedValue(ForwardedProperties.self).map { instantiate($0) }
	}
}

extension LazilyInstantiated: Opens {
	var isSendable: Bool {
		false
	}

	var keepsItsValue: Bool {
		true
	}

	func open() -> Any? {
		instance
	}
}

extension SendableLazilyInstantiated: Opens {
	var isSendable: Bool {
		true
	}

	var keepsItsValue: Bool {
		true
	}

	func open() -> Any? {
		instance
	}
}

// MARK: Reading values

/// A type's name without its generic arguments; a closure's whole type.
func typeName(_ value: Any) -> String {
	let name = String(describing: type(of: value))
	return isClosure(value) ? name : String(name.prefix { $0 != "<" })
}

func isClosure(_ value: Any) -> Bool {
	!(type(of: value) is AnyClass) && String(describing: type(of: value)).contains("->")
}

func children(_ value: Any) -> [(label: String, value: Any)] {
	var result = [(label: String, value: Any)]()
	var mirror: Mirror? = Mirror(reflecting: value)
	while let current = mirror {
		for child in current.children {
			result.append((child.label ?? "#\(result.count)", child.value))
		}
		mirror = current.superclassMirror
	}
	return result
}

func unwrapped(_ value: Any) -> Any? {
	let mirror = Mirror(reflecting: value)
	return mirror.displayStyle == .optional ? mirror.children.first.flatMap { unwrapped($0.value) } : value
}

/// The properties and openings that lead to a value: a property’s label, `()` for an opening, `(again)` for a second one
/// from the same place, `(1000001)` for one by another task.
typealias Way = [String]

let firstTask = 1_000_000

/// Code that runs in one place never overlaps itself; code in two places can.
struct Place: Hashable, Comparable {
	/// 0 for the main actor and the code around every actor, an actor’s object number, a negative number for another
	/// global actor, or a number from `firstTask` on for another task.
	let number: Int
	/// Whether the way there passes through a class that its author marked `Sendable`.
	var isVouchedFor = false

	static func < (left: Place, right: Place) -> Bool {
		left.number < right.number
	}
}

func isShorter(_ left: (place: Int, way: Way), _ right: (place: Int, way: Way)) -> Bool {
	(left.way.count, left.place) < (right.way.count, right.place)
}

struct SharedObject {
	let object: Int
	/// At least two, the shortest way first.
	let ways: [(place: Int, way: Way)]
}

/// Follows a way again in a new instance of the app; ways that begin alike share what they open.
func follow(_ way: Way, from start: Any, known: inout [Way: Any]) -> Any? {
	var value = start
	for index in way.indices {
		let head = Way(way[...index])
		if let earlier = known[head] {
			value = earlier
		} else {
			let next = way[index].hasPrefix("(") ? (value as? any Opens)?.open() : children(value).first { $0.label == way[index] }?.value
			guard let next = next.flatMap(unwrapped) else { return nil }
			known[head] = next
			value = next
		}
	}
	return value
}

// MARK: The walk

/// One root of the app, opened as far as it goes.
final class Walk {
	struct Opening {
		let builder: any Opens
		let place: Place
		let way: Way
	}

	private struct Visit: Hashable {
		let object: Int
		let place: Place
	}

	/// Every object stays alive, so that no later one takes its address.
	private var objects = [AnyObject]()
	private var numbers = [ObjectIdentifier: Int]()
	private var visited = Set<Visit>()
	private var queue = [Opening]()
	private var lastTask = firstTask
	/// The place whose code opens the current builder.
	private var openingPlace = 0

	private(set) var openings = 0
	private(set) var names = [Int: String]()
	/// The first way to each object that isn't `Sendable`, by the place that holds it.
	private(set) var places = [Int: [Place: Way]]()
	/// The first way to each object, by the place whose code opened the builder that handed it out.
	private(set) var handedOut = [Int: [Int: Way]]()
	private(set) var actorWays = [Int: Way]()
	/// Closures that aren't `@Sendable`, by their type: what one holds can't be seen.
	private(set) var closures = [String: Set<Int>]()
	private(set) var copies = [String: Set<Int>]()
	/// The value of each `LazilyInstantiated`.
	private(set) var lazyValues = [Int: Int]()
	private(set) var emptyProperties = Set<String>()
	private(set) var unopened = Set<String>()

	init(root: Any) {
		visit(root, in: Place(number: 0), at: [])
		var next = 0
		while next < queue.count, next < 700 {
			open(queue[next])
			next += 1
		}
		// A loop has no end: twenty random ways of sixty openings each go on from where the first 700 stopped.
		if next < queue.count {
			var random = RandomNumbers()
			let rest = Array(queue[next...])
			for _ in 0..<20 {
				var opening = rest[random.next(below: rest.count)]
				for _ in 0..<60 {
					let before = queue.count
					open(opening)
					if queue.count == before {
						break
					}
					opening = queue[before + random.next(below: queue.count - before)]
				}
			}
		}
	}

	private func number(_ object: AnyObject) -> Int {
		if let number = numbers[ObjectIdentifier(object)] {
			return number
		} else {
			objects.append(object)
			numbers[ObjectIdentifier(object)] = objects.count
			return objects.count
		}
	}

	private func visit(_ value: Any, in place: Place, at way: Way, valueOf lazy: Int? = nil) {
		guard let value = unwrapped(value) else { return }
		let name = typeName(value)
		if isClosure(value) {
			if !name.contains("@Sendable") {
				closures[name, default: []].insert(place.number)
			}
		} else if let builder = value as? any Opens {
			let object = number(builder)
			names[object] = String(describing: type(of: value))
			if !builder.isSendable, places[object]?[place] == nil {
				places[object, default: [:]][place] = way
			}
			if visited.insert(Visit(object: object, place: place)).inserted {
				queue.append(Opening(builder: builder, place: place, way: way))
			}
		} else {
			var inner = place
			if type(of: value) is AnyClass {
				let object = number(value as AnyObject)
				names[object] = name
				if let lazy {
					lazyValues[lazy] = object
				} else if handedOut[object]?[openingPlace] == nil {
					handedOut[object, default: [:]][openingPlace] = way
				}
				if value is any Actor {
					inner = Place(number: object)
					if actorWays[object] == nil {
						actorWays[object] = way
					}
				} else if let own = globalActorPlaces[name] {
					inner = Place(number: own)
				} else if sendableTypes.contains(name) {
					inner.isVouchedFor = true
				} else if places[object]?[place] == nil {
					places[object, default: [:]][place] = way
				}
				guard visited.insert(Visit(object: object, place: inner)).inserted else { return }
			} else if sendableTypes.contains(name) {
				inner.isVouchedFor = true
			} else if copiedTypes.contains(name) {
				copies[name, default: []].insert(place.number)
			}
			for child in children(value) {
				if unwrapped(child.value) == nil {
					emptyProperties.insert("\(name).\(child.label)")
				}
				visit(child.value, in: inner, at: way + [child.label])
			}
		}
	}

	private func open(_ opening: Opening) {
		openings += 1
		openingPlace = opening.place.number
		let builder = opening.builder
		guard let value = builder.open() else {
			unopened.insert(String(describing: type(of: builder)))
			return
		}
		let actorsBefore = actorWays.count
		visit(value, in: opening.place, at: opening.way + ["()"], valueOf: builder.keepsItsValue && !builder.isSendable ? number(builder) : nil)
		// Two actors of one builder can hold an object that nothing outside them holds.
		if actorWays.count > actorsBefore, !builder.keepsItsValue, let value = builder.open() {
			visit(value, in: opening.place, at: opening.way + ["(again)"])
		}
		if builder.isSendable, let value = builder.open() {
			lastTask += 1
			openingPlace = lastTask
			visit(value, in: Place(number: lastTask), at: opening.way + ["(\(lastTask))"])
		}
	}

	func isActor(_ place: Int) -> Bool {
		actorWays[place] != nil
	}

	func isBuilder(_ object: Int) -> Bool {
		names[object]!.contains("Instantiator<")
	}

	/// The ways to an object, one for each place that holds it.
	func ways(to object: Int, vouchedForToo: Bool) -> [(place: Int, way: Way)] {
		var ways = [Int: Way]()
		for (place, way) in (places[object] ?? [:]).sorted(by: { !$0.key.isVouchedFor && $1.key.isVouchedFor }) where vouchedForToo || !place.isVouchedFor {
			if ways[place.number] == nil {
				ways[place.number] = way
			}
		}
		return ways.map { (place: $0.key, way: $0.value) }.sorted(by: isShorter)
	}

	func sharedObjects(vouchedForToo: Bool) -> [SharedObject] {
		places.keys.sorted().map { SharedObject(object: $0, ways: ways(to: $0, vouchedForToo: vouchedForToo)) }.filter { $0.ways.count > 1 }
	}

	func description(of ways: [(place: Int, way: Way)]) -> String {
		ways.prefix(2).map { "at " + ($0.way.isEmpty ? "root" : $0.way.joined(separator: ".")) }.joined(separator: " and ")
	}
}

/// The same numbers on every run, so that an app’s answer never changes.
struct RandomNumbers {
	private var state: UInt64 = 88_172_645_463_325_252

	mutating func next(below limit: Int) -> Int {
		state ^= state << 13
		state ^= state >> 7
		state ^= state << 17
		return Int(state % UInt64(limit))
	}
}

// MARK: Lazy values that a closure reads

/// A closure can hold a `LazilyInstantiated` that no property beside it shows. Whoever hands out the wrapper’s value may
/// have read the wrapper: in a new instance of the app, does opening the one place turn the wrapper that the other place
/// holds from empty to full? `full` is a wrapper that was full before the second place could read it.
@MainActor
func lazyReads(in walk: Walk, root: Int) -> (shared: [SharedObject], full: Int?) {
	func isFull(_ wrapper: Any) -> Bool {
		children(wrapper).first { $0.label == "state" }.flatMap { children($0.value).first?.label } == "instantiated"
	}
	var shared = [SharedObject]()
	var full: Int?
	for (wrapper, value) in walk.lazyValues.sorted(by: { $0.key < $1.key }).prefix(200) {
		guard let holder = walk.ways(to: wrapper, vouchedForToo: true).first else { continue }
		for (place, way) in (walk.handedOut[value] ?? [:]).sorted(by: { $0.key < $1.key }) where place != holder.place {
			// Only what runs after the way has reached its own place, the actor or the other task's opening, runs there.
			let start = place >= firstTask ? way.firstIndex(of: "(\(place))") ?? 0 : walk.actorWays[place]?.count ?? 0
			let app = makeRoots()[root]
			var known = [Way: Any]()
			guard let held = follow(holder.way, from: app, known: &known), held is any Opens, !isFull(held),
			      let filling = way.indices.first(where: { way[$0].hasPrefix("(") && follow(Way(way[...$0]), from: app, known: &known) != nil && isFull(held) }),
			      filling >= start
			else {
				full = wrapper
				continue
			}
			shared.append(SharedObject(object: wrapper, ways: [holder, (place: place, way: way + [lazyRead])].sorted { $0.place < $1.place }))
			break
		}
	}
	return (shared, full)
}

let lazyRead = "(its value)"

// MARK: Two threads

extension Actor {
	func run(from way: Way, then last: Way, _ work: @Sendable (Any?, () -> Any?) -> Void) {
		var known = [Way: Any]()
		let value = follow(way, from: self, known: &known)
		work(value) {
			var known = [Way: Any]()
			return value.flatMap { follow(last, from: $0, known: &known) }
		}
	}
}

/// Uses one object from inside the actor and from outside it at the same moment, each round in a new instance of the app.
@MainActor
func onTwoThreads(root: Int, outside outsideWay: Way, actor actorWay: Way, inside insideWay: Way, isLazy: Bool) -> String {
	let rounds = isLazy ? 2_500 : 12
	let updates = 100_000
	// Of a lazy value the last opening is the read itself, which has to wait for the other thread.
	let way = !isLazy ? insideWay : insideWay.last == lazyRead ? Way(insideWay.dropLast()) : insideWay + ["()"]
	let cut = isLazy ? way.lastIndex { $0.hasPrefix("(") } ?? way.count : way.count
	let before = Way(way[..<cut])
	let last = Way(way[cut...])
	var lost = 0
	var different = 0
	var same = 0
	for _ in 0..<rounds {
		let app = makeRoots()[root]
		var known = [Way: Any]()
		guard let outside = follow(outsideWay, from: app, known: &known), let actor = follow(actorWay, from: app, known: &known) as? any Actor else { return "not found again" }
		let ready = DispatchSemaphore(value: 0)
		let go = DispatchSemaphore(value: 0)
		let done = DispatchSemaphore(value: 0)
		nonisolated(unsafe) var start = DispatchTime.now()
		nonisolated(unsafe) var inside: AnyObject?
		nonisolated(unsafe) var insideValue: AnyObject?
		Task.detached {
			await actor.run(from: before, then: last) { value, rest in
				inside = value.map { $0 as AnyObject }
				ready.signal()
				go.wait()
				while DispatchTime.now() < start {}
				if isLazy {
					insideValue = rest().map { $0 as AnyObject }
				} else if let counted = value as? any Counted {
					for _ in 0..<updates {
						counted.raceTally += 1
					}
				}
				done.signal()
			}
		}
		ready.wait()
		start = .now() + .microseconds(isLazy ? 150 : 400)
		go.signal()
		if usesThreadsInTurn {
			done.wait()
		} else {
			while DispatchTime.now() < start {}
		}
		var outsideValue: AnyObject?
		if isLazy {
			outsideValue = (outside as? any Opens)?.open().map { $0 as AnyObject }
		} else if let counted = outside as? any Counted {
			for _ in 0..<updates {
				counted.raceTally += 1
			}
		}
		if !usesThreadsInTurn {
			done.wait()
		}
		if inside === (outside as AnyObject) {
			same += 1
		}
		if isLazy {
			different += outsideValue === insideValue ? 0 : 1
		} else if let counted = outside as? any Counted {
			lost += 2 * updates - counted.raceTally
		}
	}
	return isLazy
		? "of \(rounds) rounds, two different values came out of one wrapper in \(different)"
		: "same object in \(same) of \(rounds) rounds, \(lost) of \(2 * rounds * updates) updates lost"
}

// MARK: The answer

/// Prints `ANSWER`, the answer and its reason, tab-separated, for all roots of the app together.
@MainActor
public func walk() {
	var races = [String: String]()
	var promise: String?
	var builder: String?
	var filled: String?
	var closures = Set<String>()
	var unopened = Set<String>()
	var copies = Set<String>()
	var emptyProperties = Set<String>()
	var openings = 0
	var threads: (() -> String)?
	let roots = makeRoots().count
	for root in 0..<roots {
		let walk = Walk(root: makeRoots()[root])
		let lazy = lazyReads(in: walk, root: root)
		let direct = walk.sharedObjects(vouchedForToo: false)
		let shared = direct + lazy.shared.filter { read in !direct.contains { $0.object == read.object } }
		let racing = shared.filter { !walk.isBuilder($0.object) }
		for object in racing {
			let name = walk.names[object.object]!
			let inActor = object.ways.first { walk.isActor($0.place) }
			let ways = inActor.map { way in [way, object.ways.first { $0.place != way.place }!] } ?? Array(object.ways.prefix(2))
			let answer = inActor == nil ? "race-task" : "race"
			guard races[answer] == nil else { continue }
			races[answer] = "\(name): " + ways.map { place, way in
				let holder = place == 0 ? "outside" : walk.isActor(place) ? "in actor \(walk.names[place]!)" : place >= firstTask ? "another task" : "on a global actor"
				return "\(holder) \(walk.description(of: [(place, way)]))"
			}.joined(separator: ", ")
			if inActor != nil, usesThreads {
				let actorWay = walk.actorWays[ways[0].place]!
				threads = { onTwoThreads(root: root, outside: ways[1].way, actor: actorWay, inside: Way(ways[0].way.dropFirst(actorWay.count)), isLazy: name.hasPrefix("Lazily")) }
			}
		}
		if racing.isEmpty {
			if let first = shared.first {
				builder = "\(walk.names[first.object]!) \(walk.description(of: first.ways))"
			}
			let vouchedFor = walk.sharedObjects(vouchedForToo: true).filter { !walk.isBuilder($0.object) }
			if let first = vouchedFor.first(where: { $0.ways.contains { walk.isActor($0.place) } }) ?? vouchedFor.first {
				promise = "\(walk.names[first.object]!) \(walk.description(of: first.ways))"
			}
		}
		if let wrapper = lazy.full {
			filled = "\(walk.names[wrapper]!) \(walk.description(of: Array(walk.ways(to: wrapper, vouchedForToo: true).prefix(1))))"
		}
		closures.formUnion(walk.closures.filter { $0.value.count > 1 }.keys)
		copies.formUnion(walk.copies.filter { $0.value.count > 1 }.keys)
		unopened.formUnion(walk.unopened)
		emptyProperties.formUnion(walk.emptyProperties)
		openings += walk.openings
	}
	let answer: (String, String) = if let race = races["race"] {
		("race", race)
	} else if let race = races["race-task"] {
		("race-task", race)
	} else if !unopened.isEmpty {
		("ask", "can’t open \(unopened.sorted().joined(separator: ", "))")
	} else if let promise {
		("promise", promise)
	} else if let closure = closures.min() {
		("ask", "a closure \(closure) is held in two places")
	} else if let builder {
		("builder", builder)
	} else if let filled {
		("filled", filled)
	} else if let copy = copies.min() {
		("struct", "\(copy) is held in two places, each with a copy of its own")
	} else {
		("apart", "\(openings) openings, \(roots) roots" + (emptyProperties.isEmpty ? "" : ", nil: " + emptyProperties.sorted().joined(separator: " ")))
	}
	print("ANSWER\t\(answer.0)\t\(answer.1)")
	// A race can crash the app, so the answer is out before the threads run.
	fflush(stdout)
	if let threads {
		print("THREADS\t\(threads())")
	}
}
