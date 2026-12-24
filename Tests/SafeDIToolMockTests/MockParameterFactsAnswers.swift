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

import SwiftParser
@testable import SafeDICore

/// What `MockParameterFacts` gives the `mock()` of each mocked type of one module, without generating the module.
public enum MockParameterFactsAnswers {
	/// The parameters of each mock of `source`, a line each as the generated code spells them, by the name of the mocked
	/// type; of a public mock, those of its `public` tier.
	public static func parameters(ofMocksIn source: String) async throws -> [String: [String]] {
		let visitor = FileVisitor()
		visitor.walk(Parser.parse(source: source))
		var instantiables = [TypeDescription: Instantiable]()
		for instantiable in visitor.instantiables {
			for type in instantiable.instantiableTypes {
				instantiables[type] = instantiable
			}
		}
		let generator = DependencyTreeGenerator(
			importStatements: [],
			mockImportStatements: [],
			typeDescriptionToFulfillingInstantiableMap: instantiables,
			compilesGeneratedMocks: true,
		)
		return try await generator.parametersFromMockParameterFacts(ofMocksOf: visitor.instantiables)
	}
}

extension DependencyTreeGenerator {
	/// The parameters of the mocks of `declarations`, this generator's, whose roots it promotes as `generateMockCode` does.
	fileprivate func parametersFromMockParameterFacts(ofMocksOf declarations: [Instantiable]) async throws -> [String: [String]] {
		var receivedPropertiesCache = ReceivedPropertiesCache()
		var foreignPublicMockPlans = PublicMockPlans()
		let mockScopes = try await mockScopes(
			additionalMocksToGenerate: [],
			mockEmittingModule: nil,
			receivedPropertiesCache: &receivedPropertiesCache,
			foreignPublicMockPlans: &foreignPublicMockPlans,
		)
		let context = makePublicMockContext(proof: ownAccessProof().proof)
		var childrenRequiringEachOtherValidation = ChildrenRequiringEachOtherValidation()
		var promotedTreesValidation = PromotedTreesValidation()
		var recordsWithValidatedDeclarations = Set<ObjectIdentifier>()
		var roots = [(instantiable: Instantiable, promoted: PromotedMockRoot)]()
		for declared in declarations where declared.generatesMock {
			let rootMockScopes = mockScopes.forMockRoot(declared)
			guard let scope = rootMockScopes.typeDescriptionToScopeMap[declared.concreteInstantiable], let rootRecord = rootMockScopes.frozenScopeMap.record(of: scope) else { continue }
			let instantiable = mockRootInstantiable(for: declared, scope: scope)
			let promoted = try await promoteMockRoot(
				for: instantiable,
				scope: scope,
				rootRecord: rootRecord,
				generatedMockReason: .generateMock,
				mockScopes: rootMockScopes,
				publicMockContext: context,
				emittingModule: nil,
				receivedPropertiesCache: &receivedPropertiesCache,
				childrenRequiringEachOtherValidation: &childrenRequiringEachOtherValidation,
				promotedTreesValidation: &promotedTreesValidation,
				recordsWithValidatedDeclarations: &recordsWithValidatedDeclarations,
			)
			roots.append((instantiable, promoted))
		}

		var recordFacts = TypeFactsRecordFacts.ByRecord()
		var parameters = [String: [String]]()
		for isPublic in [false, true] {
			let group = roots.filter { ($0.instantiable.generateMock == .public) == isPublic }
			guard !group.isEmpty else { continue }
			let facts = MockParameterFacts(roots: group.map(\.promoted.worldRoot), recordFacts: &recordFacts)
			let publicFacts = isPublic ? PublicMockParameterFacts(facts: facts, context: context) : nil
			for (index, root) in group.enumerated() {
				let names = facts.names(ofRoot: index, instantiable: root.instantiable, spelledAs: root.promoted.allReceived, surfacedByPublicMockCalls: root.promoted.surfacedByPublicMockCalls)
				let mockDefaults = root.promoted.flatParameterMockDefaults
				parameters[root.instantiable.concreteInstantiable.asSource] = if let publicFacts {
					publicFacts.plan(ofRoot: index, instantiable: root.instantiable, names: names, builders: nil, mockDefaults: mockDefaults)
						.parameters
						.map { "\($0.name.spelledAsArgumentLabel): \($0.typeSource)\($0.defaultSource.map { " = \($0)" } ?? "")" }
				} else {
					ScopeGenerator.lowerRootSignature(of: root.instantiable, flatParameterMockDefaults: mockDefaults, tree: names.treeNames, inputs: names.inputs)
						.parameterLines(indent: "")
				}
			}
		}
		return parameters
	}
}
