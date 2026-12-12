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

/// A loop of builders whose members a cycle closes on, laid out from node records: one function per member, which makes
/// its mates again where the tree did. What the code builds is checked by the value harness against 2.4.5; this suite
/// counts the functions written.
struct SafeDIToolNodeRecordsLoopMatesTests: ~Copyable {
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

	@Test(arguments: 2...6)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesFiveFunctionsForEachLoopMember_whenLoopMembersTakeTheirMatesAsCycleParameters(memberCount: Int) async throws {
		// Each member's function, its step's, the root's `_received` function of it, and the step's two: linear in the
		// members, where the tree nested the rest of the loop inside each member's function, once for each member. Of two
		// members, each step's `_received` functions read nothing of the step, which takes no parameter, so they are the
		// root's.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [],
			swiftFileContentByFilePath: ["R.swift": Self.loopOfMembersWithMates(memberCount: memberCount)],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		let file = try #require(output.generatedFiles?["R+SafeDI.swift"])
		let extensionText = try #require(file.range(of: "extension ").map { String(file[$0.lowerBound...]) })
		#expect(ConstructionText(extensionText.trimmingCharacters(in: .newlines))?.functionCount == (memberCount == 2 ? 3 : 5) * memberCount)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesLoopMateMadeAgainToCycleBeneath_whenMemberFunctionMakesMateAgainAboveCycle() async throws {
		// `anyT2Builder`'s function makes its mate `t0Builder` again, and the `T2`, `T3`, `T1` cycle beneath it, laid out
		// from the per-type plan since the root builds the tangle cycle two ways, reads that `t0Builder`: each function of
		// the cycle takes it as a parameter, where the root's own `t0Builder` would hand the cycle another builder.
		let fixtureFiles = ["Root.swift": Self.mateMadeAgainAboveCycleFixture]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let generatedFiles = try #require(output.generatedFiles)
		#expect(generatedFiles["Root+SafeDI.swift"] == generatedFileHeader + Self.mateMadeAgainAboveCycleText)
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles.merging(["Root+SafeDI.swift": generatedFileHeader + Self.mateMadeAgainAboveCycleTreeText]) { $1 }),
			probes: [
				DifferentialValueProbe("Root()"),
				DifferentialValueProbe(
					name: "builders handed through the cycle",
					expression: "{ let root = Root(); let t2 = root.anyT2Builder.instantiate().value; let t1 = t2.t3.t1Builder.instantiate(); return [t2.t0Builder === t2.t3.t0Builder, t2.t0Builder === root.t0Builder, t1.t2Builder.instantiate().t0Builder === t2.t0Builder, t1.t1Builder.instantiate().t0Builder === t2.t0Builder] }()",
				),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		for difference in comparison.differences {
			Issue.record("The records' code builds other values than 2.4.5's for \(difference)\n\(comparison.report)")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_passesBuilderItsFunctionMakesAgainToCycleBeneath_whenRootBuilderFunctionMakesItselfAgainAboveCycle() async throws {
		// The root's `t0Builder` function makes `t0Builder` again at its top, since the `T1` beneath receives it. The `T1`
		// and `T0` cycle beneath, laid out from the per-type plan since two bodies close it on different places, reads that
		// `t0Builder`: each function of the cycle takes it as a parameter, where a capture would read a binding the root's
		// body does not hold.
		let fixtureFiles = ["Root.swift": Self.builderMadeAgainAboveCycleFixture]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let generatedFiles = try #require(output.generatedFiles)
		#expect(generatedFiles["Root+SafeDI.swift"] == generatedFileHeader + Self.builderMadeAgainAboveCycleText)
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles.merging(["Root+SafeDI.swift": generatedFileHeader + Self.builderMadeAgainAboveCycleTreeText]) { $1 }),
			probes: [
				DifferentialValueProbe("Root()"),
				DifferentialValueProbe(
					name: "builder handed through the cycle",
					expression: "{ let t0 = Root().t0Builder.instantiate(); let inner = t0.t1.otherT0Builder.instantiate(); return [t0.t1.t0Builder === t0.t1Builder.instantiate().t0Builder, inner.t1.t0Builder === t0.t1.t0Builder, inner.t1Builder.instantiate().t0Builder === t0.t1.t0Builder] }()",
				),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		for difference in comparison.differences {
			Issue.record("The records' code builds other values than 2.4.5's for \(difference)\n\(comparison.report)")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsBuilderSeamCallBindsAgainInsideItsFunction_whenTypeBuiltTwoWaysCallsSeamPassingItsOwnBuilder() async throws {
		// `T4` is built two ways, lazily by the root and through `t4Builder` by `T6` beneath it, so the world is laid out
		// from the per-type plan, which writes `T6`'s function at the root's body. `T4` builds the seam `T2` through
		// `t2Builder`, and `T2`'s tree builds `Ext`, which takes `t2Builder`: the call of the seam passes its own builder,
		// which its function binds again at its top. The call reads that binding, never a `t2Builder` outside its
		// function, so `T6`'s function takes no `t2Builder`, and the root generates.
		let fixtureFiles = ["Root.swift": Self.seamCallPassingItsOwnBuilderFixture]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let generatedFiles = try #require(output.generatedFiles)
		#expect(generatedFiles["Root+SafeDI.swift"] == generatedFileHeader + Self.seamCallPassingItsOwnBuilderText)
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles.merging(["Root+SafeDI.swift": generatedFileHeader + Self.seamCallPassingItsOwnBuilderTreeText]) { $1 }),
			probes: [
				DifferentialValueProbe("Root()"),
				DifferentialValueProbe(
					name: "builder the seam is handed",
					expression: "{ let t4 = Root().lazyT4.instance; let again = t4.t6Builder.instantiate().t4Builder.instantiate(); return [t4.t2Builder.instantiate() !== t4.t2Builder.instantiate(), again !== t4, again.t2Builder.instantiate() !== t4.t2Builder.instantiate()] }()",
				),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		for difference in comparison.differences {
			Issue.record("The records' code builds other values than 2.4.5's for \(difference)\n\(comparison.report)")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesMateAgainThroughRootsReceivedFunction_whenMateFunctionTakesItsOwnBuilder() async throws {
		// `hubBuilder`, `panelBuilder` and `openerBuilder` are a loop of builders the root wraps through `_received`
		// functions. `panelBuilder`'s function takes its own builder, which `Reader`, beneath the `Hub`, `Panel` cycle,
		// receives through an alias, so the `_received` function `anyPanelBuilder`'s function wraps `hubBuilder` through
		// makes `panelBuilder` again through the root's `_received` function, as the tree calls the root's function, which
		// makes the root's builders again at its top; its own function would be handed no builder of itself.
		let fixtureFiles = ["Root.swift": Self.mateTakingItsOwnBuilderFixture]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let generatedFiles = try #require(output.generatedFiles)
		#expect(generatedFiles["Root+SafeDI.swift"] == generatedFileHeader + Self.mateTakingItsOwnBuilderText)
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles.merging(["Root+SafeDI.swift": generatedFileHeader + Self.mateTakingItsOwnBuilderTreeText]) { $1 }),
			probes: [
				DifferentialValueProbe("Root()"),
				DifferentialValueProbe(
					name: "readers made through each path read an opener builder",
					expression: "{ let root = Root(); let hub = root.hubBuilder.instantiate(); let panelHub = root.panelBuilder.instantiate().hubBuilder.instantiate(); let anyPanelHub = hub.anyPanelBuilder.instantiate().value.hubBuilder.instantiate(); return [hub, panelHub, anyPanelHub].map { $0.readerBuilder.instantiate().openerBuilder != nil } + [anyPanelHub.readerBuilder.instantiate().panelBuilderAlias.instantiate().hubBuilder.instantiate().readerBuilder.instantiate().openerBuilder?.instantiate().hubBuilderAlias.instantiate().readerBuilder.instantiate().openerBuilder != nil] }()",
				),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		for difference in comparison.differences {
			Issue.record("The records' code builds other values than 2.4.6's for \(difference)\n\(comparison.report)")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesMateAgainThroughRootsReceivedFunction_whenCycleMemberBuiltTwoWaysClosesLoopInBodyWrappingNoMate() async throws {
		// `Page` is built two ways, plainly and through `pageBuilder`, so the world is laid out from the per-type plan, whose
		// `Page` and `Menu` functions each take the other's builder. `Panel`'s body closes the loop on `Menu` through a
		// `_received` function that makes `pageBuilder` again first, though `Panel`'s body wraps no `pageBuilder` of its own:
		// the rebinding calls the root's `_received` function of `pageBuilder`, which makes `menuBuilder` again before it
		// calls `Page`'s function. `Page`'s own function, called with nothing, would read a `menuBuilder` the body has not
		// made yet, and the root was refused.
		let fixtureFiles = ["Root.swift": Self.mateOutsideBodysLoopsFixture]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let generatedFiles = try #require(output.generatedFiles)
		#expect(generatedFiles["Root+SafeDI.swift"] == generatedFileHeader + Self.mateOutsideBodysLoopsText)
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles.merging(["Root+SafeDI.swift": generatedFileHeader + Self.mateOutsideBodysLoopsTreeText]) { $1 }),
			probes: [
				DifferentialValueProbe("Root()"),
				DifferentialValueProbe(
					name: "builders made again around the loop",
					expression: "{ let root = Root(); let menu = root.menuBuilder.instantiate(); let page = menu.pageBuilderAlias.instantiate(); let again = menu.panelBuilder.instantiate().menuBuilder.instantiate(); return [page !== root.page, page.menuBuilderAlias.instantiate() !== menu, again !== menu, again.pageBuilderAlias.instantiate() !== page, root.pageBuilder.instantiate() !== page] }()",
				),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		for difference in comparison.differences {
			Issue.record("The records' code builds other values than 2.4.5's for \(difference)\n\(comparison.report)")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachRowItsOwnBadge_whenScreenFunctionDeclaredWithRootsFunctionsCallsRowsReceivedFunction() async throws {
		// `Row` builds its own `badge` and wraps `panelBuilder` through a `_received` function, which its `screenBuilder`'s
		// `Screen` receives. The function of `Row`'s `Screen` takes `badge` and is declared beside the root's functions, out
		// of sight of `Row`'s body, where its call of `__safeDI_panelBuilder_received` found the root's function of that
		// name, whose `Panel` reads the root's `badge`. `Row`'s `_received` function is declared beside the root's functions
		// too, taking `badge` from its callers, so each `Row`'s screen's panel reads that `Row`'s badge, as 2.4.5's does.
		let fixtureFiles = ["Root.swift": Self.rowsReceivedFunctionOutOfSightFixture]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let generatedFiles = try #require(output.generatedFiles)
		#expect(generatedFiles["Root+SafeDI.swift"] == generatedFileHeader + Self.rowsReceivedFunctionOutOfSightText)
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles.merging(["Root+SafeDI.swift": generatedFileHeader + Self.rowsReceivedFunctionOutOfSightTreeText]) { $1 }),
			probes: [
				DifferentialValueProbe("Root()"),
				DifferentialValueProbe(
					name: "each row's screen's panel reads the row's badge",
					expression: "{ let root = Root(); let row = root.panelBuilder.instantiate().rowBuilder.instantiate(); return [row.screenBuilder.instantiate().panelBuilder.instantiate().badge === row.badge, row.panelBuilder.instantiate().badge === row.badge, root.screenBuilder.instantiate().panelBuilder.instantiate().badge === root.badge] }()",
				),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		for difference in comparison.differences {
			Issue.record("The records' code builds other values than 2.4.6's for \(difference)\n\(comparison.report)")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsScreenTheOtherPanelItsCallerHanded_whenScreenBuildsBadgeThatOtherPanelsFunctionTakes() async throws {
		// `Panel` is built as `panelBuilder` and as `otherPanelBuilder`, which only `Root` builds. `Screen` receives
		// `otherPanelBuilder`, builds its own `badge`, and wraps its `panelBuilder` through a `_received` function. That function
		// made `otherPanelBuilder` again, whose function takes `badge`, so a screen's other panel read the screen's badge. It now
		// hands on the `otherPanelBuilder` the screen's own function was handed, whose panel reads the root's badge, as 2.4.5's
		// `Screen` captures it.
		let fixtureFiles = ["Root.swift": Self.otherPanelHandedToScreenFixture]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let generatedFiles = try #require(output.generatedFiles)
		#expect(generatedFiles["Root+SafeDI.swift"] == generatedFileHeader + Self.otherPanelHandedToScreenText)
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles.merging(["Root+SafeDI.swift": generatedFileHeader + Self.otherPanelHandedToScreenTreeText]) { $1 }),
			// Not the whole walk from `Root()`: the line hands each panel's function the `childBuilder` it was handed, where
			// 2.4.5 makes a builder again in each panel, the same values from a builder that holds nothing.
			probes: [
				DifferentialValueProbe(
					name: "each screen's other panel reads the root's badge",
					expression: "{ let root = Root(); let first = root.panelBuilder.instantiate().screenBuilder.instantiate(); let second = first.panelBuilder.instantiate().screenBuilder.instantiate(); return [first.otherPanelBuilder.instantiate().badge === root.badge, second.otherPanelBuilder.instantiate().badge === root.badge, second.otherPanelBuilder.instantiate().badge === first.badge] }()",
				),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		for difference in comparison.differences {
			Issue.record("The records' code builds other values than 2.4.6's for \(difference)\n\(comparison.report)")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsEachRowsChildItsOwnBadge_whenScreenFunctionEveryPanelCallsTakesRowsChildBuilder() async throws {
		// `Row` builds its own `badge`, `childBuilder` and `panelBuilder`; `Panel` receives `childBuilder` and builds
		// `screenBuilder`, whose `Screen` builds a `panelBuilder` that closes the cycle. The one `Screen` function every `Panel`
		// calls takes the `childBuilder` its caller hands it, and its `_received` function called the root's `Panel` function,
		// which captured the root's `childBuilder`, so a `Child` reached from a `Row` read the root's `badge`. That `Panel`
		// function now takes `childBuilder` from its callers too, as a mock's does, so the `Child` reads the `Row`'s, as 2.4.5's.
		let fixtureFiles = ["Root.swift": Self.rowsChildBuilderHandedToScreenFixture]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let generatedFiles = try #require(output.generatedFiles)
		#expect(generatedFiles["Root+SafeDI.swift"] == generatedFileHeader + Self.rowsChildBuilderHandedToScreenText)
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles.merging(["Root+SafeDI.swift": generatedFileHeader + Self.rowsChildBuilderHandedToScreenTreeText]) { $1 }),
			probes: [
				DifferentialValueProbe(
					name: "a row's screen's panel's child reads the row's badge",
					expression: "{ let root = Root(); let row = root.rowBuilder.instantiate(); let child = row.panelBuilder.instantiate().screenBuilder.instantiate().panelBuilder.instantiate().childBuilder.instantiate(); return [child.badge === row.badge, child.badge === root.badge] }()",
				),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		for difference in comparison.differences {
			Issue.record("The records' code builds other values than 2.4.6's for \(difference)\n\(comparison.report)")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_refusesRoot_whenScreenMakesChildAgainWhoseFunctionCapturesBadgeARowDeclares() async {
		// `Screen` builds its own `badge` and makes `childBuilder` again in its `_received` function, through the root's `Child`
		// function, which captures the root's `badge`. The tree hands a `Screen` beneath a `Row` that `Row`'s `childBuilder`,
		// whose `Child` reads the `Row`'s `badge`, so the root is refused rather than build the root's.
		await assertThrowsError(
			diagnostics: { fixtures in
				"\(fixtures["Root.swift"]):1:1: error: SafeDI cannot yet generate code for `Root`: production root tree (kind cycleMemberBuiltTwoWays). Please file an issue with this graph."
			},
		) {
			try await NodeRecordsObservation.$laysOutRoots.withValue(true) {
				try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { _ in }) {
					try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: ["Root.swift": Self.childMadeAgainBeneathRowsBadgeFixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
				}
			}
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_refusesRoot_whenScreenMakesOtherPanelAgainHandingBadgeARowDeclaresBetween() async {
		// `otherPanelBuilder` is built by the root and by `Child`, so its `Panel` function is no root-only place, and `Screen`
		// makes it again handing the `badge` its own function was handed. A `Screen` beneath a `Row` is handed the `Row`'s
		// `badge`, where the tree's other panel reads the root's, so the root is refused.
		await assertThrowsError(
			diagnostics: { fixtures in
				"\(fixtures["Root.swift"]):1:1: error: SafeDI cannot yet generate code for `Root`: production root tree (kind cycleMemberBuiltTwoWays). Please file an issue with this graph."
			},
		) {
			try await NodeRecordsObservation.$laysOutRoots.withValue(true) {
				try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { _ in }) {
					try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: ["Root.swift": Self.otherPanelMadeAgainBeneathRowsBadgeFixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
				}
			}
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsRowsChildItsOwnBadge_whenRowDeclaresChildBuilderAboveScreenClosingOnRootsPanel() async throws {
		// `Row` declares its own `childBuilder` above a `Screen` whose `_received` function closes on the root's `Panel`
		// function, which reads `childBuilder` from above. Through the root's `_received` functions the `Panel` beneath a `Row`
		// would read the root's `childBuilder` on one chain and the `Row`'s on another, so that walk refuses, and the walk
		// without them lays the root out: a `Child` beneath a `Row` reads the `Row`'s `badge`, as 2.4.5's does.
		let fixtureFiles = ["Root.swift": Self.childBuilderBeneathRowsBadgeFixture]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let generatedFiles = try #require(output.generatedFiles)
		#expect(generatedFiles["Root+SafeDI.swift"] == generatedFileHeader + Self.childBuilderBeneathRowsBadgeText)
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles.merging(["Root+SafeDI.swift": generatedFileHeader + Self.childBuilderBeneathRowsBadgeTreeText]) { $1 }),
			probes: [
				DifferentialValueProbe(
					name: "a row's screen's panel's child reads the row's badge",
					expression: "{ let root = Root(); let row = root.rowBuilder.instantiate(); let child = row.screenBuilder.instantiate().panelBuilder.instantiate().childBuilder.instantiate(); return [child.badge === row.badge, child.badge === root.badge] }()",
				),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		for difference in comparison.differences {
			Issue.record("The records' code builds other values than 2.4.6's for \(difference)\n\(comparison.report)")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutFunctionDeclaredInsideItsCallersBody_whenCycleBeneathCapturesBuilderTheCallerDeclaresAfterIt() async throws {
		// `T2`'s function declares `__safeDI_t4Builder`, then `t4Builder`, then `__safeDI_t6`, whose `T5` captures
		// `t4Builder`. `T4`'s function calls `T2`'s, so the two are one call component, yet each call of `T2`'s function
		// binds its own `t4Builder`: `T4`'s function, declared before that binding, captures nothing of it, where it was
		// refused as capturing a binding declared after it. Both still capture the root's `t1`, which `T5` reads.
		let fixtureFiles = ["Root.swift": Self.builderDeclaredAfterCalleeFixture]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let generatedFiles = try #require(output.generatedFiles)
		#expect(generatedFiles["Root+SafeDI.swift"] == generatedFileHeader + Self.builderDeclaredAfterCalleeText)
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles.merging(["Root+SafeDI.swift": generatedFileHeader + Self.builderDeclaredAfterCalleeTreeText]) { $1 }),
			probes: [
				DifferentialValueProbe("Root()"),
				DifferentialValueProbe(
					name: "builder captured beneath the cycle",
					expression: "{ let t2 = Root().t2; let inner = t2.t4Builder.instantiate().t2Builder.instantiate(); return [t2.t6.t5Builder.instantiate().t4Builder === t2.t4Builder, inner.t6.t5Builder.instantiate().t4Builder === inner.t4Builder, inner.t4Builder === t2.t4Builder, inner.t6.t5Builder.instantiate().t1 === t2.t6.t5Builder.instantiate().t1] }()",
				),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		for difference in comparison.differences {
			Issue.record("The records' code builds other values than 2.4.5's for \(difference)\n\(comparison.report)")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesLoopMateAgainThroughItsReceivedFunction_whenCallClosingOnMemberInAnotherBodyMakesMateAgain() async throws {
		// `Mid`, which `T0`'s `midBuilder` builds, declares `t0Builder` again, which closes a cycle on the root's `t0Builder`,
		// a member of the root's loop with `anyT2Builder`. The call makes `anyT2Builder` again through the root's `_received`
		// function of it, so it is the same function as the root's `t0Builder` call, written once: `__safeDI_midBuilder` names
		// the root's `__safeDI_t0Builder_received`, which hands the `T2`, `T3`, `T1` cycle the `t0Builder` the root's
		// `anyT2Builder` hands it, as 2.4.5 does. `Mid`'s body wraps no `anyT2Builder`, so a function of its own would make it
		// again through the bare function, handed `nil`.
		let fixtureFiles = ["Root.swift": Self.mateMadeAgainInClosersBodyFixture]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let generatedFiles = try #require(output.generatedFiles)
		#expect(generatedFiles["Root+SafeDI.swift"] == generatedFileHeader + Self.mateMadeAgainInClosersBodyText)
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles.merging(["Root+SafeDI.swift": generatedFileHeader + Self.mateMadeAgainInClosersBodyTreeText]) { $1 }),
			// The probes read values, not the whole tree: beneath the root's `mid`, 2.4.5 hands each `T0` the root's
			// `anyT2Builder`, where the type key's one function of `Mid` makes another over the same function and captures,
			// which differs in builder identity only.
			probes: [
				DifferentialValueProbe(
					name: "builder handed to the cycle beneath the mate made again",
					expression: "{ let t0 = Root().t0Builder.instantiate().midBuilder.instantiate().t0Builder.instantiate(); let t2 = t0.anyT2Builder?.instantiate().value; return [t2?.t0Builder != nil, t2?.t3.t0Builder != nil, t2?.t3.t1Builder.instantiate().t2Builder.instantiate().t0Builder != nil] }()",
				),
				DifferentialValueProbe(
					name: "builder handed to the cycle beneath the root's mid",
					expression: "{ let t0 = Root().mid.instantiate().t0Builder.instantiate().midBuilder.instantiate().t0Builder.instantiate(); let t2 = t0.anyT2Builder?.instantiate().value; return [t2?.t0Builder != nil, t2?.t3.t0Builder != nil] }()",
				),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		for difference in comparison.differences {
			Issue.record("The records' code builds other values than 2.4.5's for \(difference)\n\(comparison.report)")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesMateAgainReadingLoopsBuilder_whenBodyBuildingItsOwnLoopsBuilderMakesMateAgainThatReadsIt() async throws {
		// `T2` builds `t2Builder`, its own loop's builder, and `T3` beneath it makes `T0` again, which reads `t2Builder` only if
		// available. A loop's builder is handed to each lap by the loop, so the mate made again in `T2`'s body reads it there,
		// as 2.4.5's tree does, and is not left to the caller as a `badge` the body builds would be.
		let fixtureFiles = ["Root.swift": Self.mateReadingBodysLoopBuilderFixture]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let generatedFiles = try #require(output.generatedFiles)
		#expect(generatedFiles["Root+SafeDI.swift"] == generatedFileHeader + Self.mateReadingBodysLoopBuilderText)
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles.merging(["Root+SafeDI.swift": generatedFileHeader + Self.mateReadingBodysLoopBuilderTreeText]) { $1 }),
			probes: [DifferentialValueProbe("Root()")],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		for difference in comparison.differences {
			Issue.record("The records' code builds other values than 2.4.6's for \(difference)\n\(comparison.report)")
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// A root whose `anyT2Builder` and `t0Builder` are a loop of builders, with the `T2`, `T3`, `T1` cycle beneath
	/// `anyT2Builder` reading `t0Builder`, and a tangle cycle the root builds two ways.
	/// A root that builds `T4` lazily, whose `T6` builds `T4` again through `t4Builder`, and whose `T4` calls the seam `T2`,
	/// whose tree builds `Ext`, which takes `t2Builder`.
	private static let seamCallPassingItsOwnBuilderFixture = """
	@Instantiable(isRoot: true)
	public final class Root: Instantiable, Sendable {
	    public init(lazyT4: SendableLazilyInstantiated<T4>, seamShared: SeamShared) {
	        self.lazyT4 = lazyT4
	        self.seamShared = seamShared
	    }

	    @Instantiated let lazyT4: SendableLazilyInstantiated<T4>
	    @Instantiated let seamShared: SeamShared
	}

	@Instantiable
	public final class SeamShared: Instantiable, Sendable {
	    public init() {}
	}

	@Instantiable
	public final class T4: Instantiable, Sendable {
	    public init(t2Builder: SendableInstantiator<T2>, t6Builder: SendableInstantiator<T6>) {
	        self.t2Builder = t2Builder
	        self.t6Builder = t6Builder
	    }

	    @Instantiated let t2Builder: SendableInstantiator<T2>
	    @Instantiated let t6Builder: SendableInstantiator<T6>
	}

	@Instantiable
	public final class T6: Instantiable, Sendable {
	    public init(t4Builder: SendableInstantiator<T4>) {
	        self.t4Builder = t4Builder
	    }

	    @Instantiated let t4Builder: SendableInstantiator<T4>
	}

	@Instantiable(generateDependencyTree: true)
	public final class T2: Instantiable, Sendable {
	    public init(ext: Ext, seamShared: SeamShared) {
	        self.ext = ext
	        self.seamShared = seamShared
	    }

	    @Instantiated let ext: Ext
	    @Received let seamShared: SeamShared
	}

	@Instantiable
	extension Ext: Instantiable {
	    public static func instantiate(t2Builder: SendableInstantiator<T2>) -> Ext {
	        Ext()
	    }
	}

	public final class Ext: Sendable {
	    public init() {}
	}
	"""

	private static let seamCallPassingItsOwnBuilderText = """
	extension Root {
	    public convenience init() {
	        let seamShared = SeamShared()
	        @Sendable nonisolated func __safeDI_lazyT4() -> T4 {
	            @Sendable nonisolated func __safeDI_t2Builder() -> T2 {
	                let t2Builder = SendableInstantiator<T2>(__safeDI_t2Builder)
	                _ = T2.__safeDI_T2_BAA03CC8B00CE84C.self
	                return T2(__safeDI_seamShared: seamShared, __safeDI_t2Builder: t2Builder)
	            }
	            let t2Builder = SendableInstantiator<T2>(__safeDI_t2Builder)
	            let t6Builder = SendableInstantiator<T6>(__safeDI_t6Builder)
	            return T4(t2Builder: t2Builder, t6Builder: t6Builder)
	        }
	        @Sendable nonisolated func __safeDI_t6Builder() -> T6 {
	            let t4Builder = SendableInstantiator<T4>(__safeDI_lazyT4)
	            return T6(t4Builder: t4Builder)
	        }
	        let lazyT4 = SendableLazilyInstantiated<T4>(__safeDI_lazyT4)
	        self.init(lazyT4: lazyT4, seamShared: seamShared)
	    }
	}

	extension T2 {
	    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
	    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
	    public convenience init(__safeDI_seamShared seamShared: SeamShared, __safeDI_t2Builder t2Builder: SendableInstantiator<T2>) {
	        let ext: Ext = Ext.instantiate(t2Builder: t2Builder)
	        self.init(ext: ext, seamShared: seamShared)
	    }
	}

	extension T2 {
	    public enum __safeDI_T2_BAA03CC8B00CE84C {}
	}
	"""

	private static let seamCallPassingItsOwnBuilderTreeText = """
	extension Root {
	    public convenience init() {
	        let seamShared = SeamShared()
	        @Sendable nonisolated func __safeDI_lazyT4() -> T4 {
	            @Sendable nonisolated func __safeDI_t2Builder() -> T2 {
	                let t2Builder = SendableInstantiator<T2>(__safeDI_t2Builder)
	                _ = T2.__safeDI_T2_BAA03CC8B00CE84C.self
	                return T2(__safeDI_seamShared: seamShared, __safeDI_t2Builder: t2Builder)
	            }
	            let t2Builder = SendableInstantiator<T2>(__safeDI_t2Builder)
	            @Sendable nonisolated func __safeDI_t6Builder() -> T6 {
	                @Sendable nonisolated func __safeDI_t4Builder() -> T4 {
	                    @Sendable nonisolated func __safeDI_t2Builder() -> T2 {
	                        let t2Builder = SendableInstantiator<T2>(__safeDI_t2Builder)
	                        _ = T2.__safeDI_T2_BAA03CC8B00CE84C.self
	                        return T2(__safeDI_seamShared: seamShared, __safeDI_t2Builder: t2Builder)
	                    }
	                    let t2Builder = SendableInstantiator<T2>(__safeDI_t2Builder)
	                    let t6Builder = SendableInstantiator<T6>(__safeDI_t6Builder)
	                    return T4(t2Builder: t2Builder, t6Builder: t6Builder)
	                }
	                let t4Builder = SendableInstantiator<T4>(__safeDI_t4Builder)
	                return T6(t4Builder: t4Builder)
	            }
	            let t6Builder = SendableInstantiator<T6>(__safeDI_t6Builder)
	            return T4(t2Builder: t2Builder, t6Builder: t6Builder)
	        }
	        let lazyT4 = SendableLazilyInstantiated<T4>(__safeDI_lazyT4)
	        self.init(lazyT4: lazyT4, seamShared: seamShared)
	    }
	}

	extension T2 {
	    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
	    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
	    public convenience init(__safeDI_seamShared seamShared: SeamShared, __safeDI_t2Builder t2Builder: SendableInstantiator<T2>) {
	        let ext: Ext = Ext.instantiate(t2Builder: t2Builder)
	        self.init(ext: ext, seamShared: seamShared)
	    }
	}

	extension T2 {
	    public enum __safeDI_T2_BAA03CC8B00CE84C {}
	}
	"""

	private static let mateMadeAgainAboveCycleFixture = """
	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(anyT2Builder: ErasedInstantiator<(), AnyT2>, t0Builder: Instantiator<T0>, tangleT: Instantiator<TangleT>, tangleC: Instantiator<TangleC>, tangleTValue: TangleT) {
	        self.tangleT = tangleT
	        self.tangleC = tangleC
	        self.tangleTValue = tangleTValue
	        self.anyT2Builder = anyT2Builder
	        self.t0Builder = t0Builder
	    }
	    @Instantiated(fulfilledByType: "T2", erasedToConcreteExistential: true) let anyT2Builder: ErasedInstantiator<(), AnyT2>
	    @Instantiated let t0Builder: Instantiator<T0>
	    @Instantiated let tangleT: Instantiator<TangleT>
	    @Instantiated let tangleC: Instantiator<TangleC>
	    @Instantiated(fulfilledByType: "TangleT") let tangleTValue: TangleT
	}

	@Instantiable
	public final class T0: Instantiable {
	    public init(anyT2Builder: ErasedInstantiator<(), AnyT2>?) {
	        self.anyT2Builder = anyT2Builder
	    }
	    @Received(onlyIfAvailable: true) let anyT2Builder: ErasedInstantiator<(), AnyT2>?
	}

	@Instantiable
	public final class T1: Instantiable {
	    public init(t2Builder: Instantiator<T2>, t1Builder: Instantiator<T3>) {
	        self.t2Builder = t2Builder
	        self.t1Builder = t1Builder
	    }
	    @Instantiated let t2Builder: Instantiator<T2>
	    @Instantiated let t1Builder: Instantiator<T3>
	}

	@Instantiable
	public final class T2: Instantiable {
	    public init(t3: T3, t0Builder: Instantiator<T0>?) {
	        self.t3 = t3
	        self.t0Builder = t0Builder
	    }
	    @Instantiated let t3: T3
	    @Received(onlyIfAvailable: true) let t0Builder: Instantiator<T0>?
	}

	public final class AnyT2 {
	    public init(_ value: T2) { self.value = value }
	    public let value: T2
	}

	@Instantiable
	public final class T3: Instantiable {
	    public init(t1Builder: Instantiator<T1>, t0Builder: Instantiator<T0>?) {
	        self.t1Builder = t1Builder
	        self.t0Builder = t0Builder
	    }
	    @Instantiated let t1Builder: Instantiator<T1>
	    @Received(onlyIfAvailable: true) let t0Builder: Instantiator<T0>?
	}

	@Instantiable
	public final class Mark: Instantiable {
	    public init() {}
	}

	@Instantiable
	public final class Reader: Instantiable {
	    public init(mark: Mark?) {
	        self.mark = mark
	    }
	    @Received(onlyIfAvailable: true) let mark: Mark?
	}

	@Instantiable
	public final class TangleT: Instantiable {
	    public init(reader: Reader, tangleC: Instantiator<TangleC>) {
	        self.reader = reader
	        self.tangleC = tangleC
	    }
	    @Instantiated let reader: Reader
	    @Instantiated let tangleC: Instantiator<TangleC>
	}

	@Instantiable
	public final class TangleC: Instantiable {
	    public init(mark: Mark, tangleT: Instantiator<TangleT>) {
	        self.mark = mark
	        self.tangleT = tangleT
	    }
	    @Instantiated let mark: Mark
	    @Instantiated let tangleT: Instantiator<TangleT>
	}
	"""

	private static let mateMadeAgainAboveCycleText = """
	extension Root {
	    public convenience init() {
	        func __safeDI_anyT2Builder(t0Builder: Instantiator<T0>) -> T2 {
	            let t3: T3 = __safeDI_t3(t0Builder: t0Builder)
	            return T2(t3: t3, t0Builder: t0Builder)
	        }
	        func __safeDI_t3(t0Builder: Instantiator<T0>) -> T3 {
	            let t1Builder = Instantiator<T1> {
	                __safeDI_t1Builder(t0Builder: t0Builder)
	            }
	            return T3(t1Builder: t1Builder, t0Builder: t0Builder)
	        }
	        func __safeDI_t1Builder(t0Builder: Instantiator<T0>) -> T1 {
	            let t2Builder = Instantiator<T2> {
	                __safeDI_anyT2Builder(t0Builder: t0Builder)
	            }
	            let t1Builder = Instantiator<T3> {
	                __safeDI_t3(t0Builder: t0Builder)
	            }
	            return T1(t2Builder: t2Builder, t1Builder: t1Builder)
	        }
	        func __safeDI_anyT2Builder_received() -> T2 {
	            let t0Builder = Instantiator<T0>(__safeDI_t0Builder_received)
	            return __safeDI_anyT2Builder(t0Builder: t0Builder)
	        }
	        func __safeDI_t0Builder() -> T0 {
	            let anyT2Builder = ErasedInstantiator<(), AnyT2> {
	                AnyT2(__safeDI_anyT2Builder_received())
	            }
	            return T0(anyT2Builder: anyT2Builder)
	        }
	        func __safeDI_t0Builder_received() -> T0 {
	            __safeDI_t0Builder()
	        }
	        let anyT2Builder = ErasedInstantiator<(), AnyT2> {
	            AnyT2(__safeDI_anyT2Builder_received())
	        }
	        let t0Builder = Instantiator<T0>(__safeDI_t0Builder_received)
	        func __safeDI_tangleT(mark: Mark?) -> TangleT {
	            let reader = Reader(mark: mark)
	            let tangleC = Instantiator<TangleC>(__safeDI_tangleC)
	            return TangleT(reader: reader, tangleC: tangleC)
	        }
	        func __safeDI_tangleC() -> TangleC {
	            let mark = Mark()
	            let tangleT = Instantiator<TangleT> {
	                __safeDI_tangleT(mark: mark)
	            }
	            return TangleC(mark: mark, tangleT: tangleT)
	        }
	        let tangleT = Instantiator<TangleT> {
	            __safeDI_tangleT(mark: nil)
	        }
	        let tangleC = Instantiator<TangleC>(__safeDI_tangleC)
	        let tangleTValue: TangleT = __safeDI_tangleT(mark: nil)
	        self.init(anyT2Builder: anyT2Builder, t0Builder: t0Builder, tangleT: tangleT, tangleC: tangleC, tangleTValue: tangleTValue)
	    }
	}
	"""

	/// 2.4.5's text of the root.
	private static let mateMadeAgainAboveCycleTreeText = """
	extension Root {
	    public convenience init() {
	        func __safeDI_anyT2Builder() -> T2 {
	            let t0Builder = Instantiator<T0>(__safeDI_t0Builder)
	            func __safeDI_t3() -> T3 {
	                func __safeDI_t1Builder() -> T1 {
	                    func __safeDI_t2Builder() -> T2 {
	                        let t3: T3 = __safeDI_t3()
	                        return T2(t3: t3, t0Builder: t0Builder)
	                    }
	                    let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
	                    func __safeDI_t1Builder_T3() -> T3 {
	                        let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	                        return T3(t1Builder: t1Builder, t0Builder: t0Builder)
	                    }
	                    let t1Builder = Instantiator<T3>(__safeDI_t1Builder_T3)
	                    return T1(t2Builder: t2Builder, t1Builder: t1Builder)
	                }
	                let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	                return T3(t1Builder: t1Builder, t0Builder: t0Builder)
	            }
	            let t3: T3 = __safeDI_t3()
	            return T2(t3: t3, t0Builder: t0Builder)
	        }
	        let anyT2Builder = ErasedInstantiator<(), AnyT2> {
	            AnyT2(__safeDI_anyT2Builder())
	        }
	        func __safeDI_t0Builder() -> T0 {
	            let anyT2Builder = ErasedInstantiator<(), AnyT2> {
	                AnyT2(__safeDI_anyT2Builder())
	            }
	            return T0(anyT2Builder: anyT2Builder)
	        }
	        let t0Builder = Instantiator<T0>(__safeDI_t0Builder)
	        func __safeDI_tangleT(mark: Mark?) -> TangleT {
	            let reader = Reader(mark: mark)
	            func __safeDI_tangleC() -> TangleC {
	                let mark = Mark()
	                let tangleT = Instantiator<TangleT> {
	                    __safeDI_tangleT(mark: mark)
	                }
	                return TangleC(mark: mark, tangleT: tangleT)
	            }
	            let tangleC = Instantiator<TangleC>(__safeDI_tangleC)
	            return TangleT(reader: reader, tangleC: tangleC)
	        }
	        let tangleT = Instantiator<TangleT> {
	            __safeDI_tangleT(mark: nil)
	        }
	        func __safeDI_tangleC() -> TangleC {
	            let mark = Mark()
	            func __safeDI_tangleT() -> TangleT {
	                let reader = Reader(mark: mark)
	                let tangleC = Instantiator<TangleC>(__safeDI_tangleC)
	                return TangleT(reader: reader, tangleC: tangleC)
	            }
	            let tangleT = Instantiator<TangleT>(__safeDI_tangleT)
	            return TangleC(mark: mark, tangleT: tangleT)
	        }
	        let tangleC = Instantiator<TangleC>(__safeDI_tangleC)
	        func __safeDI_tangleTValue() -> TangleT {
	            let reader = Reader(mark: nil)
	            func __safeDI_tangleC() -> TangleC {
	                let mark = Mark()
	                func __safeDI_tangleT() -> TangleT {
	                    let reader = Reader(mark: mark)
	                    let tangleC = Instantiator<TangleC>(__safeDI_tangleC)
	                    return TangleT(reader: reader, tangleC: tangleC)
	                }
	                let tangleT = Instantiator<TangleT>(__safeDI_tangleT)
	                return TangleC(mark: mark, tangleT: tangleT)
	            }
	            let tangleC = Instantiator<TangleC>(__safeDI_tangleC)
	            return TangleT(reader: reader, tangleC: tangleC)
	        }
	        let tangleTValue: TangleT = __safeDI_tangleTValue()
	        self.init(anyT2Builder: anyT2Builder, t0Builder: t0Builder, tangleT: tangleT, tangleC: tangleC, tangleTValue: tangleTValue)
	    }
	}
	"""

	/// A root whose `t0Builder` builds a `T0` that builds `T1` both as a builder and as a value, each `T1` building another
	/// `T0` and receiving the root's `t0Builder`.
	private static let builderMadeAgainAboveCycleFixture = """
	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(t0Builder: Instantiator<T0>) {
	        self.t0Builder = t0Builder
	    }
	    @Instantiated let t0Builder: Instantiator<T0>
	}

	@Instantiable
	public final class T0: Instantiable {
	    public init(t1Builder: Instantiator<T1>, t1: T1) {
	        self.t1Builder = t1Builder
	        self.t1 = t1
	    }
	    @Instantiated let t1Builder: Instantiator<T1>
	    @Instantiated let t1: T1
	}

	@Instantiable
	public final class T1: Instantiable {
	    public init(otherT0Builder: Instantiator<T0>, t0Builder: Instantiator<T0>) {
	        self.otherT0Builder = otherT0Builder
	        self.t0Builder = t0Builder
	    }
	    @Instantiated let otherT0Builder: Instantiator<T0>
	    @Received let t0Builder: Instantiator<T0>
	}
	"""

	private static let builderMadeAgainAboveCycleText = """
	extension Root {
	    public convenience init() {
	        func __safeDI_t0Builder(t0Builder: Instantiator<T0>) -> T0 {
	            let t1Builder = Instantiator<T1> {
	                __safeDI_t1Builder(t0Builder: t0Builder)
	            }
	            let t1: T1 = __safeDI_t1Builder(t0Builder: t0Builder)
	            return T0(t1Builder: t1Builder, t1: t1)
	        }
	        func __safeDI_t1Builder(t0Builder: Instantiator<T0>) -> T1 {
	            let otherT0Builder = Instantiator<T0> {
	                __safeDI_t0Builder(t0Builder: t0Builder)
	            }
	            return T1(otherT0Builder: otherT0Builder, t0Builder: t0Builder)
	        }
	        func __safeDI_t0Builder_received() -> T0 {
	            let t0Builder = Instantiator<T0>(__safeDI_t0Builder_received)
	            return __safeDI_t0Builder(t0Builder: t0Builder)
	        }
	        let t0Builder = Instantiator<T0>(__safeDI_t0Builder_received)
	        self.init(t0Builder: t0Builder)
	    }
	}
	"""

	/// 2.4.5's text of the root.
	private static let builderMadeAgainAboveCycleTreeText = """
	extension Root {
	    public convenience init() {
	        func __safeDI_t0Builder() -> T0 {
	            let t0Builder = Instantiator<T0>(__safeDI_t0Builder)
	            func __safeDI_t1Builder() -> T1 {
	                func __safeDI_otherT0Builder() -> T0 {
	                    let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	                    func __safeDI_t1() -> T1 {
	                        let otherT0Builder = Instantiator<T0>(__safeDI_otherT0Builder)
	                        return T1(otherT0Builder: otherT0Builder, t0Builder: t0Builder)
	                    }
	                    let t1: T1 = __safeDI_t1()
	                    return T0(t1Builder: t1Builder, t1: t1)
	                }
	                let otherT0Builder = Instantiator<T0>(__safeDI_otherT0Builder)
	                return T1(otherT0Builder: otherT0Builder, t0Builder: t0Builder)
	            }
	            let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	            func __safeDI_t1() -> T1 {
	                func __safeDI_otherT0Builder() -> T0 {
	                    func __safeDI_t1Builder() -> T1 {
	                        let otherT0Builder = Instantiator<T0>(__safeDI_otherT0Builder)
	                        return T1(otherT0Builder: otherT0Builder, t0Builder: t0Builder)
	                    }
	                    let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	                    let t1: T1 = __safeDI_t1()
	                    return T0(t1Builder: t1Builder, t1: t1)
	                }
	                let otherT0Builder = Instantiator<T0>(__safeDI_otherT0Builder)
	                return T1(otherT0Builder: otherT0Builder, t0Builder: t0Builder)
	            }
	            let t1: T1 = __safeDI_t1()
	            return T0(t1Builder: t1Builder, t1: t1)
	        }
	        let t0Builder = Instantiator<T0>(__safeDI_t0Builder)
	        self.init(t0Builder: t0Builder)
	    }
	}
	"""

	/// A root whose `hubBuilder`, `panelBuilder` and `openerBuilder` are a loop of builders, with a `Hub`, `Panel` cycle
	/// beneath `hubBuilder` whose `Reader` receives `panelBuilder` through an alias and `openerBuilder` only if available.
	private static let mateTakingItsOwnBuilderFixture = """
	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(hubBuilder: Instantiator<Hub>, panelBuilder: Instantiator<Panel>, openerBuilder: Instantiator<Opener>) {
	        self.hubBuilder = hubBuilder
	        self.panelBuilder = panelBuilder
	        self.openerBuilder = openerBuilder
	    }

	    @Instantiated let hubBuilder: Instantiator<Hub>
	    @Instantiated let panelBuilder: Instantiator<Panel>
	    @Instantiated let openerBuilder: Instantiator<Opener>
	}

	@Instantiable
	public final class Hub: Instantiable {
	    public init(readerBuilder: Instantiator<Reader>, anyPanelBuilder: ErasedInstantiator<(), AnyPanel>) {
	        self.readerBuilder = readerBuilder
	        self.anyPanelBuilder = anyPanelBuilder
	    }

	    @Instantiated let readerBuilder: Instantiator<Reader>
	    @Instantiated(fulfilledByType: "Panel", erasedToConcreteExistential: true) let anyPanelBuilder: ErasedInstantiator<(), AnyPanel>
	}

	@Instantiable
	public final class Panel: Instantiable {
	    public init(hubBuilder: Instantiator<Hub>) {
	        self.hubBuilder = hubBuilder
	    }

	    @Instantiated let hubBuilder: Instantiator<Hub>
	}

	public final class AnyPanel {
	    public init(_ value: Panel) {
	        self.value = value
	    }

	    public let value: Panel
	}

	@Instantiable
	public final class Reader: Instantiable {
	    public init(panelBuilderAlias: Instantiator<Panel>, openerBuilder: Instantiator<Opener>?) {
	        self.panelBuilderAlias = panelBuilderAlias
	        self.openerBuilder = openerBuilder
	    }

	    @Received(fulfilledByDependencyNamed: "panelBuilder", ofType: Instantiator<Panel>.self) let panelBuilderAlias: Instantiator<Panel>
	    @Received(onlyIfAvailable: true) let openerBuilder: Instantiator<Opener>?
	}

	@Instantiable
	public final class Opener: Instantiable {
	    public init(hubBuilderAlias: Instantiator<Hub>) {
	        self.hubBuilderAlias = hubBuilderAlias
	    }

	    @Received(fulfilledByDependencyNamed: "hubBuilder", ofType: Instantiator<Hub>.self) let hubBuilderAlias: Instantiator<Hub>
	}
	"""

	/// The records' text of the root.
	private static let mateTakingItsOwnBuilderText = """
	extension Root {
	    public convenience init() {
	        func __safeDI_hubBuilder_received_() -> Hub {
	            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	            let openerBuilder = Instantiator<Opener>(__safeDI_openerBuilder_received)
	            return __safeDI_hubBuilder(openerBuilder: openerBuilder, panelBuilder: panelBuilder)
	        }
	        func __safeDI_hubBuilder(openerBuilder: Instantiator<Opener>, panelBuilder: Instantiator<Panel>) -> Hub {
	            let readerBuilder = Instantiator<Reader> {
	                __safeDI_readerBuilder(openerBuilder: openerBuilder, panelBuilder: panelBuilder)
	            }
	            let anyPanelBuilder = ErasedInstantiator<(), AnyPanel> {
	                AnyPanel(__safeDI_anyPanelBuilder())
	            }
	            return Hub(readerBuilder: readerBuilder, anyPanelBuilder: anyPanelBuilder)
	        }
	        func __safeDI_anyPanelBuilder() -> Panel {
	            let hubBuilder = Instantiator<Hub>(__safeDI_hubBuilder_received)
	            return Panel(hubBuilder: hubBuilder)
	        }
	        func __safeDI_hubBuilder_received() -> Hub {
	            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	            let openerBuilder = Instantiator<Opener>(__safeDI_openerBuilder_received)
	            return __safeDI_hubBuilder(openerBuilder: openerBuilder, panelBuilder: panelBuilder)
	        }
	        func __safeDI_panelBuilder(openerBuilder: Instantiator<Opener>?, panelBuilder: Instantiator<Panel>) -> Panel {
	            let hubBuilder = Instantiator<Hub> {
	                __safeDI_hubBuilder_(openerBuilder: openerBuilder, panelBuilder: panelBuilder)
	            }
	            return Panel(hubBuilder: hubBuilder)
	        }
	        func __safeDI_hubBuilder_(openerBuilder: Instantiator<Opener>?, panelBuilder: Instantiator<Panel>) -> Hub {
	            let readerBuilder = Instantiator<Reader> {
	                __safeDI_readerBuilder(openerBuilder: openerBuilder, panelBuilder: panelBuilder)
	            }
	            let anyPanelBuilder = ErasedInstantiator<(), AnyPanel> {
	                AnyPanel(__safeDI_anyPanelBuilder())
	            }
	            return Hub(readerBuilder: readerBuilder, anyPanelBuilder: anyPanelBuilder)
	        }
	        func __safeDI_panelBuilder_received() -> Panel {
	            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	            let openerBuilder = Instantiator<Opener>(__safeDI_openerBuilder_received)
	            return __safeDI_panelBuilder(openerBuilder: openerBuilder, panelBuilder: panelBuilder)
	        }
	        func __safeDI_openerBuilder() -> Opener {
	            let hubBuilder = Instantiator<Hub>(__safeDI_hubBuilder_received_)
	            let hubBuilderAlias: Instantiator<Hub> = hubBuilder // Declared as Opener.hubBuilderAlias
	            return Opener(hubBuilderAlias: hubBuilderAlias)
	        }
	        func __safeDI_openerBuilder_received() -> Opener {
	            __safeDI_openerBuilder()
	        }
	        func __safeDI_readerBuilder(openerBuilder: Instantiator<Opener>?, panelBuilder: Instantiator<Panel>) -> Reader {
	            let panelBuilderAlias: Instantiator<Panel> = panelBuilder // Declared as Reader.panelBuilderAlias
	            return Reader(panelBuilderAlias: panelBuilderAlias, openerBuilder: openerBuilder)
	        }
	        let hubBuilder = Instantiator<Hub>(__safeDI_hubBuilder_received_)
	        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	        let openerBuilder = Instantiator<Opener>(__safeDI_openerBuilder_received)
	        self.init(hubBuilder: hubBuilder, panelBuilder: panelBuilder, openerBuilder: openerBuilder)
	    }
	}
	"""

	/// 2.4.6's text of the root.
	private static let mateTakingItsOwnBuilderTreeText = """
	extension Root {
	    public convenience init() {
	        func __safeDI_hubBuilder() -> Hub {
	            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
	            let openerBuilder = Instantiator<Opener>(__safeDI_openerBuilder)
	            func __safeDI_readerBuilder() -> Reader {
	                let panelBuilderAlias: Instantiator<Panel> = panelBuilder // Declared as Reader.panelBuilderAlias
	                return Reader(panelBuilderAlias: panelBuilderAlias, openerBuilder: openerBuilder)
	            }
	            let readerBuilder = Instantiator<Reader>(__safeDI_readerBuilder)
	            func __safeDI_anyPanelBuilder() -> Panel {
	                let hubBuilder = Instantiator<Hub>(__safeDI_hubBuilder)
	                return Panel(hubBuilder: hubBuilder)
	            }
	            let anyPanelBuilder = ErasedInstantiator<(), AnyPanel> {
	                AnyPanel(__safeDI_anyPanelBuilder())
	            }
	            return Hub(readerBuilder: readerBuilder, anyPanelBuilder: anyPanelBuilder)
	        }
	        let hubBuilder = Instantiator<Hub>(__safeDI_hubBuilder)
	        func __safeDI_panelBuilder() -> Panel {
	            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
	            let openerBuilder = Instantiator<Opener>(__safeDI_openerBuilder)
	            func __safeDI_hubBuilder() -> Hub {
	                func __safeDI_readerBuilder() -> Reader {
	                    let panelBuilderAlias: Instantiator<Panel> = panelBuilder // Declared as Reader.panelBuilderAlias
	                    return Reader(panelBuilderAlias: panelBuilderAlias, openerBuilder: openerBuilder)
	                }
	                let readerBuilder = Instantiator<Reader>(__safeDI_readerBuilder)
	                func __safeDI_anyPanelBuilder() -> Panel {
	                    let hubBuilder = Instantiator<Hub>(__safeDI_hubBuilder)
	                    return Panel(hubBuilder: hubBuilder)
	                }
	                let anyPanelBuilder = ErasedInstantiator<(), AnyPanel> {
	                    AnyPanel(__safeDI_anyPanelBuilder())
	                }
	                return Hub(readerBuilder: readerBuilder, anyPanelBuilder: anyPanelBuilder)
	            }
	            let hubBuilder = Instantiator<Hub>(__safeDI_hubBuilder)
	            return Panel(hubBuilder: hubBuilder)
	        }
	        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
	        func __safeDI_openerBuilder() -> Opener {
	            let hubBuilder = Instantiator<Hub>(__safeDI_hubBuilder)
	            let hubBuilderAlias: Instantiator<Hub> = hubBuilder // Declared as Opener.hubBuilderAlias
	            return Opener(hubBuilderAlias: hubBuilderAlias)
	        }
	        let openerBuilder = Instantiator<Opener>(__safeDI_openerBuilder)
	        self.init(hubBuilder: hubBuilder, panelBuilder: panelBuilder, openerBuilder: openerBuilder)
	    }
	}
	"""

	/// A root that builds `T1` and `T2`, whose `T4` builder builds `T2` again and whose `T6` builds a `T5` receiving the
	/// root's `t1` and `T2`'s `t4Builder`, beside a `T0` builder that receives itself.
	private static let mateReadingBodysLoopBuilderFixture = """
	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(t2Builder: Instantiator<T2>, t0Builder: Instantiator<T0>, anyT5Builder: ErasedInstantiator<(), AnyT5>) {
			self.t2Builder = t2Builder; self.t0Builder = t0Builder; self.anyT5Builder = anyT5Builder
		}
		@Instantiated let t2Builder: Instantiator<T2>
		@Instantiated let t0Builder: Instantiator<T0>
		@Instantiated(fulfilledByType: "T5", erasedToConcreteExistential: true) let anyT5Builder: ErasedInstantiator<(), AnyT5>
	}

	@Instantiable
	public final class T0: Instantiable {
		public init(t3: T3?, t5Builder: Instantiator<T5>, t2Builder: Instantiator<T2>?) {
			self.t3 = t3; self.t5Builder = t5Builder; self.t2Builder = t2Builder
		}
		@Forwarded let t3: T3?
		@Instantiated let t5Builder: Instantiator<T5>
		@Received(onlyIfAvailable: true) let t2Builder: Instantiator<T2>?
	}

	@Instantiable
	public final class T2: Instantiable {
		public init(t2Builder: Instantiator<T2>, t3Builder: Instantiator<T3>) { self.t2Builder = t2Builder; self.t3Builder = t3Builder }
		@Instantiated let t2Builder: Instantiator<T2>
		@Instantiated let t3Builder: Instantiator<T3>
	}

	@Instantiable
	public final class T3: Instantiable {
		public init(t0BuilderAlias: Instantiator<T0>?) { self.t0BuilderAlias = t0BuilderAlias }
		@Received(fulfilledByDependencyNamed: "t0Builder", ofType: Instantiator<T0>.self, onlyIfAvailable: true) let t0BuilderAlias: Instantiator<T0>?
	}

	@Instantiable
	public final class T5: Instantiable {
		public init(t0Builder: Instantiator<T0>) { self.t0Builder = t0Builder }
		@Instantiated let t0Builder: Instantiator<T0>
	}

	public final class AnyT5 {
		public init(_ value: T5) {}
	}

	"""

	private static let mateReadingBodysLoopBuilderText = """
	extension Root {
	    public convenience init() {
	        func __safeDI_t2Builder_received() -> T2 {
	            let t0Builder = Instantiator<T0> {
	                __safeDI_t0Builder_received(t3: $0)
	            }
	            return __safeDI_t2Builder(t0Builder: t0Builder)
	        }
	        func __safeDI_t2Builder(t0Builder: Instantiator<T0>) -> T2 {
	            let t2Builder = Instantiator<T2>(__safeDI_t2Builder_received)
	            let t3Builder = Instantiator<T3> {
	                __safeDI_t3Builder(t0Builder: t0Builder)
	            }
	            return T2(t2Builder: t2Builder, t3Builder: t3Builder)
	        }
	        func __safeDI_t0Builder_received(t3: T3?) -> T0 {
	            let t2Builder = Instantiator<T2>(__safeDI_t2Builder_received)
	            return __safeDI_t0Builder(t3: t3, t2Builder: t2Builder)
	        }
	        func __safeDI_t0Builder(t3: T3?, t2Builder: Instantiator<T2>) -> T0 {
	            let t5Builder = Instantiator<T5>(__safeDI_t5Builder)
	            return T0(t3: t3, t5Builder: t5Builder, t2Builder: t2Builder)
	        }
	        func __safeDI_t5Builder() -> T5 {
	            let t0Builder = Instantiator<T0> {
	                __safeDI_t0Builder_received(t3: $0)
	            }
	            return T5(t0Builder: t0Builder)
	        }
	        func __safeDI_t3Builder(t0Builder: Instantiator<T0>) -> T3 {
	            let t0BuilderAlias: Instantiator<T0>? = t0Builder // Declared as T3.t0BuilderAlias
	            return T3(t0BuilderAlias: t0BuilderAlias)
	        }
	        let t2Builder = Instantiator<T2>(__safeDI_t2Builder_received)
	        let t0Builder = Instantiator<T0> {
	            __safeDI_t0Builder_received(t3: $0)
	        }
	        func __safeDI_t0Builder_(t3: T3?, t2Builder: Instantiator<T2>?) -> T0 {
	            let t5Builder = Instantiator<T5>(__safeDI_t5Builder)
	            return T0(t3: t3, t5Builder: t5Builder, t2Builder: t2Builder)
	        }
	        func __safeDI_anyT5Builder() -> T5 {
	            let t0Builder = Instantiator<T0> {
	                __safeDI_t0Builder_(t3: $0, t2Builder: t2Builder)
	            }
	            return T5(t0Builder: t0Builder)
	        }
	        let anyT5Builder = ErasedInstantiator<(), AnyT5> {
	            AnyT5(__safeDI_anyT5Builder())
	        }
	        self.init(t2Builder: t2Builder, t0Builder: t0Builder, anyT5Builder: anyT5Builder)
	    }
	}
	"""

	private static let mateReadingBodysLoopBuilderTreeText = """
	extension Root {
	    public convenience init() {
	        func __safeDI_t2Builder() -> T2 {
	            let t0Builder = Instantiator<T0> {
	                __safeDI_t0Builder(t3: $0)
	            }
	            let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
	            func __safeDI_t3Builder() -> T3 {
	                let t0BuilderAlias: Instantiator<T0>? = t0Builder // Declared as T3.t0BuilderAlias
	                return T3(t0BuilderAlias: t0BuilderAlias)
	            }
	            let t3Builder = Instantiator<T3>(__safeDI_t3Builder)
	            return T2(t2Builder: t2Builder, t3Builder: t3Builder)
	        }
	        let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
	        func __safeDI_t0Builder(t3: T3?) -> T0 {
	            let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
	            func __safeDI_t5Builder() -> T5 {
	                let t0Builder = Instantiator<T0> {
	                    __safeDI_t0Builder(t3: $0)
	                }
	                return T5(t0Builder: t0Builder)
	            }
	            let t5Builder = Instantiator<T5>(__safeDI_t5Builder)
	            return T0(t3: t3, t5Builder: t5Builder, t2Builder: t2Builder)
	        }
	        let t0Builder = Instantiator<T0> {
	            __safeDI_t0Builder(t3: $0)
	        }
	        func __safeDI_anyT5Builder() -> T5 {
	            func __safeDI_t0Builder(t3: T3?) -> T0 {
	                func __safeDI_t5Builder() -> T5 {
	                    let t0Builder = Instantiator<T0> {
	                        __safeDI_t0Builder(t3: $0)
	                    }
	                    return T5(t0Builder: t0Builder)
	                }
	                let t5Builder = Instantiator<T5>(__safeDI_t5Builder)
	                return T0(t3: t3, t5Builder: t5Builder, t2Builder: t2Builder)
	            }
	            let t0Builder = Instantiator<T0> {
	                __safeDI_t0Builder(t3: $0)
	            }
	            return T5(t0Builder: t0Builder)
	        }
	        let anyT5Builder = ErasedInstantiator<(), AnyT5> {
	            AnyT5(__safeDI_anyT5Builder())
	        }
	        self.init(t2Builder: t2Builder, t0Builder: t0Builder, anyT5Builder: anyT5Builder)
	    }
	}
	"""

	private static let builderDeclaredAfterCalleeFixture = """
	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(t1: T1, t2: T2, t0Builder: Instantiator<T0>) {
	        self.t1 = t1
	        self.t2 = t2
	        self.t0Builder = t0Builder
	    }
	    @Instantiated let t1: T1
	    @Instantiated let t2: T2
	    @Instantiated let t0Builder: Instantiator<T0>
	}

	@Instantiable
	public final class T0: Instantiable {
	    public init(t0Builder: Instantiator<T0>) {
	        self.t0Builder = t0Builder
	    }
	    @Received let t0Builder: Instantiator<T0>
	}

	@Instantiable
	public final class T2: Instantiable {
	    public init(t6: T6, t4Builder: Instantiator<T4>) {
	        self.t6 = t6
	        self.t4Builder = t4Builder
	    }
	    @Instantiated let t6: T6
	    @Instantiated let t4Builder: Instantiator<T4>
	}

	@Instantiable
	public final class T4: Instantiable {
	    public init(t2Builder: Instantiator<T2>) {
	        self.t2Builder = t2Builder
	    }
	    @Instantiated let t2Builder: Instantiator<T2>
	}

	@Instantiable
	public final class T6: Instantiable {
	    public init(t5Builder: Instantiator<T5>) {
	        self.t5Builder = t5Builder
	    }
	    @Instantiated let t5Builder: Instantiator<T5>
	}

	@Instantiable
	public final class T5: Instantiable {
	    public init(t1: T1, t4Builder: Instantiator<T4>) {
	        self.t1 = t1
	        self.t4Builder = t4Builder
	    }
	    @Received let t1: T1
	    @Received let t4Builder: Instantiator<T4>
	}

	@Instantiable
	public final class T1: Instantiable {
	    public init() {}
	}
	"""

	private static let builderDeclaredAfterCalleeText = """
	extension Root {
	    public convenience init() {
	        let t1 = T1()
	        func __safeDI_t2() -> T2 {
	            func __safeDI_t4Builder() -> T4 {
	                let t2Builder = Instantiator<T2>(__safeDI_t2)
	                return T4(t2Builder: t2Builder)
	            }
	            let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
	            func __safeDI_t6() -> T6 {
	                func __safeDI_t5Builder() -> T5 {
	                    T5(t1: t1, t4Builder: t4Builder)
	                }
	                let t5Builder = Instantiator<T5>(__safeDI_t5Builder)
	                return T6(t5Builder: t5Builder)
	            }
	            let t6: T6 = __safeDI_t6()
	            return T2(t6: t6, t4Builder: t4Builder)
	        }
	        let t2: T2 = __safeDI_t2()
	        func __safeDI_t0Builder() -> T0 {
	            let t0Builder = Instantiator<T0>(__safeDI_t0Builder)
	            return T0(t0Builder: t0Builder)
	        }
	        let t0Builder = Instantiator<T0>(__safeDI_t0Builder)
	        self.init(t1: t1, t2: t2, t0Builder: t0Builder)
	    }
	}
	"""

	/// 2.4.5's text of the root.
	private static let builderDeclaredAfterCalleeTreeText = """
	extension Root {
	    public convenience init() {
	        let t1 = T1()
	        func __safeDI_t2() -> T2 {
	            func __safeDI_t4Builder() -> T4 {
	                func __safeDI_t2Builder() -> T2 {
	                    let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
	                    func __safeDI_t6() -> T6 {
	                        func __safeDI_t5Builder() -> T5 {
	                            T5(t1: t1, t4Builder: t4Builder)
	                        }
	                        let t5Builder = Instantiator<T5>(__safeDI_t5Builder)
	                        return T6(t5Builder: t5Builder)
	                    }
	                    let t6: T6 = __safeDI_t6()
	                    return T2(t6: t6, t4Builder: t4Builder)
	                }
	                let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
	                return T4(t2Builder: t2Builder)
	            }
	            let t4Builder = Instantiator<T4>(__safeDI_t4Builder)
	            func __safeDI_t6() -> T6 {
	                func __safeDI_t5Builder() -> T5 {
	                    T5(t1: t1, t4Builder: t4Builder)
	                }
	                let t5Builder = Instantiator<T5>(__safeDI_t5Builder)
	                return T6(t5Builder: t5Builder)
	            }
	            let t6: T6 = __safeDI_t6()
	            return T2(t6: t6, t4Builder: t4Builder)
	        }
	        let t2: T2 = __safeDI_t2()
	        func __safeDI_t0Builder() -> T0 {
	            let t0Builder = Instantiator<T0>(__safeDI_t0Builder)
	            return T0(t0Builder: t0Builder)
	        }
	        let t0Builder = Instantiator<T0>(__safeDI_t0Builder)
	        self.init(t1: t1, t2: t2, t0Builder: t0Builder)
	    }
	}
	"""

	/// Growth shape a7f: `R` declares the builders of `memberCount` members, each with a `Detail` that receives the next
	/// member's builder and a `Step` that declares the next member's builder and its own.
	private static func loopOfMembersWithMates(memberCount: Int) -> String {
		var fixture = ""
		for index in 0..<memberCount {
			let next = (index + 1) % memberCount
			fixture += """
			@Instantiable
			public final class A\(index): Instantiable {
			    public init(detail: Detail\(index), stepBuilder: Instantiator<Step\(index)>) {
			        self.detail = detail
			        self.stepBuilder = stepBuilder
			    }

			    @Instantiated let detail: Detail\(index)
			    @Instantiated let stepBuilder: Instantiator<Step\(index)>
			}

			@Instantiable
			public final class Step\(index): Instantiable {
			    public init(a\(next)Builder: Instantiator<A\(next)>, a\(index)Builder: Instantiator<A\(index)>) {
			        self.a\(next)Builder = a\(next)Builder
			        self.a\(index)Builder = a\(index)Builder
			    }

			    @Instantiated let a\(next)Builder: Instantiator<A\(next)>
			    @Instantiated let a\(index)Builder: Instantiator<A\(index)>
			}

			@Instantiable
			public final class Detail\(index): Instantiable {
			    public init(a\(next)Builder: Instantiator<A\(next)>) {
			        self.a\(next)Builder = a\(next)Builder
			    }

			    @Received let a\(next)Builder: Instantiator<A\(next)>
			}


			"""
		}
		let members = (0..<memberCount).map { "a\($0)Builder" }
		fixture += """
		@Instantiable(isRoot: true)
		public final class R: Instantiable {
		    public init(\(members.enumerated().map { "\($1): Instantiator<A\($0)>" }.joined(separator: ", "))) {
		\(members.map { "        self.\($0) = \($0)" }.joined(separator: "\n"))
		    }

		\(members.enumerated().map { "    @Instantiated let \($1): Instantiator<A\($0)>" }.joined(separator: "\n"))
		}

		"""
		return fixture
	}

	private static let rowsReceivedFunctionOutOfSightFixture = """
	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(badge: Badge, screenBuilder: Instantiator<Screen>, panelBuilder: Instantiator<Panel>) {
			self.badge = badge
			self.screenBuilder = screenBuilder
			self.panelBuilder = panelBuilder
		}
		@Instantiated let badge: Badge
		@Instantiated let screenBuilder: Instantiator<Screen>
		@Instantiated let panelBuilder: Instantiator<Panel>
	}

	@Instantiable
	public final class Screen: Instantiable {
		public init(panelBuilder: Instantiator<Panel>, childBuilder: Instantiator<Child>) {
			self.panelBuilder = panelBuilder
			self.childBuilder = childBuilder
		}
		@Received let panelBuilder: Instantiator<Panel>
		@Instantiated let childBuilder: Instantiator<Child>
	}

	@Instantiable
	public final class Child: Instantiable {
		public init(screenBuilder: Instantiator<Screen>) {
			self.screenBuilder = screenBuilder
		}
		@Instantiated let screenBuilder: Instantiator<Screen>
	}

	@Instantiable
	public final class Panel: Instantiable {
		public init(screenBuilder: Instantiator<Screen>, rowBuilder: Instantiator<Row>, badge: Badge) {
			self.screenBuilder = screenBuilder
			self.rowBuilder = rowBuilder
			self.badge = badge
		}
		@Received let screenBuilder: Instantiator<Screen>
		@Instantiated let rowBuilder: Instantiator<Row>
		@Received let badge: Badge
	}

	@Instantiable
	public final class Row: Instantiable {
		public init(badge: Badge, screenBuilder: Instantiator<Screen>, panelBuilder: Instantiator<Panel>) {
			self.badge = badge
			self.screenBuilder = screenBuilder
			self.panelBuilder = panelBuilder
		}
		@Instantiated let badge: Badge
		@Instantiated let screenBuilder: Instantiator<Screen>
		@Instantiated let panelBuilder: Instantiator<Panel>
	}

	@Instantiable
	public final class Badge: Instantiable {
		public init() {}
	}
	"""

	private static let rowsReceivedFunctionOutOfSightText = """
	extension Root {
	    public convenience init() {
	        let badge = Badge()
	        func __safeDI_screenBuilder() -> Screen {
	            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	            let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
	            return Screen(panelBuilder: panelBuilder, childBuilder: childBuilder)
	        }
	        func __safeDI_childBuilder() -> Child {
	            let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
	            return Child(screenBuilder: screenBuilder)
	        }
	        let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
	        func __safeDI_panelBuilder(screenBuilder: Instantiator<Screen>, badge: Badge) -> Panel {
	            let rowBuilder = Instantiator<Row>(__safeDI_rowBuilder)
	            return Panel(screenBuilder: screenBuilder, rowBuilder: rowBuilder, badge: badge)
	        }
	        func __safeDI_rowBuilder() -> Row {
	            let badge = Badge()
	            let screenBuilder = Instantiator<Screen> {
	                __safeDI_screenBuilder_(badge: badge)
	            }
	            let panelBuilder = Instantiator<Panel> {
	                __safeDI_panelBuilder_received_(badge: badge)
	            }
	            return Row(badge: badge, screenBuilder: screenBuilder, panelBuilder: panelBuilder)
	        }
	        func __safeDI_screenBuilder_(badge: Badge) -> Screen {
	            let panelBuilder = Instantiator<Panel> {
	                __safeDI_panelBuilder_received_(badge: badge)
	            }
	            let childBuilder = Instantiator<Child> {
	                __safeDI_childBuilder_(badge: badge)
	            }
	            return Screen(panelBuilder: panelBuilder, childBuilder: childBuilder)
	        }
	        func __safeDI_childBuilder_(badge: Badge) -> Child {
	            let screenBuilder = Instantiator<Screen> {
	                __safeDI_screenBuilder_(badge: badge)
	            }
	            return Child(screenBuilder: screenBuilder)
	        }
	        func __safeDI_panelBuilder_received_(badge: Badge) -> Panel {
	            let screenBuilder = Instantiator<Screen> {
	                __safeDI_screenBuilder_(badge: badge)
	            }
	            return __safeDI_panelBuilder(screenBuilder: screenBuilder, badge: badge)
	        }
	        func __safeDI_panelBuilder_received() -> Panel {
	            let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
	            return __safeDI_panelBuilder(screenBuilder: screenBuilder, badge: badge)
	        }
	        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	        self.init(badge: badge, screenBuilder: screenBuilder, panelBuilder: panelBuilder)
	    }
	}
	"""

	/// 2.4.6's text of the root.
	private static let rowsReceivedFunctionOutOfSightTreeText = """
	extension Root {
	    public convenience init() {
	        let badge = Badge()
	        func __safeDI_screenBuilder() -> Screen {
	            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	            func __safeDI_childBuilder() -> Child {
	                let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
	                return Child(screenBuilder: screenBuilder)
	            }
	            let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
	            return Screen(panelBuilder: panelBuilder, childBuilder: childBuilder)
	        }
	        let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
	        func __safeDI_panelBuilder(screenBuilder: Instantiator<Screen>, badge: Badge) -> Panel {
	            func __safeDI_rowBuilder() -> Row {
	                let badge = Badge()
	                func __safeDI_screenBuilder() -> Screen {
	                    let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	                    func __safeDI_childBuilder() -> Child {
	                        let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
	                        return Child(screenBuilder: screenBuilder)
	                    }
	                    let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
	                    return Screen(panelBuilder: panelBuilder, childBuilder: childBuilder)
	                }
	                let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
	                func __safeDI_panelBuilder_received() -> Panel {
	                    let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
	                    return __safeDI_panelBuilder(screenBuilder: screenBuilder, badge: badge)
	                }
	                let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	                return Row(badge: badge, screenBuilder: screenBuilder, panelBuilder: panelBuilder)
	            }
	            let rowBuilder = Instantiator<Row>(__safeDI_rowBuilder)
	            return Panel(screenBuilder: screenBuilder, rowBuilder: rowBuilder, badge: badge)
	        }
	        func __safeDI_panelBuilder_received() -> Panel {
	            let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
	            return __safeDI_panelBuilder(screenBuilder: screenBuilder, badge: badge)
	        }
	        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	        self.init(badge: badge, screenBuilder: screenBuilder, panelBuilder: panelBuilder)
	    }
	}
	"""

	private static let otherPanelHandedToScreenFixture = """
	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
		public init(panelBuilder: Instantiator<Panel>, childBuilder: Instantiator<Child>, rowBuilder: Instantiator<Row>, otherPanelBuilder: Instantiator<Panel>, badge: Badge) {
			self.panelBuilder = panelBuilder
			self.childBuilder = childBuilder
			self.rowBuilder = rowBuilder
			self.otherPanelBuilder = otherPanelBuilder
			self.badge = badge
		}
		@Instantiated let panelBuilder: Instantiator<Panel>
		@Instantiated let childBuilder: Instantiator<Child>
		@Instantiated let rowBuilder: Instantiator<Row>
		@Instantiated let otherPanelBuilder: Instantiator<Panel>
		@Instantiated let badge: Badge
	}

	@Instantiable
	public final class Screen: Instantiable {
		public init(panelBuilder: Instantiator<Panel>, otherPanelBuilder: Instantiator<Panel>, badge: Badge) {
			self.panelBuilder = panelBuilder
			self.otherPanelBuilder = otherPanelBuilder
			self.badge = badge
		}
		@Instantiated let panelBuilder: Instantiator<Panel>
		@Received let otherPanelBuilder: Instantiator<Panel>
		@Instantiated let badge: Badge
	}

	@Instantiable
	public final class Child: Instantiable {
		public init(panelBuilder: Instantiator<Panel>) {
			self.panelBuilder = panelBuilder
		}
		@Instantiated let panelBuilder: Instantiator<Panel>
	}

	@Instantiable
	public final class Panel: Instantiable {
		public init(screenBuilder: Instantiator<Screen>, panelBuilder: Instantiator<Panel>, childBuilder: Instantiator<Child>, badge: Badge) {
			self.screenBuilder = screenBuilder
			self.panelBuilder = panelBuilder
			self.childBuilder = childBuilder
			self.badge = badge
		}
		@Instantiated let screenBuilder: Instantiator<Screen>
		@Received let panelBuilder: Instantiator<Panel>
		@Received let childBuilder: Instantiator<Child>
		@Received let badge: Badge
	}

	@Instantiable
	public final class Row: Instantiable {
		public init(childBuilder: Instantiator<Child>) {
			self.childBuilder = childBuilder
		}
		@Instantiated let childBuilder: Instantiator<Child>
	}

	@Instantiable
	public final class Badge: Instantiable {
		public init() {}
	}
	"""

	private static let otherPanelHandedToScreenText = """
	extension Root {
	    public convenience init() {
	        let badge = Badge()
	        func __safeDI_panelBuilder(childBuilder: Instantiator<Child>, badge: Badge, otherPanelBuilder: Instantiator<Panel>) -> Panel {
	            let panelBuilder = Instantiator<Panel> {
	                __safeDI_panelBuilder(childBuilder: childBuilder, badge: badge, otherPanelBuilder: otherPanelBuilder)
	            }
	            let screenBuilder = Instantiator<Screen> {
	                __safeDI_screenBuilder(otherPanelBuilder: otherPanelBuilder)
	            }
	            return Panel(screenBuilder: screenBuilder, panelBuilder: panelBuilder, childBuilder: childBuilder, badge: badge)
	        }
	        func __safeDI_screenBuilder(otherPanelBuilder: Instantiator<Panel>) -> Screen {
	            let badge = Badge()
	            func __safeDI_panelBuilder_received() -> Panel {
	                let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
	                return __safeDI_panelBuilder(childBuilder: childBuilder, badge: badge, otherPanelBuilder: otherPanelBuilder)
	            }
	            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	            return Screen(panelBuilder: panelBuilder, otherPanelBuilder: otherPanelBuilder, badge: badge)
	        }
	        func __safeDI_childBuilder() -> Child {
	            let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
	            let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder_received)
	            let panelBuilder = Instantiator<Panel> {
	                __safeDI_panelBuilder_(childBuilder: childBuilder, badge: badge, otherPanelBuilder: otherPanelBuilder)
	            }
	            return Child(panelBuilder: panelBuilder)
	        }
	        func __safeDI_panelBuilder_(childBuilder: Instantiator<Child>, badge: Badge, otherPanelBuilder: Instantiator<Panel>) -> Panel {
	            let panelBuilder = Instantiator<Panel> {
	                __safeDI_panelBuilder_(childBuilder: childBuilder, badge: badge, otherPanelBuilder: otherPanelBuilder)
	            }
	            let screenBuilder = Instantiator<Screen> {
	                __safeDI_screenBuilder(otherPanelBuilder: otherPanelBuilder)
	            }
	            return Panel(screenBuilder: screenBuilder, panelBuilder: panelBuilder, childBuilder: childBuilder, badge: badge)
	        }
	        func __safeDI_childBuilder_received() -> Child {
	            __safeDI_childBuilder()
	        }
	        func __safeDI_otherPanelBuilder(childBuilder: Instantiator<Child>, otherPanelBuilder: Instantiator<Panel>) -> Panel {
	            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received_)
	            let screenBuilder = Instantiator<Screen> {
	                __safeDI_screenBuilder(otherPanelBuilder: otherPanelBuilder)
	            }
	            return Panel(screenBuilder: screenBuilder, panelBuilder: panelBuilder, childBuilder: childBuilder, badge: badge)
	        }
	        func __safeDI_panelBuilder_received_() -> Panel {
	            let childBuilder = Instantiator<Child>(__safeDI_childBuilder_received)
	            let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder_received)
	            return __safeDI_panelBuilder(childBuilder: childBuilder, badge: badge, otherPanelBuilder: otherPanelBuilder)
	        }
	        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received_)
	        let childBuilder = Instantiator<Child>(__safeDI_childBuilder_received)
	        func __safeDI_otherPanelBuilder_received() -> Panel {
	            let childBuilder = Instantiator<Child>(__safeDI_childBuilder_received)
	            let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder_received)
	            return __safeDI_otherPanelBuilder(childBuilder: childBuilder, otherPanelBuilder: otherPanelBuilder)
	        }
	        let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder_received)
	        func __safeDI_childBuilder_() -> Child {
	            let childBuilder = Instantiator<Child>(__safeDI_childBuilder_)
	            let panelBuilder = Instantiator<Panel> {
	                __safeDI_panelBuilder_(childBuilder: childBuilder, badge: badge, otherPanelBuilder: otherPanelBuilder)
	            }
	            return Child(panelBuilder: panelBuilder)
	        }
	        func __safeDI_rowBuilder() -> Row {
	            let childBuilder = Instantiator<Child>(__safeDI_childBuilder_)
	            return Row(childBuilder: childBuilder)
	        }
	        let rowBuilder = Instantiator<Row>(__safeDI_rowBuilder)
	        self.init(panelBuilder: panelBuilder, childBuilder: childBuilder, rowBuilder: rowBuilder, otherPanelBuilder: otherPanelBuilder, badge: badge)
	    }
	}
	"""

	/// 2.4.6's text of the root.
	private static let otherPanelHandedToScreenTreeText = """
	extension Root {
	    public convenience init() {
	        let badge = Badge()
	        func __safeDI_panelBuilder(badge: Badge) -> Panel {
	            let panelBuilder = Instantiator<Panel> {
	                __safeDI_panelBuilder(badge: badge)
	            }
	            let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
	            let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder)
	            func __safeDI_screenBuilder() -> Screen {
	                let badge = Badge()
	                func __safeDI_panelBuilder_received() -> Panel {
	                    __safeDI_panelBuilder(badge: badge)
	                }
	                let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	                return Screen(panelBuilder: panelBuilder, otherPanelBuilder: otherPanelBuilder, badge: badge)
	            }
	            let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
	            return Panel(screenBuilder: screenBuilder, panelBuilder: panelBuilder, childBuilder: childBuilder, badge: badge)
	        }
	        func __safeDI_panelBuilder_received_() -> Panel {
	            __safeDI_panelBuilder(badge: badge)
	        }
	        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received_)
	        func __safeDI_childBuilder() -> Child {
	            let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
	            let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder)
	            func __safeDI_panelBuilder(badge: Badge) -> Panel {
	                let panelBuilder = Instantiator<Panel> {
	                    __safeDI_panelBuilder(badge: badge)
	                }
	                func __safeDI_screenBuilder() -> Screen {
	                    let badge = Badge()
	                    func __safeDI_panelBuilder_received() -> Panel {
	                        __safeDI_panelBuilder(badge: badge)
	                    }
	                    let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	                    return Screen(panelBuilder: panelBuilder, otherPanelBuilder: otherPanelBuilder, badge: badge)
	                }
	                let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
	                return Panel(screenBuilder: screenBuilder, panelBuilder: panelBuilder, childBuilder: childBuilder, badge: badge)
	            }
	            func __safeDI_panelBuilder_received() -> Panel {
	                __safeDI_panelBuilder(badge: badge)
	            }
	            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	            return Child(panelBuilder: panelBuilder)
	        }
	        let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
	        func __safeDI_otherPanelBuilder() -> Panel {
	            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received_)
	            let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
	            let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder)
	            func __safeDI_screenBuilder() -> Screen {
	                let badge = Badge()
	                func __safeDI_panelBuilder() -> Panel {
	                    let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
	                    let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
	                    return Panel(screenBuilder: screenBuilder, panelBuilder: panelBuilder, childBuilder: childBuilder, badge: badge)
	                }
	                let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
	                return Screen(panelBuilder: panelBuilder, otherPanelBuilder: otherPanelBuilder, badge: badge)
	            }
	            let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
	            return Panel(screenBuilder: screenBuilder, panelBuilder: panelBuilder, childBuilder: childBuilder, badge: badge)
	        }
	        let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder)
	        func __safeDI_rowBuilder() -> Row {
	            func __safeDI_childBuilder() -> Child {
	                let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
	                func __safeDI_panelBuilder(badge: Badge) -> Panel {
	                    let panelBuilder = Instantiator<Panel> {
	                        __safeDI_panelBuilder(badge: badge)
	                    }
	                    func __safeDI_screenBuilder() -> Screen {
	                        let badge = Badge()
	                        func __safeDI_panelBuilder_received() -> Panel {
	                            __safeDI_panelBuilder(badge: badge)
	                        }
	                        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	                        return Screen(panelBuilder: panelBuilder, otherPanelBuilder: otherPanelBuilder, badge: badge)
	                    }
	                    let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
	                    return Panel(screenBuilder: screenBuilder, panelBuilder: panelBuilder, childBuilder: childBuilder, badge: badge)
	                }
	                func __safeDI_panelBuilder_received() -> Panel {
	                    __safeDI_panelBuilder(badge: badge)
	                }
	                let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	                return Child(panelBuilder: panelBuilder)
	            }
	            let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
	            return Row(childBuilder: childBuilder)
	        }
	        let rowBuilder = Instantiator<Row>(__safeDI_rowBuilder)
	        self.init(panelBuilder: panelBuilder, childBuilder: childBuilder, rowBuilder: rowBuilder, otherPanelBuilder: otherPanelBuilder, badge: badge)
	    }
	}
	"""

	private static let mateOutsideBodysLoopsFixture = """
	@Instantiable(isRoot: true)
	public final class Root: Instantiable, Sendable {
		public init(menuBuilder: SendableInstantiator<Menu>, page: Page, pageBuilder: SendableInstantiator<Page>) {
			self.menuBuilder = menuBuilder
			self.page = page
			self.pageBuilder = pageBuilder
		}
		@Instantiated let menuBuilder: SendableInstantiator<Menu>
		@Instantiated let page: Page
		@Instantiated let pageBuilder: SendableInstantiator<Page>
	}

	@Instantiable
	public final class Panel: Instantiable, Sendable {
		public init(menuBuilder: SendableInstantiator<Menu>) {
			self.menuBuilder = menuBuilder
		}
		@Instantiated let menuBuilder: SendableInstantiator<Menu>
	}

	@Instantiable
	public final class Page: Instantiable, Sendable {
		public init(leaf: Leaf, menuBuilderAlias: SendableInstantiator<Menu>) {
			self.leaf = leaf
			self.menuBuilderAlias = menuBuilderAlias
		}
		@Instantiated let leaf: Leaf
		@Received(fulfilledByDependencyNamed: "menuBuilder", ofType: SendableInstantiator<Menu>.self) let menuBuilderAlias: SendableInstantiator<Menu>
	}

	@Instantiable
	public final class Leaf: Instantiable, Sendable {
		public init(leafBuilder: SendableInstantiator<Leaf>) {
			self.leafBuilder = leafBuilder
		}
		@Instantiated let leafBuilder: SendableInstantiator<Leaf>
	}

	@Instantiable
	public final class Menu: Instantiable, Sendable {
		public init(panelBuilder: SendableInstantiator<Panel>, pageBuilderAlias: SendableInstantiator<Page>) {
			self.panelBuilder = panelBuilder
			self.pageBuilderAlias = pageBuilderAlias
		}
		@Instantiated let panelBuilder: SendableInstantiator<Panel>
		@Received(fulfilledByDependencyNamed: "pageBuilder", ofType: SendableInstantiator<Page>.self) let pageBuilderAlias: SendableInstantiator<Page>
	}
	"""

	private static let mateOutsideBodysLoopsText = """
	extension Root {
	    public convenience init() {
	        @Sendable nonisolated func __safeDI_menuBuilder_received() -> Menu {
	            let pageBuilder = SendableInstantiator<Page>(__safeDI_pageBuilder_received)
	            return __safeDI_menuBuilder(pageBuilder: pageBuilder)
	        }
	        @Sendable nonisolated func __safeDI_menuBuilder(pageBuilder: SendableInstantiator<Page>) -> Menu {
	            let panelBuilder = SendableInstantiator<Panel>(__safeDI_panelBuilder)
	            let pageBuilderAlias: SendableInstantiator<Page> = pageBuilder // Declared as Menu.pageBuilderAlias
	            return Menu(panelBuilder: panelBuilder, pageBuilderAlias: pageBuilderAlias)
	        }
	        @Sendable nonisolated func __safeDI_panelBuilder() -> Panel {
	            let menuBuilder = SendableInstantiator<Menu>(__safeDI_menuBuilder_received)
	            return Panel(menuBuilder: menuBuilder)
	        }
	        @Sendable nonisolated func __safeDI_pageBuilder_received() -> Page {
	            let menuBuilder = SendableInstantiator<Menu>(__safeDI_menuBuilder_received)
	            return __safeDI_pageBuilder(menuBuilder: menuBuilder)
	        }
	        @Sendable nonisolated func __safeDI_pageBuilder(menuBuilder: SendableInstantiator<Menu>) -> Page {
	            let leaf: Leaf = __safeDI_leaf()
	            let menuBuilderAlias: SendableInstantiator<Menu> = menuBuilder // Declared as Page.menuBuilderAlias
	            return Page(leaf: leaf, menuBuilderAlias: menuBuilderAlias)
	        }
	        @Sendable nonisolated func __safeDI_leaf() -> Leaf {
	            let leafBuilder = SendableInstantiator<Leaf>(__safeDI_leaf)
	            return Leaf(leafBuilder: leafBuilder)
	        }
	        let menuBuilder = SendableInstantiator<Menu>(__safeDI_menuBuilder_received)
	        let pageBuilder = SendableInstantiator<Page>(__safeDI_pageBuilder_received)
	        func __safeDI_leaf_() -> Leaf {
	            let leafBuilder = SendableInstantiator<Leaf>(__safeDI_leaf)
	            return Leaf(leafBuilder: leafBuilder)
	        }
	        func __safeDI_page() -> Page {
	            let leaf: Leaf = __safeDI_leaf_()
	            let menuBuilderAlias: SendableInstantiator<Menu> = menuBuilder // Declared as Page.menuBuilderAlias
	            return Page(leaf: leaf, menuBuilderAlias: menuBuilderAlias)
	        }
	        let page: Page = __safeDI_page()
	        self.init(menuBuilder: menuBuilder, page: page, pageBuilder: pageBuilder)
	    }
	}
	"""

	private static let mateOutsideBodysLoopsTreeText = """
	extension Root {
	    public convenience init() {
	        @Sendable nonisolated func __safeDI_menuBuilder() -> Menu {
	            let pageBuilder = SendableInstantiator<Page>(__safeDI_pageBuilder)
	            @Sendable nonisolated func __safeDI_panelBuilder() -> Panel {
	                let menuBuilder = SendableInstantiator<Menu>(__safeDI_menuBuilder)
	                return Panel(menuBuilder: menuBuilder)
	            }
	            let panelBuilder = SendableInstantiator<Panel>(__safeDI_panelBuilder)
	            let pageBuilderAlias: SendableInstantiator<Page> = pageBuilder // Declared as Menu.pageBuilderAlias
	            return Menu(panelBuilder: panelBuilder, pageBuilderAlias: pageBuilderAlias)
	        }
	        let menuBuilder = SendableInstantiator<Menu>(__safeDI_menuBuilder)
	        @Sendable nonisolated func __safeDI_pageBuilder() -> Page {
	            let menuBuilder = SendableInstantiator<Menu>(__safeDI_menuBuilder)
	            func __safeDI_leaf() -> Leaf {
	                @Sendable nonisolated func __safeDI_leafBuilder() -> Leaf {
	                    let leafBuilder = SendableInstantiator<Leaf>(__safeDI_leafBuilder)
	                    return Leaf(leafBuilder: leafBuilder)
	                }
	                let leafBuilder = SendableInstantiator<Leaf>(__safeDI_leafBuilder)
	                return Leaf(leafBuilder: leafBuilder)
	            }
	            let leaf: Leaf = __safeDI_leaf()
	            let menuBuilderAlias: SendableInstantiator<Menu> = menuBuilder // Declared as Page.menuBuilderAlias
	            return Page(leaf: leaf, menuBuilderAlias: menuBuilderAlias)
	        }
	        let pageBuilder = SendableInstantiator<Page>(__safeDI_pageBuilder)
	        func __safeDI_page() -> Page {
	            func __safeDI_leaf() -> Leaf {
	                @Sendable nonisolated func __safeDI_leafBuilder() -> Leaf {
	                    let leafBuilder = SendableInstantiator<Leaf>(__safeDI_leafBuilder)
	                    return Leaf(leafBuilder: leafBuilder)
	                }
	                let leafBuilder = SendableInstantiator<Leaf>(__safeDI_leafBuilder)
	                return Leaf(leafBuilder: leafBuilder)
	            }
	            let leaf: Leaf = __safeDI_leaf()
	            let menuBuilderAlias: SendableInstantiator<Menu> = menuBuilder // Declared as Page.menuBuilderAlias
	            return Page(leaf: leaf, menuBuilderAlias: menuBuilderAlias)
	        }
	        let page: Page = __safeDI_page()
	        self.init(menuBuilder: menuBuilder, page: page, pageBuilder: pageBuilder)
	    }
	}
	"""

	/// A root whose `anyT2Builder` and `t0Builder` are a loop of builders, with the `T2`, `T3`, `T1` cycle beneath
	/// `anyT2Builder` reading `t0Builder`, and a `Mid` beneath `t0Builder` that declares `t0Builder` again.
	private static let mateMadeAgainInClosersBodyFixture = """
	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(anyT2Builder: ErasedInstantiator<(), AnyT2>, t0Builder: Instantiator<T0>, mid: Instantiator<Mid>) {
	        self.mid = mid
	        self.anyT2Builder = anyT2Builder
	        self.t0Builder = t0Builder
	    }
	    @Instantiated(fulfilledByType: "T2", erasedToConcreteExistential: true) let anyT2Builder: ErasedInstantiator<(), AnyT2>
	    @Instantiated let t0Builder: Instantiator<T0>
	    @Instantiated let mid: Instantiator<Mid>
	}

	@Instantiable
	public final class T0: Instantiable {
	    public init(anyT2Builder: ErasedInstantiator<(), AnyT2>?, midBuilder: Instantiator<Mid>) {
	        self.anyT2Builder = anyT2Builder
	        self.midBuilder = midBuilder
	    }
	    @Received(onlyIfAvailable: true) let anyT2Builder: ErasedInstantiator<(), AnyT2>?
	    @Instantiated let midBuilder: Instantiator<Mid>
	}

	@Instantiable
	public final class T1: Instantiable {
	    public init(t2Builder: Instantiator<T2>, t1Builder: Instantiator<T3>) {
	        self.t2Builder = t2Builder
	        self.t1Builder = t1Builder
	    }
	    @Instantiated let t2Builder: Instantiator<T2>
	    @Instantiated let t1Builder: Instantiator<T3>
	}

	@Instantiable
	public final class T2: Instantiable {
	    public init(t3: T3, t0Builder: Instantiator<T0>?) {
	        self.t3 = t3
	        self.t0Builder = t0Builder
	    }
	    @Instantiated let t3: T3
	    @Received(onlyIfAvailable: true) let t0Builder: Instantiator<T0>?
	}

	public final class AnyT2 {
	    public init(_ value: T2) { self.value = value }
	    public let value: T2
	}

	@Instantiable
	public final class T3: Instantiable {
	    public init(t1Builder: Instantiator<T1>, t0Builder: Instantiator<T0>?) {
	        self.t1Builder = t1Builder
	        self.t0Builder = t0Builder
	    }
	    @Instantiated let t1Builder: Instantiator<T1>
	    @Received(onlyIfAvailable: true) let t0Builder: Instantiator<T0>?
	}

	@Instantiable
	public final class Mid: Instantiable {
	    public init(t0Builder: Instantiator<T0>, t3: T3) { self.t0Builder = t0Builder; self.t3 = t3 }
	    @Instantiated let t0Builder: Instantiator<T0>
	    @Instantiated let t3: T3
	}
	"""

	private static let mateMadeAgainInClosersBodyText = """
	extension Root {
	    public convenience init() {
	        func __safeDI_anyT2Builder(t0Builder: Instantiator<T0>?) -> T2 {
	            let t3: T3 = __safeDI_t3(t0Builder: t0Builder)
	            return T2(t3: t3, t0Builder: t0Builder)
	        }
	        func __safeDI_t3(t0Builder: Instantiator<T0>?) -> T3 {
	            let t1Builder = Instantiator<T1> {
	                __safeDI_t1Builder(t0Builder: t0Builder)
	            }
	            return T3(t1Builder: t1Builder, t0Builder: t0Builder)
	        }
	        func __safeDI_t1Builder(t0Builder: Instantiator<T0>?) -> T1 {
	            let t2Builder = Instantiator<T2> {
	                __safeDI_anyT2Builder(t0Builder: t0Builder)
	            }
	            let t1Builder = Instantiator<T3> {
	                __safeDI_t3(t0Builder: t0Builder)
	            }
	            return T1(t2Builder: t2Builder, t1Builder: t1Builder)
	        }
	        func __safeDI_anyT2Builder_received() -> T2 {
	            let t0Builder = Instantiator<T0>(__safeDI_t0Builder_received)
	            return __safeDI_anyT2Builder(t0Builder: t0Builder)
	        }
	        func __safeDI_t0Builder_received() -> T0 {
	            let anyT2Builder = ErasedInstantiator<(), AnyT2> {
	                AnyT2(__safeDI_anyT2Builder_received())
	            }
	            return __safeDI_t0Builder(anyT2Builder: anyT2Builder)
	        }
	        func __safeDI_t0Builder(anyT2Builder: ErasedInstantiator<(), AnyT2>) -> T0 {
	            let midBuilder = Instantiator<Mid>(__safeDI_midBuilder)
	            return T0(anyT2Builder: anyT2Builder, midBuilder: midBuilder)
	        }
	        func __safeDI_midBuilder() -> Mid {
	            let t0Builder = Instantiator<T0>(__safeDI_t0Builder_received)
	            let t3: T3 = __safeDI_t3(t0Builder: t0Builder)
	            return Mid(t0Builder: t0Builder, t3: t3)
	        }
	        let anyT2Builder = ErasedInstantiator<(), AnyT2> {
	            AnyT2(__safeDI_anyT2Builder_received())
	        }
	        let t0Builder = Instantiator<T0>(__safeDI_t0Builder_received)
	        func __safeDI_t0Builder_(anyT2Builder: ErasedInstantiator<(), AnyT2>?) -> T0 {
	            let midBuilder = Instantiator<Mid>(__safeDI_midBuilder)
	            return T0(anyT2Builder: anyT2Builder, midBuilder: midBuilder)
	        }
	        func __safeDI_mid() -> Mid {
	            let t0Builder = Instantiator<T0> {
	                __safeDI_t0Builder_(anyT2Builder: anyT2Builder)
	            }
	            let t3: T3 = __safeDI_t3(t0Builder: t0Builder)
	            return Mid(t0Builder: t0Builder, t3: t3)
	        }
	        let mid = Instantiator<Mid>(__safeDI_mid)
	        self.init(anyT2Builder: anyT2Builder, t0Builder: t0Builder, mid: mid)
	    }
	}
	"""

	/// 2.4.5's text of the root.
	private static let mateMadeAgainInClosersBodyTreeText = """
	extension Root {
	    public convenience init() {
	        func __safeDI_anyT2Builder() -> T2 {
	            let t0Builder = Instantiator<T0>(__safeDI_t0Builder)
	            func __safeDI_t3() -> T3 {
	                func __safeDI_t1Builder() -> T1 {
	                    func __safeDI_t2Builder() -> T2 {
	                        let t3: T3 = __safeDI_t3()
	                        return T2(t3: t3, t0Builder: t0Builder)
	                    }
	                    let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
	                    func __safeDI_t1Builder_T3() -> T3 {
	                        let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	                        return T3(t1Builder: t1Builder, t0Builder: t0Builder)
	                    }
	                    let t1Builder = Instantiator<T3>(__safeDI_t1Builder_T3)
	                    return T1(t2Builder: t2Builder, t1Builder: t1Builder)
	                }
	                let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	                return T3(t1Builder: t1Builder, t0Builder: t0Builder)
	            }
	            let t3: T3 = __safeDI_t3()
	            return T2(t3: t3, t0Builder: t0Builder)
	        }
	        let anyT2Builder = ErasedInstantiator<(), AnyT2> {
	            AnyT2(__safeDI_anyT2Builder())
	        }
	        func __safeDI_t0Builder() -> T0 {
	            let anyT2Builder = ErasedInstantiator<(), AnyT2> {
	                AnyT2(__safeDI_anyT2Builder())
	            }
	            func __safeDI_midBuilder() -> Mid {
	                let t0Builder = Instantiator<T0>(__safeDI_t0Builder)
	                func __safeDI_t3() -> T3 {
	                    func __safeDI_t1Builder() -> T1 {
	                        func __safeDI_t2Builder() -> T2 {
	                            let t3: T3 = __safeDI_t3()
	                            return T2(t3: t3, t0Builder: t0Builder)
	                        }
	                        let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
	                        func __safeDI_t1Builder_T3() -> T3 {
	                            let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	                            return T3(t1Builder: t1Builder, t0Builder: t0Builder)
	                        }
	                        let t1Builder = Instantiator<T3>(__safeDI_t1Builder_T3)
	                        return T1(t2Builder: t2Builder, t1Builder: t1Builder)
	                    }
	                    let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	                    return T3(t1Builder: t1Builder, t0Builder: t0Builder)
	                }
	                let t3: T3 = __safeDI_t3()
	                return Mid(t0Builder: t0Builder, t3: t3)
	            }
	            let midBuilder = Instantiator<Mid>(__safeDI_midBuilder)
	            return T0(anyT2Builder: anyT2Builder, midBuilder: midBuilder)
	        }
	        let t0Builder = Instantiator<T0>(__safeDI_t0Builder)
	        func __safeDI_mid() -> Mid {
	            func __safeDI_t0Builder() -> T0 {
	                func __safeDI_midBuilder() -> Mid {
	                    let t0Builder = Instantiator<T0>(__safeDI_t0Builder)
	                    func __safeDI_t3() -> T3 {
	                        func __safeDI_t1Builder() -> T1 {
	                            func __safeDI_t2Builder() -> T2 {
	                                let t3: T3 = __safeDI_t3()
	                                return T2(t3: t3, t0Builder: t0Builder)
	                            }
	                            let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
	                            func __safeDI_t1Builder_T3() -> T3 {
	                                let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	                                return T3(t1Builder: t1Builder, t0Builder: t0Builder)
	                            }
	                            let t1Builder = Instantiator<T3>(__safeDI_t1Builder_T3)
	                            return T1(t2Builder: t2Builder, t1Builder: t1Builder)
	                        }
	                        let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	                        return T3(t1Builder: t1Builder, t0Builder: t0Builder)
	                    }
	                    let t3: T3 = __safeDI_t3()
	                    return Mid(t0Builder: t0Builder, t3: t3)
	                }
	                let midBuilder = Instantiator<Mid>(__safeDI_midBuilder)
	                return T0(anyT2Builder: anyT2Builder, midBuilder: midBuilder)
	            }
	            let t0Builder = Instantiator<T0>(__safeDI_t0Builder)
	            func __safeDI_t3() -> T3 {
	                func __safeDI_t1Builder() -> T1 {
	                    func __safeDI_t2Builder() -> T2 {
	                        let t3: T3 = __safeDI_t3()
	                        return T2(t3: t3, t0Builder: t0Builder)
	                    }
	                    let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
	                    func __safeDI_t1Builder_T3() -> T3 {
	                        let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	                        return T3(t1Builder: t1Builder, t0Builder: t0Builder)
	                    }
	                    let t1Builder = Instantiator<T3>(__safeDI_t1Builder_T3)
	                    return T1(t2Builder: t2Builder, t1Builder: t1Builder)
	                }
	                let t1Builder = Instantiator<T1>(__safeDI_t1Builder)
	                return T3(t1Builder: t1Builder, t0Builder: t0Builder)
	            }
	            let t3: T3 = __safeDI_t3()
	            return Mid(t0Builder: t0Builder, t3: t3)
	        }
	        let mid = Instantiator<Mid>(__safeDI_mid)
	        self.init(anyT2Builder: anyT2Builder, t0Builder: t0Builder, mid: mid)
	    }
	}
	"""

	private static let rowsChildBuilderHandedToScreenFixture = """
	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(panelBuilder: Instantiator<Panel>, childBuilder: Instantiator<Child>, rowBuilder: Instantiator<Row>, otherPanelBuilder: Instantiator<Panel>, badge: Badge) { self.panelBuilder = panelBuilder; self.childBuilder = childBuilder; self.rowBuilder = rowBuilder; self.otherPanelBuilder = otherPanelBuilder; self.badge = badge }
	    @Instantiated let panelBuilder: Instantiator<Panel>
	    @Instantiated let childBuilder: Instantiator<Child>
	    @Instantiated let rowBuilder: Instantiator<Row>
	    @Instantiated let otherPanelBuilder: Instantiator<Panel>
	    @Instantiated let badge: Badge
	}
	@Instantiable
	public final class Screen: Instantiable {
	    public init(panelBuilder: Instantiator<Panel>, otherPanelBuilder: Instantiator<Panel>) { self.panelBuilder = panelBuilder; self.otherPanelBuilder = otherPanelBuilder }
	    @Instantiated let panelBuilder: Instantiator<Panel>
	    @Received let otherPanelBuilder: Instantiator<Panel>
	}
	@Instantiable
	public final class Child: Instantiable {
	    public init(badge: Badge) { self.badge = badge }
	    @Received let badge: Badge
	}
	@Instantiable
	public final class Panel: Instantiable {
	    public init(screenBuilder: Instantiator<Screen>, panelBuilder: Instantiator<Panel>, childBuilder: Instantiator<Child>) { self.screenBuilder = screenBuilder; self.panelBuilder = panelBuilder; self.childBuilder = childBuilder }
	    @Instantiated let screenBuilder: Instantiator<Screen>
	    @Received let panelBuilder: Instantiator<Panel>
	    @Received let childBuilder: Instantiator<Child>
	}
	@Instantiable
	public final class Row: Instantiable {
	    public init(badge: Badge, childBuilder: Instantiator<Child>, panelBuilder: Instantiator<Panel>) { self.badge = badge; self.childBuilder = childBuilder; self.panelBuilder = panelBuilder }
	    @Instantiated let badge: Badge
	    @Instantiated let childBuilder: Instantiator<Child>
	    @Instantiated let panelBuilder: Instantiator<Panel>
	}
	@Instantiable
	public final class Badge: Instantiable {
	    public init() {  }
	}
	"""

	private static let rowsChildBuilderHandedToScreenText = """
	extension Root {
	    public convenience init() {
	        let badge = Badge()
	        func __safeDI_childBuilder(badge: Badge) -> Child {
	            Child(badge: badge)
	        }
	        let childBuilder = Instantiator<Child> {
	            __safeDI_childBuilder(badge: badge)
	        }
	        func __safeDI_panelBuilder(childBuilder: Instantiator<Child>, otherPanelBuilder: Instantiator<Panel>) -> Panel {
	            let panelBuilder = Instantiator<Panel> {
	                __safeDI_panelBuilder(childBuilder: childBuilder, otherPanelBuilder: otherPanelBuilder)
	            }
	            let screenBuilder = Instantiator<Screen> {
	                __safeDI_screenBuilder(otherPanelBuilder: otherPanelBuilder, childBuilder: childBuilder)
	            }
	            return Panel(screenBuilder: screenBuilder, panelBuilder: panelBuilder, childBuilder: childBuilder)
	        }
	        func __safeDI_screenBuilder(otherPanelBuilder: Instantiator<Panel>, childBuilder: Instantiator<Child>) -> Screen {
	            func __safeDI_panelBuilder_received() -> Panel {
	                let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder_received)
	                return __safeDI_panelBuilder(childBuilder: childBuilder, otherPanelBuilder: otherPanelBuilder)
	            }
	            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	            return Screen(panelBuilder: panelBuilder, otherPanelBuilder: otherPanelBuilder)
	        }
	        func __safeDI_otherPanelBuilder(otherPanelBuilder: Instantiator<Panel>) -> Panel {
	            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	            let screenBuilder = Instantiator<Screen> {
	                __safeDI_screenBuilder(otherPanelBuilder: otherPanelBuilder, childBuilder: childBuilder)
	            }
	            return Panel(screenBuilder: screenBuilder, panelBuilder: panelBuilder, childBuilder: childBuilder)
	        }
	        func __safeDI_panelBuilder_received() -> Panel {
	            let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder_received)
	            return __safeDI_panelBuilder(childBuilder: childBuilder, otherPanelBuilder: otherPanelBuilder)
	        }
	        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	        func __safeDI_otherPanelBuilder_received() -> Panel {
	            let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder_received)
	            return __safeDI_otherPanelBuilder(otherPanelBuilder: otherPanelBuilder)
	        }
	        let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder_received)
	        func __safeDI_panelBuilder_(childBuilder: Instantiator<Child>, otherPanelBuilder: Instantiator<Panel>) -> Panel {
	            let panelBuilder = Instantiator<Panel> {
	                __safeDI_panelBuilder_(childBuilder: childBuilder, otherPanelBuilder: otherPanelBuilder)
	            }
	            let screenBuilder = Instantiator<Screen> {
	                __safeDI_screenBuilder(otherPanelBuilder: otherPanelBuilder, childBuilder: childBuilder)
	            }
	            return Panel(screenBuilder: screenBuilder, panelBuilder: panelBuilder, childBuilder: childBuilder)
	        }
	        func __safeDI_rowBuilder() -> Row {
	            let badge = Badge()
	            let childBuilder = Instantiator<Child> {
	                __safeDI_childBuilder(badge: badge)
	            }
	            let panelBuilder = Instantiator<Panel> {
	                __safeDI_panelBuilder_(childBuilder: childBuilder, otherPanelBuilder: otherPanelBuilder)
	            }
	            return Row(badge: badge, childBuilder: childBuilder, panelBuilder: panelBuilder)
	        }
	        let rowBuilder = Instantiator<Row>(__safeDI_rowBuilder)
	        self.init(panelBuilder: panelBuilder, childBuilder: childBuilder, rowBuilder: rowBuilder, otherPanelBuilder: otherPanelBuilder, badge: badge)
	    }
	}
	"""

	private static let rowsChildBuilderHandedToScreenTreeText = """
	extension Root {
	    public convenience init() {
	        let badge = Badge()
	        func __safeDI_childBuilder(badge: Badge) -> Child {
	            Child(badge: badge)
	        }
	        let childBuilder = Instantiator<Child> {
	            __safeDI_childBuilder(badge: badge)
	        }
	        func __safeDI_panelBuilder() -> Panel {
	            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
	            let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder)
	            let screenBuilder = Instantiator<Screen> {
	                __safeDI_screenBuilder(otherPanelBuilder: otherPanelBuilder)
	            }
	            return Panel(screenBuilder: screenBuilder, panelBuilder: panelBuilder, childBuilder: childBuilder)
	        }
	        func __safeDI_screenBuilder(otherPanelBuilder: Instantiator<Panel>) -> Screen {
	            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
	            return Screen(panelBuilder: panelBuilder, otherPanelBuilder: otherPanelBuilder)
	        }
	        func __safeDI_otherPanelBuilder() -> Panel {
	            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
	            let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder)
	            let screenBuilder = Instantiator<Screen> {
	                __safeDI_screenBuilder_(otherPanelBuilder: otherPanelBuilder, childBuilder: childBuilder)
	            }
	            return Panel(screenBuilder: screenBuilder, panelBuilder: panelBuilder, childBuilder: childBuilder)
	        }
	        func __safeDI_screenBuilder_(otherPanelBuilder: Instantiator<Panel>, childBuilder: Instantiator<Child>) -> Screen {
	            let panelBuilder = Instantiator<Panel> {
	                __safeDI_panelBuilder_(childBuilder: childBuilder, otherPanelBuilder: otherPanelBuilder)
	            }
	            return Screen(panelBuilder: panelBuilder, otherPanelBuilder: otherPanelBuilder)
	        }
	        func __safeDI_panelBuilder_(childBuilder: Instantiator<Child>, otherPanelBuilder: Instantiator<Panel>) -> Panel {
	            let panelBuilder = Instantiator<Panel> {
	                __safeDI_panelBuilder_(childBuilder: childBuilder, otherPanelBuilder: otherPanelBuilder)
	            }
	            let screenBuilder = Instantiator<Screen> {
	                __safeDI_screenBuilder_(otherPanelBuilder: otherPanelBuilder, childBuilder: childBuilder)
	            }
	            return Panel(screenBuilder: screenBuilder, panelBuilder: panelBuilder, childBuilder: childBuilder)
	        }
	        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
	        let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder)
	        func __safeDI_rowBuilder() -> Row {
	            let badge = Badge()
	            let childBuilder = Instantiator<Child> {
	                __safeDI_childBuilder(badge: badge)
	            }
	            let panelBuilder = Instantiator<Panel> {
	                __safeDI_panelBuilder_(childBuilder: childBuilder, otherPanelBuilder: otherPanelBuilder)
	            }
	            return Row(badge: badge, childBuilder: childBuilder, panelBuilder: panelBuilder)
	        }
	        let rowBuilder = Instantiator<Row>(__safeDI_rowBuilder)
	        self.init(panelBuilder: panelBuilder, childBuilder: childBuilder, rowBuilder: rowBuilder, otherPanelBuilder: otherPanelBuilder, badge: badge)
	    }
	}
	"""

	private static let childMadeAgainBeneathRowsBadgeFixture = """
	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(panelBuilder: Instantiator<Panel>, childBuilder: Instantiator<Child>, rowBuilder: Instantiator<Row>, otherPanelBuilder: Instantiator<Panel>, badge: Badge) { self.panelBuilder = panelBuilder; self.childBuilder = childBuilder; self.rowBuilder = rowBuilder; self.otherPanelBuilder = otherPanelBuilder; self.badge = badge }
	    @Instantiated let panelBuilder: Instantiator<Panel>
	    @Instantiated let childBuilder: Instantiator<Child>
	    @Instantiated let rowBuilder: Instantiator<Row>
	    @Instantiated let otherPanelBuilder: Instantiator<Panel>
	    @Instantiated let badge: Badge
	}
	@Instantiable
	public final class Screen: Instantiable {
	    public init(panelBuilder: Instantiator<Panel>, otherPanelBuilder: Instantiator<Panel>, badge: Badge) { self.panelBuilder = panelBuilder; self.otherPanelBuilder = otherPanelBuilder; self.badge = badge }
	    @Instantiated let panelBuilder: Instantiator<Panel>
	    @Received let otherPanelBuilder: Instantiator<Panel>
	    @Instantiated let badge: Badge
	}
	@Instantiable
	public final class Child: Instantiable {
	    public init(badge: Badge, panelBuilder: Instantiator<Panel>) { self.badge = badge; self.panelBuilder = panelBuilder }
	    @Received let badge: Badge
	    @Instantiated let panelBuilder: Instantiator<Panel>
	}
	@Instantiable
	public final class Panel: Instantiable {
	    public init(screenBuilder: Instantiator<Screen>, panelBuilder: Instantiator<Panel>, childBuilder: Instantiator<Child>, badge: Badge) { self.screenBuilder = screenBuilder; self.panelBuilder = panelBuilder; self.childBuilder = childBuilder; self.badge = badge }
	    @Instantiated let screenBuilder: Instantiator<Screen>
	    @Received let panelBuilder: Instantiator<Panel>
	    @Received let childBuilder: Instantiator<Child>
	    @Received let badge: Badge
	}
	@Instantiable
	public final class Row: Instantiable {
	    public init(badge: Badge, childBuilder: Instantiator<Child>, panelBuilder: Instantiator<Panel>) { self.badge = badge; self.childBuilder = childBuilder; self.panelBuilder = panelBuilder }
	    @Instantiated let badge: Badge
	    @Instantiated let childBuilder: Instantiator<Child>
	    @Instantiated let panelBuilder: Instantiator<Panel>
	}
	@Instantiable
	public final class Badge: Instantiable {
	    public init() {  }
	}
	"""

	private static let otherPanelMadeAgainBeneathRowsBadgeFixture = """
	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(panelBuilder: Instantiator<Panel>, childBuilder: Instantiator<Child>, rowBuilder: Instantiator<Row>, otherPanelBuilder: Instantiator<Panel>, badge: Badge) { self.panelBuilder = panelBuilder; self.childBuilder = childBuilder; self.rowBuilder = rowBuilder; self.otherPanelBuilder = otherPanelBuilder; self.badge = badge }
	    @Instantiated let panelBuilder: Instantiator<Panel>
	    @Instantiated let childBuilder: Instantiator<Child>
	    @Instantiated let rowBuilder: Instantiator<Row>
	    @Instantiated let otherPanelBuilder: Instantiator<Panel>
	    @Instantiated let badge: Badge
	}
	@Instantiable
	public final class Screen: Instantiable {
	    public init(otherPanelBuilder: Instantiator<Panel>, panelBuilder: Instantiator<Panel>) { self.otherPanelBuilder = otherPanelBuilder; self.panelBuilder = panelBuilder }
	    @Received let otherPanelBuilder: Instantiator<Panel>
	    @Instantiated let panelBuilder: Instantiator<Panel>
	}
	@Instantiable
	public final class Child: Instantiable {
	    public init(otherPanelBuilder: Instantiator<Panel>) { self.otherPanelBuilder = otherPanelBuilder }
	    @Instantiated let otherPanelBuilder: Instantiator<Panel>
	}
	@Instantiable
	public final class Panel: Instantiable {
	    public init(screenBuilder: Instantiator<Screen>, panelBuilder: Instantiator<Panel>, badge: Badge) { self.screenBuilder = screenBuilder; self.panelBuilder = panelBuilder; self.badge = badge }
	    @Instantiated let screenBuilder: Instantiator<Screen>
	    @Received let panelBuilder: Instantiator<Panel>
	    @Received let badge: Badge
	}
	@Instantiable
	public final class Row: Instantiable {
	    public init(badge: Badge, panelBuilder: Instantiator<Panel>) { self.badge = badge; self.panelBuilder = panelBuilder }
	    @Instantiated let badge: Badge
	    @Instantiated let panelBuilder: Instantiator<Panel>
	}
	@Instantiable
	public final class Badge: Instantiable {
	    public init() {  }
	}
	"""

	private static let childBuilderBeneathRowsBadgeFixture = """
	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(badge: Badge, panelBuilder: Instantiator<Panel>, otherPanelBuilder: Instantiator<Panel>, childBuilder: Instantiator<Child>, rowBuilder: Instantiator<Row>) { self.badge = badge; self.panelBuilder = panelBuilder; self.otherPanelBuilder = otherPanelBuilder; self.childBuilder = childBuilder; self.rowBuilder = rowBuilder }
	    @Instantiated let badge: Badge
	    @Instantiated let panelBuilder: Instantiator<Panel>
	    @Instantiated let otherPanelBuilder: Instantiator<Panel>
	    @Instantiated let childBuilder: Instantiator<Child>
	    @Instantiated let rowBuilder: Instantiator<Row>
	}
	@Instantiable
	public final class Screen: Instantiable {
	    public init(panelBuilder: Instantiator<Panel>) { self.panelBuilder = panelBuilder }
	    @Instantiated let panelBuilder: Instantiator<Panel>
	}
	@Instantiable
	public final class Child: Instantiable {
	    public init(badge: Badge) { self.badge = badge }
	    @Received let badge: Badge
	}
	@Instantiable
	public final class Panel: Instantiable {
	    public init(screenBuilder: Instantiator<Screen>, otherPanelBuilder: Instantiator<Panel>, panelBuilder: Instantiator<Panel>, childBuilder: Instantiator<Child>) { self.screenBuilder = screenBuilder; self.otherPanelBuilder = otherPanelBuilder; self.panelBuilder = panelBuilder; self.childBuilder = childBuilder }
	    @Instantiated let screenBuilder: Instantiator<Screen>
	    @Received let otherPanelBuilder: Instantiator<Panel>
	    @Received let panelBuilder: Instantiator<Panel>
	    @Received let childBuilder: Instantiator<Child>
	}
	@Instantiable
	public final class Row: Instantiable {
	    public init(badge: Badge, childBuilder: Instantiator<Child>, screenBuilder: Instantiator<Screen>) { self.badge = badge; self.childBuilder = childBuilder; self.screenBuilder = screenBuilder }
	    @Instantiated let badge: Badge
	    @Instantiated let childBuilder: Instantiator<Child>
	    @Instantiated let screenBuilder: Instantiator<Screen>
	}
	@Instantiable
	public final class Badge: Instantiable {
	    public init() {}
	}
	"""

	private static let childBuilderBeneathRowsBadgeText = """
	extension Root {
	    public convenience init() {
	        let badge = Badge()
	        func __safeDI_childBuilder(badge: Badge) -> Child {
	            Child(badge: badge)
	        }
	        let childBuilder = Instantiator<Child> {
	            __safeDI_childBuilder(badge: badge)
	        }
	        func __safeDI_panelBuilder(otherPanelBuilder: Instantiator<Panel>, childBuilder: Instantiator<Child>) -> Panel {
	            let panelBuilder = Instantiator<Panel> {
	                __safeDI_panelBuilder(otherPanelBuilder: otherPanelBuilder, childBuilder: childBuilder)
	            }
	            let screenBuilder = Instantiator<Screen> {
	                __safeDI_screenBuilder(childBuilder: childBuilder)
	            }
	            return Panel(screenBuilder: screenBuilder, otherPanelBuilder: otherPanelBuilder, panelBuilder: panelBuilder, childBuilder: childBuilder)
	        }
	        func __safeDI_screenBuilder(childBuilder: Instantiator<Child>) -> Screen {
	            func __safeDI_panelBuilder_received() -> Panel {
	                let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder_received)
	                return __safeDI_panelBuilder(otherPanelBuilder: otherPanelBuilder, childBuilder: childBuilder)
	            }
	            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	            return Screen(panelBuilder: panelBuilder)
	        }
	        func __safeDI_otherPanelBuilder(otherPanelBuilder: Instantiator<Panel>) -> Panel {
	            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	            let screenBuilder = Instantiator<Screen> {
	                __safeDI_screenBuilder(childBuilder: childBuilder)
	            }
	            return Panel(screenBuilder: screenBuilder, otherPanelBuilder: otherPanelBuilder, panelBuilder: panelBuilder, childBuilder: childBuilder)
	        }
	        func __safeDI_panelBuilder_received() -> Panel {
	            let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder_received)
	            return __safeDI_panelBuilder(otherPanelBuilder: otherPanelBuilder, childBuilder: childBuilder)
	        }
	        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	        func __safeDI_otherPanelBuilder_received() -> Panel {
	            let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder_received)
	            return __safeDI_otherPanelBuilder(otherPanelBuilder: otherPanelBuilder)
	        }
	        let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder_received)
	        func __safeDI_rowBuilder() -> Row {
	            let badge = Badge()
	            let childBuilder = Instantiator<Child> {
	                __safeDI_childBuilder(badge: badge)
	            }
	            let screenBuilder = Instantiator<Screen> {
	                __safeDI_screenBuilder(childBuilder: childBuilder)
	            }
	            return Row(badge: badge, childBuilder: childBuilder, screenBuilder: screenBuilder)
	        }
	        let rowBuilder = Instantiator<Row>(__safeDI_rowBuilder)
	        self.init(badge: badge, panelBuilder: panelBuilder, otherPanelBuilder: otherPanelBuilder, childBuilder: childBuilder, rowBuilder: rowBuilder)
	    }
	}
	"""

	private static let childBuilderBeneathRowsBadgeTreeText = """
	extension Root {
	    public convenience init() {
	        let badge = Badge()
	        func __safeDI_childBuilder(badge: Badge) -> Child {
	            Child(badge: badge)
	        }
	        let childBuilder = Instantiator<Child> {
	            __safeDI_childBuilder(badge: badge)
	        }
	        func __safeDI_panelBuilder() -> Panel {
	            let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder)
	            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
	            let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
	            return Panel(screenBuilder: screenBuilder, otherPanelBuilder: otherPanelBuilder, panelBuilder: panelBuilder, childBuilder: childBuilder)
	        }
	        func __safeDI_screenBuilder() -> Screen {
	            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
	            return Screen(panelBuilder: panelBuilder)
	        }
	        func __safeDI_otherPanelBuilder() -> Panel {
	            let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder)
	            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
	            let screenBuilder = Instantiator<Screen> {
	                __safeDI_screenBuilder_(otherPanelBuilder: otherPanelBuilder, childBuilder: childBuilder)
	            }
	            return Panel(screenBuilder: screenBuilder, otherPanelBuilder: otherPanelBuilder, panelBuilder: panelBuilder, childBuilder: childBuilder)
	        }
	        func __safeDI_screenBuilder_(otherPanelBuilder: Instantiator<Panel>, childBuilder: Instantiator<Child>) -> Screen {
	            let panelBuilder = Instantiator<Panel> {
	                __safeDI_panelBuilder_(otherPanelBuilder: otherPanelBuilder, childBuilder: childBuilder)
	            }
	            return Screen(panelBuilder: panelBuilder)
	        }
	        func __safeDI_panelBuilder_(otherPanelBuilder: Instantiator<Panel>, childBuilder: Instantiator<Child>) -> Panel {
	            let panelBuilder = Instantiator<Panel> {
	                __safeDI_panelBuilder_(otherPanelBuilder: otherPanelBuilder, childBuilder: childBuilder)
	            }
	            let screenBuilder = Instantiator<Screen> {
	                __safeDI_screenBuilder_(otherPanelBuilder: otherPanelBuilder, childBuilder: childBuilder)
	            }
	            return Panel(screenBuilder: screenBuilder, otherPanelBuilder: otherPanelBuilder, panelBuilder: panelBuilder, childBuilder: childBuilder)
	        }
	        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
	        let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder)
	        func __safeDI_rowBuilder() -> Row {
	            let badge = Badge()
	            let childBuilder = Instantiator<Child> {
	                __safeDI_childBuilder(badge: badge)
	            }
	            let screenBuilder = Instantiator<Screen> {
	                __safeDI_screenBuilder_(otherPanelBuilder: otherPanelBuilder, childBuilder: childBuilder)
	            }
	            return Row(badge: badge, childBuilder: childBuilder, screenBuilder: screenBuilder)
	        }
	        let rowBuilder = Instantiator<Row>(__safeDI_rowBuilder)
	        self.init(badge: badge, panelBuilder: panelBuilder, otherPanelBuilder: otherPanelBuilder, childBuilder: childBuilder, rowBuilder: rowBuilder)
	    }
	}
	"""
}
