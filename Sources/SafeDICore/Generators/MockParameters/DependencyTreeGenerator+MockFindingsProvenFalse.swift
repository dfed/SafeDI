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

extension DependencyTreeGenerator {
	/// Whether the code that the app runs shows that `findings`, those of the fills of mocks of `mocked`, are false, in the order given.
	///
	/// A mock hands its values on as the tree of the same type does in the app: both have the same levels (`PublicMockPlacesWorld`). So
	/// where a finding says that a receive in a fill misses a value, each type is built once more as a library type of this module, whose
	/// values are followed (`LoopValueWalk`). The finding is false where the app has one of the same receive at the same place, and every
	/// such one is proven false.
	func areFindingsProvenFalse(_ refused: [(mocked: [Instantiable], findings: [DependencyTreeGeneratorError.FillFinding])]) async throws -> [Bool] {
		let receives = refused.map { refused in
			let receives = refused.findings.map { $0.isOfValueThatLoopWalkCanProveRight || $0.isOfValueHeldOnlyOptionally ? ReceiveAtPlace($0) : nil }
			return receives.contains { $0 == nil } ? nil : Set(receives.compactMap(\.self))
		}
		let typesToFollow = Set(zip(refused, receives).lazy.filter { $1 != nil }.flatMap { $0.0.mocked.map(\.concreteInstantiable) })
		guard !typesToFollow.isEmpty else { return refused.map { _ in false } }
		let generator = DependencyTreeGenerator(
			importStatements: [],
			mockImportStatements: [],
			typeDescriptionToFulfillingInstantiableMap: typeDescriptionToFulfillingInstantiableMap.mapValues { instantiable in
				typesToFollow.contains(instantiable.concreteInstantiable) ? instantiable.generatingDependencyTree() : instantiable
			},
			compilesGeneratedMocks: compilesGeneratedMocks,
			emittingModule: emittingModule,
			seams: seams.generating(typesToFollow),
			plainTypeDeclarations: plainTypeDeclarations,
			unreadImports: unreadImports,
			viewInstantiablesByModuleName: viewInstantiablesByModuleName,
			viewDeclaringModules: viewDeclaringModules,
			ownsRoots: false,
		)
		let receivesProvenRight: Set<ReceiveAtPlace>
		do {
			receivesProvenRight = try await generator.receivesProvenRight()
		} catch is DependencyTreeGeneratorError {
			return refused.map { _ in false }
		}
		return receives.map { $0?.isSubset(of: receivesProvenRight) == true }
	}

	/// The receives in the fills of this generator’s library types of which each finding is proven false.
	private func receivesProvenRight() async throws -> Set<ReceiveAtPlace> {
		let trees = try await dependencyTrees(unreadTypeComment: nil, ownAccessProof: ownAccessProof())
		return Set(trees.findingsProvenFalse.values.joined().compactMap(ReceiveAtPlace.init)).subtracting(trees.fillFindingsFromFacts.flatMap(\.recorded.findings).compactMap(ReceiveAtPlace.init))
	}

	/// What a finding says that a fill misses: a label that a type receives in the fill of a library type’s place.
	private struct ReceiveAtPlace: Hashable {
		init?(_ finding: DependencyTreeGeneratorError.FillFinding) {
			guard let receive = finding.receive else { return nil }
			type = receive.type
			label = receive.label
			ownerOfPlace = finding.hole.ownerType
			place = finding.hole.property
		}

		private let type: TypeDescription
		private let label: String
		private let ownerOfPlace: TypeDescription
		private let place: Property
	}
}

extension DependencyTreeGenerator.DependencyTreeGeneratorError.FillFinding {
	/// Whether the finding says that a place is handed a value only as an optional.
	fileprivate var isOfValueHeldOnlyOptionally: Bool {
		if case .fieldHeldOnlyOptionally = kind {
			true
		} else {
			false
		}
	}
}
