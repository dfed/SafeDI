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

/// The draw of a mock that hands an actor in a dependency loop a value nothing in the module builds, beside another mock that
/// needs the same value in a `Sendable` builder. `Page` builds the actor `Sheet`, which takes the value and builds itself
/// again through a plain `Instantiator`, or through one of a `Middle`. `Book` builds `Sheet` through a `SendableInstantiator`.
/// `Leaf`, which every `Sheet` builds, receives the value too.
///
/// Swift lets an actor's initializer take only what nothing else holds, and takes a value that isn't `Sendable` for held where
/// a closure captured it. So a mock that hands the value on in a plain closure doesn't compile where the actor builds itself.
///
/// The probes walk three rounds of the loop from each mock and read the value of each round's `Sheet` and `Leaf`: once with
/// nothing set, and once with `Leaf` overridden in `Sheet`'s configuration, which every round must hold. SafeDI 2.4.6 reads
/// the same in every graph drawn.
///
/// Every name starts with `V<seed>_`, so that the comparator compiles many seeds' graphs into one batch, which
/// `GraphFuzzerNilMockArgumentsOracle` judges. The draw takes a stream of its own (`randomSeedMask`), so no corpus graph
/// changes with it.
///
/// Cells not drawn, each with its reason:
/// - A value that isn't `Sendable`: Swift refuses the mocks, on SafeDI 2.4.6 too, which `SafeDIToolMockValueForActorTests`
///   holds.
/// - A public mock: it takes functions that make the value, which an actor that builds itself again would call while the test
///   uses what they hold. Swift refuses such a mock, on 2.4.6 too, unless the value is `SendableLazilyInstantiated`.
/// - A `LazilyInstantiated` value: Swift refuses the mocks, on 2.4.6 too, since the actor would share the value.
/// - A class in the actor's place: Swift compiles its mock with either way of handing the value on, and the draws of loops
///   without actors hold it.
/// - No `Book`: `mock()` then holds the value itself, not a function that returns it.
/// - Two parents outside the loop: `Page` and `Book` are two for `Sheet`, and `Leaf` and `Middle` have one each.
/// - Declaration order: each type's order is drawn as written or reversed (`isReversed`), not every permutation.
/// - The integrations apart: both write the mocks of a single module alike.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerValueForActorInMockLoopDraw {
	/// "ActrValu" in ASCII.
	static let randomSeedMask: UInt64 = 0x4163747256616C75

	/// The form in which `Sheet` and `Leaf` need the value.
	enum Form: CaseIterable, Equatable {
		case instance
		case existential
		case onlyIfAvailable
		case sendableLazy
	}

	/// How `Page` holds its first `Sheet`.
	enum Entry: CaseIterable, Equatable {
		case value
		case builder
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let form: Form
		let entry: Entry
		/// Whether the loop comes back to `Sheet` through `Middle`.
		let hasMiddle: Bool
		/// Whether every type declares its properties in reverse.
		let isReversed: Bool

		var typePrefix: String {
			"V\(seed)_"
		}

		/// The type of the property by which `Sheet` declares the value.
		var typeInSheet: String {
			switch form {
			case .instance, .onlyIfAvailable: "\(typePrefix)Mark"
			case .existential: "any \(typePrefix)Marking"
			case .sendableLazy: "SendableLazilyInstantiated<\(typePrefix)Mark>"
			}
		}

		/// The property by which `Leaf` receives the value.
		var propertyOfLeaf: (attribute: String, label: String, type: String) {
			switch form {
			case .instance, .existential, .sendableLazy: ("@Received", "mark", typeInSheet)
			case .onlyIfAvailable: ("@Received(onlyIfAvailable: true)", "mark", "\(typeInSheet)?")
			}
		}

		/// A `Mark` named `name`, in the form in which `mock()` and `Leaf` take it.
		func value(named name: String) -> String {
			let mark = "\(typePrefix)Mark(name: \"\(name)\")"
			return switch form {
			case .instance, .existential, .onlyIfAvailable: mark
			case .sendableLazy: ".init { \(mark) }"
			}
		}

		/// What reads the value's name from `sheet` and from its `Leaf`.
		func reads(of sheet: String) -> [String] {
			switch form {
			case .instance, .existential: ["\(sheet).mark.name", "\(sheet).leaf.mark.name"]
			case .onlyIfAvailable: ["\(sheet).mark.name", "(\(sheet).leaf.mark?.name ?? \"nil\")"]
			case .sendableLazy: ["\(sheet).mark.instance.name", "\(sheet).leaf.mark.instance.name"]
			}
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		return Draw(
			seed: seed,
			form: random.element(of: Form.allCases),
			entry: random.element(of: Entry.allCases),
			hasMiddle: random.percentChance(50),
			isReversed: random.percentChance(50),
		)
	}

	/// The only module of `draw`.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		// A probe can't read what isn't `Sendable` from an actor, so the actor hands its builder to a `Step`.
		let next = draw.hasMiddle ? "Middle" : "Sheet"
		let again = (attribute: "@Instantiated", label: "againBuilder", type: "Instantiator<\(prefix)\(next)>")
		func type(_ declaration: String, attribute: String = "@Instantiable", _ properties: [(attribute: String, label: String, type: String)], extraAssignment: String? = nil, isActor: Bool = false, extraProperty: String? = nil) -> String {
			let properties = draw.isReversed ? properties.reversed() : properties
			let assignments = properties.map { "self.\($0.label) = \($0.label)" } + [extraAssignment].compactMap(\.self)
			let declarations = properties.map { "\($0.attribute) \(isActor && $0.label != again.label ? "nonisolated " : "")public let \($0.label): \($0.type)" } + [extraProperty].compactMap(\.self)
			return """
			\(attribute)
			public \(declaration) {
			    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(assignments.map { "        \($0)" }.joined(separator: "\n"))
			    }

			\(declarations.map { "    \($0)" }.joined(separator: "\n"))
			}

			"""
		}
		let mock = "@Instantiable(generateMock: true)"
		var declarations = [
			"""
			public protocol \(prefix)Marking: Sendable {
			    var name: String { get }
			}

			public final class \(prefix)Mark: \(prefix)Marking {
			    public init(name: String) {
			        self.name = name
			    }

			    public let name: String
			}

			public final class \(prefix)Step: @unchecked Sendable {
			    public init(_ builder: Instantiator<\(prefix)\(next)>) {
			        self.builder = builder
			    }

			    public let builder: Instantiator<\(prefix)\(next)>
			}

			""",
			type("final class \(prefix)Leaf: Instantiable, Sendable", [draw.propertyOfLeaf]),
			type("actor \(prefix)Sheet: Instantiable", [("@Instantiated", "mark", draw.typeInSheet), ("@Instantiated", "leaf", "\(prefix)Leaf"), again], extraAssignment: "step = \(prefix)Step(againBuilder)", isActor: true, extraProperty: "nonisolated public let step: \(prefix)Step"),
		]
		let firstSheet = switch draw.entry {
		case .value: (attribute: "@Instantiated", label: "sheet", type: "\(prefix)Sheet")
		case .builder: (attribute: "@Instantiated", label: "sheetBuilder", type: "Instantiator<\(prefix)Sheet>")
		}
		if draw.hasMiddle {
			declarations.append(type("final class \(prefix)Middle: Instantiable", [("@Instantiated", "sheetBuilder", "Instantiator<\(prefix)Sheet>")]))
		}
		declarations += [
			type("final class \(prefix)Page: Instantiable", attribute: mock, [firstSheet]),
			type("final class \(prefix)Book: Instantiable", attribute: mock, [("@Instantiated", "sheetBuilder", "SendableInstantiator<\(prefix)Sheet>")]),
		]
		return [
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": "import SafeDI\n\n" + declarations.joined(separator: "\n")]),
		]
	}

	/// The probes of `draw`'s graph.
	static func probePaths(of draw: Draw) -> [GraphFuzzerNilMockArgumentsDraw.ProbePath] {
		let prefix = draw.typePrefix
		let rounds = 0..<3
		func probe(_ mocked: String, entry: Entry, isLeafSet: Bool) -> GraphFuzzerNilMockArgumentsDraw.ProbePath {
			let label = switch entry {
			case .value: "sheet"
			case .builder: "sheetBuilder"
			}
			let first = switch entry {
			case .value: "mocked.sheet"
			case .builder: "mocked.sheetBuilder.instantiate()"
			}
			let overrides = isLeafSet ? ", safeDIOverrides: .init(\(label): .init(leaf: { _ in \(prefix)Leaf(mark: \(draw.value(named: "set"))) }))" : ""
			let statements = ["let mocked = \(prefix)\(mocked).mock(mark: \(draw.value(named: "taken"))\(overrides))"] + rounds.flatMap { round in
				[
					"let sheet\(round) = \(round == 0 ? first : "sheet\(round - 1).step.builder.instantiate()\(draw.hasMiddle ? ".sheetBuilder.instantiate()" : "")")",
					"let word\(round): String = \(draw.reads(of: "sheet\(round)").joined(separator: " + \" \" + "))",
				]
			}
			return .init(
				name: "\(mocked), \(isLeafSet ? "leaf set" : "nothing set")",
				expression: "{ () -> String in \(statements.joined(separator: "; ")); return [\(rounds.map { "word\($0)" }.joined(separator: ", "))].joined(separator: \" \") }()",
				expected: rounds.map { _ in "taken \(isLeafSet ? "set" : "taken")" }.joined(separator: " "),
			)
		}
		return [false, true].flatMap { isLeafSet in
			[
				probe("Page", entry: draw.entry, isLeafSet: isLeafSet),
				probe("Book", entry: .builder, isLeafSet: isLeafSet),
			]
		}
	}

	static func graph(of draw: Draw) -> GraphFuzzerNilMockArgumentsOracle.Graph {
		.init(name: "value for an actor in a mock's loop, seed \(draw.seed)", modules: modules(of: draw), probePaths: probePaths(of: draw))
	}
}
