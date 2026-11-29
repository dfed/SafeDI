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

/// The first erased instantiator of a root's tree whose first generic argument is not the `@Forwarded` properties of the
/// type it builds (`ErasedInstantiatorForwardedPropertiesMismatchError`), found from the frozen records alone, so that no
/// root builds its generator tree to learn it.
///
/// The tree checks each child of a scope it builds as it makes or reuses the child's generator, in the order of the
/// scope's `propertiesToGenerate`, depth first, and throws the first mismatch; a scope that closes a cycle builds no
/// children, and a scope's fills are built after its properties (`Scope.createScopeGenerator`). The fold walks the same
/// records in the same order, closing a cycle where the tree does (`ContextStack.entryClosedOn`, which a call place
/// never asks), and reads each edge's answer from its record (`ScopeRecord.forwardedPropertiesMismatch(ofPropertyAt:)`),
/// so its first mismatch is the tree's.
///
/// It skips a record it has finished: every edge of a finished record is clean, and every record its walk reached was
/// finished too, or was on the walk's stack, where a scope that repeats it closes a cycle on it in any walk that comes
/// while it is still there, and is finished in any that comes later. So a walk beneath a finished record finds nothing,
/// in this root's tree or another's. Where a record holds fills, which the tree builds and checks after its
/// properties, seeing through each hole's modules, the fold leaves the tree to decide.
enum ForwardedPropertiesFold {
	/// What the fold finds of one root's tree.
	enum Finding {
		/// No erased instantiator of the tree mismatches.
		case none
		/// The first one that does, as the tree reports it.
		case mismatch(ErasedInstantiatorForwardedPropertiesMismatchError)
		/// The walk reached the fills of a record, which only the tree checks.
		case undecided

		/// The mismatch found, if any.
		var mismatch: ErasedInstantiatorForwardedPropertiesMismatchError? {
			switch self {
			case let .mismatch(mismatch):
				mismatch
			case .none, .undecided:
				nil
			}
		}

		/// Whether the fold decided the tree.
		var isDecided: Bool {
			switch self {
			case .none, .mismatch:
				true
			case .undecided:
				false
			}
		}
	}

	/// The first mismatch in the tree of `root`, skipping every record in `finishedRecords`, to which the records this
	/// walk finishes are added.
	static func firstMismatch(inTreeOf root: ConstructionScope, skipping finishedRecords: inout Set<ObjectIdentifier>) -> Finding {
		struct Frame {
			let scope: ConstructionScope
			let propertiesToGenerate: [ConstructionScope.PropertyToGenerate]
			var nextPropertyIndex = 0
			let contextStack: ContextStack
		}
		let interner = root.interner
		var frames = [Frame(scope: root, propertiesToGenerate: root.propertiesToGenerate, contextStack: ContextStack())]
		while let frame = frames.last {
			let frameIndex = frames.count - 1
			guard frame.nextPropertyIndex < frame.propertiesToGenerate.count else {
				guard frame.scope.holeArguments.isEmpty else { return .undecided }
				finishedRecords.insert(ObjectIdentifier(frame.scope.identity))
				frames.removeLast()
				continue
			}
			let propertyIndex = frame.nextPropertyIndex
			frames[frameIndex].nextPropertyIndex += 1
			guard case let .instantiated(property, childScope, _, propertyID) = frame.propertiesToGenerate[propertyIndex] else { continue }
			if let mismatch = frame.scope.forwardedPropertiesMismatch(ofPropertyAt: propertyIndex) {
				return .mismatch(mismatch)
			}
			let closesCycle = !childScope.isCallPlace && frame.contextStack.entryClosedOn(byPropertyID: propertyID, concreteTypeID: childScope.concreteTypeID, interner: interner) != nil
			guard !closesCycle, !finishedRecords.contains(ObjectIdentifier(childScope.identity)) else { continue }
			var childContextStack = frame.contextStack
			childContextStack.push(property, id: propertyID, concreteType: childScope.instantiable.concreteInstantiable, concreteTypeID: childScope.concreteTypeID, depth: frames.count, interner: interner)
			frames.append(Frame(scope: childScope, propertiesToGenerate: childScope.propertiesToGenerate, contextStack: childContextStack))
		}
		return .none
	}
}

/// What a test reads of the fold beside the tree it stands for.
public enum ForwardedPropertiesFoldObservation {
	/// Handed, when a test sets it, what the fold found of a root and the mismatch the root's tree throws: for each root
	/// whose fold finds a mismatch, whose tree is then built beside the fold to compare, and for each root whose tree
	/// throws one.
	@TaskLocal public static var comparesTree: TaskLocalFunction<@Sendable (ForwardedPropertiesFoldComparison) -> Void>?
}

/// One root's first forwarded-properties mismatch, from the fold and from the tree.
public struct ForwardedPropertiesFoldComparison: Sendable {
	init(root: TypeDescription, finding: ForwardedPropertiesFold.Finding, built: ErasedInstantiatorForwardedPropertiesMismatchError?) {
		self.root = root.asSource
		isDecidedByFold = finding.isDecided
		folded = finding.mismatch?.sourceDiagnostics
		self.built = built?.sourceDiagnostics
	}

	/// The root's type.
	public let root: String
	/// Whether the fold decided the tree, rather than leaving it to the tree (`ForwardedPropertiesFold.Finding.undecided`).
	public let isDecidedByFold: Bool
	/// The diagnostics of the fold's mismatch, or `nil` where it finds none or decides nothing.
	public let folded: [SourceDiagnostic]?
	/// The diagnostics of the mismatch the tree throws, or `nil` where it throws none.
	public let built: [SourceDiagnostic]?
}
