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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of one to three roots over libraries whose place is built only if
/// available beneath a plain type, where the app’s type for it builds that plain type again: the shape of a fault where
/// SafeDI refused an app with a second way to the place, which the release before it built with the place left `nil`.
///
/// `Plans`’ seam `Block` builds a `Home`, which `Houses`’ seam `House` fulfills, whose `Den` `Rooms`’ seam `Room` fulfills. A
/// `Room` holds a plain `Shell`, whose plain `Box` holds a `Window` built only if available. `Streets`’ seams `Street0` and
/// `Street1` call `Block` and see both. `App`’s `Pane` fulfills `Window`, and builds a `Shell` again, or nothing. Every type’s
/// name starts with `S<seed>_`, so that the comparator compiles many seeds’ graphs into one batch.
///
/// What each probe reads: whether the box of each shell on each root’s way has a window. SafeDI 2.4.6 never asks the app for
/// this window. A pane that builds nothing fills it; one that builds a `Shell` would close a loop through the room, so the
/// window stays `nil`.
///
/// The axes of the shape matrix the draw draws:
/// - The roots, one to three, each over one street or both, in either order: drawn (`streetsOfRoots`).
/// - How a `Room` holds its `Shell`: drawn (`ShellForm`), with both builders in either order.
/// - What the pane builds: drawn (`paneForm`).
/// - Declaration order: drawn, each type’s properties as listed or in reverse.
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - A pane that holds a `Shell` itself: SafeDI refuses it as a dependency cycle.
/// - The plain type beneath `Block`, `House` or a street: 2.4.6 and this tree agree on it.
/// - A pane that reads a value: `GraphFuzzerPlaceNothingCanFillDraw` draws it.
/// - A mock: it builds the library’s types itself and hands their places nothing.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
///
/// Cost: the ordinary suite judges 60 seeds (`SafeDIToolGraphFuzzerPlaceLeftNilUnderSeveralRootsDrawTests`), with its
/// other tests in less than 90 s of processor time in a debug build.
enum GraphFuzzerPlaceLeftNilUnderSeveralRootsDraw {
	/// "NilRoots" in ASCII.
	static let randomSeedMask: UInt64 = 0x4E696C526F6F7473

	/// How a type holds its `Shell`.
	enum ShellForm: CaseIterable, Equatable {
		case value
		case instantiator
		case sendableInstantiator
		case instantiatorThenSendable
		case sendableThenInstantiator
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// The streets each root builds, in the order it declares them, in the order the roots are declared.
		let streetsOfRoots: [[Int]]
		let shellForm: ShellForm
		/// How the pane holds the `Shell` it builds again, or `nil` for a pane that builds nothing.
		let paneForm: ShellForm?
		let isReversed: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph’s types.
		var typePrefix: String {
			"S\(seed)_"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let rootCount = random.element(of: [1, 2, 2, 3])
		return Draw(
			seed: seed,
			streetsOfRoots: (0..<rootCount).map { _ in random.element(of: [[0], [1], [0, 1], [1, 0]]) },
			shellForm: random.element(of: ShellForm.allCases),
			paneForm: random.percentChance(20) ? nil : random.element(of: ShellForm.allCases.filter { $0 != .value }),
			isReversed: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template’s oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "place left nil under several roots seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: probePaths(of: draw))
	}

	/// The modules of `draw`, each above those before it.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		func instantiated(_ label: String, _ type: String) -> Member {
			Member(attribute: "@Instantiated", label: label, type: type)
		}
		func shells(_ form: ShellForm) -> [Member] {
			shellLabels(of: form).map { label in
				instantiated(label, label == "shell" ? "\(prefix)Shell" : "\(label == "shellBuilder" ? "" : "Sendable")Instantiator<\(prefix)Shell>")
			}
		}
		func declaration(of type: String, isLibraryType: Bool = false, isRoot: Bool = false, fulfilling fulfilledType: String? = nil, members: [Member] = []) -> String {
			let arguments = (isRoot ? ["isRoot: true"] : [])
				+ (isLibraryType ? ["generateDependencyTree: true"] : [])
				+ (fulfilledType.map { ["fulfillingAdditionalTypes: [(any \(prefix)\($0)).self]"] } ?? [])
			return Self.declaration(
				of: prefix + type,
				macro: "@Instantiable" + (arguments.isEmpty ? "" : "(\(arguments.joined(separator: ", ")))"),
				conformances: fulfilledType.map { ", \(prefix)\($0)" } ?? "",
				members: draw.isReversed ? members.reversed() : members,
			)
		}
		let plans = [
			"import SafeDI\n",
			["Home", "Den", "Window"].map { "public protocol \(prefix)\($0): Sendable {}\n" }.joined(),
			declaration(of: "Block", isLibraryType: true, members: [Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)House\")", label: "home", type: "ErasedInstantiator<(), any \(prefix)Home>")]),
		]
		let houses = [
			"import Plans\nimport SafeDI\n",
			declaration(of: "House", isLibraryType: true, fulfilling: "Home", members: [instantiated("den", "any \(prefix)Den")]),
		]
		let rooms = [
			"import Plans\nimport SafeDI\n",
			declaration(of: "Room", isLibraryType: true, fulfilling: "Den", members: shells(draw.shellForm)),
			declaration(of: "Shell", members: [instantiated("box", "\(prefix)Box")]),
			declaration(of: "Box", members: [Member(attribute: "@Instantiated(onlyIfAvailable: true)", label: "window", type: "(any \(prefix)Window)?")]),
		]
		let streets = [
			"import Houses\nimport Plans\nimport Rooms\nimport SafeDI\n",
		] + (0..<2).map { declaration(of: "Street\($0)", isLibraryType: true, members: [instantiated("block", "\(prefix)Block")]) }
		let app = [
			"import Houses\nimport Plans\nimport Rooms\nimport SafeDI\nimport Streets\n",
			declaration(of: "Pane", fulfilling: "Window", members: draw.paneForm.map(shells) ?? []),
		] + draw.streetsOfRoots.enumerated().map { index, streets in
			declaration(of: "Root\(index)", isRoot: true, members: streets.map { instantiated("street\($0)", "\(prefix)Street\($0)") })
		}
		return [
			("Plans", plans, []),
			("Houses", houses, ["Plans"]),
			("Rooms", rooms, ["Plans"]),
			("Streets", streets, ["Plans", "Houses", "Rooms"]),
			("App", app, ["Plans", "Houses", "Rooms", "Streets"]),
		].map { name, declarations, dependencies in
			ModuleFixture(
				name: name,
				packageName: "town",
				swiftFileContentByFilePath: ["\(name).swift": declarations.joined(separator: "\n")],
				dependencies: dependencies,
			)
		}
	}

	/// The probes of `draw`’s graph: whether the box of each shell on each root’s way to a room has a window.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		return draw.streetsOfRoots.enumerated().flatMap { index, streets in
			streets.flatMap { street in
				shellLabels(of: draw.shellForm).map { label in
					GraphFuzzerTemplateDraw.ProbePath(
						name: "root \(index), street \(street), \(label)",
						expression: "(((\(prefix)Root\(index)().street\(street).block.home.instantiate() as! \(prefix)House).den as! \(prefix)Room).\(label)\(label == "shell" ? "" : ".instantiate()").box.window == nil ? \"no window\" : \"a window\")",
						expected: draw.paneForm == nil ? "a window" : "no window",
					)
				}
			}
		}
	}

	/// The labels of the properties that hold a `Shell` in `form`, in declaration order.
	private static func shellLabels(of form: ShellForm) -> [String] {
		switch form {
		case .value: ["shell"]
		case .instantiator: ["shellBuilder"]
		case .sendableInstantiator: ["safeShellBuilder"]
		case .instantiatorThenSendable: ["shellBuilder", "safeShellBuilder"]
		case .sendableThenInstantiator: ["safeShellBuilder", "shellBuilder"]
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
		public final class \(type): Instantiable\(conformances), @unchecked Sendable {
		    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

		\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

		"""
	}
}
