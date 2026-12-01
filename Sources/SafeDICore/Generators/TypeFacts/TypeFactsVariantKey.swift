// Distributed under the MIT License
//
// Permission is hereby granted, free of charge, to any person obtaining a copy
// of this software and associated documentation files (the "Software"), to deal
// in the Software without restriction, including without limitation the rights
// to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
// copies of the Software, and to permit persons to whom the Software is
// furnished to do so, subject to the following conditions:
//
// The above copyright notice and this permission notice shall be included in all
// copies or substantial portions of the Software.
//
// THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
// IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
// FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
// AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
// LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
// OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
// SOFTWARE.

/// A variant of a world (`TypeFactsVariants`) by value: everything the worklist tells two variants apart by, with each of
/// the world's own IDs replaced by the module's (`TypeFactsWorldModuleIDs`) or by the value it names, so that two worlds
/// that build one declaration alike hold equal keys. A variant's ID stays its world's; the key is what compares across
/// worlds. No key orders output: what is ordered by one is ordered by value too.
///
/// Its parts are the worklist's: the declaration, the family, the column copy its mode and `holesArePlaces` choose (which
/// `TypeFactsGraph.familyOfCall` reads), each read from above with the key the variant is answered (`TypeFactsVariants.keys(of:)`),
/// and, in a world with loops of builders, the set the variant makes again and its loop context. An answer keeps its key
/// text, its kind and whether it is in the form read, as the world interns it (`TypeFactsGraph.AnswerTable`); a key no
/// answer gives (none, or one of rule 1's parameter keys) keeps its constant. A graph built from seeds, which the module's
/// set never builds, is not keyed: its offered classes are not part of the key.
struct TypeFactsVariantKey: Hashable, Sendable {
	/// An answer a variant is keyed by: one of the world's constant keys (`constant`, below 0, with no text), or an answer
	/// the world interns by its key text (`constant` 0).
	struct Answer: Hashable, Sendable {
		let constant: Int32
		let text: String
		let kindPosition: Int
		let isInReadForm: Bool

		/// The answer that stands for a key rule A gives `nil` in a comparison of what a variant's calls hand (`Expansion`):
		/// the class is the root's, and is compared apart.
		static let nilKeyedByRoot = Answer(constant: Int32.min, text: "", kindPosition: -1, isInReadForm: false)

		static func precedes(_ lhs: Answer, _ rhs: Answer) -> Bool {
			(lhs.constant, lhs.text, lhs.kindPosition, lhs.isInReadForm ? 1 : 0) < (rhs.constant, rhs.text, rhs.kindPosition, rhs.isInReadForm ? 1 : 0)
		}
	}

	/// A read by the module's ID of its label: its channel, and the label's module ID, or -1 for a channel that asks about
	/// none.
	struct ModuleRead: Hashable, Sendable {
		let channel: UInt8
		let label: Int32

		static func precedes(_ lhs: ModuleRead, _ rhs: ModuleRead) -> Bool {
			(lhs.channel, lhs.label) < (rhs.channel, rhs.label)
		}
	}

	/// A read from above and the answer that keys it.
	struct Entry: Hashable, Sendable {
		let read: ModuleRead
		let answer: Answer
	}

	/// A set of members a loop of builders makes again, by its identity's members' module declaration IDs and the module
	/// IDs of the labels each is rebound as, in the order the member rebinds them (`MadeAgainEdges.identity(ofSet:)`).
	struct MadeAgainSet: Hashable, Sendable {
		let members: [Int32]
		let labels: [Int32]
	}

	/// What a loop's parent hands one member it builds at an edge that makes a set again: the member's declaration, the
	/// family it is built in, the set it makes again, and its keys.
	struct LoopMember: Hashable, Sendable {
		let declaration: Int32
		let family: VariantFamily
		let set: MadeAgainSet
		let entries: [Entry]
	}

	/// The module ID of the variant's declaration.
	let declaration: Int32
	let family: VariantFamily
	let forMockGeneration: Bool
	let holesArePlaces: Bool
	/// Each read of the declaration's reads from above with its answer, in increasing read by value: never the world's read
	/// order.
	let entries: [Entry]
	/// The set the variant makes again, `nil` for none.
	let madeAgainSet: MadeAgainSet?
	/// The variant's loop context, its members in order by value, `nil` for none.
	let loopContext: [LoopMember]?
}

/// The keys of a world's variants (`TypeFactsVariantKey`), by variant ID.
struct TypeFactsVariantKeys {
	init(of world: TypeFactsGraph, moduleIDs: TypeFactsWorldModuleIDs) {
		self.world = world
		self.moduleIDs = moduleIDs
		let variants = world.variants
		var loopContexts = [[TypeFactsVariantKey.LoopMember]?](repeating: nil, count: variants.count)
		var hasLoopContext = [Bool](repeating: false, count: variants.count)
		var keys = [TypeFactsVariantKey]()
		keys.reserveCapacity(variants.count)
		if let madeAgain = world.madeAgain {
			// A variant's loop context is given by the call that first made it, a call of an earlier variant: what that
			// caller hands each member at its edges that make a set again, or, for a member it makes again, the caller's own.
			for caller in 0..<variants.count {
				let node = Int(variants.node(of: caller))
				var members = [TypeFactsVariantKey.LoopMember]()
				for (edgeIndex, callee) in variants.callees(of: caller).enumerated() where madeAgain.set(ofEdge: world.graph.edgeOffset(of: node) + edgeIndex) != 0 {
					let set = madeAgain.set(ofEdge: world.graph.edgeOffset(of: node) + edgeIndex)
					members.append(TypeFactsVariantKey.LoopMember(
						declaration: moduleIDs.declarations[Int(variants.node(of: Int(callee)))],
						family: variants.family(of: Int(callee)),
						set: Self.madeAgainSet(madeAgain.identity(ofSet: set), madeAgain: madeAgain, moduleIDs: moduleIDs),
						entries: Self.entries(of: Int(callee), in: world, moduleIDs: moduleIDs),
					))
				}
				members.sort(by: Self.precedes)
				for (edgeIndex, callee) in variants.callees(of: caller).enumerated() where !hasLoopContext[Int(callee)] {
					hasLoopContext[Int(callee)] = true
					if madeAgain.set(ofEdge: world.graph.edgeOffset(of: node) + edgeIndex) != 0 {
						loopContexts[Int(callee)] = members
					}
				}
				for callee in variants.madeAgainCallees(of: caller) where !hasLoopContext[Int(callee)] {
					hasLoopContext[Int(callee)] = true
					loopContexts[Int(callee)] = loopContexts[caller]
				}
			}
		}
		for variant in 0..<variants.count {
			let set = variants.madeAgainSet(of: variant)
			keys.append(TypeFactsVariantKey(
				declaration: moduleIDs.declarations[Int(variants.node(of: variant))],
				family: variants.family(of: variant),
				forMockGeneration: world.forMockGeneration,
				holesArePlaces: world.holesArePlaces,
				entries: Self.entries(of: variant, in: world, moduleIDs: moduleIDs),
				madeAgainSet: set == 0 ? nil : world.madeAgain.map { Self.madeAgainSet($0.identity(ofSet: set), madeAgain: $0, moduleIDs: moduleIDs) },
				loopContext: loopContexts[variant],
			))
		}
		self.keys = keys
	}

	/// Each variant's key, by variant ID.
	let keys: [TypeFactsVariantKey]

	/// What `variant`'s calls hand their callees, by value, for a test to compare across worlds where the keys are equal:
	/// each call's callee key and sources, with every read whose answer rule A keys by the root's own fold
	/// (`TypeFactsGraph.AnswerTable.nilKey(of:at:)`) taken out of the callee's key and listed apart in `nilClasses`.
	func expansion(of variant: Int) -> TypeFactsVariantKeyExpansion {
		let variants = world.variants
		var calls = [TypeFactsVariantKeyExpansion.Call]()
		var nilClasses = [TypeFactsVariantKey.Answer]()
		let callees = Array(variants.callees(of: variant)) + Array(variants.madeAgainCallees(of: variant))
		for (index, callee) in callees.enumerated() {
			let call = variants.callOffset(of: variant) + index
			let calleeNode = Int(variants.node(of: Int(callee)))
			let callerReads = world.reads.rows.columns(inRow: Int(variants.node(of: variant)))
			var sources = [(read: TypeFactsVariantKey.ModuleRead, source: TypeFactsVariantKeyExpansion.Source)]()
			var maskedReads = Set<TypeFactsVariantKey.ModuleRead>()
			for (read, source) in zip(world.reads.rows.columns(inRow: calleeNode), variants.sources(ofCall: call)) {
				let moduleRead = Self.moduleRead(read, in: world, moduleIDs: moduleIDs)
				let value: TypeFactsVariantKeyExpansion.Source
				switch source.kind {
				case .none:
					value = .none
				case .bound:
					value = .bound(declaration: moduleIDs.declarations[Int(source.payload)], answer: Self.answer(source.answer, in: world))
				case .passedThrough:
					value = .passedThrough(Self.moduleRead(callerReads[callerReads.startIndex + Int(source.payload)], in: world, moduleIDs: moduleIDs))
				}
				sources.append((moduleRead, value))
				if Self.isKeyedByRootsFold(read: read, source: source, in: world) {
					maskedReads.insert(moduleRead)
				}
			}
			sources.sort { TypeFactsVariantKey.ModuleRead.precedes($0.read, $1.read) }
			let key = keys[Int(callee)]
			var maskedEntries = [TypeFactsVariantKey.Entry]()
			for entry in key.entries {
				if maskedReads.contains(entry.read) {
					maskedEntries.append(TypeFactsVariantKey.Entry(read: entry.read, answer: .nilKeyedByRoot))
					nilClasses.append(entry.answer)
				} else {
					maskedEntries.append(entry)
				}
			}
			calls.append(TypeFactsVariantKeyExpansion.Call(
				callee: TypeFactsVariantKey(declaration: key.declaration, family: key.family, forMockGeneration: key.forMockGeneration, holesArePlaces: key.holesArePlaces, entries: maskedEntries, madeAgainSet: key.madeAgainSet, loopContext: key.loopContext),
				sources: sources.map { TypeFactsVariantKeyExpansion.SourceEntry(read: $0.read, source: $0.source) },
			))
		}
		return TypeFactsVariantKeyExpansion(calls: calls, nilClasses: nilClasses)
	}

	private let world: TypeFactsGraph
	private let moduleIDs: TypeFactsWorldModuleIDs

	/// Whether rule A keys the callee's `read` by the root's own fold where `source` answers it: an optional read nothing
	/// answers, or one a twin being built answers.
	private static func isKeyedByRootsFold(read: Int32, source: AnswerSource, in world: TypeFactsGraph) -> Bool {
		let channel = world.readTable[Int(read)].channel
		guard channel == .optional || channel == .optionalValue else { return false }
		switch source.kind {
		case .none:
			return true
		case .bound:
			let kindPosition = world.answerKindPositions[Int(source.answer)]
			return world.answerIsBeingBuilt[Int(source.answer)] && Property.PropertyType.allCases.indices.contains(kindPosition) && TypeFactsGraph.isTwin(Property.PropertyType.allCases[kindPosition])
		case .passedThrough:
			return false
		}
	}

	private static func entries(of variant: Int, in world: TypeFactsGraph, moduleIDs: TypeFactsWorldModuleIDs) -> [TypeFactsVariantKey.Entry] {
		let node = Int(world.variants.node(of: variant))
		var entries = [TypeFactsVariantKey.Entry]()
		for (read, key) in zip(world.reads.rows.columns(inRow: node), world.variants.keys(of: variant)) {
			entries.append(TypeFactsVariantKey.Entry(read: moduleRead(read, in: world, moduleIDs: moduleIDs), answer: answer(key, in: world)))
		}
		return entries.sorted { TypeFactsVariantKey.ModuleRead.precedes($0.read, $1.read) }
	}

	private static func moduleRead(_ read: Int32, in world: TypeFactsGraph, moduleIDs: TypeFactsWorldModuleIDs) -> TypeFactsVariantKey.ModuleRead {
		let worldRead = world.readTable[Int(read)]
		return TypeFactsVariantKey.ModuleRead(channel: worldRead.channel.rawValue, label: worldRead.label < 0 ? -1 : moduleIDs.labels[Int(worldRead.label)])
	}

	private static func answer(_ key: Int32, in world: TypeFactsGraph) -> TypeFactsVariantKey.Answer {
		guard key >= 0 else {
			return TypeFactsVariantKey.Answer(constant: key, text: "", kindPosition: -1, isInReadForm: false)
		}
		return TypeFactsVariantKey.Answer(constant: 0, text: world.answerTexts[Int(key)], kindPosition: world.answerKindPositions[Int(key)], isInReadForm: world.answerIsInReadForm[Int(key)])
	}

	private static func madeAgainSet(_ set: Int32, madeAgain: MadeAgainEdges, moduleIDs: TypeFactsWorldModuleIDs) -> TypeFactsVariantKey.MadeAgainSet {
		TypeFactsVariantKey.MadeAgainSet(
			members: madeAgain.targets(ofSet: set).map { moduleIDs.declarations[Int($0)] },
			labels: madeAgain.labels(ofSet: set).map { moduleIDs.labels[Int($0)] },
		)
	}

	/// Loop members in order by value, so that two worlds that interned their parts in other orders hold one order.
	private static func precedes(_ lhs: TypeFactsVariantKey.LoopMember, _ rhs: TypeFactsVariantKey.LoopMember) -> Bool {
		if lhs.declaration != rhs.declaration {
			return lhs.declaration < rhs.declaration
		} else if lhs.family != rhs.family {
			return lhs.family.rawValue < rhs.family.rawValue
		} else if lhs.set != rhs.set {
			return lhs.set.members.lexicographicallyPrecedes(rhs.set.members) || lhs.set.members == rhs.set.members && lhs.set.labels.lexicographicallyPrecedes(rhs.set.labels)
		} else {
			return lhs.entries.lexicographicallyPrecedes(rhs.entries) { left, right in
				left.read != right.read ? TypeFactsVariantKey.ModuleRead.precedes(left.read, right.read) : TypeFactsVariantKey.Answer.precedes(left.answer, right.answer)
			}
		}
	}
}

/// What one variant's calls hand their callees, by value (`TypeFactsVariantKeys.expansion(of:)`): what two worlds must agree
/// on where they key a variant alike, but for the classes rule A gives `nil` by each root's own fold, which `nilClasses`
/// lists and which are compared apart.
struct TypeFactsVariantKeyExpansion: Equatable, Sendable {
	enum Source: Hashable, Sendable {
		case none
		case bound(declaration: Int32, answer: TypeFactsVariantKey.Answer)
		case passedThrough(TypeFactsVariantKey.ModuleRead)
	}

	struct SourceEntry: Hashable, Sendable {
		let read: TypeFactsVariantKey.ModuleRead
		let source: Source
	}

	struct Call: Hashable, Sendable {
		let callee: TypeFactsVariantKey
		let sources: [SourceEntry]
	}

	let calls: [Call]
	let nilClasses: [TypeFactsVariantKey.Answer]

	/// Whether two expansions agree but for the classes rule A gives `nil`.
	func agrees(with other: TypeFactsVariantKeyExpansion) -> Bool {
		calls == other.calls
	}
}

/// What a test sees of a variant key a later world holds again: whether what the variant's calls hand agrees with what
/// the first world's did, and whether rule A's classes, which each root keys by its own fold, differ.
public struct TypeFactsVariantKeyObservation: Sendable {
	/// The variant's declaration, as the later world describes it.
	public let declaration: String
	/// Whether the later world's calls of the variant hand what the first world's did, but for rule A's classes.
	public let agrees: Bool
	/// Whether rule A's classes of the variant's calls differ between the two worlds.
	public let nilClassesDiffer: Bool
	/// Whether the later world holds another variant of the same key: two variants of one world never share a key.
	public let isHeldTwiceInWorld: Bool

	/// Called with each variant key a later world holds again, and each key a world holds twice, when set: by the tests,
	/// never by the tool.
	@TaskLocal public static var observer: TaskLocalFunction<@Sendable (TypeFactsVariantKeyObservation) -> Void>?
}
