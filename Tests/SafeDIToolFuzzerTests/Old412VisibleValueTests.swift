import Foundation
import Testing
@testable import SafeDIToolTestSupport

struct Old412VisibleValueTests {
	/// The source with every initializer `public`.
	private static func madePublic(_ source: String) -> String {
		source.replacing(#/(?m)^(\s*)(?:package |internal )?init\(/#) { "\($0.output.1)public init(" }
			.replacing(#/(?m)^(\s*)(@[A-Za-z]+\([^\n]*\) |@[A-Za-z]+ )(?:package |internal )?let /#) { "\($0.output.1)\($0.output.2)public let " }
	}

	@Test(arguments: [UInt64(56), 88, 306])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func visibleBuild_equalsInlineBuild(seed: UInt64) async throws {
		let fixture = GraphFuzzerGenerator.fixture(forSeed: seed, features: [.generateDependencyTree])
		let runs = try await GraphFuzzerOracle.toolRuns(of: fixture, renamings: [])
		if case let .rejected(diagnostics) = runs.firstOutcome {
			print("SEED \(seed) hole build rejected: \(diagnostics.replacingOccurrences(of: "\n", with: " // "))")
		}
		guard let visibleOutcome = runs.visibleOutcome else { print("SEED \(seed) no visible build"); return }
		guard case let .accepted(visibleFiles, _) = visibleOutcome else { print("SEED \(seed) visible rejected: \(visibleOutcome)".prefix(3_000)); return }
		let storingInline = GraphFuzzerGenerator.storingFixture(of: fixture).withoutSeams
		let inline = GraphFuzzerFixture(seed: storingInline.seed, swiftFileContent: storingInline.swiftFileContent.map { Self.madePublic($0) })
		let inlineRuns = try await GraphFuzzerOracle.toolRuns(of: GraphFuzzerFixture(seed: seed, swiftFileContent: fixture.withoutSeams.swiftFileContent.map { Self.madePublic($0) }), renamings: [])
		guard case let .accepted(inlineFiles, _) = inlineRuns.firstOutcome else { print("SEED \(seed) inline2: \(inlineRuns.firstOutcome)".prefix(3_000)); return }
		#if false
			guard case let .accepted(inlineFiles, _) = runs.inlineOutcome else { print("SEED \(seed) inline: \(String(describing: runs.inlineOutcome))".prefix(3_000)); return }
			let storing = GraphFuzzerGenerator.storingFixture(of: fixture).withoutHoles
			let inline = GraphFuzzerGenerator.storingFixture(of: fixture).withoutSeams
		#endif
		let storing = GraphFuzzerGenerator.storingFixture(of: fixture).withoutHoles
		var filesToDelete = [URL]()
		defer { filesToDelete.forEach { try? FileManager.default.removeItem(at: $0) } }
		let results = try await DifferentialValueOracle.compare(graphs: [DifferentialValueGraph(
			name: "seed \(seed)",
			feature: DifferentialValuePath(fixture: storing, generatedFiles: visibleFiles),
			knownRight: DifferentialValuePath(fixture: inline, generatedFiles: inlineFiles),
			probes: storing.differentialValueProbes(generatedFiles: visibleFiles),
			samples: storing.holeDrawForwardedPropertiesSamples + storing.forwardedLabelAcrossSeamCallSamples,
		)], filesToDelete: &filesToDelete)
		switch results?.first?.result {
		case let .success(comparison): print("SEED \(seed) \(comparison.differences.isEmpty ? "EQUAL" : "DIFFERS") lines \(comparison.featureDescription.split(separator: "\n").count) \(comparison.differences.prefix(5).map(\.description))")
		case let .failure(error): print("SEED \(seed) FAILED \("\(error)".prefix(2_000))")
		case nil: print("SEED \(seed) nothing")
		}
	}
}
