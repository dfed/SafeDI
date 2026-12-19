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
	mutating func generate_handsOnMateItsBodysFunctionTakes_whenMateFunctionTakesItsOwnBuilder() async throws {
		// `hubBuilder`, `panelBuilder` and `openerBuilder` are a loop of builders the root wraps through `_received`
		// functions. `panelBuilder`'s function takes its own builder, which `Reader`, beneath the `Hub`, `Panel` cycle,
		// receives through an alias. `anyPanelBuilder`'s function takes `panelBuilder`, a label its type does not declare,
		// so the `_received` function it wraps `hubBuilder` through hands that builder on, as its caller handed it; made
		// again through its own function, `panelBuilder` would be handed no builder of itself.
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
	mutating func generate_handsOnMateBodysFunctionTakes_whenCycleMemberBuiltTwoWaysClosesLoopInBodyWrappingNoMate() async throws {
		// `Page` is built two ways, plainly and through `pageBuilder`, so the world is laid out from the per-type plan, whose
		// `Page` and `Menu` functions each take the other's builder. `Panel`'s body closes the loop on `Menu` through a
		// `_received` function that hands on the `pageBuilder` `Panel`'s function takes, a label `Panel` does not declare,
		// as `Menu` handed it. `Page`'s own function, called with nothing, would read a `menuBuilder` the body has not made
		// yet, and the root was refused.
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
	mutating func generate_handsOnRootsMate_whenChainToWrappingBodyDeclaresAnotherMatesLabel() async throws {
		// `Screen`'s `panelBuilder` closes the `Panel`, `Screen` cycle, whose mates are `childBuilder` and
		// `otherPanelBuilder`. `Screen` declares neither, so its `_received` function hands both on as `Screen`'s caller
		// handed them: `childBuilder` the one `Row` declares on the chain down to `Screen`, and `otherPanelBuilder` the root's, whose `Panel` reads the root's `badge`, as 2.4.5's tree does. Its own
		// function would be handed the `badge` `Screen` declares, while the `Panel` `Screen` builds without going round the
		// loop keeps `Screen`'s.
		let fixtureFiles = ["Root.swift": Self.rootsMateBeneathBodyDeclaringBadgeFixture]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let generatedFiles = try #require(output.generatedFiles)
		#expect(generatedFiles["Root+SafeDI.swift"] == generatedFileHeader + Self.rootsMateBeneathBodyDeclaringBadgeText)
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles.merging(["Root+SafeDI.swift": generatedFileHeader + Self.rootsMateBeneathBodyDeclaringBadgeTreeText]) { $1 }),
			// The badges each path hands, not the whole tree: the records share a builder where 2.4.5's tree makes one again
			// in each function, and describing the tree would report that at every builder. What the shared builder builds is
			// checked here: the probe's first and third entries fail when it hands a `Panel` another `badge` than 2.4.5's.
			probes: [
				DifferentialValueProbe(
					name: "badges of the panels a screen builds round the loop and directly",
					expression: "{ let root = Root(); let screen = root.childBuilder.instantiate().panelBuilder.instantiate().screenBuilder.instantiate().panelBuilder.instantiate().screenBuilder.instantiate(); return [screen.otherPanelBuilder.instantiate().badge === root.badge, screen.panelBuilder.instantiate().badge === screen.badge, screen.otherPanelBuilder.instantiate().screenBuilder.instantiate().panelBuilder.instantiate().badge !== root.badge] }()",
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
	mutating func generate_declaresMateFunctionInsideTheBodyDeclaringTheReceivedFunctionItCalls_whenOnlyThatBodyCallsIt() async throws {
		// `Dashboard`'s body wraps the loop's mates through `_received` functions, which a statement of that body declares.
		// `Panel`'s function for `otherPanelBuilder` makes `panelBuilder` again through `__safeDI_panelBuilder_received_`,
		// and only `Dashboard`'s body calls it: it is declared in that body, where the name is in sight, as 2.4.5 declares it.
		// Declared in the root's body, the call named a function out of its sight, and the code did not compile.
		let fixtureFiles = ["Root.swift": Self.mateCallingBodysReceivedFunctionFixture]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let generatedFiles = try #require(output.generatedFiles)
		#expect(generatedFiles["Root+SafeDI.swift"] == generatedFileHeader + Self.mateCallingBodysReceivedFunctionText)
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles.merging(["Root+SafeDI.swift": generatedFileHeader + Self.mateCallingBodysReceivedFunctionTreeText]) { $1 }),
			// The badges each path hands, not the whole tree: the records share a builder where 2.4.5's tree makes one again
			// in each function, and describing the tree would report that at every builder.
			probes: [
				DifferentialValueProbe(
					name: "badge and builders the other panel reads round the loop",
					expression: "{ let dashboard = Root().dashboard; let other = dashboard.otherPanelBuilder.instantiate(); let screen = other.screenBuilder.instantiate(); return [other.badge === dashboard.badge, other.panelBuilder.instantiate().badge === dashboard.badge, screen.badge === dashboard.badge, screen.otherPanelBuilder.instantiate().panelBuilder.instantiate().badge === dashboard.badge] }()",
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
	mutating func generate_readsBodysLabelsOncePerBody_whenChainDeclaresEveryMatesLabel() async throws {
		// Which mates `Screen`'s `_received` functions hand on is read from `Screen`'s own dependencies once per body that
		// wraps mates, however many mates or calls it wraps: the count, measured, is the dependencies of the bodies that wrap
		// mates in `chainDeclaringEveryMateFixture`'s world, one each.
		let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
		_ = try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: ["Root.swift": Self.chainDeclaringEveryMateFixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
		}
		continuation.finish()
		var work = 0
		for await counted in stream where counted.step == .readingLabelsOfBodiesWrappingMates {
			work += counted.elementCount
		}
		#expect(work == 5)
	}

	@Test
	mutating func generate_readsParametersOncePerMateTriedFirst_whenScreenReceivesTheMateOnlyIfAvailable() async throws {
		// Whether `Screen`'s `_received` function tries first the `otherPanelBuilder` its caller handed is read from the
		// parameters of `Panel`'s function, once per such mate a call of `Screen`'s makes again: the count, measured, is the
		// three parameters of `Panel`'s first variant, read once for the one call of `Screen`'s that makes
		// `otherPanelBuilder` again.
		let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
		_ = try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: ["Root.swift": Self.chainDeclaringEveryMateScreenReceivesIfAvailableFixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
		}
		continuation.finish()
		var work = 0
		for await counted in stream where counted.step == .readingParametersOfMatesTriedFirst {
			work += counted.elementCount
		}
		#expect(work == 3)
	}

	@Test
	mutating func generate_readsParametersOfMatesTriedFirstLinearlyInLoops_whenLoopsWhoseScreenReceivesTheMateOnlyIfAvailableDouble() async throws {
		// Each copy of `chainDeclaringEveryMateScreenReceivesIfAvailableFixture` is a production root with its own loop, whose
		// one call of `Screen`'s makes `otherPanelBuilder` again: the parameters of `Panel`'s function are read once per
		// copy, so the count doubles with the roots and never grows faster.
		var counts = [Int]()
		for copies in [1, 2, 4] {
			let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
			_ = try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
				try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: ["Root.swift": Self.loopsWhoseScreenReceivesTheMateOnlyIfAvailable(copies: copies)], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
			}
			continuation.finish()
			var work = 0
			for await counted in stream where counted.step == .readingParametersOfMatesTriedFirst {
				work += counted.elementCount
			}
			counts.append(work)
		}
		#expect(counts == [3, 6, 12])
	}

	/// `copies` copies of `chainDeclaringEveryMateScreenReceivesIfAvailableFixture`, each type named apart by its copy's index.
	private static func loopsWhoseScreenReceivesTheMateOnlyIfAvailable(copies: Int) -> String {
		(0..<copies).map { copy in
			["Root", "Screen", "Child", "Panel", "Row", "Badge"].reduce(chainDeclaringEveryMateScreenReceivesIfAvailableFixture) { text, type in
				text.replacingOccurrences(of: "\\b\(type)\\b", with: "\(type)\(copy)", options: .regularExpression)
			}
		}.joined(separator: "\n")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsOnMatesBodyDoesNotDeclare_whenChainDeclaresEveryMatesLabel() async throws {
		// `Screen`'s `panelBuilder` closes the `Panel`, `Screen` cycle, so its `_received` function would make `Panel`'s
		// mates `childBuilder` and `otherPanelBuilder` again. `Row` declares both labels on a chain down to `Screen`, so
		// neither goes through the root's `_received` function. `Screen` does not declare `otherPanelBuilder`, so its
		// `_received` function hands it on as `Screen`'s caller handed it, as 2.4.5's tree does: the `Panel` that `otherPanelBuilder`
		// builds two laps round the loop reads the root's `badge`. Made again through its own function, `otherPanelBuilder`
		// would read the `badge` `Screen` declares. `childBuilder`, which `Screen` does not declare either, is handed on too.
		let fixtureFiles = ["Root.swift": Self.chainDeclaringEveryMateFixture]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let generatedFiles = try #require(output.generatedFiles)
		#expect(generatedFiles["Root+SafeDI.swift"] == generatedFileHeader + Self.chainDeclaringEveryMateText)
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles.merging(["Root+SafeDI.swift": generatedFileHeader + Self.chainDeclaringEveryMateTreeText]) { $1 }),
			// The badges each path hands: the first entry fails when the `Panel` built two laps round the loop reads `Screen`'s
			// `badge`, the last when the `Panel` on `Row`'s chain does.
			probes: [
				DifferentialValueProbe(
					name: "badges of the panels a screen builds round the loop, on the root's chain and on the row's",
					expression: "{ let root = Root(); let screen = root.panelBuilder.instantiate().screenBuilder.instantiate().panelBuilder.instantiate().screenBuilder.instantiate(); let rowScreen = root.rowBuilder.instantiate().otherPanelBuilder.instantiate().screenBuilder.instantiate().panelBuilder.instantiate().screenBuilder.instantiate(); return [screen.otherPanelBuilder.instantiate().badge === root.badge, screen.panelBuilder.instantiate().badge === screen.badge, rowScreen.otherPanelBuilder.instantiate().badge === root.badge] }()",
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
	mutating func generate_handsOnMateBodyReceivesOnlyIfAvailable_whenChainDeclaresEveryMatesLabel() async throws {
		// `chainDeclaringEveryMateFixture`, but `Screen` receives `otherPanelBuilder` only if available, so `Screen`'s function
		// takes it as `Instantiator<Panel>?` where `Panel`'s function takes `Instantiator<Panel>`. `Screen`'s `_received`
		// function hands on what `Screen`'s caller handed and makes the mate again only where that is `nil`, as 2.4.5's tree
		// hands it the root's: the `Panel` that `otherPanelBuilder` builds two and three laps round the loop reads the root's
		// `badge`. Made again, it would read the `badge` of the `Screen` a lap above.
		let fixtureFiles = ["Root.swift": Self.chainDeclaringEveryMateScreenReceivesIfAvailableFixture]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let generatedFiles = try #require(output.generatedFiles)
		#expect(generatedFiles["Root+SafeDI.swift"] == generatedFileHeader + Self.chainDeclaringEveryMateScreenReceivesIfAvailableText)
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles.merging(["Root+SafeDI.swift": generatedFileHeader + Self.chainDeclaringEveryMateScreenReceivesIfAvailableTreeText]) { $1 }),
			// The badges each path hands: the first two entries fail when a `Panel` built two or three laps round the loop
			// reads a `Screen`'s `badge`, the last when the `Panel` on `Row`'s chain does. With the tried-first rebinding
			// turned off (`wrapperValueTriedFirst` never set in `wrapMatesMadeAgainThroughReceivedFunctions`), this test
			// reports all three entries false where 2.4.5's are true, and the root's text differs.
			probes: [
				DifferentialValueProbe(
					name: "badges of the panels screens two and three laps round the loop build, and on the row's chain",
					expression: "{ let root = Root(); let second = root.panelBuilder.instantiate().screenBuilder.instantiate().panelBuilder.instantiate().screenBuilder.instantiate(); let third = second.panelBuilder.instantiate().screenBuilder.instantiate(); let rowScreen = root.rowBuilder.instantiate().otherPanelBuilder.instantiate().screenBuilder.instantiate().panelBuilder.instantiate().screenBuilder.instantiate(); return [second.otherPanelBuilder?.instantiate().badge === root.badge, third.otherPanelBuilder?.instantiate().badge === root.badge, rowScreen.otherPanelBuilder?.instantiate().badge === root.badge] }()",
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
	mutating func generate_handsOnMatesBodyDoesNotDeclare_whenChainDeclaresEveryMatesRenamedLabel() async throws {
		// `chainDeclaringEveryMateFixture` with every label renamed: which mate `Screen`'s `_received` function hands on goes
		// by the labels `Screen` does not declare, `spareSheetBuilder` and `leafBuilder`, not by how a generated function is
		// named.
		let fixtureFiles = ["Root.swift": Self.chainDeclaringEveryRenamedMateFixture]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let generatedFiles = try #require(output.generatedFiles)
		#expect(generatedFiles["Root+SafeDI.swift"] == generatedFileHeader + Self.chainDeclaringEveryRenamedMateText)
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles.merging(["Root+SafeDI.swift": generatedFileHeader + Self.chainDeclaringEveryRenamedMateTreeText]) { $1 }),
			// The first entry fails when the `Panel` built two laps round the loop reads the `Screen`'s `token`.
			probes: [
				DifferentialValueProbe(
					name: "tokens of the panels a screen builds round the loop, on the root's chain and on the line's",
					expression: "{ let root = Root(); let screen = root.sheetBuilder.instantiate().pageBuilder.instantiate().sheetBuilder.instantiate().pageBuilder.instantiate(); let lineScreen = root.lineBuilder.instantiate().spareSheetBuilder.instantiate().pageBuilder.instantiate().sheetBuilder.instantiate().pageBuilder.instantiate(); return [screen.spareSheetBuilder.instantiate().token === root.token, screen.sheetBuilder.instantiate().token === screen.token, lineScreen.spareSheetBuilder.instantiate().token === root.token] }()",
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
	mutating func generate_handsOnMatesBodyDoesNotDeclare_whenSeamsChainDeclaresEveryMatesLabel() async throws {
		// `chainDeclaringEveryMateFixture` with the root a seam: its own module's generation hands on the `otherPanelBuilder`
		// `Screen` receives as a root's does, so the `Panel` built two laps round the loop reads the seam's `badge`.
		let fixtureFiles = ["Root.swift": Self.chainDeclaringEveryMateFixture.replacingOccurrences(of: "@Instantiable(isRoot: true)", with: "@Instantiable(generateDependencyTree: true)")]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let generatedFiles = try #require(output.generatedFiles)
		#expect(generatedFiles["Root+SafeDI.swift"] == generatedFileHeader + Self.seamChainDeclaringEveryMateText)
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles.merging(["Root+SafeDI.swift": generatedFileHeader + Self.seamChainDeclaringEveryMateTreeText]) { $1 }),
			// The first entry fails when the `Panel` built two laps round the loop reads `Screen`'s `badge`.
			probes: [
				DifferentialValueProbe(
					name: "badges of the panels a screen builds round the loop, on the seam's chain and on the row's",
					expression: "{ let root = Root(); let screen = root.panelBuilder.instantiate().screenBuilder.instantiate().panelBuilder.instantiate().screenBuilder.instantiate(); let rowScreen = root.rowBuilder.instantiate().otherPanelBuilder.instantiate().screenBuilder.instantiate().panelBuilder.instantiate().screenBuilder.instantiate(); return [screen.otherPanelBuilder.instantiate().badge === root.badge, screen.panelBuilder.instantiate().badge === screen.badge, rowScreen.otherPanelBuilder.instantiate().badge === root.badge] }()",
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
	mutating func generate_generatesMock_whenChainDeclaresEveryMatesLabel() async throws {
		// The mock of `chainDeclaringEveryMateFixture`'s root takes the same rule, but its layout is refused before the rule
		// is reached, on the line before this change and after it alike (board cause loopmates-mock). Release 2.4.5
		// generates it. The refusal is a known issue, not the behaviour wanted.
		let fixtureFiles = ["Root.swift": Self.chainDeclaringEveryMateFixture.replacingOccurrences(of: "@Instantiable(isRoot: true)", with: "@Instantiable(isRoot: true, generateMock: true)")]
		try await withKnownIssue("The mock's layout is refused (loopmates-mock)") {
			_ = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		} matching: { issue in
			"\(issue)".contains("mock built after records refused (notLaidOut)")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsOnMatesBodyDoesNotDeclare_whenChainDeclaresEveryMatesLabelSendable() async throws {
		// `Screen`'s `panelBuilder` closes the `Panel`, `Screen` cycle, so its `_received` function would make `Panel`'s
		// mates `childBuilder` and `otherPanelBuilder` again. `Row` declares both labels on a chain down to `Screen`, so
		// neither goes through the root's `_received` function. `Screen` does not declare `otherPanelBuilder`, so its
		// `_received` function hands it on as `Screen`'s caller handed it, as 2.4.5's tree does: the `Panel` that `otherPanelBuilder`
		// builds two laps round the loop reads the root's `badge`. Made again through its own function, `otherPanelBuilder`
		// would read the `badge` `Screen` declares. `childBuilder`, which `Screen` does not declare either, is handed on too.
		// The `@Sendable` form of the same loop.
		let fixtureFiles = ["Root.swift": Self.chainDeclaringEveryMateSendableFixture]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let generatedFiles = try #require(output.generatedFiles)
		#expect(generatedFiles["Root+SafeDI.swift"] == generatedFileHeader + Self.chainDeclaringEveryMateSendableText)
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles.merging(["Root+SafeDI.swift": generatedFileHeader + Self.chainDeclaringEveryMateSendableTreeText]) { $1 }),
			// The badges each path hands: the first entry fails when the `Panel` built two laps round the loop reads `Screen`'s
			// `badge`, the last when the `Panel` on `Row`'s chain does.
			probes: [
				DifferentialValueProbe(
					name: "badges of the panels a screen builds round the loop, on the root's chain and on the row's",
					expression: "{ let root = Root(); let screen = root.panelBuilder.instantiate().screenBuilder.instantiate().panelBuilder.instantiate().screenBuilder.instantiate(); let rowScreen = root.rowBuilder.instantiate().otherPanelBuilder.instantiate().screenBuilder.instantiate().panelBuilder.instantiate().screenBuilder.instantiate(); return [screen.otherPanelBuilder.instantiate().badge === root.badge, screen.panelBuilder.instantiate().badge === screen.badge, rowScreen.otherPanelBuilder.instantiate().badge === root.badge] }()",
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
	mutating func generate_bindsRowsOwnReceivedFunction_whenRootsBodyDeclaresFunctionOfTheSameName() async throws {
		// `Row` builds its own `badge`, and the `Child` it builds makes `otherPanelBuilder` again through Row's
		// `__safeDI_otherPanelBuilder_received`; the root's body declares a function of that name too. `Child`'s function
		// for Row is declared in Row's body, where the name finds Row's function, so the panel a screen beneath Row's child
		// opens reads Row's badge, as 2.4.5's does. Declared in the root's body, it found the root's and read the root's badge.
		let fixtureFiles = ["Root.swift": Self.rowCallingFunctionOfRootsNameFixture]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let generatedFiles = try #require(output.generatedFiles)
		#expect(generatedFiles["Root+SafeDI.swift"] == generatedFileHeader + Self.rowCallingFunctionOfRootsNameText)
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles.merging(["Root+SafeDI.swift": generatedFileHeader + Self.rowCallingFunctionOfRootsNameTreeText]) { $1 }),
			// The badges the panels beneath Row read, not the whole tree, whose `Root()` spends the comparator's traversals.
			probes: [
				DifferentialValueProbe(
					name: "badge the panel a screen beneath Row's child opens reads",
					expression: "{ let root = Root(); let row = root.rowBuilder.instantiate(); let screen = row.childBuilder.instantiate().panelBuilder.instantiate().screenBuilder.instantiate(); return [screen.otherPanelBuilder.instantiate().badge === row.badge, screen.otherPanelBuilder.instantiate().badge === root.badge, row.otherPanelBuilder.instantiate().screenBuilder.instantiate().otherPanelBuilder.instantiate().badge === row.badge] }()",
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
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_readsEachMembersCalleesOncePerComponent_whenFindingBodyDeclaringCalledReceivedFunctions() async throws {
		// Finding the body that declares the `_received` functions a loop's members call reads each member's callees once
		// for its component, and walks each calling site out along the functions placed already: 11 on this graph.
		let workTotals = GenerationWorkTotals()
		try await GenerationWork.$observer.withValue(workTotals.observer) {
			_ = try await executeSafeDIToolTest(
				swiftFileContent: [],
				swiftFileContentByFilePath: ["Root.swift": Self.mateCallingBodysReceivedFunctionFixture],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
				// The code is what the test above compares; this one counts how it is placed.
				skipCompileVerification: true,
			)
		}
		var total = 0
		for work in workTotals.recorded where work.step == .findingBodyDeclaringCalledReceivedFunctions {
			total += work.elementCount
		}
		#expect(total == 11)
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
	mutating func generate_readsForwardedValueThroughBuilderMemberReceives_whenTwoRootBuildersShareOneLoopFunction() async throws {
		// Both root builders build `T5`, so their bodies share one function, and `T4`’s `t3Alias` names `t3` beside the
		// `t3` that `T4` forwards. The first layout of the root’s body found `T6`’s read of `t3Alias` resolving otherwise
		// at the loop sibling `T4`, and the root was refused. Laid out again with each function nested where the path key
		// nests it, `T6` reads the `t3` its `T5` forwards, as 2.4.5 does, reached through the `t6Builder` `T4` receives.
		let fixtureFiles = ["Root.swift": Self.builderSharedByTwoRootBuildersFixture]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let generatedFiles = try #require(output.generatedFiles)
		// The root’s body laid out again with each function nested where the path key nests it: one function for both builders.
		#expect(generatedFiles["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_t1Builder(t3: T3) -> T5 {
		            func __safeDI_t4Builder(t3: T3) -> T4 {
		                let t6Builder = Instantiator<T6> {
		                    __safeDI_t6Builder(t5: $0)
		                }
		                let t3Alias: T3 = t3 // Declared as T4.t3Alias
		                return T4(t3: t3, t3Alias: t3Alias, t6Builder: t6Builder)
		            }
		            let t4Builder = Instantiator<T4> {
		                __safeDI_t4Builder(t3: $0)
		            }
		            func __safeDI_t6Builder(t5: T5?) -> T6 {
		                let t4Builder = Instantiator<T4> {
		                    __safeDI_t4Builder(t3: $0)
		                }
		                func __safeDI_t3Builder() -> T3 {
		                    T3()
		                }
		                let t3Builder = Instantiator<T3>(__safeDI_t3Builder)
		                let t3Alias: T3? = t3 // Declared as T6.t3Alias
		                return T6(t5: t5, t3Builder: t3Builder, t3Alias: t3Alias, t4Builder: t4Builder)
		            }
		            let t6Builder = Instantiator<T6> {
		                __safeDI_t6Builder(t5: $0)
		            }
		            return T5(t3: t3, t4Builder: t4Builder, t6Builder: t6Builder, t5: nil)
		        }
		        let t1Builder = Instantiator<T5> {
		            __safeDI_t1Builder(t3: $0)
		        }
		        let t5Builder = Instantiator<T5> {
		            __safeDI_t1Builder(t3: $0)
		        }
		        self.init(t1Builder: t1Builder, t5Builder: t5Builder)
		    }
		}
		""")
	}

	@Test(.enabled(if: compileVerificationIsEnabled, "Compares compiled values only when compile verification is enabled"))
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsTheValuesOf245_whenTwoRootBuildersShareOneLoopFunction() async throws {
		// The root laid out again, nested, builds every value 2.4.5’s tree builds, though it writes one function where
		// 2.4.5 writes one for each builder.
		let fixtureFiles = ["Root.swift": Self.builderSharedByTwoRootBuildersFixture]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let generatedFiles = try #require(output.generatedFiles)
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles.merging(["Root+SafeDI.swift": generatedFileHeader + Self.builderSharedByTwoRootBuildersTreeText]) { $1 }),
			probes: [
				DifferentialValueProbe("Root()"),
				DifferentialValueProbe(
					name: "forwarded value read through the builder a member receives",
					expression: "{ let root = Root(); let forwarded = T3(); let other = T3(); let t5 = root.t5Builder.instantiate(forwarded); let t4 = t5.t4Builder.instantiate(other); let t6 = t4.t6Builder?.instantiate(nil); let mate = t6?.t4Builder.instantiate(other); return [t4.t3Alias === other, t6?.t3Alias === forwarded, t5.t6Builder.instantiate(nil).t3Alias === forwarded, mate?.t6Builder?.instantiate(t5).t3Alias === forwarded, root.t1Builder.instantiate(other).t4Builder.instantiate(forwarded).t6Builder?.instantiate(nil).t3Alias === other] }()",
				),
			],
			filesToDelete: &filesToDelete,
		)
		let compared = try #require(comparison)
		for difference in compared.differences {
			Issue.record("The records' code builds other values than 2.4.5's for \(difference)\n\(compared.report)")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRefusedRootBodyAgainOnce_whenRootHoldsOneBuilderPairSharingALoopFunction() async throws {
		let (layouts, generatedFiles) = try await rootBodyLayoutsAndGeneratedFiles(pairCount: 1)
		#expect(layouts == 1)
		// Each pair’s two builders call one function, `__safeDI_t1BuilderN`.
		#expect(generatedFiles["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_t1Builder1(t3: T3x1) -> T5x1 {
		            func __safeDI_t4Builder(t3: T3x1) -> T4x1 {
		                let t6Builder = Instantiator<T6x1> {
		                    __safeDI_t6Builder(t5: $0)
		                }
		                let t3Alias: T3x1 = t3 // Declared as T4x1.t3Alias
		                return T4x1(t3: t3, t3Alias: t3Alias, t6Builder: t6Builder)
		            }
		            let t4Builder = Instantiator<T4x1> {
		                __safeDI_t4Builder(t3: $0)
		            }
		            func __safeDI_t6Builder(t5: T5x1?) -> T6x1 {
		                let t4Builder = Instantiator<T4x1> {
		                    __safeDI_t4Builder(t3: $0)
		                }
		                func __safeDI_t3Builder() -> T3x1 {
		                    T3x1()
		                }
		                let t3Builder = Instantiator<T3x1>(__safeDI_t3Builder)
		                let t3Alias: T3x1? = t3 // Declared as T6x1.t3Alias
		                return T6x1(t5: t5, t3Builder: t3Builder, t3Alias: t3Alias, t4Builder: t4Builder)
		            }
		            let t6Builder = Instantiator<T6x1> {
		                __safeDI_t6Builder(t5: $0)
		            }
		            return T5x1(t3: t3, t4Builder: t4Builder, t6Builder: t6Builder, t5: nil)
		        }
		        let t1Builder1 = Instantiator<T5x1> {
		            __safeDI_t1Builder1(t3: $0)
		        }
		        let t5Builder1 = Instantiator<T5x1> {
		            __safeDI_t1Builder1(t3: $0)
		        }
		        self.init(t1Builder1: t1Builder1, t5Builder1: t5Builder1)
		    }
		}
		""")
		#expect(generatedFiles["Other+SafeDI.swift"] == generatedFileHeader + """
		extension Other {
		    public convenience init() {
		        let t3 = T3x1()
		        self.init(t3: t3)
		    }
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRefusedRootBodyAgainOnce_whenRootHoldsTwoBuilderPairsEachSharingALoopFunction() async throws {
		let (layouts, generatedFiles) = try await rootBodyLayoutsAndGeneratedFiles(pairCount: 2)
		#expect(layouts == 1)
		// Each pair’s two builders call one function, `__safeDI_t1BuilderN`.
		#expect(generatedFiles["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_t1Builder1(t3: T3x1) -> T5x1 {
		            func __safeDI_t4Builder(t3: T3x1) -> T4x1 {
		                let t6Builder = Instantiator<T6x1> {
		                    __safeDI_t6Builder(t5: $0)
		                }
		                let t3Alias: T3x1 = t3 // Declared as T4x1.t3Alias
		                return T4x1(t3: t3, t3Alias: t3Alias, t6Builder: t6Builder)
		            }
		            let t4Builder = Instantiator<T4x1> {
		                __safeDI_t4Builder(t3: $0)
		            }
		            func __safeDI_t6Builder(t5: T5x1?) -> T6x1 {
		                let t4Builder = Instantiator<T4x1> {
		                    __safeDI_t4Builder(t3: $0)
		                }
		                func __safeDI_t3Builder() -> T3x1 {
		                    T3x1()
		                }
		                let t3Builder = Instantiator<T3x1>(__safeDI_t3Builder)
		                let t3Alias: T3x1? = t3 // Declared as T6x1.t3Alias
		                return T6x1(t5: t5, t3Builder: t3Builder, t3Alias: t3Alias, t4Builder: t4Builder)
		            }
		            let t6Builder = Instantiator<T6x1> {
		                __safeDI_t6Builder(t5: $0)
		            }
		            return T5x1(t3: t3, t4Builder: t4Builder, t6Builder: t6Builder, t5: nil)
		        }
		        let t1Builder1 = Instantiator<T5x1> {
		            __safeDI_t1Builder1(t3: $0)
		        }
		        let t5Builder1 = Instantiator<T5x1> {
		            __safeDI_t1Builder1(t3: $0)
		        }
		        func __safeDI_t1Builder2(t3: T3x2) -> T5x2 {
		            func __safeDI_t4Builder(t3: T3x2) -> T4x2 {
		                let t6Builder = Instantiator<T6x2> {
		                    __safeDI_t6Builder(t5: $0)
		                }
		                let t3Alias: T3x2 = t3 // Declared as T4x2.t3Alias
		                return T4x2(t3: t3, t3Alias: t3Alias, t6Builder: t6Builder)
		            }
		            let t4Builder = Instantiator<T4x2> {
		                __safeDI_t4Builder(t3: $0)
		            }
		            func __safeDI_t6Builder(t5: T5x2?) -> T6x2 {
		                let t4Builder = Instantiator<T4x2> {
		                    __safeDI_t4Builder(t3: $0)
		                }
		                func __safeDI_t3Builder() -> T3x2 {
		                    T3x2()
		                }
		                let t3Builder = Instantiator<T3x2>(__safeDI_t3Builder)
		                let t3Alias: T3x2? = t3 // Declared as T6x2.t3Alias
		                return T6x2(t5: t5, t3Builder: t3Builder, t3Alias: t3Alias, t4Builder: t4Builder)
		            }
		            let t6Builder = Instantiator<T6x2> {
		                __safeDI_t6Builder(t5: $0)
		            }
		            return T5x2(t3: t3, t4Builder: t4Builder, t6Builder: t6Builder, t5: nil)
		        }
		        let t1Builder2 = Instantiator<T5x2> {
		            __safeDI_t1Builder2(t3: $0)
		        }
		        let t5Builder2 = Instantiator<T5x2> {
		            __safeDI_t1Builder2(t3: $0)
		        }
		        self.init(t1Builder1: t1Builder1, t5Builder1: t5Builder1, t1Builder2: t1Builder2, t5Builder2: t5Builder2)
		    }
		}
		""")
		#expect(generatedFiles["Other+SafeDI.swift"] == generatedFileHeader + """
		extension Other {
		    public convenience init() {
		        let t3 = T3x1()
		        self.init(t3: t3)
		    }
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRefusedRootBodyAgainOnce_whenRootHoldsThreeBuilderPairsEachSharingALoopFunction() async throws {
		let (layouts, generatedFiles) = try await rootBodyLayoutsAndGeneratedFiles(pairCount: 3)
		#expect(layouts == 1)
		// Each pair’s two builders call one function, `__safeDI_t1BuilderN`.
		#expect(generatedFiles["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_t1Builder1(t3: T3x1) -> T5x1 {
		            func __safeDI_t4Builder(t3: T3x1) -> T4x1 {
		                let t6Builder = Instantiator<T6x1> {
		                    __safeDI_t6Builder(t5: $0)
		                }
		                let t3Alias: T3x1 = t3 // Declared as T4x1.t3Alias
		                return T4x1(t3: t3, t3Alias: t3Alias, t6Builder: t6Builder)
		            }
		            let t4Builder = Instantiator<T4x1> {
		                __safeDI_t4Builder(t3: $0)
		            }
		            func __safeDI_t6Builder(t5: T5x1?) -> T6x1 {
		                let t4Builder = Instantiator<T4x1> {
		                    __safeDI_t4Builder(t3: $0)
		                }
		                func __safeDI_t3Builder() -> T3x1 {
		                    T3x1()
		                }
		                let t3Builder = Instantiator<T3x1>(__safeDI_t3Builder)
		                let t3Alias: T3x1? = t3 // Declared as T6x1.t3Alias
		                return T6x1(t5: t5, t3Builder: t3Builder, t3Alias: t3Alias, t4Builder: t4Builder)
		            }
		            let t6Builder = Instantiator<T6x1> {
		                __safeDI_t6Builder(t5: $0)
		            }
		            return T5x1(t3: t3, t4Builder: t4Builder, t6Builder: t6Builder, t5: nil)
		        }
		        let t1Builder1 = Instantiator<T5x1> {
		            __safeDI_t1Builder1(t3: $0)
		        }
		        let t5Builder1 = Instantiator<T5x1> {
		            __safeDI_t1Builder1(t3: $0)
		        }
		        func __safeDI_t1Builder2(t3: T3x2) -> T5x2 {
		            func __safeDI_t4Builder(t3: T3x2) -> T4x2 {
		                let t6Builder = Instantiator<T6x2> {
		                    __safeDI_t6Builder(t5: $0)
		                }
		                let t3Alias: T3x2 = t3 // Declared as T4x2.t3Alias
		                return T4x2(t3: t3, t3Alias: t3Alias, t6Builder: t6Builder)
		            }
		            let t4Builder = Instantiator<T4x2> {
		                __safeDI_t4Builder(t3: $0)
		            }
		            func __safeDI_t6Builder(t5: T5x2?) -> T6x2 {
		                let t4Builder = Instantiator<T4x2> {
		                    __safeDI_t4Builder(t3: $0)
		                }
		                func __safeDI_t3Builder() -> T3x2 {
		                    T3x2()
		                }
		                let t3Builder = Instantiator<T3x2>(__safeDI_t3Builder)
		                let t3Alias: T3x2? = t3 // Declared as T6x2.t3Alias
		                return T6x2(t5: t5, t3Builder: t3Builder, t3Alias: t3Alias, t4Builder: t4Builder)
		            }
		            let t6Builder = Instantiator<T6x2> {
		                __safeDI_t6Builder(t5: $0)
		            }
		            return T5x2(t3: t3, t4Builder: t4Builder, t6Builder: t6Builder, t5: nil)
		        }
		        let t1Builder2 = Instantiator<T5x2> {
		            __safeDI_t1Builder2(t3: $0)
		        }
		        let t5Builder2 = Instantiator<T5x2> {
		            __safeDI_t1Builder2(t3: $0)
		        }
		        func __safeDI_t1Builder3(t3: T3x3) -> T5x3 {
		            func __safeDI_t4Builder(t3: T3x3) -> T4x3 {
		                let t6Builder = Instantiator<T6x3> {
		                    __safeDI_t6Builder(t5: $0)
		                }
		                let t3Alias: T3x3 = t3 // Declared as T4x3.t3Alias
		                return T4x3(t3: t3, t3Alias: t3Alias, t6Builder: t6Builder)
		            }
		            let t4Builder = Instantiator<T4x3> {
		                __safeDI_t4Builder(t3: $0)
		            }
		            func __safeDI_t6Builder(t5: T5x3?) -> T6x3 {
		                let t4Builder = Instantiator<T4x3> {
		                    __safeDI_t4Builder(t3: $0)
		                }
		                func __safeDI_t3Builder() -> T3x3 {
		                    T3x3()
		                }
		                let t3Builder = Instantiator<T3x3>(__safeDI_t3Builder)
		                let t3Alias: T3x3? = t3 // Declared as T6x3.t3Alias
		                return T6x3(t5: t5, t3Builder: t3Builder, t3Alias: t3Alias, t4Builder: t4Builder)
		            }
		            let t6Builder = Instantiator<T6x3> {
		                __safeDI_t6Builder(t5: $0)
		            }
		            return T5x3(t3: t3, t4Builder: t4Builder, t6Builder: t6Builder, t5: nil)
		        }
		        let t1Builder3 = Instantiator<T5x3> {
		            __safeDI_t1Builder3(t3: $0)
		        }
		        let t5Builder3 = Instantiator<T5x3> {
		            __safeDI_t1Builder3(t3: $0)
		        }
		        self.init(t1Builder1: t1Builder1, t5Builder1: t5Builder1, t1Builder2: t1Builder2, t5Builder2: t5Builder2, t1Builder3: t1Builder3, t5Builder3: t5Builder3)
		    }
		}
		""")
		#expect(generatedFiles["Other+SafeDI.swift"] == generatedFileHeader + """
		extension Other {
		    public convenience init() {
		        let t3 = T3x1()
		        self.init(t3: t3)
		    }
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRefusedRootBodyAgainOnce_whenRootHoldsFourBuilderPairsEachSharingALoopFunction() async throws {
		let (layouts, generatedFiles) = try await rootBodyLayoutsAndGeneratedFiles(pairCount: 4)
		#expect(layouts == 1)
		// Each pair’s two builders call one function, `__safeDI_t1BuilderN`.
		#expect(generatedFiles["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_t1Builder1(t3: T3x1) -> T5x1 {
		            func __safeDI_t4Builder(t3: T3x1) -> T4x1 {
		                let t6Builder = Instantiator<T6x1> {
		                    __safeDI_t6Builder(t5: $0)
		                }
		                let t3Alias: T3x1 = t3 // Declared as T4x1.t3Alias
		                return T4x1(t3: t3, t3Alias: t3Alias, t6Builder: t6Builder)
		            }
		            let t4Builder = Instantiator<T4x1> {
		                __safeDI_t4Builder(t3: $0)
		            }
		            func __safeDI_t6Builder(t5: T5x1?) -> T6x1 {
		                let t4Builder = Instantiator<T4x1> {
		                    __safeDI_t4Builder(t3: $0)
		                }
		                func __safeDI_t3Builder() -> T3x1 {
		                    T3x1()
		                }
		                let t3Builder = Instantiator<T3x1>(__safeDI_t3Builder)
		                let t3Alias: T3x1? = t3 // Declared as T6x1.t3Alias
		                return T6x1(t5: t5, t3Builder: t3Builder, t3Alias: t3Alias, t4Builder: t4Builder)
		            }
		            let t6Builder = Instantiator<T6x1> {
		                __safeDI_t6Builder(t5: $0)
		            }
		            return T5x1(t3: t3, t4Builder: t4Builder, t6Builder: t6Builder, t5: nil)
		        }
		        let t1Builder1 = Instantiator<T5x1> {
		            __safeDI_t1Builder1(t3: $0)
		        }
		        let t5Builder1 = Instantiator<T5x1> {
		            __safeDI_t1Builder1(t3: $0)
		        }
		        func __safeDI_t1Builder2(t3: T3x2) -> T5x2 {
		            func __safeDI_t4Builder(t3: T3x2) -> T4x2 {
		                let t6Builder = Instantiator<T6x2> {
		                    __safeDI_t6Builder(t5: $0)
		                }
		                let t3Alias: T3x2 = t3 // Declared as T4x2.t3Alias
		                return T4x2(t3: t3, t3Alias: t3Alias, t6Builder: t6Builder)
		            }
		            let t4Builder = Instantiator<T4x2> {
		                __safeDI_t4Builder(t3: $0)
		            }
		            func __safeDI_t6Builder(t5: T5x2?) -> T6x2 {
		                let t4Builder = Instantiator<T4x2> {
		                    __safeDI_t4Builder(t3: $0)
		                }
		                func __safeDI_t3Builder() -> T3x2 {
		                    T3x2()
		                }
		                let t3Builder = Instantiator<T3x2>(__safeDI_t3Builder)
		                let t3Alias: T3x2? = t3 // Declared as T6x2.t3Alias
		                return T6x2(t5: t5, t3Builder: t3Builder, t3Alias: t3Alias, t4Builder: t4Builder)
		            }
		            let t6Builder = Instantiator<T6x2> {
		                __safeDI_t6Builder(t5: $0)
		            }
		            return T5x2(t3: t3, t4Builder: t4Builder, t6Builder: t6Builder, t5: nil)
		        }
		        let t1Builder2 = Instantiator<T5x2> {
		            __safeDI_t1Builder2(t3: $0)
		        }
		        let t5Builder2 = Instantiator<T5x2> {
		            __safeDI_t1Builder2(t3: $0)
		        }
		        func __safeDI_t1Builder3(t3: T3x3) -> T5x3 {
		            func __safeDI_t4Builder(t3: T3x3) -> T4x3 {
		                let t6Builder = Instantiator<T6x3> {
		                    __safeDI_t6Builder(t5: $0)
		                }
		                let t3Alias: T3x3 = t3 // Declared as T4x3.t3Alias
		                return T4x3(t3: t3, t3Alias: t3Alias, t6Builder: t6Builder)
		            }
		            let t4Builder = Instantiator<T4x3> {
		                __safeDI_t4Builder(t3: $0)
		            }
		            func __safeDI_t6Builder(t5: T5x3?) -> T6x3 {
		                let t4Builder = Instantiator<T4x3> {
		                    __safeDI_t4Builder(t3: $0)
		                }
		                func __safeDI_t3Builder() -> T3x3 {
		                    T3x3()
		                }
		                let t3Builder = Instantiator<T3x3>(__safeDI_t3Builder)
		                let t3Alias: T3x3? = t3 // Declared as T6x3.t3Alias
		                return T6x3(t5: t5, t3Builder: t3Builder, t3Alias: t3Alias, t4Builder: t4Builder)
		            }
		            let t6Builder = Instantiator<T6x3> {
		                __safeDI_t6Builder(t5: $0)
		            }
		            return T5x3(t3: t3, t4Builder: t4Builder, t6Builder: t6Builder, t5: nil)
		        }
		        let t1Builder3 = Instantiator<T5x3> {
		            __safeDI_t1Builder3(t3: $0)
		        }
		        let t5Builder3 = Instantiator<T5x3> {
		            __safeDI_t1Builder3(t3: $0)
		        }
		        func __safeDI_t1Builder4(t3: T3x4) -> T5x4 {
		            func __safeDI_t4Builder(t3: T3x4) -> T4x4 {
		                let t6Builder = Instantiator<T6x4> {
		                    __safeDI_t6Builder(t5: $0)
		                }
		                let t3Alias: T3x4 = t3 // Declared as T4x4.t3Alias
		                return T4x4(t3: t3, t3Alias: t3Alias, t6Builder: t6Builder)
		            }
		            let t4Builder = Instantiator<T4x4> {
		                __safeDI_t4Builder(t3: $0)
		            }
		            func __safeDI_t6Builder(t5: T5x4?) -> T6x4 {
		                let t4Builder = Instantiator<T4x4> {
		                    __safeDI_t4Builder(t3: $0)
		                }
		                func __safeDI_t3Builder() -> T3x4 {
		                    T3x4()
		                }
		                let t3Builder = Instantiator<T3x4>(__safeDI_t3Builder)
		                let t3Alias: T3x4? = t3 // Declared as T6x4.t3Alias
		                return T6x4(t5: t5, t3Builder: t3Builder, t3Alias: t3Alias, t4Builder: t4Builder)
		            }
		            let t6Builder = Instantiator<T6x4> {
		                __safeDI_t6Builder(t5: $0)
		            }
		            return T5x4(t3: t3, t4Builder: t4Builder, t6Builder: t6Builder, t5: nil)
		        }
		        let t1Builder4 = Instantiator<T5x4> {
		            __safeDI_t1Builder4(t3: $0)
		        }
		        let t5Builder4 = Instantiator<T5x4> {
		            __safeDI_t1Builder4(t3: $0)
		        }
		        self.init(t1Builder1: t1Builder1, t5Builder1: t5Builder1, t1Builder2: t1Builder2, t5Builder2: t5Builder2, t1Builder3: t1Builder3, t5Builder3: t5Builder3, t1Builder4: t1Builder4, t5Builder4: t5Builder4)
		    }
		}
		""")
		#expect(generatedFiles["Other+SafeDI.swift"] == generatedFileHeader + """
		extension Other {
		    public convenience init() {
		        let t3 = T3x1()
		        self.init(t3: t3)
		    }
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsBuildersOfTheMemberMakingMateAgain_whenMemberBuildsAgainTheLoopItsMateReceives() async throws {
		// `Row` builds its own `Badge`, `screenBuilder` and `panelBuilder`, and the `Screen` it builds receives that
		// `panelBuilder` and `badge`. As in 2.4.5, `Row`'s function declares its own `Screen` function beside its
		// `_received` function of `panelBuilder`, which the `Screen` function's `panelBuilder` names: a `Screen` function at
		// the root's body would name the root's, which hands the `Screen` the root's `Panel` and `Badge`.
		let fixtureFiles = ["Root.swift": Self.receiveReadMemberBuildsAgainFixture]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let generatedFiles = try #require(output.generatedFiles)
		#expect(generatedFiles["Root+SafeDI.swift"] == generatedFileHeader + Self.receiveReadMemberBuildsAgainText)
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles.merging(["Root+SafeDI.swift": generatedFileHeader + Self.receiveReadMemberBuildsAgainTreeText]) { $1 }),
			probes: [
				DifferentialValueProbe("Root()"),
				DifferentialValueProbe(
					name: "panel and badge a row's screen reads",
					expression: "{ let root = Root(); let row = root.panelBuilder.instantiate().rowBuilder.instantiate(); let screen = row.screenBuilder.instantiate(); let panel = screen.panelBuilder.instantiate(); let deeper = screen.childBuilder.instantiate().screenBuilder.instantiate().panelBuilder.instantiate(); return [screen.badge === row.badge, panel.badge === row.badge, panel.badge === root.badge, deeper.badge === row.badge] }()",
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
	mutating func generate_readsBuildersOfTheMemberMakingMateAgain_whenMemberBuiltLazilyBuildsAgainTheLoopItsMateReceives() async throws {
		// `Panel` builds `Row` lazily. `Row` builds its own `Badge`, `screenBuilder` and `panelBuilder`, and the `Screen`
		// it builds receives that `panelBuilder` and `badge`. As in 2.4.5, `Row`'s function declares its own `Screen`
		// function beside its `_received` function of `panelBuilder`, which the `Screen` function's `panelBuilder` names: a
		// `Screen` function at the root's body would name the root's, which hands the `Screen` the root's `Panel` and `Badge`.
		let fixtureFiles = ["Root.swift": Self.receiveReadMemberBuildsAgainLazilyFixture]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let generatedFiles = try #require(output.generatedFiles)
		#expect(generatedFiles["Root+SafeDI.swift"] == generatedFileHeader + Self.receiveReadMemberBuildsAgainLazilyText)
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles.merging(["Root+SafeDI.swift": generatedFileHeader + Self.receiveReadMemberBuildsAgainLazilyTreeText]) { $1 }),
			probes: [
				DifferentialValueProbe("Root()"),
				DifferentialValueProbe(
					name: "panel and badge a row's screen reads",
					expression: "{ let root = Root(); let row = root.panelBuilder.instantiate().rowBuilder.instance; let screen = row.screenBuilder.instantiate(); let panel = screen.panelBuilder.instantiate(); let deeper = screen.childBuilder.instantiate().screenBuilder.instantiate().panelBuilder.instantiate(); return [screen.badge === row.badge, panel.badge === row.badge, panel.badge === root.badge, deeper.badge === row.badge] }()",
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
	mutating func generate_readsBuildersOfTheMemberMakingMateAgain_whenTwoMatesReceiveTheBuilderItMakesAgain() async throws {
		// `Child` receives `panelBuilder` too, so two mates read the label from different owners: the root's `Screen` and
		// its `Child` read the root's `panelBuilder`, and `Row`'s `Screen` and its `Child` read `Row`'s.
		// `Row` builds its own `Badge`, `screenBuilder` and `panelBuilder`, and the `Screen` it builds receives that
		// `panelBuilder` and `badge`. As in 2.4.5, `Row`'s function declares its own `Screen` function beside its
		// `_received` function of `panelBuilder`, which the `Screen` function's `panelBuilder` names: a `Screen` function at
		// the root's body would name the root's, which hands the `Screen` the root's `Panel` and `Badge`.
		let fixtureFiles = ["Root.swift": Self.receiveReadMemberBuildsAgainForTwoReadersFixture]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let generatedFiles = try #require(output.generatedFiles)
		#expect(generatedFiles["Root+SafeDI.swift"] == generatedFileHeader + Self.receiveReadMemberBuildsAgainForTwoReadersText)
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles.merging(["Root+SafeDI.swift": generatedFileHeader + Self.receiveReadMemberBuildsAgainForTwoReadersTreeText]) { $1 }),
			probes: [
				DifferentialValueProbe("Root()"),
				DifferentialValueProbe(
					name: "panels each screen and child reads",
					expression: "{ let root = Root(); let row = root.panelBuilder.instantiate().rowBuilder.instantiate(); let screen = row.screenBuilder.instantiate(); let panel = screen.panelBuilder.instantiate(); let deeper = screen.childBuilder.instantiate().screenBuilder.instantiate().panelBuilder.instantiate(); let rootScreen = root.screenBuilder.instantiate(); let rootChild = rootScreen.childBuilder.instantiate(); let rowChild = screen.childBuilder.instantiate(); return [screen.badge === row.badge, panel.badge === row.badge, panel.badge === root.badge, deeper.badge === row.badge, rootScreen.panelBuilder.instantiate().badge === root.badge, rootChild.panelBuilder.instantiate().badge === root.badge, rowChild.panelBuilder.instantiate().badge === row.badge] }()",
				),
			],
			// `Root()` meets the loop's builders at every lap, each described anew since a builder takes no identity, and
			// traverses more than the default 10,000 wrappers before each call is on its path twice.
			limits: DifferentialValueLimits(traversalsPerProbe: 100_000),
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
	mutating func generate_laysOutEachRootBodyOnce_whenRootsDepthAndWidthOfMembersMakingMatesAgainDouble() async throws {
		// Each root holds `receiveReadMemberBuildsAgainFixture`'s loop beneath `depth` links, with `width` rows on `Panel`
		// that each build the loop again. Nesting each row's `Screen` function where the row's `_received` function of
		// `screenBuilder` builds it adds no layout: no root's body is laid out again with the path key's nesting, however
		// many roots, links or rows there are.
		var layouts = [Int]()
		for (rootCount, depth, width) in [(1, 2, 2), (2, 2, 2), (1, 4, 2), (1, 2, 4)] {
			try await layouts.append(receiveReadMemberLayouts(rootCount: rootCount, depth: depth, width: width))
		}
		#expect(layouts == [0, 0, 0, 0])
	}

	@Test(arguments: [MultiModuleIntegration.moduleInfo, .swiftPackagePlugin])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRefusedRootBodyAgain_whenRootBuildersShareOneLoopFunctionOfTypesDeclaredInAnotherModule(integration: MultiModuleIntegration) async throws {
		// The loop's types are declared in `Loop`; `Root`, in `App`, holds two builders of `T5x1`, whose bodies share one
		// function. The function's read of `t3Alias` from inside `T6x1` resolves otherwise at the loop sibling `T4x1`, so
		// `App`'s root is laid out again, nested, as it is where every type is in one module.
		let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
		let output = try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.loopInAnotherModule, integration: integration, filesToDelete: &filesToDelete)
		}
		continuation.finish()
		var layouts = 0
		for await work in stream where work.step == .layingOutRootBodyNested {
			layouts += work.elementCount
		}
		#expect(layouts == 1)
		// Both builders call one function, `__safeDI_t1Builder1`, as in one module.
		let rootText = generatedFileHeader + """
		#if canImport(Loop)
		import Loop
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_t1Builder1(t3: T3x1) -> T5x1 {
		            func __safeDI_t4Builder(t3: T3x1) -> T4x1 {
		                let t6Builder = Instantiator<T6x1> {
		                    __safeDI_t6Builder(t5: $0)
		                }
		                let t3Alias: T3x1 = t3 // Declared as T4x1.t3Alias
		                return T4x1(t3: t3, t3Alias: t3Alias, t6Builder: t6Builder)
		            }
		            let t4Builder = Instantiator<T4x1> {
		                __safeDI_t4Builder(t3: $0)
		            }
		            func __safeDI_t6Builder(t5: T5x1?) -> T6x1 {
		                let t4Builder = Instantiator<T4x1> {
		                    __safeDI_t4Builder(t3: $0)
		                }
		                func __safeDI_t3Builder() -> T3x1 {
		                    T3x1()
		                }
		                let t3Builder = Instantiator<T3x1>(__safeDI_t3Builder)
		                let t3Alias: T3x1? = t3 // Declared as T6x1.t3Alias
		                return T6x1(t5: t5, t3Builder: t3Builder, t3Alias: t3Alias, t4Builder: t4Builder)
		            }
		            let t6Builder = Instantiator<T6x1> {
		                __safeDI_t6Builder(t5: $0)
		            }
		            return T5x1(t3: t3, t4Builder: t4Builder, t6Builder: t6Builder, t5: nil)
		        }
		        let t1Builder1 = Instantiator<T5x1> {
		            __safeDI_t1Builder1(t3: $0)
		        }
		        let t5Builder1 = Instantiator<T5x1> {
		            __safeDI_t1Builder1(t3: $0)
		        }
		        self.init(t1Builder1: t1Builder1, t5Builder1: t5Builder1)
		    }
		}
		"""
		#expect(output.modules["App"]?.generatedFiles == [integration == .moduleInfo ? "App.swift" : "Root+SafeDI.swift": rootText])
		#expect(output.modules["Loop"]?.generatedFiles == (integration == .moduleInfo ? ["Loop.swift": generatedFileHeader] : [:]))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsDeepOverrideToInnerMember_whenLoopMemberMakesAgainMateItsTypeDoesNotDeclare() async throws {
		// `T2` does not declare `t8Builder`, which `T4` beneath it receives. Its function takes the builder from its callers,
		// as 2.4.6's does, so each lap hands it the `T8` its caller holds: `T3.mock(t2Builder.t3Builder.t8Builder.t4Builder)`
		// reaches the `T4` that `T8` builds after `T2` was made again, where a builder `T2` made at its own place read the
		// mock root's field once the lap collapsed the places entered.
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: ["R.swift": Self.memberLackingOneMateFixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["R+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension T3 {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            t2Builder: T2.SafeDIMockConfiguration = .init(),
		            t8Builder: T8.SafeDIMockConfiguration = .init(),
		            t3: T3? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                t2Builder: t2Builder,
		                t8Builder: t8Builder
		            )
		            self.t3 = t3
		        }

		        var t2Builder: T2.SafeDIMockConfiguration { __safeDI_storage.t2Builder }
		        var t8Builder: T8.SafeDIMockConfiguration { __safeDI_storage.t8Builder }
		        let t3: T3?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                t2Builder: T2.SafeDIMockConfiguration,
		                t8Builder: T8.SafeDIMockConfiguration
		            ) {
		                self.t2Builder = t2Builder
		                self.t8Builder = t8Builder
		            }

		            let t2Builder: T2.SafeDIMockConfiguration
		            let t8Builder: T8.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> T3 {
		        let t3: T3? = safeDIOverrides.t3
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_t2Builder_received(__safeDI_entered: __safeDI_Entered<T2.SafeDIMockConfiguration>, __safeDI_T3_loopConfiguration: SafeDIOverrides, __safeDI_entered_t8Builder: __safeDI_Entered<T8.SafeDIMockConfiguration>, __safeDI_T3_loopConfiguration_t8Builder: SafeDIOverrides) -> T2 {
		            let t8Builder = Instantiator<T8> {
		                __safeDI_t8Builder_received_(__safeDI_entered: __safeDI_entered_t8Builder, __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration_t8Builder, __safeDI_entered_t2Builder: __safeDI_entered, __safeDI_T3_loopConfiguration_t2Builder: __safeDI_T3_loopConfiguration)
		            }
		            return __safeDI_t2Builder(t8Builder: t8Builder, __safeDI_entered: __safeDI_entered, __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration)
		        }
		        func __safeDI_t8Builder_received_(__safeDI_entered: __safeDI_Entered<T8.SafeDIMockConfiguration>, __safeDI_T3_loopConfiguration: SafeDIOverrides, __safeDI_entered_t2Builder: __safeDI_Entered<T2.SafeDIMockConfiguration>, __safeDI_T3_loopConfiguration_t2Builder: SafeDIOverrides) -> T8 {
		            let t2Builder = Instantiator<T2> {
		                __safeDI_t2Builder_received(__safeDI_entered: __safeDI_entered_t2Builder, __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration_t2Builder, __safeDI_entered_t8Builder: __safeDI_entered, __safeDI_T3_loopConfiguration_t8Builder: __safeDI_T3_loopConfiguration)
		            }
		            return __safeDI_t8Builder(t2Builder: t2Builder, __safeDI_entered: __safeDI_entered, __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration)
		        }
		        func __safeDI_t2Builder(t8Builder: Instantiator<T8>, __safeDI_entered: __safeDI_Entered<T2.SafeDIMockConfiguration>, __safeDI_T3_loopConfiguration: SafeDIOverrides) -> T2 {
		            let t2Builder = Instantiator<T2> { __safeDI_t2Builder(t8Builder: t8Builder, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_T3_loopConfiguration.t2Builder), __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration) }
		            let t3Builder = Instantiator<T3> { __safeDI_t3Builder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.t3Builder), __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration) }
		            let t4Builder = Instantiator<T4> {
		                __safeDI_t4Builder(t2Builder: t2Builder, t8Builder: t8Builder, safeDIOverrides: __safeDI_entered.configuration.t4Builder)
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t3Builder, t4Builder) } else { T2(t3Builder: t3Builder, t4Builder: t4Builder) }
		        }
		        func __safeDI_t3Builder(__safeDI_entered: __safeDI_Entered<T3.SafeDIMockConfiguration>, __safeDI_T3_loopConfiguration: SafeDIOverrides) -> T3 {
		            let t2Builder = Instantiator<T2> {
		                __safeDI_t2Builder_received_(__safeDI_entered: __safeDI_entered.entering(0, T2.SafeDIMockConfiguration()), __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration, __safeDI_entered_t8Builder: __safeDI_entered.entering(2, __safeDI_entered.configuration.t8Builder))
		            }
		            let t8Builder = Instantiator<T8> {
		                __safeDI_t8Builder_received(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.t8Builder), __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration, __safeDI_entered_t2Builder: __safeDI_entered.entering(0, T2.SafeDIMockConfiguration()))
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t2Builder, t8Builder) } else { T3(t2Builder: t2Builder, t8Builder: t8Builder) }
		        }
		        func __safeDI_t2Builder_received_(__safeDI_entered: __safeDI_Entered<T2.SafeDIMockConfiguration>, __safeDI_T3_loopConfiguration: SafeDIOverrides, __safeDI_entered_t8Builder: __safeDI_Entered<T8.SafeDIMockConfiguration>) -> T2 {
		            let t8Builder = Instantiator<T8> {
		                __safeDI_t8Builder_received(__safeDI_entered: __safeDI_entered_t8Builder, __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration, __safeDI_entered_t2Builder: __safeDI_entered)
		            }
		            return __safeDI_t2Builder(t8Builder: t8Builder, __safeDI_entered: __safeDI_entered, __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration)
		        }
		        func __safeDI_t8Builder_received(__safeDI_entered: __safeDI_Entered<T8.SafeDIMockConfiguration>, __safeDI_T3_loopConfiguration: SafeDIOverrides, __safeDI_entered_t2Builder: __safeDI_Entered<T2.SafeDIMockConfiguration>) -> T8 {
		            let t2Builder = Instantiator<T2> {
		                __safeDI_t2Builder_received_(__safeDI_entered: __safeDI_entered_t2Builder, __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration, __safeDI_entered_t8Builder: __safeDI_entered)
		            }
		            return __safeDI_t8Builder(t2Builder: t2Builder, __safeDI_entered: __safeDI_entered, __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration)
		        }
		        func __safeDI_t8Builder(t2Builder: Instantiator<T2>, __safeDI_entered: __safeDI_Entered<T8.SafeDIMockConfiguration>, __safeDI_T3_loopConfiguration: SafeDIOverrides) -> T8 {
		            let t8Builder = Instantiator<T8> { __safeDI_t8Builder(t2Builder: t2Builder, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_T3_loopConfiguration.t8Builder), __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration) }
		            let t4Builder = Instantiator<T4> {
		                __safeDI_t4Builder(t2Builder: t2Builder, t8Builder: t8Builder, safeDIOverrides: __safeDI_entered.configuration.t4Builder)
		            }
		            let t3Builder = Instantiator<T3> { __safeDI_t3Builder(__safeDI_entered: __safeDI_entered.entering(1, T3.SafeDIMockConfiguration()), __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t4Builder, t3Builder) } else { T8(t4Builder: t4Builder, t3Builder: t3Builder) }
		        }
		        func __safeDI_t4Builder(t2Builder: Instantiator<T2>, t8Builder: Instantiator<T8>, safeDIOverrides: ((Instantiator<T2>, T3?, Instantiator<T8>) -> T4)?) -> T4 {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder(t2Builder, t3, t8Builder) } else { T4(t2Builder: t2Builder, t3: t3, t8Builder: t8Builder) }
		        }
		        let t2Builder = Instantiator<T2> {
		            __safeDI_t2Builder_received(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.t2Builder), __safeDI_T3_loopConfiguration: safeDIOverrides, __safeDI_entered_t8Builder: __safeDI_entered.entering(2, safeDIOverrides.t8Builder), __safeDI_T3_loopConfiguration_t8Builder: safeDIOverrides)
		        }
		        let t8Builder = Instantiator<T8> {
		            __safeDI_t8Builder_received_(__safeDI_entered: __safeDI_entered.entering(2, safeDIOverrides.t8Builder), __safeDI_T3_loopConfiguration: safeDIOverrides, __safeDI_entered_t2Builder: __safeDI_entered.entering(0, safeDIOverrides.t2Builder), __safeDI_T3_loopConfiguration_t2Builder: safeDIOverrides)
		        }
		        return T3(t2Builder: t2Builder, t8Builder: t8Builder)
		    }
		}
		#endif

		#if DEBUG
		extension T3 {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            t8Builder: T8.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Instantiator<T2>, Instantiator<T8>) -> T3)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                t8Builder: t8Builder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var t8Builder: T8.SafeDIMockConfiguration { __safeDI_storage.t8Builder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<T2>, Instantiator<T8>) -> T3)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                t8Builder: T8.SafeDIMockConfiguration,
		                safeDIBuilder: ((Instantiator<T2>, Instantiator<T8>) -> T3)?
		            ) {
		                self.t8Builder = t8Builder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let t8Builder: T8.SafeDIMockConfiguration
		            let safeDIBuilder: ((Instantiator<T2>, Instantiator<T8>) -> T3)?
		        }
		    }
		}
		#endif

		#if DEBUG
		extension T4 {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            t2Builder: T2.SafeDIMockConfiguration = .init(),
		            t8Builder: T8.SafeDIMockConfiguration = .init(),
		            t3: T3? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                t2Builder: t2Builder,
		                t8Builder: t8Builder
		            )
		            self.t3 = t3
		        }

		        var t2Builder: T2.SafeDIMockConfiguration { __safeDI_storage.t2Builder }
		        var t8Builder: T8.SafeDIMockConfiguration { __safeDI_storage.t8Builder }
		        let t3: T3?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                t2Builder: T2.SafeDIMockConfiguration,
		                t8Builder: T8.SafeDIMockConfiguration
		            ) {
		                self.t2Builder = t2Builder
		                self.t8Builder = t8Builder
		            }

		            let t2Builder: T2.SafeDIMockConfiguration
		            let t8Builder: T8.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> T4 {
		        let t3: T3? = safeDIOverrides.t3
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_t2Builder_received(__safeDI_entered: __safeDI_Entered<T2.SafeDIMockConfiguration>, __safeDI_T4_loopConfiguration: SafeDIOverrides, __safeDI_entered_t8Builder: __safeDI_Entered<T8.SafeDIMockConfiguration>, __safeDI_T4_loopConfiguration_t8Builder: SafeDIOverrides) -> T2 {
		            let t8Builder = Instantiator<T8> {
		                __safeDI_t8Builder_received_(__safeDI_entered: __safeDI_entered_t8Builder, __safeDI_T4_loopConfiguration: __safeDI_T4_loopConfiguration_t8Builder, __safeDI_entered_t2Builder: __safeDI_entered, __safeDI_T4_loopConfiguration_t2Builder: __safeDI_T4_loopConfiguration)
		            }
		            return __safeDI_t2Builder(t8Builder: t8Builder, __safeDI_entered: __safeDI_entered, __safeDI_T4_loopConfiguration: __safeDI_T4_loopConfiguration)
		        }
		        func __safeDI_t8Builder_received_(__safeDI_entered: __safeDI_Entered<T8.SafeDIMockConfiguration>, __safeDI_T4_loopConfiguration: SafeDIOverrides, __safeDI_entered_t2Builder: __safeDI_Entered<T2.SafeDIMockConfiguration>, __safeDI_T4_loopConfiguration_t2Builder: SafeDIOverrides) -> T8 {
		            let t2Builder = Instantiator<T2> {
		                __safeDI_t2Builder_received(__safeDI_entered: __safeDI_entered_t2Builder, __safeDI_T4_loopConfiguration: __safeDI_T4_loopConfiguration_t2Builder, __safeDI_entered_t8Builder: __safeDI_entered, __safeDI_T4_loopConfiguration_t8Builder: __safeDI_T4_loopConfiguration)
		            }
		            return __safeDI_t8Builder(t2Builder: t2Builder, __safeDI_entered: __safeDI_entered, __safeDI_T4_loopConfiguration: __safeDI_T4_loopConfiguration)
		        }
		        func __safeDI_t2Builder(t8Builder: Instantiator<T8>, __safeDI_entered: __safeDI_Entered<T2.SafeDIMockConfiguration>, __safeDI_T4_loopConfiguration: SafeDIOverrides) -> T2 {
		            let t2Builder = Instantiator<T2> { __safeDI_t2Builder(t8Builder: t8Builder, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_T4_loopConfiguration.t2Builder), __safeDI_T4_loopConfiguration: __safeDI_T4_loopConfiguration) }
		            let t3Builder = Instantiator<T3> { __safeDI_t3Builder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.t3Builder), __safeDI_T4_loopConfiguration: __safeDI_T4_loopConfiguration) }
		            let t4Builder = Instantiator<T4> {
		                __safeDI_t4Builder(t2Builder: t2Builder, t8Builder: t8Builder, safeDIOverrides: __safeDI_entered.configuration.t4Builder)
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t3Builder, t4Builder) } else { T2(t3Builder: t3Builder, t4Builder: t4Builder) }
		        }
		        func __safeDI_t3Builder(__safeDI_entered: __safeDI_Entered<T3.SafeDIMockConfiguration>, __safeDI_T4_loopConfiguration: SafeDIOverrides) -> T3 {
		            let t2Builder = Instantiator<T2> {
		                __safeDI_t2Builder_received_(__safeDI_entered: __safeDI_entered.entering(0, T2.SafeDIMockConfiguration()), __safeDI_T4_loopConfiguration: __safeDI_T4_loopConfiguration, __safeDI_entered_t8Builder: __safeDI_entered.entering(2, __safeDI_entered.configuration.t8Builder))
		            }
		            let t8Builder = Instantiator<T8> {
		                __safeDI_t8Builder_received(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.t8Builder), __safeDI_T4_loopConfiguration: __safeDI_T4_loopConfiguration, __safeDI_entered_t2Builder: __safeDI_entered.entering(0, T2.SafeDIMockConfiguration()))
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t2Builder, t8Builder) } else { T3(t2Builder: t2Builder, t8Builder: t8Builder) }
		        }
		        func __safeDI_t2Builder_received_(__safeDI_entered: __safeDI_Entered<T2.SafeDIMockConfiguration>, __safeDI_T4_loopConfiguration: SafeDIOverrides, __safeDI_entered_t8Builder: __safeDI_Entered<T8.SafeDIMockConfiguration>) -> T2 {
		            let t8Builder = Instantiator<T8> {
		                __safeDI_t8Builder_received(__safeDI_entered: __safeDI_entered_t8Builder, __safeDI_T4_loopConfiguration: __safeDI_T4_loopConfiguration, __safeDI_entered_t2Builder: __safeDI_entered)
		            }
		            return __safeDI_t2Builder(t8Builder: t8Builder, __safeDI_entered: __safeDI_entered, __safeDI_T4_loopConfiguration: __safeDI_T4_loopConfiguration)
		        }
		        func __safeDI_t8Builder_received(__safeDI_entered: __safeDI_Entered<T8.SafeDIMockConfiguration>, __safeDI_T4_loopConfiguration: SafeDIOverrides, __safeDI_entered_t2Builder: __safeDI_Entered<T2.SafeDIMockConfiguration>) -> T8 {
		            let t2Builder = Instantiator<T2> {
		                __safeDI_t2Builder_received_(__safeDI_entered: __safeDI_entered_t2Builder, __safeDI_T4_loopConfiguration: __safeDI_T4_loopConfiguration, __safeDI_entered_t8Builder: __safeDI_entered)
		            }
		            return __safeDI_t8Builder(t2Builder: t2Builder, __safeDI_entered: __safeDI_entered, __safeDI_T4_loopConfiguration: __safeDI_T4_loopConfiguration)
		        }
		        func __safeDI_t8Builder(t2Builder: Instantiator<T2>, __safeDI_entered: __safeDI_Entered<T8.SafeDIMockConfiguration>, __safeDI_T4_loopConfiguration: SafeDIOverrides) -> T8 {
		            let t8Builder = Instantiator<T8> { __safeDI_t8Builder(t2Builder: t2Builder, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_T4_loopConfiguration.t8Builder), __safeDI_T4_loopConfiguration: __safeDI_T4_loopConfiguration) }
		            let t4Builder = Instantiator<T4> {
		                __safeDI_t4Builder(t2Builder: t2Builder, t8Builder: t8Builder, safeDIOverrides: __safeDI_entered.configuration.t4Builder)
		            }
		            let t3Builder = Instantiator<T3> { __safeDI_t3Builder(__safeDI_entered: __safeDI_entered.entering(1, T3.SafeDIMockConfiguration()), __safeDI_T4_loopConfiguration: __safeDI_T4_loopConfiguration) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t4Builder, t3Builder) } else { T8(t4Builder: t4Builder, t3Builder: t3Builder) }
		        }
		        func __safeDI_t4Builder(t2Builder: Instantiator<T2>, t8Builder: Instantiator<T8>, safeDIOverrides: ((Instantiator<T2>, T3?, Instantiator<T8>) -> T4)?) -> T4 {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder(t2Builder, t3, t8Builder) } else { T4(t2Builder: t2Builder, t3: t3, t8Builder: t8Builder) }
		        }
		        let t2Builder = Instantiator<T2> {
		            __safeDI_t2Builder_received(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.t2Builder), __safeDI_T4_loopConfiguration: safeDIOverrides, __safeDI_entered_t8Builder: __safeDI_entered.entering(2, safeDIOverrides.t8Builder), __safeDI_T4_loopConfiguration_t8Builder: safeDIOverrides)
		        }
		        let t8Builder = Instantiator<T8> {
		            __safeDI_t8Builder_received_(__safeDI_entered: __safeDI_entered.entering(2, safeDIOverrides.t8Builder), __safeDI_T4_loopConfiguration: safeDIOverrides, __safeDI_entered_t2Builder: __safeDI_entered.entering(0, safeDIOverrides.t2Builder), __safeDI_T4_loopConfiguration_t2Builder: safeDIOverrides)
		        }
		        return T4(t2Builder: t2Builder, t3: t3, t8Builder: t8Builder)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsEachMemberTheMateItsCallerHolds_whenTwoLoopMembersEachLackTheOthersBuilder() async throws {
		// `T2` lacks `t8Builder` and `T8` lacks `t2Builder`, both of which `T4` receives: each member's function takes the one
		// mate it lacks from its callers, and the `_received` function that makes one again hands it the other's own builder.
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: ["R.swift": Self.membersLackingEachOthersMateFixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["R+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension T3 {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            t8Builder: T8.SafeDIMockConfiguration = .init(),
		            t2Builder: T2.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                t8Builder: t8Builder,
		                t2Builder: t2Builder
		            )
		        }

		        var t8Builder: T8.SafeDIMockConfiguration { __safeDI_storage.t8Builder }
		        var t2Builder: T2.SafeDIMockConfiguration { __safeDI_storage.t2Builder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                t8Builder: T8.SafeDIMockConfiguration,
		                t2Builder: T2.SafeDIMockConfiguration
		            ) {
		                self.t8Builder = t8Builder
		                self.t2Builder = t2Builder
		            }

		            let t8Builder: T8.SafeDIMockConfiguration
		            let t2Builder: T2.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> T3 {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_t8Builder_received(__safeDI_entered: __safeDI_Entered<T8.SafeDIMockConfiguration>, __safeDI_T3_loopConfiguration: SafeDIOverrides, __safeDI_entered_t2Builder: __safeDI_Entered<T2.SafeDIMockConfiguration>, __safeDI_T3_loopConfiguration_t2Builder: SafeDIOverrides) -> T8 {
		            let t2Builder = Instantiator<T2> {
		                __safeDI_t2Builder_received_(__safeDI_entered: __safeDI_entered_t2Builder, __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration_t2Builder, __safeDI_entered_t8Builder: __safeDI_entered, __safeDI_T3_loopConfiguration_t8Builder: __safeDI_T3_loopConfiguration)
		            }
		            return __safeDI_t8Builder(t2Builder: t2Builder, __safeDI_entered: __safeDI_entered, __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration)
		        }
		        func __safeDI_t2Builder_received_(__safeDI_entered: __safeDI_Entered<T2.SafeDIMockConfiguration>, __safeDI_T3_loopConfiguration: SafeDIOverrides, __safeDI_entered_t8Builder: __safeDI_Entered<T8.SafeDIMockConfiguration>, __safeDI_T3_loopConfiguration_t8Builder: SafeDIOverrides) -> T2 {
		            let t8Builder = Instantiator<T8> {
		                __safeDI_t8Builder_received(__safeDI_entered: __safeDI_entered_t8Builder, __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration_t8Builder, __safeDI_entered_t2Builder: __safeDI_entered, __safeDI_T3_loopConfiguration_t2Builder: __safeDI_T3_loopConfiguration)
		            }
		            return __safeDI_t2Builder(t8Builder: t8Builder, __safeDI_entered: __safeDI_entered, __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration)
		        }
		        func __safeDI_t8Builder(t2Builder: Instantiator<T2>, __safeDI_entered: __safeDI_Entered<T8.SafeDIMockConfiguration>, __safeDI_T3_loopConfiguration: SafeDIOverrides) -> T8 {
		            let t8Builder = Instantiator<T8> { __safeDI_t8Builder(t2Builder: t2Builder, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_T3_loopConfiguration.t8Builder), __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration) }
		            let t3Builder = Instantiator<T3> { __safeDI_t3Builder(__safeDI_entered: __safeDI_entered.entering(1, T3.SafeDIMockConfiguration()), __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration) }
		            let t4Builder = Instantiator<T4> {
		                __safeDI_t4Builder(t8Builder: t8Builder, t2Builder: t2Builder, safeDIOverrides: __safeDI_entered.configuration.t4Builder)
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t3Builder, t4Builder) } else { T8(t3Builder: t3Builder, t4Builder: t4Builder) }
		        }
		        func __safeDI_t3Builder(__safeDI_entered: __safeDI_Entered<T3.SafeDIMockConfiguration>, __safeDI_T3_loopConfiguration: SafeDIOverrides) -> T3 {
		            let t8Builder = Instantiator<T8> {
		                __safeDI_t8Builder_received_(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.t8Builder), __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration, __safeDI_entered_t2Builder: __safeDI_entered.entering(2, T2.SafeDIMockConfiguration()))
		            }
		            let t2Builder = Instantiator<T2> {
		                __safeDI_t2Builder_received(__safeDI_entered: __safeDI_entered.entering(2, T2.SafeDIMockConfiguration()), __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration, __safeDI_entered_t8Builder: __safeDI_entered.entering(0, __safeDI_entered.configuration.t8Builder))
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t8Builder, t2Builder) } else { T3(t8Builder: t8Builder, t2Builder: t2Builder) }
		        }
		        func __safeDI_t8Builder_received_(__safeDI_entered: __safeDI_Entered<T8.SafeDIMockConfiguration>, __safeDI_T3_loopConfiguration: SafeDIOverrides, __safeDI_entered_t2Builder: __safeDI_Entered<T2.SafeDIMockConfiguration>) -> T8 {
		            let t2Builder = Instantiator<T2> {
		                __safeDI_t2Builder_received(__safeDI_entered: __safeDI_entered_t2Builder, __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration, __safeDI_entered_t8Builder: __safeDI_entered)
		            }
		            return __safeDI_t8Builder(t2Builder: t2Builder, __safeDI_entered: __safeDI_entered, __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration)
		        }
		        func __safeDI_t2Builder_received(__safeDI_entered: __safeDI_Entered<T2.SafeDIMockConfiguration>, __safeDI_T3_loopConfiguration: SafeDIOverrides, __safeDI_entered_t8Builder: __safeDI_Entered<T8.SafeDIMockConfiguration>) -> T2 {
		            let t8Builder = Instantiator<T8> {
		                __safeDI_t8Builder_received_(__safeDI_entered: __safeDI_entered_t8Builder, __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration, __safeDI_entered_t2Builder: __safeDI_entered)
		            }
		            return __safeDI_t2Builder(t8Builder: t8Builder, __safeDI_entered: __safeDI_entered, __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration)
		        }
		        func __safeDI_t2Builder(t8Builder: Instantiator<T8>, __safeDI_entered: __safeDI_Entered<T2.SafeDIMockConfiguration>, __safeDI_T3_loopConfiguration: SafeDIOverrides) -> T2 {
		            let t2Builder = Instantiator<T2> { __safeDI_t2Builder(t8Builder: t8Builder, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_T3_loopConfiguration.t2Builder), __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration) }
		            let t4Builder = Instantiator<T4> {
		                __safeDI_t4Builder(t8Builder: t8Builder, t2Builder: t2Builder, safeDIOverrides: __safeDI_entered.configuration.t4Builder)
		            }
		            let t3Builder = Instantiator<T3> { __safeDI_t3Builder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.t3Builder), __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t4Builder, t3Builder) } else { T2(t4Builder: t4Builder, t3Builder: t3Builder) }
		        }
		        func __safeDI_t4Builder(t8Builder: Instantiator<T8>, t2Builder: Instantiator<T2>, safeDIOverrides: ((Instantiator<T8>, Instantiator<T2>) -> T4)?) -> T4 {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder(t8Builder, t2Builder) } else { T4(t8Builder: t8Builder, t2Builder: t2Builder) }
		        }
		        let t8Builder = Instantiator<T8> {
		            __safeDI_t8Builder_received(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.t8Builder), __safeDI_T3_loopConfiguration: safeDIOverrides, __safeDI_entered_t2Builder: __safeDI_entered.entering(2, safeDIOverrides.t2Builder), __safeDI_T3_loopConfiguration_t2Builder: safeDIOverrides)
		        }
		        let t2Builder = Instantiator<T2> {
		            __safeDI_t2Builder_received_(__safeDI_entered: __safeDI_entered.entering(2, safeDIOverrides.t2Builder), __safeDI_T3_loopConfiguration: safeDIOverrides, __safeDI_entered_t8Builder: __safeDI_entered.entering(0, safeDIOverrides.t8Builder), __safeDI_T3_loopConfiguration_t8Builder: safeDIOverrides)
		        }
		        return T3(t8Builder: t8Builder, t2Builder: t2Builder)
		    }
		}
		#endif

		#if DEBUG
		extension T3 {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            t8Builder: T8.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Instantiator<T8>, Instantiator<T2>) -> T3)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                t8Builder: t8Builder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var t8Builder: T8.SafeDIMockConfiguration { __safeDI_storage.t8Builder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<T8>, Instantiator<T2>) -> T3)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                t8Builder: T8.SafeDIMockConfiguration,
		                safeDIBuilder: ((Instantiator<T8>, Instantiator<T2>) -> T3)?
		            ) {
		                self.t8Builder = t8Builder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let t8Builder: T8.SafeDIMockConfiguration
		            let safeDIBuilder: ((Instantiator<T8>, Instantiator<T2>) -> T3)?
		        }
		    }
		}
		#endif

		#if DEBUG
		extension T4 {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            t8Builder: T8.SafeDIMockConfiguration = .init(),
		            t2Builder: T2.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                t8Builder: t8Builder,
		                t2Builder: t2Builder
		            )
		        }

		        var t8Builder: T8.SafeDIMockConfiguration { __safeDI_storage.t8Builder }
		        var t2Builder: T2.SafeDIMockConfiguration { __safeDI_storage.t2Builder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                t8Builder: T8.SafeDIMockConfiguration,
		                t2Builder: T2.SafeDIMockConfiguration
		            ) {
		                self.t8Builder = t8Builder
		                self.t2Builder = t2Builder
		            }

		            let t8Builder: T8.SafeDIMockConfiguration
		            let t2Builder: T2.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> T4 {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_t8Builder_received(__safeDI_entered: __safeDI_Entered<T8.SafeDIMockConfiguration>, __safeDI_T4_loopConfiguration: SafeDIOverrides, __safeDI_entered_t2Builder: __safeDI_Entered<T2.SafeDIMockConfiguration>, __safeDI_T4_loopConfiguration_t2Builder: SafeDIOverrides) -> T8 {
		            let t2Builder = Instantiator<T2> {
		                __safeDI_t2Builder_received_(__safeDI_entered: __safeDI_entered_t2Builder, __safeDI_T4_loopConfiguration: __safeDI_T4_loopConfiguration_t2Builder, __safeDI_entered_t8Builder: __safeDI_entered, __safeDI_T4_loopConfiguration_t8Builder: __safeDI_T4_loopConfiguration)
		            }
		            return __safeDI_t8Builder(t2Builder: t2Builder, __safeDI_entered: __safeDI_entered, __safeDI_T4_loopConfiguration: __safeDI_T4_loopConfiguration)
		        }
		        func __safeDI_t2Builder_received_(__safeDI_entered: __safeDI_Entered<T2.SafeDIMockConfiguration>, __safeDI_T4_loopConfiguration: SafeDIOverrides, __safeDI_entered_t8Builder: __safeDI_Entered<T8.SafeDIMockConfiguration>, __safeDI_T4_loopConfiguration_t8Builder: SafeDIOverrides) -> T2 {
		            let t8Builder = Instantiator<T8> {
		                __safeDI_t8Builder_received(__safeDI_entered: __safeDI_entered_t8Builder, __safeDI_T4_loopConfiguration: __safeDI_T4_loopConfiguration_t8Builder, __safeDI_entered_t2Builder: __safeDI_entered, __safeDI_T4_loopConfiguration_t2Builder: __safeDI_T4_loopConfiguration)
		            }
		            return __safeDI_t2Builder(t8Builder: t8Builder, __safeDI_entered: __safeDI_entered, __safeDI_T4_loopConfiguration: __safeDI_T4_loopConfiguration)
		        }
		        func __safeDI_t8Builder(t2Builder: Instantiator<T2>, __safeDI_entered: __safeDI_Entered<T8.SafeDIMockConfiguration>, __safeDI_T4_loopConfiguration: SafeDIOverrides) -> T8 {
		            let t8Builder = Instantiator<T8> { __safeDI_t8Builder(t2Builder: t2Builder, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_T4_loopConfiguration.t8Builder), __safeDI_T4_loopConfiguration: __safeDI_T4_loopConfiguration) }
		            let t3Builder = Instantiator<T3> { __safeDI_t3Builder(__safeDI_entered: __safeDI_entered.entering(1, T3.SafeDIMockConfiguration()), __safeDI_T4_loopConfiguration: __safeDI_T4_loopConfiguration) }
		            let t4Builder = Instantiator<T4> {
		                __safeDI_t4Builder(t8Builder: t8Builder, t2Builder: t2Builder, safeDIOverrides: __safeDI_entered.configuration.t4Builder)
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t3Builder, t4Builder) } else { T8(t3Builder: t3Builder, t4Builder: t4Builder) }
		        }
		        func __safeDI_t3Builder(__safeDI_entered: __safeDI_Entered<T3.SafeDIMockConfiguration>, __safeDI_T4_loopConfiguration: SafeDIOverrides) -> T3 {
		            let t8Builder = Instantiator<T8> {
		                __safeDI_t8Builder_received_(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.t8Builder), __safeDI_T4_loopConfiguration: __safeDI_T4_loopConfiguration, __safeDI_entered_t2Builder: __safeDI_entered.entering(2, T2.SafeDIMockConfiguration()))
		            }
		            let t2Builder = Instantiator<T2> {
		                __safeDI_t2Builder_received(__safeDI_entered: __safeDI_entered.entering(2, T2.SafeDIMockConfiguration()), __safeDI_T4_loopConfiguration: __safeDI_T4_loopConfiguration, __safeDI_entered_t8Builder: __safeDI_entered.entering(0, __safeDI_entered.configuration.t8Builder))
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t8Builder, t2Builder) } else { T3(t8Builder: t8Builder, t2Builder: t2Builder) }
		        }
		        func __safeDI_t8Builder_received_(__safeDI_entered: __safeDI_Entered<T8.SafeDIMockConfiguration>, __safeDI_T4_loopConfiguration: SafeDIOverrides, __safeDI_entered_t2Builder: __safeDI_Entered<T2.SafeDIMockConfiguration>) -> T8 {
		            let t2Builder = Instantiator<T2> {
		                __safeDI_t2Builder_received(__safeDI_entered: __safeDI_entered_t2Builder, __safeDI_T4_loopConfiguration: __safeDI_T4_loopConfiguration, __safeDI_entered_t8Builder: __safeDI_entered)
		            }
		            return __safeDI_t8Builder(t2Builder: t2Builder, __safeDI_entered: __safeDI_entered, __safeDI_T4_loopConfiguration: __safeDI_T4_loopConfiguration)
		        }
		        func __safeDI_t2Builder_received(__safeDI_entered: __safeDI_Entered<T2.SafeDIMockConfiguration>, __safeDI_T4_loopConfiguration: SafeDIOverrides, __safeDI_entered_t8Builder: __safeDI_Entered<T8.SafeDIMockConfiguration>) -> T2 {
		            let t8Builder = Instantiator<T8> {
		                __safeDI_t8Builder_received_(__safeDI_entered: __safeDI_entered_t8Builder, __safeDI_T4_loopConfiguration: __safeDI_T4_loopConfiguration, __safeDI_entered_t2Builder: __safeDI_entered)
		            }
		            return __safeDI_t2Builder(t8Builder: t8Builder, __safeDI_entered: __safeDI_entered, __safeDI_T4_loopConfiguration: __safeDI_T4_loopConfiguration)
		        }
		        func __safeDI_t2Builder(t8Builder: Instantiator<T8>, __safeDI_entered: __safeDI_Entered<T2.SafeDIMockConfiguration>, __safeDI_T4_loopConfiguration: SafeDIOverrides) -> T2 {
		            let t2Builder = Instantiator<T2> { __safeDI_t2Builder(t8Builder: t8Builder, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_T4_loopConfiguration.t2Builder), __safeDI_T4_loopConfiguration: __safeDI_T4_loopConfiguration) }
		            let t4Builder = Instantiator<T4> {
		                __safeDI_t4Builder(t8Builder: t8Builder, t2Builder: t2Builder, safeDIOverrides: __safeDI_entered.configuration.t4Builder)
		            }
		            let t3Builder = Instantiator<T3> { __safeDI_t3Builder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.t3Builder), __safeDI_T4_loopConfiguration: __safeDI_T4_loopConfiguration) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t4Builder, t3Builder) } else { T2(t4Builder: t4Builder, t3Builder: t3Builder) }
		        }
		        func __safeDI_t4Builder(t8Builder: Instantiator<T8>, t2Builder: Instantiator<T2>, safeDIOverrides: ((Instantiator<T8>, Instantiator<T2>) -> T4)?) -> T4 {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder(t8Builder, t2Builder) } else { T4(t8Builder: t8Builder, t2Builder: t2Builder) }
		        }
		        let t8Builder = Instantiator<T8> {
		            __safeDI_t8Builder_received(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.t8Builder), __safeDI_T4_loopConfiguration: safeDIOverrides, __safeDI_entered_t2Builder: __safeDI_entered.entering(2, safeDIOverrides.t2Builder), __safeDI_T4_loopConfiguration_t2Builder: safeDIOverrides)
		        }
		        let t2Builder = Instantiator<T2> {
		            __safeDI_t2Builder_received_(__safeDI_entered: __safeDI_entered.entering(2, safeDIOverrides.t2Builder), __safeDI_T4_loopConfiguration: safeDIOverrides, __safeDI_entered_t8Builder: __safeDI_entered.entering(0, safeDIOverrides.t8Builder), __safeDI_T4_loopConfiguration_t8Builder: safeDIOverrides)
		        }
		        return T4(t8Builder: t8Builder, t2Builder: t2Builder)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles)")
	}

	@Test(arguments: Self.declarationOrders)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_writesTheSameCode_whenLoopMembersLackingAMateAreDeclaredInAnyOrder(order: [Int]) async throws {
		// Which mate a member takes from its callers is read from its type's own dependencies, never from the order the
		// loop's types are declared in: every order of the four declarations writes the code of the declared order.
		let declarations = Self.memberLackingOneMateFixture.components(separatedBy: "\n\n")
		let reordered = order.map { declarations[$0] }.joined(separator: "\n\n")
		let declaredOrder = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: ["R.swift": Self.memberLackingOneMateFixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: ["R.swift": reordered], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
		#expect(output.mockFiles == declaredOrder.mockFiles)
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_handsMatesOfMatesOnLinearlyInTheLoops_whenLoopsLackingAMateAreCopied() async throws {
		// Choosing the mate a member takes from its callers reads the member's own signature, and handing mates of mates on
		// copies arguments the body's `_received` calls write: copies of the loop, each with its own two mock roots, add the
		// same count each, so the work is linear in the loops, never in their product with the roots.
		var counts = [Int]()
		for copies in [1, 2, 4, 8] {
			await counts.append(try handingMatesOfMatesOnCountAndOutput(of: Self.copies(copies, of: Self.memberLackingOneMateFixture)).count)
		}
		#expect(counts[0] > 0)
		#expect(counts == [1, 2, 4, 8].map { $0 * counts[0] })
	}

	@Test(arguments: [["T3"], ["T3", "T4"], ["T3", "T4", "T8"]])
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_handsMatesOfMatesOnOncePerRootSharingTheLoop_whenRootsShareOneLoop(mockRoots: [String]) async throws {
		// Each mock root sharing the loop lays it out in its own file, reading only its own bodies' signatures and copying
		// only the arguments its own `_received` calls write: the count for roots sharing the loop is the sum of each
		// root's count alone, never a product of the roots with the loop.
		func fixture(mocking roots: [String]) -> String {
			var fixture = Self.memberLackingOneMateFixture.replacingOccurrences(of: "@Instantiable(generateMock: true)", with: "@Instantiable")
			for root in roots {
				fixture = fixture.replacingOccurrences(of: "@Instantiable\npublic final class \(root):", with: "@Instantiable(generateMock: true)\npublic final class \(root):")
			}
			return fixture
		}
		let count = try await handingMatesOfMatesOnCountAndOutput(of: fixture(mocking: mockRoots)).count
		var countsAlone = [Int]()
		for root in mockRoots {
			await countsAlone.append(try handingMatesOfMatesOnCountAndOutput(of: fixture(mocking: [root])).count)
		}
		#expect(countsAlone.allSatisfy { $0 > 0 })
		#expect(count == countsAlone.reduce(0, +))
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_handsMatesOfMatesOnNothing_whenMockRootBuildsTheLoopOneWay() async throws {
		// A chain of mocked types each building the next, whose last builds the loop, enters the loop one way: the rule
		// is for worlds built two ways, so the chain's roots add nothing to the count, however long the chain.
		var counts = [Int]()
		for length in [1, 2, 4, 8] {
			await counts.append(try handingMatesOfMatesOnCountAndOutput(of: Self.chainOfMockedTypes(length: length) + "\n\n" + Self.memberLackingOneMateFixture).count)
		}
		#expect(counts[0] > 0)
		#expect(counts == Array(repeating: counts[0], count: 4))
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_generatesMock_whenThreeLoopMembersEachLackTheNextOnesBuilder() async throws {
		// `T2` lacks `t8Builder`, `T8` lacks `t9Builder` and `T9` lacks `t2Builder`: a mate's `_received` function made at a
		// caller's place would need a third member's place, which no caller holds, so the ring keeps making each mate again
		// at the member's top and its mock is generated, never refused.
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: ["R.swift": Self.ringOfMembersEachLackingTheNextFixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["R+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension T3 {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            t2Builder: T2.SafeDIMockConfiguration = .init(),
		            t8Builder: T8.SafeDIMockConfiguration = .init(),
		            t9Builder: T9.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                t2Builder: t2Builder,
		                t8Builder: t8Builder,
		                t9Builder: t9Builder
		            )
		        }

		        var t2Builder: T2.SafeDIMockConfiguration { __safeDI_storage.t2Builder }
		        var t8Builder: T8.SafeDIMockConfiguration { __safeDI_storage.t8Builder }
		        var t9Builder: T9.SafeDIMockConfiguration { __safeDI_storage.t9Builder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                t2Builder: T2.SafeDIMockConfiguration,
		                t8Builder: T8.SafeDIMockConfiguration,
		                t9Builder: T9.SafeDIMockConfiguration
		            ) {
		                self.t2Builder = t2Builder
		                self.t8Builder = t8Builder
		                self.t9Builder = t9Builder
		            }

		            let t2Builder: T2.SafeDIMockConfiguration
		            let t8Builder: T8.SafeDIMockConfiguration
		            let t9Builder: T9.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> T3 {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_t2Builder_received(__safeDI_entered: __safeDI_Entered<T2.SafeDIMockConfiguration>, __safeDI_T3_loopConfiguration: SafeDIOverrides) -> T2 {
		            __safeDI_t2Builder(__safeDI_entered: __safeDI_entered, __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration)
		        }
		        func __safeDI_t2Builder(__safeDI_entered: __safeDI_Entered<T2.SafeDIMockConfiguration>, __safeDI_T3_loopConfiguration: SafeDIOverrides) -> T2 {
		            let t8Builder = Instantiator<T8> {
		                __safeDI_t8Builder_received(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_T3_loopConfiguration.t8Builder), __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration)
		            }
		            let t3Builder = Instantiator<T3> { __safeDI_t3Builder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.t3Builder), __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration) }
		            let ta = Instantiator<TA> {
		                __safeDI_ta(t8Builder: t8Builder, safeDIOverrides: __safeDI_entered.configuration.ta)
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t3Builder, ta) } else { T2(t3Builder: t3Builder, ta: ta) }
		        }
		        func __safeDI_t3Builder(__safeDI_entered: __safeDI_Entered<T3.SafeDIMockConfiguration>, __safeDI_T3_loopConfiguration: SafeDIOverrides) -> T3 {
		            let t2Builder = Instantiator<T2> {
		                __safeDI_t2Builder_received(__safeDI_entered: __safeDI_entered.entering(0, T2.SafeDIMockConfiguration()), __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration)
		            }
		            let t8Builder = Instantiator<T8> {
		                __safeDI_t8Builder_received(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.t8Builder), __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration)
		            }
		            let t9Builder = Instantiator<T9> {
		                __safeDI_t9Builder_received(__safeDI_entered: __safeDI_entered.entering(3, __safeDI_entered.configuration.t9Builder), __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration)
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t2Builder, t8Builder, t9Builder) } else { T3(t2Builder: t2Builder, t8Builder: t8Builder, t9Builder: t9Builder) }
		        }
		        func __safeDI_t8Builder_received(__safeDI_entered: __safeDI_Entered<T8.SafeDIMockConfiguration>, __safeDI_T3_loopConfiguration: SafeDIOverrides) -> T8 {
		            __safeDI_t8Builder(__safeDI_entered: __safeDI_entered, __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration)
		        }
		        func __safeDI_t8Builder(__safeDI_entered: __safeDI_Entered<T8.SafeDIMockConfiguration>, __safeDI_T3_loopConfiguration: SafeDIOverrides) -> T8 {
		            let t9Builder = Instantiator<T9> {
		                __safeDI_t9Builder_received(__safeDI_entered: __safeDI_entered.entering(3, __safeDI_T3_loopConfiguration.t9Builder), __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration)
		            }
		            let t3Builder = Instantiator<T3> { __safeDI_t3Builder(__safeDI_entered: __safeDI_entered.entering(1, T3.SafeDIMockConfiguration()), __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration) }
		            let tb = Instantiator<TB> {
		                __safeDI_tb(t9Builder: t9Builder, safeDIOverrides: __safeDI_entered.configuration.tb)
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t3Builder, tb) } else { T8(t3Builder: t3Builder, tb: tb) }
		        }
		        func __safeDI_t9Builder_received(__safeDI_entered: __safeDI_Entered<T9.SafeDIMockConfiguration>, __safeDI_T3_loopConfiguration: SafeDIOverrides) -> T9 {
		            __safeDI_t9Builder(__safeDI_entered: __safeDI_entered, __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration)
		        }
		        func __safeDI_t9Builder(__safeDI_entered: __safeDI_Entered<T9.SafeDIMockConfiguration>, __safeDI_T3_loopConfiguration: SafeDIOverrides) -> T9 {
		            let t2Builder = Instantiator<T2> {
		                __safeDI_t2Builder_received(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_T3_loopConfiguration.t2Builder), __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration)
		            }
		            let t3Builder = Instantiator<T3> { __safeDI_t3Builder(__safeDI_entered: __safeDI_entered.entering(1, T3.SafeDIMockConfiguration()), __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration) }
		            let tc = Instantiator<TC> {
		                __safeDI_tc(t2Builder: t2Builder, safeDIOverrides: __safeDI_entered.configuration.tc)
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t3Builder, tc) } else { T9(t3Builder: t3Builder, tc: tc) }
		        }
		        func __safeDI_tb(t9Builder: Instantiator<T9>, safeDIOverrides: ((Instantiator<T9>) -> TB)?) -> TB {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder(t9Builder) } else { TB(t9Builder: t9Builder) }
		        }
		        func __safeDI_tc(t2Builder: Instantiator<T2>, safeDIOverrides: ((Instantiator<T2>) -> TC)?) -> TC {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder(t2Builder) } else { TC(t2Builder: t2Builder) }
		        }
		        func __safeDI_ta(t8Builder: Instantiator<T8>, safeDIOverrides: ((Instantiator<T8>) -> TA)?) -> TA {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder(t8Builder) } else { TA(t8Builder: t8Builder) }
		        }
		        let t2Builder = Instantiator<T2> {
		            __safeDI_t2Builder_received(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.t2Builder), __safeDI_T3_loopConfiguration: safeDIOverrides)
		        }
		        let t8Builder = Instantiator<T8> {
		            __safeDI_t8Builder_received(__safeDI_entered: __safeDI_entered.entering(2, safeDIOverrides.t8Builder), __safeDI_T3_loopConfiguration: safeDIOverrides)
		        }
		        let t9Builder = Instantiator<T9> {
		            __safeDI_t9Builder_received(__safeDI_entered: __safeDI_entered.entering(3, safeDIOverrides.t9Builder), __safeDI_T3_loopConfiguration: safeDIOverrides)
		        }
		        return T3(t2Builder: t2Builder, t8Builder: t8Builder, t9Builder: t9Builder)
		    }
		}
		#endif

		#if DEBUG
		extension T3 {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            t8Builder: T8.SafeDIMockConfiguration = .init(),
		            t9Builder: T9.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Instantiator<T2>, Instantiator<T8>, Instantiator<T9>) -> T3)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                t8Builder: t8Builder,
		                t9Builder: t9Builder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var t8Builder: T8.SafeDIMockConfiguration { __safeDI_storage.t8Builder }
		        var t9Builder: T9.SafeDIMockConfiguration { __safeDI_storage.t9Builder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<T2>, Instantiator<T8>, Instantiator<T9>) -> T3)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                t8Builder: T8.SafeDIMockConfiguration,
		                t9Builder: T9.SafeDIMockConfiguration,
		                safeDIBuilder: ((Instantiator<T2>, Instantiator<T8>, Instantiator<T9>) -> T3)?
		            ) {
		                self.t8Builder = t8Builder
		                self.t9Builder = t9Builder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let t8Builder: T8.SafeDIMockConfiguration
		            let t9Builder: T9.SafeDIMockConfiguration
		            let safeDIBuilder: ((Instantiator<T2>, Instantiator<T8>, Instantiator<T9>) -> T3)?
		        }
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_joinsMateLabelIntoReceivedFunctionParameterNamesWithoutBackticks_whenMutualPairsMateLabelIsKeyword() async throws {
		// `T2` and `T8` each lack the other's builder, and `T8`'s builder is labeled `default`, a keyword: the `_received`
		// functions take the mate's places as `__safeDI_entered_default`, joined without the label's backticks, which compiles.
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: ["R.swift": Self.membersLackingEachOthersMateLabeledByKeywordFixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["R+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension T3 {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            `default`: T8.SafeDIMockConfiguration = .init(),
		            t2Builder: T2.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                default: `default`,
		                t2Builder: t2Builder
		            )
		        }

		        var `default`: T8.SafeDIMockConfiguration { __safeDI_storage.`default` }
		        var t2Builder: T2.SafeDIMockConfiguration { __safeDI_storage.t2Builder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                `default`: T8.SafeDIMockConfiguration,
		                t2Builder: T2.SafeDIMockConfiguration
		            ) {
		                self.`default` = `default`
		                self.t2Builder = t2Builder
		            }

		            let `default`: T8.SafeDIMockConfiguration
		            let t2Builder: T2.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> T3 {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_default_received(__safeDI_entered: __safeDI_Entered<T8.SafeDIMockConfiguration>, __safeDI_T3_loopConfiguration: SafeDIOverrides, __safeDI_entered_t2Builder: __safeDI_Entered<T2.SafeDIMockConfiguration>, __safeDI_T3_loopConfiguration_t2Builder: SafeDIOverrides) -> T8 {
		            let t2Builder = Instantiator<T2> {
		                __safeDI_t2Builder_received_(__safeDI_entered: __safeDI_entered_t2Builder, __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration_t2Builder, __safeDI_entered_default: __safeDI_entered, __safeDI_T3_loopConfiguration_default: __safeDI_T3_loopConfiguration)
		            }
		            return __safeDI_default(t2Builder: t2Builder, __safeDI_entered: __safeDI_entered, __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration)
		        }
		        func __safeDI_t2Builder_received_(__safeDI_entered: __safeDI_Entered<T2.SafeDIMockConfiguration>, __safeDI_T3_loopConfiguration: SafeDIOverrides, __safeDI_entered_default: __safeDI_Entered<T8.SafeDIMockConfiguration>, __safeDI_T3_loopConfiguration_default: SafeDIOverrides) -> T2 {
		            let `default` = Instantiator<T8> {
		                __safeDI_default_received(__safeDI_entered: __safeDI_entered_default, __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration_default, __safeDI_entered_t2Builder: __safeDI_entered, __safeDI_T3_loopConfiguration_t2Builder: __safeDI_T3_loopConfiguration)
		            }
		            return __safeDI_t2Builder(default: `default`, __safeDI_entered: __safeDI_entered, __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration)
		        }
		        func __safeDI_default(t2Builder: Instantiator<T2>, __safeDI_entered: __safeDI_Entered<T8.SafeDIMockConfiguration>, __safeDI_T3_loopConfiguration: SafeDIOverrides) -> T8 {
		            let `default` = Instantiator<T8> { __safeDI_default(t2Builder: t2Builder, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_T3_loopConfiguration.`default`), __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration) }
		            let t3Builder = Instantiator<T3> { __safeDI_t3Builder(__safeDI_entered: __safeDI_entered.entering(1, T3.SafeDIMockConfiguration()), __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration) }
		            let t4Builder = Instantiator<T4> {
		                __safeDI_t4Builder(default: `default`, t2Builder: t2Builder, safeDIOverrides: __safeDI_entered.configuration.t4Builder)
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t3Builder, t4Builder) } else { T8(t3Builder: t3Builder, t4Builder: t4Builder) }
		        }
		        func __safeDI_t3Builder(__safeDI_entered: __safeDI_Entered<T3.SafeDIMockConfiguration>, __safeDI_T3_loopConfiguration: SafeDIOverrides) -> T3 {
		            let `default` = Instantiator<T8> {
		                __safeDI_default_received_(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.`default`), __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration, __safeDI_entered_t2Builder: __safeDI_entered.entering(2, T2.SafeDIMockConfiguration()))
		            }
		            let t2Builder = Instantiator<T2> {
		                __safeDI_t2Builder_received(__safeDI_entered: __safeDI_entered.entering(2, T2.SafeDIMockConfiguration()), __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration, __safeDI_entered_default: __safeDI_entered.entering(0, __safeDI_entered.configuration.`default`))
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(`default`, t2Builder) } else { T3(default: `default`, t2Builder: t2Builder) }
		        }
		        func __safeDI_default_received_(__safeDI_entered: __safeDI_Entered<T8.SafeDIMockConfiguration>, __safeDI_T3_loopConfiguration: SafeDIOverrides, __safeDI_entered_t2Builder: __safeDI_Entered<T2.SafeDIMockConfiguration>) -> T8 {
		            let t2Builder = Instantiator<T2> {
		                __safeDI_t2Builder_received(__safeDI_entered: __safeDI_entered_t2Builder, __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration, __safeDI_entered_default: __safeDI_entered)
		            }
		            return __safeDI_default(t2Builder: t2Builder, __safeDI_entered: __safeDI_entered, __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration)
		        }
		        func __safeDI_t2Builder_received(__safeDI_entered: __safeDI_Entered<T2.SafeDIMockConfiguration>, __safeDI_T3_loopConfiguration: SafeDIOverrides, __safeDI_entered_default: __safeDI_Entered<T8.SafeDIMockConfiguration>) -> T2 {
		            let `default` = Instantiator<T8> {
		                __safeDI_default_received_(__safeDI_entered: __safeDI_entered_default, __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration, __safeDI_entered_t2Builder: __safeDI_entered)
		            }
		            return __safeDI_t2Builder(default: `default`, __safeDI_entered: __safeDI_entered, __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration)
		        }
		        func __safeDI_t2Builder(`default`: Instantiator<T8>, __safeDI_entered: __safeDI_Entered<T2.SafeDIMockConfiguration>, __safeDI_T3_loopConfiguration: SafeDIOverrides) -> T2 {
		            let t2Builder = Instantiator<T2> { __safeDI_t2Builder(default: `default`, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_T3_loopConfiguration.t2Builder), __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration) }
		            let t4Builder = Instantiator<T4> {
		                __safeDI_t4Builder(default: `default`, t2Builder: t2Builder, safeDIOverrides: __safeDI_entered.configuration.t4Builder)
		            }
		            let t3Builder = Instantiator<T3> { __safeDI_t3Builder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.t3Builder), __safeDI_T3_loopConfiguration: __safeDI_T3_loopConfiguration) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t4Builder, t3Builder) } else { T2(t4Builder: t4Builder, t3Builder: t3Builder) }
		        }
		        func __safeDI_t4Builder(`default`: Instantiator<T8>, t2Builder: Instantiator<T2>, safeDIOverrides: ((Instantiator<T8>, Instantiator<T2>) -> T4)?) -> T4 {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder(`default`, t2Builder) } else { T4(default: `default`, t2Builder: t2Builder) }
		        }
		        let `default` = Instantiator<T8> {
		            __safeDI_default_received(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.`default`), __safeDI_T3_loopConfiguration: safeDIOverrides, __safeDI_entered_t2Builder: __safeDI_entered.entering(2, safeDIOverrides.t2Builder), __safeDI_T3_loopConfiguration_t2Builder: safeDIOverrides)
		        }
		        let t2Builder = Instantiator<T2> {
		            __safeDI_t2Builder_received_(__safeDI_entered: __safeDI_entered.entering(2, safeDIOverrides.t2Builder), __safeDI_T3_loopConfiguration: safeDIOverrides, __safeDI_entered_default: __safeDI_entered.entering(0, safeDIOverrides.`default`), __safeDI_T3_loopConfiguration_default: safeDIOverrides)
		        }
		        return T3(default: `default`, t2Builder: t2Builder)
		    }
		}
		#endif

		#if DEBUG
		extension T3 {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            `default`: T8.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Instantiator<T8>, Instantiator<T2>) -> T3)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                default: `default`,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var `default`: T8.SafeDIMockConfiguration { __safeDI_storage.`default` }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<T8>, Instantiator<T2>) -> T3)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                `default`: T8.SafeDIMockConfiguration,
		                safeDIBuilder: ((Instantiator<T8>, Instantiator<T2>) -> T3)?
		            ) {
		                self.`default` = `default`
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let `default`: T8.SafeDIMockConfiguration
		            let safeDIBuilder: ((Instantiator<T8>, Instantiator<T2>) -> T3)?
		        }
		    }
		}
		#endif

		#if DEBUG
		extension T4 {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            `default`: T8.SafeDIMockConfiguration = .init(),
		            t2Builder: T2.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                default: `default`,
		                t2Builder: t2Builder
		            )
		        }

		        var `default`: T8.SafeDIMockConfiguration { __safeDI_storage.`default` }
		        var t2Builder: T2.SafeDIMockConfiguration { __safeDI_storage.t2Builder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                `default`: T8.SafeDIMockConfiguration,
		                t2Builder: T2.SafeDIMockConfiguration
		            ) {
		                self.`default` = `default`
		                self.t2Builder = t2Builder
		            }

		            let `default`: T8.SafeDIMockConfiguration
		            let t2Builder: T2.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> T4 {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_default_received(__safeDI_entered: __safeDI_Entered<T8.SafeDIMockConfiguration>, __safeDI_T4_loopConfiguration: SafeDIOverrides, __safeDI_entered_t2Builder: __safeDI_Entered<T2.SafeDIMockConfiguration>, __safeDI_T4_loopConfiguration_t2Builder: SafeDIOverrides) -> T8 {
		            let t2Builder = Instantiator<T2> {
		                __safeDI_t2Builder_received_(__safeDI_entered: __safeDI_entered_t2Builder, __safeDI_T4_loopConfiguration: __safeDI_T4_loopConfiguration_t2Builder, __safeDI_entered_default: __safeDI_entered, __safeDI_T4_loopConfiguration_default: __safeDI_T4_loopConfiguration)
		            }
		            return __safeDI_default(t2Builder: t2Builder, __safeDI_entered: __safeDI_entered, __safeDI_T4_loopConfiguration: __safeDI_T4_loopConfiguration)
		        }
		        func __safeDI_t2Builder_received_(__safeDI_entered: __safeDI_Entered<T2.SafeDIMockConfiguration>, __safeDI_T4_loopConfiguration: SafeDIOverrides, __safeDI_entered_default: __safeDI_Entered<T8.SafeDIMockConfiguration>, __safeDI_T4_loopConfiguration_default: SafeDIOverrides) -> T2 {
		            let `default` = Instantiator<T8> {
		                __safeDI_default_received(__safeDI_entered: __safeDI_entered_default, __safeDI_T4_loopConfiguration: __safeDI_T4_loopConfiguration_default, __safeDI_entered_t2Builder: __safeDI_entered, __safeDI_T4_loopConfiguration_t2Builder: __safeDI_T4_loopConfiguration)
		            }
		            return __safeDI_t2Builder(default: `default`, __safeDI_entered: __safeDI_entered, __safeDI_T4_loopConfiguration: __safeDI_T4_loopConfiguration)
		        }
		        func __safeDI_default(t2Builder: Instantiator<T2>, __safeDI_entered: __safeDI_Entered<T8.SafeDIMockConfiguration>, __safeDI_T4_loopConfiguration: SafeDIOverrides) -> T8 {
		            let `default` = Instantiator<T8> { __safeDI_default(t2Builder: t2Builder, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_T4_loopConfiguration.`default`), __safeDI_T4_loopConfiguration: __safeDI_T4_loopConfiguration) }
		            let t3Builder = Instantiator<T3> { __safeDI_t3Builder(__safeDI_entered: __safeDI_entered.entering(1, T3.SafeDIMockConfiguration()), __safeDI_T4_loopConfiguration: __safeDI_T4_loopConfiguration) }
		            let t4Builder = Instantiator<T4> {
		                __safeDI_t4Builder(default: `default`, t2Builder: t2Builder, safeDIOverrides: __safeDI_entered.configuration.t4Builder)
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t3Builder, t4Builder) } else { T8(t3Builder: t3Builder, t4Builder: t4Builder) }
		        }
		        func __safeDI_t3Builder(__safeDI_entered: __safeDI_Entered<T3.SafeDIMockConfiguration>, __safeDI_T4_loopConfiguration: SafeDIOverrides) -> T3 {
		            let `default` = Instantiator<T8> {
		                __safeDI_default_received_(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.`default`), __safeDI_T4_loopConfiguration: __safeDI_T4_loopConfiguration, __safeDI_entered_t2Builder: __safeDI_entered.entering(2, T2.SafeDIMockConfiguration()))
		            }
		            let t2Builder = Instantiator<T2> {
		                __safeDI_t2Builder_received(__safeDI_entered: __safeDI_entered.entering(2, T2.SafeDIMockConfiguration()), __safeDI_T4_loopConfiguration: __safeDI_T4_loopConfiguration, __safeDI_entered_default: __safeDI_entered.entering(0, __safeDI_entered.configuration.`default`))
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(`default`, t2Builder) } else { T3(default: `default`, t2Builder: t2Builder) }
		        }
		        func __safeDI_default_received_(__safeDI_entered: __safeDI_Entered<T8.SafeDIMockConfiguration>, __safeDI_T4_loopConfiguration: SafeDIOverrides, __safeDI_entered_t2Builder: __safeDI_Entered<T2.SafeDIMockConfiguration>) -> T8 {
		            let t2Builder = Instantiator<T2> {
		                __safeDI_t2Builder_received(__safeDI_entered: __safeDI_entered_t2Builder, __safeDI_T4_loopConfiguration: __safeDI_T4_loopConfiguration, __safeDI_entered_default: __safeDI_entered)
		            }
		            return __safeDI_default(t2Builder: t2Builder, __safeDI_entered: __safeDI_entered, __safeDI_T4_loopConfiguration: __safeDI_T4_loopConfiguration)
		        }
		        func __safeDI_t2Builder_received(__safeDI_entered: __safeDI_Entered<T2.SafeDIMockConfiguration>, __safeDI_T4_loopConfiguration: SafeDIOverrides, __safeDI_entered_default: __safeDI_Entered<T8.SafeDIMockConfiguration>) -> T2 {
		            let `default` = Instantiator<T8> {
		                __safeDI_default_received_(__safeDI_entered: __safeDI_entered_default, __safeDI_T4_loopConfiguration: __safeDI_T4_loopConfiguration, __safeDI_entered_t2Builder: __safeDI_entered)
		            }
		            return __safeDI_t2Builder(default: `default`, __safeDI_entered: __safeDI_entered, __safeDI_T4_loopConfiguration: __safeDI_T4_loopConfiguration)
		        }
		        func __safeDI_t2Builder(`default`: Instantiator<T8>, __safeDI_entered: __safeDI_Entered<T2.SafeDIMockConfiguration>, __safeDI_T4_loopConfiguration: SafeDIOverrides) -> T2 {
		            let t2Builder = Instantiator<T2> { __safeDI_t2Builder(default: `default`, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_T4_loopConfiguration.t2Builder), __safeDI_T4_loopConfiguration: __safeDI_T4_loopConfiguration) }
		            let t4Builder = Instantiator<T4> {
		                __safeDI_t4Builder(default: `default`, t2Builder: t2Builder, safeDIOverrides: __safeDI_entered.configuration.t4Builder)
		            }
		            let t3Builder = Instantiator<T3> { __safeDI_t3Builder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.t3Builder), __safeDI_T4_loopConfiguration: __safeDI_T4_loopConfiguration) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t4Builder, t3Builder) } else { T2(t4Builder: t4Builder, t3Builder: t3Builder) }
		        }
		        func __safeDI_t4Builder(`default`: Instantiator<T8>, t2Builder: Instantiator<T2>, safeDIOverrides: ((Instantiator<T8>, Instantiator<T2>) -> T4)?) -> T4 {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder(`default`, t2Builder) } else { T4(default: `default`, t2Builder: t2Builder) }
		        }
		        let `default` = Instantiator<T8> {
		            __safeDI_default_received(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.`default`), __safeDI_T4_loopConfiguration: safeDIOverrides, __safeDI_entered_t2Builder: __safeDI_entered.entering(2, safeDIOverrides.t2Builder), __safeDI_T4_loopConfiguration_t2Builder: safeDIOverrides)
		        }
		        let t2Builder = Instantiator<T2> {
		            __safeDI_t2Builder_received_(__safeDI_entered: __safeDI_entered.entering(2, safeDIOverrides.t2Builder), __safeDI_T4_loopConfiguration: safeDIOverrides, __safeDI_entered_default: __safeDI_entered.entering(0, safeDIOverrides.`default`), __safeDI_T4_loopConfiguration_default: safeDIOverrides)
		        }
		        return T4(default: `default`, t2Builder: t2Builder)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_makesPromotedMateAgainAtMembersTop_whenPublicMockPromotesTheMateTheMemberLacks() async throws {
		// `A` makes `Root` again, whose public mock promotes `aBuilder` and `bBuilder`; `B` receives `aBuilder`, which `Kid`
		// declares. A mate the public mock promotes is read from `mock()`'s parameters where the loop is entered from the
		// mock itself, and made again where it is entered through `Kid`, which declares its own: it is never taken from a
		// caller's place.
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: ["R.swift": Self.publicMockPromotingLoopMatesFixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["R+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    nonisolated public struct SafeDIOverrides {
		        public init(
		            kid: __safeDI_Kid_MockConfiguration = .init(),
		            aBuilder: __safeDI_A_MockConfiguration = .init(),
		            bBuilder: ((Instantiator<A>) -> B)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                kid: kid,
		                aBuilder: aBuilder,
		                bBuilder: bBuilder
		            )
		        }

		        public var kid: __safeDI_Kid_MockConfiguration { __safeDI_storage.kid }
		        public var aBuilder: __safeDI_A_MockConfiguration { __safeDI_storage.aBuilder }
		        public var bBuilder: ((Instantiator<A>) -> B)? { __safeDI_storage.bBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                kid: __safeDI_Kid_MockConfiguration,
		                aBuilder: __safeDI_A_MockConfiguration,
		                bBuilder: ((Instantiator<A>) -> B)?
		            ) {
		                self.kid = kid
		                self.aBuilder = aBuilder
		                self.bBuilder = bBuilder
		            }

		            let kid: __safeDI_Kid_MockConfiguration
		            let aBuilder: __safeDI_A_MockConfiguration
		            let bBuilder: ((Instantiator<A>) -> B)?
		        }
		    }

		    public static func mock(
		        aBuilder: Instantiator<A>? = nil,
		        bBuilder: Instantiator<B>? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        Root.__safeDI_mock(aBuilder: aBuilder, bBuilder: bBuilder, safeDIOverrides: safeDIOverrides)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        aBuilder: Instantiator<A>? = nil,
		        bBuilder: Instantiator<B>? = nil,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        final class __safeDI_Made<Configuration> {
		            init(_ make: @escaping () -> Configuration) {
		                self.make = make
		            }
		            lazy var configuration: Configuration = make()
		            let make: () -> Configuration
		        }
		        struct __safeDI_Configured<Configuration> {
		            let made: __safeDI_Made<Configuration>
		        }
		        final class __safeDI_Place {
		            let slot: Int?
		            let isNearestOfType: Bool
		            let configured: Any
		            let above: __safeDI_Place?
		            let jump: __safeDI_Place?
		            let nearestOfTypeAbove: __safeDI_Place?
		            let configuredType: ObjectIdentifier
		            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		            let depth: Int
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: Any, above: __safeDI_Place?) {
		                self.slot = slot
		                self.isNearestOfType = isNearestOfType
		                self.configured = configured
		                self.above = above
		                let depthAbove = above?.depth ?? 0
		                let near = above?.jump
		                let nearDepth = near?.depth ?? 0
		                depth = depthAbove + 1
		                jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		                let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                nearestOfTypeAbove = nearestAbove
		                configuredType = ObjectIdentifier(type(of: configured))
		                if isNearestOfType, let nearestAbove {
		                    var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		                    nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		                    nearestOfEachTypeAbove = nearestOfEachType
		                } else {
		                    nearestOfEachTypeAbove = [:]
		                }
		                let word = slot.map { $0 >> 6 } ?? -1
		                let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		                entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		            }
		            func has(_ slot: Int) -> Bool {
		                let bit: UInt64 = 1 << UInt64(slot & 63)
		                switch slot >> 6 {
		                case 0: return entered0 & bit != 0
		                default: return false
		                }
		            }
		        }
		        struct __safeDI_Entered<Configuration> {
		            init(configuration: @autoclosure @escaping () -> Configuration, top: __safeDI_Place? = nil) {
		                self.init(made: __safeDI_Made(configuration), top: top)
		            }
		            init(made: __safeDI_Made<Configuration>, top: __safeDI_Place?) {
		                self.made = made
		                self.top = top
		            }
		            let made: __safeDI_Made<Configuration>
		            var configuration: Configuration { made.configuration }
		            let top: __safeDI_Place?
		            func nearest<Handed>(_: Handed.Type) -> __safeDI_Made<Handed>? {
		                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
		                return found.made
		            }
		            func entering<Handed>(_ slot: Int, _ handed: @autoclosure @escaping () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_Configured<Handed> {
		                        return .init(made: found.made, top: place)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(made: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(made: nearest), above: top))
		                }
		                let made = __safeDI_Made(handed)
		                return .init(made: made, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(made: made), above: top))
		            }
		            func passing<Handed>(_ handed: @autoclosure @escaping () -> Handed) -> __safeDI_Entered<Handed> {
		                .init(made: __safeDI_Made(handed), top: top)
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        nonisolated struct __safeDI_Root_LoopOverrides {
		            let aBuilder: __safeDI_A_MockConfiguration?
		            let bBuilder: ((Instantiator<A>) -> B)?
		            let __safeDI_entersFromMock_aBuilder: Bool
		        }
		        func __safeDI_kid(__safeDI_entered: __safeDI_Entered<__safeDI_Kid_MockConfiguration>) -> Kid {
		            let aBuilder = Instantiator<A> {
		                __safeDI_aBuilder_received(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_A_MockConfiguration()), __safeDI_Root_loopConfiguration: __safeDI_Root_LoopOverrides(aBuilder: nil, bBuilder: __safeDI_entered.configuration.bBuilder, __safeDI_entersFromMock_aBuilder: false))
		            }
		            let bBuilder = Instantiator<B> {
		                __safeDI_bBuilder_received(__safeDI_entered: __safeDI_entered.passing(__safeDI_entered.configuration.bBuilder), __safeDI_Root_loopConfiguration: __safeDI_Root_LoopOverrides(aBuilder: nil, bBuilder: __safeDI_entered.configuration.bBuilder, __safeDI_entersFromMock_aBuilder: false))
		            }
		            return Kid.__safeDI_init(aBuilder: aBuilder, bBuilder: bBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        func __safeDI_aBuilder_received(__safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>, __safeDI_Root_loopConfiguration: __safeDI_Root_LoopOverrides) -> A {
		            __safeDI_aBuilder(__safeDI_entered: __safeDI_entered, __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration)
		        }
		        func __safeDI_aBuilder(__safeDI_entered: __safeDI_Entered<__safeDI_A_MockConfiguration>, __safeDI_Root_loopConfiguration: __safeDI_Root_LoopOverrides) -> A {
		            let aBuilder = Instantiator<A> { __safeDI_aBuilder(__safeDI_entered: __safeDI_Root_loopConfiguration.aBuilder.map { __safeDI_entered.entering(1, $0) } ?? __safeDI_entered.entering(1, __safeDI_A_MockConfiguration()), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration) }
		            let bBuilder = if __safeDI_Root_loopConfiguration.__safeDI_entersFromMock_aBuilder, let bBuilder { bBuilder } else { Instantiator<B> {
		                __safeDI_bBuilder_received(__safeDI_entered: __safeDI_entered.passing(__safeDI_Root_loopConfiguration.bBuilder), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration)
		            } }
		            let rootBuilder = Instantiator<Root> { __safeDI_rootBuilder(aBuilder: aBuilder, bBuilder: bBuilder, __safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.rootBuilder)) }
		            return A.__safeDI_init(rootBuilder: rootBuilder, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        func __safeDI_rootBuilder(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>, __safeDI_entered: __safeDI_Entered<__safeDI_Root_MockConfiguration>) -> Root {
		            let kid: Kid = __safeDI_kid(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.kid))
		            return Root.__safeDI_init(aBuilder: aBuilder, bBuilder: bBuilder, kid: kid, safeDIBuilder: __safeDI_entered.configuration.safeDIBuilder)
		        }
		        func __safeDI_bBuilder(__safeDI_entered: __safeDI_Entered<((Instantiator<A>) -> B)?>, __safeDI_Root_loopConfiguration: __safeDI_Root_LoopOverrides) -> B {
		            let aBuilder = if __safeDI_Root_loopConfiguration.__safeDI_entersFromMock_aBuilder, let aBuilder { aBuilder } else { Instantiator<A> {
		                __safeDI_aBuilder_received(__safeDI_entered: __safeDI_Root_loopConfiguration.aBuilder.map { __safeDI_entered.entering(1, $0) } ?? __safeDI_entered.entering(1, __safeDI_A_MockConfiguration()), __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration)
		            } }
		            return if let safeDIBuilder = __safeDI_entered.configuration { safeDIBuilder(aBuilder) } else { B(aBuilder: aBuilder) }
		        }
		        func __safeDI_bBuilder_received(__safeDI_entered: __safeDI_Entered<((Instantiator<A>) -> B)?>, __safeDI_Root_loopConfiguration: __safeDI_Root_LoopOverrides) -> B {
		            __safeDI_bBuilder(__safeDI_entered: __safeDI_entered, __safeDI_Root_loopConfiguration: __safeDI_Root_loopConfiguration)
		        }
		        let kid: Kid = __safeDI_kid(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.kid))
		        let aBuilder = if let aBuilder { aBuilder } else { Instantiator<A> {
		            __safeDI_aBuilder_received(__safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.aBuilder), __safeDI_Root_loopConfiguration: __safeDI_Root_LoopOverrides(aBuilder: safeDIOverrides.aBuilder, bBuilder: safeDIOverrides.bBuilder, __safeDI_entersFromMock_aBuilder: true))
		        } }
		        let bBuilder = if let bBuilder { bBuilder } else { Instantiator<B> {
		            __safeDI_bBuilder_received(__safeDI_entered: __safeDI_entered.passing(safeDIOverrides.bBuilder), __safeDI_Root_loopConfiguration: __safeDI_Root_LoopOverrides(aBuilder: safeDIOverrides.aBuilder, bBuilder: safeDIOverrides.bBuilder, __safeDI_entersFromMock_aBuilder: true))
		        } }
		        return Root(aBuilder: aBuilder, bBuilder: bBuilder, kid: kid)
		    }
		}

		extension Root {
		    public enum __safeDI_Root_mock_DC87377F9DD950EC {}
		}
		#endif
		""", "Unexpected output \(output.mockFiles)")
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_handsMatesOfMatesOnLinearlyInTheChain_whenOneMockRootBuildsAChainOfLoopsBuiltTwoWays() async throws {
		// One mock root, `T3x1`, builds a chain of loops, each loop's `T3` building the next loop's: the root's world is
		// built two ways and holds every loop of the chain. Settling which members are paired reads only the members that
		// take their level, never every variant of the world, so the count is the chain's length times one loop's.
		var counts = [Int]()
		for length in [1, 2, 4, 8] {
			await counts.append(try handingMatesOfMatesOnCountAndOutput(of: Self.chainOfLoopsLackingEachOthersMate(length: length, mockingEveryType: false)).count)
		}
		#expect(counts[0] > 0)
		#expect(counts == [1, 2, 4, 8].map { $0 * counts[0] })
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_handsMatesOfMatesOnOnceForEachMockRootsOwnLoops_whenEveryTypeOfTheChainOfLoopsIsMocked() async throws {
		// Every type of the chain is mocked: each mock root's world holds the loops from its own down, which its file
		// writes, and reads each of them once, so the count is the sum of each root's count alone, never more.
		let count = try await handingMatesOfMatesOnCountAndOutput(of: Self.chainOfLoopsLackingEachOthersMate(length: 4, mockingEveryType: true)).count
		var countsAlone = 0
		for link in 1...4 {
			for type in ["T3", "T4"] {
				let fixture = Self.chainOfLoopsLackingEachOthersMate(length: 4, mockingEveryType: false)
					.replacingOccurrences(of: "@Instantiable(generateMock: true)", with: "@Instantiable")
					.replacingOccurrences(of: "@Instantiable\npublic final class \(type)x\(link):", with: "@Instantiable(generateMock: true)\npublic final class \(type)x\(link):")
				countsAlone += try await handingMatesOfMatesOnCountAndOutput(of: fixture).count
			}
		}
		#expect(count > 0)
		#expect(count == countsAlone)
	}

	// MARK: Private

	/// What `.handingMatesOfMatesOn` counts while generating `fixture`'s code, and the code.
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func handingMatesOfMatesOnCountAndOutput(of fixture: String) async throws -> (count: Int, output: TestOutput) {
		let workTotals = GenerationWorkTotals()
		let output = try await GenerationWork.$observer.withValue(workTotals.observer) {
			// The code is what the hand tests compare; these count how it is placed.
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: ["R.swift": fixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
		}
		var count = 0
		for work in workTotals.recorded where work.step == .handingMatesOfMatesOn {
			count += work.elementCount
		}
		return (count, output)
	}

	/// `count` copies of `fixture`, each of its types `T2`, `T3`, `T4` and `T8` renamed with the copy's number.
	private static func copies(_ count: Int, of fixture: String) -> String {
		(1...count).map { copy in
			fixture.replacingOccurrences(of: #"\bT([2348])\b"#, with: "T$1x\(copy)", options: .regularExpression)
		}.joined(separator: "\n\n")
	}

	/// A chain of `length` mocked types, each building the next, whose last builds `T3`.
	private static func chainOfMockedTypes(length: Int) -> String {
		(1...length).map { link in
			let next = link == length ? (type: "T3", label: "t3Builder") : (type: "Link\(link + 1)", label: "link\(link + 1)Builder")
			return """
			@Instantiable(generateMock: true)
			public final class Link\(link): Instantiable {
			    public init(\(next.label): Instantiator<\(next.type)>) { self.\(next.label) = \(next.label) }
			    @Instantiated let \(next.label): Instantiator<\(next.type)>
			}
			"""
		}.joined(separator: "\n\n")
	}

	/// Every order of `memberLackingOneMateFixture`'s four declarations.
	private static let declarationOrders: [[Int]] = {
		func permutations(of elements: [Int]) -> [[Int]] {
			guard elements.count > 1 else { return [elements] }
			return elements.indices.flatMap { index in
				var rest = elements
				let first = rest.remove(at: index)
				return permutations(of: rest).map { [first] + $0 }
			}
		}
		return permutations(of: [0, 1, 2, 3])
	}()

	/// A ring of three loop members, each lacking the next one's builder, which a type beneath it receives.
	private static let ringOfMembersEachLackingTheNextFixture = """
	@Instantiable
	public final class T2: Instantiable {
	    public init(t3Builder: Instantiator<T3>, ta: Instantiator<TA>) {
	        self.t3Builder = t3Builder
	        self.ta = ta
	    }
	    @Instantiated let t3Builder: Instantiator<T3>
	    @Instantiated let ta: Instantiator<TA>
	}

	@Instantiable(generateMock: true)
	public final class T3: Instantiable {
	    public init(t2Builder: Instantiator<T2>, t8Builder: Instantiator<T8>, t9Builder: Instantiator<T9>) {
	        self.t2Builder = t2Builder
	        self.t8Builder = t8Builder
	        self.t9Builder = t9Builder
	    }
	    @Instantiated let t2Builder: Instantiator<T2>
	    @Instantiated let t8Builder: Instantiator<T8>
	    @Instantiated let t9Builder: Instantiator<T9>
	}

	@Instantiable
	public final class T8: Instantiable {
	    public init(t3Builder: Instantiator<T3>, tb: Instantiator<TB>) {
	        self.t3Builder = t3Builder
	        self.tb = tb
	    }
	    @Instantiated let t3Builder: Instantiator<T3>
	    @Instantiated let tb: Instantiator<TB>
	}

	@Instantiable
	public final class T9: Instantiable {
	    public init(t3Builder: Instantiator<T3>, tc: Instantiator<TC>) {
	        self.t3Builder = t3Builder
	        self.tc = tc
	    }
	    @Instantiated let t3Builder: Instantiator<T3>
	    @Instantiated let tc: Instantiator<TC>
	}

	@Instantiable
	public final class TA: Instantiable {
	    public init(t8Builder: Instantiator<T8>) {
	        self.t8Builder = t8Builder
	    }
	    @Received let t8Builder: Instantiator<T8>
	}

	@Instantiable
	public final class TB: Instantiable {
	    public init(t9Builder: Instantiator<T9>) {
	        self.t9Builder = t9Builder
	    }
	    @Received let t9Builder: Instantiator<T9>
	}

	@Instantiable
	public final class TC: Instantiable {
	    public init(t2Builder: Instantiator<T2>) {
	        self.t2Builder = t2Builder
	    }
	    @Received let t2Builder: Instantiator<T2>
	}
	"""

	/// The loop of builders of queue row r157: `T2` and `T8` each build `T3` and `T4`, `T3` builds `T2` and `T8`, and `T4`
	/// receives `t2Builder` and `t8Builder`. `T2` does not declare `t8Builder`, so it is the one mate `T2` makes again that
	/// its type does not declare.
	private static let memberLackingOneMateFixture = """
	@Instantiable
	public final class T2: Instantiable {
	    public init(t3Builder: Instantiator<T3>, t4Builder: Instantiator<T4>) { self.t3Builder = t3Builder; self.t4Builder = t4Builder }
	    @Instantiated let t3Builder: Instantiator<T3>
	    @Instantiated let t4Builder: Instantiator<T4>
	}

	@Instantiable(generateMock: true)
	public final class T3: Instantiable {
	    public init(t2Builder: Instantiator<T2>, t8Builder: Instantiator<T8>) { self.t2Builder = t2Builder; self.t8Builder = t8Builder }
	    @Instantiated let t2Builder: Instantiator<T2>
	    @Instantiated let t8Builder: Instantiator<T8>
	}

	@Instantiable
	public final class T8: Instantiable {
	    public init(t4Builder: Instantiator<T4>, t3Builder: Instantiator<T3>) { self.t4Builder = t4Builder; self.t3Builder = t3Builder }
	    @Instantiated let t4Builder: Instantiator<T4>
	    @Instantiated let t3Builder: Instantiator<T3>
	}

	@Instantiable(generateMock: true)
	public final class T4: Instantiable {
	    public init(t2Builder: Instantiator<T2>, t3: T3?, t8Builder: Instantiator<T8>) { self.t2Builder = t2Builder; self.t3 = t3; self.t8Builder = t8Builder }
	    @Received let t2Builder: Instantiator<T2>
	    @Received(onlyIfAvailable: true) let t3: T3?
	    @Received let t8Builder: Instantiator<T8>
	}
	"""

	/// `length` copies of `membersLackingEachOthersMateFixture`, each copy's `T3` also building the next copy's: with
	/// `mockingEveryType` every copy's `T3` and `T4` are mocked, else only the first copy's `T3`.
	private static func chainOfLoopsLackingEachOthersMate(length: Int, mockingEveryType: Bool) -> String {
		var chain = copies(length, of: membersLackingEachOthersMateFixture)
		if !mockingEveryType {
			chain = chain
				.replacingOccurrences(of: "@Instantiable(generateMock: true)", with: "@Instantiable")
				.replacingOccurrences(of: "@Instantiable\npublic final class T3x1:", with: "@Instantiable(generateMock: true)\npublic final class T3x1:")
		}
		for link in 1..<length {
			chain = chain.replacingOccurrences(
				of: "public final class T3x\(link): Instantiable {\n    public init(t8Builder: Instantiator<T8x\(link)>, t2Builder: Instantiator<T2x\(link)>) { self.t8Builder = t8Builder; self.t2Builder = t2Builder }",
				with: "public final class T3x\(link): Instantiable {\n    public init(t8Builder: Instantiator<T8x\(link)>, t2Builder: Instantiator<T2x\(link)>, nextBuilder: Instantiator<T3x\(link + 1)>) { self.t8Builder = t8Builder; self.t2Builder = t2Builder; self.nextBuilder = nextBuilder }\n    @Instantiated let nextBuilder: Instantiator<T3x\(link + 1)>",
			)
		}
		return chain
	}

	/// `memberLackingOneMateFixture` with `T4` receiving no `T3` and the members' declarations swapped: `T2` lacks
	/// `t8Builder` and `T8` lacks `t2Builder`, each the other's.
	private static let membersLackingEachOthersMateFixture = """
	@Instantiable
	public final class T2: Instantiable {
	    public init(t4Builder: Instantiator<T4>, t3Builder: Instantiator<T3>) { self.t4Builder = t4Builder; self.t3Builder = t3Builder }
	    @Instantiated let t4Builder: Instantiator<T4>
	    @Instantiated let t3Builder: Instantiator<T3>
	}

	@Instantiable(generateMock: true)
	public final class T3: Instantiable {
	    public init(t8Builder: Instantiator<T8>, t2Builder: Instantiator<T2>) { self.t8Builder = t8Builder; self.t2Builder = t2Builder }
	    @Instantiated let t8Builder: Instantiator<T8>
	    @Instantiated let t2Builder: Instantiator<T2>
	}

	@Instantiable
	public final class T8: Instantiable {
	    public init(t3Builder: Instantiator<T3>, t4Builder: Instantiator<T4>) { self.t3Builder = t3Builder; self.t4Builder = t4Builder }
	    @Instantiated let t3Builder: Instantiator<T3>
	    @Instantiated let t4Builder: Instantiator<T4>
	}

	@Instantiable(generateMock: true)
	public final class T4: Instantiable {
	    public init(t8Builder: Instantiator<T8>, t2Builder: Instantiator<T2>) { self.t8Builder = t8Builder; self.t2Builder = t2Builder }
	    @Received let t8Builder: Instantiator<T8>
	    @Received let t2Builder: Instantiator<T2>
	}
	"""

	/// `membersLackingEachOthersMateFixture` with `T8`'s builder labeled `default`, a keyword.
	private static let membersLackingEachOthersMateLabeledByKeywordFixture = membersLackingEachOthersMateFixture
		.replacingOccurrences(of: "self.t8Builder = t8Builder", with: "self.`default` = `default`")
		.replacingOccurrences(of: "let t8Builder:", with: "let `default`:")
		.replacingOccurrences(of: "t8Builder: Instantiator<T8>", with: "`default`: Instantiator<T8>")

	/// A loop of `A` and `B` beneath a public mock's root, which `A` makes again and which promotes both builders.
	private static let publicMockPromotingLoopMatesFixture = """
	@Instantiable(generateMock: .public)
	public final class Root: Instantiable {
	    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>, kid: Kid) { self.aBuilder = aBuilder; self.bBuilder = bBuilder; self.kid = kid; }
	    @Received let aBuilder: Instantiator<A>
	    @Received let bBuilder: Instantiator<B>
	    @Instantiated let kid: Kid
	}
	@Instantiable
	public final class Kid: Instantiable {
	    public init(aBuilder: Instantiator<A>, bBuilder: Instantiator<B>) { self.aBuilder = aBuilder; self.bBuilder = bBuilder; }
	    @Instantiated let aBuilder: Instantiator<A>
	    @Instantiated let bBuilder: Instantiator<B>
	}
	@Instantiable
	public final class A: Instantiable {
	    public init(rootBuilder: Instantiator<Root>) { self.rootBuilder = rootBuilder; }
	    @Instantiated let rootBuilder: Instantiator<Root>
	}
	@Instantiable
	public final class B: Instantiable {
	    public init(aBuilder: Instantiator<A>) { self.aBuilder = aBuilder; }
	    @Received let aBuilder: Instantiator<A>
	}
	"""

	private var filesToDelete: [URL]

	/// Row 190's shape with the loop's types in `Loop` and `Root`, holding two builders of `T5x1`, in `App`.
	private static let loopInAnotherModule = [
		ModuleFixture(name: "Loop", packageName: "pkg", swiftFileContentByFilePath: ["Loop.swift": """
		@Instantiable
		public final class T3x1: Instantiable {
		    public init() {}
		}

		@Instantiable
		public final class T5x1: Instantiable {
		    public init(t3: T3x1, t4Builder: Instantiator<T4x1>, t6Builder: Instantiator<T6x1>, t5: T4x1?) { self.t3 = t3; self.t4Builder = t4Builder; self.t6Builder = t6Builder; self.t5 = t5 }
		    @Received(onlyIfAvailable: true) public let t5: T4x1?
		    @Forwarded public let t3: T3x1
		    @Instantiated public let t4Builder: Instantiator<T4x1>
		    @Instantiated public let t6Builder: Instantiator<T6x1>
		}

		@Instantiable
		public final class T4x1: Instantiable {
		    public init(t3: T3x1, t3Alias: T3x1, t6Builder: Instantiator<T6x1>?) { self.t3 = t3; self.t3Alias = t3Alias; self.t6Builder = t6Builder }
		    @Received(fulfilledByDependencyNamed: "t3", ofType: T3x1.self) public let t3Alias: T3x1
		    @Forwarded public let t3: T3x1
		    @Received(onlyIfAvailable: true) public let t6Builder: Instantiator<T6x1>?
		}

		@Instantiable
		public final class T6x1: Instantiable {
		    public init(t5: T5x1?, t3Builder: Instantiator<T3x1>, t3Alias: T3x1?, t4Builder: Instantiator<T4x1>) { self.t5 = t5; self.t3Builder = t3Builder; self.t3Alias = t3Alias; self.t4Builder = t4Builder }
		    @Forwarded public let t5: T5x1?
		    @Instantiated public let t3Builder: Instantiator<T3x1>
		    @Received(fulfilledByDependencyNamed: "t3", ofType: T3x1.self, onlyIfAvailable: true) public let t3Alias: T3x1?
		    @Received public let t4Builder: Instantiator<T4x1>
		}
		"""]),
		ModuleFixture(name: "App", packageName: "pkg", swiftFileContentByFilePath: ["Root.swift": """
		import Loop

		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
		    public init(t1Builder1: Instantiator<T5x1>, t5Builder1: Instantiator<T5x1>) { self.t1Builder1 = t1Builder1; self.t5Builder1 = t5Builder1 }
		    @Instantiated public let t1Builder1: Instantiator<T5x1>
		    @Instantiated public let t5Builder1: Instantiator<T5x1>
		}
		"""], dependencies: ["Loop"]),
	]

	/// Generates a `Root` holding `pairCount` copies of `builderSharedByTwoRootBuildersFixture`'s shape, each with a loop of
	/// its own, beside `Other`, whose first layout reads every value where the path key does. Returns how many times a root
	/// body was laid out again, nested (`GenerationWork.layingOutRootBodyNested`), and the generated files. The retry nests
	/// every function, not one loop at a time, so a root's body is laid out again once whatever `pairCount` is, and
	/// `Other`'s not at all. `executeSafeDIToolTest` throws on a refusal, so returning means `Root` was generated.

	private mutating func rootBodyLayoutsAndGeneratedFiles(pairCount: Int) async throws -> (layouts: Int, generatedFiles: [String: String]) {
		let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
		let output = try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await executeSafeDIToolTest(
				swiftFileContent: [],
				swiftFileContentByFilePath: ["Root.swift": Self.builderPairsSharingLoopFunctions(pairCount: pairCount), "Other.swift": Self.rootBuildingLoopTypePlainly],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		continuation.finish()
		var layouts = 0
		for await work in stream where work.step == .layingOutRootBodyNested {
			layouts += work.elementCount
		}
		return (layouts, try #require(output.generatedFiles))
	}

	/// Generates `receiveReadMembers(rootCount:depth:width:)` and returns how many times a root body was laid out again,
	/// nested (`GenerationWork.layingOutRootBodyNested`). `executeSafeDIToolTest` throws on a refusal, so returning means
	/// every root was generated.
	private mutating func receiveReadMemberLayouts(rootCount: Int, depth: Int, width: Int) async throws -> Int {
		let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
		let output = try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await executeSafeDIToolTest(
				swiftFileContent: [],
				swiftFileContentByFilePath: ["Root.swift": Self.receiveReadMembers(rootCount: rootCount, depth: depth, width: width)],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		continuation.finish()
		var layouts = 0
		for await work in stream where work.step == .layingOutRootBodyNested {
			layouts += work.elementCount
		}
		_ = try #require(output.generatedFiles)
		return layouts
	}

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
	                AnyPanel(__safeDI_anyPanelBuilder(panelBuilder: panelBuilder))
	            }
	            return Hub(readerBuilder: readerBuilder, anyPanelBuilder: anyPanelBuilder)
	        }
	        func __safeDI_anyPanelBuilder(panelBuilder: Instantiator<Panel>) -> Panel {
	            func __safeDI_hubBuilder_received() -> Hub {
	                let openerBuilder = Instantiator<Opener>(__safeDI_openerBuilder_received)
	                return __safeDI_hubBuilder(openerBuilder: openerBuilder, panelBuilder: panelBuilder)
	            }
	            let hubBuilder = Instantiator<Hub>(__safeDI_hubBuilder_received)
	            return Panel(hubBuilder: hubBuilder)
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
	                AnyPanel(__safeDI_anyPanelBuilder(panelBuilder: panelBuilder))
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

	/// A root's body that wraps a loop's mates through `_received` functions, one of which a mate's function calls.
	private static let rowCallingFunctionOfRootsNameFixture = """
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
	    @Received let badge: Badge
	}
	@Instantiable
	public final class Child: Instantiable {
	    public init(panelBuilder: Instantiator<Panel>) { self.panelBuilder = panelBuilder }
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
	    public init(childBuilder: Instantiator<Child>, otherPanelBuilder: Instantiator<Panel>, badge: Badge) { self.childBuilder = childBuilder; self.otherPanelBuilder = otherPanelBuilder; self.badge = badge }
	    @Instantiated let childBuilder: Instantiator<Child>
	    @Instantiated let otherPanelBuilder: Instantiator<Panel>
	    @Instantiated let badge: Badge
	}
	@Instantiable
	public final class Badge: Instantiable {
	    public init() {  }
	}
	"""

	private static let rowCallingFunctionOfRootsNameText = """
	extension Root {
	    public convenience init() {
	        let badge = Badge()
	        func __safeDI_childBuilder() -> Child {
	            let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
	            let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder_received)
	            let panelBuilder = Instantiator<Panel> {
	                __safeDI_panelBuilder_(childBuilder: childBuilder, badge: badge, otherPanelBuilder: otherPanelBuilder)
	            }
	            return Child(panelBuilder: panelBuilder)
	        }
	        func __safeDI_childBuilder_received() -> Child {
	            __safeDI_childBuilder()
	        }
	        func __safeDI_otherPanelBuilder(childBuilder: Instantiator<Child>, otherPanelBuilder: Instantiator<Panel>) -> Panel {
	            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received_)
	            let screenBuilder = Instantiator<Screen> {
	                __safeDI_screenBuilder(otherPanelBuilder: otherPanelBuilder, badge: badge, childBuilder: childBuilder)
	            }
	            return Panel(screenBuilder: screenBuilder, panelBuilder: panelBuilder, childBuilder: childBuilder, badge: badge)
	        }
	        func __safeDI_panelBuilder(childBuilder: Instantiator<Child>, badge: Badge, otherPanelBuilder: Instantiator<Panel>) -> Panel {
	            let panelBuilder = Instantiator<Panel> {
	                __safeDI_panelBuilder(childBuilder: childBuilder, badge: badge, otherPanelBuilder: otherPanelBuilder)
	            }
	            let screenBuilder = Instantiator<Screen> {
	                __safeDI_screenBuilder(otherPanelBuilder: otherPanelBuilder, badge: badge, childBuilder: childBuilder)
	            }
	            return Panel(screenBuilder: screenBuilder, panelBuilder: panelBuilder, childBuilder: childBuilder, badge: badge)
	        }
	        func __safeDI_screenBuilder(otherPanelBuilder: Instantiator<Panel>, badge: Badge, childBuilder: Instantiator<Child>) -> Screen {
	            func __safeDI_panelBuilder_received() -> Panel {
	                __safeDI_panelBuilder(childBuilder: childBuilder, badge: badge, otherPanelBuilder: otherPanelBuilder)
	            }
	            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	            return Screen(panelBuilder: panelBuilder, otherPanelBuilder: otherPanelBuilder, badge: badge)
	        }
	        func __safeDI_panelBuilder_(childBuilder: Instantiator<Child>, badge: Badge, otherPanelBuilder: Instantiator<Panel>) -> Panel {
	            let panelBuilder = Instantiator<Panel> {
	                __safeDI_panelBuilder_(childBuilder: childBuilder, badge: badge, otherPanelBuilder: otherPanelBuilder)
	            }
	            let screenBuilder = Instantiator<Screen> {
	                __safeDI_screenBuilder(otherPanelBuilder: otherPanelBuilder, badge: badge, childBuilder: childBuilder)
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
	        func __safeDI_otherPanelBuilder_(childBuilder: Instantiator<Child>, badge: Badge, otherPanelBuilder: Instantiator<Panel>) -> Panel {
	            let screenBuilder = Instantiator<Screen> {
	                __safeDI_screenBuilder(otherPanelBuilder: otherPanelBuilder, badge: badge, childBuilder: childBuilder)
	            }
	            return Panel(screenBuilder: screenBuilder, panelBuilder: panelBuilder, childBuilder: childBuilder, badge: badge)
	        }
	        func __safeDI_rowBuilder() -> Row {
	            let badge = Badge()
	            func __safeDI_childBuilder() -> Child {
	                let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
	                let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder_received)
	                let panelBuilder = Instantiator<Panel> {
	                    __safeDI_panelBuilder_(childBuilder: childBuilder, badge: badge, otherPanelBuilder: otherPanelBuilder)
	                }
	                return Child(panelBuilder: panelBuilder)
	            }
	            func __safeDI_childBuilder_received_() -> Child {
	                __safeDI_childBuilder()
	            }
	            let childBuilder = Instantiator<Child>(__safeDI_childBuilder_received_)
	            func __safeDI_otherPanelBuilder_received() -> Panel {
	                let childBuilder = Instantiator<Child>(__safeDI_childBuilder_received_)
	                let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder_received)
	                return __safeDI_otherPanelBuilder_(childBuilder: childBuilder, badge: badge, otherPanelBuilder: otherPanelBuilder)
	            }
	            let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder_received)
	            return Row(childBuilder: childBuilder, otherPanelBuilder: otherPanelBuilder, badge: badge)
	        }
	        let rowBuilder = Instantiator<Row>(__safeDI_rowBuilder)
	        self.init(panelBuilder: panelBuilder, childBuilder: childBuilder, rowBuilder: rowBuilder, otherPanelBuilder: otherPanelBuilder, badge: badge)
	    }
	}
	"""

	private static let rowCallingFunctionOfRootsNameTreeText = """
	extension Root {
	    public convenience init() {
	        let badge = Badge()
	        func __safeDI_panelBuilder() -> Panel {
	            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
	            let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
	            let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder)
	            let screenBuilder = Instantiator<Screen> {
	                __safeDI_screenBuilder(otherPanelBuilder: otherPanelBuilder)
	            }
	            return Panel(screenBuilder: screenBuilder, panelBuilder: panelBuilder, childBuilder: childBuilder, badge: badge)
	        }
	        func __safeDI_screenBuilder(otherPanelBuilder: Instantiator<Panel>) -> Screen {
	            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
	            return Screen(panelBuilder: panelBuilder, otherPanelBuilder: otherPanelBuilder, badge: badge)
	        }
	        func __safeDI_childBuilder() -> Child {
	            let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
	            let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder)
	            let panelBuilder = Instantiator<Panel> {
	                __safeDI_panelBuilder_(childBuilder: childBuilder, badge: badge, otherPanelBuilder: otherPanelBuilder)
	            }
	            return Child(panelBuilder: panelBuilder)
	        }
	        func __safeDI_otherPanelBuilder() -> Panel {
	            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
	            let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
	            let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder)
	            let screenBuilder = Instantiator<Screen> {
	                __safeDI_screenBuilder_(otherPanelBuilder: otherPanelBuilder, badge: badge, childBuilder: childBuilder)
	            }
	            return Panel(screenBuilder: screenBuilder, panelBuilder: panelBuilder, childBuilder: childBuilder, badge: badge)
	        }
	        func __safeDI_panelBuilder_(childBuilder: Instantiator<Child>, badge: Badge, otherPanelBuilder: Instantiator<Panel>) -> Panel {
	            let panelBuilder = Instantiator<Panel> {
	                __safeDI_panelBuilder_(childBuilder: childBuilder, badge: badge, otherPanelBuilder: otherPanelBuilder)
	            }
	            let screenBuilder = Instantiator<Screen> {
	                __safeDI_screenBuilder_(otherPanelBuilder: otherPanelBuilder, badge: badge, childBuilder: childBuilder)
	            }
	            return Panel(screenBuilder: screenBuilder, panelBuilder: panelBuilder, childBuilder: childBuilder, badge: badge)
	        }
	        func __safeDI_screenBuilder_(otherPanelBuilder: Instantiator<Panel>, badge: Badge, childBuilder: Instantiator<Child>) -> Screen {
	            let panelBuilder = Instantiator<Panel> {
	                __safeDI_panelBuilder_(childBuilder: childBuilder, badge: badge, otherPanelBuilder: otherPanelBuilder)
	            }
	            return Screen(panelBuilder: panelBuilder, otherPanelBuilder: otherPanelBuilder, badge: badge)
	        }
	        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
	        let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
	        let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder)
	        func __safeDI_childBuilder_(badge: Badge) -> Child {
	            let childBuilder = Instantiator<Child> {
	                __safeDI_childBuilder_(badge: badge)
	            }
	            let otherPanelBuilder = Instantiator<Panel> {
	                __safeDI_otherPanelBuilder_(badge: badge)
	            }
	            let panelBuilder = Instantiator<Panel> {
	                __safeDI_panelBuilder_(childBuilder: childBuilder, badge: badge, otherPanelBuilder: otherPanelBuilder)
	            }
	            return Child(panelBuilder: panelBuilder)
	        }
	        func __safeDI_otherPanelBuilder_(badge: Badge) -> Panel {
	            let childBuilder = Instantiator<Child> {
	                __safeDI_childBuilder_(badge: badge)
	            }
	            let otherPanelBuilder = Instantiator<Panel> {
	                __safeDI_otherPanelBuilder_(badge: badge)
	            }
	            let screenBuilder = Instantiator<Screen> {
	                __safeDI_screenBuilder_(otherPanelBuilder: otherPanelBuilder, badge: badge, childBuilder: childBuilder)
	            }
	            return Panel(screenBuilder: screenBuilder, panelBuilder: panelBuilder, childBuilder: childBuilder, badge: badge)
	        }
	        func __safeDI_rowBuilder() -> Row {
	            let badge = Badge()
	            let childBuilder = Instantiator<Child> {
	                __safeDI_childBuilder_(badge: badge)
	            }
	            let otherPanelBuilder = Instantiator<Panel> {
	                __safeDI_otherPanelBuilder_(badge: badge)
	            }
	            return Row(childBuilder: childBuilder, otherPanelBuilder: otherPanelBuilder, badge: badge)
	        }
	        let rowBuilder = Instantiator<Row>(__safeDI_rowBuilder)
	        self.init(panelBuilder: panelBuilder, childBuilder: childBuilder, rowBuilder: rowBuilder, otherPanelBuilder: otherPanelBuilder, badge: badge)
	    }
	}
	"""

	private static let mateCallingBodysReceivedFunctionFixture = """
	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(dashboard: Dashboard) {
	        self.dashboard = dashboard
	    }

	    @Instantiated let dashboard: Dashboard
	}

	@Instantiable
	public final class Dashboard: Instantiable {
	    public init(badge: Badge, otherPanelBuilder: Instantiator<Panel>, childBuilder: Instantiator<Child>, panelBuilder: Instantiator<Panel>) {
	        self.badge = badge
	        self.otherPanelBuilder = otherPanelBuilder
	        self.childBuilder = childBuilder
	        self.panelBuilder = panelBuilder
	    }

	    @Instantiated let badge: Badge
	    @Instantiated let otherPanelBuilder: Instantiator<Panel>
	    @Instantiated let childBuilder: Instantiator<Child>
	    @Instantiated let panelBuilder: Instantiator<Panel>
	}

	@Instantiable
	public final class Panel: Instantiable {
	    public init(badge: Badge, childBuilder: Instantiator<Child>, panelBuilder: Instantiator<Panel>, screenBuilder: Instantiator<Screen>) {
	        self.badge = badge
	        self.childBuilder = childBuilder
	        self.panelBuilder = panelBuilder
	        self.screenBuilder = screenBuilder
	    }

	    @Received let badge: Badge
	    @Received let childBuilder: Instantiator<Child>
	    @Received let panelBuilder: Instantiator<Panel>
	    @Instantiated let screenBuilder: Instantiator<Screen>
	}

	@Instantiable
	public final class Screen: Instantiable {
	    public init(panelBuilder: Instantiator<Panel>, otherPanelBuilder: Instantiator<Panel>, badge: Badge, childBuilder: Instantiator<Child>) {
	        self.panelBuilder = panelBuilder
	        self.otherPanelBuilder = otherPanelBuilder
	        self.badge = badge
	        self.childBuilder = childBuilder
	    }

	    @Instantiated let panelBuilder: Instantiator<Panel>
	    @Received let otherPanelBuilder: Instantiator<Panel>
	    @Received let badge: Badge
	    @Instantiated let childBuilder: Instantiator<Child>
	}

	@Instantiable
	public final class Child: Instantiable {
	    public init(panelBuilder: Instantiator<Panel>) {
	        self.panelBuilder = panelBuilder
	    }

	    @Instantiated let panelBuilder: Instantiator<Panel>
	}

	@Instantiable
	public final class Badge: Instantiable {
	    public init() {}
	}
	"""

	/// The records' text of the root.
	private static let mateCallingBodysReceivedFunctionText = """
	extension Root {
	    public convenience init() {
	        func __safeDI_screenBuilder(otherPanelBuilder: Instantiator<Panel>, badge: Badge) -> Screen {
	            let childBuilder = Instantiator<Child> {
	                __safeDI_childBuilder(badge: badge, otherPanelBuilder: otherPanelBuilder)
	            }
	            let panelBuilder = Instantiator<Panel> {
	                __safeDI_panelBuilder(badge: badge, childBuilder: childBuilder, otherPanelBuilder: otherPanelBuilder)
	            }
	            return Screen(panelBuilder: panelBuilder, otherPanelBuilder: otherPanelBuilder, badge: badge, childBuilder: childBuilder)
	        }
	        func __safeDI_childBuilder(badge: Badge, otherPanelBuilder: Instantiator<Panel>) -> Child {
	            let childBuilder = Instantiator<Child> {
	                __safeDI_childBuilder(badge: badge, otherPanelBuilder: otherPanelBuilder)
	            }
	            let panelBuilder = Instantiator<Panel> {
	                __safeDI_panelBuilder(badge: badge, childBuilder: childBuilder, otherPanelBuilder: otherPanelBuilder)
	            }
	            return Child(panelBuilder: panelBuilder)
	        }
	        func __safeDI_panelBuilder(badge: Badge, childBuilder: Instantiator<Child>, otherPanelBuilder: Instantiator<Panel>) -> Panel {
	            let panelBuilder = Instantiator<Panel> {
	                __safeDI_panelBuilder(badge: badge, childBuilder: childBuilder, otherPanelBuilder: otherPanelBuilder)
	            }
	            let screenBuilder = Instantiator<Screen> {
	                __safeDI_screenBuilder(otherPanelBuilder: otherPanelBuilder, badge: badge)
	            }
	            return Panel(badge: badge, childBuilder: childBuilder, panelBuilder: panelBuilder, screenBuilder: screenBuilder)
	        }
	        func __safeDI_dashboard() -> Dashboard {
	            let badge = Badge()
	            func __safeDI_otherPanelBuilder(childBuilder: Instantiator<Child>, otherPanelBuilder: Instantiator<Panel>) -> Panel {
	                let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received_)
	                let screenBuilder = Instantiator<Screen> {
	                    __safeDI_screenBuilder(otherPanelBuilder: otherPanelBuilder, badge: badge)
	                }
	                return Panel(badge: badge, childBuilder: childBuilder, panelBuilder: panelBuilder, screenBuilder: screenBuilder)
	            }
	            func __safeDI_otherPanelBuilder_received() -> Panel {
	                let childBuilder = Instantiator<Child>(__safeDI_childBuilder_received)
	                let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder_received)
	                return __safeDI_otherPanelBuilder(childBuilder: childBuilder, otherPanelBuilder: otherPanelBuilder)
	            }
	            let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder_received)
	            func __safeDI_childBuilder_received() -> Child {
	                let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder_received)
	                return __safeDI_childBuilder(badge: badge, otherPanelBuilder: otherPanelBuilder)
	            }
	            let childBuilder = Instantiator<Child>(__safeDI_childBuilder_received)
	            func __safeDI_panelBuilder_received_() -> Panel {
	                let childBuilder = Instantiator<Child>(__safeDI_childBuilder_received)
	                let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder_received)
	                return __safeDI_panelBuilder(badge: badge, childBuilder: childBuilder, otherPanelBuilder: otherPanelBuilder)
	            }
	            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received_)
	            return Dashboard(badge: badge, otherPanelBuilder: otherPanelBuilder, childBuilder: childBuilder, panelBuilder: panelBuilder)
	        }
	        let dashboard: Dashboard = __safeDI_dashboard()
	        self.init(dashboard: dashboard)
	    }
	}
	"""

	/// 2.4.5's text of the root.
	private static let mateCallingBodysReceivedFunctionTreeText = """
	extension Root {
	    public convenience init() {
	        func __safeDI_dashboard() -> Dashboard {
	            let badge = Badge()
	            func __safeDI_otherPanelBuilder() -> Panel {
	                let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
	                let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received_)
	                let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder)
	                func __safeDI_screenBuilder() -> Screen {
	                    func __safeDI_childBuilder() -> Child {
	                        let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
	                        func __safeDI_panelBuilder() -> Panel {
	                            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
	                            let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
	                            return Panel(badge: badge, childBuilder: childBuilder, panelBuilder: panelBuilder, screenBuilder: screenBuilder)
	                        }
	                        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
	                        return Child(panelBuilder: panelBuilder)
	                    }
	                    let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
	                    func __safeDI_panelBuilder() -> Panel {
	                        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
	                        let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
	                        return Panel(badge: badge, childBuilder: childBuilder, panelBuilder: panelBuilder, screenBuilder: screenBuilder)
	                    }
	                    let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
	                    return Screen(panelBuilder: panelBuilder, otherPanelBuilder: otherPanelBuilder, badge: badge, childBuilder: childBuilder)
	                }
	                let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
	                return Panel(badge: badge, childBuilder: childBuilder, panelBuilder: panelBuilder, screenBuilder: screenBuilder)
	            }
	            let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder)
	            func __safeDI_childBuilder() -> Child {
	                let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
	                let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder)
	                func __safeDI_panelBuilder(childBuilder: Instantiator<Child>) -> Panel {
	                    let panelBuilder = Instantiator<Panel> {
	                        __safeDI_panelBuilder(childBuilder: childBuilder)
	                    }
	                    func __safeDI_screenBuilder() -> Screen {
	                        let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
	                        func __safeDI_panelBuilder_received() -> Panel {
	                            __safeDI_panelBuilder(childBuilder: childBuilder)
	                        }
	                        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	                        return Screen(panelBuilder: panelBuilder, otherPanelBuilder: otherPanelBuilder, badge: badge, childBuilder: childBuilder)
	                    }
	                    let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
	                    return Panel(badge: badge, childBuilder: childBuilder, panelBuilder: panelBuilder, screenBuilder: screenBuilder)
	                }
	                func __safeDI_panelBuilder_received() -> Panel {
	                    __safeDI_panelBuilder(childBuilder: childBuilder)
	                }
	                let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	                return Child(panelBuilder: panelBuilder)
	            }
	            let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
	            func __safeDI_panelBuilder(childBuilder: Instantiator<Child>) -> Panel {
	                let panelBuilder = Instantiator<Panel> {
	                    __safeDI_panelBuilder(childBuilder: childBuilder)
	                }
	                let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder)
	                func __safeDI_screenBuilder() -> Screen {
	                    func __safeDI_childBuilder() -> Child {
	                        let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
	                        func __safeDI_panelBuilder_received() -> Panel {
	                            __safeDI_panelBuilder(childBuilder: childBuilder)
	                        }
	                        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	                        return Child(panelBuilder: panelBuilder)
	                    }
	                    let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
	                    func __safeDI_panelBuilder_received() -> Panel {
	                        __safeDI_panelBuilder(childBuilder: childBuilder)
	                    }
	                    let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	                    return Screen(panelBuilder: panelBuilder, otherPanelBuilder: otherPanelBuilder, badge: badge, childBuilder: childBuilder)
	                }
	                let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
	                return Panel(badge: badge, childBuilder: childBuilder, panelBuilder: panelBuilder, screenBuilder: screenBuilder)
	            }
	            func __safeDI_panelBuilder_received_() -> Panel {
	                let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
	                return __safeDI_panelBuilder(childBuilder: childBuilder)
	            }
	            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received_)
	            return Dashboard(badge: badge, otherPanelBuilder: otherPanelBuilder, childBuilder: childBuilder, panelBuilder: panelBuilder)
	        }
	        let dashboard: Dashboard = __safeDI_dashboard()
	        self.init(dashboard: dashboard)
	    }
	}
	"""

	/// A loop beneath a chain (`Row`) that declares every mate's label, whose body (`Screen`) receives one mate and declares a `badge` of its own.
	private static let chainDeclaringEveryMateFixture = """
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
	    public init(panelBuilder: Instantiator<Panel>) { self.panelBuilder = panelBuilder }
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
	    public init(childBuilder: Instantiator<Child>, otherPanelBuilder: Instantiator<Panel>) { self.childBuilder = childBuilder; self.otherPanelBuilder = otherPanelBuilder }
	    @Instantiated let childBuilder: Instantiator<Child>
	    @Instantiated let otherPanelBuilder: Instantiator<Panel>
	}
	@Instantiable
	public final class Badge: Instantiable {
	    public init() {  }
	}
	"""

	/// The records' text of the root.
	private static let chainDeclaringEveryMateText = """
	extension Root {
	    public convenience init() {
	        let badge = Badge()
	        func __safeDI_childBuilder() -> Child {
	            let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
	            let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder_received)
	            let panelBuilder = Instantiator<Panel> {
	                __safeDI_panelBuilder_(childBuilder: childBuilder, badge: badge, otherPanelBuilder: otherPanelBuilder)
	            }
	            return Child(panelBuilder: panelBuilder)
	        }
	        func __safeDI_childBuilder_received() -> Child {
	            __safeDI_childBuilder()
	        }
	        func __safeDI_otherPanelBuilder(childBuilder: Instantiator<Child>, otherPanelBuilder: Instantiator<Panel>) -> Panel {
	            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received_)
	            let screenBuilder = Instantiator<Screen> {
	                __safeDI_screenBuilder(otherPanelBuilder: otherPanelBuilder, childBuilder: childBuilder)
	            }
	            return Panel(screenBuilder: screenBuilder, panelBuilder: panelBuilder, childBuilder: childBuilder, badge: badge)
	        }
	        func __safeDI_panelBuilder(childBuilder: Instantiator<Child>, badge: Badge, otherPanelBuilder: Instantiator<Panel>) -> Panel {
	            let panelBuilder = Instantiator<Panel> {
	                __safeDI_panelBuilder(childBuilder: childBuilder, badge: badge, otherPanelBuilder: otherPanelBuilder)
	            }
	            let screenBuilder = Instantiator<Screen> {
	                __safeDI_screenBuilder(otherPanelBuilder: otherPanelBuilder, childBuilder: childBuilder)
	            }
	            return Panel(screenBuilder: screenBuilder, panelBuilder: panelBuilder, childBuilder: childBuilder, badge: badge)
	        }
	        func __safeDI_screenBuilder(otherPanelBuilder: Instantiator<Panel>, childBuilder: Instantiator<Child>) -> Screen {
	            let badge = Badge()
	            func __safeDI_panelBuilder_received() -> Panel {
	                __safeDI_panelBuilder(childBuilder: childBuilder, badge: badge, otherPanelBuilder: otherPanelBuilder)
	            }
	            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	            return Screen(panelBuilder: panelBuilder, otherPanelBuilder: otherPanelBuilder, badge: badge)
	        }
	        func __safeDI_panelBuilder_(childBuilder: Instantiator<Child>, badge: Badge, otherPanelBuilder: Instantiator<Panel>) -> Panel {
	            let panelBuilder = Instantiator<Panel> {
	                __safeDI_panelBuilder_(childBuilder: childBuilder, badge: badge, otherPanelBuilder: otherPanelBuilder)
	            }
	            let screenBuilder = Instantiator<Screen> {
	                __safeDI_screenBuilder(otherPanelBuilder: otherPanelBuilder, childBuilder: childBuilder)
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
	        func __safeDI_otherPanelBuilder_(childBuilder: Instantiator<Child>, otherPanelBuilder: Instantiator<Panel>) -> Panel {
	            let screenBuilder = Instantiator<Screen> {
	                __safeDI_screenBuilder(otherPanelBuilder: otherPanelBuilder, childBuilder: childBuilder)
	            }
	            return Panel(screenBuilder: screenBuilder, panelBuilder: panelBuilder, childBuilder: childBuilder, badge: badge)
	        }
	        func __safeDI_rowBuilder() -> Row {
	            func __safeDI_childBuilder() -> Child {
	                let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
	                let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder_received)
	                let panelBuilder = Instantiator<Panel> {
	                    __safeDI_panelBuilder_(childBuilder: childBuilder, badge: badge, otherPanelBuilder: otherPanelBuilder)
	                }
	                return Child(panelBuilder: panelBuilder)
	            }
	            func __safeDI_childBuilder_received_() -> Child {
	                __safeDI_childBuilder()
	            }
	            let childBuilder = Instantiator<Child>(__safeDI_childBuilder_received_)
	            func __safeDI_otherPanelBuilder_received() -> Panel {
	                let childBuilder = Instantiator<Child>(__safeDI_childBuilder_received_)
	                let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder_received)
	                return __safeDI_otherPanelBuilder_(childBuilder: childBuilder, otherPanelBuilder: otherPanelBuilder)
	            }
	            let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder_received)
	            return Row(childBuilder: childBuilder, otherPanelBuilder: otherPanelBuilder)
	        }
	        let rowBuilder = Instantiator<Row>(__safeDI_rowBuilder)
	        self.init(panelBuilder: panelBuilder, childBuilder: childBuilder, rowBuilder: rowBuilder, otherPanelBuilder: otherPanelBuilder, badge: badge)
	    }
	}
	"""

	/// 2.4.5's text of the root.
	private static let chainDeclaringEveryMateTreeText = """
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
	            return Row(childBuilder: childBuilder, otherPanelBuilder: otherPanelBuilder)
	        }
	        let rowBuilder = Instantiator<Row>(__safeDI_rowBuilder)
	        self.init(panelBuilder: panelBuilder, childBuilder: childBuilder, rowBuilder: rowBuilder, otherPanelBuilder: otherPanelBuilder, badge: badge)
	    }
	}
	"""

	/// `chainDeclaringEveryMateFixture` with `Screen` receiving `otherPanelBuilder` only if available.
	private static let chainDeclaringEveryMateScreenReceivesIfAvailableFixture = """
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
	    public init(panelBuilder: Instantiator<Panel>, otherPanelBuilder: Instantiator<Panel>?, badge: Badge) { self.panelBuilder = panelBuilder; self.otherPanelBuilder = otherPanelBuilder; self.badge = badge }
	    @Instantiated let panelBuilder: Instantiator<Panel>
	    @Received(onlyIfAvailable: true) let otherPanelBuilder: Instantiator<Panel>?
	    @Instantiated let badge: Badge
	}
	@Instantiable
	public final class Child: Instantiable {
	    public init(panelBuilder: Instantiator<Panel>) { self.panelBuilder = panelBuilder }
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
	    public init(childBuilder: Instantiator<Child>, otherPanelBuilder: Instantiator<Panel>) { self.childBuilder = childBuilder; self.otherPanelBuilder = otherPanelBuilder }
	    @Instantiated let childBuilder: Instantiator<Child>
	    @Instantiated let otherPanelBuilder: Instantiator<Panel>
	}
	@Instantiable
	public final class Badge: Instantiable {
	    public init() {  }
	}
	"""

	/// The records' text of the root.
	private static let chainDeclaringEveryMateScreenReceivesIfAvailableText = """
	extension Root {
	    public convenience init() {
	        let badge = Badge()
	        func __safeDI_panelBuilder(childBuilder: Instantiator<Child>, badge: Badge, otherPanelBuilder: Instantiator<Panel>) -> Panel {
	            let panelBuilder = Instantiator<Panel> {
	                __safeDI_panelBuilder(childBuilder: childBuilder, badge: badge, otherPanelBuilder: otherPanelBuilder)
	            }
	            let screenBuilder = Instantiator<Screen> {
	                __safeDI_screenBuilder(otherPanelBuilder: otherPanelBuilder, childBuilder: childBuilder)
	            }
	            return Panel(screenBuilder: screenBuilder, panelBuilder: panelBuilder, childBuilder: childBuilder, badge: badge)
	        }
	        func __safeDI_screenBuilder(otherPanelBuilder: Instantiator<Panel>?, childBuilder: Instantiator<Child>) -> Screen {
	            let badge = Badge()
	            func __safeDI_panelBuilder_received() -> Panel {
	                let otherPanelBuilder = if let otherPanelBuilder { otherPanelBuilder } else { Instantiator<Panel> {
	                    __safeDI_otherPanelBuilder(childBuilder: childBuilder, badge: badge, otherPanelBuilder: otherPanelBuilder)
	                } }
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
	        func __safeDI_panelBuilder_(childBuilder: Instantiator<Child>, badge: Badge, otherPanelBuilder: Instantiator<Panel>?) -> Panel {
	            let panelBuilder = Instantiator<Panel> {
	                __safeDI_panelBuilder_(childBuilder: childBuilder, badge: badge, otherPanelBuilder: otherPanelBuilder)
	            }
	            let screenBuilder = Instantiator<Screen> {
	                __safeDI_screenBuilder(otherPanelBuilder: otherPanelBuilder, childBuilder: childBuilder)
	            }
	            return Panel(screenBuilder: screenBuilder, panelBuilder: panelBuilder, childBuilder: childBuilder, badge: badge)
	        }
	        func __safeDI_childBuilder_received() -> Child {
	            __safeDI_childBuilder()
	        }
	        func __safeDI_otherPanelBuilder(childBuilder: Instantiator<Child>, badge: Badge, otherPanelBuilder: Instantiator<Panel>?) -> Panel {
	            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received_)
	            let screenBuilder = Instantiator<Screen> {
	                __safeDI_screenBuilder(otherPanelBuilder: otherPanelBuilder, childBuilder: childBuilder)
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
	            return __safeDI_otherPanelBuilder(childBuilder: childBuilder, badge: badge, otherPanelBuilder: otherPanelBuilder)
	        }
	        let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder_received)
	        func __safeDI_otherPanelBuilder_(childBuilder: Instantiator<Child>, otherPanelBuilder: Instantiator<Panel>?) -> Panel {
	            let screenBuilder = Instantiator<Screen> {
	                __safeDI_screenBuilder(otherPanelBuilder: otherPanelBuilder, childBuilder: childBuilder)
	            }
	            return Panel(screenBuilder: screenBuilder, panelBuilder: panelBuilder, childBuilder: childBuilder, badge: badge)
	        }
	        func __safeDI_rowBuilder() -> Row {
	            func __safeDI_childBuilder() -> Child {
	                let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
	                let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder_received)
	                let panelBuilder = Instantiator<Panel> {
	                    __safeDI_panelBuilder_(childBuilder: childBuilder, badge: badge, otherPanelBuilder: otherPanelBuilder)
	                }
	                return Child(panelBuilder: panelBuilder)
	            }
	            func __safeDI_childBuilder_received_() -> Child {
	                __safeDI_childBuilder()
	            }
	            let childBuilder = Instantiator<Child>(__safeDI_childBuilder_received_)
	            func __safeDI_otherPanelBuilder_received() -> Panel {
	                let childBuilder = Instantiator<Child>(__safeDI_childBuilder_received_)
	                let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder_received)
	                return __safeDI_otherPanelBuilder_(childBuilder: childBuilder, otherPanelBuilder: otherPanelBuilder)
	            }
	            let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder_received)
	            return Row(childBuilder: childBuilder, otherPanelBuilder: otherPanelBuilder)
	        }
	        let rowBuilder = Instantiator<Row>(__safeDI_rowBuilder)
	        self.init(panelBuilder: panelBuilder, childBuilder: childBuilder, rowBuilder: rowBuilder, otherPanelBuilder: otherPanelBuilder, badge: badge)
	    }
	}
	"""

	/// 2.4.5's text of the root.
	private static let chainDeclaringEveryMateScreenReceivesIfAvailableTreeText = """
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
	            return Row(childBuilder: childBuilder, otherPanelBuilder: otherPanelBuilder)
	        }
	        let rowBuilder = Instantiator<Row>(__safeDI_rowBuilder)
	        self.init(panelBuilder: panelBuilder, childBuilder: childBuilder, rowBuilder: rowBuilder, otherPanelBuilder: otherPanelBuilder, badge: badge)
	    }
	}
	"""

	/// `chainDeclaringEveryMateFixture` with every label renamed.
	private static let chainDeclaringEveryRenamedMateFixture = """
	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(sheetBuilder: Instantiator<Panel>, leafBuilder: Instantiator<Child>, lineBuilder: Instantiator<Row>, spareSheetBuilder: Instantiator<Panel>, token: Badge) { self.sheetBuilder = sheetBuilder; self.leafBuilder = leafBuilder; self.lineBuilder = lineBuilder; self.spareSheetBuilder = spareSheetBuilder; self.token = token }
	    @Instantiated let sheetBuilder: Instantiator<Panel>
	    @Instantiated let leafBuilder: Instantiator<Child>
	    @Instantiated let lineBuilder: Instantiator<Row>
	    @Instantiated let spareSheetBuilder: Instantiator<Panel>
	    @Instantiated let token: Badge
	}
	@Instantiable
	public final class Screen: Instantiable {
	    public init(sheetBuilder: Instantiator<Panel>, spareSheetBuilder: Instantiator<Panel>, token: Badge) { self.sheetBuilder = sheetBuilder; self.spareSheetBuilder = spareSheetBuilder; self.token = token }
	    @Instantiated let sheetBuilder: Instantiator<Panel>
	    @Received let spareSheetBuilder: Instantiator<Panel>
	    @Instantiated let token: Badge
	}
	@Instantiable
	public final class Child: Instantiable {
	    public init(sheetBuilder: Instantiator<Panel>) { self.sheetBuilder = sheetBuilder }
	    @Instantiated let sheetBuilder: Instantiator<Panel>
	}
	@Instantiable
	public final class Panel: Instantiable {
	    public init(pageBuilder: Instantiator<Screen>, sheetBuilder: Instantiator<Panel>, leafBuilder: Instantiator<Child>, token: Badge) { self.pageBuilder = pageBuilder; self.sheetBuilder = sheetBuilder; self.leafBuilder = leafBuilder; self.token = token }
	    @Instantiated let pageBuilder: Instantiator<Screen>
	    @Received let sheetBuilder: Instantiator<Panel>
	    @Received let leafBuilder: Instantiator<Child>
	    @Received let token: Badge
	}
	@Instantiable
	public final class Row: Instantiable {
	    public init(leafBuilder: Instantiator<Child>, spareSheetBuilder: Instantiator<Panel>) { self.leafBuilder = leafBuilder; self.spareSheetBuilder = spareSheetBuilder }
	    @Instantiated let leafBuilder: Instantiator<Child>
	    @Instantiated let spareSheetBuilder: Instantiator<Panel>
	}
	@Instantiable
	public final class Badge: Instantiable {
	    public init() {  }
	}
	"""

	/// The records' text of the root of `chainDeclaringEveryRenamedMateFixture`.
	private static let chainDeclaringEveryRenamedMateText = """
	extension Root {
	    public convenience init() {
	        let token = Badge()
	        func __safeDI_leafBuilder() -> Child {
	            let leafBuilder = Instantiator<Child>(__safeDI_leafBuilder)
	            let spareSheetBuilder = Instantiator<Panel>(__safeDI_spareSheetBuilder_received)
	            let sheetBuilder = Instantiator<Panel> {
	                __safeDI_sheetBuilder_(leafBuilder: leafBuilder, token: token, spareSheetBuilder: spareSheetBuilder)
	            }
	            return Child(sheetBuilder: sheetBuilder)
	        }
	        func __safeDI_leafBuilder_received() -> Child {
	            __safeDI_leafBuilder()
	        }
	        func __safeDI_spareSheetBuilder(leafBuilder: Instantiator<Child>, spareSheetBuilder: Instantiator<Panel>) -> Panel {
	            let sheetBuilder = Instantiator<Panel>(__safeDI_sheetBuilder_received_)
	            let pageBuilder = Instantiator<Screen> {
	                __safeDI_pageBuilder(spareSheetBuilder: spareSheetBuilder, leafBuilder: leafBuilder)
	            }
	            return Panel(pageBuilder: pageBuilder, sheetBuilder: sheetBuilder, leafBuilder: leafBuilder, token: token)
	        }
	        func __safeDI_sheetBuilder(leafBuilder: Instantiator<Child>, token: Badge, spareSheetBuilder: Instantiator<Panel>) -> Panel {
	            let sheetBuilder = Instantiator<Panel> {
	                __safeDI_sheetBuilder(leafBuilder: leafBuilder, token: token, spareSheetBuilder: spareSheetBuilder)
	            }
	            let pageBuilder = Instantiator<Screen> {
	                __safeDI_pageBuilder(spareSheetBuilder: spareSheetBuilder, leafBuilder: leafBuilder)
	            }
	            return Panel(pageBuilder: pageBuilder, sheetBuilder: sheetBuilder, leafBuilder: leafBuilder, token: token)
	        }
	        func __safeDI_pageBuilder(spareSheetBuilder: Instantiator<Panel>, leafBuilder: Instantiator<Child>) -> Screen {
	            let token = Badge()
	            func __safeDI_sheetBuilder_received() -> Panel {
	                __safeDI_sheetBuilder(leafBuilder: leafBuilder, token: token, spareSheetBuilder: spareSheetBuilder)
	            }
	            let sheetBuilder = Instantiator<Panel>(__safeDI_sheetBuilder_received)
	            return Screen(sheetBuilder: sheetBuilder, spareSheetBuilder: spareSheetBuilder, token: token)
	        }
	        func __safeDI_sheetBuilder_(leafBuilder: Instantiator<Child>, token: Badge, spareSheetBuilder: Instantiator<Panel>) -> Panel {
	            let sheetBuilder = Instantiator<Panel> {
	                __safeDI_sheetBuilder_(leafBuilder: leafBuilder, token: token, spareSheetBuilder: spareSheetBuilder)
	            }
	            let pageBuilder = Instantiator<Screen> {
	                __safeDI_pageBuilder(spareSheetBuilder: spareSheetBuilder, leafBuilder: leafBuilder)
	            }
	            return Panel(pageBuilder: pageBuilder, sheetBuilder: sheetBuilder, leafBuilder: leafBuilder, token: token)
	        }
	        func __safeDI_sheetBuilder_received_() -> Panel {
	            let leafBuilder = Instantiator<Child>(__safeDI_leafBuilder_received)
	            let spareSheetBuilder = Instantiator<Panel>(__safeDI_spareSheetBuilder_received)
	            return __safeDI_sheetBuilder(leafBuilder: leafBuilder, token: token, spareSheetBuilder: spareSheetBuilder)
	        }
	        let sheetBuilder = Instantiator<Panel>(__safeDI_sheetBuilder_received_)
	        let leafBuilder = Instantiator<Child>(__safeDI_leafBuilder_received)
	        func __safeDI_spareSheetBuilder_received() -> Panel {
	            let leafBuilder = Instantiator<Child>(__safeDI_leafBuilder_received)
	            let spareSheetBuilder = Instantiator<Panel>(__safeDI_spareSheetBuilder_received)
	            return __safeDI_spareSheetBuilder(leafBuilder: leafBuilder, spareSheetBuilder: spareSheetBuilder)
	        }
	        let spareSheetBuilder = Instantiator<Panel>(__safeDI_spareSheetBuilder_received)
	        func __safeDI_spareSheetBuilder_(leafBuilder: Instantiator<Child>, spareSheetBuilder: Instantiator<Panel>) -> Panel {
	            let pageBuilder = Instantiator<Screen> {
	                __safeDI_pageBuilder(spareSheetBuilder: spareSheetBuilder, leafBuilder: leafBuilder)
	            }
	            return Panel(pageBuilder: pageBuilder, sheetBuilder: sheetBuilder, leafBuilder: leafBuilder, token: token)
	        }
	        func __safeDI_lineBuilder() -> Row {
	            func __safeDI_leafBuilder() -> Child {
	                let leafBuilder = Instantiator<Child>(__safeDI_leafBuilder)
	                let spareSheetBuilder = Instantiator<Panel>(__safeDI_spareSheetBuilder_received)
	                let sheetBuilder = Instantiator<Panel> {
	                    __safeDI_sheetBuilder_(leafBuilder: leafBuilder, token: token, spareSheetBuilder: spareSheetBuilder)
	                }
	                return Child(sheetBuilder: sheetBuilder)
	            }
	            func __safeDI_leafBuilder_received_() -> Child {
	                __safeDI_leafBuilder()
	            }
	            let leafBuilder = Instantiator<Child>(__safeDI_leafBuilder_received_)
	            func __safeDI_spareSheetBuilder_received() -> Panel {
	                let leafBuilder = Instantiator<Child>(__safeDI_leafBuilder_received_)
	                let spareSheetBuilder = Instantiator<Panel>(__safeDI_spareSheetBuilder_received)
	                return __safeDI_spareSheetBuilder_(leafBuilder: leafBuilder, spareSheetBuilder: spareSheetBuilder)
	            }
	            let spareSheetBuilder = Instantiator<Panel>(__safeDI_spareSheetBuilder_received)
	            return Row(leafBuilder: leafBuilder, spareSheetBuilder: spareSheetBuilder)
	        }
	        let lineBuilder = Instantiator<Row>(__safeDI_lineBuilder)
	        self.init(sheetBuilder: sheetBuilder, leafBuilder: leafBuilder, lineBuilder: lineBuilder, spareSheetBuilder: spareSheetBuilder, token: token)
	    }
	}
	"""

	/// 2.4.5's text of the root of `chainDeclaringEveryRenamedMateFixture`.
	private static let chainDeclaringEveryRenamedMateTreeText = """
	extension Root {
	    public convenience init() {
	        let token = Badge()
	        func __safeDI_sheetBuilder(token: Badge) -> Panel {
	            let sheetBuilder = Instantiator<Panel> {
	                __safeDI_sheetBuilder(token: token)
	            }
	            let leafBuilder = Instantiator<Child>(__safeDI_leafBuilder)
	            let spareSheetBuilder = Instantiator<Panel>(__safeDI_spareSheetBuilder)
	            func __safeDI_pageBuilder() -> Screen {
	                let token = Badge()
	                func __safeDI_sheetBuilder_received() -> Panel {
	                    __safeDI_sheetBuilder(token: token)
	                }
	                let sheetBuilder = Instantiator<Panel>(__safeDI_sheetBuilder_received)
	                return Screen(sheetBuilder: sheetBuilder, spareSheetBuilder: spareSheetBuilder, token: token)
	            }
	            let pageBuilder = Instantiator<Screen>(__safeDI_pageBuilder)
	            return Panel(pageBuilder: pageBuilder, sheetBuilder: sheetBuilder, leafBuilder: leafBuilder, token: token)
	        }
	        func __safeDI_sheetBuilder_received_() -> Panel {
	            __safeDI_sheetBuilder(token: token)
	        }
	        let sheetBuilder = Instantiator<Panel>(__safeDI_sheetBuilder_received_)
	        func __safeDI_leafBuilder() -> Child {
	            let leafBuilder = Instantiator<Child>(__safeDI_leafBuilder)
	            let spareSheetBuilder = Instantiator<Panel>(__safeDI_spareSheetBuilder)
	            func __safeDI_sheetBuilder(token: Badge) -> Panel {
	                let sheetBuilder = Instantiator<Panel> {
	                    __safeDI_sheetBuilder(token: token)
	                }
	                func __safeDI_pageBuilder() -> Screen {
	                    let token = Badge()
	                    func __safeDI_sheetBuilder_received() -> Panel {
	                        __safeDI_sheetBuilder(token: token)
	                    }
	                    let sheetBuilder = Instantiator<Panel>(__safeDI_sheetBuilder_received)
	                    return Screen(sheetBuilder: sheetBuilder, spareSheetBuilder: spareSheetBuilder, token: token)
	                }
	                let pageBuilder = Instantiator<Screen>(__safeDI_pageBuilder)
	                return Panel(pageBuilder: pageBuilder, sheetBuilder: sheetBuilder, leafBuilder: leafBuilder, token: token)
	            }
	            func __safeDI_sheetBuilder_received() -> Panel {
	                __safeDI_sheetBuilder(token: token)
	            }
	            let sheetBuilder = Instantiator<Panel>(__safeDI_sheetBuilder_received)
	            return Child(sheetBuilder: sheetBuilder)
	        }
	        let leafBuilder = Instantiator<Child>(__safeDI_leafBuilder)
	        func __safeDI_spareSheetBuilder() -> Panel {
	            let sheetBuilder = Instantiator<Panel>(__safeDI_sheetBuilder_received_)
	            let leafBuilder = Instantiator<Child>(__safeDI_leafBuilder)
	            let spareSheetBuilder = Instantiator<Panel>(__safeDI_spareSheetBuilder)
	            func __safeDI_pageBuilder() -> Screen {
	                let token = Badge()
	                func __safeDI_sheetBuilder() -> Panel {
	                    let sheetBuilder = Instantiator<Panel>(__safeDI_sheetBuilder)
	                    let pageBuilder = Instantiator<Screen>(__safeDI_pageBuilder)
	                    return Panel(pageBuilder: pageBuilder, sheetBuilder: sheetBuilder, leafBuilder: leafBuilder, token: token)
	                }
	                let sheetBuilder = Instantiator<Panel>(__safeDI_sheetBuilder)
	                return Screen(sheetBuilder: sheetBuilder, spareSheetBuilder: spareSheetBuilder, token: token)
	            }
	            let pageBuilder = Instantiator<Screen>(__safeDI_pageBuilder)
	            return Panel(pageBuilder: pageBuilder, sheetBuilder: sheetBuilder, leafBuilder: leafBuilder, token: token)
	        }
	        let spareSheetBuilder = Instantiator<Panel>(__safeDI_spareSheetBuilder)
	        func __safeDI_lineBuilder() -> Row {
	            func __safeDI_leafBuilder() -> Child {
	                let leafBuilder = Instantiator<Child>(__safeDI_leafBuilder)
	                let spareSheetBuilder = Instantiator<Panel>(__safeDI_spareSheetBuilder)
	                func __safeDI_sheetBuilder(token: Badge) -> Panel {
	                    let sheetBuilder = Instantiator<Panel> {
	                        __safeDI_sheetBuilder(token: token)
	                    }
	                    func __safeDI_pageBuilder() -> Screen {
	                        let token = Badge()
	                        func __safeDI_sheetBuilder_received() -> Panel {
	                            __safeDI_sheetBuilder(token: token)
	                        }
	                        let sheetBuilder = Instantiator<Panel>(__safeDI_sheetBuilder_received)
	                        return Screen(sheetBuilder: sheetBuilder, spareSheetBuilder: spareSheetBuilder, token: token)
	                    }
	                    let pageBuilder = Instantiator<Screen>(__safeDI_pageBuilder)
	                    return Panel(pageBuilder: pageBuilder, sheetBuilder: sheetBuilder, leafBuilder: leafBuilder, token: token)
	                }
	                func __safeDI_sheetBuilder_received() -> Panel {
	                    __safeDI_sheetBuilder(token: token)
	                }
	                let sheetBuilder = Instantiator<Panel>(__safeDI_sheetBuilder_received)
	                return Child(sheetBuilder: sheetBuilder)
	            }
	            let leafBuilder = Instantiator<Child>(__safeDI_leafBuilder)
	            func __safeDI_spareSheetBuilder() -> Panel {
	                let leafBuilder = Instantiator<Child>(__safeDI_leafBuilder)
	                let spareSheetBuilder = Instantiator<Panel>(__safeDI_spareSheetBuilder)
	                func __safeDI_pageBuilder() -> Screen {
	                    let token = Badge()
	                    func __safeDI_sheetBuilder() -> Panel {
	                        let sheetBuilder = Instantiator<Panel>(__safeDI_sheetBuilder)
	                        let pageBuilder = Instantiator<Screen>(__safeDI_pageBuilder)
	                        return Panel(pageBuilder: pageBuilder, sheetBuilder: sheetBuilder, leafBuilder: leafBuilder, token: token)
	                    }
	                    let sheetBuilder = Instantiator<Panel>(__safeDI_sheetBuilder)
	                    return Screen(sheetBuilder: sheetBuilder, spareSheetBuilder: spareSheetBuilder, token: token)
	                }
	                let pageBuilder = Instantiator<Screen>(__safeDI_pageBuilder)
	                return Panel(pageBuilder: pageBuilder, sheetBuilder: sheetBuilder, leafBuilder: leafBuilder, token: token)
	            }
	            let spareSheetBuilder = Instantiator<Panel>(__safeDI_spareSheetBuilder)
	            return Row(leafBuilder: leafBuilder, spareSheetBuilder: spareSheetBuilder)
	        }
	        let lineBuilder = Instantiator<Row>(__safeDI_lineBuilder)
	        self.init(sheetBuilder: sheetBuilder, leafBuilder: leafBuilder, lineBuilder: lineBuilder, spareSheetBuilder: spareSheetBuilder, token: token)
	    }
	}
	"""

	/// The records' text of `chainDeclaringEveryMateFixture`'s root made a seam.
	private static let seamChainDeclaringEveryMateText = """
	extension Root {
	    /// Code you write and code SafeDI generates can both call this initializer.
	    public convenience init() {
	        let badge = Badge()
	        @inline(never) func __safeDI_childBuilder() -> Child {
	            let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
	            let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder_received)
	            let panelBuilder = Instantiator<Panel> {
	                __safeDI_panelBuilder_(childBuilder: childBuilder, badge: badge, otherPanelBuilder: otherPanelBuilder)
	            }
	            return Child(panelBuilder: panelBuilder)
	        }
	        @inline(never) func __safeDI_childBuilder_received() -> Child {
	            __safeDI_childBuilder()
	        }
	        @inline(never) func __safeDI_otherPanelBuilder(childBuilder: Instantiator<Child>, otherPanelBuilder: Instantiator<Panel>) -> Panel {
	            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received_)
	            let screenBuilder = Instantiator<Screen> {
	                __safeDI_screenBuilder(otherPanelBuilder: otherPanelBuilder, childBuilder: childBuilder)
	            }
	            return Panel(screenBuilder: screenBuilder, panelBuilder: panelBuilder, childBuilder: childBuilder, badge: badge)
	        }
	        @inline(never) func __safeDI_panelBuilder(childBuilder: Instantiator<Child>, badge: Badge, otherPanelBuilder: Instantiator<Panel>) -> Panel {
	            let panelBuilder = Instantiator<Panel> {
	                __safeDI_panelBuilder(childBuilder: childBuilder, badge: badge, otherPanelBuilder: otherPanelBuilder)
	            }
	            let screenBuilder = Instantiator<Screen> {
	                __safeDI_screenBuilder(otherPanelBuilder: otherPanelBuilder, childBuilder: childBuilder)
	            }
	            return Panel(screenBuilder: screenBuilder, panelBuilder: panelBuilder, childBuilder: childBuilder, badge: badge)
	        }
	        @inline(never) func __safeDI_screenBuilder(otherPanelBuilder: Instantiator<Panel>, childBuilder: Instantiator<Child>) -> Screen {
	            let badge = Badge()
	            @inline(never) func __safeDI_panelBuilder_received() -> Panel {
	                __safeDI_panelBuilder(childBuilder: childBuilder, badge: badge, otherPanelBuilder: otherPanelBuilder)
	            }
	            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	            return Screen(panelBuilder: panelBuilder, otherPanelBuilder: otherPanelBuilder, badge: badge)
	        }
	        @inline(never) func __safeDI_panelBuilder_(childBuilder: Instantiator<Child>, badge: Badge, otherPanelBuilder: Instantiator<Panel>) -> Panel {
	            let panelBuilder = Instantiator<Panel> {
	                __safeDI_panelBuilder_(childBuilder: childBuilder, badge: badge, otherPanelBuilder: otherPanelBuilder)
	            }
	            let screenBuilder = Instantiator<Screen> {
	                __safeDI_screenBuilder(otherPanelBuilder: otherPanelBuilder, childBuilder: childBuilder)
	            }
	            return Panel(screenBuilder: screenBuilder, panelBuilder: panelBuilder, childBuilder: childBuilder, badge: badge)
	        }
	        @inline(never) func __safeDI_panelBuilder_received_() -> Panel {
	            let childBuilder = Instantiator<Child>(__safeDI_childBuilder_received)
	            let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder_received)
	            return __safeDI_panelBuilder(childBuilder: childBuilder, badge: badge, otherPanelBuilder: otherPanelBuilder)
	        }
	        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received_)
	        let childBuilder = Instantiator<Child>(__safeDI_childBuilder_received)
	        @inline(never) func __safeDI_otherPanelBuilder_received() -> Panel {
	            let childBuilder = Instantiator<Child>(__safeDI_childBuilder_received)
	            let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder_received)
	            return __safeDI_otherPanelBuilder(childBuilder: childBuilder, otherPanelBuilder: otherPanelBuilder)
	        }
	        let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder_received)
	        @inline(never) func __safeDI_otherPanelBuilder_(childBuilder: Instantiator<Child>, otherPanelBuilder: Instantiator<Panel>) -> Panel {
	            let screenBuilder = Instantiator<Screen> {
	                __safeDI_screenBuilder(otherPanelBuilder: otherPanelBuilder, childBuilder: childBuilder)
	            }
	            return Panel(screenBuilder: screenBuilder, panelBuilder: panelBuilder, childBuilder: childBuilder, badge: badge)
	        }
	        @inline(never) func __safeDI_rowBuilder() -> Row {
	            @inline(never) func __safeDI_childBuilder() -> Child {
	                let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
	                let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder_received)
	                let panelBuilder = Instantiator<Panel> {
	                    __safeDI_panelBuilder_(childBuilder: childBuilder, badge: badge, otherPanelBuilder: otherPanelBuilder)
	                }
	                return Child(panelBuilder: panelBuilder)
	            }
	            @inline(never) func __safeDI_childBuilder_received_() -> Child {
	                __safeDI_childBuilder()
	            }
	            let childBuilder = Instantiator<Child>(__safeDI_childBuilder_received_)
	            @inline(never) func __safeDI_otherPanelBuilder_received() -> Panel {
	                let childBuilder = Instantiator<Child>(__safeDI_childBuilder_received_)
	                let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder_received)
	                return __safeDI_otherPanelBuilder_(childBuilder: childBuilder, otherPanelBuilder: otherPanelBuilder)
	            }
	            let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder_received)
	            return Row(childBuilder: childBuilder, otherPanelBuilder: otherPanelBuilder)
	        }
	        let rowBuilder = Instantiator<Row>(__safeDI_rowBuilder)
	        self.init(panelBuilder: panelBuilder, childBuilder: childBuilder, rowBuilder: rowBuilder, otherPanelBuilder: otherPanelBuilder, badge: badge)
	    }
	}

	extension Root {
	    public enum __safeDI_Root_CBF29CE484222325 {}
	}
	"""

	/// 2.4.5's text of `chainDeclaringEveryMateFixture`'s root made a seam.
	private static let seamChainDeclaringEveryMateTreeText = """
	extension Root {
	    /// Code you write and code SafeDI generates can both call this initializer.
	    public convenience init() {
	        let badge = Badge()
	        @inline(never) func __safeDI_panelBuilder(badge: Badge) -> Panel {
	            let panelBuilder = Instantiator<Panel> {
	                __safeDI_panelBuilder(badge: badge)
	            }
	            let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
	            let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder)
	            @inline(never) func __safeDI_screenBuilder() -> Screen {
	                let badge = Badge()
	                @inline(never) func __safeDI_panelBuilder_received() -> Panel {
	                    __safeDI_panelBuilder(badge: badge)
	                }
	                let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	                return Screen(panelBuilder: panelBuilder, otherPanelBuilder: otherPanelBuilder, badge: badge)
	            }
	            let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
	            return Panel(screenBuilder: screenBuilder, panelBuilder: panelBuilder, childBuilder: childBuilder, badge: badge)
	        }
	        @inline(never) func __safeDI_panelBuilder_received_() -> Panel {
	            __safeDI_panelBuilder(badge: badge)
	        }
	        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received_)
	        @inline(never) func __safeDI_childBuilder() -> Child {
	            let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
	            let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder)
	            @inline(never) func __safeDI_panelBuilder(badge: Badge) -> Panel {
	                let panelBuilder = Instantiator<Panel> {
	                    __safeDI_panelBuilder(badge: badge)
	                }
	                @inline(never) func __safeDI_screenBuilder() -> Screen {
	                    let badge = Badge()
	                    @inline(never) func __safeDI_panelBuilder_received() -> Panel {
	                        __safeDI_panelBuilder(badge: badge)
	                    }
	                    let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	                    return Screen(panelBuilder: panelBuilder, otherPanelBuilder: otherPanelBuilder, badge: badge)
	                }
	                let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
	                return Panel(screenBuilder: screenBuilder, panelBuilder: panelBuilder, childBuilder: childBuilder, badge: badge)
	            }
	            @inline(never) func __safeDI_panelBuilder_received() -> Panel {
	                __safeDI_panelBuilder(badge: badge)
	            }
	            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	            return Child(panelBuilder: panelBuilder)
	        }
	        let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
	        @inline(never) func __safeDI_otherPanelBuilder() -> Panel {
	            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received_)
	            let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
	            let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder)
	            @inline(never) func __safeDI_screenBuilder() -> Screen {
	                let badge = Badge()
	                @inline(never) func __safeDI_panelBuilder() -> Panel {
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
	        @inline(never) func __safeDI_rowBuilder() -> Row {
	            @inline(never) func __safeDI_childBuilder() -> Child {
	                let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
	                let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder)
	                @inline(never) func __safeDI_panelBuilder(badge: Badge) -> Panel {
	                    let panelBuilder = Instantiator<Panel> {
	                        __safeDI_panelBuilder(badge: badge)
	                    }
	                    @inline(never) func __safeDI_screenBuilder() -> Screen {
	                        let badge = Badge()
	                        @inline(never) func __safeDI_panelBuilder_received() -> Panel {
	                            __safeDI_panelBuilder(badge: badge)
	                        }
	                        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	                        return Screen(panelBuilder: panelBuilder, otherPanelBuilder: otherPanelBuilder, badge: badge)
	                    }
	                    let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
	                    return Panel(screenBuilder: screenBuilder, panelBuilder: panelBuilder, childBuilder: childBuilder, badge: badge)
	                }
	                @inline(never) func __safeDI_panelBuilder_received() -> Panel {
	                    __safeDI_panelBuilder(badge: badge)
	                }
	                let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	                return Child(panelBuilder: panelBuilder)
	            }
	            let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
	            @inline(never) func __safeDI_otherPanelBuilder() -> Panel {
	                let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
	                let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder)
	                @inline(never) func __safeDI_screenBuilder() -> Screen {
	                    let badge = Badge()
	                    @inline(never) func __safeDI_panelBuilder() -> Panel {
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
	            return Row(childBuilder: childBuilder, otherPanelBuilder: otherPanelBuilder)
	        }
	        let rowBuilder = Instantiator<Row>(__safeDI_rowBuilder)
	        self.init(panelBuilder: panelBuilder, childBuilder: childBuilder, rowBuilder: rowBuilder, otherPanelBuilder: otherPanelBuilder, badge: badge)
	    }
	}

	extension Root {
	    public enum __safeDI_Root_CBF29CE484222325 {}
	}
	"""

	/// The `@Sendable` form of `chainDeclaringEveryMateFixture`
	private static let chainDeclaringEveryMateSendableFixture = """
	@Instantiable(isRoot: true)
	public final class Root: Instantiable, Sendable {
	    public init(panelBuilder: SendableInstantiator<Panel>, childBuilder: SendableInstantiator<Child>, rowBuilder: SendableInstantiator<Row>, otherPanelBuilder: SendableInstantiator<Panel>, badge: Badge) { self.panelBuilder = panelBuilder; self.childBuilder = childBuilder; self.rowBuilder = rowBuilder; self.otherPanelBuilder = otherPanelBuilder; self.badge = badge }
	    @Instantiated let panelBuilder: SendableInstantiator<Panel>
	    @Instantiated let childBuilder: SendableInstantiator<Child>
	    @Instantiated let rowBuilder: SendableInstantiator<Row>
	    @Instantiated let otherPanelBuilder: SendableInstantiator<Panel>
	    @Instantiated let badge: Badge
	}
	@Instantiable
	public final class Screen: Instantiable, Sendable {
	    public init(panelBuilder: SendableInstantiator<Panel>, otherPanelBuilder: SendableInstantiator<Panel>, badge: Badge) { self.panelBuilder = panelBuilder; self.otherPanelBuilder = otherPanelBuilder; self.badge = badge }
	    @Instantiated let panelBuilder: SendableInstantiator<Panel>
	    @Received let otherPanelBuilder: SendableInstantiator<Panel>
	    @Instantiated let badge: Badge
	}
	@Instantiable
	public final class Child: Instantiable, Sendable {
	    public init(panelBuilder: SendableInstantiator<Panel>) { self.panelBuilder = panelBuilder }
	    @Instantiated let panelBuilder: SendableInstantiator<Panel>
	}
	@Instantiable
	public final class Panel: Instantiable, Sendable {
	    public init(screenBuilder: SendableInstantiator<Screen>, panelBuilder: SendableInstantiator<Panel>, childBuilder: SendableInstantiator<Child>, badge: Badge) { self.screenBuilder = screenBuilder; self.panelBuilder = panelBuilder; self.childBuilder = childBuilder; self.badge = badge }
	    @Instantiated let screenBuilder: SendableInstantiator<Screen>
	    @Received let panelBuilder: SendableInstantiator<Panel>
	    @Received let childBuilder: SendableInstantiator<Child>
	    @Received let badge: Badge
	}
	@Instantiable
	public final class Row: Instantiable, Sendable {
	    public init(childBuilder: SendableInstantiator<Child>, otherPanelBuilder: SendableInstantiator<Panel>) { self.childBuilder = childBuilder; self.otherPanelBuilder = otherPanelBuilder }
	    @Instantiated let childBuilder: SendableInstantiator<Child>
	    @Instantiated let otherPanelBuilder: SendableInstantiator<Panel>
	}
	@Instantiable
	public final class Badge: Instantiable, Sendable {
	    public init() {  }
	}
	"""

	/// The records' text of the root.
	private static let chainDeclaringEveryMateSendableText = """
	extension Root {
	    public convenience init() {
	        let badge = Badge()
	        @Sendable nonisolated func __safeDI_childBuilder() -> Child {
	            let childBuilder = SendableInstantiator<Child>(__safeDI_childBuilder)
	            let otherPanelBuilder = SendableInstantiator<Panel>(__safeDI_otherPanelBuilder_received)
	            let panelBuilder = SendableInstantiator<Panel> {
	                __safeDI_panelBuilder_(childBuilder: childBuilder, badge: badge, otherPanelBuilder: otherPanelBuilder)
	            }
	            return Child(panelBuilder: panelBuilder)
	        }
	        @Sendable nonisolated func __safeDI_childBuilder_received() -> Child {
	            __safeDI_childBuilder()
	        }
	        @Sendable nonisolated func __safeDI_otherPanelBuilder(childBuilder: SendableInstantiator<Child>, otherPanelBuilder: SendableInstantiator<Panel>) -> Panel {
	            let panelBuilder = SendableInstantiator<Panel>(__safeDI_panelBuilder_received_)
	            let screenBuilder = SendableInstantiator<Screen> {
	                __safeDI_screenBuilder(otherPanelBuilder: otherPanelBuilder, childBuilder: childBuilder)
	            }
	            return Panel(screenBuilder: screenBuilder, panelBuilder: panelBuilder, childBuilder: childBuilder, badge: badge)
	        }
	        @Sendable nonisolated func __safeDI_panelBuilder(childBuilder: SendableInstantiator<Child>, badge: Badge, otherPanelBuilder: SendableInstantiator<Panel>) -> Panel {
	            let panelBuilder = SendableInstantiator<Panel> {
	                __safeDI_panelBuilder(childBuilder: childBuilder, badge: badge, otherPanelBuilder: otherPanelBuilder)
	            }
	            let screenBuilder = SendableInstantiator<Screen> {
	                __safeDI_screenBuilder(otherPanelBuilder: otherPanelBuilder, childBuilder: childBuilder)
	            }
	            return Panel(screenBuilder: screenBuilder, panelBuilder: panelBuilder, childBuilder: childBuilder, badge: badge)
	        }
	        @Sendable nonisolated func __safeDI_screenBuilder(otherPanelBuilder: SendableInstantiator<Panel>, childBuilder: SendableInstantiator<Child>) -> Screen {
	            let badge = Badge()
	            @Sendable nonisolated func __safeDI_panelBuilder_received() -> Panel {
	                __safeDI_panelBuilder(childBuilder: childBuilder, badge: badge, otherPanelBuilder: otherPanelBuilder)
	            }
	            let panelBuilder = SendableInstantiator<Panel>(__safeDI_panelBuilder_received)
	            return Screen(panelBuilder: panelBuilder, otherPanelBuilder: otherPanelBuilder, badge: badge)
	        }
	        @Sendable nonisolated func __safeDI_panelBuilder_(childBuilder: SendableInstantiator<Child>, badge: Badge, otherPanelBuilder: SendableInstantiator<Panel>) -> Panel {
	            let panelBuilder = SendableInstantiator<Panel> {
	                __safeDI_panelBuilder_(childBuilder: childBuilder, badge: badge, otherPanelBuilder: otherPanelBuilder)
	            }
	            let screenBuilder = SendableInstantiator<Screen> {
	                __safeDI_screenBuilder(otherPanelBuilder: otherPanelBuilder, childBuilder: childBuilder)
	            }
	            return Panel(screenBuilder: screenBuilder, panelBuilder: panelBuilder, childBuilder: childBuilder, badge: badge)
	        }
	        @Sendable nonisolated func __safeDI_panelBuilder_received_() -> Panel {
	            let childBuilder = SendableInstantiator<Child>(__safeDI_childBuilder_received)
	            let otherPanelBuilder = SendableInstantiator<Panel>(__safeDI_otherPanelBuilder_received)
	            return __safeDI_panelBuilder(childBuilder: childBuilder, badge: badge, otherPanelBuilder: otherPanelBuilder)
	        }
	        let panelBuilder = SendableInstantiator<Panel>(__safeDI_panelBuilder_received_)
	        let childBuilder = SendableInstantiator<Child>(__safeDI_childBuilder_received)
	        @Sendable nonisolated func __safeDI_otherPanelBuilder_received() -> Panel {
	            let childBuilder = SendableInstantiator<Child>(__safeDI_childBuilder_received)
	            let otherPanelBuilder = SendableInstantiator<Panel>(__safeDI_otherPanelBuilder_received)
	            return __safeDI_otherPanelBuilder(childBuilder: childBuilder, otherPanelBuilder: otherPanelBuilder)
	        }
	        let otherPanelBuilder = SendableInstantiator<Panel>(__safeDI_otherPanelBuilder_received)
	        @Sendable nonisolated func __safeDI_otherPanelBuilder_(childBuilder: SendableInstantiator<Child>, otherPanelBuilder: SendableInstantiator<Panel>) -> Panel {
	            let screenBuilder = SendableInstantiator<Screen> {
	                __safeDI_screenBuilder(otherPanelBuilder: otherPanelBuilder, childBuilder: childBuilder)
	            }
	            return Panel(screenBuilder: screenBuilder, panelBuilder: panelBuilder, childBuilder: childBuilder, badge: badge)
	        }
	        @Sendable nonisolated func __safeDI_rowBuilder() -> Row {
	            @Sendable nonisolated func __safeDI_childBuilder() -> Child {
	                let childBuilder = SendableInstantiator<Child>(__safeDI_childBuilder)
	                let otherPanelBuilder = SendableInstantiator<Panel>(__safeDI_otherPanelBuilder_received)
	                let panelBuilder = SendableInstantiator<Panel> {
	                    __safeDI_panelBuilder_(childBuilder: childBuilder, badge: badge, otherPanelBuilder: otherPanelBuilder)
	                }
	                return Child(panelBuilder: panelBuilder)
	            }
	            @Sendable nonisolated func __safeDI_childBuilder_received_() -> Child {
	                __safeDI_childBuilder()
	            }
	            let childBuilder = SendableInstantiator<Child>(__safeDI_childBuilder_received_)
	            @Sendable nonisolated func __safeDI_otherPanelBuilder_received() -> Panel {
	                let childBuilder = SendableInstantiator<Child>(__safeDI_childBuilder_received_)
	                let otherPanelBuilder = SendableInstantiator<Panel>(__safeDI_otherPanelBuilder_received)
	                return __safeDI_otherPanelBuilder_(childBuilder: childBuilder, otherPanelBuilder: otherPanelBuilder)
	            }
	            let otherPanelBuilder = SendableInstantiator<Panel>(__safeDI_otherPanelBuilder_received)
	            return Row(childBuilder: childBuilder, otherPanelBuilder: otherPanelBuilder)
	        }
	        let rowBuilder = SendableInstantiator<Row>(__safeDI_rowBuilder)
	        self.init(panelBuilder: panelBuilder, childBuilder: childBuilder, rowBuilder: rowBuilder, otherPanelBuilder: otherPanelBuilder, badge: badge)
	    }
	}
	"""

	/// 2.4.5's text of the root.
	private static let chainDeclaringEveryMateSendableTreeText = """
	extension Root {
	    public convenience init() {
	        let badge = Badge()
	        @Sendable nonisolated func __safeDI_panelBuilder(badge: Badge) -> Panel {
	            let panelBuilder = SendableInstantiator<Panel> {
	                __safeDI_panelBuilder(badge: badge)
	            }
	            let childBuilder = SendableInstantiator<Child>(__safeDI_childBuilder)
	            let otherPanelBuilder = SendableInstantiator<Panel>(__safeDI_otherPanelBuilder)
	            @Sendable nonisolated func __safeDI_screenBuilder() -> Screen {
	                let badge = Badge()
	                @Sendable nonisolated func __safeDI_panelBuilder_received() -> Panel {
	                    __safeDI_panelBuilder(badge: badge)
	                }
	                let panelBuilder = SendableInstantiator<Panel>(__safeDI_panelBuilder_received)
	                return Screen(panelBuilder: panelBuilder, otherPanelBuilder: otherPanelBuilder, badge: badge)
	            }
	            let screenBuilder = SendableInstantiator<Screen>(__safeDI_screenBuilder)
	            return Panel(screenBuilder: screenBuilder, panelBuilder: panelBuilder, childBuilder: childBuilder, badge: badge)
	        }
	        @Sendable nonisolated func __safeDI_panelBuilder_received_() -> Panel {
	            __safeDI_panelBuilder(badge: badge)
	        }
	        let panelBuilder = SendableInstantiator<Panel>(__safeDI_panelBuilder_received_)
	        @Sendable nonisolated func __safeDI_childBuilder() -> Child {
	            let childBuilder = SendableInstantiator<Child>(__safeDI_childBuilder)
	            let otherPanelBuilder = SendableInstantiator<Panel>(__safeDI_otherPanelBuilder)
	            @Sendable nonisolated func __safeDI_panelBuilder(badge: Badge) -> Panel {
	                let panelBuilder = SendableInstantiator<Panel> {
	                    __safeDI_panelBuilder(badge: badge)
	                }
	                @Sendable nonisolated func __safeDI_screenBuilder() -> Screen {
	                    let badge = Badge()
	                    @Sendable nonisolated func __safeDI_panelBuilder_received() -> Panel {
	                        __safeDI_panelBuilder(badge: badge)
	                    }
	                    let panelBuilder = SendableInstantiator<Panel>(__safeDI_panelBuilder_received)
	                    return Screen(panelBuilder: panelBuilder, otherPanelBuilder: otherPanelBuilder, badge: badge)
	                }
	                let screenBuilder = SendableInstantiator<Screen>(__safeDI_screenBuilder)
	                return Panel(screenBuilder: screenBuilder, panelBuilder: panelBuilder, childBuilder: childBuilder, badge: badge)
	            }
	            @Sendable nonisolated func __safeDI_panelBuilder_received() -> Panel {
	                __safeDI_panelBuilder(badge: badge)
	            }
	            let panelBuilder = SendableInstantiator<Panel>(__safeDI_panelBuilder_received)
	            return Child(panelBuilder: panelBuilder)
	        }
	        let childBuilder = SendableInstantiator<Child>(__safeDI_childBuilder)
	        @Sendable nonisolated func __safeDI_otherPanelBuilder() -> Panel {
	            let panelBuilder = SendableInstantiator<Panel>(__safeDI_panelBuilder_received_)
	            let childBuilder = SendableInstantiator<Child>(__safeDI_childBuilder)
	            let otherPanelBuilder = SendableInstantiator<Panel>(__safeDI_otherPanelBuilder)
	            @Sendable nonisolated func __safeDI_screenBuilder() -> Screen {
	                let badge = Badge()
	                @Sendable nonisolated func __safeDI_panelBuilder() -> Panel {
	                    let panelBuilder = SendableInstantiator<Panel>(__safeDI_panelBuilder)
	                    let screenBuilder = SendableInstantiator<Screen>(__safeDI_screenBuilder)
	                    return Panel(screenBuilder: screenBuilder, panelBuilder: panelBuilder, childBuilder: childBuilder, badge: badge)
	                }
	                let panelBuilder = SendableInstantiator<Panel>(__safeDI_panelBuilder)
	                return Screen(panelBuilder: panelBuilder, otherPanelBuilder: otherPanelBuilder, badge: badge)
	            }
	            let screenBuilder = SendableInstantiator<Screen>(__safeDI_screenBuilder)
	            return Panel(screenBuilder: screenBuilder, panelBuilder: panelBuilder, childBuilder: childBuilder, badge: badge)
	        }
	        let otherPanelBuilder = SendableInstantiator<Panel>(__safeDI_otherPanelBuilder)
	        @Sendable nonisolated func __safeDI_rowBuilder() -> Row {
	            @Sendable nonisolated func __safeDI_childBuilder() -> Child {
	                let childBuilder = SendableInstantiator<Child>(__safeDI_childBuilder)
	                let otherPanelBuilder = SendableInstantiator<Panel>(__safeDI_otherPanelBuilder)
	                @Sendable nonisolated func __safeDI_panelBuilder(badge: Badge) -> Panel {
	                    let panelBuilder = SendableInstantiator<Panel> {
	                        __safeDI_panelBuilder(badge: badge)
	                    }
	                    @Sendable nonisolated func __safeDI_screenBuilder() -> Screen {
	                        let badge = Badge()
	                        @Sendable nonisolated func __safeDI_panelBuilder_received() -> Panel {
	                            __safeDI_panelBuilder(badge: badge)
	                        }
	                        let panelBuilder = SendableInstantiator<Panel>(__safeDI_panelBuilder_received)
	                        return Screen(panelBuilder: panelBuilder, otherPanelBuilder: otherPanelBuilder, badge: badge)
	                    }
	                    let screenBuilder = SendableInstantiator<Screen>(__safeDI_screenBuilder)
	                    return Panel(screenBuilder: screenBuilder, panelBuilder: panelBuilder, childBuilder: childBuilder, badge: badge)
	                }
	                @Sendable nonisolated func __safeDI_panelBuilder_received() -> Panel {
	                    __safeDI_panelBuilder(badge: badge)
	                }
	                let panelBuilder = SendableInstantiator<Panel>(__safeDI_panelBuilder_received)
	                return Child(panelBuilder: panelBuilder)
	            }
	            let childBuilder = SendableInstantiator<Child>(__safeDI_childBuilder)
	            @Sendable nonisolated func __safeDI_otherPanelBuilder() -> Panel {
	                let childBuilder = SendableInstantiator<Child>(__safeDI_childBuilder)
	                let otherPanelBuilder = SendableInstantiator<Panel>(__safeDI_otherPanelBuilder)
	                @Sendable nonisolated func __safeDI_screenBuilder() -> Screen {
	                    let badge = Badge()
	                    @Sendable nonisolated func __safeDI_panelBuilder() -> Panel {
	                        let panelBuilder = SendableInstantiator<Panel>(__safeDI_panelBuilder)
	                        let screenBuilder = SendableInstantiator<Screen>(__safeDI_screenBuilder)
	                        return Panel(screenBuilder: screenBuilder, panelBuilder: panelBuilder, childBuilder: childBuilder, badge: badge)
	                    }
	                    let panelBuilder = SendableInstantiator<Panel>(__safeDI_panelBuilder)
	                    return Screen(panelBuilder: panelBuilder, otherPanelBuilder: otherPanelBuilder, badge: badge)
	                }
	                let screenBuilder = SendableInstantiator<Screen>(__safeDI_screenBuilder)
	                return Panel(screenBuilder: screenBuilder, panelBuilder: panelBuilder, childBuilder: childBuilder, badge: badge)
	            }
	            let otherPanelBuilder = SendableInstantiator<Panel>(__safeDI_otherPanelBuilder)
	            return Row(childBuilder: childBuilder, otherPanelBuilder: otherPanelBuilder)
	        }
	        let rowBuilder = SendableInstantiator<Row>(__safeDI_rowBuilder)
	        self.init(panelBuilder: panelBuilder, childBuilder: childBuilder, rowBuilder: rowBuilder, otherPanelBuilder: otherPanelBuilder, badge: badge)
	    }
	}
	"""

	/// A root's builder of a loop's member received beneath a type that declares a label the member's function takes.
	private static let rootsMateBeneathBodyDeclaringBadgeFixture = """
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
	    public init(panelBuilder: Instantiator<Panel>) { self.panelBuilder = panelBuilder }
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
	    public init(childBuilder: Instantiator<Child>) { self.childBuilder = childBuilder }
	    @Instantiated let childBuilder: Instantiator<Child>
	}
	@Instantiable
	public final class Mid: Instantiable {
	    public init() {  }

	}
	@Instantiable
	public final class Badge: Instantiable {
	    public init() {  }

	}
	"""

	/// The records' text of the root.
	private static let rootsMateBeneathBodyDeclaringBadgeText = """
	extension Root {
	    public convenience init() {
	        let badge = Badge()
	        func __safeDI_childBuilder() -> Child {
	            let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
	            let otherPanelBuilder = Instantiator<Panel>(__safeDI_otherPanelBuilder_received)
	            let panelBuilder = Instantiator<Panel> {
	                __safeDI_panelBuilder_(childBuilder: childBuilder, badge: badge, otherPanelBuilder: otherPanelBuilder)
	            }
	            return Child(panelBuilder: panelBuilder)
	        }
	        func __safeDI_childBuilder_received() -> Child {
	            __safeDI_childBuilder()
	        }
	        func __safeDI_otherPanelBuilder(childBuilder: Instantiator<Child>, otherPanelBuilder: Instantiator<Panel>) -> Panel {
	            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received_)
	            let screenBuilder = Instantiator<Screen> {
	                __safeDI_screenBuilder(otherPanelBuilder: otherPanelBuilder, childBuilder: childBuilder)
	            }
	            return Panel(screenBuilder: screenBuilder, panelBuilder: panelBuilder, childBuilder: childBuilder, badge: badge)
	        }
	        func __safeDI_panelBuilder(childBuilder: Instantiator<Child>, badge: Badge, otherPanelBuilder: Instantiator<Panel>) -> Panel {
	            let panelBuilder = Instantiator<Panel> {
	                __safeDI_panelBuilder(childBuilder: childBuilder, badge: badge, otherPanelBuilder: otherPanelBuilder)
	            }
	            let screenBuilder = Instantiator<Screen> {
	                __safeDI_screenBuilder(otherPanelBuilder: otherPanelBuilder, childBuilder: childBuilder)
	            }
	            return Panel(screenBuilder: screenBuilder, panelBuilder: panelBuilder, childBuilder: childBuilder, badge: badge)
	        }
	        func __safeDI_screenBuilder(otherPanelBuilder: Instantiator<Panel>, childBuilder: Instantiator<Child>) -> Screen {
	            let badge = Badge()
	            func __safeDI_panelBuilder_received() -> Panel {
	                __safeDI_panelBuilder(childBuilder: childBuilder, badge: badge, otherPanelBuilder: otherPanelBuilder)
	            }
	            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	            return Screen(panelBuilder: panelBuilder, otherPanelBuilder: otherPanelBuilder, badge: badge)
	        }
	        func __safeDI_panelBuilder_(childBuilder: Instantiator<Child>, badge: Badge, otherPanelBuilder: Instantiator<Panel>) -> Panel {
	            let panelBuilder = Instantiator<Panel> {
	                __safeDI_panelBuilder_(childBuilder: childBuilder, badge: badge, otherPanelBuilder: otherPanelBuilder)
	            }
	            let screenBuilder = Instantiator<Screen> {
	                __safeDI_screenBuilder(otherPanelBuilder: otherPanelBuilder, childBuilder: childBuilder)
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

	/// 2.4.5's text of the root.
	private static let rootsMateBeneathBodyDeclaringBadgeTreeText = """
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
	        @Sendable nonisolated func __safeDI_pageBuilder_received() -> Page {
	            let menuBuilder = SendableInstantiator<Menu>(__safeDI_menuBuilder_received)
	            return __safeDI_pageBuilder(menuBuilder: menuBuilder)
	        }
	        @Sendable nonisolated func __safeDI_menuBuilder(pageBuilder: SendableInstantiator<Page>) -> Menu {
	            let panelBuilder = SendableInstantiator<Panel> {
	                __safeDI_panelBuilder(pageBuilder: pageBuilder)
	            }
	            let pageBuilderAlias: SendableInstantiator<Page> = pageBuilder // Declared as Menu.pageBuilderAlias
	            return Menu(panelBuilder: panelBuilder, pageBuilderAlias: pageBuilderAlias)
	        }
	        @Sendable nonisolated func __safeDI_panelBuilder(pageBuilder: SendableInstantiator<Page>) -> Panel {
	            @Sendable nonisolated func __safeDI_menuBuilder_received() -> Menu {
	                __safeDI_menuBuilder(pageBuilder: pageBuilder)
	            }
	            let menuBuilder = SendableInstantiator<Menu>(__safeDI_menuBuilder_received)
	            return Panel(menuBuilder: menuBuilder)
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

	/// A root whose `t1Builder` and `t5Builder` both build `T5`, whose `T4` reads `T5`’s forwarded `t3` under another name, and
	/// whose `T6`, built through the `t6Builder` that `T4` receives, reads it only if available.
	private static let builderSharedByTwoRootBuildersFixture = """
	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(t1Builder: Instantiator<T5>, t5Builder: Instantiator<T5>) { self.t1Builder = t1Builder; self.t5Builder = t5Builder }
	    @Instantiated public let t1Builder: Instantiator<T5>
	    @Instantiated public let t5Builder: Instantiator<T5>
	}

	@Instantiable
	public final class T3: Instantiable {
	    public init() {}
	}

	@Instantiable
	public final class T5: Instantiable {
	    public init(t3: T3, t4Builder: Instantiator<T4>, t6Builder: Instantiator<T6>, t5: T4?) { self.t3 = t3; self.t4Builder = t4Builder; self.t6Builder = t6Builder; self.t5 = t5 }
	    @Received(onlyIfAvailable: true) public let t5: T4?
	    @Forwarded public let t3: T3
	    @Instantiated public let t4Builder: Instantiator<T4>
	    @Instantiated public let t6Builder: Instantiator<T6>
	}

	@Instantiable
	public final class T4: Instantiable {
	    public init(t3: T3, t3Alias: T3, t6Builder: Instantiator<T6>?) { self.t3 = t3; self.t3Alias = t3Alias; self.t6Builder = t6Builder }
	    @Received(fulfilledByDependencyNamed: "t3", ofType: T3.self) public let t3Alias: T3
	    @Forwarded public let t3: T3
	    @Received(onlyIfAvailable: true) public let t6Builder: Instantiator<T6>?
	}

	@Instantiable
	public final class T6: Instantiable {
	    public init(t5: T5?, t3Builder: Instantiator<T3>, t3Alias: T3?, t4Builder: Instantiator<T4>) { self.t5 = t5; self.t3Builder = t3Builder; self.t3Alias = t3Alias; self.t4Builder = t4Builder }
	    @Forwarded public let t5: T5?
	    @Instantiated public let t3Builder: Instantiator<T3>
	    @Received(fulfilledByDependencyNamed: "t3", ofType: T3.self, onlyIfAvailable: true) public let t3Alias: T3?
	    @Received public let t4Builder: Instantiator<T4>
	}
	"""

	/// What 2.4.5 wrote for `builderSharedByTwoRootBuildersFixture`: a function for each builder.
	private static let builderSharedByTwoRootBuildersTreeText = """
	extension Root {
	    public convenience init() {
	        func __safeDI_t1Builder(t3: T3) -> T5 {
	            func __safeDI_t4Builder(t3: T3) -> T4 {
	                let t6Builder = Instantiator<T6> {
	                    __safeDI_t6Builder(t5: $0)
	                }
	                let t3Alias: T3 = t3 // Declared as T4.t3Alias
	                return T4(t3: t3, t3Alias: t3Alias, t6Builder: t6Builder)
	            }
	            let t4Builder = Instantiator<T4> {
	                __safeDI_t4Builder(t3: $0)
	            }
	            func __safeDI_t6Builder(t5: T5?) -> T6 {
	                let t4Builder = Instantiator<T4> {
	                    __safeDI_t4Builder(t3: $0)
	                }
	                func __safeDI_t3Builder() -> T3 {
	                    T3()
	                }
	                let t3Builder = Instantiator<T3>(__safeDI_t3Builder)
	                let t3Alias: T3? = t3 // Declared as T6.t3Alias
	                return T6(t5: t5, t3Builder: t3Builder, t3Alias: t3Alias, t4Builder: t4Builder)
	            }
	            let t6Builder = Instantiator<T6> {
	                __safeDI_t6Builder(t5: $0)
	            }
	            return T5(t3: t3, t4Builder: t4Builder, t6Builder: t6Builder, t5: nil)
	        }
	        let t1Builder = Instantiator<T5> {
	            __safeDI_t1Builder(t3: $0)
	        }
	        func __safeDI_t5Builder(t3: T3) -> T5 {
	            func __safeDI_t4Builder(t3: T3) -> T4 {
	                let t6Builder = Instantiator<T6> {
	                    __safeDI_t6Builder(t5: $0)
	                }
	                let t3Alias: T3 = t3 // Declared as T4.t3Alias
	                return T4(t3: t3, t3Alias: t3Alias, t6Builder: t6Builder)
	            }
	            let t4Builder = Instantiator<T4> {
	                __safeDI_t4Builder(t3: $0)
	            }
	            func __safeDI_t6Builder(t5: T5?) -> T6 {
	                let t4Builder = Instantiator<T4> {
	                    __safeDI_t4Builder(t3: $0)
	                }
	                func __safeDI_t3Builder() -> T3 {
	                    T3()
	                }
	                let t3Builder = Instantiator<T3>(__safeDI_t3Builder)
	                let t3Alias: T3? = t3 // Declared as T6.t3Alias
	                return T6(t5: t5, t3Builder: t3Builder, t3Alias: t3Alias, t4Builder: t4Builder)
	            }
	            let t6Builder = Instantiator<T6> {
	                __safeDI_t6Builder(t5: $0)
	            }
	            return T5(t3: t3, t4Builder: t4Builder, t6Builder: t6Builder, t5: nil)
	        }
	        let t5Builder = Instantiator<T5> {
	            __safeDI_t5Builder(t3: $0)
	        }
	        self.init(t1Builder: t1Builder, t5Builder: t5Builder)
	    }
	}
	"""

	/// A root that builds the first copy of `builderPairsSharingLoopFunctions`’s `T3` plainly.
	private static let rootBuildingLoopTypePlainly = """
	@Instantiable(isRoot: true)
	public final class Other: Instantiable {
	    public init(t3: T3x1) { self.t3 = t3 }
	    @Instantiated public let t3: T3x1
	}
	"""

	/// `pairCount` copies of `builderSharedByTwoRootBuildersFixture`’s types, each pair of builders on `Root`.
	private static func builderPairsSharingLoopFunctions(pairCount: Int) -> String {
		let copies = (1...pairCount).map { index in
			"""
			@Instantiable
			public final class T3x\(index): Instantiable {
			    public init() {}
			}

			@Instantiable
			public final class T5x\(index): Instantiable {
			    public init(t3: T3x\(index), t4Builder: Instantiator<T4x\(index)>, t6Builder: Instantiator<T6x\(index)>, t5: T4x\(index)?) { self.t3 = t3; self.t4Builder = t4Builder; self.t6Builder = t6Builder; self.t5 = t5 }
			    @Received(onlyIfAvailable: true) public let t5: T4x\(index)?
			    @Forwarded public let t3: T3x\(index)
			    @Instantiated public let t4Builder: Instantiator<T4x\(index)>
			    @Instantiated public let t6Builder: Instantiator<T6x\(index)>
			}

			@Instantiable
			public final class T4x\(index): Instantiable {
			    public init(t3: T3x\(index), t3Alias: T3x\(index), t6Builder: Instantiator<T6x\(index)>?) { self.t3 = t3; self.t3Alias = t3Alias; self.t6Builder = t6Builder }
			    @Received(fulfilledByDependencyNamed: "t3", ofType: T3x\(index).self) public let t3Alias: T3x\(index)
			    @Forwarded public let t3: T3x\(index)
			    @Received(onlyIfAvailable: true) public let t6Builder: Instantiator<T6x\(index)>?
			}

			@Instantiable
			public final class T6x\(index): Instantiable {
			    public init(t5: T5x\(index)?, t3Builder: Instantiator<T3x\(index)>, t3Alias: T3x\(index)?, t4Builder: Instantiator<T4x\(index)>) { self.t5 = t5; self.t3Builder = t3Builder; self.t3Alias = t3Alias; self.t4Builder = t4Builder }
			    @Forwarded public let t5: T5x\(index)?
			    @Instantiated public let t3Builder: Instantiator<T3x\(index)>
			    @Received(fulfilledByDependencyNamed: "t3", ofType: T3x\(index).self, onlyIfAvailable: true) public let t3Alias: T3x\(index)?
			    @Received public let t4Builder: Instantiator<T4x\(index)>
			}
			"""
		}
		let parameters = (1...pairCount).map { "t1Builder\($0): Instantiator<T5x\($0)>, t5Builder\($0): Instantiator<T5x\($0)>" }.joined(separator: ", ")
		let assignments = (1...pairCount).map { "self.t1Builder\($0) = t1Builder\($0); self.t5Builder\($0) = t5Builder\($0)" }.joined(separator: "; ")
		let properties = (1...pairCount).map { "    @Instantiated public let t1Builder\($0): Instantiator<T5x\($0)>\n    @Instantiated public let t5Builder\($0): Instantiator<T5x\($0)>" }.joined(separator: "\n")
		return """
		@Instantiable(isRoot: true)
		public final class Root: Instantiable {
		    public init(\(parameters)) { \(assignments) }
		\(properties)
		}

		\(copies.joined(separator: "\n\n"))
		"""
	}

	/// A root whose `screenBuilder` and `panelBuilder` are a loop of builders, whose `Panel` builds `Row` through a builder,
	/// and whose `Row` builds its own `Badge`, `screenBuilder` and `panelBuilder`, which the `Screen` beneath receives.
	private static let receiveReadMemberBuildsAgainFixture = """
	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(screenBuilder: Instantiator<Screen>, badge: Badge, panelBuilder: Instantiator<Panel>) {
	        self.screenBuilder = screenBuilder
	        self.badge = badge
	        self.panelBuilder = panelBuilder
	    }
	    @Instantiated let screenBuilder: Instantiator<Screen>
	    @Instantiated let badge: Badge
	    @Instantiated let panelBuilder: Instantiator<Panel>
	}

	@Instantiable
	public final class Screen: Instantiable {
	    public init(panelBuilder: Instantiator<Panel>, badge: Badge, childBuilder: Instantiator<Child>) {
	        self.panelBuilder = panelBuilder
	        self.badge = badge
	        self.childBuilder = childBuilder
	    }
	    @Received let panelBuilder: Instantiator<Panel>
	    @Received let badge: Badge
	    @Instantiated let childBuilder: Instantiator<Child>
	}

	@Instantiable
	public final class Child: Instantiable {
	    public init(badge: Badge, screenBuilder: Instantiator<Screen>) {
	        self.badge = badge
	        self.screenBuilder = screenBuilder
	    }
	    @Instantiated let badge: Badge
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

	/// The records' text of the root.
	private static let receiveReadMemberBuildsAgainText = """
	extension Root {
	    public convenience init() {
	        let badge = Badge()
	        func __safeDI_screenBuilder(badge: Badge) -> Screen {
	            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	            let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
	            return Screen(panelBuilder: panelBuilder, badge: badge, childBuilder: childBuilder)
	        }
	        func __safeDI_childBuilder() -> Child {
	            let badge = Badge()
	            let screenBuilder = Instantiator<Screen> {
	                __safeDI_screenBuilder(badge: badge)
	            }
	            return Child(badge: badge, screenBuilder: screenBuilder)
	        }
	        func __safeDI_screenBuilder_received() -> Screen {
	            __safeDI_screenBuilder(badge: badge)
	        }
	        let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder_received)
	        func __safeDI_panelBuilder(screenBuilder: Instantiator<Screen>, badge: Badge) -> Panel {
	            func __safeDI_rowBuilder() -> Row {
	                let badge = Badge()
	                func __safeDI_screenBuilder(badge: Badge) -> Screen {
	                    let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	                    func __safeDI_childBuilder() -> Child {
	                        let badge = Badge()
	                        let screenBuilder = Instantiator<Screen> {
	                            __safeDI_screenBuilder(badge: badge)
	                        }
	                        return Child(badge: badge, screenBuilder: screenBuilder)
	                    }
	                    let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
	                    return Screen(panelBuilder: panelBuilder, badge: badge, childBuilder: childBuilder)
	                }
	                func __safeDI_screenBuilder_received() -> Screen {
	                    __safeDI_screenBuilder(badge: badge)
	                }
	                let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder_received)
	                func __safeDI_panelBuilder_received() -> Panel {
	                    let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder_received)
	                    return __safeDI_panelBuilder(screenBuilder: screenBuilder, badge: badge)
	                }
	                let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	                return Row(badge: badge, screenBuilder: screenBuilder, panelBuilder: panelBuilder)
	            }
	            let rowBuilder = Instantiator<Row>(__safeDI_rowBuilder)
	            return Panel(screenBuilder: screenBuilder, rowBuilder: rowBuilder, badge: badge)
	        }
	        func __safeDI_panelBuilder_received() -> Panel {
	            let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder_received)
	            return __safeDI_panelBuilder(screenBuilder: screenBuilder, badge: badge)
	        }
	        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	        self.init(screenBuilder: screenBuilder, badge: badge, panelBuilder: panelBuilder)
	    }
	}
	"""

	/// 2.4.5's text of the root.
	private static let receiveReadMemberBuildsAgainTreeText = """
	extension Root {
	    public convenience init() {
	        let badge = Badge()
	        func __safeDI_screenBuilder(badge: Badge) -> Screen {
	            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	            func __safeDI_childBuilder() -> Child {
	                let badge = Badge()
	                let screenBuilder = Instantiator<Screen> {
	                    __safeDI_screenBuilder(badge: badge)
	                }
	                return Child(badge: badge, screenBuilder: screenBuilder)
	            }
	            let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
	            return Screen(panelBuilder: panelBuilder, badge: badge, childBuilder: childBuilder)
	        }
	        func __safeDI_screenBuilder_received() -> Screen {
	            __safeDI_screenBuilder(badge: badge)
	        }
	        let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder_received)
	        func __safeDI_panelBuilder(screenBuilder: Instantiator<Screen>, badge: Badge) -> Panel {
	            func __safeDI_rowBuilder() -> Row {
	                let badge = Badge()
	                func __safeDI_screenBuilder(badge: Badge) -> Screen {
	                    let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	                    func __safeDI_childBuilder() -> Child {
	                        let badge = Badge()
	                        let screenBuilder = Instantiator<Screen> {
	                            __safeDI_screenBuilder(badge: badge)
	                        }
	                        return Child(badge: badge, screenBuilder: screenBuilder)
	                    }
	                    let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
	                    return Screen(panelBuilder: panelBuilder, badge: badge, childBuilder: childBuilder)
	                }
	                func __safeDI_screenBuilder_received() -> Screen {
	                    __safeDI_screenBuilder(badge: badge)
	                }
	                let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder_received)
	                func __safeDI_panelBuilder_received() -> Panel {
	                    let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder_received)
	                    return __safeDI_panelBuilder(screenBuilder: screenBuilder, badge: badge)
	                }
	                let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	                return Row(badge: badge, screenBuilder: screenBuilder, panelBuilder: panelBuilder)
	            }
	            let rowBuilder = Instantiator<Row>(__safeDI_rowBuilder)
	            return Panel(screenBuilder: screenBuilder, rowBuilder: rowBuilder, badge: badge)
	        }
	        func __safeDI_panelBuilder_received() -> Panel {
	            let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder_received)
	            return __safeDI_panelBuilder(screenBuilder: screenBuilder, badge: badge)
	        }
	        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	        self.init(screenBuilder: screenBuilder, badge: badge, panelBuilder: panelBuilder)
	    }
	}
	"""

	/// The root of `receiveReadMemberBuildsAgainFixture`, whose `Panel` builds `Row` lazily.
	private static let receiveReadMemberBuildsAgainLazilyFixture = """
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
	    public init(panelBuilder: Instantiator<Panel>, badge: Badge, childBuilder: Instantiator<Child>) {
	        self.panelBuilder = panelBuilder
	        self.badge = badge
	        self.childBuilder = childBuilder
	    }
	    @Received let panelBuilder: Instantiator<Panel>
	    @Received let badge: Badge
	    @Instantiated let childBuilder: Instantiator<Child>
	}

	@Instantiable
	public final class Child: Instantiable {
	    public init(badge: Badge, screenBuilder: Instantiator<Screen>) {
	        self.badge = badge
	        self.screenBuilder = screenBuilder
	    }
	    @Instantiated let badge: Badge
	    @Instantiated let screenBuilder: Instantiator<Screen>
	}

	@Instantiable
	public final class Panel: Instantiable {
	    public init(screenBuilder: Instantiator<Screen>, rowBuilder: LazilyInstantiated<Row>, badge: Badge) {
	        self.screenBuilder = screenBuilder
	        self.rowBuilder = rowBuilder
	        self.badge = badge
	    }
	    @Received let screenBuilder: Instantiator<Screen>
	    @Instantiated let rowBuilder: LazilyInstantiated<Row>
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

	/// The records' text of the root.
	private static let receiveReadMemberBuildsAgainLazilyText = """
	extension Root {
	    public convenience init() {
	        let badge = Badge()
	        func __safeDI_screenBuilder(badge: Badge) -> Screen {
	            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	            let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
	            return Screen(panelBuilder: panelBuilder, badge: badge, childBuilder: childBuilder)
	        }
	        func __safeDI_childBuilder() -> Child {
	            let badge = Badge()
	            let screenBuilder = Instantiator<Screen> {
	                __safeDI_screenBuilder(badge: badge)
	            }
	            return Child(badge: badge, screenBuilder: screenBuilder)
	        }
	        func __safeDI_screenBuilder_received() -> Screen {
	            __safeDI_screenBuilder(badge: badge)
	        }
	        let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder_received)
	        func __safeDI_panelBuilder(screenBuilder: Instantiator<Screen>, badge: Badge) -> Panel {
	            func __safeDI_rowBuilder() -> Row {
	                let badge = Badge()
	                func __safeDI_screenBuilder(badge: Badge) -> Screen {
	                    let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	                    func __safeDI_childBuilder() -> Child {
	                        let badge = Badge()
	                        let screenBuilder = Instantiator<Screen> {
	                            __safeDI_screenBuilder(badge: badge)
	                        }
	                        return Child(badge: badge, screenBuilder: screenBuilder)
	                    }
	                    let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
	                    return Screen(panelBuilder: panelBuilder, badge: badge, childBuilder: childBuilder)
	                }
	                func __safeDI_screenBuilder_received() -> Screen {
	                    __safeDI_screenBuilder(badge: badge)
	                }
	                let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder_received)
	                func __safeDI_panelBuilder_received() -> Panel {
	                    let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder_received)
	                    return __safeDI_panelBuilder(screenBuilder: screenBuilder, badge: badge)
	                }
	                let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	                return Row(badge: badge, screenBuilder: screenBuilder, panelBuilder: panelBuilder)
	            }
	            let rowBuilder = LazilyInstantiated<Row>(__safeDI_rowBuilder)
	            return Panel(screenBuilder: screenBuilder, rowBuilder: rowBuilder, badge: badge)
	        }
	        func __safeDI_panelBuilder_received() -> Panel {
	            let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder_received)
	            return __safeDI_panelBuilder(screenBuilder: screenBuilder, badge: badge)
	        }
	        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	        self.init(badge: badge, screenBuilder: screenBuilder, panelBuilder: panelBuilder)
	    }
	}
	"""

	/// 2.4.5's text of the root.
	private static let receiveReadMemberBuildsAgainLazilyTreeText = """
	extension Root {
	    public convenience init() {
	        let badge = Badge()
	        func __safeDI_screenBuilder(badge: Badge) -> Screen {
	            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	            func __safeDI_childBuilder() -> Child {
	                let badge = Badge()
	                let screenBuilder = Instantiator<Screen> {
	                    __safeDI_screenBuilder(badge: badge)
	                }
	                return Child(badge: badge, screenBuilder: screenBuilder)
	            }
	            let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
	            return Screen(panelBuilder: panelBuilder, badge: badge, childBuilder: childBuilder)
	        }
	        func __safeDI_screenBuilder_received() -> Screen {
	            __safeDI_screenBuilder(badge: badge)
	        }
	        let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder_received)
	        func __safeDI_panelBuilder(screenBuilder: Instantiator<Screen>, badge: Badge) -> Panel {
	            func __safeDI_rowBuilder() -> Row {
	                let badge = Badge()
	                func __safeDI_screenBuilder(badge: Badge) -> Screen {
	                    let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	                    func __safeDI_childBuilder() -> Child {
	                        let badge = Badge()
	                        let screenBuilder = Instantiator<Screen> {
	                            __safeDI_screenBuilder(badge: badge)
	                        }
	                        return Child(badge: badge, screenBuilder: screenBuilder)
	                    }
	                    let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
	                    return Screen(panelBuilder: panelBuilder, badge: badge, childBuilder: childBuilder)
	                }
	                func __safeDI_screenBuilder_received() -> Screen {
	                    __safeDI_screenBuilder(badge: badge)
	                }
	                let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder_received)
	                func __safeDI_panelBuilder_received() -> Panel {
	                    let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder_received)
	                    return __safeDI_panelBuilder(screenBuilder: screenBuilder, badge: badge)
	                }
	                let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	                return Row(badge: badge, screenBuilder: screenBuilder, panelBuilder: panelBuilder)
	            }
	            let rowBuilder = LazilyInstantiated<Row>(__safeDI_rowBuilder)
	            return Panel(screenBuilder: screenBuilder, rowBuilder: rowBuilder, badge: badge)
	        }
	        func __safeDI_panelBuilder_received() -> Panel {
	            let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder_received)
	            return __safeDI_panelBuilder(screenBuilder: screenBuilder, badge: badge)
	        }
	        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	        self.init(badge: badge, screenBuilder: screenBuilder, panelBuilder: panelBuilder)
	    }
	}
	"""

	/// The root of `receiveReadMemberBuildsAgainFixture`, whose `Child` also receives `panelBuilder`.
	private static let receiveReadMemberBuildsAgainForTwoReadersFixture = """
	@Instantiable(isRoot: true)
	public final class Root: Instantiable {
	    public init(screenBuilder: Instantiator<Screen>, badge: Badge, panelBuilder: Instantiator<Panel>) {
	        self.screenBuilder = screenBuilder
	        self.badge = badge
	        self.panelBuilder = panelBuilder
	    }
	    @Instantiated let screenBuilder: Instantiator<Screen>
	    @Instantiated let badge: Badge
	    @Instantiated let panelBuilder: Instantiator<Panel>
	}

	@Instantiable
	public final class Screen: Instantiable {
	    public init(panelBuilder: Instantiator<Panel>, badge: Badge, childBuilder: Instantiator<Child>) {
	        self.panelBuilder = panelBuilder
	        self.badge = badge
	        self.childBuilder = childBuilder
	    }
	    @Received let panelBuilder: Instantiator<Panel>
	    @Received let badge: Badge
	    @Instantiated let childBuilder: Instantiator<Child>
	}

	@Instantiable
	public final class Child: Instantiable {
	    public init(badge: Badge, screenBuilder: Instantiator<Screen>, panelBuilder: Instantiator<Panel>) {
	        self.badge = badge
	        self.screenBuilder = screenBuilder
	        self.panelBuilder = panelBuilder
	    }
	    @Instantiated let badge: Badge
	    @Instantiated let screenBuilder: Instantiator<Screen>
	    @Received let panelBuilder: Instantiator<Panel>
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

	/// The records' text of the root.
	private static let receiveReadMemberBuildsAgainForTwoReadersText = """
	extension Root {
	    public convenience init() {
	        let badge = Badge()
	        func __safeDI_screenBuilder(badge: Badge) -> Screen {
	            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	            let childBuilder = Instantiator<Child> {
	                __safeDI_childBuilder(panelBuilder: panelBuilder)
	            }
	            return Screen(panelBuilder: panelBuilder, badge: badge, childBuilder: childBuilder)
	        }
	        func __safeDI_childBuilder(panelBuilder: Instantiator<Panel>) -> Child {
	            let badge = Badge()
	            let screenBuilder = Instantiator<Screen> {
	                __safeDI_screenBuilder(badge: badge)
	            }
	            return Child(badge: badge, screenBuilder: screenBuilder, panelBuilder: panelBuilder)
	        }
	        func __safeDI_screenBuilder_received() -> Screen {
	            __safeDI_screenBuilder(badge: badge)
	        }
	        let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder_received)
	        func __safeDI_panelBuilder(screenBuilder: Instantiator<Screen>, badge: Badge) -> Panel {
	            func __safeDI_rowBuilder() -> Row {
	                let badge = Badge()
	                func __safeDI_screenBuilder(badge: Badge) -> Screen {
	                    let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	                    func __safeDI_childBuilder() -> Child {
	                        let badge = Badge()
	                        let screenBuilder = Instantiator<Screen> {
	                            __safeDI_screenBuilder(badge: badge)
	                        }
	                        return Child(badge: badge, screenBuilder: screenBuilder, panelBuilder: panelBuilder)
	                    }
	                    let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
	                    return Screen(panelBuilder: panelBuilder, badge: badge, childBuilder: childBuilder)
	                }
	                func __safeDI_screenBuilder_received() -> Screen {
	                    __safeDI_screenBuilder(badge: badge)
	                }
	                let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder_received)
	                func __safeDI_panelBuilder_received() -> Panel {
	                    let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder_received)
	                    return __safeDI_panelBuilder(screenBuilder: screenBuilder, badge: badge)
	                }
	                let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	                return Row(badge: badge, screenBuilder: screenBuilder, panelBuilder: panelBuilder)
	            }
	            let rowBuilder = Instantiator<Row>(__safeDI_rowBuilder)
	            return Panel(screenBuilder: screenBuilder, rowBuilder: rowBuilder, badge: badge)
	        }
	        func __safeDI_panelBuilder_received() -> Panel {
	            let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder_received)
	            return __safeDI_panelBuilder(screenBuilder: screenBuilder, badge: badge)
	        }
	        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	        self.init(screenBuilder: screenBuilder, badge: badge, panelBuilder: panelBuilder)
	    }
	}
	"""

	/// 2.4.5's text of the root.
	private static let receiveReadMemberBuildsAgainForTwoReadersTreeText = """
	extension Root {
	    public convenience init() {
	        let badge = Badge()
	        func __safeDI_screenBuilder(badge: Badge) -> Screen {
	            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	            func __safeDI_childBuilder() -> Child {
	                let badge = Badge()
	                let screenBuilder = Instantiator<Screen> {
	                    __safeDI_screenBuilder(badge: badge)
	                }
	                return Child(badge: badge, screenBuilder: screenBuilder, panelBuilder: panelBuilder)
	            }
	            let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
	            return Screen(panelBuilder: panelBuilder, badge: badge, childBuilder: childBuilder)
	        }
	        func __safeDI_screenBuilder_received() -> Screen {
	            __safeDI_screenBuilder(badge: badge)
	        }
	        let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder_received)
	        func __safeDI_panelBuilder(screenBuilder: Instantiator<Screen>, badge: Badge) -> Panel {
	            func __safeDI_rowBuilder() -> Row {
	                let badge = Badge()
	                func __safeDI_screenBuilder(badge: Badge) -> Screen {
	                    let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	                    func __safeDI_childBuilder() -> Child {
	                        let badge = Badge()
	                        let screenBuilder = Instantiator<Screen> {
	                            __safeDI_screenBuilder(badge: badge)
	                        }
	                        return Child(badge: badge, screenBuilder: screenBuilder, panelBuilder: panelBuilder)
	                    }
	                    let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
	                    return Screen(panelBuilder: panelBuilder, badge: badge, childBuilder: childBuilder)
	                }
	                func __safeDI_screenBuilder_received() -> Screen {
	                    __safeDI_screenBuilder(badge: badge)
	                }
	                let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder_received)
	                func __safeDI_panelBuilder_received() -> Panel {
	                    let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder_received)
	                    return __safeDI_panelBuilder(screenBuilder: screenBuilder, badge: badge)
	                }
	                let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	                return Row(badge: badge, screenBuilder: screenBuilder, panelBuilder: panelBuilder)
	            }
	            let rowBuilder = Instantiator<Row>(__safeDI_rowBuilder)
	            return Panel(screenBuilder: screenBuilder, rowBuilder: rowBuilder, badge: badge)
	        }
	        func __safeDI_panelBuilder_received() -> Panel {
	            let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder_received)
	            return __safeDI_panelBuilder(screenBuilder: screenBuilder, badge: badge)
	        }
	        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder_received)
	        self.init(screenBuilder: screenBuilder, badge: badge, panelBuilder: panelBuilder)
	    }
	}
	"""

	/// `rootCount` copies of `receiveReadMemberBuildsAgainFixture`'s types, each beneath a root and `depth` links of its
	/// own, with `width` rows on each `Panel` that each build the loop again.
	private static func receiveReadMembers(rootCount: Int, depth: Int, width: Int) -> String {
		(1...rootCount).map { copy in
			let links = (1...depth).map { link in
				let built = link == depth ? "holderBuilder: Instantiator<Holderx\(copy)>" : "link\(link + 1)Builder: Instantiator<Link\(link + 1)x\(copy)>"
				let label = built.prefix { $0 != ":" }
				return """
				@Instantiable\(link == 1 ? "(isRoot: true)" : "")
				public final class Link\(link)x\(copy): Instantiable {
				    public init(\(built)) { self.\(label) = \(label) }
				    @Instantiated let \(built)
				}
				"""
			}
			let rowParameters = (1...width).map { "row\($0)Builder: Instantiator<Row\($0)x\(copy)>" }.joined(separator: ", ")
			let rowAssignments = (1...width).map { "self.row\($0)Builder = row\($0)Builder" }.joined(separator: "; ")
			let rowProperties = (1...width).map { "    @Instantiated let row\($0)Builder: Instantiator<Row\($0)x\(copy)>" }.joined(separator: "\n")
			let rows = (1...width).map { row in
				"""
				@Instantiable
				public final class Row\(row)x\(copy): Instantiable {
				    public init(badge: Badge, screenBuilder: Instantiator<Screenx\(copy)>, panelBuilder: Instantiator<Panelx\(copy)>) { self.badge = badge; self.screenBuilder = screenBuilder; self.panelBuilder = panelBuilder }
				    @Instantiated let badge: Badge
				    @Instantiated let screenBuilder: Instantiator<Screenx\(copy)>
				    @Instantiated let panelBuilder: Instantiator<Panelx\(copy)>
				}
				"""
			}
			return """
			\(links.joined(separator: "\n\n"))

			@Instantiable
			public final class Holderx\(copy): Instantiable {
			    public init(screenBuilder: Instantiator<Screenx\(copy)>, badge: Badge, panelBuilder: Instantiator<Panelx\(copy)>) { self.screenBuilder = screenBuilder; self.badge = badge; self.panelBuilder = panelBuilder }
			    @Instantiated let screenBuilder: Instantiator<Screenx\(copy)>
			    @Instantiated let badge: Badge
			    @Instantiated let panelBuilder: Instantiator<Panelx\(copy)>
			}

			@Instantiable
			public final class Screenx\(copy): Instantiable {
			    public init(panelBuilder: Instantiator<Panelx\(copy)>, badge: Badge, childBuilder: Instantiator<Childx\(copy)>) { self.panelBuilder = panelBuilder; self.badge = badge; self.childBuilder = childBuilder }
			    @Received let panelBuilder: Instantiator<Panelx\(copy)>
			    @Received let badge: Badge
			    @Instantiated let childBuilder: Instantiator<Childx\(copy)>
			}

			@Instantiable
			public final class Childx\(copy): Instantiable {
			    public init(badge: Badge, screenBuilder: Instantiator<Screenx\(copy)>) { self.badge = badge; self.screenBuilder = screenBuilder }
			    @Instantiated let badge: Badge
			    @Instantiated let screenBuilder: Instantiator<Screenx\(copy)>
			}

			@Instantiable
			public final class Panelx\(copy): Instantiable {
			    public init(screenBuilder: Instantiator<Screenx\(copy)>, \(rowParameters), badge: Badge) { self.screenBuilder = screenBuilder; \(rowAssignments); self.badge = badge }
			    @Received let screenBuilder: Instantiator<Screenx\(copy)>
			\(rowProperties)
			    @Received let badge: Badge
			}

			\(rows.joined(separator: "\n\n"))
			"""
		}.joined(separator: "\n\n") + """


		@Instantiable
		public final class Badge: Instantiable {
		    public init() {}
		}
		"""
	}
}
