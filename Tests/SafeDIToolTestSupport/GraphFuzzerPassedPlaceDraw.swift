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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a middle library that fills one place of a lower library's type
/// and leaves the other place to the app above it, the shape of a fault where the middle library's code dropped the place
/// it passes up: the app's type never reached it, and a place only if available silently held `nil`.
///
/// `Feature`'s seam `Loader` has two places, `providing` and `detecting`. `Middle`'s seam `Mixer` builds `Feature`'s
/// `Courier`, which holds the `Loader`, itself or through an `Editor` (`loaderIsInEditor`). `Middle` declares `Monitor`,
/// which fills `providing`, and `App` declares `Detector`, which fills `detecting`. `Root`, in `App`, builds `Mixer`,
/// itself or through a second middle library's seam `Outer` (`outerIsBetween`), which passes the place on. An app stands
/// above every middle library, since only its code shows which places were passed. Every type's name starts with
/// `S<seed>_`, so that the comparator compiles many seeds' graphs into one batch.
///
/// What each probe reads: the type each of the two places holds, in the first `Courier` and, in a loop, in the one the loop
/// builds again.
///
/// The axes of the shape matrix the draw draws:
/// - Without a loop and with one: drawn (`courierIsInLoop`), `Courier` and its `Cache` build each other.
/// - The place passed up: drawn, required or only if available, by value or through an erased instantiator, declared before
///   or after the other place.
/// - The place filled in the middle: drawn, required or only if available.
/// - How the type with the places is held: drawn, by value, through an instantiator and lazily, in the loop's own type or a
///   type beneath it.
/// - A chain of two middle libraries: drawn.
/// - Integrations: both are drawn.
/// - A type under two parents: `Courier`, which `Mixer` and, in a loop, `Cache` build.
///
/// Cells not drawn, each with its reason:
/// - Both places filled in one module, or both passed up: a library then hands over all of a type's places or none, which
///   the seam corpus draws.
/// - What a type that fills a place receives: `GraphFuzzerInventedNameDraw` reads it, and the seam corpus.
/// - A mock: `mock()` takes a library type's places as its own parameters, and passes none up.
/// - A `Sendable` holder: it changes the attributes of a place's closure, not which places are passed.
/// - A public mock of a middle library that passes a place up: open. A public mock takes the place as a parameter of its own,
///   and which of them it passes up is the public mock corpus's subject, which has no library between.
/// - The type's own property versus the tree's: no type here receives a value that another declares, so there is no nearer
///   declaration to choose.
/// - Other spellings of the place’s type: `GraphFuzzerSpellingDraw` writes a property in each spelling it lists at every place, and says
///   where the others are drawn.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template's
/// (`GraphFuzzerTemplateOracle`).
///
/// Cost: the ordinary suite judges 60 seeds (`SafeDIToolGraphFuzzerPassedPlaceDrawTests`), with its other tests about
/// 60 s of processor time in a debug build.
enum GraphFuzzerPassedPlaceDraw {
	/// "PassedUp" in ASCII.
	static let randomSeedMask: UInt64 = 0x5061737365645570

	/// How a property holds `Loader`.
	enum Wrapper: CaseIterable, Equatable {
		case value
		case instantiator
		case lazy

		func spelling(of type: String) -> String {
			switch self {
			case .value:
				type
			case .instantiator:
				"Instantiator<\(type)>"
			case .lazy:
				"LazilyInstantiated<\(type)>"
			}
		}

		/// The step a probe takes from the property to its `Loader`.
		var step: String {
			switch self {
			case .value:
				""
			case .instantiator:
				".instantiate()"
			case .lazy:
				".instance"
			}
		}
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let courierIsInLoop: Bool
		let loaderIsInEditor: Bool
		let loaderWrapper: Wrapper
		let passedPlaceIsOnlyIfAvailable: Bool
		/// Whether the place passed up holds an `ErasedInstantiator` rather than a value.
		let passedPlaceIsErased: Bool
		let filledPlaceIsOnlyIfAvailable: Bool
		let passedPlaceIsDeclaredFirst: Bool
		let outerIsBetween: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"S\(seed)_"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		return Draw(
			seed: seed,
			courierIsInLoop: random.percentChance(60),
			loaderIsInEditor: random.percentChance(50),
			loaderWrapper: random.element(of: Wrapper.allCases),
			passedPlaceIsOnlyIfAvailable: random.percentChance(50),
			passedPlaceIsErased: random.percentChance(25),
			filledPlaceIsOnlyIfAvailable: random.percentChance(30),
			passedPlaceIsDeclaredFirst: random.percentChance(50),
			outerIsBetween: random.percentChance(30),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "passed place seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: probePaths(of: draw))
	}

	/// The modules of `draw`: `Feature`, `Middle` above it, `Upper` above both, and `App` above all, each in a package of its
	/// own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let seam = "@Instantiable(generateDependencyTree: true)"
		func instantiated(_ label: String, _ type: String) -> Member {
			Member(attribute: "@Instantiated", label: label, type: type)
		}
		func place(_ label: String, isOnlyIfAvailable: Bool, type: String) -> Member {
			isOnlyIfAvailable
				? Member(attribute: "@Instantiated(onlyIfAvailable: true)", label: label, type: type.hasPrefix("any ") ? "(\(type))?" : "\(type)?")
				: instantiated(label, type)
		}
		func erasedPlace(_ label: String, fill: String, of type: String) -> Member {
			Member(attribute: "@Instantiated(fulfilledByType: \"\(fill)\")", label: label, type: "ErasedInstantiator<(), \(type)>")
		}
		let passed = draw.passedPlaceIsErased
			? erasedPlace("detecting", fill: "\(prefix)Detector", of: "any \(prefix)Detecting")
			: place("detecting", isOnlyIfAvailable: draw.passedPlaceIsOnlyIfAvailable, type: "any \(prefix)Detecting")
		let filled = place("providing", isOnlyIfAvailable: draw.filledPlaceIsOnlyIfAvailable, type: "any \(prefix)Providing")
		let loader = instantiated("loader", draw.loaderWrapper.spelling(of: "\(prefix)Loader"))
		let editor = instantiated("editor", "\(prefix)Editor")
		var courierMembers = [draw.loaderIsInEditor ? editor : loader]
		if draw.courierIsInLoop {
			courierMembers.append(instantiated("cache", "\(prefix)Cache"))
		}
		var feature = [
			"import SafeDI\n",
			"public protocol \(prefix)Providing {}\n",
			"public protocol \(prefix)Detecting {}\n",
			declaration(of: "\(prefix)Loader", macro: seam, members: draw.passedPlaceIsDeclaredFirst ? [passed, filled] : [filled, passed]),
		]
		if draw.loaderIsInEditor {
			feature.append(declaration(of: "\(prefix)Editor", members: [loader]))
		}
		feature.append(declaration(of: "\(prefix)Courier", members: courierMembers))
		if draw.courierIsInLoop {
			feature.append(declaration(of: "\(prefix)Cache", members: [instantiated("courierBuilder", "Instantiator<\(prefix)Courier>")]))
		}
		let middle = [
			"import Feature\nimport SafeDI\n",
			declaration(of: "\(prefix)Mixer", macro: seam, members: [instantiated("courier", "\(prefix)Courier")]),
			declaration(of: "\(prefix)Monitor", macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Providing).self])", conformances: ", \(prefix)Providing"),
		]
		// A module holds a declaration in every graph, so that one compile takes the graphs with and without `Outer`.
		let upper = [
			"import Feature\nimport Middle\nimport SafeDI\n",
			draw.outerIsBetween ? declaration(of: "\(prefix)Outer", macro: seam, members: [instantiated("mixer", "\(prefix)Mixer")]) : "public enum \(prefix)Upper {}\n",
		]
		let app = [
			"import Feature\nimport Middle\nimport SafeDI\nimport Upper\n",
			declaration(of: "\(prefix)Root", macro: "@Instantiable(isRoot: true)", members: [draw.outerIsBetween ? instantiated("outer", "\(prefix)Outer") : instantiated("mixer", "\(prefix)Mixer")]),
			declaration(of: "\(prefix)Detector", macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Detecting).self])", conformances: ", \(prefix)Detecting"),
		]
		return [
			ModuleFixture(name: "Feature", packageName: "featurepackage", swiftFileContentByFilePath: ["Feature.swift": feature.joined(separator: "\n")]),
			ModuleFixture(name: "Middle", packageName: "middlepackage", swiftFileContentByFilePath: ["Middle.swift": middle.joined(separator: "\n")], dependencies: ["Feature"]),
			ModuleFixture(name: "Upper", packageName: "upperpackage", swiftFileContentByFilePath: ["Upper.swift": upper.joined(separator: "\n")], dependencies: ["Feature", "Middle"]),
			ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": app.joined(separator: "\n")], dependencies: ["Feature", "Middle", "Upper"]),
		]
	}

	/// The probes of `draw`'s graph: the type that each of the two places holds, in each round of the loop.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		let courier = "\(prefix)Root()\(draw.outerIsBetween ? ".outer" : "").mixer.courier"
		let rounds = [("first", courier)] + (draw.courierIsInLoop ? [("again", "\(courier).cache.courierBuilder.instantiate()")] : [])
		return rounds.flatMap { round, courier in
			let loader = "\(courier)\(draw.loaderIsInEditor ? ".editor" : "").loader\(draw.loaderWrapper.step)"
			func probe(_ label: String, step: String = "", isOptional: Bool, expected: String) -> GraphFuzzerTemplateDraw.ProbePath {
				let place = "\(loader).\(label)\(step)"
				return GraphFuzzerTemplateDraw.ProbePath(
					name: "\(round) \(label)",
					expression: isOptional ? "\(place).map { String(describing: type(of: $0)) } ?? \"nil\"" : "String(describing: type(of: \(place)))",
					expected: "\(prefix)\(expected)",
				)
			}
			return [
				probe("providing", isOptional: draw.filledPlaceIsOnlyIfAvailable, expected: "Monitor"),
				probe("detecting", step: draw.passedPlaceIsErased ? ".instantiate()" : "", isOptional: draw.passedPlaceIsOnlyIfAvailable && !draw.passedPlaceIsErased, expected: "Detector"),
			]
		}
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}

	private static func declaration(of type: String, macro: String = "@Instantiable", conformances: String = "", members: [Member] = []) -> String {
		"""
		\(macro)
		public final class \(type): Instantiable\(conformances) {
		    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

		\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

		"""
	}
}
