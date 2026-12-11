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

/// The work of solving the parameters of the functions lazy cycles close on (`TypeFactsGraph.cycleFunctionParameters(in:)`)
/// and of folding what the calls inside a public mock's fills hide (`TypeFactsGraph.fillReentryHidings(ofFillsOf:…)`), on
/// layers of two types that each build both types of the next layer and themselves through an `Instantiator`, beneath
/// a public mock of another module whose hole the layers fill. Each route through the layers was a place of a cycle's
/// function, so the work grew by a factor with each layer; it grows with the layers now.
struct SafeDIToolCycleLabelsPerDeclarationGrowthTests: ~Copyable {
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
	mutating func generate_solvesCycleLabelsInWorkThatAtMostDoublesWithTheLayers_whenLastLayerBuildsTheFirstAgain() async throws {
		// The last layer also builds both first-layer types through `Instantiator`s, so every layer is on one cycle and each
		// route through the layers was a place of each function: keyed by the members of the cycle above each place, the
		// work grew by about ten times with each layer. Each layer adds the same work, 66 and 108.
		let work = try await solvingWork(layerCounts: [12, 24, 48], closesLastLayerOnFirst: true)
		#expect(work.cycleFunctionBodies == [12: 897, 24: 1_689, 48: 3_273])
		#expect(work.filledCalls == [12: 1_496, 24: 2_792, 48: 5_384])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_solvesCycleLabelsInWorkThatAtMostDoublesWithTheLayers_whenEachLayerIsACycleOfItsOwn() async throws {
		// Each type is a cycle of its own, through its own `Instantiator`; the walk of the public mock's fill kept the
		// members of every cycle its route met. Each layer adds the same work, 54 and 86.
		let work = try await solvingWork(layerCounts: [12, 24, 48], closesLastLayerOnFirst: false)
		#expect(work.cycleFunctionBodies == [12: 673, 24: 1_321, 48: 2_617])
		#expect(work.filledCalls == [12: 1_087, 24: 2_119, 48: 4_183])
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The work of `walkingCycleFunctionBodies` and of `answeringFilledCalls` in a run of `App` over `app(layerCount:…)` for
	/// each of `layerCounts`, whether the run generates or refuses the graph.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func solvingWork(layerCounts: [Int], closesLastLayerOnFirst: Bool) async throws -> (cycleFunctionBodies: [Int: Int], filledCalls: [Int: Int]) {
		var cycleFunctionBodies = [Int: Int]()
		var filledCalls = [Int: Int]()
		for layerCount in layerCounts {
			let feed = try await executeSafeDIToolTest(
				swiftFileContent: Self.feed,
				filesToDelete: &filesToDelete,
				moduleMembershipArguments: ["--module-name", "Feed", "--package-name", "FeedPackage"],
			)
			let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
			let feedModuleInfo = try feed.writtenModuleInfoOutputPath
			// The fold's check against the walk it replaced walks every route through the layers, so it is left off.
			await FulfillmentFoldChecks.$comparesFoldWithWalk.withValue(false) {
				await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
					// Only the counted work is checked: the outcome, code or a refusal, is not.
					_ = try? await executeSafeDIToolTest(
						swiftFileContent: Self.app(layerCount: layerCount, closesLastLayerOnFirst: closesLastLayerOnFirst),
						dependentModuleInfoPaths: [feedModuleInfo],
						buildSwiftOutputDirectory: true,
						filesToDelete: &filesToDelete,
						skipCompileVerification: true,
						moduleMembershipArguments: ["--module-name", "App", "--package-name", "AppPackage"],
					)
				}
			}
			continuation.finish()
			cycleFunctionBodies[layerCount] = 0
			filledCalls[layerCount] = 0
			for await counted in stream {
				if counted.step == .walkingCycleFunctionBodies {
					cycleFunctionBodies[layerCount, default: 0] += counted.elementCount
				} else if counted.step == .answeringFilledCalls {
					filledCalls[layerCount, default: 0] += counted.elementCount
				}
			}
		}
		return (cycleFunctionBodies, filledCalls)
	}

	/// Module `Feed`: `Screen`, with a public mock, builds `Service`, a protocol `Feed` fulfills nothing of.
	private static let feed = [
		"""
		public protocol Service {}
		""",
		"""
		@Instantiable(generateMock: .public)
		public final class Screen: Instantiable {
		    init(service: Service) {
		        self.service = service
		    }

		    @Instantiated let service: Service
		}
		""",
	]

	/// Module `App`: `Root` builds `Feed`'s `Screen`, whose `Service` `DefaultService` fulfills: it receives `tag` only if
	/// available and builds `T0`, which builds `tag` and both types of the first of `layerCount` layers. `Ak` and `Bk` each
	/// build themselves through an `Instantiator` and both types of layer k + 1; the last layer builds `X`, which builds
	/// `Screen` again through an `Instantiator`, and, where `closesLastLayerOnFirst`, both first-layer types through
	/// `Instantiator`s.
	private static func app(layerCount: Int, closesLastLayerOnFirst: Bool) -> [String] {
		func type(_ attribute: String, _ name: String, conformances: String = "Instantiable", _ properties: [(macro: String, label: String, type: String)]) -> String {
			let parameters = properties.map { "\($0.label): \($0.type)" }.joined(separator: ", ")
			let assignments = properties.map { "        self.\($0.label) = \($0.label)\n" }.joined()
			let declarations = properties.map { "    \($0.macro) let \($0.label): \($0.type)\n" }.joined()
			return "import Feed\n\n\(attribute)\npublic final class \(name): \(conformances) {\n    public init(\(parameters)) {\n\(assignments)    }\n\n\(declarations)}\n"
		}
		let instantiated = "@Instantiated"
		var files = [
			type("@Instantiable(generateMock: true)", "Root", [(instantiated, "screen", "Screen")]),
			type("@Instantiable", "Tag", []),
			type("@Instantiable(fulfillingAdditionalTypes: [Service.self])", "DefaultService", conformances: "Service, Instantiable", [(instantiated, "t0", "T0"), ("@Received(onlyIfAvailable: true)", "tag", "Tag?")]),
			type("@Instantiable", "T0", [(instantiated, "tag", "Tag"), (instantiated, "na1", "A1"), (instantiated, "nb1", "B1")]),
			type("@Instantiable", "X", [(instantiated, "screenBuilder", "Instantiator<Screen>")]),
		]
		for layer in 1...layerCount {
			for name in ["a", "b"] {
				let typeName = "\(name.uppercased())\(layer)"
				var properties = [(macro: instantiated, label: "s\(name)\(layer)", type: "Instantiator<\(typeName)>")]
				if layer < layerCount {
					properties += [(instantiated, "na\(layer + 1)", "A\(layer + 1)"), (instantiated, "nb\(layer + 1)", "B\(layer + 1)")]
				} else {
					properties.append((instantiated, "x", "X"))
					if closesLastLayerOnFirst {
						properties += [(instantiated, "c\(name)1", "Instantiator<A1>"), (instantiated, "d\(name)1", "Instantiator<B1>")]
					}
				}
				files.append(type("@Instantiable", typeName, properties))
			}
		}
		return files
	}
}
