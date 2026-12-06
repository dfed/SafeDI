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
