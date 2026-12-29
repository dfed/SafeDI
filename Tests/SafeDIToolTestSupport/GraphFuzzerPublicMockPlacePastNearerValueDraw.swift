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

/// The draw of a public mock’s place that another public mock passes up past a type that declares the label the place’s fill
/// reads. `House` (module `Core`) leaves `view` open, and `View` (module `Towns`) fills it and builds `Hall`, whose public
/// mock takes `lamp` as an argument and leaves `wall` open. `Town`’s mock passes `wall` up to `Root`’s mock in `App`, where
/// `Picture` fills it and reads `lamp`. `House` or `View` builds the `lamp` that stands above `Hall`, and `Root` builds
/// another.
///
/// The probe reads whether `Picture` holds the `lamp` that `Hall` holds. SafeDI either hands it that one, or stops with an
/// error that names the type which declares it. While a called mock’s own word about the label replaced what the level above
/// declares, `Picture` got `Root`’s `lamp` in the graphs where `Town` and what it builds have no public initializer.
///
/// Every type’s name starts with `N<seed>_`, so that the comparator compiles many seeds’ graphs into one batch, which
/// `GraphFuzzerNilMockArgumentsOracle` judges. The draw takes a stream of its own (`randomSeedMask`), so no corpus graph
/// changes with it.
///
/// Cells not drawn, each with its reason:
/// - `Hall` or `House` alone as a library type: both are drawn as library types together, since neither changes what the
///   mocks hand on.
/// - Declaration order: each type’s order is drawn as written or reversed (`isReversed`). No type declares three properties.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerPublicMockPlacePastNearerValueDraw {
	/// "PastLamp" in ASCII.
	static let randomSeedMask: UInt64 = 0x506173744C616D70

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// Whether each type’s initializer is internal, so that another module’s mock calls the type’s public mock.
		let hallIsCalled: Bool
		let houseIsCalled: Bool
		let viewIsCalled: Bool
		let townIsCalled: Bool
		/// Whether `View` builds the `lamp` above `Hall`; else `House` does.
		let viewBuildsLamp: Bool
		let hallAndHouseAreLibraryTypes: Bool
		let isReversed: Bool

		/// What starts the name of each of the graph’s types.
		var typePrefix: String {
			"N\(seed)_"
		}

		/// Whether `Root`’s mock calls a mock that holds the `lamp` and hands on only the place, so that no `Picture` made for
		/// the place can get it.
		var isRefused: Bool {
			townIsCalled || viewBuildsLamp && viewIsCalled
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		return Draw(
			seed: seed,
			hallIsCalled: random.percentChance(75),
			houseIsCalled: random.percentChance(75),
			viewIsCalled: random.percentChance(60),
			townIsCalled: random.percentChance(50),
			viewBuildsLamp: random.percentChance(50),
			hallAndHouseAreLibraryTypes: random.percentChance(50),
			isReversed: random.percentChance(50),
		)
	}

	/// The modules of `draw`: `Core`, `Towns` above it and `App` above both, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		func type(_ name: String, macroArguments: [String] = ["generateMock: .public"], conformance: String? = nil, isCalled: Bool = false, _ properties: [(attribute: String, label: String, type: String)] = []) -> String {
			let properties = draw.isReversed ? properties.reversed() : properties
			return """
			@Instantiable(\(macroArguments.joined(separator: ", ")))
			public final class \(prefix)\(name): Instantiable\(conformance.map { ", \(prefix)\($0)" } ?? ""), @unchecked Sendable {
			    \(isCalled ? "" : "public ")init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(properties.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(properties.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		let buildsLamp = (attribute: "@Instantiated", label: "lamp", type: "\(prefix)Lamp")
		let receivesLamp = (attribute: "@Received", label: "lamp", type: "\(prefix)Lamp")
		let libraryArguments = (draw.hallAndHouseAreLibraryTypes ? ["generateDependencyTree: true"] : []) + ["generateMock: .public"]
		let core = [
			"import SafeDI\n",
			"public protocol \(prefix)Viewing: AnyObject, Sendable {}\n",
			"public protocol \(prefix)Hanging: AnyObject, Sendable {}\n",
			type("Lamp", macroArguments: []),
			type("Hall", macroArguments: libraryArguments, isCalled: draw.hallIsCalled, [
				receivesLamp,
				("@Instantiated(fulfilledByType: \"\(prefix)Picture\")", "wall", "SendableLazilyInstantiated<any \(prefix)Hanging>"),
			]),
			type("House", macroArguments: libraryArguments, isCalled: draw.houseIsCalled, (draw.viewBuildsLamp ? [] : [buildsLamp]) + [
				("@Instantiated(fulfilledByType: \"\(prefix)View\")", "view", "any \(prefix)Viewing"),
			]),
		]
		let towns = [
			"import Core\nimport SafeDI\n",
			type("View", macroArguments: ["fulfillingAdditionalTypes: [\(prefix)Viewing.self]", "generateMock: .public"], conformance: "Viewing", isCalled: draw.viewIsCalled, (draw.viewBuildsLamp ? [buildsLamp] : []) + [("@Instantiated", "hall", "\(prefix)Hall")]),
			type("Town", isCalled: draw.townIsCalled, [("@Instantiated", "house", "\(prefix)House")]),
		]
		let app = [
			"import Core\nimport SafeDI\nimport Towns\n",
			type("Picture", macroArguments: ["fulfillingAdditionalTypes: [\(prefix)Hanging.self]"], conformance: "Hanging", [receivesLamp]),
			type("Root", [buildsLamp, ("@Instantiated", "town", "\(prefix)Town")]),
		]
		return [
			ModuleFixture(name: "Core", packageName: "corepackage", swiftFileContentByFilePath: ["Core.swift": core.joined(separator: "\n")]),
			ModuleFixture(name: "Towns", packageName: "townspackage", swiftFileContentByFilePath: ["Towns.swift": towns.joined(separator: "\n")], dependencies: ["Core"]),
			ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": app.joined(separator: "\n")], dependencies: ["Core", "Towns"]),
		]
	}

	/// The probe of `draw`’s graph: which `lamp` `Hall`’s `Picture` holds in `Root`’s mock.
	static func probePaths(of draw: Draw) -> [GraphFuzzerNilMockArgumentsDraw.ProbePath] {
		let prefix = draw.typePrefix
		let statements = [
			"let root = \(prefix)Root.mock()",
			"let hall = (root.town.house.view as! \(prefix)View).hall",
			"let lamp = (hall.wall.instance as! \(prefix)Picture).lamp",
			"return lamp === hall.lamp ? \"the hall’s\" : lamp === root.lamp ? \"the root’s\" : \"another\"",
		]
		return [.init(name: "the picture’s lamp", expression: "{ () -> String in \(statements.joined(separator: "; ")) }()", expected: "the hall’s")]
	}

	static func graph(of draw: Draw) -> GraphFuzzerNilMockArgumentsOracle.Graph {
		.init(name: "place of a public mock past a nearer value, seed \(draw.seed)", modules: modules(of: draw), probePaths: probePaths(of: draw))
	}
}
