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

/// Which production roots the plan's detector of labels no one parameter can pass keeps per path
/// (`UnpassableCycleLabelObservation.detectorObserver`). Every test whose root's world finds such a label checks that the
/// detector fires for its root (`UnpassableCycleLabelChecks`); these check where it fires though the world finds nothing,
/// and where it does not fire.
struct SafeDIToolUnpassableCycleLabelDetectorTests: ~Copyable {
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
	mutating func generate_laysRootOutFromNodeRecords_whenCycleRedeclaresLabelItsTreeReceivesInTwoPassableForms() async throws {
		// `A` requires `x: X` and `B` beneath it receives `x: X?` only if available: one parameter `x: X` carries both, so
		// nothing is reported, though `S` declares `x` again on the cycle and `A`'s tree receives two forms of it, where the
		// detector fires. The root's labels come from its world's facts, so the detector no longer keeps it on a tree: it is
		// laid out from its node records, which write the tree's code.
		let (output, detections) = try await detections(of: """
		@Instantiable(isRoot: true) public final class Root: Instantiable {
		    @Instantiated let x: X
		    @Instantiated let aBuilder: Instantiator<A>
		    public init(x: X, aBuilder: Instantiator<A>) { self.x = x; self.aBuilder = aBuilder }
		}

		@Instantiable public final class X: Instantiable { public init() {} }

		@Instantiable public final class A: Instantiable {
		    @Received let x: X
		    @Instantiated let b: B
		    @Instantiated let sBuilder: Instantiator<S>
		    public init(x: X, b: B, sBuilder: Instantiator<S>) { self.x = x; self.b = b; self.sBuilder = sBuilder }
		}

		@Instantiable public final class B: Instantiable {
		    @Received(onlyIfAvailable: true) let x: X?
		    public init(x: X?) { self.x = x }
		}

		@Instantiable public final class S: Instantiable {
		    @Instantiated let x: X
		    @Instantiated let aBuilder: Instantiator<A>
		    public init(x: X, aBuilder: Instantiator<A>) { self.x = x; self.aBuilder = aBuilder }
		}
		""")

		#expect(detections == ["Root": Detection(detectorFires: true, worldReports: false)])
		#expect(output.dependencyTreeFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        let x = X()
		        func __safeDI_aBuilder(x: X) -> A {
		            let b = B(x: x)
		            let sBuilder = Instantiator<S>(__safeDI_sBuilder)
		            return A(x: x, b: b, sBuilder: sBuilder)
		        }
		        func __safeDI_sBuilder() -> S {
		            let x = X()
		            let aBuilder = Instantiator<A> {
		                __safeDI_aBuilder(x: x)
		            }
		            return S(x: x, aBuilder: aBuilder)
		        }
		        let aBuilder = Instantiator<A> {
		            __safeDI_aBuilder(x: x)
		        }
		        self.init(x: x, aBuilder: aBuilder)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_leavesRootToPlan_whenNoTypeOnCycleReceivesLabel() async throws {
		// Screens open each other through builders whose labels each screen declares again, and no screen receives
		// anything: no label is passed around the cycle, so the detector leaves the root to its plan, and the world finds
		// no label. The run keeps every tree, which keeps the root off its node records.
		let (_, detections) = try await detections(keepingTrees: true, of: """
		@Instantiable(isRoot: true) public final class Root: Instantiable {
		    @Instantiated let home: S0
		    public init(home: S0) { self.home = home }
		}

		@Instantiable public final class S0: Instantiable {
		    @Instantiated let s1Builder: Instantiator<S1>
		    public init(s1Builder: Instantiator<S1>) { self.s1Builder = s1Builder }
		}

		@Instantiable public final class S1: Instantiable {
		    @Instantiated let s2Builder: Instantiator<S2>
		    public init(s2Builder: Instantiator<S2>) { self.s2Builder = s2Builder }
		}

		@Instantiable public final class S2: Instantiable {
		    @Instantiated let s1Builder: Instantiator<S1>
		    public init(s1Builder: Instantiator<S1>) { self.s1Builder = s1Builder }
		}
		""")

		#expect(detections == ["Root": Detection(detectorFires: false, worldReports: false)])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_walksNoCycleFunctionBody_whenLayersOfScreensOpeningScreenAboveCloseOverTwinCycleNoTypeReceivesFrom() async throws {
		// Each screen below the first layer opens the first screen of the layer above it, so the paths through the layers
		// grow by a factor with each layer, and each last-layer screen builds `TwinFirst`, beneath which `model` is declared
		// lazily and by value: twins, which the linear check answers `true` for. No type receives anything, so no label can
		// be one no parameter passes, and no function's body is walked at any depth. Walked, the bodies' work grew with the
		// paths.
		var workByLayerCount = [Int]()
		for layerCount in [3, 4, 5] {
			let (stream, continuation) = AsyncStream.makeStream(of: GenerationWork.self)
			_ = try await GenerationWork.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
				try await executeSafeDIToolTest(
					swiftFileContent: [Self.screensOpeningScreenAboveOverTwinCycle(layerCount: layerCount)],
					buildSwiftOutputDirectory: true,
					filesToDelete: &filesToDelete,
				)
			}
			continuation.finish()
			var work = 0
			for await counted in stream where counted.step == .walkingCycleFunctionBodies {
				work += counted.elementCount
			}
			workByLayerCount.append(work)
		}
		#expect(workByLayerCount == [0, 0, 0])
	}

	// MARK: Private

	/// `layerCount` layers of two screens, each instantiating both screens of the next layer, each below the first holding
	/// an `Instantiator` of the first screen of the layer above, and each last-layer screen instantiating `TwinFirst`, which
	/// instantiates `model` as a `LazilyInstantiated<Model>`, where `Model` holds an `Instantiator<TwinSecond>` and
	/// `TwinSecond` instantiates `model` by value.
	private static func screensOpeningScreenAboveOverTwinCycle(layerCount: Int) -> String {
		var source = """
		@Instantiable public final class TwinFirst: Instantiable {
		    @Instantiated let model: LazilyInstantiated<Model>
		    public init(model: LazilyInstantiated<Model>) { self.model = model }
		}

		@Instantiable public final class TwinSecond: Instantiable {
		    @Instantiated let model: Model
		    public init(model: Model) { self.model = model }
		}

		@Instantiable public final class Model: Instantiable {
		    @Instantiated let secondBuilder: Instantiator<TwinSecond>
		    public init(secondBuilder: Instantiator<TwinSecond>) { self.secondBuilder = secondBuilder }
		}

		@Instantiable(isRoot: true) public final class Root: Instantiable {
		    @Instantiated let next0: Layer0Screen0
		    @Instantiated let next1: Layer0Screen1
		    public init(next0: Layer0Screen0, next1: Layer0Screen1) { self.next0 = next0; self.next1 = next1 }
		}

		"""
		for layer in 0..<layerCount {
			for position in 0..<2 {
				var properties = layer < layerCount - 1
					? [("next0", "Layer\(layer + 1)Screen0"), ("next1", "Layer\(layer + 1)Screen1")]
					: [("first", "TwinFirst")]
				if layer > 0 {
					properties.append(("parentFlowBuilder", "Instantiator<Layer\(layer - 1)Screen0>"))
				}
				let declarations = properties.map { "    @Instantiated let \($0.0): \($0.1)" }.joined(separator: "\n")
				let parameters = properties.map { "\($0.0): \($0.1)" }.joined(separator: ", ")
				let assignments = properties.map { "self.\($0.0) = \($0.0)" }.joined(separator: "; ")
				source += """
				@Instantiable public final class Layer\(layer)Screen\(position): Instantiable {
				\(declarations)
				    public init(\(parameters)) { \(assignments) }
				}


				"""
			}
		}
		return source
	}

	private var filesToDelete: [URL]

	private struct Detection: Equatable, Sendable {
		let detectorFires: Bool
		let worldReports: Bool
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func detections(keepingTrees: Bool = false, of swiftFileContent: String) async throws -> (TestOutput, [String: Detection]) {
		let (stream, continuation) = AsyncStream.makeStream(of: (String, Detection).self)
		let output = try await UnpassableCycleLabelObservation.$detectorObserver.withValue(TaskLocalFunction { root, detectorFires, worldReports in
			continuation.yield((root, Detection(detectorFires: detectorFires, worldReports: worldReports)))
		}) {
			try await executeSafeDIToolTest(
				swiftFileContent: [swiftFileContent],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
				keepsEveryTree: keepingTrees,
			)
		}
		continuation.finish()
		var detections = [String: Detection]()
		for await (root, detection) in stream {
			detections[root] = detection
		}
		return (output, detections)
	}
}
