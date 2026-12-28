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
import Testing

/// The "place on several ways" draw: a library whose public mock `Hub` builds a loop of two to five types with one place
/// that nothing in the library fills, and an app that fills it with a type that builds types of the loop again. The mock
/// leads to the place on several ways, and SafeDI must refuse the fill where one of them holds a type the fill builds
/// again, also where the shortest way doesn't, where the mock builds that type only because another receives it, and where
/// a public mock of a module in between calls `Hub`’s.
///
/// The axes of the shape matrix the draw draws:
/// - Declaration order: drawn, since each type’s properties are drawn one after another from the types not chosen yet.
/// - Two parents: drawn, `Hub` beneath `Aisle`, `Keeper` and `Screen` (seeds 3, 5 and 6), `Aisle` beneath `Hub` and `Keeper` (seeds
///   2, 15 and 19).
/// - Wrappers: drawn, an `Instantiator`, a `SendableInstantiator` or a value for each property.
/// - Whether a type of the library receives a property that its mock then builds: drawn.
/// - Whether the place holds a value or a builder: drawn, and a value only if available (seeds 4, 10 and 12) or required.
/// - A module between the library and the app: drawn.
/// - Integrations: every graph is judged under both.
///
/// Cells not drawn, each with its reason:
/// - A type spelling other than `any Keeping` for the place: SafeDI finds the ways by the types, however they are spelled.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge compares what the
/// tool refuses with what release 2.4.6 refuses (`GraphFuzzerPlaceOnSeveralWaysOracle`).
enum GraphFuzzerPlaceOnSeveralWaysDraw {
	static let randomSeedMask: UInt64 = 0x706C616365576179

	/// How a property holds what it builds.
	enum Form: CaseIterable, Equatable {
		case instantiator
		case sendableInstantiator
		case value
	}

	/// A property of a drawn type.
	struct Edge: Equatable {
		let label: String
		let type: String
		let form: Form
		/// Whether the type receives the property, which the mock then builds itself.
		let isReceived: Bool

		var spelledType: String {
			switch form {
			case .instantiator:
				"Instantiator<\(type)>"
			case .sendableInstantiator:
				"SendableInstantiator<\(type)>"
			case .value:
				type
			}
		}
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// The library's types and their properties, `Hub` first.
		let types: [(name: String, edges: [Edge])]
		/// The type that declares the place.
		let placeOwner: String
		/// Whether the place opens its value through an erased instantiator.
		let placeIsBuilder: Bool
		/// What the app's `Keeper`, which fills the place, builds.
		let fillEdges: [Edge]
		/// Whether a module between the library and the app calls `Hub`'s mock from a public mock of its own.
		let hasMiddleModule: Bool
		/// Whether some properties of the library's types are received.
		let receives: Bool
		/// Whether the place is filled only if available, as only a place of a value can be.
		let placeIsOptional: Bool

		static func == (lhs: Self, rhs: Self) -> Bool {
			GraphFuzzerPlaceOnSeveralWaysDraw.modules(of: lhs).map(\.swiftFileContentByFilePath) == GraphFuzzerPlaceOnSeveralWaysDraw.modules(of: rhs).map(\.swiftFileContentByFilePath)
		}
	}

	static let rootName = "Hub"

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let names = [rootName] + ["Aisle", "Bench", "Crate", "Depot"].prefix(random.integer(in: 1...4))
		let receives = random.percentChance(50)
		func edges(to choices: [String], positionOfOwner: Int?, labelPrefix: String, mayReceive: Bool) -> [Edge] {
			var choices = choices
			var edges = [Edge]()
			for _ in 0..<random.integer(in: 1...2) where !choices.isEmpty {
				let type = random.element(of: choices)
				choices.removeAll { $0 == type }
				let roll = random.integer(in: 0...4)
				// A value only leads to a later type, so every loop holds a builder.
				let isLaterType = positionOfOwner.map { position in names.firstIndex(of: type).map { $0 > position } ?? false } ?? true
				let form: Form = roll == 4 && isLaterType ? .value : roll == 3 && !receives ? .sendableInstantiator : .instantiator
				let label = random.percentChance(60) ? type.lowercased() : labelPrefix + type
				edges.append(Edge(label: form == .value ? label : label + "Builder", type: type, form: form, isReceived: mayReceive && receives && random.percentChance(35)))
			}
			return edges
		}
		let types = names.enumerated().map { position, name in
			(name: name, edges: edges(to: names.filter { $0 != name }, positionOfOwner: position, labelPrefix: name.lowercased(), mayReceive: true))
		}
		let placeOwner = random.element(of: Array(names.dropFirst()))
		let placeIsBuilder = random.percentChance(30)
		return Draw(
			seed: seed,
			types: types,
			placeOwner: placeOwner,
			placeIsBuilder: placeIsBuilder,
			fillEdges: edges(to: names, positionOfOwner: nil, labelPrefix: "kept", mayReceive: false),
			hasMiddleModule: random.percentChance(40),
			receives: receives,
			placeIsOptional: random.percentChance(50) && !placeIsBuilder,
		)
	}

	static func modules(of draw: Draw) -> [ModuleFixture] {
		let keeper = if draw.placeIsBuilder {
			"ErasedInstantiator<(), any Keeping>"
		} else if draw.placeIsOptional {
			"(any Keeping)?"
		} else {
			"any Keeping"
		}
		var library = ["import SafeDI\n\npublic protocol Keeping: Sendable {}\n"]
		for type in draw.types {
			library.append(declaration(
				of: type.name,
				attribute: type.name == rootName ? "@Instantiable(generateMock: .public)" : "@Instantiable",
				// The app can't build `Hub` itself, so its mock calls `Hub`'s.
				initializerAccess: type.name == rootName ? "package" : "public",
				edges: type.edges,
				placeType: type.name == draw.placeOwner ? keeper : nil,
			))
		}
		let calledType = draw.hasMiddleModule ? "Outer" : rootName
		let app = [
			"import Library\n" + (draw.hasMiddleModule ? "import Middle\n" : "") + "import SafeDI\n",
			declaration(of: "Keeper", attribute: "@Instantiable", initializerAccess: "public", conformance: "Keeping, ", edges: draw.fillEdges, placeType: nil),
			declaration(of: "Screen", attribute: "@Instantiable(generateMock: true)", initializerAccess: "public", edges: [Edge(label: calledType.lowercased(), type: calledType, form: .value, isReceived: false)], placeType: nil),
		]
		let middle = [
			"import Library\nimport SafeDI\n",
			declaration(of: "Outer", attribute: "@Instantiable(generateMock: .public)", initializerAccess: "package", edges: [Edge(label: "hub", type: rootName, form: .value, isReceived: false)], placeType: nil),
		]
		return [ModuleFixture(name: "Library", packageName: "librarypackage", swiftFileContentByFilePath: ["Library.swift": library.joined(separator: "\n")])]
			+ (draw.hasMiddleModule ? [ModuleFixture(name: "Middle", packageName: "middlepackage", swiftFileContentByFilePath: ["Middle.swift": middle.joined(separator: "\n")], dependencies: ["Library"])] : [])
			+ [ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": app.joined(separator: "\n")], dependencies: ["Library"] + (draw.hasMiddleModule ? ["Middle"] : []))]
	}

	private static func declaration(of name: String, attribute: String, initializerAccess: String, conformance: String = "", edges: [Edge], placeType: String?) -> String {
		var parameters = edges.map { "\($0.label): \($0.spelledType)" }
		var labels = edges.map(\.label)
		var properties = edges.map { "    @\($0.isReceived ? "Received" : "Instantiated") let \($0.label): \($0.spelledType)" }
		if let placeType {
			parameters.append("keeper: \(placeType)")
			labels.append("keeper")
			properties.append("    @Instantiated(fulfilledByType: \"Keeper\"\(placeType.hasSuffix("?") ? ", onlyIfAvailable: true" : "")) let keeper: \(placeType)")
		}
		var lines = [
			attribute,
			"public final class \(name): \(conformance)Instantiable, @unchecked Sendable {",
			"    \(initializerAccess) init(\(parameters.joined(separator: ", "))) {",
		]
		lines += labels.map { "        self.\($0) = \($0)" }
		lines += ["    }", ""]
		lines += properties
		lines += ["}", ""]
		return lines.joined(separator: "\n")
	}
}

/// The judge of a graph of `GraphFuzzerPlaceOnSeveralWaysDraw`: the module that the tool refuses, or none.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerPlaceOnSeveralWaysOracle {
	enum Outcome: Hashable {
		/// The tool generates every module, and the generated code compiles where the caller asked for that.
		case accepted
		case refused(moduleName: String)
		case generatedCodeDoesNotCompile(moduleName: String)
		/// The generated code compiles, and Swift warns about it, which an adopter who builds with warnings as errors meets as
		/// a build that fails.
		case generatedCodeDrawsWarnings(moduleName: String)
	}

	static func outcome(of draw: GraphFuzzerPlaceOnSeveralWaysDraw.Draw, integration: MultiModuleIntegration, compiles: Bool) async throws -> Outcome {
		var filesToDelete = [URL]()
		defer {
			for file in filesToDelete {
				try? FileManager.default.removeItem(at: file)
			}
		}
		do {
			let output = try await executeSafeDIToolMultiModuleTest(modules: GraphFuzzerPlaceOnSeveralWaysDraw.modules(of: draw), integration: integration, compileVerification: compiles && compileVerificationIsEnabled ? .returningOutcomeOnly : .skipped, filesToDelete: &filesToDelete)
			return output.compilation.map(outcome(of:)) ?? .accepted
		} catch let error as SafeDIToolMultiModuleTestError {
			return .refused(moduleName: error.moduleName)
		}
	}

	/// What the compile of the generated modules says of them.
	static func outcome(of compilation: MultiModuleCompileOutcome) -> Outcome {
		if let failure = compilation.failure {
			.generatedCodeDoesNotCompile(moduleName: failure.moduleName)
		} else if let warned = compilation.modules.first(where: { !$0.generatedCodeWarnings.isEmpty }) {
			.generatedCodeDrawsWarnings(moduleName: warned.moduleName)
		} else {
			.accepted
		}
	}
}
