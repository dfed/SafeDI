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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of two types of a `@MainActor` tree that each declare a loop of builders, in
/// which an `actor` takes one. What makes the builder runs off the main actor, and Swift has to check it there: SafeDI once wrote
/// its functions so that Swift 6 refused them all, safe ones too (“task or actor isolated value cannot be sent”).
///
/// `Home` and the `Nook` that it holds are on the main actor and each declare `serviceBuilder` and `screenBuilder`. `Service`
/// receives the builder of `Screen`, and perhaps `Home`’s `ledger`; `Screen` is the `actor` or holds it, itself or deeper, and the
/// `actor`, or a child that it holds, receives the builder of `Service`. `Home` is the app’s root, or a seam of the library
/// `Houses`, which the app’s root holds. Every type’s name starts with `S<seed>_`, so that the comparator compiles many seeds’
/// graphs into one batch.
///
/// What each probe reads: for the loops of `Home` and of `Nook`, that each of three rounds makes a `Service` of its own, with the
/// ledger of `Home` and with the app’s `Pin` in its place.
///
/// The axes of the shape matrix the draw draws:
/// - What takes the builder: drawn (`Taker`). The one on the main actor is what the Manual advises where an `actor` opens a type on
///   the main actor.
/// - Whether `Service` is on the main actor, and the ledger that it receives: drawn (`Ledger`). Swift has to refuse an `actor` that
///   would make such a `Service`, or share a ledger that isn’t `Sendable` (`Refusal`).
/// - Where the `actor` is: drawn (`Place`).
/// - Whether a library makes the tree, and whether `Service` then has a place that the app fills: drawn. Swift can’t see what the
///   app’s code does for that place, so it refuses an `actor` that would run it, as it does with SafeDI 2.4.6’s code. Both other
///   takers are ways out.
/// - Whether `Nook` is on the main actor, as `Home` always is: drawn.
/// - Whether the builder is received under another label, and only if available: drawn.
/// - The language mode: Swift 6, or Swift 5 in some seeds that Swift 6 accepts.
/// - Declaration order of every type’s properties: drawn.
/// - Integrations: both are drawn.
/// - Two parents: always, `Home` and `Nook`.
///
/// Cells not drawn, each with its reason:
/// - A tree that isn’t on the main actor, or one owner of the loop: `GraphFuzzerBuilderForActorDraw` draws both.
/// - A `Sendable` builder: SafeDI hands it over as it is.
/// - A ledger that isn’t `Sendable` behind a child of the `actor`: a child that says it is `Sendable` vouches for what it holds.
/// - A mock: its functions keep plain parameters, since a test’s override may keep a builder.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerActorInMainActorTreeDraw {
	/// "ActMainT" in ASCII.
	static let randomSeedMask: UInt64 = 0x4163744D61696E54

	/// What receives the builder of `Service`.
	enum Taker: CaseIterable {
		case actor
		/// A child of the `actor` whose declaration says that it is `Sendable`.
		case sendableChild
		/// A child of the `actor` on the main actor.
		case mainActorChild
	}

	/// Where the `actor` is beneath the builder of `Screen`.
	enum Place: CaseIterable {
		case screenItself
		case heldByScreen
		case heldDeeper
	}

	/// What `Service` receives from `Home`.
	enum Ledger: CaseIterable {
		case nothing
		case sendable
		case notSendable
	}

	/// Why Swift refuses a graph in the Swift 6 language mode.
	enum Refusal: CaseIterable {
		/// The `actor` would make a `Service` on the main actor.
		case serviceOnMainActor
		/// The `actor` would share a ledger that isn’t `Sendable` with the main actor.
		case sharedLedger
		/// The `actor` would run the app’s code for the place of `Service`.
		case placeOfApp
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let taker: Taker
		let place: Place
		let ledger: Ledger
		let serviceIsOnMainActor: Bool
		let nookIsOnMainActor: Bool
		let isInLibrary: Bool
		/// Whether `Service` has a place that the app fills. Only in a library.
		let hasBadge: Bool
		let isRenamed: Bool
		let isOnlyIfAvailable: Bool
		let swiftLanguageMode: String
		let isReversed: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph’s types.
		var typePrefix: String {
			"S\(seed)_"
		}

		/// Why Swift refuses the graph, or `nil` where it has to accept it.
		var refusal: Refusal? {
			GraphFuzzerActorInMainActorTreeDraw.refusal(taker: taker, ledger: ledger, serviceIsOnMainActor: serviceIsOnMainActor, hasBadge: hasBadge)
		}

		/// The label under which the taker holds the builder.
		var takenLabel: String {
			isRenamed ? "makeService" : "serviceBuilder"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let taker: Taker = random.percentChance(50) ? .actor : random.element(of: [.sendableChild, .mainActorChild])
		let (ledger, serviceIsOnMainActor): (Ledger, Bool) = switch taker {
		case .actor: (random.element(of: [.nothing, .sendable, .sendable, .notSendable]), random.percentChance(25))
		case .sendableChild: (random.element(of: [.nothing, .sendable]), false)
		case .mainActorChild: (random.element(of: [.nothing, .sendable]), random.percentChance(70))
		}
		let isInLibrary = random.percentChance(50)
		let hasBadge = isInLibrary && random.percentChance(50)
		let isInSwift5 = random.percentChance(45) && refusal(taker: taker, ledger: ledger, serviceIsOnMainActor: serviceIsOnMainActor, hasBadge: hasBadge) == nil
		return Draw(
			seed: seed,
			taker: taker,
			place: random.element(of: Place.allCases),
			ledger: ledger,
			serviceIsOnMainActor: serviceIsOnMainActor,
			nookIsOnMainActor: random.percentChance(65),
			isInLibrary: isInLibrary,
			hasBadge: hasBadge,
			isRenamed: random.percentChance(30),
			isOnlyIfAvailable: random.percentChance(30),
			swiftLanguageMode: isInSwift5 ? "5" : "6",
			isReversed: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// Why Swift refuses a graph of these, the first reason that holds.
	private static func refusal(taker: Taker, ledger: Ledger, serviceIsOnMainActor: Bool, hasBadge: Bool) -> Refusal? {
		guard taker == .actor else { return nil }
		return if serviceIsOnMainActor {
			.serviceOnMainActor
		} else if ledger == .notSendable {
			.sharedLedger
		} else if hasBadge {
			.placeOfApp
		} else {
			nil
		}
	}

	/// The graph of `draw` for the template’s oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "actor in main actor tree seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: probePaths(of: draw))
	}

	/// The modules of `draw`: `App`, and beneath it `Houses` where that makes the tree (`isInLibrary`), each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		func type(_ name: String, attribute: String = "@Instantiable", isOnMainActor: Bool = false, isActor: Bool = false, conformances: String = "", _ members: [Member] = []) -> String {
			let members = draw.isReversed ? members.reversed() : members
			return """
			\(isOnMainActor ? "@MainActor\n" : "")\(attribute)
			public \(isActor ? "actor" : "final class") \(prefix)\(name): Instantiable\(conformances) {
			    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(members.map { "    \($0.attribute) public \(isActor ? "nonisolated(unsafe) " : "")let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		func built(_ label: String, _ type: String) -> Member {
			Member(attribute: "@Instantiated", label: label, type: type)
		}
		let serviceBuilder = "Instantiator<\(prefix)Service>"
		let screenBuilder = "Instantiator<\(prefix)Screen>"
		let builders = [built("serviceBuilder", serviceBuilder), built("screenBuilder", screenBuilder)]
		let arguments = (draw.isRenamed ? ["fulfilledByDependencyNamed: \"serviceBuilder\"", "ofType: \(serviceBuilder).self"] : [])
			+ (draw.isOnlyIfAvailable ? ["onlyIfAvailable: true"] : [])
		let taken = Member(
			attribute: "@Received" + (arguments.isEmpty ? "" : "(\(arguments.joined(separator: ", ")))"),
			label: draw.takenLabel,
			type: "\(serviceBuilder)\(draw.isOnlyIfAvailable ? "?" : "")",
		)
		let (held, child): (Member, [String]) = switch draw.taker {
		case .actor: (taken, [])
		case .sendableChild: (built("clerk", "\(prefix)Clerk"), [type("Clerk", conformances: ", @unchecked Sendable", [taken])])
		case .mainActorChild: (built("clerk", "\(prefix)Clerk"), [type("Clerk", isOnMainActor: true, [taken])])
		}
		let screen: [String] = switch draw.place {
		case .screenItself:
			[type("Screen", isActor: true, [held])]
		case .heldByScreen:
			[type("Screen", [built("cache", "\(prefix)Cache")]), type("Cache", isActor: true, [held])]
		case .heldDeeper:
			[type("Screen", [built("holder", "\(prefix)Holder")]), type("Holder", [built("cache", "\(prefix)Cache")]), type("Cache", isActor: true, [held])]
		}
		let ledger: [String] = switch draw.ledger {
		case .nothing: []
		case .sendable: [type("Ledger", conformances: ", Sendable")]
		case .notSendable: [type("Ledger")]
		}
		let service = type(
			"Service",
			isOnMainActor: draw.serviceIsOnMainActor,
			[Member(attribute: "@Received", label: "screenBuilder", type: screenBuilder)]
				+ (ledger.isEmpty ? [] : [Member(attribute: "@Received", label: "ledger", type: "\(prefix)Ledger")])
				+ (draw.hasBadge ? [built("badge", "any \(prefix)Badge")] : []),
		)
		let home = type(
			"Home",
			attribute: "@Instantiable(\(draw.isInLibrary ? "generateDependencyTree" : "isRoot"): true)",
			isOnMainActor: true,
			(ledger.isEmpty ? [] : [built("ledger", "\(prefix)Ledger")]) + [built("nook", "\(prefix)Nook")] + builders,
		)
		let tree = [home, type("Nook", isOnMainActor: draw.nookIsOnMainActor, builders), service] + screen + child + ledger
			+ (draw.hasBadge ? ["public protocol \(prefix)Badge: AnyObject, Sendable {}\n"] : [])
		func module(_ name: String, _ content: [String], dependencies: [String]) -> ModuleFixture {
			let imports = (dependencies + ["SafeDI"]).sorted().map { "import \($0)\n" }.joined()
			return ModuleFixture(name: name, packageName: "\(name.lowercased())package", swiftFileContentByFilePath: ["\(name).swift": ([imports] + content).joined(separator: "\n")], dependencies: dependencies, compilerSettings: VerificationCompilerSettings(swiftLanguageMode: draw.swiftLanguageMode))
		}
		guard draw.isInLibrary else {
			return [module("App", tree, dependencies: [])]
		}
		let root = type("Root", attribute: "@Instantiable(isRoot: true)", isOnMainActor: true, [built("home", "\(prefix)Home")])
		let pin = draw.hasBadge ? [type("Pin", attribute: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Badge).self])", conformances: ", \(prefix)Badge")] : []
		return [module("Houses", tree, dependencies: []), module("App", [root] + pin, dependencies: ["Houses"])]
	}

	/// The probe of `draw`’s graph.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		let actor = switch draw.place {
		case .screenItself: "screen"
		case .heldByScreen: "screen.cache"
		case .heldDeeper: "screen.holder.cache"
		}
		let clerk = switch draw.taker {
		case .actor: ""
		case .sendableChild, .mainActorChild: ".clerk"
		}
		let checks = (draw.ledger == .nothing ? [] : ["service.ledger === home.ledger"]) + (draw.hasBadge ? ["service.badge is \(prefix)Pin"] : [])
		let statements = [
			"let home = \(draw.isInLibrary ? "\(prefix)Root().home" : "\(prefix)Home()")",
			"var services = [\(prefix)Service]()",
			"var same = [Bool]()",
			"for opened in [home.screenBuilder, home.nook.screenBuilder] { var screen = opened.instantiate(); for _ in 0..<3 { let service = \(actor)\(clerk).\(draw.takenLabel)\(draw.isOnlyIfAvailable ? "!" : "").instantiate(); services.append(service); same += [\(checks.joined(separator: ", "))]; screen = service.screenBuilder.instantiate() } }",
			"return \"\\(same.count { $0 }) the same, \\(Set(services.map(ObjectIdentifier.init)).count) services\"",
		]
		return [
			GraphFuzzerTemplateDraw.ProbePath(
				name: "services",
				expression: "{ () -> String in MainActor.assumeIsolated { () -> String in \(statements.joined(separator: "; ")) } }()",
				expected: "\(6 * checks.count) the same, 6 services",
			),
		]
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}
}
