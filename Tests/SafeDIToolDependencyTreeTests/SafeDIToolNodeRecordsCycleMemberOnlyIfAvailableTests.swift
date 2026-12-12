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

/// The first member of a type on a cycle of a production root built two ways is the one function of every place of its
/// type outside the cycle, and of every twin a call closes on it. Where such a place reads a label only if available that
/// some call hands a declaration, the function takes the label as one optional parameter, which each call passes as it
/// sees it. Each test compares the values the code builds with 2.4.5's.
///
/// Shape A: `Root` instantiates `t1Builder: Instantiator<T1>`, `t3: T3`, `t2Builder: Instantiator<T2>` and
/// `anyT3Builder`, an `ErasedInstantiator` of `T3`, in that order. `T1` instantiates `t2Builder`, receives `t3: T3?` only
/// if available, and receives `anyT3Builder`; `T2` instantiates `t4Builder: Instantiator<T4>`; `T4` instantiates
/// `t1Builder`; `T3` receives `t1Builder`. The root's own `T1` reads `nil`, and the `T1` beneath its `T4` the root's `t3`.
struct SafeDIToolNodeRecordsCycleMemberOnlyIfAvailableTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesRootsValueToPlaceOutsideCycle_whenEveryCallOfPlaceSeesDeclaration() async throws {
		// The root builds `t1Builder` before its `t3` and `t4Builder` after it. The `T1` beneath the root's `T4` sees the root's
		// `t3` at every call, so it is a function of its own that reads it, as 2.4.5 builds it, while the root's own `T1`, and
		// every `T1` its `T6` builds again, reads `nil`.
		let fixtureFiles = ["Root.swift": Self.everyCallSeesDeclarationFixture]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let generatedFiles = try #require(output.generatedFiles)
		#expect(generatedFiles["Root+SafeDI.swift"] == generatedFileHeader + Self.everyCallSeesDeclarationText)
		try await expectValuesAgreeWith245(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles, treeText: Self.everyCallSeesDeclarationTreeText, probe: "{ let root = Root(); let inner = root.t4Builder.instantiate().t1Builder.instantiate(); let outer = root.t1Builder.instantiate(); return [inner.t3 === root.t3, inner.t6Builder.instantiate().t1Builder.instantiate().t3 === root.t3, outer.t3 == nil, outer.t6Builder.instantiate().t1Builder.instantiate().t3 == nil] }()")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesEachLabelToMemberFunction_whenPlaceOutsideCycleReadsTwoLaterDeclarations() async throws {
		// Shape A with a second label `T1` receives only if available, `t7`, which the root declares after `t3`: the root's
		// `T1` function takes both, in the order `T1` receives them, and each call passes what it sees of each.
		let fixtureFiles = ["Root.swift": Self.twoLabelsReadOutsideCycleFixture]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let generatedFiles = try #require(output.generatedFiles)
		#expect(generatedFiles["Root+SafeDI.swift"] == generatedFileHeader + Self.twoLabelsReadOutsideCycleText)
		try await expectValuesAgreeWith245(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles, treeText: Self.twoLabelsReadOutsideCycleTreeText, probe: "{ let root = Root(); let inner = root.t2Builder.instantiate().t4Builder.instantiate().t1Builder.instantiate(); let outer = root.t1Builder.instantiate(); return [inner.t3 === root.t3, inner.t7 === root.t7, outer.t3 == nil, outer.t7 == nil] }()")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesNilToMemberFunction_whenTypeBetweenDeclaresLabelAfterPlaceOutsideCycle() async throws {
		// Shape A where `T4` declares a `t3` of its own after its `t1Builder`: the `T1` beneath `T4` sees `T4`'s `t3`, still
		// being built, so every `T1` reads `nil`, as 2.4.5 builds it. The root's `T1` function takes `t3` for the declaration
		// between, and reads none of it, since no call hands it a declaration.
		let fixtureFiles = ["Root.swift": Self.labelDeclaredBetweenAfterPlaceOutsideCycleFixture]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let generatedFiles = try #require(output.generatedFiles)
		#expect(generatedFiles["Root+SafeDI.swift"] == generatedFileHeader + Self.labelDeclaredBetweenAfterPlaceOutsideCycleText)
		try await expectValuesAgreeWith245(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles, treeText: Self.labelDeclaredBetweenAfterPlaceOutsideCycleTreeText, probe: "{ let root = Root(); let inner = root.t2Builder.instantiate().t4Builder.instantiate().t1Builder.instantiate(); return [inner.t3 == nil, root.t1Builder.instantiate().t3 == nil] }()")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesEachCallsOnlyIfAvailableValueToMemberFunction_whenSeamsOwnTreeReadsLaterDeclarationOutsideCycle() async throws {
		// Shape A with `Root` a seam: its own tree takes the label in the root's `T1` function as a root's does.
		let fixtureFiles = ["Root.swift": Self.seamPlaceOutsideCycleFixture]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let generatedFiles = try #require(output.generatedFiles)
		#expect(generatedFiles["Root+SafeDI.swift"] == generatedFileHeader + Self.seamPlaceOutsideCycleText)
		try await expectValuesAgreeWith245(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles, treeText: Self.seamPlaceOutsideCycleTreeText, probe: "{ let root = Root(); let inner = root.t2Builder.instantiate().t4Builder.instantiate().t1Builder.instantiate(); return [inner.t3 === root.t3, root.t1Builder.instantiate().t3 == nil] }()")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_declaresHostsReceivedFunctionsBesideRoot_whenHostHoldsLoopWhoseReceivedFunctionsReadOnlyMates() async throws {
		// `Host` holds the loop, building `anyT3Builder` and `t1Builder` before its `t3`, and `T1` builds `t3Builder` too. The
		// `_received` functions of `Host`'s body read only the mates they make again and `nil`, so they are declared beside the
		// root's statements, in sight of the functions there that call them by name.
		let fixtureFiles = ["Root.swift": Self.hostHoldingLoopReadingOnlyMatesFixture]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let generatedFiles = try #require(output.generatedFiles)
		#expect(generatedFiles["Root+SafeDI.swift"] == generatedFileHeader + Self.hostHoldingLoopReadingOnlyMatesText)
		try await expectValuesAgreeWith245(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles, treeText: Self.hostHoldingLoopReadingOnlyMatesTreeText, probe: "{ let host = Root().host; let t1 = host.t1Builder.instantiate(); return [t1.t3 == nil, t1.t3Builder.instantiate().t2Builder.instantiate().t1Builder.instantiate().t3 === host.t3] }()")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesNilToMemberFunctionFromHostsPlace_whenHostDeclaresLabelAfterPlaceInsideRootThatDeclaresItBefore() async throws {
		// Shape A held by the root and again by a `Host` the root builds last. `Host`'s `T1` reads `nil`, as 2.4.5 builds it:
		// every call of its place answers `t3` `nil`, so the place passes `nil` to the member's function, which takes `t3` for
		// the places outside the cycle, where a read of `t3` in `Host`'s body would find the root's, `Host`'s own declared later.
		let fixtureFiles = ["Root.swift": Self.rootAndHostHoldingLoopFixture]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let generatedFiles = try #require(output.generatedFiles)
		#expect(generatedFiles["Root+SafeDI.swift"] == generatedFileHeader + Self.rootAndHostHoldingLoopText)
		try await expectValuesAgreeWith245(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles, treeText: Self.rootAndHostHoldingLoopTreeText, probe: "{ let root = Root(); let hostT1 = root.host.t1Builder.instantiate(); return [hostT1.t3 == nil, hostT1.t2Builder.instantiate().t4Builder.instantiate().t1Builder.instantiate().t3 == nil, root.host.t2Builder.instantiate().t4Builder.instantiate().t1Builder.instantiate().t3 === root.host.t3, root.t2Builder.instantiate().t4Builder.instantiate().t1Builder.instantiate().t3 === root.t3] }()")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_callsRootsReceivedFunctionByName_whenHostsReceivedFunctionOfSameNameMakesSameCalls() async throws {
		// Shape A held by a `Host` the root builds first, and again by the root. The `anyT3Builder` function the root declares
		// makes `T1` again by the name of `Host`'s `_received` function, which stays in `Host`'s body, and finds the root's
		// function of that name: both read only `nil` and the mate they make again, so the call builds what 2.4.5's does.
		let fixtureFiles = ["Root.swift": Self.hostBeforeRootHoldingLoopFixture]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let generatedFiles = try #require(output.generatedFiles)
		#expect(generatedFiles["Root+SafeDI.swift"] == generatedFileHeader + Self.hostBeforeRootHoldingLoopText)
		try await expectValuesAgreeWith245(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles, treeText: Self.hostBeforeRootHoldingLoopTreeText, probe: "{ let root = Root(); let hostT1 = root.host.t1Builder.instantiate(); return [hostT1.t3 == nil, hostT1.t2Builder.instantiate().t4Builder.instantiate().t1Builder.instantiate().t3 == nil, root.host.t2Builder.instantiate().t4Builder.instantiate().t1Builder.instantiate().t3 === root.host.t3, root.t2Builder.instantiate().t4Builder.instantiate().t1Builder.instantiate().t3 === root.t3] }()")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_callsRootsReceivedFunctionByName_whenHostsReceivedFunctionOfSameNameReadsItsOwnParameter() async throws {
		// Shape A held by the root and again by a `Host` the root builds last, where `Host` declares `t3` after its `T1`.
		// The `_received` function `Host`'s `T4` calls by name takes `t3` and passes it on, as the root's function of that name
		// does: a read of the function's own parameter means the same in both, so the call finds the root's function.
		let fixtureFiles = ["Root.swift": Self.hostAfterRootHoldingLoopReadingOwnParameterFixture]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let generatedFiles = try #require(output.generatedFiles)
		#expect(generatedFiles["Root+SafeDI.swift"] == generatedFileHeader + Self.hostAfterRootHoldingLoopReadingOwnParameterText)
		try await expectValuesAgreeWith245(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles, treeText: Self.hostAfterRootHoldingLoopReadingOwnParameterTreeText, probe: "{ let host = Root().host; let t4 = host.t2Builder.instantiate().t4Builder.instantiate(); return [host.t1Builder.instantiate().t3 == nil, t4.t1Builder.instantiate().t3 === host.t3, t4.anyT3Builder.instantiate().value.t1Builder.instantiate().t3 === host.t3, t4.anyT3Builder.instantiate().value.t1Builder.instantiate().t2Builder.instantiate().t4Builder.instantiate().t1Builder.instantiate().t3 === host.t3] }()")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_callsRootsReceivedFunctionByName_whenHostsTypeBetweenHandsReceivedFunctionItsOwnParameter() async throws {
		// A `Host` the root builds first holds `T1` and `t2Builder` around its `t3`, and the root holds the loop after it. The
		// `_received` function of `T1` that `T4`'s function declares, where a call closes the cycle on `T1`, takes `t3` and
		// passes it on, as the root's function of that name does: `T4` takes `t3` and declares none, so the call finds the
		// root's function, which reads the same parameter.
		let fixtureFiles = ["Root.swift": Self.hostBeforeRootHoldingLoopBetweenItsLabelFixture]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let generatedFiles = try #require(output.generatedFiles)
		#expect(generatedFiles["Root+SafeDI.swift"] == generatedFileHeader + Self.hostBeforeRootHoldingLoopBetweenItsLabelText)
		try await expectValuesAgreeWith245(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles, treeText: Self.hostBeforeRootHoldingLoopBetweenItsLabelTreeText, probe: "{ let root = Root(); let host = root.host; let t4 = host.t2Builder.instantiate().t4Builder.instantiate(); return [t4.t1Builder.instantiate().t3 === host.t3, t4.anyT3Builder.instantiate().value.t1Builder?.instantiate().t3 === host.t3, host.t1Builder.instantiate().t3 === host.t3, root.t2Builder.instantiate().t4Builder.instantiate().t1Builder.instantiate().t3 == nil] }()")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_refusesRoot_whenReceivedFunctionOfSharedFunctionMakesAgainMateWhoseVariantsCaptureLabelApart() async {
		// `T4`'s one function serves the root's `t2Builder`, built before the root's `t1Builder`, and `Host`'s. Its `_received`
		// function of `T1` makes `anyT3Builder` again through the function of the root's later `T3`, which captures the root's
		// `t1Builder`, while `Host`'s `T3` reads `nil` for it, where 2.4.5's `T3` there reads `nil`.
		// The records made without the labels the member's function takes for the places outside its cycle
		// (`NodeRecords.takesLabelsForCallsAnsweredByDeclaration`) refuse the world (`notLaidOut`), and taking them opens no
		// world those records refuse.
		await assertThrowsError(
			diagnostics: { fixtures in
				"\(fixtures["Root.swift"]):1:1: error: SafeDI cannot yet generate code for `Root`: production root tree (kind notLaidOut). Please file an issue with this graph."
			},
		) {
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: ["Root.swift": Self.rootRemakingMateCapturingLabelBeneathSharedFunctionFixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_callsRootsReceivedFunctionByName_whenRootDeclaresErasedMateBeforeBuilderItCaptures() async throws {
		// The root declares `anyT3Builder`, whose `T3` captures the root's `t1Builder`, before that `t1Builder`, and a `Host`
		// declares its own loop where its `T3` finds no `t1Builder`. The `_received` function of `T1` that the root's `T1` closes
		// its cycle through makes the root's `anyT3Builder` again, and only the root's body holds that closing call, which sees
		// the root's `t1Builder`: the function builds what 2.4.5's does.
		let fixtureFiles = ["Root.swift": Self.rootDeclaringCapturingMateBeforeItsBuilderFixture]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let generatedFiles = try #require(output.generatedFiles)
		#expect(generatedFiles["Root+SafeDI.swift"] == generatedFileHeader + Self.rootDeclaringCapturingMateBeforeItsBuilderText)
		try await expectValuesAgreeWith245(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles, treeText: Self.rootDeclaringCapturingMateBeforeItsBuilderTreeText, probe: "{ let root = Root(); let t1 = root.t1Builder.instantiate(); return [root.anyT3Builder.instantiate().value.t1Builder != nil, t1.t1Builder.instantiate().anyT3Builder.instantiate().value.t1Builder != nil, root.host.anyT3Builder.instantiate().value.t1Builder == nil, root.host.t3.t1Builder == nil] }()")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_refusesRoot_whenHostsReceivedFunctionBesideRootSharesNameOfRootsOwn() async {
		// `Host`'s `_received` function of `T1`, which reads nothing of `Host`'s body, is declared beside the root's
		// statements, where the root declares its own of that name, which makes another mate again: a call by the name would be
		// ambiguous.
		// The records made without the labels the member's function takes for the places outside its cycle
		// (`NodeRecords.takesLabelsForCallsAnsweredByDeclaration`) refuse the world (`notLaidOut`), and taking them opens no
		// world those records refuse.
		await assertThrowsError(
			diagnostics: { fixtures in
				"\(fixtures["Root.swift"]):1:1: error: SafeDI cannot yet generate code for `Root`: production root tree (kind notLaidOut). Please file an issue with this graph."
			},
		) {
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: ["Root.swift": Self.hostAndRootDeclaringReceivedFunctionsOfOneNameBesideRootFixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesRecordsWithoutCallersLabels_whenRecordsTakingThemDoNotLayRootOut() async throws {
		// `T1`'s function takes `t3` for a place outside its cycle whose calls hand it `Host`'s `t3`, and the records that take
		// it do not lay the root out (`notLaidOut`). The records made without the labels the member's function takes for the
		// places outside its cycle lay it out, as before those labels were taken, and the root is written from them: taking
		// the labels refuses no world those records lay out. The code builds 2.4.5's values.
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: ["Root.swift": Self.recordsTakingCallersLabelsNotLaidOutFixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let generatedFiles = try #require(output.generatedFiles)
		#expect(generatedFiles["Root+SafeDI.swift"] == generatedFileHeader + Self.recordsTakingCallersLabelsNotLaidOutText)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_refusesRoot_whenSharedFunctionMakesMateAgainWithoutDeclarationEveryCallOfItReads() async {
		// `T4`'s function and `T1`'s make `anyT3Builder` again through the function of the `T3` beside the `T1` they close on,
		// which reads `t1Builder` from its parameter, a declaration at every call of it. Neither function takes `t1Builder`, so
		// they would pass `nil` where 2.4.5's `T3` reads a builder.
		// The records made without the labels the member's function takes for the places outside its cycle
		// (`NodeRecords.takesLabelsForCallsAnsweredByDeclaration`) refuse the world (`notLaidOut`), and taking them opens no
		// world those records refuse.
		await assertThrowsError(
			diagnostics: { fixtures in
				"\(fixtures["Root.swift"]):1:1: error: SafeDI cannot yet generate code for `Root`: production root tree (kind notLaidOut). Please file an issue with this graph."
			},
		) {
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: ["Root.swift": Self.sharedFunctionMakingMateAgainWithoutDeclarationItsCallsReadFixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Compares what the generated code builds with what 2.4.5's text of the root, `treeText`, builds, for the whole root
	/// and `probe`. A `T1` built through a `_received` function, which makes the loop's mate `anyT3Builder` again, is handed
	/// that builder made again where 2.4.5 hands it the root's: a builder holds nothing, so both build the same values from
	/// the same function (`NodeRecords`' rebindings of the mates a call makes again). Only that builder's identity is
	/// forgiven; every value, each `t3` among them, is compared, and `probe` reads the values read only if available.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectValuesAgreeWith245(fixtureFiles: [String: String], generatedFiles: [String: String], treeText: String, probe: String, sourceLocation: SourceLocation = #_sourceLocation) async throws {
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles.merging(["Root+SafeDI.swift": generatedFileHeader + treeText]) { $1 }),
			probes: [
				DifferentialValueProbe("Root()"),
				DifferentialValueProbe(name: "values read only if available", expression: probe),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		for difference in comparison.differences where !(difference.feature.hasPrefix("anyT3Builder: ") && difference.knownRight.hasPrefix("anyT3Builder: ")) {
			Issue.record("The records' code builds other values than 2.4.5's for \(difference)\n\(comparison.report)", sourceLocation: sourceLocation)
		}
	}

	private static let everyCallSeesDeclarationFixture = """
	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(t1Builder: Instantiator<T1>, t3: T3, t4Builder: Instantiator<T4>, anyT3Builder: ErasedInstantiator<(), AnyT3>) {
			self.t1Builder = t1Builder; self.t3 = t3; self.t4Builder = t4Builder; self.anyT3Builder = anyT3Builder
		}
		@Instantiated let t1Builder: Instantiator<T1>
		@Instantiated let t3: T3
		@Instantiated let t4Builder: Instantiator<T4>
		@Instantiated(fulfilledByType: "T3", erasedToConcreteExistential: true) let anyT3Builder: ErasedInstantiator<(), AnyT3>
	}
	public final class AnyT3 {
		public init(_ value: T3) { self.value = value }
		public let value: T3
	}
	@Instantiable
	public final class T1: Instantiable {
		public init(t6Builder: Instantiator<T6>, t3: T3?, anyT3Builder: ErasedInstantiator<(), AnyT3>) { self.t6Builder = t6Builder; self.t3 = t3; self.anyT3Builder = anyT3Builder }
		@Instantiated let t6Builder: Instantiator<T6>
		@Received(onlyIfAvailable: true) let t3: T3?
		@Received let anyT3Builder: ErasedInstantiator<(), AnyT3>
	}
	@Instantiable
	public final class T6: Instantiable {
		public init(t1Builder: Instantiator<T1>) { self.t1Builder = t1Builder }
		@Instantiated let t1Builder: Instantiator<T1>
	}
	@Instantiable
	public final class T3: Instantiable {
		public init(t1Builder: Instantiator<T1>) { self.t1Builder = t1Builder }
		@Received let t1Builder: Instantiator<T1>
	}
	@Instantiable
	public final class T4: Instantiable {
		public init(t1Builder: Instantiator<T1>) { self.t1Builder = t1Builder }
		@Instantiated let t1Builder: Instantiator<T1>
	}
	"""

	private static let recordsTakingCallersLabelsNotLaidOutFixture = """
	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(t3Maker: Instantiator<T3>, anyT3Builder: ErasedInstantiator<(), AnyT3>, t2Builder: Instantiator<T2>, t1Builder: Instantiator<T1>, host: Host) { self.t3Maker = t3Maker; self.anyT3Builder = anyT3Builder; self.t2Builder = t2Builder; self.t1Builder = t1Builder; self.host = host }
		@Instantiated let t3Maker: Instantiator<T3>
		@Instantiated(fulfilledByType: "T3", erasedToConcreteExistential: true) let anyT3Builder: ErasedInstantiator<(), AnyT3>
		@Instantiated let t2Builder: Instantiator<T2>
		@Instantiated let t1Builder: Instantiator<T1>
		@Instantiated let host: Host
	}
	@Instantiable
	public final class Host: Instantiable {
		public init(t3: T3, t2Builder: Instantiator<T2>, anyT3Builder: ErasedInstantiator<(), AnyT3>) { self.t3 = t3; self.t2Builder = t2Builder; self.anyT3Builder = anyT3Builder }
		@Instantiated let t3: T3
		@Instantiated let t2Builder: Instantiator<T2>
		@Instantiated(fulfilledByType: "T3", erasedToConcreteExistential: true) let anyT3Builder: ErasedInstantiator<(), AnyT3>
	}
	public final class AnyHost {
		public init(_ value: Host) { self.value = value }
		public let value: Host
	}
	@Instantiable
	public final class T1: Instantiable {
		public init(t1Builder: Instantiator<T1>, t2Maker: Instantiator<T2>, t3: T3?, t2Builder: Instantiator<T2>) { self.t1Builder = t1Builder; self.t2Maker = t2Maker; self.t3 = t3; self.t2Builder = t2Builder }
		@Instantiated let t1Builder: Instantiator<T1>
		@Instantiated let t2Maker: Instantiator<T2>
		@Received(onlyIfAvailable: true) let t3: T3?
		@Instantiated let t2Builder: Instantiator<T2>
	}
	public final class AnyT1 {
		public init(_ value: T1) { self.value = value }
		public let value: T1
	}
	@Instantiable
	public final class T2: Instantiable {
		public init(t1: T1, t4: T4?, t2Builder: Instantiator<T2>?, t4Builder: Instantiator<T4>) { self.t1 = t1; self.t4 = t4; self.t2Builder = t2Builder; self.t4Builder = t4Builder }
		@Instantiated let t1: T1
		@Received(onlyIfAvailable: true) let t4: T4?
		@Received(onlyIfAvailable: true) let t2Builder: Instantiator<T2>?
		@Instantiated let t4Builder: Instantiator<T4>
	}
	public final class AnyT2 {
		public init(_ value: T2) { self.value = value }
		public let value: T2
	}
	@Instantiable
	public final class T3: Instantiable {
		public init(t1Builder: Instantiator<T1>?, t1: T1, anyT3Builder: ErasedInstantiator<(), AnyT3>) { self.t1Builder = t1Builder; self.t1 = t1; self.anyT3Builder = anyT3Builder }
		@Received(onlyIfAvailable: true) let t1Builder: Instantiator<T1>?
		@Instantiated let t1: T1
		@Instantiated(fulfilledByType: "T3", erasedToConcreteExistential: true) let anyT3Builder: ErasedInstantiator<(), AnyT3>
	}
	public final class AnyT3 {
		public init(_ value: T3) { self.value = value }
		public let value: T3
	}
	@Instantiable
	public final class T4: Instantiable {
		public init(anyT3Builder: ErasedInstantiator<(), AnyT3>, anyT1Builder: ErasedInstantiator<(), AnyT1>, t2Builder: Instantiator<T2>) { self.anyT3Builder = anyT3Builder; self.anyT1Builder = anyT1Builder; self.t2Builder = t2Builder }
		@Received let anyT3Builder: ErasedInstantiator<(), AnyT3>
		@Instantiated(fulfilledByType: "T1", erasedToConcreteExistential: true) let anyT1Builder: ErasedInstantiator<(), AnyT1>
		@Received let t2Builder: Instantiator<T2>
	}
	public final class AnyT4 {
		public init(_ value: T4) { self.value = value }
		public let value: T4
	}
	"""

	private static let recordsTakingCallersLabelsNotLaidOutText = """
	extension Root {
	    public convenience init() {
	        func __safeDI_anyT3Builder_received() -> T3 {
	            let t1Builder = Instantiator<T1>(__safeDI_t1Builder_received)
	            return __safeDI_anyT3Builder(t1Builder: t1Builder)
	        }
	        func __safeDI_anyT3Builder(t1Builder: Instantiator<T1>) -> T3 {
	            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                AnyT3(__safeDI_anyT3Builder_received())
	            }
	            let t1: T1 = __safeDI_t1(t3: nil, anyT3Builder: anyT3Builder)
	            return T3(t1Builder: t1Builder, t1: t1, anyT3Builder: anyT3Builder)
	        }
	        func __safeDI_t1Builder_received() -> T1 {
	            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                AnyT3(__safeDI_anyT3Builder_received())
	            }
	            return __safeDI_t1Builder(anyT3Builder: anyT3Builder)
	        }
	        func __safeDI_t1Builder(anyT3Builder: ErasedInstantiator<(), AnyT3>) -> T1 {
	            let t1Builder = Instantiator<T1>(__safeDI_t1Builder_received)
	            let t2Builder = Instantiator<T2> {
	                __safeDI_t2Builder(t3: nil, anyT3Builder: anyT3Builder)
	            }
	            let t2Maker = Instantiator<T2> {
	                __safeDI_t2Maker(t2Builder: t2Builder, t3: nil, anyT3Builder: anyT3Builder)
	            }
	            return T1(t1Builder: t1Builder, t2Maker: t2Maker, t3: nil, t2Builder: t2Builder)
	        }
	        func __safeDI_t1(t3: T3?, anyT3Builder: ErasedInstantiator<(), AnyT3>) -> T1 {
	            let t1Builder = Instantiator<T1> {
	                __safeDI_t1(t3: t3, anyT3Builder: anyT3Builder)
	            }
	            let t2Builder = Instantiator<T2> {
	                __safeDI_t2Builder(t3: t3, anyT3Builder: anyT3Builder)
	            }
	            let t2Maker = Instantiator<T2> {
	                __safeDI_t2Maker(t2Builder: t2Builder, t3: t3, anyT3Builder: anyT3Builder)
	            }
	            return T1(t1Builder: t1Builder, t2Maker: t2Maker, t3: t3, t2Builder: t2Builder)
	        }
	        func __safeDI_t2Builder(t3: T3?, anyT3Builder: ErasedInstantiator<(), AnyT3>) -> T2 {
	            let t2Builder = Instantiator<T2> {
	                __safeDI_t2Builder(t3: t3, anyT3Builder: anyT3Builder)
	            }
	            let t1: T1 = __safeDI_t1(t3: t3, anyT3Builder: anyT3Builder)
	            let t4Builder = Instantiator<T4> {
	                __safeDI_t4Builder(anyT3Builder: anyT3Builder, t2Builder: t2Builder, t3: t3)
	            }
	            return T2(t1: t1, t4: nil, t2Builder: t2Builder, t4Builder: t4Builder)
	        }
	        func __safeDI_t4Builder(anyT3Builder: ErasedInstantiator<(), AnyT3>, t2Builder: Instantiator<T2>, t3: T3?) -> T4 {
	            let anyT1Builder = ErasedInstantiator<(), AnyT1> {
	                AnyT1(__safeDI_t1(t3: t3, anyT3Builder: anyT3Builder))
	            }
	            return T4(anyT3Builder: anyT3Builder, anyT1Builder: anyT1Builder, t2Builder: t2Builder)
	        }
	        func __safeDI_t2Maker(t2Builder: Instantiator<T2>, t3: T3?, anyT3Builder: ErasedInstantiator<(), AnyT3>) -> T2 {
	            let t1: T1 = __safeDI_t1(t3: t3, anyT3Builder: anyT3Builder)
	            let t4Builder = Instantiator<T4> {
	                __safeDI_t4Builder(anyT3Builder: anyT3Builder, t2Builder: t2Builder, t3: t3)
	            }
	            return T2(t1: t1, t4: nil, t2Builder: t2Builder, t4Builder: t4Builder)
	        }
	        let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	            AnyT3(__safeDI_anyT3Builder_received())
	        }
	        let t1Builder = Instantiator<T1>(__safeDI_t1Builder_received)
	        func __safeDI_t3Maker() -> T3 {
	            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                AnyT3(__safeDI_anyT3Builder_(t1Builder: t1Builder, t3: nil))
	            }
	            let t1: T1 = __safeDI_t1(t3: nil, anyT3Builder: anyT3Builder)
	            return T3(t1Builder: t1Builder, t1: t1, anyT3Builder: anyT3Builder)
	        }
	        func __safeDI_anyT3Builder_(t1Builder: Instantiator<T1>?, t3: T3?) -> T3 {
	            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                AnyT3(__safeDI_anyT3Builder_(t1Builder: t1Builder, t3: t3))
	            }
	            let t1: T1 = __safeDI_t1(t3: t3, anyT3Builder: anyT3Builder)
	            return T3(t1Builder: t1Builder, t1: t1, anyT3Builder: anyT3Builder)
	        }
	        let t3Maker = Instantiator<T3>(__safeDI_t3Maker)
	        func __safeDI_t2Builder_() -> T2 {
	            let t2Builder = Instantiator<T2>(__safeDI_t2Builder_)
	            let t1: T1 = __safeDI_t1(t3: nil, anyT3Builder: anyT3Builder)
	            let t4Builder = Instantiator<T4> {
	                __safeDI_t4Builder(anyT3Builder: anyT3Builder, t2Builder: t2Builder, t3: nil)
	            }
	            return T2(t1: t1, t4: nil, t2Builder: t2Builder, t4Builder: t4Builder)
	        }
	        let t2Builder = Instantiator<T2>(__safeDI_t2Builder_)
	        func __safeDI_host() -> Host {
	            let t3: T3 = __safeDI_t3Maker()
	            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                AnyT3(__safeDI_anyT3Builder_(t1Builder: t1Builder, t3: t3))
	            }
	            let t2Builder = Instantiator<T2> {
	                __safeDI_t2Builder(t3: t3, anyT3Builder: anyT3Builder)
	            }
	            return Host(t3: t3, t2Builder: t2Builder, anyT3Builder: anyT3Builder)
	        }
	        let host: Host = __safeDI_host()
	        self.init(t3Maker: t3Maker, anyT3Builder: anyT3Builder, t2Builder: t2Builder, t1Builder: t1Builder, host: host)
	    }
	}
	"""

	private static let everyCallSeesDeclarationText = """
	extension Root {
	    public convenience init() {
	        func __safeDI_t1Builder(t3: T3?, anyT3Builder: ErasedInstantiator<(), AnyT3>) -> T1 {
	            let t6Builder = Instantiator<T6> {
	                __safeDI_t6Builder(t3: t3)
	            }
	            return T1(t6Builder: t6Builder, t3: t3, anyT3Builder: anyT3Builder)
	        }
	        func __safeDI_t6Builder(t3: T3?) -> T6 {
	            func __safeDI_t1Builder_received(t3: T3?) -> T1 {
	                let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                    AnyT3(__safeDI_anyT3Builder_received())
	                }
	                return __safeDI_t1Builder(t3: t3, anyT3Builder: anyT3Builder)
	            }
	            let t1Builder = Instantiator<T1> {
	                __safeDI_t1Builder_received(t3: t3)
	            }
	            return T6(t1Builder: t1Builder)
	        }
	        func __safeDI_anyT3Builder() -> T3 {
	            let t1Builder = Instantiator<T1> {
	                __safeDI_t1Builder_received(t3: nil)
	            }
	            return T3(t1Builder: t1Builder)
	        }
	        func __safeDI_anyT3Builder_received() -> T3 {
	            __safeDI_anyT3Builder()
	        }
	        func __safeDI_t1Builder_received(t3: T3?) -> T1 {
	            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                AnyT3(__safeDI_anyT3Builder_received())
	            }
	            return __safeDI_t1Builder(t3: t3, anyT3Builder: anyT3Builder)
	        }
	        let t1Builder = Instantiator<T1> {
	            __safeDI_t1Builder_received(t3: nil)
	        }
	        let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	            AnyT3(__safeDI_anyT3Builder_received())
	        }
	        let t3 = T3(t1Builder: t1Builder)
	        func __safeDI_t1Builder_() -> T1 {
	            let t6Builder = Instantiator<T6> {
	                __safeDI_t6Builder(t3: t3)
	            }
	            return T1(t6Builder: t6Builder, t3: t3, anyT3Builder: anyT3Builder)
	        }
	        func __safeDI_t4Builder() -> T4 {
	            let t1Builder = Instantiator<T1>(__safeDI_t1Builder_)
	            return T4(t1Builder: t1Builder)
	        }
	        let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
	        self.init(t1Builder: t1Builder, t3: t3, t4Builder: t4Builder, anyT3Builder: anyT3Builder)
	    }
	}
	"""

	/// 2.4.5's text of the root.
	private static let everyCallSeesDeclarationTreeText = """
	extension Root {
	    public convenience init() {
	        func __safeDI_t1Builder() -> T1 {
	            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                AnyT3(__safeDI_anyT3Builder())
	            }
	            func __safeDI_t6Builder() -> T6 {
	                let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	                return T6(t1Builder: t1Builder)
	            }
	            let t6Builder = Instantiator<T6>(__safeDI_t6Builder)
	            return T1(t6Builder: t6Builder, t3: nil, anyT3Builder: anyT3Builder)
	        }
	        let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	        func __safeDI_anyT3Builder() -> T3 {
	            let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	            return T3(t1Builder: t1Builder)
	        }
	        let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	            AnyT3(__safeDI_anyT3Builder())
	        }
	        let t3 = T3(t1Builder: t1Builder)
	        func __safeDI_t4Builder() -> T4 {
	            func __safeDI_t1Builder() -> T1 {
	                func __safeDI_t6Builder() -> T6 {
	                    let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	                    return T6(t1Builder: t1Builder)
	                }
	                let t6Builder = Instantiator<T6>(__safeDI_t6Builder)
	                return T1(t6Builder: t6Builder, t3: t3, anyT3Builder: anyT3Builder)
	            }
	            let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	            return T4(t1Builder: t1Builder)
	        }
	        let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
	        self.init(t1Builder: t1Builder, t3: t3, t4Builder: t4Builder, anyT3Builder: anyT3Builder)
	    }
	}
	"""

	private static let twoLabelsReadOutsideCycleFixture = """
	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(t1Builder: Instantiator<T1>, t3: T3, t7: T7, t2Builder: Instantiator<T2>, anyT3Builder: ErasedInstantiator<(), AnyT3>) {
			self.t1Builder = t1Builder; self.t3 = t3; self.t7 = t7; self.t2Builder = t2Builder; self.anyT3Builder = anyT3Builder
		}
		@Instantiated let t1Builder: Instantiator<T1>
		@Instantiated let t3: T3
		@Instantiated let t7: T7
		@Instantiated let t2Builder: Instantiator<T2>
		@Instantiated(fulfilledByType: "T3", erasedToConcreteExistential: true) let anyT3Builder: ErasedInstantiator<(), AnyT3>
	}
	public final class AnyT3 {
		public init(_ value: T3) { self.value = value }
		public let value: T3
	}
	@Instantiable
	public final class T1: Instantiable {
		public init(t2Builder: Instantiator<T2>, t7: T7?, t3: T3?, anyT3Builder: ErasedInstantiator<(), AnyT3>) { self.t2Builder = t2Builder; self.t7 = t7; self.t3 = t3; self.anyT3Builder = anyT3Builder }
		@Instantiated let t2Builder: Instantiator<T2>
		@Received(onlyIfAvailable: true) let t7: T7?
		@Received(onlyIfAvailable: true) let t3: T3?
		@Received let anyT3Builder: ErasedInstantiator<(), AnyT3>
	}
	@Instantiable
	public final class T2: Instantiable {
		public init(t4Builder: Instantiator<T4>) { self.t4Builder = t4Builder }
		@Instantiated let t4Builder: Instantiator<T4>
	}
	@Instantiable
	public final class T3: Instantiable {
		public init(t1Builder: Instantiator<T1>) { self.t1Builder = t1Builder }
		@Received let t1Builder: Instantiator<T1>
	}
	@Instantiable
	public final class T4: Instantiable {
		public init(t1Builder: Instantiator<T1>) { self.t1Builder = t1Builder }
		@Instantiated let t1Builder: Instantiator<T1>
	}
	@Instantiable
	public final class T7: Instantiable {
		public init(t1Builder: Instantiator<T1>) { self.t1Builder = t1Builder }
		@Received let t1Builder: Instantiator<T1>
	}
	"""

	private static let twoLabelsReadOutsideCycleText = """
	extension Root {
	    public convenience init() {
	        func __safeDI_t1Builder(t7: T7?, t3: T3?, anyT3Builder: ErasedInstantiator<(), AnyT3>) -> T1 {
	            let t2Builder = Instantiator<T2> {
	                __safeDI_t2Builder(t7: t7, t3: t3)
	            }
	            return T1(t2Builder: t2Builder, t7: t7, t3: t3, anyT3Builder: anyT3Builder)
	        }
	        func __safeDI_t2Builder(t7: T7?, t3: T3?) -> T2 {
	            let t4Builder = Instantiator<T4> {
	                __safeDI_t4Builder(t7: t7, t3: t3)
	            }
	            return T2(t4Builder: t4Builder)
	        }
	        func __safeDI_t4Builder(t7: T7?, t3: T3?) -> T4 {
	            func __safeDI_t1Builder_received(t7: T7?, t3: T3?) -> T1 {
	                let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                    AnyT3(__safeDI_anyT3Builder_received())
	                }
	                return __safeDI_t1Builder(t7: t7, t3: t3, anyT3Builder: anyT3Builder)
	            }
	            let t1Builder = Instantiator<T1> {
	                __safeDI_t1Builder_received(t7: t7, t3: t3)
	            }
	            return T4(t1Builder: t1Builder)
	        }
	        func __safeDI_anyT3Builder() -> T3 {
	            let t1Builder = Instantiator<T1> {
	                __safeDI_t1Builder_received(t7: nil, t3: nil)
	            }
	            return T3(t1Builder: t1Builder)
	        }
	        func __safeDI_anyT3Builder_received() -> T3 {
	            __safeDI_anyT3Builder()
	        }
	        func __safeDI_t1Builder_received(t7: T7?, t3: T3?) -> T1 {
	            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                AnyT3(__safeDI_anyT3Builder_received())
	            }
	            return __safeDI_t1Builder(t7: t7, t3: t3, anyT3Builder: anyT3Builder)
	        }
	        let t1Builder = Instantiator<T1> {
	            __safeDI_t1Builder_received(t7: nil, t3: nil)
	        }
	        let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	            AnyT3(__safeDI_anyT3Builder_received())
	        }
	        let t3 = T3(t1Builder: t1Builder)
	        let t7 = T7(t1Builder: t1Builder)
	        let t2Builder = Instantiator<T2> {
	            __safeDI_t2Builder(t7: t7, t3: t3)
	        }
	        self.init(t1Builder: t1Builder, t3: t3, t7: t7, t2Builder: t2Builder, anyT3Builder: anyT3Builder)
	    }
	}
	"""

	/// 2.4.5's text of the root.
	private static let twoLabelsReadOutsideCycleTreeText = """
	extension Root {
	    public convenience init() {
	        func __safeDI_t1Builder() -> T1 {
	            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                AnyT3(__safeDI_anyT3Builder())
	            }
	            func __safeDI_t2Builder() -> T2 {
	                func __safeDI_t4Builder() -> T4 {
	                    let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	                    return T4(t1Builder: t1Builder)
	                }
	                let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
	                return T2(t4Builder: t4Builder)
	            }
	            let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
	            return T1(t2Builder: t2Builder, t7: nil, t3: nil, anyT3Builder: anyT3Builder)
	        }
	        let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	        func __safeDI_anyT3Builder() -> T3 {
	            let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	            return T3(t1Builder: t1Builder)
	        }
	        let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	            AnyT3(__safeDI_anyT3Builder())
	        }
	        let t3 = T3(t1Builder: t1Builder)
	        let t7 = T7(t1Builder: t1Builder)
	        func __safeDI_t2Builder() -> T2 {
	            func __safeDI_t4Builder() -> T4 {
	                func __safeDI_t1Builder() -> T1 {
	                    let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
	                    return T1(t2Builder: t2Builder, t7: t7, t3: t3, anyT3Builder: anyT3Builder)
	                }
	                let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	                return T4(t1Builder: t1Builder)
	            }
	            let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
	            return T2(t4Builder: t4Builder)
	        }
	        let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
	        self.init(t1Builder: t1Builder, t3: t3, t7: t7, t2Builder: t2Builder, anyT3Builder: anyT3Builder)
	    }
	}
	"""

	private static let labelDeclaredBetweenAfterPlaceOutsideCycleFixture = """
	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(t1Builder: Instantiator<T1>, t3: T3, t2Builder: Instantiator<T2>, anyT3Builder: ErasedInstantiator<(), AnyT3>) {
			self.t1Builder = t1Builder; self.t3 = t3; self.t2Builder = t2Builder; self.anyT3Builder = anyT3Builder
		}
		@Instantiated let t1Builder: Instantiator<T1>
		@Instantiated let t3: T3
		@Instantiated let t2Builder: Instantiator<T2>
		@Instantiated(fulfilledByType: "T3", erasedToConcreteExistential: true) let anyT3Builder: ErasedInstantiator<(), AnyT3>
	}
	public final class AnyT3 {
		public init(_ value: T3) { self.value = value }
		public let value: T3
	}
	@Instantiable
	public final class T1: Instantiable {
		public init(t2Builder: Instantiator<T2>, t3: T3?, anyT3Builder: ErasedInstantiator<(), AnyT3>) { self.t2Builder = t2Builder; self.t3 = t3; self.anyT3Builder = anyT3Builder }
		@Instantiated let t2Builder: Instantiator<T2>
		@Received(onlyIfAvailable: true) let t3: T3?
		@Received let anyT3Builder: ErasedInstantiator<(), AnyT3>
	}
	@Instantiable
	public final class T2: Instantiable {
		public init(t4Builder: Instantiator<T4>) { self.t4Builder = t4Builder }
		@Instantiated let t4Builder: Instantiator<T4>
	}
	@Instantiable
	public final class T3: Instantiable {
		public init(t1Builder: Instantiator<T1>) { self.t1Builder = t1Builder }
		@Received let t1Builder: Instantiator<T1>
	}
	@Instantiable
	public final class T4: Instantiable {
		public init(t1Builder: Instantiator<T1>, t3: T3) { self.t1Builder = t1Builder; self.t3 = t3 }
		@Instantiated let t1Builder: Instantiator<T1>
		@Instantiated let t3: T3
	}
	"""

	private static let labelDeclaredBetweenAfterPlaceOutsideCycleText = """
	extension Root {
	    public convenience init() {
	        func __safeDI_t1Builder(t3: T3?, anyT3Builder: ErasedInstantiator<(), AnyT3>) -> T1 {
	            let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
	            return T1(t2Builder: t2Builder, t3: nil, anyT3Builder: anyT3Builder)
	        }
	        func __safeDI_t2Builder() -> T2 {
	            let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
	            return T2(t4Builder: t4Builder)
	        }
	        func __safeDI_t4Builder() -> T4 {
	            func __safeDI_t1Builder_received() -> T1 {
	                let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                    AnyT3(__safeDI_anyT3Builder_received())
	                }
	                return __safeDI_t1Builder(t3: nil, anyT3Builder: anyT3Builder)
	            }
	            let t1Builder = Instantiator<T1>(__safeDI_t1Builder_received)
	            let t3 = T3(t1Builder: t1Builder)
	            return T4(t1Builder: t1Builder, t3: t3)
	        }
	        func __safeDI_anyT3Builder() -> T3 {
	            let t1Builder = Instantiator<T1>(__safeDI_t1Builder_received)
	            return T3(t1Builder: t1Builder)
	        }
	        func __safeDI_anyT3Builder_received() -> T3 {
	            __safeDI_anyT3Builder()
	        }
	        func __safeDI_t1Builder_received() -> T1 {
	            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                AnyT3(__safeDI_anyT3Builder_received())
	            }
	            return __safeDI_t1Builder(t3: nil, anyT3Builder: anyT3Builder)
	        }
	        let t1Builder = Instantiator<T1>(__safeDI_t1Builder_received)
	        let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	            AnyT3(__safeDI_anyT3Builder_received())
	        }
	        let t3 = T3(t1Builder: t1Builder)
	        let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
	        self.init(t1Builder: t1Builder, t3: t3, t2Builder: t2Builder, anyT3Builder: anyT3Builder)
	    }
	}
	"""

	/// 2.4.5's text of the root.
	private static let labelDeclaredBetweenAfterPlaceOutsideCycleTreeText = """
	extension Root {
	    public convenience init() {
	        func __safeDI_t1Builder(t3: T3?) -> T1 {
	            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                AnyT3(__safeDI_anyT3Builder())
	            }
	            func __safeDI_t2Builder() -> T2 {
	                func __safeDI_t4Builder() -> T4 {
	                    let t1Builder = Instantiator<T1> {
	                        __safeDI_t1Builder(t3: nil)
	                    }
	                    let t3 = T3(t1Builder: t1Builder)
	                    return T4(t1Builder: t1Builder, t3: t3)
	                }
	                let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
	                return T2(t4Builder: t4Builder)
	            }
	            let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
	            return T1(t2Builder: t2Builder, t3: t3, anyT3Builder: anyT3Builder)
	        }
	        func __safeDI_t1Builder_received() -> T1 {
	            __safeDI_t1Builder(t3: nil)
	        }
	        let t1Builder = Instantiator<T1>(__safeDI_t1Builder_received)
	        func __safeDI_anyT3Builder() -> T3 {
	            let t1Builder = Instantiator<T1>(__safeDI_t1Builder_received)
	            return T3(t1Builder: t1Builder)
	        }
	        let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	            AnyT3(__safeDI_anyT3Builder())
	        }
	        let t3 = T3(t1Builder: t1Builder)
	        func __safeDI_t2Builder() -> T2 {
	            func __safeDI_t4Builder() -> T4 {
	                func __safeDI_t1Builder() -> T1 {
	                    let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
	                    return T1(t2Builder: t2Builder, t3: nil, anyT3Builder: anyT3Builder)
	                }
	                let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	                let t3 = T3(t1Builder: t1Builder)
	                return T4(t1Builder: t1Builder, t3: t3)
	            }
	            let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
	            return T2(t4Builder: t4Builder)
	        }
	        let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
	        self.init(t1Builder: t1Builder, t3: t3, t2Builder: t2Builder, anyT3Builder: anyT3Builder)
	    }
	}
	"""

	private static let seamPlaceOutsideCycleFixture = """
	@Instantiable(generateDependencyTree: true)
	public final class Root: Instantiable {
		public init(t1Builder: Instantiator<T1>, t3: T3, t2Builder: Instantiator<T2>, anyT3Builder: ErasedInstantiator<(), AnyT3>) {
			self.t1Builder = t1Builder; self.t3 = t3; self.t2Builder = t2Builder; self.anyT3Builder = anyT3Builder
		}
		@Instantiated let t1Builder: Instantiator<T1>
		@Instantiated let t3: T3
		@Instantiated let t2Builder: Instantiator<T2>
		@Instantiated(fulfilledByType: "T3", erasedToConcreteExistential: true) let anyT3Builder: ErasedInstantiator<(), AnyT3>
	}
	public final class AnyT3 {
		public init(_ value: T3) { self.value = value }
		public let value: T3
	}
	@Instantiable
	public final class T1: Instantiable {
		public init(t2Builder: Instantiator<T2>, t3: T3?, anyT3Builder: ErasedInstantiator<(), AnyT3>) { self.t2Builder = t2Builder; self.t3 = t3; self.anyT3Builder = anyT3Builder }
		@Instantiated let t2Builder: Instantiator<T2>
		@Received(onlyIfAvailable: true) let t3: T3?
		@Received let anyT3Builder: ErasedInstantiator<(), AnyT3>
	}
	@Instantiable
	public final class T2: Instantiable {
		public init(t4Builder: Instantiator<T4>) { self.t4Builder = t4Builder }
		@Instantiated let t4Builder: Instantiator<T4>
	}
	@Instantiable
	public final class T3: Instantiable {
		public init(t1Builder: Instantiator<T1>) { self.t1Builder = t1Builder }
		@Received let t1Builder: Instantiator<T1>
	}
	@Instantiable
	public final class T4: Instantiable {
		public init(t1Builder: Instantiator<T1>) { self.t1Builder = t1Builder }
		@Instantiated let t1Builder: Instantiator<T1>
	}
	"""

	private static let seamPlaceOutsideCycleText = """
	extension Root {
	    /// Code you write and code SafeDI generates can both call this initializer.
	    public convenience init() {
	        @inline(never) func __safeDI_t1Builder(t3: T3?, anyT3Builder: ErasedInstantiator<(), AnyT3>) -> T1 {
	            let t2Builder = Instantiator<T2> {
	                __safeDI_t2Builder(t3: t3)
	            }
	            return T1(t2Builder: t2Builder, t3: t3, anyT3Builder: anyT3Builder)
	        }
	        @inline(never) func __safeDI_t2Builder(t3: T3?) -> T2 {
	            let t4Builder = Instantiator<T4> {
	                __safeDI_t4Builder(t3: t3)
	            }
	            return T2(t4Builder: t4Builder)
	        }
	        @inline(never) func __safeDI_t4Builder(t3: T3?) -> T4 {
	            @inline(never) func __safeDI_t1Builder_received(t3: T3?) -> T1 {
	                let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                    AnyT3(__safeDI_anyT3Builder_received())
	                }
	                return __safeDI_t1Builder(t3: t3, anyT3Builder: anyT3Builder)
	            }
	            let t1Builder = Instantiator<T1> {
	                __safeDI_t1Builder_received(t3: t3)
	            }
	            return T4(t1Builder: t1Builder)
	        }
	        @inline(never) func __safeDI_anyT3Builder() -> T3 {
	            let t1Builder = Instantiator<T1> {
	                __safeDI_t1Builder_received(t3: nil)
	            }
	            return T3(t1Builder: t1Builder)
	        }
	        @inline(never) func __safeDI_anyT3Builder_received() -> T3 {
	            __safeDI_anyT3Builder()
	        }
	        @inline(never) func __safeDI_t1Builder_received(t3: T3?) -> T1 {
	            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                AnyT3(__safeDI_anyT3Builder_received())
	            }
	            return __safeDI_t1Builder(t3: t3, anyT3Builder: anyT3Builder)
	        }
	        let t1Builder = Instantiator<T1> {
	            __safeDI_t1Builder_received(t3: nil)
	        }
	        let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	            AnyT3(__safeDI_anyT3Builder_received())
	        }
	        let t3 = T3(t1Builder: t1Builder)
	        let t2Builder = Instantiator<T2> {
	            __safeDI_t2Builder(t3: t3)
	        }
	        self.init(t1Builder: t1Builder, t3: t3, t2Builder: t2Builder, anyT3Builder: anyT3Builder)
	    }
	}

	extension Root {
	    public enum __safeDI_Root_CBF29CE484222325 {}
	}
	"""

	/// 2.4.5's text of the root.
	private static let seamPlaceOutsideCycleTreeText = """
	extension Root {
	    /// Code you write and code SafeDI generates can both call this initializer.
	    public convenience init() {
	        @inline(never) func __safeDI_t1Builder() -> T1 {
	            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                AnyT3(__safeDI_anyT3Builder())
	            }
	            @inline(never) func __safeDI_t2Builder() -> T2 {
	                @inline(never) func __safeDI_t4Builder() -> T4 {
	                    let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	                    return T4(t1Builder: t1Builder)
	                }
	                let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
	                return T2(t4Builder: t4Builder)
	            }
	            let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
	            return T1(t2Builder: t2Builder, t3: nil, anyT3Builder: anyT3Builder)
	        }
	        let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	        @inline(never) func __safeDI_anyT3Builder() -> T3 {
	            let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	            return T3(t1Builder: t1Builder)
	        }
	        let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	            AnyT3(__safeDI_anyT3Builder())
	        }
	        let t3 = T3(t1Builder: t1Builder)
	        @inline(never) func __safeDI_t2Builder() -> T2 {
	            @inline(never) func __safeDI_t4Builder() -> T4 {
	                @inline(never) func __safeDI_t1Builder() -> T1 {
	                    let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
	                    return T1(t2Builder: t2Builder, t3: t3, anyT3Builder: anyT3Builder)
	                }
	                let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	                return T4(t1Builder: t1Builder)
	            }
	            let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
	            return T2(t4Builder: t4Builder)
	        }
	        let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
	        self.init(t1Builder: t1Builder, t3: t3, t2Builder: t2Builder, anyT3Builder: anyT3Builder)
	    }
	}

	extension Root {
	    public enum __safeDI_Root_CBF29CE484222325 {}
	}
	"""

	private static let hostHoldingLoopReadingOnlyMatesFixture = """
	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(host: Host) { self.host = host }
		@Instantiated let host: Host
	}
	@Instantiable
	public final class Host: Instantiable {
		public init(anyT3Builder: ErasedInstantiator<(), AnyT3>, t1Builder: Instantiator<T1>, t3: T3, t2Builder: Instantiator<T2>) { self.anyT3Builder = anyT3Builder; self.t1Builder = t1Builder; self.t3 = t3; self.t2Builder = t2Builder }
		@Instantiated(fulfilledByType: "T3", erasedToConcreteExistential: true) let anyT3Builder: ErasedInstantiator<(), AnyT3>
		@Instantiated let t1Builder: Instantiator<T1>
		@Instantiated let t3: T3
		@Instantiated let t2Builder: Instantiator<T2>
	}
	@Instantiable
	public final class T1: Instantiable {
		public init(t3Builder: Instantiator<T3>, anyT3Builder: ErasedInstantiator<(), AnyT3>, t3: T3?) { self.t3Builder = t3Builder; self.anyT3Builder = anyT3Builder; self.t3 = t3 }
		@Instantiated let t3Builder: Instantiator<T3>
		@Received let anyT3Builder: ErasedInstantiator<(), AnyT3>
		@Received(onlyIfAvailable: true) let t3: T3?
	}
	@Instantiable
	public final class T2: Instantiable {
		public init(t1Builder: Instantiator<T1>) { self.t1Builder = t1Builder }
		@Instantiated let t1Builder: Instantiator<T1>
	}
	@Instantiable
	public final class T3: Instantiable {
		public init(t1Builder: Instantiator<T1>, t2Builder: Instantiator<T2>) { self.t1Builder = t1Builder; self.t2Builder = t2Builder }
		@Received let t1Builder: Instantiator<T1>
		@Instantiated let t2Builder: Instantiator<T2>
	}
	public final class AnyT3 {
		public init(_ value: T3) { self.value = value }
		public let value: T3
	}
	"""

	private static let hostHoldingLoopReadingOnlyMatesText = """
	extension Root {
	    public convenience init() {
	        func __safeDI_anyT3Builder(t1Builder: Instantiator<T1>, anyT3Builder: ErasedInstantiator<(), AnyT3>, t3: T3?) -> T3 {
	            let t2Builder = Instantiator<T2> {
	                __safeDI_t2Builder(anyT3Builder: anyT3Builder, t3: t3)
	            }
	            return T3(t1Builder: t1Builder, t2Builder: t2Builder)
	        }
	        func __safeDI_t2Builder(anyT3Builder: ErasedInstantiator<(), AnyT3>, t3: T3?) -> T2 {
	            let t1Builder = Instantiator<T1> {
	                __safeDI_t1Builder(anyT3Builder: anyT3Builder, t3: t3)
	            }
	            return T2(t1Builder: t1Builder)
	        }
	        func __safeDI_t1Builder(anyT3Builder: ErasedInstantiator<(), AnyT3>, t3: T3?) -> T1 {
	            let t1Builder = Instantiator<T1> {
	                __safeDI_t1Builder(anyT3Builder: anyT3Builder, t3: t3)
	            }
	            let t3Builder = Instantiator<T3> {
	                __safeDI_anyT3Builder(t1Builder: t1Builder, anyT3Builder: anyT3Builder, t3: t3)
	            }
	            return T1(t3Builder: t3Builder, anyT3Builder: anyT3Builder, t3: t3)
	        }
	        func __safeDI_anyT3Builder_received() -> T3 {
	            let t1Builder = Instantiator<T1>(__safeDI_t1Builder_received)
	            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                AnyT3(__safeDI_anyT3Builder_received())
	            }
	            return __safeDI_anyT3Builder(t1Builder: t1Builder, anyT3Builder: anyT3Builder, t3: nil)
	        }
	        func __safeDI_t1Builder_received() -> T1 {
	            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                AnyT3(__safeDI_anyT3Builder_received())
	            }
	            return __safeDI_t1Builder_(anyT3Builder: anyT3Builder)
	        }
	        func __safeDI_t1Builder_(anyT3Builder: ErasedInstantiator<(), AnyT3>) -> T1 {
	            let t1Builder = Instantiator<T1> {
	                __safeDI_t1Builder_(anyT3Builder: anyT3Builder)
	            }
	            let t3Builder = Instantiator<T3> {
	                __safeDI_anyT3Builder(t1Builder: t1Builder, anyT3Builder: anyT3Builder, t3: nil)
	            }
	            return T1(t3Builder: t3Builder, anyT3Builder: anyT3Builder, t3: nil)
	        }
	        func __safeDI_host() -> Host {
	            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                AnyT3(__safeDI_anyT3Builder_received())
	            }
	            let t1Builder = Instantiator<T1>(__safeDI_t1Builder_received)
	            let t3: T3 = __safeDI_anyT3Builder(t1Builder: t1Builder, anyT3Builder: anyT3Builder, t3: nil)
	            let t2Builder = Instantiator<T2> {
	                __safeDI_t2Builder(anyT3Builder: anyT3Builder, t3: t3)
	            }
	            return Host(anyT3Builder: anyT3Builder, t1Builder: t1Builder, t3: t3, t2Builder: t2Builder)
	        }
	        let host: Host = __safeDI_host()
	        self.init(host: host)
	    }
	}
	"""

	/// 2.4.5's text of the root.
	private static let hostHoldingLoopReadingOnlyMatesTreeText = """
	extension Root {
	    public convenience init() {
	        func __safeDI_anyT3Builder() -> T3 {
	            let t1Builder = Instantiator<T1>(__safeDI_t1Builder_)
	            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                AnyT3(__safeDI_anyT3Builder())
	            }
	            let t2Builder = Instantiator<T2> {
	                __safeDI_t2Builder(anyT3Builder: anyT3Builder, t3: nil)
	            }
	            return T3(t1Builder: t1Builder, t2Builder: t2Builder)
	        }
	        func __safeDI_t1Builder_() -> T1 {
	            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                AnyT3(__safeDI_anyT3Builder())
	            }
	            let t1Builder = Instantiator<T1>(__safeDI_t1Builder_)
	            let t3Builder = Instantiator<T3> {
	                __safeDI_t3Builder_(t1Builder: t1Builder)
	            }
	            return T1(t3Builder: t3Builder, anyT3Builder: anyT3Builder, t3: nil)
	        }
	        func __safeDI_t3Builder_(t1Builder: Instantiator<T1>) -> T3 {
	            let t2Builder = Instantiator<T2>(__safeDI_t2Builder_)
	            return T3(t1Builder: t1Builder, t2Builder: t2Builder)
	        }
	        func __safeDI_t2Builder_() -> T2 {
	            let t1Builder = Instantiator<T1>(__safeDI_t1Builder_)
	            return T2(t1Builder: t1Builder)
	        }
	        func __safeDI_t2Builder(anyT3Builder: ErasedInstantiator<(), AnyT3>, t3: T3?) -> T2 {
	            let t1Builder = Instantiator<T1> {
	                __safeDI_t1Builder(anyT3Builder: anyT3Builder, t3: t3)
	            }
	            return T2(t1Builder: t1Builder)
	        }
	        func __safeDI_t1Builder(anyT3Builder: ErasedInstantiator<(), AnyT3>, t3: T3?) -> T1 {
	            let t1Builder = Instantiator<T1> {
	                __safeDI_t1Builder(anyT3Builder: anyT3Builder, t3: t3)
	            }
	            let t3Builder = Instantiator<T3> {
	                __safeDI_t3Builder(t1Builder: t1Builder, anyT3Builder: anyT3Builder, t3: t3)
	            }
	            return T1(t3Builder: t3Builder, anyT3Builder: anyT3Builder, t3: t3)
	        }
	        func __safeDI_t3Builder(t1Builder: Instantiator<T1>, anyT3Builder: ErasedInstantiator<(), AnyT3>, t3: T3?) -> T3 {
	            let t2Builder = Instantiator<T2> {
	                __safeDI_t2Builder(anyT3Builder: anyT3Builder, t3: t3)
	            }
	            return T3(t1Builder: t1Builder, t2Builder: t2Builder)
	        }
	        func __safeDI_host() -> Host {
	            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                AnyT3(__safeDI_anyT3Builder())
	            }
	            let t1Builder = Instantiator<T1>(__safeDI_t1Builder_)
	            let t3: T3 = __safeDI_t3Builder(t1Builder: t1Builder, anyT3Builder: anyT3Builder, t3: nil)
	            let t2Builder = Instantiator<T2> {
	                __safeDI_t2Builder(anyT3Builder: anyT3Builder, t3: t3)
	            }
	            return Host(anyT3Builder: anyT3Builder, t1Builder: t1Builder, t3: t3, t2Builder: t2Builder)
	        }
	        let host: Host = __safeDI_host()
	        self.init(host: host)
	    }
	}
	"""

	private static let rootAndHostHoldingLoopFixture = """
	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(t1Builder: Instantiator<T1>, t3: T3, t2Builder: Instantiator<T2>, anyT3Builder: ErasedInstantiator<(), AnyT3>, host: Host) { self.t1Builder = t1Builder; self.t3 = t3; self.t2Builder = t2Builder; self.anyT3Builder = anyT3Builder; self.host = host }
		@Instantiated let t1Builder: Instantiator<T1>
		@Instantiated let t3: T3
		@Instantiated let t2Builder: Instantiator<T2>
		@Instantiated(fulfilledByType: "T3", erasedToConcreteExistential: true) let anyT3Builder: ErasedInstantiator<(), AnyT3>
		@Instantiated let host: Host
	}
	@Instantiable
	public final class Host: Instantiable {
		public init(t1Builder: Instantiator<T1>, t3: T3, t2Builder: Instantiator<T2>, anyT3Builder: ErasedInstantiator<(), AnyT3>) { self.t1Builder = t1Builder; self.t3 = t3; self.t2Builder = t2Builder; self.anyT3Builder = anyT3Builder }
		@Instantiated let t1Builder: Instantiator<T1>
		@Instantiated let t3: T3
		@Instantiated let t2Builder: Instantiator<T2>
		@Instantiated(fulfilledByType: "T3", erasedToConcreteExistential: true) let anyT3Builder: ErasedInstantiator<(), AnyT3>
	}
	@Instantiable
	public final class T1: Instantiable {
		public init(t2Builder: Instantiator<T2>, t3: T3?, anyT3Builder: ErasedInstantiator<(), AnyT3>) { self.t2Builder = t2Builder; self.t3 = t3; self.anyT3Builder = anyT3Builder }
		@Instantiated let t2Builder: Instantiator<T2>
		@Received(onlyIfAvailable: true) let t3: T3?
		@Received let anyT3Builder: ErasedInstantiator<(), AnyT3>
	}
	@Instantiable
	public final class T2: Instantiable {
		public init(t4Builder: Instantiator<T4>) { self.t4Builder = t4Builder }
		@Instantiated let t4Builder: Instantiator<T4>
	}
	@Instantiable
	public final class T3: Instantiable {
		public init(t1Builder: Instantiator<T1>) { self.t1Builder = t1Builder }
		@Received let t1Builder: Instantiator<T1>
	}
	public final class AnyT3 {
		public init(_ value: T3) { self.value = value }
		public let value: T3
	}
	@Instantiable
	public final class T4: Instantiable {
		public init(t1Builder: Instantiator<T1>) { self.t1Builder = t1Builder }
		@Instantiated let t1Builder: Instantiator<T1>
	}
	"""

	private static let rootAndHostHoldingLoopText = """
	extension Root {
	    public convenience init() {
	        func __safeDI_t1Builder(t3: T3?, anyT3Builder: ErasedInstantiator<(), AnyT3>) -> T1 {
	            let t2Builder = Instantiator<T2> {
	                __safeDI_t2Builder(t3: t3)
	            }
	            return T1(t2Builder: t2Builder, t3: t3, anyT3Builder: anyT3Builder)
	        }
	        func __safeDI_t2Builder(t3: T3?) -> T2 {
	            let t4Builder = Instantiator<T4> {
	                __safeDI_t4Builder(t3: t3)
	            }
	            return T2(t4Builder: t4Builder)
	        }
	        func __safeDI_t4Builder(t3: T3?) -> T4 {
	            func __safeDI_t1Builder_received() -> T1 {
	                let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                    AnyT3(__safeDI_anyT3Builder())
	                }
	                return __safeDI_t1Builder(t3: t3, anyT3Builder: anyT3Builder)
	            }
	            let t1Builder = Instantiator<T1>(__safeDI_t1Builder_received)
	            return T4(t1Builder: t1Builder)
	        }
	        func __safeDI_anyT3Builder() -> T3 {
	            let t1Builder = Instantiator<T1>(__safeDI_t1Builder_received)
	            return T3(t1Builder: t1Builder)
	        }
	        func __safeDI_anyT3Builder_received() -> T3 {
	            __safeDI_anyT3Builder()
	        }
	        func __safeDI_t1Builder_received() -> T1 {
	            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                AnyT3(__safeDI_anyT3Builder_received())
	            }
	            return __safeDI_t1Builder(t3: nil, anyT3Builder: anyT3Builder)
	        }
	        let t1Builder = Instantiator<T1>(__safeDI_t1Builder_received)
	        let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	            AnyT3(__safeDI_anyT3Builder_received())
	        }
	        let t3 = T3(t1Builder: t1Builder)
	        let t2Builder = Instantiator<T2> {
	            __safeDI_t2Builder(t3: t3)
	        }
	        func __safeDI_anyT3Builder_() -> T3 {
	            let t1Builder = Instantiator<T1>(__safeDI_t1Builder_received)
	            return T3(t1Builder: t1Builder)
	        }
	        func __safeDI_anyT3Builder_received_() -> T3 {
	            __safeDI_anyT3Builder_()
	        }
	        func __safeDI_host() -> Host {
	            func __safeDI_t1Builder_received() -> T1 {
	                let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                    AnyT3(__safeDI_anyT3Builder_received_())
	                }
	                return __safeDI_t1Builder(t3: nil, anyT3Builder: anyT3Builder)
	            }
	            let t1Builder = Instantiator<T1>(__safeDI_t1Builder_received)
	            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                AnyT3(__safeDI_anyT3Builder_received_())
	            }
	            let t3 = T3(t1Builder: t1Builder)
	            let t2Builder = Instantiator<T2> {
	                __safeDI_t2Builder(t3: t3)
	            }
	            return Host(t1Builder: t1Builder, t3: t3, t2Builder: t2Builder, anyT3Builder: anyT3Builder)
	        }
	        let host: Host = __safeDI_host()
	        self.init(t1Builder: t1Builder, t3: t3, t2Builder: t2Builder, anyT3Builder: anyT3Builder, host: host)
	    }
	}
	"""

	/// 2.4.5's text of the root.
	private static let rootAndHostHoldingLoopTreeText = """
	extension Root {
	    public convenience init() {
	        func __safeDI_t1Builder() -> T1 {
	            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                AnyT3(__safeDI_anyT3Builder())
	            }
	            func __safeDI_t2Builder() -> T2 {
	                func __safeDI_t4Builder() -> T4 {
	                    let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	                    return T4(t1Builder: t1Builder)
	                }
	                let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
	                return T2(t4Builder: t4Builder)
	            }
	            let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
	            return T1(t2Builder: t2Builder, t3: nil, anyT3Builder: anyT3Builder)
	        }
	        let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	        func __safeDI_anyT3Builder() -> T3 {
	            let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	            return T3(t1Builder: t1Builder)
	        }
	        let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	            AnyT3(__safeDI_anyT3Builder())
	        }
	        let t3 = T3(t1Builder: t1Builder)
	        func __safeDI_t2Builder() -> T2 {
	            func __safeDI_t4Builder() -> T4 {
	                func __safeDI_t1Builder() -> T1 {
	                    let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
	                    return T1(t2Builder: t2Builder, t3: t3, anyT3Builder: anyT3Builder)
	                }
	                let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	                return T4(t1Builder: t1Builder)
	            }
	            let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
	            return T2(t4Builder: t4Builder)
	        }
	        let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
	        func __safeDI_host() -> Host {
	            func __safeDI_t1Builder() -> T1 {
	                let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                    AnyT3(__safeDI_anyT3Builder())
	                }
	                func __safeDI_t2Builder() -> T2 {
	                    func __safeDI_t4Builder() -> T4 {
	                        let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	                        return T4(t1Builder: t1Builder)
	                    }
	                    let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
	                    return T2(t4Builder: t4Builder)
	                }
	                let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
	                return T1(t2Builder: t2Builder, t3: nil, anyT3Builder: anyT3Builder)
	            }
	            let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	            func __safeDI_anyT3Builder() -> T3 {
	                let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	                return T3(t1Builder: t1Builder)
	            }
	            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                AnyT3(__safeDI_anyT3Builder())
	            }
	            let t3 = T3(t1Builder: t1Builder)
	            func __safeDI_t2Builder() -> T2 {
	                func __safeDI_t4Builder() -> T4 {
	                    func __safeDI_t1Builder() -> T1 {
	                        let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
	                        return T1(t2Builder: t2Builder, t3: t3, anyT3Builder: anyT3Builder)
	                    }
	                    let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	                    return T4(t1Builder: t1Builder)
	                }
	                let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
	                return T2(t4Builder: t4Builder)
	            }
	            let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
	            return Host(t1Builder: t1Builder, t3: t3, t2Builder: t2Builder, anyT3Builder: anyT3Builder)
	        }
	        let host: Host = __safeDI_host()
	        self.init(t1Builder: t1Builder, t3: t3, t2Builder: t2Builder, anyT3Builder: anyT3Builder, host: host)
	    }
	}
	"""

	private static let hostBeforeRootHoldingLoopFixture = """
	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(host: Host, t1Builder: Instantiator<T1>, t3: T3, t2Builder: Instantiator<T2>, anyT3Builder: ErasedInstantiator<(), AnyT3>) { self.host = host; self.t1Builder = t1Builder; self.t3 = t3; self.t2Builder = t2Builder; self.anyT3Builder = anyT3Builder }
		@Instantiated let host: Host
		@Instantiated let t1Builder: Instantiator<T1>
		@Instantiated let t3: T3
		@Instantiated let t2Builder: Instantiator<T2>
		@Instantiated(fulfilledByType: "T3", erasedToConcreteExistential: true) let anyT3Builder: ErasedInstantiator<(), AnyT3>
	}
	@Instantiable
	public final class Host: Instantiable {
		public init(t1Builder: Instantiator<T1>, t3: T3, t2Builder: Instantiator<T2>, anyT3Builder: ErasedInstantiator<(), AnyT3>) { self.t1Builder = t1Builder; self.t3 = t3; self.t2Builder = t2Builder; self.anyT3Builder = anyT3Builder }
		@Instantiated let t1Builder: Instantiator<T1>
		@Instantiated let t3: T3
		@Instantiated let t2Builder: Instantiator<T2>
		@Instantiated(fulfilledByType: "T3", erasedToConcreteExistential: true) let anyT3Builder: ErasedInstantiator<(), AnyT3>
	}
	@Instantiable
	public final class T1: Instantiable {
		public init(t2Builder: Instantiator<T2>, t3: T3?, anyT3Builder: ErasedInstantiator<(), AnyT3>) { self.t2Builder = t2Builder; self.t3 = t3; self.anyT3Builder = anyT3Builder }
		@Instantiated let t2Builder: Instantiator<T2>
		@Received(onlyIfAvailable: true) let t3: T3?
		@Received let anyT3Builder: ErasedInstantiator<(), AnyT3>
	}
	@Instantiable
	public final class T2: Instantiable {
		public init(t4Builder: Instantiator<T4>) { self.t4Builder = t4Builder }
		@Instantiated let t4Builder: Instantiator<T4>
	}
	@Instantiable
	public final class T3: Instantiable {
		public init(t1Builder: Instantiator<T1>) { self.t1Builder = t1Builder }
		@Received let t1Builder: Instantiator<T1>
	}
	public final class AnyT3 {
		public init(_ value: T3) { self.value = value }
		public let value: T3
	}
	@Instantiable
	public final class T4: Instantiable {
		public init(t1Builder: Instantiator<T1>) { self.t1Builder = t1Builder }
		@Instantiated let t1Builder: Instantiator<T1>
	}
	"""

	private static let hostBeforeRootHoldingLoopText = """
	extension Root {
	    public convenience init() {
	        func __safeDI_t1Builder(t3: T3?, anyT3Builder: ErasedInstantiator<(), AnyT3>) -> T1 {
	            let t2Builder = Instantiator<T2> {
	                __safeDI_t2Builder(t3: t3)
	            }
	            return T1(t2Builder: t2Builder, t3: t3, anyT3Builder: anyT3Builder)
	        }
	        func __safeDI_t2Builder(t3: T3?) -> T2 {
	            let t4Builder = Instantiator<T4> {
	                __safeDI_t4Builder(t3: t3)
	            }
	            return T2(t4Builder: t4Builder)
	        }
	        func __safeDI_t4Builder(t3: T3?) -> T4 {
	            func __safeDI_t1Builder_received() -> T1 {
	                let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                    AnyT3(__safeDI_anyT3Builder())
	                }
	                return __safeDI_t1Builder(t3: t3, anyT3Builder: anyT3Builder)
	            }
	            let t1Builder = Instantiator<T1>(__safeDI_t1Builder_received)
	            return T4(t1Builder: t1Builder)
	        }
	        func __safeDI_anyT3Builder() -> T3 {
	            let t1Builder = Instantiator<T1>(__safeDI_t1Builder_received)
	            return T3(t1Builder: t1Builder)
	        }
	        func __safeDI_anyT3Builder_received() -> T3 {
	            __safeDI_anyT3Builder()
	        }
	        func __safeDI_host() -> Host {
	            func __safeDI_t1Builder_received() -> T1 {
	                let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                    AnyT3(__safeDI_anyT3Builder_received())
	                }
	                return __safeDI_t1Builder(t3: nil, anyT3Builder: anyT3Builder)
	            }
	            let t1Builder = Instantiator<T1>(__safeDI_t1Builder_received)
	            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                AnyT3(__safeDI_anyT3Builder_received())
	            }
	            let t3 = T3(t1Builder: t1Builder)
	            let t2Builder = Instantiator<T2> {
	                __safeDI_t2Builder(t3: t3)
	            }
	            return Host(t1Builder: t1Builder, t3: t3, t2Builder: t2Builder, anyT3Builder: anyT3Builder)
	        }
	        let host: Host = __safeDI_host()
	        func __safeDI_t1Builder_received() -> T1 {
	            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                AnyT3(__safeDI_anyT3Builder_received())
	            }
	            return __safeDI_t1Builder(t3: nil, anyT3Builder: anyT3Builder)
	        }
	        let t1Builder = Instantiator<T1>(__safeDI_t1Builder_received)
	        let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	            AnyT3(__safeDI_anyT3Builder_received())
	        }
	        let t3 = T3(t1Builder: t1Builder)
	        let t2Builder = Instantiator<T2> {
	            __safeDI_t2Builder(t3: t3)
	        }
	        self.init(host: host, t1Builder: t1Builder, t3: t3, t2Builder: t2Builder, anyT3Builder: anyT3Builder)
	    }
	}
	"""

	/// 2.4.5's text of the root.
	private static let hostBeforeRootHoldingLoopTreeText = """
	extension Root {
	    public convenience init() {
	        func __safeDI_t1Builder() -> T1 {
	            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                AnyT3(__safeDI_anyT3Builder())
	            }
	            let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
	            return T1(t2Builder: t2Builder, t3: nil, anyT3Builder: anyT3Builder)
	        }
	        func __safeDI_t2Builder() -> T2 {
	            let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
	            return T2(t4Builder: t4Builder)
	        }
	        func __safeDI_t4Builder() -> T4 {
	            let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	            return T4(t1Builder: t1Builder)
	        }
	        func __safeDI_anyT3Builder() -> T3 {
	            let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	            return T3(t1Builder: t1Builder)
	        }
	        func __safeDI_t2Builder_(t3: T3?, anyT3Builder: ErasedInstantiator<(), AnyT3>) -> T2 {
	            let t4Builder = Instantiator<T4> {
	                __safeDI_t4Builder_(t3: t3, anyT3Builder: anyT3Builder)
	            }
	            return T2(t4Builder: t4Builder)
	        }
	        func __safeDI_t4Builder_(t3: T3?, anyT3Builder: ErasedInstantiator<(), AnyT3>) -> T4 {
	            let t1Builder = Instantiator<T1> {
	                __safeDI_t1Builder_(t3: t3, anyT3Builder: anyT3Builder)
	            }
	            return T4(t1Builder: t1Builder)
	        }
	        func __safeDI_t1Builder_(t3: T3?, anyT3Builder: ErasedInstantiator<(), AnyT3>) -> T1 {
	            let t2Builder = Instantiator<T2> {
	                __safeDI_t2Builder_(t3: t3, anyT3Builder: anyT3Builder)
	            }
	            return T1(t2Builder: t2Builder, t3: t3, anyT3Builder: anyT3Builder)
	        }
	        func __safeDI_host() -> Host {
	            let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                AnyT3(__safeDI_anyT3Builder())
	            }
	            let t3 = T3(t1Builder: t1Builder)
	            let t2Builder = Instantiator<T2> {
	                __safeDI_t2Builder_(t3: t3, anyT3Builder: anyT3Builder)
	            }
	            return Host(t1Builder: t1Builder, t3: t3, t2Builder: t2Builder, anyT3Builder: anyT3Builder)
	        }
	        let host: Host = __safeDI_host()
	        let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	        let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	            AnyT3(__safeDI_anyT3Builder())
	        }
	        let t3 = T3(t1Builder: t1Builder)
	        let t2Builder = Instantiator<T2> {
	            __safeDI_t2Builder_(t3: t3, anyT3Builder: anyT3Builder)
	        }
	        self.init(host: host, t1Builder: t1Builder, t3: t3, t2Builder: t2Builder, anyT3Builder: anyT3Builder)
	    }
	}
	"""

	private static let hostAfterRootHoldingLoopReadingOwnParameterFixture = """
	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(t1Builder: Instantiator<T1>, t2Builder: Instantiator<T2>, anyT3Builder: ErasedInstantiator<(), AnyT3>, host: Host) { self.t1Builder = t1Builder; self.t2Builder = t2Builder; self.anyT3Builder = anyT3Builder; self.host = host }
		@Instantiated let t1Builder: Instantiator<T1>
		@Instantiated let t2Builder: Instantiator<T2>
		@Instantiated(fulfilledByType: "T3", erasedToConcreteExistential: true) let anyT3Builder: ErasedInstantiator<(), AnyT3>
		@Instantiated let host: Host
	}
	@Instantiable
	public final class Host: Instantiable {
		public init(t1Builder: Instantiator<T1>, t3: T3, t2Builder: Instantiator<T2>, anyT3Builder: ErasedInstantiator<(), AnyT3>) { self.t1Builder = t1Builder; self.t3 = t3; self.t2Builder = t2Builder; self.anyT3Builder = anyT3Builder }
		@Instantiated let t1Builder: Instantiator<T1>
		@Instantiated let t3: T3
		@Instantiated let t2Builder: Instantiator<T2>
		@Instantiated(fulfilledByType: "T3", erasedToConcreteExistential: true) let anyT3Builder: ErasedInstantiator<(), AnyT3>
	}
	@Instantiable
	public final class T1: Instantiable {
		public init(t2Builder: Instantiator<T2>, t3: T3?, anyT3Builder: ErasedInstantiator<(), AnyT3>) { self.t2Builder = t2Builder; self.t3 = t3; self.anyT3Builder = anyT3Builder }
		@Instantiated let t2Builder: Instantiator<T2>
		@Received(onlyIfAvailable: true) let t3: T3?
		@Received let anyT3Builder: ErasedInstantiator<(), AnyT3>
	}
	@Instantiable
	public final class T2: Instantiable {
		public init(t4Builder: Instantiator<T4>) { self.t4Builder = t4Builder }
		@Instantiated let t4Builder: Instantiator<T4>
	}
	@Instantiable
	public final class T3: Instantiable {
		public init(t1Builder: Instantiator<T1>) { self.t1Builder = t1Builder }
		@Received let t1Builder: Instantiator<T1>
	}
	public final class AnyT3 {
		public init(_ value: T3) { self.value = value }
		public let value: T3
	}
	@Instantiable
	public final class T4: Instantiable {
		public init(anyT3Builder: ErasedInstantiator<(), AnyT3>, t1Builder: Instantiator<T1>) { self.anyT3Builder = anyT3Builder; self.t1Builder = t1Builder }
		@Instantiated(fulfilledByType: "T3", erasedToConcreteExistential: true) let anyT3Builder: ErasedInstantiator<(), AnyT3>
		@Instantiated let t1Builder: Instantiator<T1>
	}
	"""

	private static let hostAfterRootHoldingLoopReadingOwnParameterText = """
	extension Root {
	    public convenience init() {
	        func __safeDI_t1Builder(t3: T3?, anyT3Builder: ErasedInstantiator<(), AnyT3>) -> T1 {
	            let t2Builder = Instantiator<T2> {
	                __safeDI_t2Builder(t3: t3)
	            }
	            return T1(t2Builder: t2Builder, t3: t3, anyT3Builder: anyT3Builder)
	        }
	        func __safeDI_t2Builder(t3: T3?) -> T2 {
	            let t4Builder = Instantiator<T4> {
	                __safeDI_t4Builder(t3: t3)
	            }
	            return T2(t4Builder: t4Builder)
	        }
	        func __safeDI_t4Builder(t3: T3?) -> T4 {
	            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                AnyT3(__safeDI_anyT3Builder_received(t3: t3))
	            }
	            func __safeDI_t1Builder_received(t3: T3?) -> T1 {
	                let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                    AnyT3(__safeDI_anyT3Builder_received(t3: t3))
	                }
	                return __safeDI_t1Builder(t3: t3, anyT3Builder: anyT3Builder)
	            }
	            let t1Builder = Instantiator<T1> {
	                __safeDI_t1Builder_received(t3: t3)
	            }
	            return T4(anyT3Builder: anyT3Builder, t1Builder: t1Builder)
	        }
	        func __safeDI_anyT3Builder(t3: T3?) -> T3 {
	            let t1Builder = Instantiator<T1> {
	                __safeDI_t1Builder_received(t3: t3)
	            }
	            return T3(t1Builder: t1Builder)
	        }
	        func __safeDI_anyT3Builder_received(t3: T3?) -> T3 {
	            __safeDI_anyT3Builder(t3: t3)
	        }
	        func __safeDI_t1Builder_received(t3: T3?) -> T1 {
	            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                AnyT3(__safeDI_anyT3Builder_received(t3: t3))
	            }
	            return __safeDI_t1Builder(t3: t3, anyT3Builder: anyT3Builder)
	        }
	        let t1Builder = Instantiator<T1> {
	            __safeDI_t1Builder_received(t3: nil)
	        }
	        let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	            AnyT3(__safeDI_anyT3Builder_received(t3: nil))
	        }
	        let t2Builder = Instantiator<T2> {
	            __safeDI_t2Builder(t3: nil)
	        }
	        func __safeDI_host() -> Host {
	            func __safeDI_t1Builder_received(t3: T3?) -> T1 {
	                let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                    AnyT3(__safeDI_anyT3Builder_received(t3: t3))
	                }
	                return __safeDI_t1Builder(t3: t3, anyT3Builder: anyT3Builder)
	            }
	            let t1Builder = Instantiator<T1> {
	                __safeDI_t1Builder_received(t3: nil)
	            }
	            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                AnyT3(__safeDI_anyT3Builder_received(t3: nil))
	            }
	            let t3 = T3(t1Builder: t1Builder)
	            let t2Builder = Instantiator<T2> {
	                __safeDI_t2Builder(t3: t3)
	            }
	            return Host(t1Builder: t1Builder, t3: t3, t2Builder: t2Builder, anyT3Builder: anyT3Builder)
	        }
	        let host: Host = __safeDI_host()
	        self.init(t1Builder: t1Builder, t2Builder: t2Builder, anyT3Builder: anyT3Builder, host: host)
	    }
	}
	"""

	/// 2.4.5's text of the root.
	private static let hostAfterRootHoldingLoopReadingOwnParameterTreeText = """
	extension Root {
	    public convenience init() {
	        func __safeDI_t1Builder(anyT3Builder: ErasedInstantiator<(), AnyT3>) -> T1 {
	            func __safeDI_t2Builder() -> T2 {
	                func __safeDI_t4Builder() -> T4 {
	                    func __safeDI_anyT3Builder() -> T3 {
	                        let t1Builder = Instantiator<T1>(__safeDI_t1Builder_received)
	                        return T3(t1Builder: t1Builder)
	                    }
	                    let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                        AnyT3(__safeDI_anyT3Builder())
	                    }
	                    func __safeDI_t1Builder_received() -> T1 {
	                        let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                            AnyT3(__safeDI_anyT3Builder())
	                        }
	                        return __safeDI_t1Builder(anyT3Builder: anyT3Builder)
	                    }
	                    let t1Builder = Instantiator<T1>(__safeDI_t1Builder_received)
	                    return T4(anyT3Builder: anyT3Builder, t1Builder: t1Builder)
	                }
	                let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
	                return T2(t4Builder: t4Builder)
	            }
	            let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
	            return T1(t2Builder: t2Builder, t3: nil, anyT3Builder: anyT3Builder)
	        }
	        func __safeDI_t1Builder_received() -> T1 {
	            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                AnyT3(__safeDI_anyT3Builder())
	            }
	            return __safeDI_t1Builder(anyT3Builder: anyT3Builder)
	        }
	        let t1Builder = Instantiator<T1>(__safeDI_t1Builder_received)
	        func __safeDI_anyT3Builder() -> T3 {
	            let t1Builder = Instantiator<T1>(__safeDI_t1Builder_received)
	            return T3(t1Builder: t1Builder)
	        }
	        let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	            AnyT3(__safeDI_anyT3Builder())
	        }
	        func __safeDI_t2Builder() -> T2 {
	            func __safeDI_t4Builder() -> T4 {
	                func __safeDI_anyT3Builder() -> T3 {
	                    let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	                    return T3(t1Builder: t1Builder)
	                }
	                let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                    AnyT3(__safeDI_anyT3Builder())
	                }
	                func __safeDI_t1Builder() -> T1 {
	                    let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                        AnyT3(__safeDI_anyT3Builder())
	                    }
	                    let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
	                    return T1(t2Builder: t2Builder, t3: nil, anyT3Builder: anyT3Builder)
	                }
	                let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	                return T4(anyT3Builder: anyT3Builder, t1Builder: t1Builder)
	            }
	            let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
	            return T2(t4Builder: t4Builder)
	        }
	        let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
	        func __safeDI_host() -> Host {
	            func __safeDI_t1Builder(anyT3Builder: ErasedInstantiator<(), AnyT3>) -> T1 {
	                func __safeDI_t2Builder() -> T2 {
	                    func __safeDI_t4Builder() -> T4 {
	                        func __safeDI_anyT3Builder() -> T3 {
	                            let t1Builder = Instantiator<T1>(__safeDI_t1Builder_received)
	                            return T3(t1Builder: t1Builder)
	                        }
	                        let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                            AnyT3(__safeDI_anyT3Builder())
	                        }
	                        func __safeDI_t1Builder_received() -> T1 {
	                            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                                AnyT3(__safeDI_anyT3Builder())
	                            }
	                            return __safeDI_t1Builder(anyT3Builder: anyT3Builder)
	                        }
	                        let t1Builder = Instantiator<T1>(__safeDI_t1Builder_received)
	                        return T4(anyT3Builder: anyT3Builder, t1Builder: t1Builder)
	                    }
	                    let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
	                    return T2(t4Builder: t4Builder)
	                }
	                let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
	                return T1(t2Builder: t2Builder, t3: nil, anyT3Builder: anyT3Builder)
	            }
	            func __safeDI_t1Builder_received() -> T1 {
	                let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                    AnyT3(__safeDI_anyT3Builder())
	                }
	                return __safeDI_t1Builder(anyT3Builder: anyT3Builder)
	            }
	            let t1Builder = Instantiator<T1>(__safeDI_t1Builder_received)
	            func __safeDI_anyT3Builder() -> T3 {
	                let t1Builder = Instantiator<T1>(__safeDI_t1Builder_received)
	                return T3(t1Builder: t1Builder)
	            }
	            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                AnyT3(__safeDI_anyT3Builder())
	            }
	            let t3 = T3(t1Builder: t1Builder)
	            func __safeDI_t2Builder() -> T2 {
	                func __safeDI_t4Builder() -> T4 {
	                    func __safeDI_anyT3Builder() -> T3 {
	                        let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	                        return T3(t1Builder: t1Builder)
	                    }
	                    let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                        AnyT3(__safeDI_anyT3Builder())
	                    }
	                    func __safeDI_t1Builder() -> T1 {
	                        let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                            AnyT3(__safeDI_anyT3Builder())
	                        }
	                        let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
	                        return T1(t2Builder: t2Builder, t3: t3, anyT3Builder: anyT3Builder)
	                    }
	                    let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	                    return T4(anyT3Builder: anyT3Builder, t1Builder: t1Builder)
	                }
	                let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
	                return T2(t4Builder: t4Builder)
	            }
	            let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
	            return Host(t1Builder: t1Builder, t3: t3, t2Builder: t2Builder, anyT3Builder: anyT3Builder)
	        }
	        let host: Host = __safeDI_host()
	        self.init(t1Builder: t1Builder, t2Builder: t2Builder, anyT3Builder: anyT3Builder, host: host)
	    }
	}
	"""

	private static let hostBeforeRootHoldingLoopBetweenItsLabelFixture = """
	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(host: Host, anyT3Builder: ErasedInstantiator<(), AnyT3>, t1Builder: Instantiator<T1>, t2Builder: Instantiator<T2>) { self.host = host; self.anyT3Builder = anyT3Builder; self.t1Builder = t1Builder; self.t2Builder = t2Builder }
		@Instantiated let host: Host
		@Instantiated(fulfilledByType: "T3", erasedToConcreteExistential: true) let anyT3Builder: ErasedInstantiator<(), AnyT3>
		@Instantiated let t1Builder: Instantiator<T1>
		@Instantiated let t2Builder: Instantiator<T2>
	}
	@Instantiable
	public final class Host: Instantiable {
		public init(t1Builder: Instantiator<T1>, t3: T3, t2Builder: Instantiator<T2>) { self.t1Builder = t1Builder; self.t3 = t3; self.t2Builder = t2Builder }
		@Instantiated let t1Builder: Instantiator<T1>
		@Instantiated let t3: T3
		@Instantiated let t2Builder: Instantiator<T2>
	}
	@Instantiable
	public final class T1: Instantiable {
		public init(t2Builder: Instantiator<T2>, t3: T3?, anyT3Builder: ErasedInstantiator<(), AnyT3>, t2: T2) { self.t2Builder = t2Builder; self.t3 = t3; self.anyT3Builder = anyT3Builder; self.t2 = t2 }
		@Instantiated let t2Builder: Instantiator<T2>
		@Received(onlyIfAvailable: true) let t3: T3?
		@Received let anyT3Builder: ErasedInstantiator<(), AnyT3>
		@Instantiated let t2: T2
	}
	@Instantiable
	public final class T2: Instantiable {
		public init(t4Builder: Instantiator<T4>) { self.t4Builder = t4Builder }
		@Instantiated let t4Builder: Instantiator<T4>
	}
	@Instantiable
	public final class T3: Instantiable {
		public init(t1Builder: Instantiator<T1>?, host2Builder: Instantiator<Host2>) { self.t1Builder = t1Builder; self.host2Builder = host2Builder }
		@Received(onlyIfAvailable: true) let t1Builder: Instantiator<T1>?
		@Instantiated let host2Builder: Instantiator<Host2>
	}
	public final class AnyT3 {
		public init(_ value: T3) { self.value = value }
		public let value: T3
	}
	@Instantiable
	public final class T4: Instantiable {
		public init(anyT3Builder: ErasedInstantiator<(), AnyT3>, t1Builder: Instantiator<T1>) { self.anyT3Builder = anyT3Builder; self.t1Builder = t1Builder }
		@Instantiated(fulfilledByType: "T3", erasedToConcreteExistential: true) let anyT3Builder: ErasedInstantiator<(), AnyT3>
		@Instantiated let t1Builder: Instantiator<T1>
	}
	@Instantiable
	public final class Host2: Instantiable {
		public init() {}
	}
	"""

	private static let hostBeforeRootHoldingLoopBetweenItsLabelText = """
	extension Root {
	    public convenience init() {
	        func __safeDI_anyT3Builder(t3: T3?) -> T3 {
	            let t1Builder = Instantiator<T1> {
	                __safeDI_t1Builder_received(t3: t3)
	            }
	            let host2Builder = Instantiator<Host2>(__safeDI_host2Builder)
	            return T3(t1Builder: t1Builder, host2Builder: host2Builder)
	        }
	        func __safeDI_anyT3Builder_received(t3: T3?) -> T3 {
	            __safeDI_anyT3Builder(t3: t3)
	        }
	        func __safeDI_t1Builder(t3: T3?, anyT3Builder: ErasedInstantiator<(), AnyT3>) -> T1 {
	            let t2Builder = Instantiator<T2> {
	                __safeDI_t2Builder(t3: t3)
	            }
	            let t2: T2 = __safeDI_t2Builder(t3: t3)
	            return T1(t2Builder: t2Builder, t3: t3, anyT3Builder: anyT3Builder, t2: t2)
	        }
	        func __safeDI_t2Builder(t3: T3?) -> T2 {
	            let t4Builder = Instantiator<T4> {
	                __safeDI_t4Builder(t3: t3)
	            }
	            return T2(t4Builder: t4Builder)
	        }
	        func __safeDI_t4Builder(t3: T3?) -> T4 {
	            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                AnyT3(__safeDI_anyT3Builder_received(t3: t3))
	            }
	            func __safeDI_t1Builder_received(t3: T3?) -> T1 {
	                let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                    AnyT3(__safeDI_anyT3Builder_received(t3: t3))
	                }
	                return __safeDI_t1Builder(t3: t3, anyT3Builder: anyT3Builder)
	            }
	            let t1Builder = Instantiator<T1> {
	                __safeDI_t1Builder_received(t3: t3)
	            }
	            return T4(anyT3Builder: anyT3Builder, t1Builder: t1Builder)
	        }
	        func __safeDI_host2Builder() -> Host2 {
	            Host2()
	        }
	        let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	            AnyT3(__safeDI_anyT3Builder_received(t3: nil))
	        }
	        func __safeDI_t1Builder_received(t3: T3?) -> T1 {
	            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                AnyT3(__safeDI_anyT3Builder_received(t3: t3))
	            }
	            return __safeDI_t1Builder(t3: t3, anyT3Builder: anyT3Builder)
	        }
	        let t1Builder = Instantiator<T1> {
	            __safeDI_t1Builder_received(t3: nil)
	        }
	        func __safeDI_t3() -> T3 {
	            let host2Builder = Instantiator<Host2>(__safeDI_host2Builder)
	            return T3(t1Builder: nil, host2Builder: host2Builder)
	        }
	        func __safeDI_t1Builder_(t3: T3?) -> T1 {
	            let t2Builder = Instantiator<T2> {
	                __safeDI_t2Builder(t3: t3)
	            }
	            let t2: T2 = __safeDI_t2Builder(t3: t3)
	            return T1(t2Builder: t2Builder, t3: t3, anyT3Builder: anyT3Builder, t2: t2)
	        }
	        func __safeDI_host() -> Host {
	            let t3: T3 = __safeDI_t3()
	            let t1Builder = Instantiator<T1> {
	                __safeDI_t1Builder_(t3: t3)
	            }
	            let t2Builder = Instantiator<T2> {
	                __safeDI_t2Builder(t3: t3)
	            }
	            return Host(t1Builder: t1Builder, t3: t3, t2Builder: t2Builder)
	        }
	        let host: Host = __safeDI_host()
	        let t2Builder = Instantiator<T2> {
	            __safeDI_t2Builder(t3: nil)
	        }
	        self.init(host: host, anyT3Builder: anyT3Builder, t1Builder: t1Builder, t2Builder: t2Builder)
	    }
	}
	"""

	/// 2.4.5's text of the root.
	private static let hostBeforeRootHoldingLoopBetweenItsLabelTreeText = """
	extension Root {
	    public convenience init() {
	        func __safeDI_anyT3Builder() -> T3 {
	            let t1Builder = Instantiator<T1>(__safeDI_t1Builder_received)
	            func __safeDI_host2Builder() -> Host2 {
	                Host2()
	            }
	            let host2Builder = Instantiator<Host2>(__safeDI_host2Builder)
	            return T3(t1Builder: t1Builder, host2Builder: host2Builder)
	        }
	        let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	            AnyT3(__safeDI_anyT3Builder())
	        }
	        func __safeDI_t1Builder(anyT3Builder: ErasedInstantiator<(), AnyT3>) -> T1 {
	            func __safeDI_t2Builder() -> T2 {
	                func __safeDI_t4Builder() -> T4 {
	                    func __safeDI_anyT3Builder() -> T3 {
	                        let t1Builder = Instantiator<T1>(__safeDI_t1Builder_received)
	                        func __safeDI_host2Builder() -> Host2 {
	                            Host2()
	                        }
	                        let host2Builder = Instantiator<Host2>(__safeDI_host2Builder)
	                        return T3(t1Builder: t1Builder, host2Builder: host2Builder)
	                    }
	                    let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                        AnyT3(__safeDI_anyT3Builder())
	                    }
	                    func __safeDI_t1Builder_received() -> T1 {
	                        let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                            AnyT3(__safeDI_anyT3Builder())
	                        }
	                        return __safeDI_t1Builder(anyT3Builder: anyT3Builder)
	                    }
	                    let t1Builder = Instantiator<T1>(__safeDI_t1Builder_received)
	                    return T4(anyT3Builder: anyT3Builder, t1Builder: t1Builder)
	                }
	                let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
	                return T2(t4Builder: t4Builder)
	            }
	            let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
	            func __safeDI_t2() -> T2 {
	                func __safeDI_t4Builder() -> T4 {
	                    func __safeDI_anyT3Builder() -> T3 {
	                        let t1Builder = Instantiator<T1>(__safeDI_t1Builder_received)
	                        func __safeDI_host2Builder() -> Host2 {
	                            Host2()
	                        }
	                        let host2Builder = Instantiator<Host2>(__safeDI_host2Builder)
	                        return T3(t1Builder: t1Builder, host2Builder: host2Builder)
	                    }
	                    let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                        AnyT3(__safeDI_anyT3Builder())
	                    }
	                    func __safeDI_t1Builder_received() -> T1 {
	                        let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                            AnyT3(__safeDI_anyT3Builder())
	                        }
	                        return __safeDI_t1Builder(anyT3Builder: anyT3Builder)
	                    }
	                    let t1Builder = Instantiator<T1>(__safeDI_t1Builder_received)
	                    return T4(anyT3Builder: anyT3Builder, t1Builder: t1Builder)
	                }
	                let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
	                return T2(t4Builder: t4Builder)
	            }
	            let t2: T2 = __safeDI_t2()
	            return T1(t2Builder: t2Builder, t3: nil, anyT3Builder: anyT3Builder, t2: t2)
	        }
	        func __safeDI_t1Builder_received() -> T1 {
	            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                AnyT3(__safeDI_anyT3Builder())
	            }
	            return __safeDI_t1Builder(anyT3Builder: anyT3Builder)
	        }
	        let t1Builder = Instantiator<T1>(__safeDI_t1Builder_received)
	        func __safeDI_host() -> Host {
	            func __safeDI_t3() -> T3 {
	                func __safeDI_host2Builder() -> Host2 {
	                    Host2()
	                }
	                let host2Builder = Instantiator<Host2>(__safeDI_host2Builder)
	                return T3(t1Builder: nil, host2Builder: host2Builder)
	            }
	            let t3: T3 = __safeDI_t3()
	            func __safeDI_t1Builder(anyT3Builder: ErasedInstantiator<(), AnyT3>) -> T1 {
	                func __safeDI_t2Builder() -> T2 {
	                    func __safeDI_t4Builder() -> T4 {
	                        func __safeDI_anyT3Builder() -> T3 {
	                            let t1Builder = Instantiator<T1>(__safeDI_t1Builder_received)
	                            func __safeDI_host2Builder() -> Host2 {
	                                Host2()
	                            }
	                            let host2Builder = Instantiator<Host2>(__safeDI_host2Builder)
	                            return T3(t1Builder: t1Builder, host2Builder: host2Builder)
	                        }
	                        let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                            AnyT3(__safeDI_anyT3Builder())
	                        }
	                        func __safeDI_t1Builder_received() -> T1 {
	                            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                                AnyT3(__safeDI_anyT3Builder())
	                            }
	                            return __safeDI_t1Builder(anyT3Builder: anyT3Builder)
	                        }
	                        let t1Builder = Instantiator<T1>(__safeDI_t1Builder_received)
	                        return T4(anyT3Builder: anyT3Builder, t1Builder: t1Builder)
	                    }
	                    let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
	                    return T2(t4Builder: t4Builder)
	                }
	                let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
	                func __safeDI_t2() -> T2 {
	                    func __safeDI_t4Builder() -> T4 {
	                        func __safeDI_anyT3Builder() -> T3 {
	                            let t1Builder = Instantiator<T1>(__safeDI_t1Builder_received)
	                            func __safeDI_host2Builder() -> Host2 {
	                                Host2()
	                            }
	                            let host2Builder = Instantiator<Host2>(__safeDI_host2Builder)
	                            return T3(t1Builder: t1Builder, host2Builder: host2Builder)
	                        }
	                        let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                            AnyT3(__safeDI_anyT3Builder())
	                        }
	                        func __safeDI_t1Builder_received() -> T1 {
	                            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                                AnyT3(__safeDI_anyT3Builder())
	                            }
	                            return __safeDI_t1Builder(anyT3Builder: anyT3Builder)
	                        }
	                        let t1Builder = Instantiator<T1>(__safeDI_t1Builder_received)
	                        return T4(anyT3Builder: anyT3Builder, t1Builder: t1Builder)
	                    }
	                    let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
	                    return T2(t4Builder: t4Builder)
	                }
	                let t2: T2 = __safeDI_t2()
	                return T1(t2Builder: t2Builder, t3: t3, anyT3Builder: anyT3Builder, t2: t2)
	            }
	            let t1Builder = Instantiator<T1> {
	                __safeDI_t1Builder(anyT3Builder: anyT3Builder)
	            }
	            func __safeDI_t2Builder() -> T2 {
	                func __safeDI_t4Builder() -> T4 {
	                    func __safeDI_anyT3Builder() -> T3 {
	                        let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	                        func __safeDI_host2Builder() -> Host2 {
	                            Host2()
	                        }
	                        let host2Builder = Instantiator<Host2>(__safeDI_host2Builder)
	                        return T3(t1Builder: t1Builder, host2Builder: host2Builder)
	                    }
	                    let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                        AnyT3(__safeDI_anyT3Builder())
	                    }
	                    func __safeDI_t1Builder() -> T1 {
	                        let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                            AnyT3(__safeDI_anyT3Builder())
	                        }
	                        let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
	                        func __safeDI_t2() -> T2 {
	                            let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
	                            return T2(t4Builder: t4Builder)
	                        }
	                        let t2: T2 = __safeDI_t2()
	                        return T1(t2Builder: t2Builder, t3: t3, anyT3Builder: anyT3Builder, t2: t2)
	                    }
	                    let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	                    return T4(anyT3Builder: anyT3Builder, t1Builder: t1Builder)
	                }
	                let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
	                return T2(t4Builder: t4Builder)
	            }
	            let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
	            return Host(t1Builder: t1Builder, t3: t3, t2Builder: t2Builder)
	        }
	        let host: Host = __safeDI_host()
	        func __safeDI_t2Builder() -> T2 {
	            func __safeDI_t4Builder() -> T4 {
	                func __safeDI_anyT3Builder() -> T3 {
	                    let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	                    func __safeDI_host2Builder() -> Host2 {
	                        Host2()
	                    }
	                    let host2Builder = Instantiator<Host2>(__safeDI_host2Builder)
	                    return T3(t1Builder: t1Builder, host2Builder: host2Builder)
	                }
	                let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                    AnyT3(__safeDI_anyT3Builder())
	                }
	                func __safeDI_t1Builder() -> T1 {
	                    let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                        AnyT3(__safeDI_anyT3Builder())
	                    }
	                    let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
	                    func __safeDI_t2() -> T2 {
	                        let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
	                        return T2(t4Builder: t4Builder)
	                    }
	                    let t2: T2 = __safeDI_t2()
	                    return T1(t2Builder: t2Builder, t3: nil, anyT3Builder: anyT3Builder, t2: t2)
	                }
	                let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	                return T4(anyT3Builder: anyT3Builder, t1Builder: t1Builder)
	            }
	            let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
	            return T2(t4Builder: t4Builder)
	        }
	        let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
	        self.init(host: host, anyT3Builder: anyT3Builder, t1Builder: t1Builder, t2Builder: t2Builder)
	    }
	}
	"""

	private static let rootRemakingMateCapturingLabelBeneathSharedFunctionFixture = """
	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(t3: T3, t2Builder: Instantiator<T2>, t1Builder: Instantiator<T1>, host: Host, anyT3Builder: ErasedInstantiator<(), AnyT3>) { self.t3 = t3; self.t2Builder = t2Builder; self.t1Builder = t1Builder; self.host = host; self.anyT3Builder = anyT3Builder }
		@Instantiated let t3: T3
		@Instantiated let t2Builder: Instantiator<T2>
		@Instantiated let t1Builder: Instantiator<T1>
		@Instantiated let host: Host
		@Instantiated(fulfilledByType: "T3", erasedToConcreteExistential: true) let anyT3Builder: ErasedInstantiator<(), AnyT3>
	}
	@Instantiable
	public final class Host: Instantiable {
		public init(t1Builder: Instantiator<T1>, t3: T3, t2Builder: Instantiator<T2>, anyT3Builder: ErasedInstantiator<(), AnyT3>) { self.t1Builder = t1Builder; self.t3 = t3; self.t2Builder = t2Builder; self.anyT3Builder = anyT3Builder }
		@Instantiated let t1Builder: Instantiator<T1>
		@Instantiated let t3: T3
		@Instantiated let t2Builder: Instantiator<T2>
		@Instantiated(fulfilledByType: "T3", erasedToConcreteExistential: true) let anyT3Builder: ErasedInstantiator<(), AnyT3>
	}
	@Instantiable
	public final class T1: Instantiable {
		public init(t2Builder: Instantiator<T2>, t3: T3?, anyT3Builder: ErasedInstantiator<(), AnyT3>, t2: T2) { self.t2Builder = t2Builder; self.t3 = t3; self.anyT3Builder = anyT3Builder; self.t2 = t2 }
		@Instantiated let t2Builder: Instantiator<T2>
		@Received(onlyIfAvailable: true) let t3: T3?
		@Received let anyT3Builder: ErasedInstantiator<(), AnyT3>
		@Instantiated let t2: T2
	}
	@Instantiable
	public final class T2: Instantiable {
		public init(t4: T4?, t4Builder: Instantiator<T4>) { self.t4 = t4; self.t4Builder = t4Builder }
		@Received(onlyIfAvailable: true) let t4: T4?
		@Instantiated let t4Builder: Instantiator<T4>
	}
	@Instantiable
	public final class T3: Instantiable {
		public init(t1Builder: Instantiator<T1>?, t1: T1) { self.t1Builder = t1Builder; self.t1 = t1 }
		@Received(onlyIfAvailable: true) let t1Builder: Instantiator<T1>?
		@Instantiated let t1: T1
	}
	public final class AnyT3 {
		public init(_ value: T3) { self.value = value }
		public let value: T3
	}
	@Instantiable
	public final class T4: Instantiable {
		public init(anyT3Builder: ErasedInstantiator<(), AnyT3>, t1Builder: Instantiator<T1>) { self.anyT3Builder = anyT3Builder; self.t1Builder = t1Builder }
		@Received let anyT3Builder: ErasedInstantiator<(), AnyT3>
		@Instantiated let t1Builder: Instantiator<T1>
	}
	"""

	private static let rootDeclaringCapturingMateBeforeItsBuilderFixture = """
	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(anyT3Builder: ErasedInstantiator<(), AnyT3>, t1Builder: Instantiator<T1>, host: Host) { self.anyT3Builder = anyT3Builder; self.t1Builder = t1Builder; self.host = host }
		@Instantiated(fulfilledByType: "T3", erasedToConcreteExistential: true) let anyT3Builder: ErasedInstantiator<(), AnyT3>
		@Instantiated let t1Builder: Instantiator<T1>
		@Instantiated let host: Host
	}
	@Instantiable
	public final class Host: Instantiable {
		public init(t1Builder: Instantiator<T1>, t3: T3, anyT3Builder: ErasedInstantiator<(), AnyT3>) { self.t1Builder = t1Builder; self.t3 = t3; self.anyT3Builder = anyT3Builder }
		@Instantiated let t1Builder: Instantiator<T1>
		@Instantiated let t3: T3
		@Instantiated(fulfilledByType: "T3", erasedToConcreteExistential: true) let anyT3Builder: ErasedInstantiator<(), AnyT3>
	}
	@Instantiable
	public final class T1: Instantiable {
		public init(t3: T3?, anyT3Builder: ErasedInstantiator<(), AnyT3>, t1Builder: Instantiator<T1>, t2: T2) { self.t3 = t3; self.anyT3Builder = anyT3Builder; self.t1Builder = t1Builder; self.t2 = t2 }
		@Received(onlyIfAvailable: true) let t3: T3?
		@Received let anyT3Builder: ErasedInstantiator<(), AnyT3>
		@Instantiated let t1Builder: Instantiator<T1>
		@Instantiated let t2: T2
	}
	@Instantiable
	public final class T2: Instantiable {
		public init(t4Builder: Instantiator<T4>) { self.t4Builder = t4Builder }
		@Instantiated let t4Builder: Instantiator<T4>
	}
	@Instantiable
	public final class T3: Instantiable {
		public init(t1: T1, t1Builder: Instantiator<T1>?) { self.t1 = t1; self.t1Builder = t1Builder }
		@Instantiated let t1: T1
		@Received(onlyIfAvailable: true) let t1Builder: Instantiator<T1>?
	}
	public final class AnyT3 {
		public init(_ value: T3) { self.value = value }
		public let value: T3
	}
	@Instantiable
	public final class T4: Instantiable {
		public init(t1Builder: Instantiator<T1>) { self.t1Builder = t1Builder }
		@Instantiated let t1Builder: Instantiator<T1>
	}
	"""

	private static let rootDeclaringCapturingMateBeforeItsBuilderText = """
	extension Root {
	    public convenience init() {
	        func __safeDI_anyT3Builder() -> T3 {
	            let t1Builder = Instantiator<T1> {
	                __safeDI_t1Builder_received(t3: nil)
	            }
	            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                AnyT3(__safeDI_anyT3Builder())
	            }
	            let t1: T1 = __safeDI_t1(t3: nil, anyT3Builder: anyT3Builder)
	            return T3(t1: t1, t1Builder: t1Builder)
	        }
	        func __safeDI_anyT3Builder_received() -> T3 {
	            __safeDI_anyT3Builder()
	        }
	        func __safeDI_t1Builder(t3: T3?, anyT3Builder: ErasedInstantiator<(), AnyT3>) -> T1 {
	            func __safeDI_t1Builder_received(t3: T3?) -> T1 {
	                let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                    AnyT3(__safeDI_anyT3Builder_received())
	                }
	                return __safeDI_t1Builder(t3: t3, anyT3Builder: anyT3Builder)
	            }
	            let t1Builder = Instantiator<T1> {
	                __safeDI_t1Builder_received(t3: t3)
	            }
	            let t2: T2 = __safeDI_t2(t3: t3, anyT3Builder: anyT3Builder)
	            return T1(t3: t3, anyT3Builder: anyT3Builder, t1Builder: t1Builder, t2: t2)
	        }
	        func __safeDI_t1(t3: T3?, anyT3Builder: ErasedInstantiator<(), AnyT3>) -> T1 {
	            let t1Builder = Instantiator<T1> {
	                __safeDI_t1(t3: t3, anyT3Builder: anyT3Builder)
	            }
	            let t2: T2 = __safeDI_t2(t3: t3, anyT3Builder: anyT3Builder)
	            return T1(t3: t3, anyT3Builder: anyT3Builder, t1Builder: t1Builder, t2: t2)
	        }
	        func __safeDI_t2(t3: T3?, anyT3Builder: ErasedInstantiator<(), AnyT3>) -> T2 {
	            let t4Builder = Instantiator<T4> {
	                __safeDI_t4Builder(t3: t3, anyT3Builder: anyT3Builder)
	            }
	            return T2(t4Builder: t4Builder)
	        }
	        func __safeDI_t4Builder(t3: T3?, anyT3Builder: ErasedInstantiator<(), AnyT3>) -> T4 {
	            let t1Builder = Instantiator<T1> {
	                __safeDI_t1(t3: t3, anyT3Builder: anyT3Builder)
	            }
	            return T4(t1Builder: t1Builder)
	        }
	        let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	            AnyT3(__safeDI_anyT3Builder_received())
	        }
	        func __safeDI_t1Builder_received(t3: T3?) -> T1 {
	            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                AnyT3(__safeDI_anyT3Builder_received())
	            }
	            return __safeDI_t1Builder(t3: t3, anyT3Builder: anyT3Builder)
	        }
	        let t1Builder = Instantiator<T1> {
	            __safeDI_t1Builder_received(t3: nil)
	        }
	        func __safeDI_anyT3Builder_() -> T3 {
	            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                AnyT3(__safeDI_anyT3Builder_())
	            }
	            let t1: T1 = __safeDI_t1(t3: nil, anyT3Builder: anyT3Builder)
	            return T3(t1: t1, t1Builder: nil)
	        }
	        func __safeDI_t3(anyT3Builder: ErasedInstantiator<(), AnyT3>) -> T3 {
	            let t1: T1 = __safeDI_t1(t3: nil, anyT3Builder: anyT3Builder)
	            return T3(t1: t1, t1Builder: nil)
	        }
	        func __safeDI_host() -> Host {
	            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                AnyT3(__safeDI_anyT3Builder_())
	            }
	            let t3: T3 = __safeDI_t3(anyT3Builder: anyT3Builder)
	            let t1Builder = Instantiator<T1> {
	                __safeDI_t1(t3: t3, anyT3Builder: anyT3Builder)
	            }
	            return Host(t1Builder: t1Builder, t3: t3, anyT3Builder: anyT3Builder)
	        }
	        let host: Host = __safeDI_host()
	        self.init(anyT3Builder: anyT3Builder, t1Builder: t1Builder, host: host)
	    }
	}
	"""

	/// 2.4.5's text of the root.
	private static let rootDeclaringCapturingMateBeforeItsBuilderTreeText = """
	extension Root {
	    public convenience init() {
	        func __safeDI_anyT3Builder() -> T3 {
	            let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                AnyT3(__safeDI_anyT3Builder())
	            }
	            func __safeDI_t1() -> T1 {
	                func __safeDI_t1Builder() -> T1 {
	                    let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	                    func __safeDI_t2() -> T2 {
	                        func __safeDI_t4Builder() -> T4 {
	                            let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	                            return T4(t1Builder: t1Builder)
	                        }
	                        let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
	                        return T2(t4Builder: t4Builder)
	                    }
	                    let t2: T2 = __safeDI_t2()
	                    return T1(t3: nil, anyT3Builder: anyT3Builder, t1Builder: t1Builder, t2: t2)
	                }
	                let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	                func __safeDI_t2() -> T2 {
	                    func __safeDI_t4Builder() -> T4 {
	                        func __safeDI_t1Builder() -> T1 {
	                            let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	                            let t2: T2 = __safeDI_t2()
	                            return T1(t3: nil, anyT3Builder: anyT3Builder, t1Builder: t1Builder, t2: t2)
	                        }
	                        let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	                        return T4(t1Builder: t1Builder)
	                    }
	                    let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
	                    return T2(t4Builder: t4Builder)
	                }
	                let t2: T2 = __safeDI_t2()
	                return T1(t3: nil, anyT3Builder: anyT3Builder, t1Builder: t1Builder, t2: t2)
	            }
	            let t1: T1 = __safeDI_t1()
	            return T3(t1: t1, t1Builder: t1Builder)
	        }
	        let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	            AnyT3(__safeDI_anyT3Builder())
	        }
	        func __safeDI_t1Builder() -> T1 {
	            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                AnyT3(__safeDI_anyT3Builder())
	            }
	            let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	            func __safeDI_t2() -> T2 {
	                func __safeDI_t4Builder() -> T4 {
	                    let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	                    return T4(t1Builder: t1Builder)
	                }
	                let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
	                return T2(t4Builder: t4Builder)
	            }
	            let t2: T2 = __safeDI_t2()
	            return T1(t3: nil, anyT3Builder: anyT3Builder, t1Builder: t1Builder, t2: t2)
	        }
	        let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	        func __safeDI_host() -> Host {
	            func __safeDI_anyT3Builder() -> T3 {
	                let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                    AnyT3(__safeDI_anyT3Builder())
	                }
	                func __safeDI_t1() -> T1 {
	                    func __safeDI_t1Builder() -> T1 {
	                        let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	                        func __safeDI_t2() -> T2 {
	                            func __safeDI_t4Builder() -> T4 {
	                                let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	                                return T4(t1Builder: t1Builder)
	                            }
	                            let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
	                            return T2(t4Builder: t4Builder)
	                        }
	                        let t2: T2 = __safeDI_t2()
	                        return T1(t3: nil, anyT3Builder: anyT3Builder, t1Builder: t1Builder, t2: t2)
	                    }
	                    let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	                    func __safeDI_t2() -> T2 {
	                        func __safeDI_t4Builder() -> T4 {
	                            func __safeDI_t1Builder() -> T1 {
	                                let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	                                let t2: T2 = __safeDI_t2()
	                                return T1(t3: nil, anyT3Builder: anyT3Builder, t1Builder: t1Builder, t2: t2)
	                            }
	                            let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	                            return T4(t1Builder: t1Builder)
	                        }
	                        let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
	                        return T2(t4Builder: t4Builder)
	                    }
	                    let t2: T2 = __safeDI_t2()
	                    return T1(t3: nil, anyT3Builder: anyT3Builder, t1Builder: t1Builder, t2: t2)
	                }
	                let t1: T1 = __safeDI_t1()
	                return T3(t1: t1, t1Builder: nil)
	            }
	            let anyT3Builder = ErasedInstantiator<(), AnyT3> {
	                AnyT3(__safeDI_anyT3Builder())
	            }
	            func __safeDI_t3() -> T3 {
	                func __safeDI_t1() -> T1 {
	                    func __safeDI_t1Builder() -> T1 {
	                        let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	                        func __safeDI_t2() -> T2 {
	                            func __safeDI_t4Builder() -> T4 {
	                                let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	                                return T4(t1Builder: t1Builder)
	                            }
	                            let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
	                            return T2(t4Builder: t4Builder)
	                        }
	                        let t2: T2 = __safeDI_t2()
	                        return T1(t3: nil, anyT3Builder: anyT3Builder, t1Builder: t1Builder, t2: t2)
	                    }
	                    let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	                    func __safeDI_t2() -> T2 {
	                        func __safeDI_t4Builder() -> T4 {
	                            func __safeDI_t1Builder() -> T1 {
	                                let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	                                let t2: T2 = __safeDI_t2()
	                                return T1(t3: nil, anyT3Builder: anyT3Builder, t1Builder: t1Builder, t2: t2)
	                            }
	                            let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	                            return T4(t1Builder: t1Builder)
	                        }
	                        let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
	                        return T2(t4Builder: t4Builder)
	                    }
	                    let t2: T2 = __safeDI_t2()
	                    return T1(t3: nil, anyT3Builder: anyT3Builder, t1Builder: t1Builder, t2: t2)
	                }
	                let t1: T1 = __safeDI_t1()
	                return T3(t1: t1, t1Builder: nil)
	            }
	            let t3: T3 = __safeDI_t3()
	            func __safeDI_t1Builder() -> T1 {
	                let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	                func __safeDI_t2() -> T2 {
	                    func __safeDI_t4Builder() -> T4 {
	                        let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	                        return T4(t1Builder: t1Builder)
	                    }
	                    let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
	                    return T2(t4Builder: t4Builder)
	                }
	                let t2: T2 = __safeDI_t2()
	                return T1(t3: t3, anyT3Builder: anyT3Builder, t1Builder: t1Builder, t2: t2)
	            }
	            let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	            return Host(t1Builder: t1Builder, t3: t3, anyT3Builder: anyT3Builder)
	        }
	        let host: Host = __safeDI_host()
	        self.init(anyT3Builder: anyT3Builder, t1Builder: t1Builder, host: host)
	    }
	}
	"""

	private static let hostAndRootDeclaringReceivedFunctionsOfOneNameBesideRootFixture = """
	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(t2Maker: Instantiator<T2>, t1Builder: Instantiator<T1>, host: Host, anyT3Builder: ErasedInstantiator<(), AnyT3>) { self.t2Maker = t2Maker; self.t1Builder = t1Builder; self.host = host; self.anyT3Builder = anyT3Builder }
		@Instantiated let t2Maker: Instantiator<T2>
		@Instantiated let t1Builder: Instantiator<T1>
		@Instantiated let host: Host
		@Instantiated(fulfilledByType: "T3", erasedToConcreteExistential: true) let anyT3Builder: ErasedInstantiator<(), AnyT3>
	}
	@Instantiable
	public final class Host: Instantiable {
		public init(t3Builder: Instantiator<T3>, t1Builder: Instantiator<T1>, t3: T3, t2Maker: Instantiator<T2>) { self.t3Builder = t3Builder; self.t1Builder = t1Builder; self.t3 = t3; self.t2Maker = t2Maker }
		@Instantiated let t3Builder: Instantiator<T3>
		@Instantiated let t1Builder: Instantiator<T1>
		@Instantiated let t3: T3
		@Instantiated let t2Maker: Instantiator<T2>
	}
	@Instantiable
	public final class T1: Instantiable {
		public init(t3Builder: Instantiator<T3>?, anyT3Builder: ErasedInstantiator<(), AnyT3>, t2: T2) { self.t3Builder = t3Builder; self.anyT3Builder = anyT3Builder; self.t2 = t2 }
		@Received(onlyIfAvailable: true) let t3Builder: Instantiator<T3>?
		@Received let anyT3Builder: ErasedInstantiator<(), AnyT3>
		@Instantiated let t2: T2
	}
	@Instantiable
	public final class T2: Instantiable {
		public init(t4: T4?, t4Builder: Instantiator<T4>) { self.t4 = t4; self.t4Builder = t4Builder }
		@Received(onlyIfAvailable: true) let t4: T4?
		@Instantiated let t4Builder: Instantiator<T4>
	}
	@Instantiable
	public final class T3: Instantiable {
		public init(t1Builder: Instantiator<T1>?, t1: T1) { self.t1Builder = t1Builder; self.t1 = t1 }
		@Received(onlyIfAvailable: true) let t1Builder: Instantiator<T1>?
		@Instantiated let t1: T1
	}
	public final class AnyT3 {
		public init(_ value: T3) { self.value = value }
		public let value: T3
	}
	@Instantiable
	public final class T4: Instantiable {
		public init(anyT3Builder: ErasedInstantiator<(), AnyT3>, t1Builder: Instantiator<T1>) { self.anyT3Builder = anyT3Builder; self.t1Builder = t1Builder }
		@Received let anyT3Builder: ErasedInstantiator<(), AnyT3>
		@Instantiated let t1Builder: Instantiator<T1>
	}
	"""

	private static let sharedFunctionMakingMateAgainWithoutDeclarationItsCallsReadFixture = """
	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(t2Builder: Instantiator<T2>, t1Builder: Instantiator<T1>, t3: T3, host: Host, anyT3Builder: ErasedInstantiator<(), AnyT3>) { self.t2Builder = t2Builder; self.t1Builder = t1Builder; self.t3 = t3; self.host = host; self.anyT3Builder = anyT3Builder }
		@Instantiated let t2Builder: Instantiator<T2>
		@Instantiated let t1Builder: Instantiator<T1>
		@Instantiated let t3: T3
		@Instantiated let host: Host
		@Instantiated(fulfilledByType: "T3", erasedToConcreteExistential: true) let anyT3Builder: ErasedInstantiator<(), AnyT3>
	}
	@Instantiable
	public final class Host: Instantiable {
		public init(t1Builder: Instantiator<T1>, t3: T3, t2Builder: Instantiator<T2>, anyT3Builder: ErasedInstantiator<(), AnyT3>) { self.t1Builder = t1Builder; self.t3 = t3; self.t2Builder = t2Builder; self.anyT3Builder = anyT3Builder }
		@Instantiated let t1Builder: Instantiator<T1>
		@Instantiated let t3: T3
		@Instantiated let t2Builder: Instantiator<T2>
		@Instantiated(fulfilledByType: "T3", erasedToConcreteExistential: true) let anyT3Builder: ErasedInstantiator<(), AnyT3>
	}
	@Instantiable
	public final class T1: Instantiable {
		public init(t2: T2, t3: T3?, anyT3Builder: ErasedInstantiator<(), AnyT3>, t1Builder: Instantiator<T1>, t2Builder: Instantiator<T2>) { self.t2 = t2; self.t3 = t3; self.anyT3Builder = anyT3Builder; self.t1Builder = t1Builder; self.t2Builder = t2Builder }
		@Instantiated let t2: T2
		@Received(onlyIfAvailable: true) let t3: T3?
		@Received let anyT3Builder: ErasedInstantiator<(), AnyT3>
		@Instantiated let t1Builder: Instantiator<T1>
		@Instantiated let t2Builder: Instantiator<T2>
	}
	@Instantiable
	public final class T2: Instantiable {
		public init(anyT3Builder: ErasedInstantiator<(), AnyT3>, t1Builder: Instantiator<T1>, t4Builder: Instantiator<T4>, t2Builder: Instantiator<T2>?) { self.anyT3Builder = anyT3Builder; self.t1Builder = t1Builder; self.t4Builder = t4Builder; self.t2Builder = t2Builder }
		@Instantiated(fulfilledByType: "T3", erasedToConcreteExistential: true) let anyT3Builder: ErasedInstantiator<(), AnyT3>
		@Instantiated let t1Builder: Instantiator<T1>
		@Instantiated let t4Builder: Instantiator<T4>
		@Received(onlyIfAvailable: true) let t2Builder: Instantiator<T2>?
	}
	@Instantiable
	public final class T3: Instantiable {
		public init(t1Builder: Instantiator<T1>?, t1: T1) { self.t1Builder = t1Builder; self.t1 = t1 }
		@Received(onlyIfAvailable: true) let t1Builder: Instantiator<T1>?
		@Instantiated let t1: T1
	}
	public final class AnyT3 {
		public init(_ value: T3) { self.value = value }
		public let value: T3
	}
	@Instantiable
	public final class T4: Instantiable {
		public init(anyT3Builder: ErasedInstantiator<(), AnyT3>, t1Builder: Instantiator<T1>) { self.anyT3Builder = anyT3Builder; self.t1Builder = t1Builder }
		@Received let anyT3Builder: ErasedInstantiator<(), AnyT3>
		@Instantiated let t1Builder: Instantiator<T1>
	}
	"""
}
