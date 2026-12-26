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

/// A draw of a library type that is an `actor`, forwards a value and builds itself again: whether the code of its loop compiles
/// in Swift 6, and which value the type in its place reads in each round.
///
/// `Library`’s library type `Profile` forwards a `User` and builds itself again, itself or through a `Page`. It or that `Page`
/// has the place `badge`, which `Stamp` in `App` fills; `Stamp` receives the `User` and, where it is drawn, the `Lamp` that each
/// `Profile` makes. What the app fills the place with is handed on from round to round as a value of the initializer, and Swift 6
/// lets an actor take it only from a closure, since it holds a value that SafeDI can’t tell is `Sendable`. Every type’s name
/// starts with `L<seed>_`, or with `R<seed>_` where the properties are in reverse, so that the comparator compiles many seeds’
/// apps into one batch.
///
/// The probe opens three rounds, each with a `User` of its own, and tells for each whether the `Stamp` holds that `User` and that
/// round’s `Lamp`.
///
/// The axes of the shape matrix the draw draws:
/// - How `Profile` leads back to itself: directly, through a `Page` it holds, and through one it makes with a builder.
/// - Where the place stands, on `Profile` or on the `Page`, and whether it is required or only if available.
/// - What the `Stamp` reads: the forwarded `User`, required or only if available, with or without the made `Lamp`.
/// - The loop’s builder: an `Instantiator` and a `SendableInstantiator`.
/// - What SafeDI sees of the `User`’s being `Sendable`: the declaration, or nothing, since an extension says it.
/// - Declaration order: each type’s properties as drawn and in reverse.
/// - The type’s own property versus the one from above: every `Profile` declares `user` and `lamp` anew, beneath those of the round
///   before.
///
/// Cells not drawn, each with its reason:
/// - A place that holds a builder of what fills it: its code doesn’t compile for an actor, as with SafeDI 2.4.6.
/// - A type under two parents of which one provides the value: every `Stamp` stands beneath a `Profile`, which provides both.
/// - A mock: `mock()` takes a library’s places as parameters of its own, so it hands an actor nothing from round to round.
/// - An app without a library: `GraphFuzzerBuilderForActorDraw` draws the actors of an app’s own loops.
/// - The second module integration: both write the same code for a library type.
enum GraphFuzzerLibraryActorDraw {
	/// "LibActor" in ASCII.
	static let randomSeedMask: UInt64 = 0x4C69624163746F72

	/// How `Profile` leads back to itself.
	enum Way: CaseIterable, Equatable {
		case directly
		case throughHeldPage
		case throughBuiltPage
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let way: Way
		let placeIsOnPage: Bool
		let placeIsOnlyIfAvailable: Bool
		let userIsReadOnlyIfAvailable: Bool
		let lampIsRead: Bool
		let builderIsSendable: Bool
		let userIsSendableByExtension: Bool
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		// Weighted to an actor that builds itself directly through an `Instantiator`, whose code didn’t compile.
		let way = random.percentChance(40) ? .directly : random.element(of: Way.allCases)
		let placeIsOnPage = random.percentChance(50)
		return Draw(
			seed: seed,
			way: way,
			placeIsOnPage: placeIsOnPage && way != .directly,
			placeIsOnlyIfAvailable: random.percentChance(50),
			userIsReadOnlyIfAvailable: random.percentChance(30),
			lampIsRead: random.percentChance(50),
			builderIsSendable: random.percentChance(25),
			userIsSendableByExtension: random.percentChance(50),
		)
	}

	/// The graph of `draw` for the template’s oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw, isReversed: Bool) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "library that is an actor seed \(draw.seed)\(isReversed ? " reversed" : "")", modules: modules(of: draw, isReversed: isReversed), integration: .moduleInfo, probePaths: probePaths(of: draw, isReversed: isReversed))
	}

	/// The probe of `draw`’s app: whether the `Stamp` of each of three rounds holds that round’s values.
	static func probePaths(of draw: Draw, isReversed: Bool) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = typePrefix(of: draw, isReversed: isReversed)
		let page = switch draw.way {
		case .directly:
			"profile"
		case .throughHeldPage:
			"profile.page"
		case .throughBuiltPage:
			"profile.pageBuilder.instantiate()"
		}
		return [
			GraphFuzzerTemplateDraw.ProbePath(
				name: "three rounds",
				expression: "{ () -> String in var user = \(prefix)User(); var profile = \(prefix)Root().profileBuilder.instantiate(user); return (1...3).map { _ in let page = \(page); defer { user = \(prefix)User(); profile = page.profileBuilder.instantiate(user) }; guard let stamp = \(draw.placeIsOnPage ? "page" : "profile").badge as? \(prefix)Stamp else { return \"no stamp\" }; return \"\\(stamp.user === user) \\(\(draw.lampIsRead ? "stamp.lamp === profile.lamp" : "true"))\" }.joined(separator: \", \") }()",
				expected: "true true, true true, true true",
			),
		]
	}

	/// The modules of `draw`: `Library`, and `App` above it, with each type’s properties in reverse where `isReversed`.
	static func modules(of draw: Draw, isReversed: Bool) -> [ModuleFixture] {
		let prefix = typePrefix(of: draw, isReversed: isReversed)
		func type(_ name: String, macro: String = "@Instantiable", conformances: String = "", isActor: Bool = false, _ members: [Member]) -> String {
			let members = isReversed ? members.reversed() : members
			return """
			\(macro)
			public \(isActor ? "actor" : "final class") \(prefix)\(name): Instantiable\(conformances)\(isActor ? "" : ", @unchecked Sendable") {
			    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(members.map { "    \($0.attribute) public \(isActor ? "nonisolated(unsafe) " : "")let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		let place = Member(attribute: draw.placeIsOnlyIfAvailable ? "@Instantiated(onlyIfAvailable: true)" : "@Instantiated", label: "badge", type: draw.placeIsOnlyIfAvailable ? "(any \(prefix)Badge)?" : "any \(prefix)Badge")
		let profileBuilder = Member(attribute: "@Instantiated", label: "profileBuilder", type: "\(draw.builderIsSendable ? "Sendable" : "")Instantiator<\(prefix)Profile>")
		let wayBack = switch draw.way {
		case .directly:
			profileBuilder
		case .throughHeldPage:
			Member(attribute: "@Instantiated", label: "page", type: "\(prefix)Page")
		case .throughBuiltPage:
			Member(attribute: "@Instantiated", label: "pageBuilder", type: "Instantiator<\(prefix)Page>")
		}
		let library = [
			"import SafeDI\n",
			"public protocol \(prefix)Badge: AnyObject, Sendable {}\n",
			"public final class \(prefix)User\(draw.userIsSendableByExtension ? "" : ": Sendable") {\n    public init() {}\n}\n\(draw.userIsSendableByExtension ? "extension \(prefix)User: @unchecked Sendable {}\n" : "")",
			type("Lamp", []),
			type("Profile", macro: "@Instantiable(generateDependencyTree: true)", isActor: true, [
				Member(attribute: "@Forwarded", label: "user", type: "\(prefix)User"),
				Member(attribute: "@Instantiated", label: "lamp", type: "\(prefix)Lamp"),
			] + (draw.placeIsOnPage ? [] : [place]) + [wayBack]),
		] + (draw.way == .directly ? [] : [type("Page", (draw.placeIsOnPage ? [place] : []) + [profileBuilder])])
		let app = [
			"import Library\nimport SafeDI\n",
			type("Stamp", macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Badge).self])", conformances: ", \(prefix)Badge", [
				draw.userIsReadOnlyIfAvailable
					? Member(attribute: "@Received(onlyIfAvailable: true)", label: "user", type: "\(prefix)User?")
					: Member(attribute: "@Received", label: "user", type: "\(prefix)User"),
			] + (draw.lampIsRead ? [Member(attribute: "@Received", label: "lamp", type: "\(prefix)Lamp")] : [])),
			type("Root", macro: "@Instantiable(isRoot: true)", [Member(attribute: "@Instantiated", label: "profileBuilder", type: "Instantiator<\(prefix)Profile>")]),
		]
		return [
			ModuleFixture(name: "Library", packageName: "Shop", swiftFileContentByFilePath: ["Library.swift": library.joined(separator: "\n")]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContentByFilePath: ["App.swift": app.joined(separator: "\n")], dependencies: ["Library"]),
		]
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}

	/// What starts the name of each of the app’s types.
	private static func typePrefix(of draw: Draw, isReversed: Bool) -> String {
		"\(isReversed ? "R" : "L")\(draw.seed)_"
	}
}
