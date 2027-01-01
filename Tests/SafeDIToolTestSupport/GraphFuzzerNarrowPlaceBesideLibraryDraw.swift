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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a place that a library type leads to on a way of its own and
/// through another library type that fills a place, where the place can be narrower than the library type. Beneath the other
/// library type alone, such a place would silently be `nil`, as in SafeDI 2.4.6, so SafeDI refuses the graph. On a way beside
/// it, the library type’s initializer has to take the builder, so SafeDI refuses it too. Which way is met first must not matter.
///
/// `Garages`’ seam `Garage` builds a `Car` and may hold a `Rack`, which has the place `spark`. `Motors`’ seam `Motor` fills
/// `Car`’s `drive`, and `Garages`’ `Piston` fills `Motor`’s `engine` and leads to `Rack` on one way or two. `App`’s `Plug`
/// fills `spark`. Every type's name starts with `N<seed>_`, so that the comparator compiles many seeds' graphs into one batch.
///
/// What each probe reads: whether the `Rack` on each way holds a `Plug`. A seed SafeDI has to refuse has no probe
/// (`Draw.isRefused`); one it accepts all the same is what the draw looks for.
///
/// The axes of the shape matrix the draw draws:
/// - Declaration order: drawn, whether `Garage` declares `Rack` or `Car` first, and what `Piston` declares first.
/// - Two ways: drawn, the one of `Garage` itself and the one or two of `Piston`.
/// - How `Rack` is held on each way: drawn, by value, through an instantiator and lazily.
/// - Access: drawn, a place as visible as the library type and one that isn't.
/// - Integrations: both are drawn.
/// - Two parents: in part of the graphs. `Garage`, `Piston` and its `Shelf` each may build `Rack`.
///
/// Cells not drawn, each with its reason:
/// - A required place that isn't visible enough: SafeDI refuses it on every way.
/// - What the fill reads: `GraphFuzzerPlaceOverSeveralWaysDraw` draws it.
/// - A `Sendable` holder: `SafeDIToolSeamPlaceReachedOverSeveralWaysTests` holds the forms, which the access doesn't change.
/// - A loop, or a mock: neither changes which initializer takes a place's builder.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template's
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerNarrowPlaceBesideLibraryDraw {
	/// "Narrow" in ASCII.
	static let randomSeedMask: UInt64 = 0x4E6172726F77

	typealias Wrapper = GraphFuzzerValueHandedOnDraw.Wrapper

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// How `Garage` holds a `Rack` of its own, or `nil` where it leads to one through `Car` alone.
		let wrapperOfGarage: Wrapper?
		let declaresCarFirst: Bool
		/// How `Piston` holds a `Rack`, or `nil` where it leads to one through `Shelf` alone.
		let wrapperOfPiston: Wrapper?
		/// How `Shelf`, which `Piston` holds too, holds a `Rack`, or `nil` without a `Shelf`.
		let wrapperOfShelf: Wrapper?
		let declaresShelfFirst: Bool
		let placeIsPackage: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"N\(seed)_"
		}

		/// Whether SafeDI has to refuse the graph: `Garage`’s `public` initializer can't take the builder of its own `Rack`, and a
		/// `Rack` beneath `Motor` alone would silently be left without its `Plug`.
		var isRefused: Bool {
			placeIsPackage
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let holdsRackInGarage = random.percentChance(75)
		let wrapperOfGarage = random.element(of: Wrapper.allCases)
		let declaresCarFirst = random.percentChance(50)
		let waysOfPiston = random.element(of: [(rack: true, shelf: false), (rack: false, shelf: true), (rack: true, shelf: true)])
		let wrapperOfPiston = random.element(of: Wrapper.allCases)
		let wrapperOfShelf = random.element(of: Wrapper.allCases)
		return Draw(
			seed: seed,
			wrapperOfGarage: holdsRackInGarage ? wrapperOfGarage : nil,
			declaresCarFirst: declaresCarFirst,
			wrapperOfPiston: waysOfPiston.rack ? wrapperOfPiston : nil,
			wrapperOfShelf: waysOfPiston.shelf ? wrapperOfShelf : nil,
			declaresShelfFirst: random.percentChance(50),
			placeIsPackage: random.percentChance(60),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "narrow place beside library seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: probePaths(of: draw))
	}

	/// The modules of `draw`, each beneath the next, in one package, so that `App` fills a `package` place.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let placeAccess = draw.placeIsPackage ? "package" : "public"
		let seam = "@Instantiable(generateDependencyTree: true)"
		func rack(_ wrapper: Wrapper?) -> [Member] {
			wrapper.map { [Member(label: "rack", type: $0.spelling(of: "\(prefix)Rack"))] } ?? []
		}
		let car = Member(label: "car", type: "\(prefix)Car")
		let shelf = draw.wrapperOfShelf == nil ? [] : [Member(label: "shelf", type: "\(prefix)Shelf")]
		let cars = [
			"import SafeDI\n",
			"public protocol \(prefix)Drive {}\n",
			declaration(of: "\(prefix)Car", macro: seam, members: [Member(label: "drive", type: "any \(prefix)Drive")]),
		]
		let motors = [
			"import Cars\nimport SafeDI\n",
			"public protocol \(prefix)Engine {}\n",
			declaration(of: "\(prefix)Motor", macro: "@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any \(prefix)Drive).self])", conformances: ", \(prefix)Drive", members: [Member(label: "engine", type: "any \(prefix)Engine")]),
		]
		let garages = [
			"import Cars\nimport Motors\nimport SafeDI\n",
			"""
			\(placeAccess) protocol \(prefix)Spark {}

			@Instantiable
			public final class \(prefix)Rack: Instantiable {
			    \(placeAccess) init(spark: (any \(prefix)Spark)?) {
			        self.spark = spark
			    }

			    @Instantiated(onlyIfAvailable: true) \(placeAccess) let spark: (any \(prefix)Spark)?

			    public var isLit: Bool {
			        spark != nil
			    }
			}

			""",
		] + (draw.wrapperOfShelf == nil ? [] : [declaration(of: "\(prefix)Shelf", members: rack(draw.wrapperOfShelf))]) + [
			declaration(
				of: "\(prefix)Piston",
				macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Engine).self])",
				conformances: ", \(prefix)Engine",
				members: draw.declaresShelfFirst ? shelf + rack(draw.wrapperOfPiston) : rack(draw.wrapperOfPiston) + shelf,
			),
			declaration(of: "\(prefix)Garage", macro: seam, members: draw.declaresCarFirst ? [car] + rack(draw.wrapperOfGarage) : rack(draw.wrapperOfGarage) + [car]),
		]
		let app = [
			"import Cars\nimport Garages\nimport Motors\nimport SafeDI\n",
			declaration(of: "\(prefix)Plug", macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Spark).self])", conformances: ", \(prefix)Spark"),
			declaration(of: "\(prefix)Root", macro: "@Instantiable(isRoot: true)", members: [Member(label: "garage", type: "\(prefix)Garage")]),
		]
		let sources = [("Cars", cars), ("Motors", motors), ("Garages", garages), ("App", app)]
		return sources.enumerated().map { index, source in
			ModuleFixture(name: source.0, packageName: "shop", swiftFileContentByFilePath: ["\(source.0).swift": source.1.joined(separator: "\n")], dependencies: sources.prefix(index).map(\.0))
		}
	}

	/// The probes of `draw`'s graph: whether the rack on each way holds what the app fills the place with.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		guard !draw.isRefused else { return [] }
		let prefix = draw.typePrefix
		func probe(_ name: String, holder: String, _ wrapper: Wrapper?) -> [GraphFuzzerTemplateDraw.ProbePath] {
			guard let wrapper else { return [] }
			return [GraphFuzzerTemplateDraw.ProbePath(
				name: name,
				expression: "{ (garage: \(prefix)Garage) -> String in guard let motor = garage.car.drive as? \(prefix)Motor, let piston = motor.engine as? \(prefix)Piston else { return \"no piston\" }; _ = piston; return \(holder).rack\(wrapper.step).isLit ? \"filled\" : \"nil\" }(\(prefix)Root().garage)",
				expected: "filled",
			)]
		}
		return probe("garage", holder: "garage", draw.wrapperOfGarage)
			+ probe("piston", holder: "piston", draw.wrapperOfPiston)
			+ probe("shelf", holder: "piston.shelf", draw.wrapperOfShelf)
	}

	/// The first line of the error SafeDI refuses `draw`'s graph with, or `nil` where it has to accept the graph.
	static func rejection(of draw: Draw) -> String? {
		guard draw.isRefused else { return nil }
		let garage = "\(draw.typePrefix)Garage"
		let spark = "\(draw.typePrefix)Spark"
		let lines = modules(of: draw).flatMap { $0.swiftFileContentByFilePath["Garages.swift"]?.components(separatedBy: "\n") ?? [] }
		guard draw.wrapperOfGarage != nil else {
			let rack = "\(draw.typePrefix)Rack"
			let plug = "\(draw.typePrefix)Plug"
			let line = (lines.firstIndex { $0.contains(" let spark: ") } ?? 0) + 1
			return "Garages.swift:\(line):5: error: SafeDI cannot build `spark: (any \(spark))?` of `\(rack)` everywhere: on some way to `\(rack)` through a library type of another module, it would be `nil`, although `\(plug)` fulfills it. One way to fix this is to move `\(plug)` to module `Garages`, so that the code of that module builds it."
		}
		// The error stands at the attribute, on the line above the declaration.
		let line = lines.firstIndex { $0.hasPrefix("public final class \(garage):") } ?? 0
		return "Garages.swift:\(line):1: error: SafeDI cannot generate the dependency tree of `\(garage)`: its generated `public` initializer, which `\(garage)`’s `public` access requires, cannot take `\(spark.prefix(1).lowercased())\(spark.dropFirst())OptionalBuilder: @escaping () -> (any \(spark))?`, the builder for `\(draw.typePrefix)Rack`’s `spark: (any \(spark))?`, which no @Instantiable declaration that module `Garages` can see fulfills. `\(spark)` is declared `package`. Declare `\(spark)` `public`; declare `\(garage)` `package`; declare an @Instantiable type that fulfills `\(spark)` in module `Garages` or a module it lists among its SafeDI dependencies, so `\(garage)`’s tree builds it; or declare the dependency tree on a `package` type that instantiates `\(garage)`."
	}

	private struct Member {
		let label: String
		let type: String
	}

	private static func declaration(of type: String, macro: String = "@Instantiable", conformances: String = "", members: [Member] = []) -> String {
		"""
		\(macro)
		public final class \(type): Instantiable\(conformances) {
		    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

		\(members.map { "    @Instantiated public let \($0.label): \($0.type)\n" }.joined())}

		"""
	}
}
