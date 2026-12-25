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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library that fills another library's place with a type whose own
/// place it fills too, one inside the other: the shape of a fault where the innermost place, which is left to the app, got
/// `nil`, or code that does not compile.
///
/// `Shelf`, in `Base`, has a place `first`. `Holder`, in `Top`, holds `Shelf` and fills `first` with `Fill1`, whose place
/// `Fill2` fills, down to the last fill, whose place `value` only `App` fills, with `RealValue`. Each fill stands in a library
/// of its own, and each fill also builds a `Note`. `Root`, in `App`, holds `Holder`. Every type's name starts with `S<seed>_`,
/// so that the comparator compiles many seeds' graphs into one batch.
///
/// What each probe reads: that the innermost `value` holds a `RealValue`, and that two ways to an innermost place hold one of
/// their own each. 2.4.6 is no measure here, since it leaves the value out as well.
///
/// The axes of the shape matrix the draw draws:
/// - How deep the fills nest (one to four): drawn.
/// - The places' form (by value, or an erased builder, plain or `Sendable`): drawn, one form for the whole graph.
/// - The innermost place required or read only if available: drawn.
/// - `Holder` also holds `Fill1` beside `Shelf`, so that the same libraries stand twice: drawn.
/// - Declaration order: drawn, each type's properties as listed or reversed.
/// - Integrations: both are drawn.
/// - A type under two parents: `Fill1` where `Holder` holds it too.
///
/// Cells not drawn, each with its reason:
/// - Forms that differ between the places of one graph: open. How deep a fill stands matters to its form’s code, as known
///   issue 19 of the suite shows, so a graph of one form says nothing about a mixed one. The draw needs a form per place,
///   which changes every seed's graph, so it waits until the known issues of this draw are repaired.
/// - A loop in which an inner fill opens an outer one again: a graph of another family, a library's loop.
/// - Places held lazily: open, with the mixed forms above, since a lazy place is one more form.
///   `GraphFuzzerPlaceBeingBuiltDraw` draws one lazy place, not a fill inside one.
/// - A place only if available that is not the innermost: open. Every such place here is filled, and one that is filled is
///   handed on as a required one is.
/// - The type's own property versus the tree's: each label is declared once, so there is no nearer declaration to choose.
/// - Other spellings of a place's type: `GraphFuzzerSpellingDraw` writes a property in each spelling it lists at every
///   place, and says where the others are drawn.
/// - A mock: `mock()` takes a library type’s places as parameters of its own, and so nests no fill.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template's
/// (`GraphFuzzerTemplateOracle`).
///
/// Cost: the ordinary suite judges 60 seeds (`SafeDIToolGraphFuzzerFillsInsideFillsDrawTests`), with its other tests
/// about 100 s of processor time in a debug build.
enum GraphFuzzerFillsInsideFillsDraw {
	/// "FillFill" in ASCII.
	static let randomSeedMask: UInt64 = 0x46696C6C46696C6C

	/// The form of the places that the fills fill.
	enum PlaceForm: CaseIterable, Equatable {
		case value
		case erasedInstantiator
		case sendableErasedInstantiator
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// How many fills stand one inside the other.
		let depth: Int
		let placeForm: PlaceForm
		let innermostIsOnlyIfAvailable: Bool
		let holderAlsoHoldsFirstFill: Bool
		let propertiesAreReversed: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"S\(seed)_"
		}
	}

	/// How deep the fills nest at most.
	static let greatestDepth = 4

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		return Draw(
			seed: seed,
			depth: random.element(of: Array(1...greatestDepth)),
			placeForm: random.element(of: PlaceForm.allCases),
			innermostIsOnlyIfAvailable: random.percentChance(50),
			holderAlsoHoldsFirstFill: random.percentChance(35),
			propertiesAreReversed: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "fills inside fills seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: probePaths(of: draw))
	}

	/// The modules of `draw`, each after those it depends on, in one package.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let depths = 1...draw.depth
		let libraryMacro = "generateDependencyTree: true"
		func declaration(of type: String, macro: String = "@Instantiable", conformingTo conformance: String? = nil, _ members: [Member]) -> String {
			self.declaration(of: "\(prefix)\(type)", macro: macro, conformance: conformance.map { "\(prefix)\($0)" }, members: draw.propertiesAreReversed ? members.reversed() : members)
		}
		/// The place that the fill at `depth` fills.
		func place(at depth: Int) -> Member {
			let place = "any \(prefix)Place\(depth)"
			return switch draw.placeForm {
			case .value:
				Member(attribute: "@Instantiated", label: "place\(depth)", type: place)
			case .erasedInstantiator:
				Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)Fill\(depth)\")", label: "place\(depth)Builder", type: "ErasedInstantiator<(), \(place)>")
			case .sendableErasedInstantiator:
				Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)Fill\(depth)\")", label: "place\(depth)Builder", type: "SendableErasedInstantiator<(), \(place)>")
			}
		}
		let innermostPlace = draw.innermostIsOnlyIfAvailable
			? Member(attribute: "@Instantiated(onlyIfAvailable: true)", label: "value", type: "(any \(prefix)Value)?")
			: Member(attribute: "@Instantiated", label: "value", type: "any \(prefix)Value")
		let base = ["import SafeDI\n"]
			+ depths.map { "public protocol \(prefix)Place\($0): AnyObject, Sendable {}\n" }
			+ ["public protocol \(prefix)Value: AnyObject, Sendable {}\n", declaration(of: "Shelf", macro: "@Instantiable(\(libraryMacro))", [place(at: 1)])]
		func module(_ name: String, _ declarations: [String], dependencies: [String]) -> ModuleFixture {
			ModuleFixture(name: name, packageName: "shop", swiftFileContentByFilePath: ["\(name).swift": ((dependencies + ["SafeDI"]).map { "import \($0)" } + [""] + declarations).joined(separator: "\n")], dependencies: dependencies)
		}
		let fills = depths.map { depth in
			module("Fill\(depth)", [
				declaration(of: "Fill\(depth)", macro: "@Instantiable(\(libraryMacro), fulfillingAdditionalTypes: [(any \(prefix)Place\(depth)).self])", conformingTo: "Place\(depth)", [
					Member(attribute: "@Instantiated", label: "note", type: "\(prefix)Note\(depth)"),
					depth == draw.depth ? innermostPlace : place(at: depth + 1),
				]),
				declaration(of: "Note\(depth)", []),
			], dependencies: ["Base"])
		}
		var holdersMembers = [Member(attribute: "@Instantiated", label: "shelf", type: "\(prefix)Shelf")]
		if draw.holderAlsoHoldsFirstFill {
			holdersMembers.append(Member(attribute: "@Instantiated", label: "firstFill", type: "\(prefix)Fill1"))
		}
		var dependencies = ["Base"]
		dependencies.append(contentsOf: fills.map(\.name))
		var modules = [ModuleFixture(name: "Base", packageName: "shop", swiftFileContentByFilePath: ["Base.swift": base.joined(separator: "\n")])]
		modules.append(contentsOf: fills)
		modules.append(module("Top", [declaration(of: "Holder", macro: "@Instantiable(\(libraryMacro))", holdersMembers)], dependencies: dependencies))
		dependencies.append("Top")
		modules.append(module("App", [
			declaration(of: "Root", macro: "@Instantiable(isRoot: true)", [Member(attribute: "@Instantiated", label: "holder", type: "\(prefix)Holder")]),
			declaration(of: "RealValue", macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Value).self])", conformingTo: "Value", []),
		], dependencies: dependencies))
		return modules
	}

	/// The probes of `draw`'s graph: what the innermost place holds on each way to it.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		/// The innermost fill beneath `holder`, whose own place is the one at `depth`.
		func innermostFill(beneath holder: String, from depth: Int) -> String {
			(depth..<(draw.depth + 1)).reduce(holder) { holder, depth in
				let fill = switch draw.placeForm {
				case .value:
					"\(holder).place\(depth)"
				case .erasedInstantiator, .sendableErasedInstantiator:
					"\(holder).place\(depth)Builder.instantiate()"
				}
				return "(\(fill) as! \(prefix)Fill\(depth))"
			}
		}
		let shelfsFill = innermostFill(beneath: "root.holder.shelf", from: 1)
		let holdersFill = draw.holderAlsoHoldsFirstFill ? innermostFill(beneath: "root.holder.firstFill", from: 2) : nil
		let fills = [shelfsFill] + (holdersFill.map { [$0] } ?? [])
		return [
			GraphFuzzerTemplateDraw.ProbePath(
				name: "innermost values",
				expression: "{ () -> String in let root = \(prefix)Root(); let values: [(any \(prefix)Value)?] = [\(fills.map { "\($0).value" }.joined(separator: ", "))]; return withExtendedLifetime((root, values)) { (values.map { value in value.map { String(describing: type(of: $0)) } ?? \"nil\" } + [\"\\(Set(values.compactMap { value in value.map { ObjectIdentifier($0) } }).count)\"]).joined(separator: \" \") } }()",
				expected: (fills.map { _ in "\(prefix)RealValue" } + ["\(fills.count)"]).joined(separator: " "),
			),
		]
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}

	private static func declaration(of type: String, macro: String, conformance: String?, members: [Member]) -> String {
		"""
		\(macro)
		public final class \(type): Instantiable\(conformance.map { ", \($0)" } ?? ""), @unchecked Sendable {
		    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

		\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

		"""
	}
}
