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

/// The draw of a public mock that receives a value which a type of its loop builds again. `Stage` (`generateMock: .public`)
/// receives `Crew?` and makes a `Crew` through a builder, which makes a `Tour` through another. `Tour` instantiates the
/// optional `Crew` only if available and builds the next `Stage`, by value or through a builder. `Spotlight`, which one of
/// the three builds, needs a `Bulb` that nothing builds, so the mock takes builders of it and each `Spotlight` is a place.
///
/// The probe passes a `Crew` to `mock()` and walks three rounds. The first `Stage` holds the passed one, and each later
/// `Stage` the one that the `Tour` above it built. A mock that takes `Tour`'s value for one that may be missing hands the
/// place beneath it a `nil` that doesn't compile. SafeDI 2.4.6 reads the same in every cell.
///
/// Every type's name starts with `A<seed>_`, so that the comparator compiles many seeds' graphs into one batch, which
/// `GraphFuzzerNilMockArgumentsOracle` judges. The draw takes a stream of its own (`randomSeedMask`), so no corpus graph
/// changes with it.
///
/// The axes of the shape matrix the draw draws, beside those that `Draw` lists:
/// - Two parents: always, `Crew` built by `Stage` and by `Tour` (seeds 0, 1 and 2).
/// - Integrations: both are drawn, the module-info one by seed 0 and the SwiftPM plugin's by seed 1.
///
/// Cells not drawn, each with its reason:
/// - Declaration order: each type's order is drawn as written or reversed (`isReversed`), not every permutation.
/// - An internal mock: it has no places.
/// - A test that passes no `Crew`: `SafeDIToolPublicMockPublishedPlaceReleasedValueTests` holds it.
/// - Which of the place's two builders makes a `Bulb`: `GraphFuzzerPublicMockBuildersInLoopDraw` draws it, so both make
///   equal ones here.
/// - A module boundary: no caller of a public mock sees what a loop beneath it hands on.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerReceivedValueBuiltAgainInMockDraw {
	/// "CrewAgai" in ASCII.
	static let randomSeedMask: UInt64 = 0x4372657741676169

	/// How `Stage` receives its `crew`.
	enum Receive: CaseIterable, Equatable {
		case required
		case onlyIfAvailable
		/// From a property that `Tour` names `hands`.
		case renamed
	}

	/// How `Tour` holds the next `Stage`.
	enum StageEdge: CaseIterable, Equatable {
		case value
		case builder
		case sendableBuilder
	}

	/// The type that builds the `Spotlight`.
	enum PlaceOwner: CaseIterable, Equatable {
		case stage
		case crew
		case tour
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let receive: Receive
		let crewBuilderIsSendable: Bool
		let tourBuilderIsSendable: Bool
		let stageEdge: StageEdge
		let placeOwner: PlaceOwner
		/// Whether every type declares its properties in reverse.
		let isReversed: Bool

		var typePrefix: String {
			"A\(seed)_"
		}

		var hasSendableBuilder: Bool {
			crewBuilderIsSendable || tourBuilderIsSendable || stageEdge == .sendableBuilder
		}

		/// Whether the mock takes a plain builder of `Bulb`, as 2.4.6's does. A mock that takes its `Crew` only for the types that
		/// ask for it if available builds none itself, so beneath `Stage` its loop is always entered through a builder.
		var takesPlainBuilder: Bool {
			!hasSendableBuilder || receive != .onlyIfAvailable || placeOwner == .stage
		}

		/// The name of `Tour`'s own `Crew`, which the mock's parameter has too.
		var crewLabel: String {
			switch receive {
			case .required, .onlyIfAvailable: "crew"
			case .renamed: "hands"
			}
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		return Draw(
			seed: seed,
			receive: random.element(of: Receive.allCases),
			crewBuilderIsSendable: random.percentChance(60),
			tourBuilderIsSendable: random.percentChance(60),
			stageEdge: random.element(of: StageEdge.allCases),
			placeOwner: random.percentChance(40) ? .stage : random.element(of: PlaceOwner.allCases),
			isReversed: random.percentChance(50),
		)
	}

	/// The only module of `draw`.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		typealias DeclaredProperty = (attribute: String, label: String, type: String)
		let prefix = draw.typePrefix
		func type(_ name: String, attribute: String = "@Instantiable", placeOwner: PlaceOwner? = nil, _ ownProperties: [DeclaredProperty]) -> String {
			let spotlight: [DeclaredProperty] = placeOwner == draw.placeOwner ? [("@Instantiated", "spotlight", "\(prefix)Spotlight")] : []
			let written = ownProperties + spotlight
			let properties = draw.isReversed ? written.reversed() : written
			return """
			\(attribute)
			public final class \(prefix)\(name): Instantiable, @unchecked Sendable {
			    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(properties.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
			    }

			\(properties.map { "    \($0.attribute) public let \($0.label): \($0.type)" }.joined(separator: "\n"))
			}

			"""
		}
		func builder(isSendable: Bool, of name: String) -> String {
			"\(isSendable ? "Sendable" : "")Instantiator<\(prefix)\(name)>"
		}
		let receive = switch draw.receive {
		case .required: "@Received"
		case .onlyIfAvailable: "@Received(onlyIfAvailable: true)"
		case .renamed: "@Received(fulfilledByDependencyNamed: \"hands\", ofType: \(prefix)Crew?.self)"
		}
		let nextStage: DeclaredProperty = switch draw.stageEdge {
		case .value: ("@Instantiated", "stage", "\(prefix)Stage")
		case .builder: ("@Instantiated", "stageBuilder", builder(isSendable: false, of: "Stage"))
		case .sendableBuilder: ("@Instantiated", "stageBuilder", builder(isSendable: true, of: "Stage"))
		}
		let types = [
			"""
			public final class \(prefix)Bulb: Sendable {
			    public init() {}
			}

			""",
			type("Stage", attribute: "@Instantiable(generateMock: .public)", placeOwner: .stage, [
				(receive, "crew", "\(prefix)Crew?"),
				("@Instantiated", "crewBuilder", builder(isSendable: draw.crewBuilderIsSendable, of: "Crew")),
			]),
			type("Crew", placeOwner: .crew, [("@Instantiated", "tourBuilder", builder(isSendable: draw.tourBuilderIsSendable, of: "Tour"))]),
			type("Tour", placeOwner: .tour, [("@Instantiated(onlyIfAvailable: true)", draw.crewLabel, "\(prefix)Crew?"), nextStage]),
			type("Spotlight", [("@Instantiated", "bulb", "\(prefix)Bulb")]),
		]
		return [
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": "import SafeDI\n\n" + types.joined(separator: "\n")]),
		]
	}

	/// The probe of `draw`'s graph.
	static func probePaths(of draw: Draw) -> [GraphFuzzerNilMockArgumentsDraw.ProbePath] {
		let prefix = draw.typePrefix
		// The mock names the builders after the type that they make.
		let bulbBuilders = (draw.takesPlainBuilder ? ["a\(draw.seed)_BulbBuilder"] : []) + (draw.hasSendableBuilder ? ["a\(draw.seed)_BulbSendableBuilder"] : [])
		let arguments = bulbBuilders.map { "\($0): { \(prefix)Bulb() }" } + ["\(draw.crewLabel): passed"]
		var statements = [
			"let passed = \(prefix)Stage.mock(\(bulbBuilders.map { "\($0): { \(prefix)Bulb() }" }.joined(separator: ", "))).crewBuilder.instantiate()",
			"let stage0 = \(prefix)Stage.mock(\(arguments.joined(separator: ", ")))",
			"let word0: String = stage0.crew === passed ? \"passed\" : \"other\"",
		]
		for round in 1..<3 {
			let next = draw.stageEdge == .value ? "stage" : "stageBuilder.instantiate()"
			statements += [
				"let tour\(round) = stage\(round - 1).crewBuilder.instantiate().tourBuilder.instantiate()",
				"let built\(round) = tour\(round).\(draw.crewLabel)",
				"let stage\(round) = tour\(round).\(next)",
				"let word\(round): String = built\(round) == nil ? \"none\" : built\(round) === passed ? \"passed\" : stage\(round).crew === built\(round) ? \"built\" : \"other\"",
			]
		}
		return [
			.init(
				name: "crews",
				expression: "{ () -> String in \(statements.joined(separator: "; ")); return [word0, word1, word2].joined(separator: \" \") }()",
				expected: "passed built built",
			),
		]
	}

	static func graph(of draw: Draw) -> GraphFuzzerNilMockArgumentsOracle.Graph {
		.init(name: "received value a mock's loop builds again, seed \(draw.seed)", modules: modules(of: draw), integration: draw.seed.nonzeroBitCount.isMultiple(of: 2) ? .moduleInfo : .swiftPackagePlugin, probePaths: probePaths(of: draw))
	}
}
