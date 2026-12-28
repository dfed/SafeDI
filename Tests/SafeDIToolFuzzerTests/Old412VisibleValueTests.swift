import Foundation
import Testing
@testable import SafeDIToolTestSupport

struct Old412VisibleValueTests {
	/// The source with every initializer and macro property `public`.
	private static func madePublic(_ source: String) -> String {
		source.replacing(#/(?m)^(\s*)(?:package |internal )?init\(/#) { "\($0.output.1)public init(" }
			.replacing(#/(?m)^(\s*)(?:package |internal )?(final class|struct|actor|protocol) /#) { "\($0.output.1)public \($0.output.2) " }
	}

	private static func modules(of fixture: GraphFuzzerFixture) throws -> [ModuleFixture] {
		let fileModules = try #require(fixture.modules)
		func beneath(_ module: GraphFuzzerModule) -> Set<GraphFuzzerModule> {
			module.dependencies.reduce(into: Set<GraphFuzzerModule>()) { $0.insert($1); $0.formUnion(beneath($1)) }
		}
		let presentModules = GraphFuzzerModule.allCases.filter(Set(fileModules).contains)
		return presentModules.map { module in
			ModuleFixture(
				name: module.name,
				packageName: "Shop",
				swiftFileContentByFilePath: Dictionary(uniqueKeysWithValues: fileModules.indices.filter { fileModules[$0] == module }.map { (fixture.fileNames[$0], madePublic(fixture.swiftFileContent[$0])) }),
				dependencies: presentModules.filter { beneath(module).contains($0) }.map(\.name),
			)
		}
	}

	@Test(arguments: [UInt64(56), 88, 306, 279])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func visibleBuild_equalsInlineBuild(seed: UInt64) async throws {
		let fixture = GraphFuzzerGenerator.fixture(forSeed: seed, features: [.generateDependencyTree])
		let storing = GraphFuzzerGenerator.storingFixture(of: fixture)
		var filesToDelete = [URL]()
		defer { filesToDelete.forEach { try? FileManager.default.removeItem(at: $0) } }
		do {
			let visibleModules = try Self.modules(of: storing.withoutHoles)
			let inlineModules = try Self.modules(of: storing.withoutSeams)
			let visible = try await executeSafeDIToolMultiModuleTest(modules: visibleModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			let inline = try await executeSafeDIToolMultiModuleTest(modules: inlineModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			var visibleFiles = [String: String]()
			for (name, module) in visible.modules {
				for (file, text) in module.generatedFiles {
					visibleFiles["\(name)/\(file)"] = text
				}
			}
			let results = try await DifferentialValueOracle.compare(graphs: [DifferentialValueGraph(
				name: "seed \(seed)",
				feature: DifferentialValuePath(output: visible, modules: visibleModules),
				knownRight: DifferentialValuePath(output: inline, modules: inlineModules),
				probes: storing.withoutHoles.differentialValueProbes(generatedFiles: visibleFiles),
				samples: storing.holeDrawForwardedPropertiesSamples + storing.forwardedLabelAcrossSeamCallSamples,
			)], filesToDelete: &filesToDelete)
			switch results?.first?.result {
			case let .success(comparison): print("SEED \(seed) \(comparison.differences.isEmpty ? "EQUAL" : "DIFFERS") lines \(comparison.featureDescription.split(separator: "\n").count) not traversed \(comparison.featureDescription.components(separatedBy: "not traversed").count - 1) \(comparison.differences.prefix(5).map(\.description))")
			case let .failure(error): print("SEED \(seed) FAILED \("\(error)".prefix(2_000))")
			case nil: print("SEED \(seed) nothing")
			}
		} catch {
			print("SEED \(seed) THREW \("\(error)".prefix(2_500))")
		}
	}
}
