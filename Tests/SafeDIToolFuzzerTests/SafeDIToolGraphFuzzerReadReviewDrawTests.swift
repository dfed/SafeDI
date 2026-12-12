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
@testable import SafeDIToolTestSupport

/// The base corpus's draws of the shapes in which a read review of the generator found a value that differs from 2.4.5's.
/// The corpora draw none of them (`drawsReadReviewFinds`) until the generator hands each reader 2.4.5's value, so these
/// tests switch the draws on; the value hunts switch them on too, and compare each reader with 2.4.5's.
struct SafeDIToolGraphFuzzerReadReviewDrawTests {
	@Test
	func baseCorpus_drawsOnlyIfAvailableReadInCycleReenteredTwoWays_inPinnedNumberOfGraphs() {
		// The draw is deterministic, so a change in its share is a reviewed diff.
		var drawn = 0
		var reenteredTwoWays = 0
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount) {
			let source = GraphFuzzerGenerator.$drawsReadReviewFinds.withValue(true) {
				GraphFuzzerGenerator.fixture(forSeed: seed).swiftFileContent.joined(separator: "\n")
			}
			guard source.contains("_ReentryTop") else { continue }
			drawn += 1
			if source.contains("_ReentrySide") {
				reenteredTwoWays += 1
			}
		}
		#expect(drawn == 595)
		#expect(reenteredTwoWays == 479)
	}

	@Test(arguments: [UInt64(12), 14, 93, 141])
	func generate_acceptsReentryTopAndCompiles_whenCycleIsReenteredBeneathTypeInstantiatingLabelItsMiddleReadsOnlyIfAvailable(seed: UInt64) async throws {
		// 2.4.5 accepts `ReentryTop`'s tree, and its mock compiles; so must the line, whatever value it hands each reader.
		let fixture = GraphFuzzerGenerator.$drawsReadReviewFinds.withValue(true) { GraphFuzzerGenerator.fixture(forSeed: seed, storingEveryParameter: true) }
		#expect(fixture.swiftFileContent.joined(separator: "\n").contains("S\(seed)_ReentryTop"))
		var files = [String: String]()
		for (index, content) in fixture.swiftFileContent.enumerated() {
			files[String(format: "F%03d.swift", index)] = content
		}
		var filesToDelete = [URL]()
		defer { for file in filesToDelete {
			try? FileManager.default.removeItem(at: file)
		} }
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles?.values.contains { $0.contains("extension S\(seed)_ReentryTop") } == true)
	}

	@Test
	func baseCorpus_drawsRenameInSendableBuilderDeclaringItsLabelLater_inPinnedNumberOfGraphs() {
		// The draw is deterministic, so a change in its share is a reviewed diff.
		var drawn = 0
		var builtLazily = 0
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount) {
			let source = GraphFuzzerGenerator.$drawsReadReviewFinds.withValue(true) {
				GraphFuzzerGenerator.fixture(forSeed: seed).swiftFileContent.joined(separator: "\n")
			}
			guard source.contains("_SendRenameRoot") else { continue }
			drawn += 1
			if source.contains("let sendRenameSession: SendableLazilyInstantiated") {
				builtLazily += 1
			}
		}
		#expect(drawn == 258)
		#expect(builtLazily == 127)
	}

	@Test
	func generate_laysOutRootBindingSessionsRenameToNil_whenSendableBuilderDeclaresRenamedLabelAfterReader() async throws {
		// 2.4.5 binds the rename in `SendRenameSession`'s `@Sendable` function to `nil`, and the root's own to the root's store,
		// and lays the root out; so must the line, in each of the first ten graphs of the draw the tool accepts. A graph whose
		// other types the tool rejects is not this draw's to judge; a refusal ("cannot yet generate") fails the test.
		var laidOut = 0
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount) where laidOut < 10 {
			let fixture = GraphFuzzerGenerator.$drawsReadReviewFinds.withValue(true) { GraphFuzzerGenerator.fixture(forSeed: seed, storingEveryParameter: true) }
			guard fixture.swiftFileContent.joined(separator: "\n").contains("S\(seed)_SendRenameRoot") else { continue }
			var files = [String: String]()
			for (index, content) in fixture.swiftFileContent.enumerated() {
				files[String(format: "F%03d.swift", index)] = content
			}
			var filesToDelete = [URL]()
			defer { for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			} }
			let output: TestOutput
			do {
				output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
			} catch {
				#expect(!"\(error)".contains("cannot yet generate"), "seed \(seed): \(error)")
				continue
			}
			// The root's bindings of the rename, in the order its code declares them: the root's own cache reads the root's
			// store, and the session's, in its `@Sendable` function, `nil`.
			let root = output.generatedFiles?.values.first { $0.contains("extension S\(seed)_SendRenameRoot") } ?? ""
			let renameBindings = root.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { $0.hasPrefix("let sendRenameStoreIfAny:") }
			#expect(renameBindings == [
				"let sendRenameStoreIfAny: S\(seed)_SendRenameStore? = sendRenameStore // Declared as S\(seed)_SendRenameCache.sendRenameStoreIfAny",
				"let sendRenameStoreIfAny: S\(seed)_SendRenameStore? = nil // Declared as S\(seed)_SendRenameCache.sendRenameStoreIfAny",
			], "seed \(seed)")
			laidOut += 1
		}
		#expect(laidOut == 10)
	}

	@Test
	func baseCorpus_drawsOnlyIfAvailableReadOnTwoRoutesOneBeneathItsProvider_inPinnedNumberOfGraphs() {
		// The draw is deterministic, so a change in its share is a reviewed diff.
		var drawn = 0
		var fulfilledByProtocol = 0
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount) {
			let source = GraphFuzzerGenerator.$drawsReadReviewFinds.withValue(true) {
				GraphFuzzerGenerator.fixture(forSeed: seed).swiftFileContent.joined(separator: "\n")
			}
			guard source.contains("_RouteRoot") else { continue }
			drawn += 1
			if source.contains("_RouteValue") {
				fulfilledByProtocol += 1
			}
		}
		#expect(drawn == 632)
		#expect(fulfilledByProtocol == 329)
	}

	@Test(arguments: [UInt64(12), 13, 133, 141])
	func generate_acceptsRouteRootAndCompiles_whenOnlyIfAvailableReadIsReachedOnTwoRoutesOneBeneathItsProvider(seed: UInt64) async throws {
		// 2.4.5 accepts `RouteRoot`'s tree, and its mock compiles; so must the line, whatever value it hands each reader.
		let fixture = GraphFuzzerGenerator.$drawsReadReviewFinds.withValue(true) { GraphFuzzerGenerator.fixture(forSeed: seed, storingEveryParameter: true) }
		#expect(fixture.swiftFileContent.joined(separator: "\n").contains("S\(seed)_RouteRoot"))
		var files = [String: String]()
		for (index, content) in fixture.swiftFileContent.enumerated() {
			files[String(format: "F%03d.swift", index)] = content
		}
		var filesToDelete = [URL]()
		defer { for file in filesToDelete {
			try? FileManager.default.removeItem(at: file)
		} }
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles?.values.contains { $0.contains("extension S\(seed)_RouteRoot") } == true)
	}

	@Test
	func baseCorpus_drawsTypeBuiltAsItselfAndAsProtocolInOneCycle_inPinnedNumberOfGraphs() {
		// The draw is deterministic, so a change in its share is a reviewed diff.
		var drawn = 0
		var mixesSendableForms = 0
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount) {
			let source = GraphFuzzerGenerator.$drawsReadReviewFinds.withValue(true) {
				GraphFuzzerGenerator.fixture(forSeed: seed).swiftFileContent.joined(separator: "\n")
			}
			guard source.contains("_FormRoot") else { continue }
			drawn += 1
			if source.contains("SendableErasedInstantiator<(), any S\(seed)_FormProtocol>") != source.contains("SendableInstantiator<S\(seed)_FormHead>") {
				mixesSendableForms += 1
			}
		}
		#expect(drawn == 796)
		#expect(mixesSendableForms == 107)
	}

	@Test(arguments: [UInt64(18), 30, 45, 104])
	func generate_acceptsFormRootAndCompiles_whenCycleBuildsTypeAsItselfAndAsProtocol(seed: UInt64) async throws {
		// 2.4.5 accepts `FormRoot`'s tree, and its mock compiles; so must the line, whatever value it hands each reader.
		let fixture = GraphFuzzerGenerator.$drawsReadReviewFinds.withValue(true) { GraphFuzzerGenerator.fixture(forSeed: seed, storingEveryParameter: true) }
		#expect(fixture.swiftFileContent.joined(separator: "\n").contains("S\(seed)_FormRoot"))
		var files = [String: String]()
		for (index, content) in fixture.swiftFileContent.enumerated() {
			files[String(format: "F%03d.swift", index)] = content
		}
		var filesToDelete = [URL]()
		defer { for file in filesToDelete {
			try? FileManager.default.removeItem(at: file)
		} }
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles?.values.contains { $0.contains("extension S\(seed)_FormRoot") } == true)
	}

	@Test
	func corpora_drawCountedDefaults_inPinnedNumberOfGraphs() {
		// The draw is deterministic, so a change in its share is a reviewed diff.
		var drawnInBase = 0
		var drawnInSeam = 0
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount) {
			let base = GraphFuzzerGenerator.$drawsReadReviewFinds.withValue(true) {
				GraphFuzzerGenerator.fixture(forSeed: seed).swiftFileContent.joined(separator: "\n")
			}
			if base.contains("S\(seed)_DefaultCounts.next()") {
				drawnInBase += 1
			}
			guard seed < 2_000 else { continue }
			let seam = GraphFuzzerGenerator.$drawsReadReviewFinds.withValue(true) {
				GraphFuzzerGenerator.fixture(forSeed: seed, features: [.generateDependencyTree]).swiftFileContent.joined(separator: "\n")
			}
			if seam.contains("S\(seed)_DefaultCounts.next()") {
				drawnInSeam += 1
			}
		}
		#expect(drawnInBase == 1_263)
		#expect(drawnInSeam == 249)
	}

	@Test
	func publicMockCorpus_drawsSendableErasedBuildersOfPublicMock_inPinnedNumberOfGraphs() {
		// The draw is deterministic, so a change in its share is a reviewed diff.
		var drawn = 0
		var closesCycle = 0
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.publicMockCorpusSeedCount) {
			let source = GraphFuzzerGenerator.$drawsReadReviewFinds.withValue(true) {
				GraphFuzzerGenerator.fixture(forSeed: seed, features: [.generateMockPublic]).swiftFileContent.joined(separator: "\n")
			}
			guard source.contains("_ErasedHome") else { continue }
			drawn += 1
			if let part = source.range(of: "class S\(seed)_ErasedPart"), let end = source.range(of: "\n}\n", range: part.upperBound..<source.endIndex), source[part.upperBound..<end.lowerBound].contains("SendableErasedInstantiator") {
				closesCycle += 1
			}
		}
		#expect(drawn == 140)
		#expect(closesCycle == 68)
	}

	@Test(arguments: [UInt64(18), 19, 45, 64])
	func generate_acceptsErasedHomeAndCompiles_whenPublicMockBuildsTypeThroughSendableErasedBuilders(seed: UInt64) async throws {
		// 2.4.5 accepts `ErasedHome`'s public mock, called from `ErasedApp`'s mock, and it compiles; so must the line.
		let fixture = GraphFuzzerGenerator.$drawsReadReviewFinds.withValue(true) { GraphFuzzerGenerator.fixture(forSeed: seed, features: [.generateMockPublic]) }
		#expect(fixture.swiftFileContent.joined(separator: "\n").contains("S\(seed)_ErasedHome"))
		let toolRuns = try await GraphFuzzerOracle.toolRuns(of: fixture, renamings: [])
		guard case .accepted = toolRuns.firstOutcome else {
			Issue.record("seed \(seed) is rejected: \(toolRuns.firstOutcome)")
			return
		}
		let failures = try await GraphFuzzerOracle.compilationFailures(of: [toolRuns])
		#expect(failures.isEmpty, "\(failures.values.map { String(describing: $0) }.joined(separator: "\n"))")
	}

	@Test
	func baseCorpus_drawsLabelReceivedAsAnotherTypeAtMockRoot_inPinnedNumberOfGraphs() {
		// The draw is deterministic, so a change in its share is a reviewed diff.
		var drawn = 0
		var topBuildsReader = 0
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount) {
			let fixture = GraphFuzzerGenerator.$drawsReadReviewFinds.withValue(true) { GraphFuzzerGenerator.fixture(forSeed: seed) }
			guard let top = fixture.swiftFileContent.first(where: { $0.contains("class S\(seed)_LabelTop") }) else { continue }
			drawn += 1
			if top.contains("let labelReader: S\(seed)_LabelReader") {
				topBuildsReader += 1
			}
		}
		#expect(drawn == 583)
		#expect(topBuildsReader == 286)
	}

	@Test(arguments: [UInt64(12), 95, 259, 539])
	func generate_acceptsLabelTopAndCompiles_whenMockRootReceivesLabelAsAnotherType(seed: UInt64) async throws {
		// 2.4.5 accepts `LabelTop`'s tree, and its mock compiles; so must the line, whatever value it hands each reader.
		let fixture = GraphFuzzerGenerator.$drawsReadReviewFinds.withValue(true) { GraphFuzzerGenerator.fixture(forSeed: seed, storingEveryParameter: true) }
		#expect(fixture.swiftFileContent.joined(separator: "\n").contains("S\(seed)_LabelTop"))
		var files = [String: String]()
		for (index, content) in fixture.swiftFileContent.enumerated() {
			files[String(format: "F%03d.swift", index)] = content
		}
		var filesToDelete = [URL]()
		defer { for file in filesToDelete {
			try? FileManager.default.removeItem(at: file)
		} }
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles?.values.contains { $0.contains("extension S\(seed)_LabelTop") } == true)
	}

	@Test
	func baseCorpus_drawsOnlyIfAvailableReaderBeneathDeclarerAndReceiver_inPinnedNumberOfGraphs() {
		// The draw is deterministic, so a change in its share is a reviewed diff.
		var drawn = 0
		var renamed = 0
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount) {
			let fixture = GraphFuzzerGenerator.$drawsReadReviewFinds.withValue(true) { GraphFuzzerGenerator.fixture(forSeed: seed) }
			guard let reader = fixture.swiftFileContent.first(where: { $0.contains("class S\(seed)_DualReadReader") }) else { continue }
			drawn += 1
			if reader.contains("let dualReadAlias:") {
				renamed += 1
			}
		}
		#expect(drawn == 572)
		#expect(renamed == 190)
	}

	@Test(arguments: [UInt64(21), 93, 208, 305])
	func generate_acceptsDualReadTopAndCompiles_whenReaderIsBuiltBeneathDeclarerAndReceiver(seed: UInt64) async throws {
		// 2.4.5 accepts `DualReadTop`'s tree, and its mocks compile; so must the line, whatever value it hands each reader.
		let fixture = GraphFuzzerGenerator.$drawsReadReviewFinds.withValue(true) { GraphFuzzerGenerator.fixture(forSeed: seed, storingEveryParameter: true) }
		#expect(fixture.swiftFileContent.joined(separator: "\n").contains("S\(seed)_DualReadTop"))
		var files = [String: String]()
		for (index, content) in fixture.swiftFileContent.enumerated() {
			files[String(format: "F%03d.swift", index)] = content
		}
		var filesToDelete = [URL]()
		defer { for file in filesToDelete {
			try? FileManager.default.removeItem(at: file)
		} }
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.generatedFiles?.values.contains { $0.contains("extension S\(seed)_DualReadTop") } == true)
	}

	@Test
	func baseCorpus_drawsLazyRenameReadBeforeAndAfterItsValue_inPinnedNumberOfGraphs() {
		// The draw is deterministic, so a change in its share is a reviewed diff.
		var drawn = 0
		var valueReceivesFirst = 0
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount) {
			let fixture = GraphFuzzerGenerator.$drawsReadReviewFinds.withValue(true) { GraphFuzzerGenerator.fixture(forSeed: seed) }
			guard let value = fixture.swiftFileContent.first(where: { $0.contains("class S\(seed)_LazyRenameValue") }) else { continue }
			drawn += 1
			if value.contains("let lazyRenameFirst:") {
				valueReceivesFirst += 1
			}
		}
		#expect(drawn == 629)
		#expect(valueReceivesFirst == 324)
	}

	@Test(arguments: [UInt64(108), 121, 145, 295])
	func generate_acceptsLazyRenameHostAndCompiles_whenReadersAreDeclaredBeforeAndAfterTheLazyValue(seed: UInt64) async throws {
		// 2.4.6 builds each reader in place, and its mocks compile; so must the line.
		let fixture = GraphFuzzerGenerator.$drawsReadReviewFinds.withValue(true) { GraphFuzzerGenerator.fixture(forSeed: seed, storingEveryParameter: true) }
		#expect(fixture.swiftFileContent.joined(separator: "\n").contains("S\(seed)_LazyRenameHost"))
		let toolRuns = try await GraphFuzzerOracle.toolRuns(of: fixture, renamings: [])
		guard case .accepted = toolRuns.firstOutcome else {
			Issue.record("seed \(seed) is rejected: \(toolRuns.firstOutcome)")
			return
		}
		let failures = try await GraphFuzzerOracle.compilationFailures(of: [toolRuns])
		#expect(failures.isEmpty, "\(failures.values.map { String(describing: $0) }.joined(separator: "\n"))")
	}

	@Test
	func publicMockCorpus_drawsOverridesOfPublicMockAcrossSiblingsAndCycles_inPinnedNumberOfGraphs() {
		// The draw is deterministic, so a change in its share is a reviewed diff.
		var drawn = 0
		var siblings = 0
		var builderChains = 0
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.publicMockCorpusSeedCount) {
			let source = GraphFuzzerGenerator.$drawsReadReviewFinds.withValue(true) {
				GraphFuzzerGenerator.fixture(forSeed: seed, features: [.generateMockPublic]).swiftFileContent.joined(separator: "\n")
			}
			guard source.contains("class S\(seed)_OrderHome") else { continue }
			drawn += 1
			if source.contains("class S\(seed)_OrderSecond") {
				siblings += 1
			} else if source.contains("let orderFirstBuilder:") {
				builderChains += 1
			}
		}
		#expect(drawn == 461)
		#expect(siblings == 147)
		#expect(builderChains == 151)
	}

	@Test(arguments: [UInt64(3), 16, 19, 22])
	func generate_acceptsOrderHomeAndCompiles_whenPublicMockOverridesCrossSiblingsOrCycles(seed: UInt64) async throws {
		// 2.4.6 accepts `OrderHome`'s public mock, and it compiles; so must the line.
		let fixture = GraphFuzzerGenerator.$drawsReadReviewFinds.withValue(true) { GraphFuzzerGenerator.fixture(forSeed: seed, features: [.generateMockPublic]) }
		#expect(fixture.swiftFileContent.joined(separator: "\n").contains("S\(seed)_OrderHome"))
		let toolRuns = try await GraphFuzzerOracle.toolRuns(of: fixture, renamings: [])
		guard case .accepted = toolRuns.firstOutcome else {
			Issue.record("seed \(seed) is rejected: \(toolRuns.firstOutcome)")
			return
		}
		let failures = try await GraphFuzzerOracle.compilationFailures(of: [toolRuns])
		#expect(failures.isEmpty, "\(failures.values.map { String(describing: $0) }.joined(separator: "\n"))")
	}

	@Test
	func seamCorpus_drawsOnlyIfAvailableRenameInsideHoleFill_inPinnedNumberOfGraphs() {
		// The draw is deterministic, so a change in its share is a reviewed diff.
		var drawn = 0
		var callsPublicMock = 0
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.seamCorpusSeedCount) {
			let source = GraphFuzzerGenerator.$drawsReadReviewFinds.withValue(true) {
				GraphFuzzerGenerator.fixture(forSeed: seed, features: [.generateDependencyTree]).swiftFileContent.joined(separator: "\n")
			}
			guard source.contains("class S\(seed)_HoleRenameSeam") else { continue }
			drawn += 1
			if source.contains("@Instantiable(generateMock: .public)\npublic final class S\(seed)_HoleRenameSeam") {
				callsPublicMock += 1
			}
		}
		#expect(drawn == 234)
		#expect(callsPublicMock == 90)
	}

	@Test(arguments: [UInt64(98), 180, 223, 300])
	func generate_acceptsHoleRenameRoot_whenFillIsReachedWithLabelPlainAndLazy(seed: UInt64) async throws {
		// 2.4.6 accepts the fill, and its output compiles; the line accepts it too (its output does not compile yet, a
		// known read-review red, so this checks acceptance only).
		let fixture = GraphFuzzerGenerator.$drawsReadReviewFinds.withValue(true) { GraphFuzzerGenerator.fixture(forSeed: seed, features: [.generateDependencyTree]) }
		#expect(fixture.swiftFileContent.joined(separator: "\n").contains("S\(seed)_HoleRenameRoot"))
		let toolRuns = try await GraphFuzzerOracle.toolRuns(of: fixture, renamings: [])
		guard case .accepted = toolRuns.firstOutcome else {
			Issue.record("seed \(seed) is rejected: \(toolRuns.firstOutcome)")
			return
		}
	}
}
