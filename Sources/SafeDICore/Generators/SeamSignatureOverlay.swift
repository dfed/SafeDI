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

/// What a seam's signature reads of its tree (`SeamSignatureFacts`), folded over the declarations its root reaches in the
/// pass's table, each read from its record's facts (`TypeFactsRecordFacts`), made once per record, so that a signature
/// pass builds no world of the seam's root. The declarations are the world's (`TypeFactsDeclaration.edges`, the walk
/// `TypeFactsGraph` is built from), each visited once. A test compares every field and the signature `seamRoot` reads
/// from it with the world's (`SeamSignatureOverlayObservation.comparesWorld`).
///
/// The escaping types and the builder function names are folded here; the receives, the receivers and the parameter reads
/// are read from `SeamSignatureFolds`, made over the walk of the seam's root.
struct SeamSignatureOverlay: SeamSignatureFacts {
	/// - Parameters:
	///   - root: The seam's root, in the pass's table.
	///   - walk: The walk of `root`'s declarations, which the receives, receivers and parameter reads are folded over.
	///   - recordFacts: Where each record's facts are read, and made where missing.
	init(root: ConstructionScope, walk: TypeFactsWalk, recordFacts: inout TypeFactsRecordFacts.ByRecord) {
		folds = SeamSignatureFolds(walk: walk, recordFacts: &recordFacts)
		var includingHoleSites = Set<String>()
		var excludingHoleSites = Set<String>()
		var typesDeclaredEscaping = Set<TypeDescription>()
		// Each declaration once for the names, which every edge leads to, and once more where an edge that is no fill
		// reaches it, since a fill's construction declares nothing `@escaping` of the seam's (`typesDeclaredEscapingBeneathRoot`).
		var reached = Set<TypeFactsDeclaration.Key>()
		var reachedOutsideFills = Set<TypeFactsDeclaration.Key>()
		let rootDeclaration = TypeFactsDeclaration(scope: root, property: nil, propertyID: nil, erasedToConcreteExistential: false, isFill: false)
		reached.insert(rootDeclaration.key)
		reachedOutsideFills.insert(rootDeclaration.key)
		var declarationsToVisit = [(declaration: rootDeclaration, isOutsideFills: true)]
		while let (declaration, isOutsideFills) = declarationsToVisit.popLast() {
			if let property = declaration.property {
				let name = ScopeGenerator.functionName(toBuildPropertyNamed: property.label)
				includingHoleSites.insert(name)
				switch declaration.key.leaf {
				case .none, .alias:
					excludingHoleSites.insert(name)
				case .hole:
					break
				}
			}
			if isOutsideFills, declaration.key.leaf == .none {
				typesDeclaredEscaping.formUnion(recordFacts.facts(of: declaration.scope).ownTypesDeclaredEscaping)
			}
			for edge in declaration.edges {
				let edgeIsOutsideFills = isOutsideFills && edge.filledHole == nil
				let isNew = reached.insert(edge.target.key).inserted
				let isNewOutsideFills = edgeIsOutsideFills && reachedOutsideFills.insert(edge.target.key).inserted
				if isNew || isNewOutsideFills {
					declarationsToVisit.append((edge.target, edgeIsOutsideFills))
				}
			}
		}
		builderFunctionNamesOfRoot = (includingHoleSites, excludingHoleSites)
		typesDeclaredEscapingOfRoot = typesDeclaredEscaping
	}

	let typesDeclaredEscapingOfRoot: Set<TypeDescription>
	let builderFunctionNamesOfRoot: (includingHoleSites: Set<String>, excludingHoleSites: Set<String>)

	var requiredReceivedPropertiesOfRoot: Set<Property> {
		folds.requiredReceivedPropertiesOfRoot
	}

	var requiredAliasFulfillingPropertiesOfRoot: Set<Property> {
		folds.requiredAliasFulfillingPropertiesOfRoot
	}

	func receiversOfRoot(instantiables: [TypeDescription: Instantiable]) -> [DependencyTreeGenerator.SeamReceiver] {
		folds.receiversFolded(instantiables: instantiables)
	}

	var parameterReadsOfRoot: DependencyTreeGenerator.ParameterReads {
		DependencyTreeGenerator.ParameterReads(facts: folds)
	}

	/// Whether each fill and node of the walk builds in a `@Sendable` function, which a world of the same walk reads.
	var fillSendability: TypeFactsFillSendability.Columns {
		folds.fillSendability
	}

	/// The receives, receivers and parameter reads, folded over the walk of the seam's root.
	private let folds: SeamSignatureFolds
}

/// What a test observes of a seam's signature overlay (`SeamSignatureOverlay`): on every signature pass of every seam
/// whose signature is read from facts, each field and the signature `seamRoot` reads, from the overlay and from the world.
public enum SeamSignatureOverlayObservation {
	/// Handed each comparison, in which the world's reads stand in the tree's place and the overlay's in the facts'. Only a
	/// test sets it.
	@TaskLocal public static var comparesWorld: TaskLocalFunction<@Sendable (SeamTreeReadsComparison) -> Void>?

	/// A field the overlay's value is handed emptied, so a test sees the comparison fail. Only a test sets it.
	@TaskLocal public static var perturbsOverlayField: SeamTreeReadsObservation.FactsField?
}
