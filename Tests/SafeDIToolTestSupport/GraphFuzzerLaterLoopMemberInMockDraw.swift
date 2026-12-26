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

/// The draw of a public mock whose loop reads a member that is declared after its reader. `Root` (`generateMock: .public`)
/// builds `Middle` through a builder. `Middle` declares a builder of `First` and one of `Second`, which each receive the
/// other's builder only if available, and `alsoBuilder`, a second builder of `First`, all in a drawn order. `First` declares
/// `missing: (any Missing)?` only if available, which nothing builds, so the mock takes a builder of it: a `@Sendable` one
/// for the rounds that a `SendableInstantiator` builds, and a plain one where `alsoBuilder` is an `Instantiator`.
///
/// The probes walk three rounds of the loop from `alsoBuilder` and two from the builder of `First`, and read the name of each
/// `First`'s value, with each builder passed and with nothing passed.
///
/// Every type's name starts with `W<seed>_`, so that the comparator compiles many seeds' graphs into one batch, which
/// `GraphFuzzerNilMockArgumentsOracle` judges. The draw takes a stream of its own (`randomSeedMask`), so no corpus graph
/// changes with it.
///
/// Cells not drawn, each with its reason:
/// - Declaration order: every order of `Middle`'s three is drawn, and `First`'s own two as written or reversed.
/// - A plain `Instantiator` between `First` and `Second`: no `@Sendable` function builds a round of the loop then, and
///   `GraphFuzzerPublicMockValueInLoopDraw` draws plain loops.
/// - Two parents of `Second`: `First` has two, `Middle` and `Second`, and `Middle` builds it by two builders.
/// - The integrations apart: both write the mocks of a single module alike.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerLaterLoopMemberInMockDraw {
	/// "LatrLoop" in ASCII.
	static let randomSeedMask: UInt64 = 0x4C6174724C6F6F70

	/// A property of `Middle`.
	enum Member: CaseIterable, Equatable {
		case alsoBuilder
		case firstBuilder
		case secondBuilder
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// The order in which `Middle` declares its properties.
		let members: [Member]
		let alsoBuilderIsSendable: Bool
		/// Whether `First` is declared with `generateDependencyTree: true`.
		let firstGeneratesDependencyTree: Bool
		/// Whether `First`'s name sorts after `Second`'s.
		let firstSortsLast: Bool
		/// Whether `First` declares its properties in reverse.
		let firstIsReversed: Bool

		var typePrefix: String {
			"W\(seed)_"
		}

		var first: String {
			"\(typePrefix)\(firstSortsLast ? "B" : "A")First"
		}

		var second: String {
			"\(typePrefix)\(firstSortsLast ? "A" : "B")Second"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		var remaining = Member.allCases
		let members = Member.allCases.map { _ in remaining.remove(at: random.integer(in: 0...(remaining.count - 1))) }
		return Draw(
			seed: seed,
			members: members,
			alsoBuilderIsSendable: random.percentChance(33),
			firstGeneratesDependencyTree: random.percentChance(50),
			firstSortsLast: random.percentChance(50),
			firstIsReversed: random.percentChance(50),
		)
	}

	/// The only module of `draw`.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		func type(_ name: String, attribute: String = "@Instantiable", _ properties: [(attribute: String, label: String, type: String)]) -> String {
			"""
			\(attribute)
			public final class \(name): Instantiable, @unchecked Sendable {
			    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(properties.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
			    }

			\(properties.map { "    \($0.attribute) public let \($0.label): \($0.type)" }.joined(separator: "\n"))
			}

			"""
		}
		let middle = draw.members.map { member in
			switch member {
			case .alsoBuilder:
				(attribute: "@Instantiated", label: "alsoBuilder", type: "\(draw.alsoBuilderIsSendable ? "SendableInstantiator" : "Instantiator")<\(draw.first)>")
			case .firstBuilder:
				(attribute: "@Instantiated", label: "firstBuilder", type: "SendableInstantiator<\(draw.first)>")
			case .secondBuilder:
				(attribute: "@Instantiated", label: "secondBuilder", type: "SendableInstantiator<\(draw.second)>")
			}
		}
		let first = [
			(attribute: "@Instantiated(onlyIfAvailable: true)", label: "missing", type: "(any \(prefix)Missing)?"),
			(attribute: "@Received(onlyIfAvailable: true)", label: "secondBuilder", type: "SendableInstantiator<\(draw.second)>?"),
		]
		let declarations = [
			type("\(prefix)Root", attribute: "@Instantiable(generateMock: .public)", [("@Instantiated", "middleBuilder", "Instantiator<\(prefix)Middle>")]),
			type("\(prefix)Middle", middle),
			type(draw.first, attribute: draw.firstGeneratesDependencyTree ? "@Instantiable(generateDependencyTree: true)" : "@Instantiable", draw.firstIsReversed ? first.reversed() : first),
			type(draw.second, [("@Received(onlyIfAvailable: true)", "firstBuilder", "SendableInstantiator<\(draw.first)>?")]),
			"""
			public protocol \(prefix)Missing: Sendable {}

			public struct \(prefix)Found: \(prefix)Missing {
			    public init(_ name: String) { self.name = name }
			    public let name: String
			}

			""",
		]
		return [
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": "import SafeDI\n\n" + declarations.joined(separator: "\n")]),
		]
	}

	/// The probes of `draw`'s graph.
	static func probePaths(of draw: Draw) -> [GraphFuzzerNilMockArgumentsDraw.ProbePath] {
		let prefix = draw.typePrefix
		func probe(_ name: String, arguments: [String], expected: String) -> GraphFuzzerNilMockArgumentsDraw.ProbePath {
			let statements = [
				"func name(_ first: \(draw.first)?) -> String { (first?.missing as? \(prefix)Found)?.name ?? \"nil\" }",
				"func next(_ first: \(draw.first)?) -> \(draw.first)? { first?.secondBuilder?.instantiate().firstBuilder?.instantiate() }",
				"let middle = \(prefix)Root.mock(\(arguments.joined(separator: ", "))).middleBuilder.instantiate()",
				"let also0: \(draw.first)? = middle.alsoBuilder.instantiate()",
				"let also1 = next(also0)",
				"let also2 = next(also1)",
				"let first0: \(draw.first)? = middle.firstBuilder.instantiate()",
				"let first1 = next(first0)",
			]
			return .init(
				name: name,
				expression: "{ () -> String in \(statements.joined(separator: "; ")); return [name(also0), name(also1), name(also2), name(first0), name(first1)].joined(separator: \" \") }()",
				expected: expected,
			)
		}
		let label = "w\(draw.seed)_MissingOptional"
		let plain = "\(label)Builder: { \(prefix)Found(\"plain\") }"
		let sendable = "\(label)SendableBuilder: { \(prefix)Found(\"sendable\") }"
		return [
			probe("passed", arguments: draw.alsoBuilderIsSendable ? [sendable] : [plain, sendable], expected: "\(draw.alsoBuilderIsSendable ? "sendable" : "plain") sendable sendable sendable sendable"),
			probe("nothing", arguments: [], expected: "nil nil nil nil nil"),
		]
	}

	static func graph(of draw: Draw) -> GraphFuzzerNilMockArgumentsOracle.Graph {
		.init(name: "loop member read before it is declared, seed \(draw.seed)", modules: modules(of: draw), probePaths: probePaths(of: draw))
	}
}
