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

/// The draw of a mock that builds another module's public mock inside what it hands a third type's. `App`'s `Hall` calls the
/// public mock of `Kit`'s `Front`, whose place `App`'s `Clerk` fills, and `Clerk` builds `Kit`'s `Shelf`, inline since `App`
/// can. `Shelf` instantiates `mark: Lamp?` only if available, which nothing builds, so the mock builds it with the builder
/// that `Counter`'s public mock gives `mock()`. Beneath `Shelf` stands `Peek`, which receives `mark` only if available: beside
/// it or beneath a `Panel`, which in some graphs reads it too. In half the graphs `Hall` also holds a `Shelf` of its own, whose
/// `mark` a test sets by an override, or, in a public mock of `Hall`, by the same builder.
///
/// The probe passes the builder, and the override where there is one, and reads the names of the lamps that each `Shelf`,
/// its `Panel` and its `Peek` hold: the builder's inside the fill and the override's outside it, as in SafeDI 2.4.6.
///
/// Every type's name starts with `V<seed>_`, so that the comparator compiles many seeds' graphs into one batch, which
/// `GraphFuzzerNilMockArgumentsOracle` judges. The draw takes a stream of its own (`randomSeedMask`), so no corpus graph
/// changes with it.
///
/// Cells not drawn, each with its reason:
/// - Declaration order: each type's order is drawn as written or reversed (`isReversed`), not every permutation.
/// - A loop: `Shelf`'s `mark` is bound where its function starts, so a later round reads it as the first does.
/// - `Clerk` built through another type: the function of `Shelf` is the same, however the fill reaches it.
/// - A `Lamp` that something builds: then the place is no hole, and the fill's own value reaches `Peek`.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerMockPlaceInFillDraw {
	/// "PlaceFil" in ASCII.
	static let randomSeedMask: UInt64 = 0x506C61636546696C

	typealias Edge = GraphFuzzerMockValuePastUnbuiltOneDraw.Edge

	/// What stands between `Shelf` and its `Peek`.
	enum Between: CaseIterable, Equatable {
		case nothing
		case panel
		case panelThatReadsMark
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let between: Between
		/// How `Shelf`, or its `Panel`, builds `Peek`.
		let peekEdge: Edge
		/// Whether `Hall`'s own mock is public.
		let isHallsMockPublic: Bool
		/// Whether `Hall` holds a `Shelf` of its own.
		let holdsShelf: Bool
		/// Whether every type declares its properties in reverse.
		let isReversed: Bool
		let integration: MultiModuleIntegration

		var typePrefix: String {
			"V\(seed)_"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		return Draw(
			seed: seed,
			between: random.element(of: Between.allCases),
			peekEdge: random.element(of: Edge.allCases),
			isHallsMockPublic: random.percentChance(25),
			holdsShelf: random.percentChance(50),
			isReversed: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		func type(_ name: String, arguments: String = "", conformances: String = "", initializerAccess: String = "public ", _ properties: [(attribute: String, label: String, type: String)]) -> String {
			let properties = draw.isReversed ? properties.reversed() : properties
			return """
			@Instantiable\(arguments)
			public final class \(prefix)\(name): Instantiable\(conformances), @unchecked Sendable {
			    \(initializerAccess)init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(properties.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
			    }

			\(properties.map { "    \($0.attribute) public let \($0.label): \($0.type)" }.joined(separator: "\n"))
			}

			"""
		}
		let instantiated = "@Instantiated"
		let place = (attribute: "@Instantiated(onlyIfAvailable: true)", label: "mark", type: "\(prefix)Lamp?")
		let read = (attribute: "@Received(onlyIfAvailable: true)", label: "mark", type: "\(prefix)Lamp?")
		let peek = (attribute: instantiated, label: "peek", type: draw.peekEdge.spelling(of: "\(prefix)Peek"))
		let panel = (attribute: instantiated, label: "panel", type: "\(prefix)Panel")
		let publicMock = "(generateMock: .public)"
		var kit = [
			"""
			public final class \(prefix)Lamp: Sendable {
			    public init(_ name: String) { self.name = name }
			    public let name: String
			}

			public protocol \(prefix)Service: Sendable {}

			""",
			// No other module can call these initializers, so its mocks call the types' public mocks.
			type("Front", arguments: publicMock, initializerAccess: "", [(instantiated, "service", "any \(prefix)Service")]),
			type("Counter", arguments: publicMock, initializerAccess: "", [place]),
			type("Shelf", arguments: publicMock, [place, draw.between == .nothing ? peek : panel]),
			type("Peek", [read]),
		]
		switch draw.between {
		case .nothing: break
		case .panel: kit.append(type("Panel", [peek]))
		case .panelThatReadsMark: kit.append(type("Panel", [read, peek]))
		}
		let app = [
			type("Clerk", arguments: "(fulfillingAdditionalTypes: [(any \(prefix)Service).self])", conformances: ", \(prefix)Service", [(instantiated, "shelf", "\(prefix)Shelf")]),
			type("Hall", arguments: "(generateMock: \(draw.isHallsMockPublic ? ".public" : "true"))", [
				(instantiated, "front", "\(prefix)Front"),
				(instantiated, "counter", "\(prefix)Counter"),
			] + (draw.holdsShelf ? [(instantiated, "shelf", "\(prefix)Shelf")] : [])),
		]
		return [
			ModuleFixture(name: "Kit", packageName: "kitpkg", swiftFileContentByFilePath: ["Kit.swift": "import SafeDI\n\n" + kit.joined(separator: "\n")]),
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": "import Kit\nimport SafeDI\n\n" + app.joined(separator: "\n")], dependencies: ["Kit"]),
		]
	}

	/// The only probe of `draw`'s graph.
	static func probePath(of draw: Draw) -> GraphFuzzerNilMockArgumentsDraw.ProbePath {
		let prefix = draw.typePrefix
		let paths: [String] = switch draw.between {
		case .nothing: ["", ".peek\(draw.peekEdge.step)"]
		case .panel: ["", ".panel.peek\(draw.peekEdge.step)"]
		case .panelThatReadsMark: ["", ".panel", ".panel.peek\(draw.peekEdge.step)"]
		}
		func names(beneath shelf: String) -> [String] {
			paths.map { "\(shelf)\($0).mark?.name ?? \"nil\"" }
		}
		// A public mock publishes the place of its own `Shelf` too, and takes the one builder for both.
		let takesOverride = draw.holdsShelf && !draw.isHallsMockPublic
		let overrides = takesOverride ? ", safeDIOverrides: .init(mark: \(prefix)Lamp(\"override\"))" : ""
		let statements = [
			"let hall = \(prefix)Hall.mock(v\(draw.seed)_LampOptionalBuilder: { \(prefix)Lamp(\"passed\") }\(overrides))",
			"let clerk = hall.front.service as! \(prefix)Clerk",
			"return [\((names(beneath: "clerk.shelf") + ["hall.counter.mark?.name ?? \"nil\""] + (draw.holdsShelf ? names(beneath: "hall.shelf") : [])).joined(separator: ", "))].joined(separator: \" \")",
		]
		return .init(
			name: "values",
			expression: "{ () -> String in \(statements.joined(separator: "; ")) }()",
			expected: (paths.map { _ in "passed" } + ["passed"] + (draw.holdsShelf ? paths.map { _ in takesOverride ? "override" : "passed" } : [])).joined(separator: " "),
		)
	}

	static func graph(of draw: Draw) -> GraphFuzzerNilMockArgumentsOracle.Graph {
		.init(name: "mock's place in a fill, seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: [probePath(of: draw)])
	}
}
