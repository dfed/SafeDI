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

import Foundation
import SafeDICore
import Testing
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// The approved differences the check of node records rewrites before it reports a root as differing
/// (`ApprovedDifferences`). No records write the optional channel under rule A yet, so the records' side of each case
/// here is written by hand, as rule A states it, and the tree's side is what the tool generates for the fixture.
struct ApprovedDifferencesTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests – entry 13, the optional channel

	@Test
	mutating func rewrite_writesTheTreesText_whenNilIsPassedBesideOneWrapper() async throws {
		let treeText = try await treeText(of: Self.wrapperAndNilFixture)
		let nodeRecordsText = Self.generatedFilePreamble + Self.wrapperAndNilUnderRuleA
		#expect(nodeRecordsText != treeText)
		// The call that passes `nil` moves to the wrapper's function, whose parameter becomes optional, and the function of
		// the declared form, which nothing calls any more, is removed.
		#expect(OptionalChannelRewrite.rewritten(nodeRecordsText, treeText: treeText) == treeText)
		#expect(ApprovedDifferences.normalized(nodeRecordsText: nodeRecordsText, treeText: treeText)?.entries == [13])
	}

	@Test
	mutating func rewrite_writesTheTreesText_whenNilIsPassedBesideTwoWrappersAndValue() async throws {
		let treeText = try await treeText(of: Self.twoWrappersValueAndNilFixture)
		let nodeRecordsText = Self.generatedFilePreamble + Self.twoWrappersValueAndNilUnderRuleA
		#expect(nodeRecordsText != treeText)
		// The `nil` moves to the function of the wrapper the tree declares optional, the first place's; the function of the
		// declared form stays for the place that passes a value, declared where that place calls it.
		#expect(OptionalChannelRewrite.rewritten(nodeRecordsText, treeText: treeText) == treeText)
		#expect(ApprovedDifferences.normalized(nodeRecordsText: nodeRecordsText, treeText: treeText)?.entries == [13])
	}

	@Test
	mutating func rewrite_returnsNil_whenNoCallPassesNilBesideWrapper() async throws {
		let treeText = try await treeText(of: Self.wrapperAndNilFixture)
		#expect(OptionalChannelRewrite.rewritten(treeText, treeText: treeText) == nil)
	}

	@Test
	mutating func normalized_returnsNil_whenRewrittenTextStillDiffersFromTrees() async throws {
		let treeText = try await treeText(of: Self.wrapperAndNilFixture)
		// A second difference, which no entry approves: the root's argument is another value.
		let nodeRecordsText = (Self.generatedFilePreamble + Self.wrapperAndNilUnderRuleA).replacingOccurrences(of: "self.init(first: first, third: third)", with: "self.init(first: first, third: __safeDI_third())")
		#expect(OptionalChannelRewrite.rewritten(nodeRecordsText, treeText: treeText) != nil)
		#expect(ApprovedDifferences.normalized(nodeRecordsText: nodeRecordsText, treeText: treeText) == nil)
	}

	@Test
	func normalized_returnsNil_whenTextsAreEqual() {
		#expect(ApprovedDifferences.normalized(nodeRecordsText: "let a = A()", treeText: "let a = A()") == nil)
	}

	// MARK: Tests – entry 28, one function for properties of one type

	@Test(arguments: [Self.shuffledLabels, Self.shuffledLabels.reversed()], [true, false])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootThatSharesOneFunction_whenTwentyPropertiesOfOneTypeAreDeclaredUnderShuffledLabels(labels: [String], rootFileIsReadFirst: Bool) async throws {
		// Files are read in path order, so the two orders of the root's file and its types' file show that the function is
		// named by the root's declaration order alone.
		let fixtureFiles = Self.twentyPropertiesFixtureFiles(labels: labels, rootFileIsReadFirst: rootFileIsReadFirst)
		let treeOutput = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.map { NodeRecordsChecks.outcome(of: $0).approvedEntries } == [[28]])
		let rootFile = try #require(output.generatedFiles?.values.first { $0.contains("extension Root {") })
		// The records declare one function, named for the property declared first, never for the label that sorts first,
		// and every property calls it.
		#expect(rootFile.components(separatedBy: ") -> Shared {").count - 1 == 1)
		#expect(rootFile.contains("func __safeDI_\(labels[0])() -> Shared {"))
		// The tree’s generated code shares the function too, where its type key lays the root out: only the place tree’s
		// own spelling, which the check of node records compares, writes a copy for each property.
		#expect(output.generatedFiles == treeOutput.generatedFiles)
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: output.generatedFiles ?? [:]),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: treeOutput.generatedFiles ?? [:]),
			probes: [DifferentialValueProbe("Root()")],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	mutating func rewrite_writesTheTreesText_whenPropertiesOfOneTypeShareTheFirstPropertysFunction() async throws {
		let texts = try await Self.sharedFunctionTexts(labels: Self.shuffledLabels, filesToDelete: &filesToDelete)
		#expect(texts.nodeRecords != texts.tree)
		#expect(SharedFunctionRewrite.rewritten(texts.nodeRecords, treeText: texts.tree) == texts.tree)
		#expect(ApprovedDifferences.normalized(nodeRecordsText: texts.nodeRecords, treeText: texts.tree)?.entries == [28])
	}

	@Test
	mutating func rewrite_returnsNil_whenSharedFunctionIsNamedForALaterProperty() async throws {
		let labels = Self.shuffledLabels
		let texts = try await Self.sharedFunctionTexts(labels: labels, filesToDelete: &filesToDelete)
		// The function is named for the second property, which the first calls: a name chosen by anything but the order
		// the walk builds the properties in is no approved difference.
		let renamed = texts.nodeRecords.replacingOccurrences(of: "__safeDI_\(labels[0])(", with: "__safeDI_\(labels[1])(")
		#expect(SharedFunctionRewrite.rewritten(renamed, treeText: texts.tree) == nil)
		#expect(ApprovedDifferences.normalized(nodeRecordsText: renamed, treeText: texts.tree) == nil)
	}

	@Test
	mutating func normalized_returnsNil_whenTreesCopiesDifferBeyondTheirNames() async throws {
		let labels = Self.shuffledLabels
		let texts = try await Self.sharedFunctionTexts(labels: labels, filesToDelete: &filesToDelete)
		// The tree's copy for the last property builds its leaf another way, so one function cannot stand for it.
		var treeLines = texts.tree.components(separatedBy: "\n")
		let lastCopy = try #require(treeLines.firstIndex(of: "        func __safeDI_\(labels[labels.count - 1])() -> Shared {"))
		let leafLine = try #require(treeLines[lastCopy...].firstIndex { $0.contains("Leaf()") })
		treeLines[leafLine] = treeLines[leafLine].replacingOccurrences(of: "Leaf()", with: "Leaf(other: ())")
		let treeText = treeLines.joined(separator: "\n")
		#expect(SharedFunctionRewrite.rewritten(texts.nodeRecords, treeText: treeText) != nil)
		#expect(ApprovedDifferences.normalized(nodeRecordsText: texts.nodeRecords, treeText: treeText) == nil)
	}

	@Test(arguments: [true, false])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_sharesSendableFunction_whenASendableLazyWrapperAndASendableBuilderOfOneTypeShareIt(lazyWrapperIsDeclaredFirst: Bool) async throws {
		let (output, treeOutput, entries) = try await layOutWrapperPair(first: lazyWrapperIsDeclaredFirst ? "SendableLazilyInstantiated" : "SendableInstantiator", second: lazyWrapperIsDeclaredFirst ? "SendableInstantiator" : "SendableLazilyInstantiated")
		#expect(entries == [[28]])
		let rootFile = try #require(output.generatedFiles?.values.first { $0.contains("extension Root {") })
		// The one function both wrappers call is `@Sendable`, as each of them needs.
		#expect(rootFile.components(separatedBy: ") -> Shared {").count - 1 == 1)
		#expect(rootFile.components(separatedBy: "@Sendable nonisolated func __safeDI_firstShared() -> Shared {").count - 1 == 1)
		// The tree’s generated code shares the function too, where its type key lays the root out: only the place tree’s
		// own spelling, which the check of node records compares, writes a copy for each property.
		#expect(output.generatedFiles == treeOutput.generatedFiles)
	}

	@Test(arguments: [true, false])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesAFunctionForEachWrapper_whenASendableBuilderAndABuilderOfOneTypeAreDeclared(sendableBuilderIsDeclaredFirst: Bool) async throws {
		let (output, treeOutput, entries) = try await layOutWrapperPair(first: sendableBuilderIsDeclaredFirst ? "SendableInstantiator" : "Instantiator", second: sendableBuilderIsDeclaredFirst ? "Instantiator" : "SendableInstantiator")
		// A `@Sendable` function and one that is not differ beyond their names, so the records share neither: each wrapper
		// keeps the function its own kind needs, as the tree writes them.
		#expect(entries == [[]])
		let rootFile = try #require(output.generatedFiles?.values.first { $0.contains("extension Root {") })
		#expect(rootFile.components(separatedBy: ") -> Shared {").count - 1 == 2)
		#expect(rootFile.components(separatedBy: "@Sendable nonisolated func __safeDI_").count - 1 == 1)
		#expect(output.generatedFiles == treeOutput.generatedFiles)
	}

	// MARK: Tests – entry 29, a function named apart from another body's

	@Test(arguments: [true, false])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootWhoseFunctionIsNamedApart_whenAnotherBodyNestsAFunctionOfItsName(nestingBodyIsDeclaredFirst: Bool) async throws {
		let fixtureFiles = ["Fixture.swift": Self.nameKeptApartFixture(nestingBodyIsDeclaredFirst: nestingBodyIsDeclaredFirst)]
		let treeOutput = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.map { NodeRecordsChecks.outcome(of: $0).approvedEntries } == [[29]])
		let rootFile = try #require(output.generatedFiles?.values.first { $0.contains("extension Root {") })
		#expect(rootFile.contains("func __safeDI_t2Builder_("))
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: output.generatedFiles ?? [:]),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: treeOutput.generatedFiles ?? [:]),
			probes: [DifferentialValueProbe("Root()")],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	func rewrite_returnsNil_whenNestedFunctionNamedApartLiesBesideAReferenceToTheOuterFunction() {
		// Inside `__safeDI_a`, the call of the root's `__safeDI_b` would read the nested `__safeDI_b_` once it took the
		// tree's name.
		let nodeRecordsText = """
		func __safeDI_b() -> B {
		    B()
		}
		func __safeDI_a() -> A {
		    func __safeDI_b_() -> B {
		        B()
		    }
		    return A(first: __safeDI_b_(), second: __safeDI_b())
		}
		"""
		let treeText = nodeRecordsText.replacingOccurrences(of: "__safeDI_b_", with: "__safeDI_b")
		#expect(NameKeptApartRewrite.rewritten(nodeRecordsText, treeText: treeText) == nil)
	}

	@Test
	func rewrite_restoresTheTreesName_whenNestedFunctionNamedApartIsTheNearestDeclarationAtEveryReference() {
		let nodeRecordsText = """
		func __safeDI_b() -> B {
		    B()
		}
		func __safeDI_a() -> A {
		    func __safeDI_b_() -> B {
		        B()
		    }
		    return A(first: __safeDI_b_(), second: __safeDI_b_())
		}
		"""
		let treeText = nodeRecordsText.replacingOccurrences(of: "__safeDI_b_", with: "__safeDI_b")
		#expect(NameKeptApartRewrite.rewritten(nodeRecordsText, treeText: treeText) == treeText)
	}

	@Test
	func rewrite_returnsNil_whenAReferenceLiesInsideABodyThatDeclaresTheTreesName() {
		// Inside `__safeDI_a`, which nests a `__safeDI_b` of its own, the call of the outer `__safeDI_b_` would read the
		// nested function under the tree's name.
		let nodeRecordsText = """
		func __safeDI_a() -> A {
		    func __safeDI_b() -> C {
		        C()
		    }
		    return A(b: __safeDI_b_(), c: __safeDI_b())
		}
		func __safeDI_b_() -> B {
		    B()
		}
		"""
		let treeText = nodeRecordsText.replacingOccurrences(of: "__safeDI_b_", with: "__safeDI_b")
		#expect(NameKeptApartRewrite.rewritten(nodeRecordsText, treeText: treeText) == nil)
	}

	// MARK: Tests – entry 43, a mock row's function copied for a second call

	@Test
	func normalized_approvesEntry43_whenCopyIsNamedApartAndDeclaredAfterItsCall() {
		#expect(ApprovedDifferences.normalized(nodeRecordsText: Self.copyNamedApartText, treeText: Self.copyNamedApartTreeText)?.entries == [43])
	}

	@Test
	func normalized_approvesEntry43_whenCopyIsDeclaredForItsOwnLabel() {
		#expect(ApprovedDifferences.normalized(nodeRecordsText: Self.copyForOwnLabelText, treeText: Self.copyForOwnLabelTreeText)?.entries == [43])
	}

	@Test
	func rewrite_returnsNil_whenCopysBodyReadsAnotherBinding() {
		// The copy reads `otherSession`, so its value is not the function's it would be replaced by.
		let nodeRecordsText = Self.copyForOwnLabelText.replacingOccurrences(
			of: "    if let safeDIBuilder = safeDIOverrides { safeDIBuilder(parent, session) } else { Leaf(parent: parent, session: session) }\n}\nfunc __safeDI_card(",
			with: "    if let safeDIBuilder = safeDIOverrides { safeDIBuilder(parent, otherSession) } else { Leaf(parent: parent, session: otherSession) }\n}\nfunc __safeDI_card(",
		)
		#expect(nodeRecordsText != Self.copyForOwnLabelText)
		#expect(RowCopyRewrite.rewritten(nodeRecordsText, treeText: Self.copyForOwnLabelTreeText) == nil)
	}

	@Test
	func normalized_returnsNil_whenACallNamesACopyTheTextDoesNotDeclare() {
		// The copy's declaration is gone and its call still names it: no function is a copy to remove, so nothing approves
		// the call of a function the text does not declare.
		let nodeRecordsText = Self.copyNamedApartText.replacingOccurrences(
			of: "\nfunc __safeDI_leafBuilder_(safeDIOverrides: ((Session) -> Leaf)?) -> Leaf {\n    if let safeDIBuilder = safeDIOverrides { safeDIBuilder(session) } else { Leaf(session: session) }\n}",
			with: "",
		)
		#expect(nodeRecordsText != Self.copyNamedApartText)
		#expect(nodeRecordsText.contains("__safeDI_leafBuilder_("))
		#expect(ApprovedDifferences.normalized(nodeRecordsText: nodeRecordsText, treeText: Self.copyNamedApartTreeText) == nil)
	}

	@Test
	func rewrite_returnsNil_whenTreesTextDeclaresTheCopyToo() {
		// The world built whole declares `__safeDI_cardLeafBuilder` as well, so the clean world's is no copy of a function
		// the world built whole shares.
		let treeText = Self.copyForOwnLabelText.replacingOccurrences(of: "    __safeDI_cardLeafBuilder(parent: $0, safeDIOverrides: safeDIOverrides.cardLeafBuilder)", with: "    __safeDI_panelLeafBuilder(parent: $0, safeDIOverrides: safeDIOverrides.cardLeafBuilder)")
		#expect(treeText != Self.copyForOwnLabelText)
		#expect(RowCopyRewrite.rewritten(Self.copyForOwnLabelText, treeText: treeText) == nil)
	}

	// MARK: Tests – entry 51, a @Sendable function hoisted out of its one @Sendable caller

	@Test
	func normalized_approvesEntry51_whenOneSendableFunctionIsHoistedBesideItsCaller() {
		#expect(ApprovedDifferences.normalized(nodeRecordsText: Self.oneHoistedText, treeText: Self.oneHoistedTreeText)?.entries == [51])
	}

	@Test
	func normalized_approvesEntry51_whenTwoSendableFunctionsAreHoistedBesideTheirCaller() {
		#expect(ApprovedDifferences.normalized(nodeRecordsText: Self.twoHoistedText, treeText: Self.twoHoistedTreeText)?.entries == [51])
	}

	@Test
	func rewrite_returnsNil_whenHoistedFunctionIsReferencedOutsideItsCaller() {
		let addedCall = "let m0Builder = SendableInstantiator<M0>(__safeDI_m0Builder)\n"
		let nodeRecordsText = Self.oneHoistedText.replacingOccurrences(of: addedCall, with: addedCall + "let r0 = __safeDI_r0()\n")
		let treeText = Self.oneHoistedTreeText.replacingOccurrences(of: addedCall, with: addedCall + "let r0 = __safeDI_r0()\n")
		#expect(nodeRecordsText != Self.oneHoistedText)
		#expect(SendableCalleeNestingRewrite.rewritten(nodeRecordsText, treeText: treeText) == nil)
	}

	@Test
	func rewrite_returnsNil_whenCallerIsNotSendable() {
		let nodeRecordsText = Self.oneHoistedText.replacingOccurrences(of: "@Sendable nonisolated func __safeDI_m0Builder()", with: "func __safeDI_m0Builder()")
		let treeText = Self.oneHoistedTreeText.replacingOccurrences(of: "@Sendable nonisolated func __safeDI_m0Builder()", with: "func __safeDI_m0Builder()")
		#expect(nodeRecordsText != Self.oneHoistedText)
		#expect(SendableCalleeNestingRewrite.rewritten(nodeRecordsText, treeText: treeText) == nil)
	}

	@Test
	func rewrite_returnsNil_whenCallerDeclaresANameTheHoistedFunctionReads() {
		// Nested in its caller, the function would read the caller's `x0`, not the one the mock binds.
		let callerStart = "@Sendable nonisolated func __safeDI_m0Builder() -> M0 {\n"
		let nodeRecordsText = Self.oneHoistedText.replacingOccurrences(of: callerStart, with: callerStart + "    let x0 = X0()\n")
		let treeText = Self.oneHoistedTreeText.replacingOccurrences(of: callerStart, with: callerStart + "    let x0 = X0()\n")
		#expect(nodeRecordsText != Self.oneHoistedText)
		#expect(treeText != Self.oneHoistedTreeText)
		#expect(SendableCalleeNestingRewrite.rewritten(nodeRecordsText, treeText: treeText) == nil)
	}

	@Test
	func rewrite_returnsNil_whenHoistedFunctionReadsABindingDeclaredAfterItsCaller() {
		let read = "let r0x0: X0 = x0 // Declared as R0.r0x0"
		let laterBinding = "let m0Builder = SendableInstantiator<M0>(__safeDI_m0Builder)\n"
		let nodeRecordsText = Self.oneHoistedText
			.replacingOccurrences(of: read, with: "let r0x0: X0 = x1 // Declared as R0.r0x0")
			.replacingOccurrences(of: laterBinding, with: laterBinding + "let x1 = X0()\n")
		let treeText = Self.oneHoistedTreeText
			.replacingOccurrences(of: read, with: "let r0x0: X0 = x1 // Declared as R0.r0x0")
			.replacingOccurrences(of: laterBinding, with: laterBinding + "let x1 = X0()\n")
		#expect(nodeRecordsText.contains("= x1 //"))
		#expect(treeText.contains("let x1 = X0()"))
		#expect(SendableCalleeNestingRewrite.rewritten(nodeRecordsText, treeText: treeText) == nil)
	}

	@Test
	func normalized_returnsNil_whenTreesTextDeclaresTheFunctionBesideItsCaller() {
		// The world built whole declares `__safeDI_r0` in the mock's body too, unmarked: there is nothing nested to restore.
		let treeText = Self.oneHoistedText.replacingOccurrences(of: "@Sendable nonisolated func __safeDI_r0()", with: "func __safeDI_r0()")
		#expect(treeText != Self.oneHoistedText)
		#expect(SendableCalleeNestingRewrite.rewritten(Self.oneHoistedText, treeText: treeText) == nil)
		#expect(ApprovedDifferences.normalized(nodeRecordsText: Self.oneHoistedText, treeText: treeText) == nil)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// A mock root's clean world, shrunk from `P0.mock()` of the graph seed 1010 draws: the row `r0`, which only the
	/// `@Sendable` function `__safeDI_m0Builder` calls, declared beside it, as the type key lays it out.
	private static let oneHoistedText = """
	let x0 = if let safeDIBuilder = safeDIOverrides.x0 { safeDIBuilder() } else { X0() }
	let __safeDI_m0Builder__overrides = safeDIOverrides.m0Builder
	@Sendable nonisolated func __safeDI_r0() -> R0 {
	    let r0x0: X0 = x0 // Declared as R0.r0x0
	    return if let safeDIBuilder = __safeDI_m0Builder__overrides.r0 { safeDIBuilder(r0x0) } else { R0(r0x0: r0x0) }
	}
	@Sendable nonisolated func __safeDI_m0Builder() -> M0 {
	    let r0 = LazilyInstantiated<R0>(__safeDI_r0)
	    return if let safeDIBuilder = __safeDI_m0Builder__overrides.safeDIBuilder { safeDIBuilder(r0) } else { M0(r0: r0) }
	}
	let m0Builder = SendableInstantiator<M0>(__safeDI_m0Builder)
	return P0(x0: x0, m0Builder: m0Builder)
	"""

	/// The world built whole beside `oneHoistedText`, which declares `__safeDI_r0` in its caller's body.
	private static let oneHoistedTreeText = """
	let x0 = if let safeDIBuilder = safeDIOverrides.x0 { safeDIBuilder() } else { X0() }
	let __safeDI_m0Builder__overrides = safeDIOverrides.m0Builder
	@Sendable nonisolated func __safeDI_m0Builder() -> M0 {
	    func __safeDI_r0() -> R0 {
	        let r0x0: X0 = x0 // Declared as R0.r0x0
	        return if let safeDIBuilder = __safeDI_m0Builder__overrides.r0 { safeDIBuilder(r0x0) } else { R0(r0x0: r0x0) }
	    }
	    let r0 = LazilyInstantiated<R0>(__safeDI_r0)
	    return if let safeDIBuilder = __safeDI_m0Builder__overrides.safeDIBuilder { safeDIBuilder(r0) } else { M0(r0: r0) }
	}
	let m0Builder = SendableInstantiator<M0>(__safeDI_m0Builder)
	return P0(x0: x0, m0Builder: m0Builder)
	"""

	/// A mock root's clean world, shrunk from `P0.mock()` of the graph seed 3547 draws: the rows `r0` and `r1Builder`,
	/// which only `__safeDI_m0` calls, both declared before it, where the world built whole declares each before the
	/// statement that first names it.
	private static let twoHoistedText = """
	let x0: Q0 = if let safeDIBuilder = safeDIOverrides.x0 { safeDIBuilder() } else { X0() }
	let __safeDI_m0__overrides = safeDIOverrides.m0
	@Sendable nonisolated func __safeDI_r0() -> R0 {
	    let r0x0: Q0 = x0 // Declared as R0.r0x0
	    return if let safeDIBuilder = __safeDI_m0__overrides.r0 { safeDIBuilder(r0x0) } else { R0(r0x0: r0x0) }
	}
	@Sendable nonisolated func __safeDI_r1Builder() -> R1 {
	    if let safeDIBuilder = __safeDI_m0__overrides.r1Builder { safeDIBuilder(x0) } else { R1(x0: x0) }
	}
	@Sendable nonisolated func __safeDI_m0() -> M0 {
	    let r0 = LazilyInstantiated<R0>(__safeDI_r0)
	    let r1Builder = Instantiator<R1>(__safeDI_r1Builder)
	    let r2 = if let safeDIBuilder = __safeDI_m0__overrides.r2 { safeDIBuilder(x0) } else { R2(x0: x0) }
	    return if let safeDIBuilder = __safeDI_m0__overrides.safeDIBuilder { safeDIBuilder(r0, r1Builder, r2) } else { M0(r0: r0, r1Builder: r1Builder, r2: r2) }
	}
	let m0 = SendableLazilyInstantiated<M0>(__safeDI_m0)
	return P0(x0: x0, m0: m0)
	"""

	/// The world built whole beside `twoHoistedText`.
	private static let twoHoistedTreeText = """
	let x0: Q0 = if let safeDIBuilder = safeDIOverrides.x0 { safeDIBuilder() } else { X0() }
	let __safeDI_m0__overrides = safeDIOverrides.m0
	@Sendable nonisolated func __safeDI_m0() -> M0 {
	    func __safeDI_r0() -> R0 {
	        let r0x0: Q0 = x0 // Declared as R0.r0x0
	        return if let safeDIBuilder = __safeDI_m0__overrides.r0 { safeDIBuilder(r0x0) } else { R0(r0x0: r0x0) }
	    }
	    let r0 = LazilyInstantiated<R0>(__safeDI_r0)
	    func __safeDI_r1Builder() -> R1 {
	        if let safeDIBuilder = __safeDI_m0__overrides.r1Builder { safeDIBuilder(x0) } else { R1(x0: x0) }
	    }
	    let r1Builder = Instantiator<R1>(__safeDI_r1Builder)
	    let r2 = if let safeDIBuilder = __safeDI_m0__overrides.r2 { safeDIBuilder(x0) } else { R2(x0: x0) }
	    return if let safeDIBuilder = __safeDI_m0__overrides.safeDIBuilder { safeDIBuilder(r0, r1Builder, r2) } else { M0(r0: r0, r1Builder: r1Builder, r2: r2) }
	}
	let m0 = SendableLazilyInstantiated<M0>(__safeDI_m0)
	return P0(x0: x0, m0: m0)
	"""

	/// A mock root's clean world, shrunk by hand from the shape seed 2793 draws: the row `leafBuilder`, which `panel`
	/// reaches, is declared again for the call beneath `cardBuilder`, named apart and after the function that calls it.
	private static let copyNamedApartText = """
	let session = Session()
	func __safeDI_leafBuilder(safeDIOverrides: ((Session) -> Leaf)?) -> Leaf {
	    if let safeDIBuilder = safeDIOverrides { safeDIBuilder(session) } else { Leaf(session: session) }
	}
	func __safeDI_panel(safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
	    let leafBuilder = Instantiator<Leaf> {
	        __safeDI_leafBuilder(safeDIOverrides: safeDIOverrides.leafBuilder)
	    }
	    return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(leafBuilder) } else { Panel(leafBuilder: leafBuilder) }
	}
	let panel = __safeDI_panel(safeDIOverrides: safeDIOverrides.panel)
	func __safeDI_cardBuilder(safeDIOverrides: Card.SafeDIMockConfiguration) -> Card {
	    let leafBuilder = Instantiator<Leaf> {
	        __safeDI_leafBuilder_(safeDIOverrides: safeDIOverrides.leafBuilder)
	    }
	    return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(leafBuilder) } else { Card(leafBuilder: leafBuilder) }
	}
	func __safeDI_leafBuilder_(safeDIOverrides: ((Session) -> Leaf)?) -> Leaf {
	    if let safeDIBuilder = safeDIOverrides { safeDIBuilder(session) } else { Leaf(session: session) }
	}
	"""

	/// The world built whole beside `copyNamedApartText`, which shares the row's one function.
	private static let copyNamedApartTreeText = """
	let session = Session()
	func __safeDI_leafBuilder(safeDIOverrides: ((Session) -> Leaf)?) -> Leaf {
	    if let safeDIBuilder = safeDIOverrides { safeDIBuilder(session) } else { Leaf(session: session) }
	}
	func __safeDI_panel(safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
	    let leafBuilder = Instantiator<Leaf> {
	        __safeDI_leafBuilder(safeDIOverrides: safeDIOverrides.leafBuilder)
	    }
	    return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(leafBuilder) } else { Panel(leafBuilder: leafBuilder) }
	}
	let panel = __safeDI_panel(safeDIOverrides: safeDIOverrides.panel)
	func __safeDI_cardBuilder(safeDIOverrides: Card.SafeDIMockConfiguration) -> Card {
	    let leafBuilder = Instantiator<Leaf> {
	        __safeDI_leafBuilder(safeDIOverrides: safeDIOverrides.leafBuilder)
	    }
	    return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(leafBuilder) } else { Card(leafBuilder: leafBuilder) }
	}
	"""

	/// A mock root's clean world, shrunk by hand from the shape seed 1544 draws: two rows of one type under two labels,
	/// `panelLeafBuilder` and `cardLeafBuilder`, each declared for its own label.
	private static let copyForOwnLabelText = """
	let session = Session()
	func __safeDI_frameBuilder(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
	    let panelLeafBuilder = Instantiator<Leaf> {
	        __safeDI_panelLeafBuilder(parent: $0, safeDIOverrides: safeDIOverrides.panelLeafBuilder)
	    }
	    return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(panelLeafBuilder) } else { Frame(panelLeafBuilder: panelLeafBuilder) }
	}
	func __safeDI_panelLeafBuilder(parent: Root, safeDIOverrides: ((Root, Session) -> Leaf)?) -> Leaf {
	    if let safeDIBuilder = safeDIOverrides { safeDIBuilder(parent, session) } else { Leaf(parent: parent, session: session) }
	}
	func __safeDI_cardLeafBuilder(parent: Root, safeDIOverrides: ((Root, Session) -> Leaf)?) -> Leaf {
	    if let safeDIBuilder = safeDIOverrides { safeDIBuilder(parent, session) } else { Leaf(parent: parent, session: session) }
	}
	func __safeDI_card(safeDIOverrides: Card.SafeDIMockConfiguration) -> Card {
	    let frameBuilder = Instantiator<Frame> {
	        __safeDI_frameBuilder(safeDIOverrides: safeDIOverrides.frameBuilder)
	    }
	    let cardLeafBuilder = Instantiator<Leaf> {
	        __safeDI_cardLeafBuilder(parent: $0, safeDIOverrides: safeDIOverrides.cardLeafBuilder)
	    }
	    return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(frameBuilder, cardLeafBuilder) } else { Card(frameBuilder: frameBuilder, cardLeafBuilder: cardLeafBuilder) }
	}
	let card: Card = __safeDI_card(safeDIOverrides: safeDIOverrides.card)
	"""

	/// The world built whole beside `copyForOwnLabelText`, which builds both rows with the first label's function.
	private static let copyForOwnLabelTreeText = """
	let session = Session()
	func __safeDI_frameBuilder(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
	    let panelLeafBuilder = Instantiator<Leaf> {
	        __safeDI_panelLeafBuilder(parent: $0, safeDIOverrides: safeDIOverrides.panelLeafBuilder)
	    }
	    return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(panelLeafBuilder) } else { Frame(panelLeafBuilder: panelLeafBuilder) }
	}
	func __safeDI_panelLeafBuilder(parent: Root, safeDIOverrides: ((Root, Session) -> Leaf)?) -> Leaf {
	    if let safeDIBuilder = safeDIOverrides { safeDIBuilder(parent, session) } else { Leaf(parent: parent, session: session) }
	}
	func __safeDI_card(safeDIOverrides: Card.SafeDIMockConfiguration) -> Card {
	    let frameBuilder = Instantiator<Frame> {
	        __safeDI_frameBuilder(safeDIOverrides: safeDIOverrides.frameBuilder)
	    }
	    let cardLeafBuilder = Instantiator<Leaf> {
	        __safeDI_panelLeafBuilder(parent: $0, safeDIOverrides: safeDIOverrides.cardLeafBuilder)
	    }
	    return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(frameBuilder, cardLeafBuilder) } else { Card(frameBuilder: frameBuilder, cardLeafBuilder: cardLeafBuilder) }
	}
	let card: Card = __safeDI_card(safeDIOverrides: safeDIOverrides.card)
	"""

	/// Lays out `Root`, which builds `Shared` through a `first` and a `second` wrapper, and compares its values, compiled,
	/// with the tree's; returns both outputs and the entries the check of node records approved for each report.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func layOutWrapperPair(first: String, second: String) async throws -> (output: TestOutput, treeOutput: TestOutput, entries: [[Int]]) {
		let fixtureFiles = ["Fixture.swift": Self.wrapperPairFixture(first: first, second: second)]
		let treeOutput = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		try await expectDifferentialValuesAgree(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: output.generatedFiles ?? [:]),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: treeOutput.generatedFiles ?? [:]),
			probes: [DifferentialValueProbe("Root()")],
			filesToDelete: &filesToDelete,
		)
		return (output, treeOutput, reports.map { NodeRecordsChecks.outcome(of: $0).approvedEntries })
	}

	/// `Root` builds `Shared` through `first` and then `second`, each a wrapper of `Shared`, and a loop of builders.
	private static func wrapperPairFixture(first: String, second: String) -> String {
		"""
		import SafeDI
		@Instantiable(isRoot: true) public final class Root: Instantiable {
		    public init(firstShared: \(first)<Shared>, secondShared: \(second)<Shared>, loopBuilder: Instantiator<Loop>) {
		        self.firstShared = firstShared
		        self.secondShared = secondShared
		        self.loopBuilder = loopBuilder
		    }
		    @Instantiated let firstShared: \(first)<Shared>
		    @Instantiated let secondShared: \(second)<Shared>
		    @Instantiated let loopBuilder: Instantiator<Loop>
		}
		@Instantiable public final class Shared: Instantiable, Sendable {
		    public init(leaf: Leaf) { self.leaf = leaf }
		    @Instantiated let leaf: Leaf
		}
		@Instantiable public final class Leaf: Instantiable, Sendable {
		    public init() {}
		}

		""" + loopTypes
	}

	/// A loop of builders: `Loop` builds a `Looper`, which receives the builder of `Loop`. A root that builds it keeps the
	/// path key's body (seed 1080 of the base corpus).
	private static let loopTypes = """
	@Instantiable public final class Loop: Instantiable {
	    public init(looper: Looper) { self.looper = looper }
	    @Instantiated let looper: Looper
	}
	@Instantiable public final class Looper: Instantiable {
	    public init(loopBuilder: Instantiator<Loop>) { self.loopBuilder = loopBuilder }
	    @Received let loopBuilder: Instantiator<Loop>
	}
	"""

	/// `nestingBodyIsDeclaredFirst` declares `t1Builder`, whose body nests the other function, before `t2Builder`.
	private static func nameKeptApartFixture(nestingBodyIsDeclaredFirst: Bool) -> String {
		let t1Builder = "    @Instantiated let t1Builder: Instantiator<T1>\n"
		let t2Builder = "    @Instantiated let t2Builder: Instantiator<T0>\n"
		var fixture = """
		import SafeDI
		@Instantiable(isRoot: true) public final class Root: Instantiable {
		    public init(t1Builder: Instantiator<T1>, anyT0Builder: ErasedInstantiator<(), AnyT0>, t2Builder: Instantiator<T0>, service: Service) {
		        self.t1Builder = t1Builder
		        self.anyT0Builder = anyT0Builder
		        self.t2Builder = t2Builder
		        self.service = service
		    }

		"""
		fixture += nestingBodyIsDeclaredFirst ? t1Builder : t2Builder
		fixture += "    @Instantiated(fulfilledByType: \"T0\", erasedToConcreteExistential: true) let anyT0Builder: ErasedInstantiator<(), AnyT0>\n"
		fixture += nestingBodyIsDeclaredFirst ? t2Builder : t1Builder
		fixture += "    @Instantiated let service: Service\n}\n"
		fixture += nameKeptApartTypes
		return fixture
	}

	/// `Root` builds `T1`, which captures `t3Builder`, and `T4`, whose `@Sendable` builder function builds `T1` again.
	private static let nameKeptApartTypes = """
	@Instantiable public final class T1: Instantiable {
	    public init(t2Builder: Instantiator<T2>, anyT0Builder: ErasedInstantiator<(), AnyT0>, service: Service) {
	        self.t2Builder = t2Builder
	        self.anyT0Builder = anyT0Builder
	        self.service = service
	    }
	    @Instantiated let t2Builder: Instantiator<T2>
	    @Received let anyT0Builder: ErasedInstantiator<(), AnyT0>
	    @Received let service: Service
	}
	@Instantiable public final class T0: Instantiable {
	    public init(t1BuilderAlias: Instantiator<T1>?, service: Service) {
	        self.t1BuilderAlias = t1BuilderAlias
	        self.service = service
	    }
	    @Received(fulfilledByDependencyNamed: "t1Builder", ofType: Instantiator<T1>.self, onlyIfAvailable: true) let t1BuilderAlias: Instantiator<T1>?
	    @Received let service: Service
	}
	public final class AnyT0 {
	    public init(_ t0: T0) {}
	}
	@Instantiable public final class T2: Instantiable {
	    public init() {}
	}
	@Instantiable public final class Service: Instantiable {
	    public init() {}
	}
	"""

	/// Twenty labels in an order no sort gives: the first is neither the least nor the greatest.
	private static let shuffledLabels = [
		"kiwi", "apple", "zebra", "mango", "cedar", "quail", "birch", "ostrich", "yak", "lemon",
		"fig", "walnut", "heron", "date", "umbra", "newt", "panda", "raven", "grape", "toucan",
	]

	/// `Root` builds twenty properties of `Shared`, declared in the order of `labels`; `Shared` builds a lazy `Leaf`, so
	/// each property is built in a function of its own. `Root` also builds a loop of builders (`loopTypes`), so the tree
	/// keeps the path key's body, which writes a function for each property, where the node records write one. `Root` is in a file of its own, whose path sorts before or after
	/// the file of `Shared` and `Leaf`.
	private static func twentyPropertiesFixtureFiles(labels: [String], rootFileIsReadFirst: Bool) -> [String: String] {
		var root = """
		import SafeDI
		@Instantiable(isRoot: true) public final class Root: Instantiable {

		"""
		root += "    public init(" + labels.map { "\($0): Shared" }.joined(separator: ", ") + ", loopBuilder: Instantiator<Loop>) {\n"
		for label in labels {
			root += "        self.\(label) = \(label)\n"
		}
		root += "        self.loopBuilder = loopBuilder\n"
		root += "    }\n"
		for label in labels {
			root += "    @Instantiated let \(label): Shared\n"
		}
		root += "    @Instantiated let loopBuilder: Instantiator<Loop>\n"
		root += "}\n"
		let types = """
		import SafeDI
		@Instantiable public final class Shared: Instantiable {
		    public init(leaf: LazilyInstantiated<Leaf>) { self.leaf = leaf }
		    @Instantiated let leaf: LazilyInstantiated<Leaf>
		}
		@Instantiable public final class Leaf: Instantiable {
		    public init() {}
		}

		""" + loopTypes
		return rootFileIsReadFirst ? ["A_Root.swift": root, "B_Types.swift": types] : ["B_Root.swift": root, "A_Types.swift": types]
	}

	/// The texts the check of node records compared for `Root` of `twentyPropertiesFixtureFiles(labels:rootFileIsReadFirst:)`.
	private static func sharedFunctionTexts(labels: [String], filesToDelete: inout [URL]) async throws -> NodeRecordsComparedTexts {
		let (_, reports) = try await layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: twentyPropertiesFixtureFiles(labels: labels, rootFileIsReadFirst: true), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		return try #require(reports.first { $0.root == "Root" }?.comparedTexts)
	}

	private static func layingOutRoots<Output>(
		filesToDelete: inout [URL],
		_ body: (inout [URL]) async throws -> Output,
	) async throws -> (Output, [NodeRecordsReport]) {
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		let output = try await NodeRecordsObservation.$laysOutRoots.withValue(true) {
			try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
				try await body(&filesMade)
			}
		}
		continuation.finish()
		var reports = [NodeRecordsReport]()
		for await report in stream {
			reports.append(report)
		}
		return (output, reports)
	}

	/// The code the tool generates for `Root` of `fixture`, which its tree writes: node records lay a root out only where
	/// a test asks, and the check of node records fails the test where their code differs from the tree's.
	private mutating func treeText(of fixture: String) async throws -> String {
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: ["Fixture.swift": fixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		return try #require(output.generatedFiles?.values.first { $0.contains("extension Root {") })
	}

	private static let generatedFilePreamble = generatedFileHeader + """
	#if canImport(SafeDI)
	import SafeDI
	#endif


	"""

	/// `First` answers `Leaf`'s read of `theme` with a lazy wrapper, and `Third` with nothing.
	private static let wrapperAndNilFixture = """
	import SafeDI
	@Instantiable(isRoot: true) public final class Root: Instantiable {
	    public init(first: First, third: Third) { self.first = first; self.third = third }
	    @Instantiated let first: First
	    @Instantiated let third: Third
	}
	@Instantiable public final class First: Instantiable {
	    public init(theme: LazilyInstantiated<Theme>, leafBuilder: Instantiator<Leaf>) { self.theme = theme; self.leafBuilder = leafBuilder }
	    @Instantiated let theme: LazilyInstantiated<Theme>
	    @Instantiated let leafBuilder: Instantiator<Leaf>
	}
	@Instantiable public final class Leaf: Instantiable {
	    public init(theme: Theme?, twig: Twig) { self.theme = theme; self.twig = twig }
	    @Received(onlyIfAvailable: true) let theme: Theme?
	    @Instantiated let twig: Twig
	}
	@Instantiable public final class Twig: Instantiable {
	    public init(theme: Theme?) { self.theme = theme }
	    @Received(onlyIfAvailable: true) let theme: Theme?
	}
	@Instantiable public final class Theme: Instantiable {
	    public init() {}
	}
	@Instantiable public final class Third: Instantiable {
	    public init(leafBuilder: Instantiator<Leaf>) { self.leafBuilder = leafBuilder }
	    @Instantiated let leafBuilder: Instantiator<Leaf>
	}
	"""

	/// `wrapperAndNilFixture`'s root as rule A lays it out: the wrapper's function takes the wrapper, and the call that
	/// passes `nil` has the function of the declared form.
	private static let wrapperAndNilUnderRuleA = """
	extension Root {
	    public convenience init() {
	        func __safeDI_theme() -> Theme {
	            Theme()
	        }
	        func __safeDI_leafBuilder(theme: LazilyInstantiated<Theme>) -> Leaf {
	            let twig = Twig(theme: theme.instance)
	            return Leaf(theme: theme.instance, twig: twig)
	        }
	        func __safeDI_first() -> First {
	            let theme = LazilyInstantiated<Theme>(__safeDI_theme)
	            let leafBuilder = Instantiator<Leaf> {
	                __safeDI_leafBuilder(theme: theme)
	            }
	            return First(theme: theme, leafBuilder: leafBuilder)
	        }
	        let first: First = __safeDI_first()
	        func __safeDI_leafBuilder_(theme: Theme?) -> Leaf {
	            let twig = Twig(theme: theme)
	            return Leaf(theme: theme, twig: twig)
	        }
	        func __safeDI_third() -> Third {
	            let leafBuilder = Instantiator<Leaf> {
	                __safeDI_leafBuilder_(theme: nil)
	            }
	            return Third(leafBuilder: leafBuilder)
	        }
	        let third: Third = __safeDI_third()
	        self.init(first: first, third: third)
	    }
	}
	"""

	/// `First` and `Second` answer `Leaf`'s read of `theme` with a lazy and a Sendable lazy wrapper, `Third` with nothing,
	/// and `Fourth` with a value.
	private static let twoWrappersValueAndNilFixture = """
	import SafeDI
	@Instantiable(isRoot: true) public final class Root: Instantiable {
	    public init(first: First, second: Second, third: Third, fourth: Fourth) { self.first = first; self.second = second; self.third = third; self.fourth = fourth }
	    @Instantiated let first: First
	    @Instantiated let second: Second
	    @Instantiated let third: Third
	    @Instantiated let fourth: Fourth
	}
	@Instantiable public final class First: Instantiable {
	    public init(theme: LazilyInstantiated<Theme>, leafBuilder: Instantiator<Leaf>) { self.theme = theme; self.leafBuilder = leafBuilder }
	    @Instantiated let theme: LazilyInstantiated<Theme>
	    @Instantiated let leafBuilder: Instantiator<Leaf>
	}
	@Instantiable public final class Leaf: Instantiable {
	    public init(theme: Theme?, twig: Twig) { self.theme = theme; self.twig = twig }
	    @Received(onlyIfAvailable: true) let theme: Theme?
	    @Instantiated let twig: Twig
	}
	@Instantiable public final class Twig: Instantiable {
	    public init(theme: Theme?) { self.theme = theme }
	    @Received(onlyIfAvailable: true) let theme: Theme?
	}
	@Instantiable public final class Theme: Instantiable, Sendable {
	    public init() {}
	}
	@Instantiable public final class Third: Instantiable {
	    public init(leafBuilder: Instantiator<Leaf>) { self.leafBuilder = leafBuilder }
	    @Instantiated let leafBuilder: Instantiator<Leaf>
	}
	@Instantiable public final class Second: Instantiable {
	    public init(theme: SendableLazilyInstantiated<Theme>, leafBuilder: Instantiator<Leaf>) { self.theme = theme; self.leafBuilder = leafBuilder }
	    @Instantiated let theme: SendableLazilyInstantiated<Theme>
	    @Instantiated let leafBuilder: Instantiator<Leaf>
	}
	@Instantiable public final class Fourth: Instantiable {
	    public init(theme: Theme, leafBuilder: Instantiator<Leaf>) { self.theme = theme; self.leafBuilder = leafBuilder }
	    @Instantiated let theme: Theme
	    @Instantiated let leafBuilder: Instantiator<Leaf>
	}
	"""

	/// `twoWrappersValueAndNilFixture`'s root as rule A lays it out: one function per wrapper, each taking the wrapper, and
	/// one function of the declared form for the `nil` and the value.
	private static let twoWrappersValueAndNilUnderRuleA = """
	extension Root {
	    public convenience init() {
	        func __safeDI_theme() -> Theme {
	            Theme()
	        }
	        func __safeDI_leafBuilder(theme: LazilyInstantiated<Theme>) -> Leaf {
	            let twig = Twig(theme: theme.instance)
	            return Leaf(theme: theme.instance, twig: twig)
	        }
	        func __safeDI_first() -> First {
	            let theme = LazilyInstantiated<Theme>(__safeDI_theme)
	            let leafBuilder = Instantiator<Leaf> {
	                __safeDI_leafBuilder(theme: theme)
	            }
	            return First(theme: theme, leafBuilder: leafBuilder)
	        }
	        let first: First = __safeDI_first()
	        @Sendable nonisolated func __safeDI_theme_() -> Theme {
	            Theme()
	        }
	        func __safeDI_leafBuilder_(theme: SendableLazilyInstantiated<Theme>) -> Leaf {
	            let twig = Twig(theme: theme.instance)
	            return Leaf(theme: theme.instance, twig: twig)
	        }
	        func __safeDI_second() -> Second {
	            let theme = SendableLazilyInstantiated<Theme>(__safeDI_theme_)
	            let leafBuilder = Instantiator<Leaf> {
	                __safeDI_leafBuilder_(theme: theme)
	            }
	            return Second(theme: theme, leafBuilder: leafBuilder)
	        }
	        let second: Second = __safeDI_second()
	        func __safeDI_leafBuilder__(theme: Theme?) -> Leaf {
	            let twig = Twig(theme: theme)
	            return Leaf(theme: theme, twig: twig)
	        }
	        func __safeDI_third() -> Third {
	            let leafBuilder = Instantiator<Leaf> {
	                __safeDI_leafBuilder__(theme: nil)
	            }
	            return Third(leafBuilder: leafBuilder)
	        }
	        let third: Third = __safeDI_third()
	        func __safeDI_fourth() -> Fourth {
	            let theme = Theme()
	            let leafBuilder = Instantiator<Leaf> {
	                __safeDI_leafBuilder__(theme: theme)
	            }
	            return Fourth(theme: theme, leafBuilder: leafBuilder)
	        }
	        let fourth: Fourth = __safeDI_fourth()
	        self.init(first: first, second: second, third: third, fourth: fourth)
	    }
	}
	"""
}
