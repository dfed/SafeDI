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
import SwiftSyntax
@testable import SafeDICore

/// What `MockParameterFacts` gives the `mock()` of each mocked type of one module, without generating the module.
public struct MockParameterFactsAnswers: Sendable {
	/// The answers for the mocks of `source`, the module `App`, which imports the module `Library` of `librarySource`.
	public init(ofMocksIn source: String, importing librarySource: String = "") async throws {
		let library = Module(name: "Library", source: librarySource)
		let app = Module(name: "App", source: source)
		let visible = SeamResolution.VisibleDeclarations(instantiables: library.instantiableByType, plainTypeDeclarations: library.plainTypeDeclarations)
		var foreignPublicMocks = [TypeDescription: SeamResolution.ForeignPublicMock]()
		for instantiable in library.instantiables where instantiable.generateMock == .public {
			foreignPublicMocks[instantiable.concreteInstantiable] = SeamResolution.ForeignPublicMock(
				declaringModule: library.identity,
				visibleDeclarations: { visible },
				callComment: .plugin,
				declaringModuleMockCondition: MockCondition("DEBUG"),
			)
		}
		let generator = DependencyTreeGenerator(
			importStatements: [],
			mockImportStatements: [],
			typeDescriptionToFulfillingInstantiableMap: library.instantiableByType.merging(app.instantiableByType) { _, own in own },
			compilesGeneratedMocks: true,
			emittingModule: DependencyTreeGenerator.EmittingModule(
				identity: app.identity,
				isOwnFile: { $0 == app.filePath },
				isReadableFile: { _ in true },
				additionalMocksToGenerateLocation: nil,
				modulesReadByRunOfModule: nil,
			),
			seams: SeamResolution(currentModule: app.identity, generatedSeams: [], foreignSeams: [:], foreignPublicMocks: foreignPublicMocks),
			plainTypeDeclarations: library.plainTypeDeclarations + app.plainTypeDeclarations,
		)
		self = try await generator.answersFromMockParameterFacts(ofMocksOf: app.instantiables)
	}

	fileprivate init() {}

	/// The parameters of each mock, a line each as the generated code spells them, by the name of the mocked type; of a
	/// public mock, those of its narrowest tier.
	public fileprivate(set) var parameters = [String: [String]]()
	/// The messages of what keeps each public mock from being generated, by the name of the mocked type.
	public fileprivate(set) var findings = [String: [String]]()
	/// The receivers each public mock's stored plan lists, by the name of the mocked type.
	public fileprivate(set) var storedReceivers = [String: [String]]()
	/// The parameters on no tier each public mock's stored plan lists, by the name of the mocked type.
	public fileprivate(set) var storedParametersOnNoTier = [String: [String]]()

	/// A module of one file.
	private struct Module {
		init(name: String, source: String) {
			let filePath = "\(name).swift"
			let tree = Parser.parse(source: source)
			let visitor = FileVisitor(sourceLocationConverter: SourceLocationConverter(fileName: filePath, tree: tree), sourceFilePath: filePath)
			visitor.walk(tree)
			identity = ModuleIdentity(moduleName: name, packageName: name)
			self.filePath = filePath
			instantiables = visitor.instantiables.map { instantiable in
				var instantiable = instantiable
				instantiable.moduleName = name
				instantiable.packageName = name
				return instantiable
			}
			plainTypeDeclarations = visitor.plainTypeDeclarations.map { declaration in
				var declaration = declaration
				declaration.moduleName = name
				declaration.packageName = name
				return declaration
			}
		}

		let identity: ModuleIdentity
		let filePath: String
		let instantiables: [Instantiable]
		let plainTypeDeclarations: [PlainTypeDeclaration]

		var instantiableByType: [TypeDescription: Instantiable] {
			var instantiableByType = [TypeDescription: Instantiable]()
			for instantiable in instantiables {
				for type in instantiable.instantiableTypes {
					instantiableByType[type] = instantiable
				}
			}
			return instantiableByType
		}
	}
}

extension DependencyTreeGenerator {
	/// The answers for the mocks of `declarations`, this generator's, whose roots it promotes as `generateMockCode` does.
	fileprivate func answersFromMockParameterFacts(ofMocksOf declarations: [Instantiable]) async throws -> MockParameterFactsAnswers {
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
		var answers = MockParameterFactsAnswers()
		for isPublic in [false, true] {
			let group = roots.filter { ($0.instantiable.generateMock == .public) == isPublic }
			guard !group.isEmpty else { continue }
			let facts = MockParameterFacts(roots: group.map(\.promoted.worldRoot), recordFacts: &recordFacts)
			let publicFacts = isPublic ? PublicMockParameterFacts(facts: facts, context: context) : nil
			for (index, root) in group.enumerated() {
				let instantiable = root.instantiable
				let typeName = instantiable.concreteInstantiable.asSource
				let names = facts.names(ofRoot: index, instantiable: instantiable, spelledAs: root.promoted.allReceived, surfacedByPublicMockCalls: root.promoted.surfacedByPublicMockCalls)
				let mockDefaults = root.promoted.flatParameterMockDefaults
				guard let publicFacts else {
					answers.parameters[typeName] = ScopeGenerator.lowerRootSignature(of: instantiable, flatParameterMockDefaults: mockDefaults, tree: names.treeNames, inputs: names.inputs)
						.parameterLines(indent: "")
					continue
				}
				let parameters = PublicMockParameterFacts.parameters(of: instantiable, names: names, builders: nil, mockDefaults: mockDefaults)
				let plan = publicFacts.plan(ofRoot: index, instantiable: instantiable, names: names, parameters: parameters)
				let omittedParameters = publicFacts.omittedRequiredParameters(ofRoot: index, instantiable: instantiable, parameters: parameters)
				let receivers = PublicMockReceivers(
					facts: facts,
					labels: PublicMockParameterFacts.labelsATierOmits(of: plan).union(omittedParameters.map(\.property.label)),
				)
				let stored = StoredPublicMockPlan(publicFacts.ownPlan(ofRoot: index, instantiable: instantiable, plan: plan, parameters: parameters, receivers: receivers))
				answers.parameters[typeName] = plan.parameters.map { "\($0.name.spelledAsArgumentLabel): \($0.typeSource)\($0.defaultSource.map { " = \($0)" } ?? "")" }
				answers.findings[typeName] = publicFacts.findings(ofRoot: index, instantiable: instantiable, omittedParameters: omittedParameters, receivers: receivers)
					.flatMap { $0.sourceDiagnostics.map(\.message) }
				answers.storedReceivers[typeName] = stored.receivers.map { "\($0.declaringType.asSource) \($0.dependency.property.asSource)" }
				answers.storedParametersOnNoTier[typeName] = stored.noTierParameters.map(\.name)
			}
		}
		return answers
	}
}
