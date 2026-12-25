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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a loop of builders in which an actor takes one of the loop's
/// builders, the shape of a fault where a generated function got the builder as a plain parameter, which Swift 6 does not let
/// it send into the actor's initializer.
///
/// `Root` holds a builder of `Service` and one of `Screen`; `Service` receives the builder of `Screen`, which holds, itself or
/// deeper, a `Cache`, an actor that receives the builder of `Service`. `Service` also receives a `Configuration` of `Root`'s.
/// Every type's name starts with `S<seed>_`, so that the comparator compiles many seeds' graphs into one batch.
///
/// What each probe reads: that the actor's builder builds a new `Service` at each call, each with `Root`'s `Configuration`,
/// in the `Screen` that `Root` opens and in the one a `Service` opens.
///
/// The axes of the shape matrix the draw draws:
/// - Where the actor is (held by `Screen`, `Screen` itself, a type deeper): drawn.
/// - The builder's form (plain or `Sendable`): drawn.
/// - Whether the actor itself takes the builder or a child it builds does: drawn.
/// - Whether a library declares every type but `Root`: drawn.
/// - Declaration order: drawn, each type's properties as listed or reversed.
/// - A type under two parents: `Screen`, which `Root` and `Service` build, in every graph.
///
/// Cells not drawn, each with its reason:
/// - A lazy value of `Service` in the builder's place: the tool rejects the loop it closes as a dependency cycle.
/// - A builder handed to two receivers of which one is an actor, and an actor that a builder or a lazy value makes: Swift 6
///   refuses each in 2.4.6's code too.
/// - A plain builder for an actor held deeper than by `Screen`, or for a child of an actor that `Screen` holds: Swift 6 refuses
///   2.4.6's code, which captures the builder in a function inside another.
/// - An erased builder: it differs in its type's spelling alone.
/// - A type on the main actor or on another global actor: a generated function of that isolation calls its initializer.
/// - A builder received only if available: every graph has the builder, and an actor that gets `nil` takes none.
/// - Both integrations: they differ in how a library's types reach the app's run of the tool, which other draws of a library
///   draw, and not in the functions of a loop.
/// - A builder an actor takes inside a library’s fill: open. An actor that fills a library's place and takes the builder
///   fails in Swift 6 with 2.4.6's code too, so no answer of 2.4.6's stands beside it.
/// - The type's own property versus the tree's: the builder is declared once, so there is no nearer declaration to choose.
/// - A mock: its builders stay plain, since a test may keep the closure it passes, so none is handed over for good.
/// - Other spellings of the builder’s type: `GraphFuzzerSpellingDraw` writes a property in each spelling it lists at every place, and says
///   where the others are drawn.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template's
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerBuilderForActorDraw {
	/// "BldActor" in ASCII.
	static let randomSeedMask: UInt64 = 0x426C644163746F72

	/// Where the actor is beneath the builder of `Screen`.
	enum Place: CaseIterable, Equatable {
		case screenItself
		case heldByScreen
		case heldDeeper
	}

	/// The form in which the actor takes what builds `Service`.
	enum Form: CaseIterable, Equatable {
		case instantiator
		case sendableInstantiator
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let place: Place
		let form: Form
		let childTakesBuilder: Bool
		let typesAreInLibrary: Bool
		let propertiesAreReversed: Bool

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"S\(seed)_"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let form = random.element(of: Form.allCases)
		// 2.4.6 makes a plain builder in the function that builds the actor only where these hold.
		let place = random.element(of: form == .instantiator ? [.screenItself, .heldByScreen] : Place.allCases)
		let childTakesBuilder = random.percentChance(35) && (form == .sendableInstantiator || place == .screenItself)
		return Draw(
			seed: seed,
			place: place,
			form: form,
			childTakesBuilder: childTakesBuilder,
			typesAreInLibrary: random.percentChance(50),
			propertiesAreReversed: random.percentChance(50),
		)
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "builder for actor seed \(draw.seed)", modules: modules(of: draw), probePaths: probePaths(of: draw))
	}

	/// The modules of `draw`: `App`, and beneath it `Library` where that declares the types (`typesAreInLibrary`).
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let service = switch draw.form {
		case .instantiator:
			(label: "serviceBuilder", type: "Instantiator<\(prefix)Service>")
		case .sendableInstantiator:
			(label: "serviceBuilder", type: "SendableInstantiator<\(prefix)Service>")
		}
		let screenBuilderType = "\(draw.form == .sendableInstantiator ? "Sendable" : "")Instantiator<\(prefix)Screen>"
		let actorsName = draw.place == .screenItself ? "Screen" : "Cache"
		let receivedService = Member(attribute: "@Received", label: service.label, type: service.type)
		let actorsMembers = [draw.childTakesBuilder ? Member(attribute: "@Instantiated", label: "loader", type: "\(prefix)Loader") : receivedService]
		func declaration(of type: String, isRoot: Bool = false, _ members: [Member]) -> String {
			let isActor = type == actorsName
			let members = draw.propertiesAreReversed ? members.reversed() : members
			return """
			@Instantiable\(isRoot ? "(isRoot: true)" : "")
			public \(isActor ? "actor" : "final class") \(prefix)\(type): Instantiable\(isActor || type == "Loader" ? "" : ", @unchecked Sendable") {
			    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(members.map { "    \($0.attribute) public \(isActor ? "nonisolated(unsafe) " : "")let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		let root = declaration(of: "Root", isRoot: true, [
			Member(attribute: "@Instantiated", label: "configuration", type: "\(prefix)Configuration"),
			Member(attribute: "@Instantiated", label: service.label, type: service.type),
			Member(attribute: "@Instantiated", label: "screenBuilder", type: screenBuilderType),
		])
		var types = [
			"""
			@Instantiable
			public final class \(prefix)Configuration: Instantiable, Sendable {
			    public init() {}
			}

			""",
			declaration(of: "Service", [
				Member(attribute: "@Received", label: "screenBuilder", type: screenBuilderType),
				Member(attribute: "@Received", label: "configuration", type: "\(prefix)Configuration"),
			]),
		]
		if draw.childTakesBuilder {
			types.append(declaration(of: "Loader", [receivedService]))
		}
		switch draw.place {
		case .screenItself:
			types.append(declaration(of: "Screen", actorsMembers))
		case .heldByScreen:
			types.append(declaration(of: "Screen", [Member(attribute: "@Instantiated", label: "cache", type: "\(prefix)Cache")]))
		case .heldDeeper:
			types.append(declaration(of: "Screen", [Member(attribute: "@Instantiated", label: "holder", type: "\(prefix)Holder")]))
			types.append(declaration(of: "Holder", [Member(attribute: "@Instantiated", label: "cache", type: "\(prefix)Cache")]))
		}
		if draw.place != .screenItself {
			types.append(declaration(of: "Cache", actorsMembers))
		}
		guard draw.typesAreInLibrary else {
			return [ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": (["import SafeDI\n", root] + types).joined(separator: "\n")])]
		}
		return [
			ModuleFixture(name: "Library", packageName: "librarypackage", swiftFileContentByFilePath: ["Library.swift": (["import SafeDI\n"] + types).joined(separator: "\n")]),
			ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": ["import Library\nimport SafeDI\n", root].joined(separator: "\n")], dependencies: ["Library"]),
		]
	}

	/// The probes of `draw`'s graph: what the actor's builder builds, in each round of `Screen`.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let cache = switch draw.place {
		case .screenItself:
			""
		case .heldByScreen:
			".cache"
		case .heldDeeper:
			".holder.cache"
		}
		let holder = "screen\(cache)\(draw.childTakesBuilder ? ".loader" : "")"
		let build = "holder.serviceBuilder.instantiate()"
		let service = "root.serviceBuilder.instantiate()"
		return [("first", "root.screenBuilder.instantiate()"), ("second", "\(service).screenBuilder.instantiate()")].map { round, screen in
			GraphFuzzerTemplateDraw.ProbePath(
				name: "\(round) round",
				expression: "{ () -> String in let root = \(draw.typePrefix)Root(); let screen = \(screen); let holder = \(holder); let first = \(build); let second = \(build); return withExtendedLifetime(root) { \"\\(first === second ? \"one\" : \"two\") \\(first.configuration === root.configuration && second.configuration === root.configuration)\" } }()",
				expected: "two true",
			)
		}
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}
}
