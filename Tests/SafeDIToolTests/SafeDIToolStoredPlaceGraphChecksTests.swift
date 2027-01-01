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

import Testing
@testable import SafeDICore
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// The check that holds each library type's signature and each public mock's record in a module info file to what its run computed
/// (`StoredPlaceGraphChecks`), which every run of the multi-module harness makes.
struct SafeDIToolStoredPlaceGraphChecksTests {
	@Test
	func firstDifference_namesWhereTwoValuesDiffer_andCountsSourcePositionsAsAbsent() {
		struct Pair {
			let label: String
			let location: Dependency.DeclarationLocation?
			let members: Set<Int>
			let others: [String]
		}
		let location = Dependency.DeclarationLocation(filePath: "File.swift", line: 1, column: 1)
		let read = Pair(label: "first", location: nil, members: [1, 2, 3], others: ["a"])
		#expect(StoredPlaceGraphChecks.firstDifference(between: read, and: Pair(label: "first", location: location, members: [3, 2, 1], others: ["a"]), at: "pair") == nil)
		#expect(StoredPlaceGraphChecks.firstDifference(between: read, and: Pair(label: "second", location: location, members: [1, 2, 3], others: ["a"]), at: "pair") == "pair.label is read as `first`, and was computed as `second`")
		#expect(StoredPlaceGraphChecks.firstDifference(between: read, and: Pair(label: "first", location: nil, members: [1, 2, 4], others: ["a"]), at: "pair") == "pair.members.2 is read as `3`, and was computed as `4`")
		#expect(StoredPlaceGraphChecks.firstDifference(between: read, and: Pair(label: "first", location: nil, members: [1, 2, 3], others: ["a", "b"]), at: "pair") == "pair.others is read with 1 members, and was computed with 2")
		#expect(StoredPlaceGraphChecks.firstDifference(between: String?.some("a") as Any, and: String?.none as Any, at: "value") == "value is read as `a`, and was computed as absent")
		#expect(StoredPlaceGraphChecks.firstDifference(between: String?.none as Any, and: String?.some("a") as Any, at: "value") == "value is read as absent, and was computed as `a`")
		#expect(StoredPlaceGraphChecks.firstDifference(between: 1, and: "1", at: "value") == "value is read as a `Int`, and was computed as a `String`")
		#expect(StoredPlaceGraphChecks.firstDifference(between: Result<Int, Never>.success(1), and: Int?.some(1) as Any, at: "value") != nil)
	}

	@Test
	func expectGraphsReadBackAsComputed_recordsIssue_whenFileHoldsAnotherRecordOrNone() {
		let computed = Self.record(of: "Seam", takingValuesPositionally: [false])
		// The same record records nothing.
		StoredPlaceGraphChecks.expectGraphsReadBackAsComputed([.init(subject: "the record of `Seam`", computed: computed, read: computed)], byRunOfModuleNamed: "Feature", sourceLocation: #_sourceLocation)
		withKnownIssue {
			StoredPlaceGraphChecks.expectGraphsReadBackAsComputed([.init(subject: "the record of `Seam`", computed: computed, read: Self.record(of: "Seam", takingValuesPositionally: []))], byRunOfModuleNamed: "Feature", sourceLocation: #_sourceLocation)
		} matching: { issue in
			issue.description.contains("What the run of module `Feature` wrote reads back as something else than it computed: the record of `Seam`.levels is read with 0 members, and was computed with 1")
		}
		withKnownIssue {
			StoredPlaceGraphChecks.expectGraphsReadBackAsComputed([.init(subject: "the record of `Seam`", computed: computed, read: nil)], byRunOfModuleNamed: "Feature", sourceLocation: #_sourceLocation)
		} matching: { issue in
			issue.description.contains("the record of `Seam` is read as absent, and was computed as")
		}
		withKnownIssue {
			StoredPlaceGraphChecks.expectGraphsReadBackAsComputed([.init(subject: "the record of `Seam`", computed: computed, read: Self.record(of: "Seam", takingValuesPositionally: [true]))], byRunOfModuleNamed: "Feature", sourceLocation: #_sourceLocation)
		} matching: { issue in
			issue.description.contains("the record of `Seam`.levels.0.takesValuesPositionally is read as `true`, and was computed as `false`")
		}
	}

	@Test
	func expectGraphsReadBackAsComputed_recordsIssue_whenFileHoldsAnotherSignatureOfSeamOrOtherSeams() throws {
		func signature(of seam: String, takingValuesPositionally: [Bool]) -> StoredSeamSignature {
			let seamType = TypeDescription.simple(name: seam)
			return StoredSeamSignature(seamType: seamType, signature: SeamSignature(seamType: seamType, parameters: [], tiers: [.public], scopeEnums: takingValuesPositionally.map { takesValuesPositionally in
				// No file holds the property a case is for, and that alone records nothing.
				var place = SeamSignature.ScopeEnum.Case(name: "place", kind: .place(sites: []))
				place.property = Property(label: "place", typeDescription: .simple(name: "Place"))
				var scopeEnum = SeamSignature.ScopeEnum(key: Self.key(of: seam), moduleNameOfSeamTypeAlias: nil, typeName: "Level", builderLabel: "builder", cases: [place], describesActor: false)
				scopeEnum.takesValuesPositionally = takesValuesPositionally
				return scopeEnum
			}))
		}
		// A seam whose generated signature is its own initializer's stores none, and has none on either side.
		let written = [signature(of: "Host", takingValuesPositionally: [false]), signature(of: "Panel", takingValuesPositionally: [false, true]), StoredSeamSignature(seamType: .simple(name: "Plain"), signature: nil)]
		let file = try ModuleInfoFile(moduleInfoData: ModuleInfoFile(
			moduleName: "Feature",
			packageName: nil,
			dependencyModuleNames: [],
			imports: [],
			mockImports: [],
			instantiables: [],
			configurations: [],
			filesWithUnexpectedNodes: nil,
			conditionalCompilationDecisions: [],
			instantiableTypeNamesInAnyClause: [],
			plainTypeDeclarations: [],
			seamSignatures: written,
			view: .empty,
		).moduleInfoData)
		// The signatures the file was written from record nothing.
		StoredPlaceGraphChecks.expectGraphsReadBackAsComputed(ofSeamSignatures: written, in: file, writtenByRunOfModuleNamed: "Feature", sourceLocation: #_sourceLocation)
		withKnownIssue {
			let computed = [written[0], signature(of: "Panel", takingValuesPositionally: [false, false]), written[2]]
			StoredPlaceGraphChecks.expectGraphsReadBackAsComputed(ofSeamSignatures: computed, in: file, writtenByRunOfModuleNamed: "Feature", sourceLocation: #_sourceLocation)
		} matching: { issue in
			issue.description.contains("What the run of module `Feature` wrote reads back as something else than it computed: the signature of seam `Panel`.scopeEnums.1.takesValuesPositionally is read as `true`, and was computed as `false`")
		}
		withKnownIssue {
			StoredPlaceGraphChecks.expectGraphsReadBackAsComputed(ofSeamSignatures: written + [signature(of: "Sheet", takingValuesPositionally: [false])], in: file, writtenByRunOfModuleNamed: "Feature", sourceLocation: #_sourceLocation)
		} matching: { issue in
			issue.description.contains("the signature of seam `Sheet` is read as absent, and was computed as")
		}
		withKnownIssue {
			StoredPlaceGraphChecks.expectGraphsReadBackAsComputed(ofSeamSignatures: [written[1], written[2]], in: file, writtenByRunOfModuleNamed: "Feature", sourceLocation: #_sourceLocation)
		} matching: { issue in
			issue.description.contains("the signature of seam `Host` is read as") && issue.description.contains("and was computed as absent")
		}
	}

	@Test
	func expectGraphsReadBackAsComputed_recordsIssue_whenFileHoldsAnotherRecordOfPublicMockOrMockTheRunDidNotCompute() throws {
		func plan(of mockedType: String, takingValuesPositionally: [Bool]) -> StoredPublicMockPlan {
			StoredPublicMockPlan(StoredPublicMockPlan.InFile(
				mockedType: .simple(name: mockedType),
				parameters: [],
				noTierParameters: [],
				tiers: [.public],
				guardTypeName: "\(mockedType)Guard",
				levelsRecord: Self.record(of: mockedType, takingValuesPositionally: takingValuesPositionally),
				receivers: [],
				typesDeclaredEscaping: [],
			))
		}
		let written = [plan(of: "Host", takingValuesPositionally: [false]), plan(of: "Panel", takingValuesPositionally: [false, true])]
		let file = try ModuleInfoFile(moduleInfoData: ModuleInfoFile(
			moduleName: "Feature",
			packageName: nil,
			dependencyModuleNames: [],
			imports: [],
			mockImports: [],
			instantiables: [],
			configurations: [],
			filesWithUnexpectedNodes: nil,
			conditionalCompilationDecisions: [],
			instantiableTypeNamesInAnyClause: [],
			plainTypeDeclarations: [],
			seamSignatures: ModuleSeamSignatures([]),
			publicMockPlans: ModulePublicMockPlans(written, compilesGeneratedMocks: false),
			view: .empty,
		).moduleInfoData)
		// The plans the file was written from record nothing, and neither does a plan the run computed that the file
		// leaves out.
		StoredPlaceGraphChecks.expectGraphsReadBackAsComputed(ofPublicMockPlans: written + [plan(of: "Sheet", takingValuesPositionally: [false])], in: file, writtenByRunOfModuleNamed: "Feature", sourceLocation: #_sourceLocation)
		withKnownIssue {
			StoredPlaceGraphChecks.expectGraphsReadBackAsComputed(ofPublicMockPlans: [written[0], plan(of: "Panel", takingValuesPositionally: [false, false])], in: file, writtenByRunOfModuleNamed: "Feature", sourceLocation: #_sourceLocation)
		} matching: { issue in
			issue.description.contains("What the run of module `Feature` wrote reads back as something else than it computed: the record of the public mock of `Panel`.levels.1.takesValuesPositionally is read as `true`, and was computed as `false`")
		}
		withKnownIssue {
			StoredPlaceGraphChecks.expectGraphsReadBackAsComputed(ofPublicMockPlans: [written[1]], in: file, writtenByRunOfModuleNamed: "Feature", sourceLocation: #_sourceLocation)
		} matching: { issue in
			issue.description.contains("the record of the public mock of `Host` is read as") && issue.description.contains("and was computed as absent")
		}
	}

	@Test
	func expectGraphsReadBackAsComputed_recordsIssue_whenPublicMocksRecordHoldsDeferredParametersField() throws {
		let plan = StoredPublicMockPlan(StoredPublicMockPlan.InFile(
			mockedType: .simple(name: "Host"),
			parameters: [],
			noTierParameters: [],
			tiers: [.public],
			guardTypeName: "HostGuard",
			levelsRecord: Self.record(of: "Host", takingValuesPositionally: [false], members: [
				LevelsRecord.Member(
					name: "place",
					property: Property(label: "place", typeDescription: .simple(name: "Place")),
					kind: .place(nil),
					values: SeamSignature.ScopeEnum.Values(
						typeName: "Values",
						fields: [
							SeamSignature.Hole.Field(property: Property(label: "taken", typeDescription: .simple(name: "Taken")), access: .public, declaringType: .simple(name: "Host"), declarationLocation: nil),
							SeamSignature.Hole.Field(property: Property(label: "deferred", typeDescription: .simple(name: "Deferred")), access: .public, declaringType: .simple(name: "Host"), declarationLocation: nil, deferral: .deferred(isSendable: false)),
						],
						labelsBoundLater: [],
					),
					memberValuesTypeName: nil,
					fillsPlaceNeverAskedForBefore: false,
					isLevelSentToActor: false,
					labelsOfSharedLazyValues: [],
				),
			]),
			receivers: [],
			typesDeclaredEscaping: [],
		))
		let file = try ModuleInfoFile(moduleInfoData: ModuleInfoFile(
			moduleName: "Feature",
			packageName: nil,
			dependencyModuleNames: [],
			imports: [],
			mockImports: [],
			instantiables: [],
			configurations: [],
			filesWithUnexpectedNodes: nil,
			conditionalCompilationDecisions: [],
			instantiableTypeNamesInAnyClause: [],
			plainTypeDeclarations: [],
			seamSignatures: ModuleSeamSignatures([]),
			publicMockPlans: ModulePublicMockPlans([plan], compilesGeneratedMocks: false),
			view: .empty,
		).moduleInfoData)
		withKnownIssue {
			StoredPlaceGraphChecks.expectGraphsReadBackAsComputed(ofPublicMockPlans: [plan], in: file, writtenByRunOfModuleNamed: "Feature", sourceLocation: #_sourceLocation)
		} matching: { issue in
			issue.description.contains("What the run of module `Feature` wrote holds a deferred parameter’s field: the record of the public mock of `Host` carries `deferred`")
		}
	}

	// MARK: Private

	/// The record of the type named `name`, with one level for each of `takingValuesPositionally`, each of which has `members`.
	private static func record(of name: String, takingValuesPositionally: [Bool], members: [LevelsRecord.Member] = []) -> LevelsRecord {
		LevelsRecord(
			builders: [],
			levels: takingValuesPositionally.map { takesValuesPositionally in
				LevelsRecord.Level(
					key: key(of: name),
					moduleName: "Feature",
					moduleNameOfSeamTypeAlias: nil,
					typeName: "Level",
					rootTypeName: nil,
					builderLabel: "builder",
					describesActor: false,
					takesValuesPositionally: takesValuesPositionally,
					labelsWithheld: [],
					members: members,
				)
			},
			declarationsNotHanded: [],
		)
	}

	private static func key(of name: String) -> SeamSignature.ScopeEnum.Key {
		let type = TypeDescription.simple(name: name)
		return SeamSignature.ScopeEnum.Key(seamType: type, holeType: SeamSignature.HoleType(instantiatedType: type, builtType: type), isSendable: false)
	}
}
