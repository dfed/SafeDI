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

/// What a place's subtree read of the context above it, deduplicated by read.
struct ConstructionLog {
	/// A read of a place's context.
	enum Read: Hashable {
		/// The nearest declaration of a label, read whole (`NearestDeclarations.build(_:)` adds to it).
		case nearestDeclaration(String)
		/// The binding a receive of a property only if available reads (`NearestDeclarations.resolvingBinding(of:)`).
		case binding(Property)
		/// The binding a scope passes a parameter of the builder function a lazy cycle closes on that nothing requires,
		/// read as `binding` is and answered alike. It is a read of its own because it asks for what a cycle passes: the
		/// function's body may read none of it, where a declaration of the label inside the function hides the parameter.
		case cycleArgumentBinding(Property)
		/// The declaration a scope building a property for a concrete type closes a cycle on, if any, by their IDs.
		case declarationClosedOn(PropertyID, TypeID)
		/// The parameters of the builder function built for a declaration that a lazy cycle closes on, if any.
		case cycleParameterContext(ScopeGenerator.BuiltDeclaration)
		/// Whether a mock passes `nil` to a receive of a property only if available, by a dependency on a concrete type
		/// (`NearestDeclarations.resolvingPassesNil(to:receivedBy:on:)`).
		case passesNil(Property, Dependency, TypeDescription)

		/// Whether this read asks what a cycle closes on or passes: what most places of one key differ in.
		var isCycleRead: Bool {
			switch self {
			case .nearestDeclaration, .binding, .cycleArgumentBinding, .passesNil:
				false
			case .declarationClosedOn, .cycleParameterContext:
				true
			}
		}
	}

	/// The answer to a `Read`. Two answers are alike when the synthesized `==` of everything a generator is built from,
	/// diagnostics' payload included, holds, since a reused generator carries that payload into what it reports, and when
	/// every type they hold is spelled alike, since `==` reads `any P` as `P` and generated code spells each as declared:
	/// alike answers must build equal generators, not only equal code.
	enum Answer: Equatable {
		case nearestDeclaration(NearestDeclaration?)
		case binding(Property?)
		/// The ID of the declaration's property: the declaration is built for the concrete type the read names, and an ID
		/// is one spelling, so equal IDs are alike.
		case declarationClosedOn(PropertyID?)
		case cycleParameterContext([CycleParameter]?)
		case passesNil(Bool)

		func isAlike(_ other: Self) -> Bool {
			guard self == other else { return false }
			// `==` holds, so each property of one answer has exactly one `==` counterpart in the other, which it must be
			// spelled as: a `Set` or `Dictionary` holds no two properties `==` merges. `==` holds only between answers of one
			// case, so each arm's `guard` binds `other` as that case, and its `else` runs on no input.
			switch self {
			case let .nearestDeclaration(declaration):
				guard case let .nearestDeclaration(otherDeclaration) = other else { return false }
				guard let declaration, let otherDeclaration, !declaration.isUnchangedCopy(of: otherDeclaration) else { return true }
				return declaration.bindings.allSatisfy { key, value in
					guard let index = otherDeclaration.bindings.index(forKey: key) else { return false }
					let (otherKey, otherValue) = otherDeclaration.bindings[index]
					return key.isSpelledAlike(otherKey) && value.isSpelledAlike(otherValue)
				} && declaration.formsBeingBuilt.isSpelledAlike(otherDeclaration.formsBeingBuilt)
			case let .binding(property):
				guard case let .binding(otherProperty) = other else { return false }
				guard let property, let otherProperty else { return true }
				return property.isSpelledAlike(otherProperty)
			case let .cycleParameterContext(parameters):
				guard case let .cycleParameterContext(otherParameters) = other else { return false }
				guard let parameters, let otherParameters else { return true }
				return zip(parameters, otherParameters).allSatisfy { parameter, otherParameter in
					parameter.property.isSpelledAlike(otherParameter.property)
						&& parameter.receiver.property.isSpelledAlike(otherParameter.receiver.property)
						&& zip(parameter.receiver.chain, otherParameter.receiver.chain).allSatisfy { $0.isSpelledAlike($1) }
						&& parameter.redeclaration.property.isSpelledAlike(otherParameter.redeclaration.property)
						&& parameter.redeclaration.declaringType.isSpelledAlike(otherParameter.redeclaration.declaringType)
						&& parameter.receivedForms.isSpelledAlike(otherParameter.receivedForms)
						&& parameter.requiredForms.isSpelledAlike(otherParameter.requiredForms)
						&& parameter.requiredAliasFulfillingForms.isSpelledAlike(otherParameter.requiredAliasFulfillingForms)
						&& parameter.onlyIfAvailableUnwrappedForms.isSpelledAlike(otherParameter.onlyIfAvailableUnwrappedForms)
				}
			case .declarationClosedOn, .passesNil:
				// `==` holds, so the other answer names the same ID, which is one spelling, or passes `nil` exactly when this
				// one does.
				return true
			}
		}
	}

	/// - Parameter recording: Whether the log keeps what it is told: `false` for a place whose reads no memo entry can hold
	///   (`ScopeGeneratorUnderConstruction.recordsReads`), which keeps nothing.
	init(recording: Bool = true) {
		isRecording = recording
	}

	/// A log of `reads`, in order, each a distinct read.
	private init(reads: [RecordedRead]) {
		isRecording = true
		ownReads = reads
	}

	/// Records that `read` was answered `answer` by the declaration of the scope at `depth`, -1 for one above the tree.
	/// A read is kept once for each depth that answers it: a scope can read a label above itself and its child read it
	/// again where the scope declares it, and only the first answer tells another place's context apart.
	mutating func record(_ read: Read, answer: Answer, depth: Int) {
		guard isRecording else { return }
		let key = AnsweredRead(read: read, depth: depth)
		if ownReadsRecorded.insert(key).inserted {
			ownReads.append(RecordedRead(read: key, answer: answer))
		}
	}

	/// The reads of this log answered above the scope at `depth`. They are not copied: the result refers to this log's
	/// reads, frozen in a segment, and leaves out those answered at `depth` or below whenever it is read. A place's
	/// subtree holds a read for each scope beneath it, and every place above keeps the ones answered above it, so copying
	/// them made the logs of a chain of n places hold n²/2 reads.
	func reads(answeredAbove depth: Int) -> Self {
		var reads = Self()
		let allParts = allParts
		guard !allParts.isEmpty else { return reads }
		// A short log is copied, so that the many candidates a short log is asked to tell apart read one array, as a log did
		// before segments; only a long one, whose copies grow with the square of a chain, is frozen in a segment.
		if let readsAbove = Self.distinctReads(of: allParts, answeredAbove: depth, upTo: Self.copiedReadLimit) {
			ConstructionLogStorage.record(readsAbove.count)
			if !readsAbove.isEmpty {
				reads.parts = [.reads(readsAbove)]
			}
			return reads
		}
		let segment = Segment(parts: allParts)
		ConstructionLogStorage.record(segment.storedElementCount)
		if segment.shallowestDepth < depth {
			reads.parts = [.segment(segment, answeredAbove: depth)]
		}
		return reads
	}

	/// Adds `log`'s reads to this log's, after the reads it has: a read both hold keeps this log's answer.
	mutating func formUnion(_ log: Self) {
		guard isRecording else { return }
		closeOwnReads()
		parts.append(contentsOf: log.parts)
		if !log.ownReads.isEmpty {
			parts.append(.reads(log.ownReads))
		}
	}

	/// Calls `body` with each read of what a cycle closes on or passes, in the
	/// order it asks them, each with its recorded answer, until `body` returns `false`. A context whose answer to one is
	/// not `==` the recorded one answers the log otherwise (`Answer.isAlike` requires `==`).
	/// - Returns: Whether `body` returned `true` for every read.
	func forEachCycleRead(_ body: (Read, Answer) -> Bool) -> Bool {
		forEachRead(where: \.isCycleRead) { body($0.read.read, $0.answer) }
	}

	/// Calls `body` with each read of this log, in the order the reads were added, each read and depth once, with the first
	/// answer it was added with and the depth that answered it: what a test observes of a place (`TypeFactsObservation`).
	func forEachRead(_ body: (_ read: Read, _ answer: Answer, _ depth: Int) -> Void) {
		_ = forEachRead(where: { _ in true }) { recorded in
			body(recorded.read.read, recorded.answer, recorded.read.depth)
			return true
		}
	}

	/// The labels of the reads of this log that are no cycle reads: what a place's subtree asked of the declarations above
	/// it (`PlaceReadsObservation`).
	var labelsOfReadsOfDeclarations: Set<String> {
		var labels = Set<String>()
		_ = forEachRead(where: { _ in true }) { recorded in
			switch recorded.read.read {
			case let .nearestDeclaration(label):
				labels.insert(label)
			case let .binding(property), let .passesNil(property, _, _):
				labels.insert(property.label)
			case .declarationClosedOn, .cycleParameterContext, .cycleArgumentBinding:
				break
			}
			return true
		}
		return labels
	}

	/// Calls `body` with each read of this log whose kind `isIncluded` admits, in the order the reads were added, each read
	/// (and depth) once, with the first answer it was added with, until `body` returns `false`.
	/// - Returns: Whether `body` returned `true` for every read.
	private func forEachRead(where isIncluded: (Read) -> Bool, _ body: (RecordedRead) -> Bool) -> Bool {
		// Most candidates are set aside after a read or two, and most logs are one run of distinct reads: a log this one
		// recorded or answered alike, or a short one a place kept as a copy. Their reads are read in place, with no stack
		// and no set of the reads visited, which cost more than the reads.
		if let reads = distinctReadsInOneRun {
			for recorded in reads where isIncluded(recorded.read.read) {
				guard body(recorded) else { return false }
			}
			return true
		}
		var readsVisited = Set<AnsweredRead>()
		// A segment refers to the segments of the places beneath it, which can be as deep as the module has types, so the
		// walk keeps a stack of its own rather than recursing.
		var stack = [(parts: allParts, index: 0, answeredAbove: Int.max)]
		while let frame = stack.last {
			guard frame.index < frame.parts.count else {
				stack.removeLast()
				continue
			}
			stack[stack.count - 1].index += 1
			switch frame.parts[frame.index] {
			case let .reads(reads):
				for recorded in reads where recorded.read.depth < frame.answeredAbove && isIncluded(recorded.read.read) {
					guard readsVisited.insert(recorded.read).inserted else { continue }
					guard body(recorded) else { return false }
				}
			case let .segment(segment, answeredAbove):
				let answeredAbove = min(answeredAbove, frame.answeredAbove)
				if segment.shallowestDepth < answeredAbove {
					stack.append((segment.parts, 0, answeredAbove))
				}
			}
		}
		return true
	}

	/// This log's reads when they are one run of distinct reads, every one of which a walk reads: the one part of reads a
	/// place's copy (`reads(answeredAbove:)`) holds, or the reads it recorded.
	private var distinctReadsInOneRun: [RecordedRead]? {
		let allParts = allParts
		guard allParts.count == 1, case let .reads(reads) = allParts[0] else {
			return allParts.isEmpty ? [] : nil
		}
		return reads
	}

	/// The most reads a place's log keeps as a copy (`reads(answeredAbove:)`).
	private static let copiedReadLimit = 32

	/// The reads of `parts` answered above `depth`, in order, each read (and depth) once with the first answer it was added
	/// with, or `nil` when there are more than `limit`.
	private static func distinctReads(of parts: [Part], answeredAbove depth: Int, upTo limit: Int) -> [RecordedRead]? {
		var reads = [RecordedRead]()
		var readsVisited = Set<AnsweredRead>()
		var stack = [(parts: parts, index: 0, answeredAbove: depth)]
		while let frame = stack.last {
			guard frame.index < frame.parts.count else {
				stack.removeLast()
				continue
			}
			stack[stack.count - 1].index += 1
			switch frame.parts[frame.index] {
			case let .reads(partReads):
				for recorded in partReads where recorded.read.depth < frame.answeredAbove && readsVisited.insert(recorded.read).inserted {
					guard reads.count < limit else { return nil }
					reads.append(recorded)
				}
			case let .segment(segment, answeredAbove):
				let answeredAbove = min(answeredAbove, frame.answeredAbove)
				if segment.shallowestDepth < answeredAbove {
					stack.append((segment.parts, 0, answeredAbove))
				}
			}
		}
		return reads
	}

	/// The reads this log was told, in order: its parts, then the reads recorded since its last part.
	private var allParts: [Part] {
		var allParts = parts
		if !ownReads.isEmpty {
			allParts.append(.reads(ownReads))
		}
		return allParts
	}

	/// Ends the run of reads recorded since the last part, so that what is added next follows them.
	private mutating func closeOwnReads() {
		guard !ownReads.isEmpty else { return }
		parts.append(.reads(ownReads))
		ownReads = []
	}

	/// A read, with the depth of the scope whose declaration answered it (-1 above the tree).
	private struct AnsweredRead: Hashable {
		let read: Read
		let depth: Int
	}

	/// A read with its answer, held by reference: a log's reads are copied into every log that takes them, and a
	/// reference copies as one retain where the read and its answer copied every field.
	private final class RecordedRead: Sendable {
		init(read: AnsweredRead, answer: Answer) {
			self.read = read
			self.answer = answer
		}

		let read: AnsweredRead
		let answer: Answer
	}

	/// A run of a log's reads, in the order they were added.
	private enum Part {
		/// Reads recorded or added one by one.
		case reads([RecordedRead])
		/// The reads of another log, answered above `answeredAbove`: what a place keeps of a child's log.
		case segment(Segment, answeredAbove: Int)
	}

	/// The reads a log held when a place kept those answered above it (`reads(answeredAbove:)`), frozen, so that every
	/// place above it, and the memo entry of the place, refers to them rather than copying them. It holds immutable values
	/// only. It lives as long as the memo entry or the log of a place above that refers to it: for one pass, and for the
	/// memo shared by the mock roots, as long as that memo.
	private final class Segment: Sendable {
		/// The parts of this segment, in order. A part refers to the segment of a place beneath, so segments form a chain
		/// as deep as the tree, which the slot releases one level at a time (`DeferredReleaseSlot`).
		var parts: [Part] {
			partsSlot.value
		}

		private let partsSlot: DeferredReleaseSlot<[Part]>

		/// The shallowest depth that answered a read of `parts`, `Int.max` for none, so a walk that leaves out every read
		/// answered at or below a depth skips a segment that holds none above it.
		let shallowestDepth: Int

		init(parts: [Part]) {
			partsSlot = DeferredReleaseSlot(parts)
			var shallowestDepth = Int.max
			for part in parts {
				switch part {
				case let .reads(reads):
					for recorded in reads {
						shallowestDepth = min(shallowestDepth, recorded.read.depth)
					}
				case let .segment(segment, answeredAbove):
					if segment.shallowestDepth < answeredAbove {
						shallowestDepth = min(shallowestDepth, segment.shallowestDepth)
					}
				}
			}
			self.shallowestDepth = shallowestDepth
		}

		/// The elements this segment adds to what the logs hold: each read it holds itself, and each segment it refers to.
		var storedElementCount: Int {
			parts.reduce(0) { count, part in
				switch part {
				case let .reads(reads):
					count + reads.count
				case .segment:
					count + 1
				}
			}
		}
	}

	/// The parts of this log before `ownReads`, in order.
	private var parts = [Part]()
	/// The reads recorded since the last part, in order.
	private var ownReads = [RecordedRead]()
	/// The reads `ownReads` holds, and those recorded before it, so that each is recorded once. A log a place keeps
	/// (`reads(answeredAbove:)`) holds none.
	private var ownReadsRecorded = Set<AnsweredRead>()
	private let isRecording: Bool
}

extension Property {
	/// The label and the type as declared (see `ConstructionLog.Answer`).
	private var spelling: String {
		"\(label): \(typeDescription.asSource)"
	}

	/// The spellings of each set's properties, one entry per set, for a construction memo's key (see `ConstructionMemo.Key`).
	static func spellingsForConstructionMemo(of propertySets: Set<Property>...) -> [[UInt8]] {
		var spellings = [[UInt8]]()
		for properties in propertySets {
			spellings.append(Array(properties.map(\.spelling).sortedByUTF8().joined(separator: ",").utf8))
		}
		return spellings
	}
}

extension Property {
	/// Whether `other`, which `==` equates with this property, is spelled as it is, byte for byte.
	fileprivate func isSpelledAlike(_ other: Property) -> Bool {
		label.utf8.elementsEqual(other.label.utf8) && typeDescription.isSpelledAlike(other.typeDescription)
	}
}

extension TypeDescription {
	/// Whether `other`, which `==` equates with this type, is spelled as it is, byte for byte.
	fileprivate func isSpelledAlike(_ other: TypeDescription) -> Bool {
		isBuiltAlike(other) || asSource.utf8.elementsEqual(other.asSource.utf8)
	}

	/// Whether `other` is built of the same cases and names as this type, so that it is spelled alike without either
	/// spelling being made. `false` for a pair this does not compare, which `isSpelledAlike` then spells.
	fileprivate func isBuiltAlike(_ other: TypeDescription) -> Bool {
		switch (self, other) {
		case let (.simple(name, generics), .simple(otherName, otherGenerics)):
			name.utf8.elementsEqual(otherName.utf8) && generics.isBuiltAlike(otherGenerics)
		case let (.nested(name, parentType, generics), .nested(otherName, otherParentType, otherGenerics)):
			name.utf8.elementsEqual(otherName.utf8) && parentType.isBuiltAlike(otherParentType) && generics.isBuiltAlike(otherGenerics)
		case let (.optional(wrapped), .optional(otherWrapped)),
		     let (.any(wrapped), .any(otherWrapped)),
		     let (.some(wrapped), .some(otherWrapped)),
		     let (.array(wrapped), .array(otherWrapped)):
			wrapped.isBuiltAlike(otherWrapped)
		case (.simple, _), (.nested, _), (.optional, _), (.any, _), (.some, _), (.array, _), (.void, _), (.composition, _), (.implicitlyUnwrappedOptional, _), (.metatype, _), (.attributed, _), (.dictionary, _), (.tuple, _), (.closure, _), (.variadic, _), (.unknown, _):
			false
		}
	}
}

extension [TypeDescription] {
	/// Whether each of `other`'s types is built as this array's type at its index (see `TypeDescription.isBuiltAlike`).
	fileprivate func isBuiltAlike(_ other: [TypeDescription]) -> Bool {
		count == other.count && zip(self, other).allSatisfy { $0.isBuiltAlike($1) }
	}
}

extension Set<Property> {
	/// Whether `other`, which `==` equates with this set, spells each property as this set does.
	fileprivate func isSpelledAlike(_ other: Set<Property>) -> Bool {
		allSatisfy { property in
			other.firstIndex(of: property).map { property.isSpelledAlike(other[$0]) } ?? false
		}
	}
}

extension [String] {
	/// The strings in the order of their UTF-8 bytes. `String`'s `==` and `<` read canonically equivalent spellings as one,
	/// which generated code spells as declared, so spellings a memo compares are compared and ordered by their bytes.
	fileprivate func sortedByUTF8() -> [String] {
		sorted { $0.utf8.lexicographicallyPrecedes($1.utf8) }
	}
}

/// What a place's log keeps of the reads its subtree made: the elements each place adds to what the logs and the memo
/// hold when it keeps the reads answered above it (`ConstructionLog.reads(answeredAbove:)`). Copying those reads made a
/// chain of places hold reads that grew with the square of its depth; the tests count the elements to check that they
/// grow with the places. Handed to `observer`, which the tests set, never the tool.
public enum ConstructionLogStorage {
	/// Called with the elements each place's kept log adds, when set: by the tests, never by the tool.
	@TaskLocal public static var observer: TaskLocalFunction<@Sendable (Int) -> Void>?

	/// Hands `observer`, when set, the elements a place's kept log adds.
	static func record(_ elementCount: Int) {
		if let observer {
			observer(elementCount)
		}
	}
}
