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

/// The draw of a public mock in a dependency loop that leaves a place open, where the types beneath it ask for one label in two
/// forms. `Kiosk` (module `Feature`, `generateMock: .public`) leaves `engine` open and builds itself again, by itself or
/// through `Stall`. Beneath it `Gauge` reads `leaf` as a `Label` only if available, as `Motor`, which fills the place in module
/// `App`, does, and `Shelf` requires the label as a `Leaf`. `App`’s `Home` builds `Kiosk` and has the mock that a test calls.
///
/// The probes walk three rounds of the loop and read, for the place and for `Gauge` in turn, whether it holds the `Label`
/// that the test sets (`1`) or none (`0`). SafeDI 2.4.6 reads the same in every graph drawn but those whose `Kiosk` reads
/// the `Label` itself above a `Shelf` and no `Gauge`, where its own code doesn’t compile or the place gets nothing. A
/// `Kiosk` that receives the `Leaf` itself hides the label from `Gauge`, and never from what fills its place. While its
/// loop’s function counted what `Kiosk` hands the place as a read of `Kiosk`’s own, the place held nothing from the second
/// round on.
///
/// A `Motor` may require the `Leaf` itself, and then the place holds the `Oak` (`2`) that `Home`’s mock builds. While the mock
/// counted the `Label` that the place holds as what `Motor` requires, it built the `Oak` after the call that needs it. What
/// `Motor` requires hides nothing from `Gauge`, which holds the `Label` a test sets there too. While the mock counted it
/// among what `Kiosk` needs, `Gauge` held nothing. 2.4.6 offers no such entry where the loop is `Sendable`.
///
/// Every type’s name starts with `K<seed>_`, so that the comparator compiles many seeds’ graphs into one batch, which
/// `GraphFuzzerNilMockArgumentsOracle` judges. The draw takes a stream of its own (`randomSeedMask`), so no corpus graph
/// changes with it.
///
/// The axes of the shape matrix the draw draws, beside those that `Draw` lists:
/// - Two parents: always, `Kiosk` beneath `Home` and beneath `Stall` (seeds 4, 10 and 12) or itself (seeds 0, 1 and 2). In part of
///   the graphs `Shelf` too, beneath `Frame` and `Kiosk` (seeds 0, 8 and 12).
/// - Integrations: both are drawn, the module-info one by seed 0 and the SwiftPM plugin’s by seed 1.
///
/// Cells not drawn, each with its reason:
/// - A `Stall` that receives the label: where it does behind a `Sendable` builder SafeDI refuses the graph, as 2.4.6 does, and
///   where it requires the `Leaf` behind a plain one, 2.4.6’s code doesn’t compile.
/// - What `Kiosk` reads itself in a later round: `SafeDIToolMockCallsPublicMockReleasedValueTests` holds it.
/// - Declaration order: each type’s order is drawn as written or reversed (`isReversed`), not every permutation.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerPublicMockPlaceInLoopDraw {
	/// "LoopHole" in ASCII.
	static let randomSeedMask: UInt64 = 0x4C6F6F70486F6C65

	/// How `Kiosk` receives `leaf` itself.
	enum OwnRead: CaseIterable, Equatable {
		case none
		/// As the `Label` that the place reads, only if available.
		case label
		/// As the `Leaf` that `Shelf` requires.
		case leaf
	}

	/// Which type beneath `Kiosk` requires the `Leaf`.
	enum Shelf: CaseIterable, Equatable {
		case absent
		/// `Kiosk` builds `Shelf` itself.
		case beside
		/// `Kiosk` builds `Frame`, which builds `Shelf`.
		case beneathFrame
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let ownRead: OwnRead
		let shelf: Shelf
		let hasGauge: Bool
		let loopLeadsThroughStall: Bool
		let loopIsSendable: Bool
		/// Whether the place is open only if available.
		let placeIsOptional: Bool
		/// Whether every type declares its properties in reverse.
		let isReversed: Bool
		/// Whether `Motor` requires the `Leaf` in place of reading the `Label`.
		let motorRequiresLeaf: Bool

		/// Whether `Gauge` reads the `Label` that a test sets while `Motor`, which fills the place beside it, requires the `Leaf`.
		var handsLabelBesideMotorThatRequiresLeaf: Bool {
			motorRequiresLeaf && hasGauge && ownRead != .leaf
		}

		var typePrefix: String {
			"K\(seed)_"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		return Draw(
			seed: seed,
			ownRead: random.element(of: OwnRead.allCases),
			shelf: random.element(of: Shelf.allCases),
			hasGauge: random.percentChance(75),
			loopLeadsThroughStall: random.percentChance(50),
			loopIsSendable: random.percentChance(50),
			placeIsOptional: random.percentChance(30),
			isReversed: random.percentChance(50),
			motorRequiresLeaf: random.percentChance(35),
		)
	}

	/// The modules of `draw`: `Feature`, and `App` above it, in one package.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		func type(_ name: String, attribute: String = "@Instantiable", conformances: String = "", initializerAccess: String = "public ", _ properties: [(attribute: String, label: String, type: String)]) -> String {
			let properties = draw.isReversed ? properties.reversed() : properties
			return """
			\(attribute)
			public final class \(prefix)\(name): Instantiable\(conformances), @unchecked Sendable {
			    \(initializerAccess)init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(properties.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
			    }

			\(properties.map { "    \($0.attribute) public let \($0.label): \($0.type)" }.joined(separator: "\n"))
			}

			"""
		}
		let readsLabel = (attribute: "@Received(onlyIfAvailable: true)", label: "leaf", type: "(any \(prefix)Label)?")
		let requiresLeaf = (attribute: "@Received", label: "leaf", type: "any \(prefix)Leaf")
		let builder = draw.loopIsSendable ? "SendableInstantiator" : "Instantiator"
		var kiosk = [draw.placeIsOptional
			? (attribute: "@Instantiated(onlyIfAvailable: true)", label: "engine", type: "(any \(prefix)Engine)?")
			: (attribute: "@Instantiated", label: "engine", type: "any \(prefix)Engine")]
		switch draw.ownRead {
		case .none:
			break
		case .label:
			kiosk.append(readsLabel)
		case .leaf:
			kiosk.append(requiresLeaf)
		}
		switch draw.shelf {
		case .absent:
			break
		case .beside:
			kiosk.append(("@Instantiated", "shelf", "\(prefix)Shelf"))
		case .beneathFrame:
			kiosk.append(("@Instantiated", "frame", "\(prefix)Frame"))
		}
		if draw.hasGauge {
			kiosk.append(("@Instantiated", "gauge", "\(prefix)Gauge"))
		}
		kiosk.append(draw.loopLeadsThroughStall
			? ("@Instantiated", "stallBuilder", "\(builder)<\(prefix)Stall>")
			: ("@Instantiated", "kioskBuilder", "\(builder)<\(prefix)Kiosk>"))
		let feature = [
			"import SafeDI\n",
			"public protocol \(prefix)Engine: Sendable {}\n",
			"public protocol \(prefix)Label: Sendable {}\n",
			"public protocol \(prefix)Leaf: Sendable {}\n",
			type("Shelf", [requiresLeaf]),
			type("Frame", [("@Instantiated", "shelf", "\(prefix)Shelf")]),
			type("Gauge", [readsLabel]),
			type("Stall", [("@Instantiated", "kioskBuilder", "\(builder)<\(prefix)Kiosk>")]),
			type("Kiosk", attribute: "@Instantiable(generateMock: .public)", initializerAccess: "", kiosk),
		]
		let app = [
			"import Feature\nimport SafeDI\n",
			type("Motor", attribute: "@Instantiable(fulfillingAdditionalTypes: [\(prefix)Engine.self])", conformances: ", \(prefix)Engine", [draw.motorRequiresLeaf ? requiresLeaf : readsLabel]),
			type("Oak", attribute: "@Instantiable(fulfillingAdditionalTypes: [\(prefix)Leaf.self])", conformances: ", \(prefix)Leaf", []),
			type("Home", attribute: "@Instantiable(generateMock: true)", [("@Instantiated", "kiosk", "\(prefix)Kiosk")]),
			"struct \(prefix)SetLabel: \(prefix)Label {}\n",
		]
		return [
			ModuleFixture(name: "Feature", packageName: "apppackage", swiftFileContentByFilePath: ["Feature.swift": feature.joined(separator: "\n")]),
			ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": app.joined(separator: "\n")], dependencies: ["Feature"]),
		]
	}

	/// The probes of `draw`’s graph: one sets the label, one sets nothing.
	static func probePaths(of draw: Draw) -> [GraphFuzzerNilMockArgumentsDraw.ProbePath] {
		let prefix = draw.typePrefix
		let motorLeaf = "(kiosk.engine as! \(prefix)Motor).leaf"
		let engine = draw.motorRequiresLeaf ? "(\(motorLeaf) is \(prefix)Oak ? \"2\" : \"other\")" : "read(\(motorLeaf))"
		let gauge = draw.hasGauge ? " + read(kiosk.gauge.leaf)" : ""
		let next = draw.loopLeadsThroughStall ? "kiosk.stallBuilder.instantiate().kioskBuilder" : "kiosk.kioskBuilder"
		func probe(_ name: String, arguments: String, expectedRound: String) -> GraphFuzzerNilMockArgumentsDraw.ProbePath {
			let statements = [
				"func read(_ leaf: (any \(prefix)Label)?) -> String { leaf is \(prefix)SetLabel ? \"1\" : leaf == nil ? \"0\" : \"other\" }",
				"var kiosk = \(prefix)Home.mock(\(arguments)).kiosk",
				"var rounds = [String]()",
				"for _ in 0..<3 { rounds.append(\(engine)\(gauge)); kiosk = \(next).instantiate() }",
				"return rounds.joined(separator: \" \")",
			]
			return .init(
				name: name,
				expression: "{ () -> String in \(statements.joined(separator: "; ")) }()",
				expected: Array(repeating: expectedRound, count: 3).joined(separator: " "),
			)
		}
		let expectedGauge = !draw.hasGauge ? "" : draw.ownRead == .leaf ? "0" : "1"
		let nothing = probe("nothing", arguments: "", expectedRound: (draw.motorRequiresLeaf ? "2" : "0") + (draw.hasGauge ? "0" : ""))
		// No type reads the `Label` where `Kiosk` receives the `Leaf`, or without a `Gauge`, if `Motor` requires the `Leaf`.
		guard !draw.motorRequiresLeaf || draw.handsLabelBesideMotorThatRequiresLeaf else { return [nothing] }
		// The plain name goes to the `Leaf` where `Kiosk` or `Motor` requires it, or where only a `Shelf` reads the label beneath
		// `Kiosk`.
		let override = draw.ownRead == .leaf || draw.motorRequiresLeaf || (draw.shelf != .absent && !draw.hasGauge) ? "leaf_\(prefix)Label" : "leaf"
		return [
			probe("set", arguments: "safeDIOverrides: .init(\(override): \(prefix)SetLabel())", expectedRound: (draw.motorRequiresLeaf ? "2" : "1") + expectedGauge),
			nothing,
		]
	}

	static func graph(of draw: Draw) -> GraphFuzzerNilMockArgumentsOracle.Graph {
		.init(name: "place of a public mock in a loop, seed \(draw.seed)", modules: modules(of: draw), integration: draw.seed.nonzeroBitCount.isMultiple(of: 2) ? .moduleInfo : .swiftPackagePlugin, probePaths: probePaths(of: draw))
	}
}
