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

/// The draw of a mock whose dependency loop builds an actor. `Root` builds `Cache` through a builder. `Cache` holds a
/// `SendableInstantiator` of `Feed`, which builds itself again, and a `Banner`, which holds the actor `Router`, through which
/// the loop comes back to `Cache`: by a builder of the actor's own, or by one of a `Table` that the actor holds. Now and then
/// `Banner` also builds `Helper`, an extension whose `instantiate()` and `mock()` declare a default each. In half the graphs
/// `Root` also builds the actor `Watch`, whose plain builder makes a `Porch`, which builds `Gate`, and `Gate` and `Post`
/// build each other: a loop that an actor opens through a type in no loop.
///
/// The probes walk three rounds of the loop and read the mark of each round's `Feed`, that of the `Feed` it builds, the
/// default that `Helper` was built with, and that of the first two rounds of `Gate`. The first sets nothing, the second
/// overrides `Feed` in `Cache`'s configuration, which every round must hold. SafeDI 2.4.6 reads the same in every graph drawn
/// that it compiles: Swift refuses its internal mock of a `Root` that builds a `Watch`.
///
/// Which call of the loop the overrides leave out, and so which type's configuration has to be `Sendable`, follows the order
/// of the types' names. So each of the five types gets a letter in front of its name, and `Cache` the last one in half the
/// graphs. Every name starts with `J<seed>_`, so that the comparator compiles many seeds' graphs into one batch, which
/// `GraphFuzzerNilMockArgumentsOracle` judges. The draw takes a stream of its own (`randomSeedMask`), so no corpus graph
/// changes with it.
///
/// The axes of the shape matrix the draw draws, beside those that `Draw` lists:
/// - A receive only if available: drawn, `Banner`'s of the `Hint` that `Cache` builds (seeds 0, 1 and 7).
///
/// Cells not drawn, each with its reason:
/// - Declaration order: each type's order is drawn as written or reversed (`isReversed`), not every permutation.
/// - A plain `Instantiator` that the actor itself holds: a probe reads the actor's property without `await`, which Swift
///   refuses for a type that isn't `Sendable`.
/// - A `Feed` held through a plain `Instantiator`: no configuration of the loop is `Sendable` then.
/// - Two parents outside the loop: `Cache` and `Feed` have two each, one of them in the loop, and the types past the actor
///   one, as in the graphs that failed.
/// - A value that nothing builds, handed to the actor: `GraphFuzzerValueForActorInMockLoopDraw`
///   draws it.
/// - The integrations apart: both write the mocks of a single module alike.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerActorInMockLoopDraw {
	/// "ActrLoop" in ASCII.
	static let randomSeedMask: UInt64 = 0x416374724C6F6F70

	/// How the loop comes back from the actor to `Cache`.
	enum WayBack: CaseIterable, Equatable {
		case sendableBuilderOfActor
		case builderOfTable
		case sendableBuilderOfTable
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let wayBack: WayBack
		let buildsHelper: Bool
		let rootMockIsPublic: Bool
		/// The letters in front of the names of `Cache`, `Feed`, `Banner`, `Router` and `Table`.
		let letters: [String]
		/// Whether every type declares its properties in reverse.
		let isReversed: Bool
		/// Whether `Cache` also builds a `Hint`, which `Banner` receives only if available.
		let bannerReadsHint: Bool
		/// Whether `Root` also builds a `Watch`, an actor that opens a loop of its own through a `Porch`.
		let rootBuildsWatch: Bool

		var typePrefix: String {
			"J\(seed)_"
		}

		var cache: String {
			"\(typePrefix)\(letters[0])Cache"
		}

		var feed: String {
			"\(typePrefix)\(letters[1])Feed"
		}

		var banner: String {
			"\(typePrefix)\(letters[2])Banner"
		}

		var router: String {
			"\(typePrefix)\(letters[3])Router"
		}

		var table: String {
			"\(typePrefix)\(letters[4])Table"
		}

		/// Whether the actor holds a `Table`, which makes the loop's next round.
		var hasTable: Bool {
			switch wayBack {
			case .sendableBuilderOfActor: false
			case .builderOfTable, .sendableBuilderOfTable: true
			}
		}

		/// The type of the property that makes the loop's next round.
		var typeOfWayBack: String {
			switch wayBack {
			case .builderOfTable: "Instantiator<\(cache)>"
			case .sendableBuilderOfActor, .sendableBuilderOfTable: "SendableInstantiator<\(cache)>"
			}
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		var remaining = ["A", "B", "C", "D", "E"]
		var letters = [String]()
		if random.percentChance(50) {
			letters.append(remaining.removeLast())
		}
		while !remaining.isEmpty {
			letters.append(remaining.remove(at: random.integer(in: 0...(remaining.count - 1))))
		}
		return Draw(
			seed: seed,
			wayBack: random.element(of: WayBack.allCases),
			buildsHelper: random.percentChance(50),
			rootMockIsPublic: random.percentChance(50),
			letters: letters,
			isReversed: random.percentChance(50),
			bannerReadsHint: random.percentChance(50),
			rootBuildsWatch: random.percentChance(50),
		)
	}

	/// The only module of `draw`.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		func type(_ name: String, attribute: String = "@Instantiable", isActor: Bool = false, receivedOnlyIfAvailable: String? = nil, _ properties: [(label: String, type: String)]) -> String {
			let properties = draw.isReversed ? properties.reversed() : properties
			return """
			\(attribute)
			public \(isActor ? "actor" : "final class") \(name): Instantiable\(isActor ? "" : ", @unchecked Sendable") {
			    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(properties.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
			    }

			\(properties.map { "    \($0.label == receivedOnlyIfAvailable ? "@Received(onlyIfAvailable: true)" : "@Instantiated") public \(isActor ? "nonisolated " : "")let \($0.label): \($0.type)" }.joined(separator: "\n"))
			}

			"""
		}
		let wayBack = (label: "cacheBuilder", type: draw.typeOfWayBack)
		var declarations = [
			type("\(prefix)Root", attribute: "@Instantiable(generateMock: \(draw.rootMockIsPublic ? ".public" : "true"))", [("cacheBuilder", "Instantiator<\(draw.cache)>")] + (draw.rootBuildsWatch ? [("watch", "\(prefix)Watch")] : [])),
			type(draw.cache, [("feedBuilder", "SendableInstantiator<\(draw.feed)>"), ("banner", draw.banner)] + (draw.bannerReadsHint ? [("hint", "\(prefix)Hint")] : [])),
			"""
			@Instantiable
			public final class \(draw.feed): Instantiable, @unchecked Sendable {
			    public init(feedBuilder: Instantiator<\(draw.feed)>) {
			        self.feedBuilder = feedBuilder
			        mark = "own"
			    }

			    public init(feedBuilder: Instantiator<\(draw.feed)>, mark: String) {
			        self.feedBuilder = feedBuilder
			        self.mark = mark
			    }

			    @Instantiated public let feedBuilder: Instantiator<\(draw.feed)>
			    public let mark: String
			}

			""",
			type(draw.banner, receivedOnlyIfAvailable: "hint", [("router", draw.router)] + (draw.buildsHelper ? [("helper", "\(prefix)Helper")] : []) + (draw.bannerReadsHint ? [("hint", "\(prefix)Hint?")] : [])),
			type(draw.router, isActor: true, [draw.hasTable ? ("table", draw.table) : wayBack]),
		]
		if draw.hasTable {
			declarations.append(type(draw.table, [wayBack]))
		}
		if draw.rootBuildsWatch {
			declarations += [
				// A probe can't read what isn't `Sendable` from an actor, so the actor hands its builder to a `Step`.
				"""
				public final class \(prefix)Step: @unchecked Sendable {
				    public init(_ builder: Instantiator<\(prefix)Porch>) {
				        self.builder = builder
				    }

				    public let builder: Instantiator<\(prefix)Porch>
				}

				@Instantiable
				public actor \(prefix)Watch: Instantiable {
				    public init(porchBuilder: Instantiator<\(prefix)Porch>) {
				        self.porchBuilder = porchBuilder
				        step = \(prefix)Step(porchBuilder)
				    }

				    @Instantiated public let porchBuilder: Instantiator<\(prefix)Porch>
				    public nonisolated let step: \(prefix)Step
				}

				""",
				type("\(prefix)Porch", [("gate", "\(prefix)Gate")]),
				"""
				@Instantiable
				public final class \(prefix)Gate: Instantiable, @unchecked Sendable {
				    public init(postBuilder: Instantiator<\(prefix)Post>, bars: Int = 7) {
				        self.postBuilder = postBuilder
				        self.bars = bars
				    }

				    @Instantiated public let postBuilder: Instantiator<\(prefix)Post>
				    public let bars: Int
				}

				""",
				type("\(prefix)Post", [("gateBuilder", "Instantiator<\(prefix)Gate>")]),
			]
		}
		if draw.bannerReadsHint {
			declarations.append(type("\(prefix)Hint", []))
		}
		if draw.buildsHelper {
			declarations.append("""
			open class \(prefix)HelperBase {
			    public init() {}
			}

			public final class \(prefix)Helper: \(prefix)HelperBase {
			    public init(tries: Int) {
			        self.tries = tries
			    }

			    public let tries: Int
			}

			@Instantiable(fulfillingAdditionalTypes: [\(prefix)HelperBase.self])
			extension \(prefix)Helper: Instantiable {
			    public static func instantiate(tries: Int = 3) -> \(prefix)Helper {
			        \(prefix)Helper(tries: tries)
			    }

			    public static func mock(tries: Int = 5) -> \(prefix)HelperBase {
			        \(prefix)Helper(tries: tries)
			    }
			}

			""")
		}
		return [
			ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": "import SafeDI\n\n" + declarations.joined(separator: "\n")]),
		]
	}

	/// The probes of `draw`'s graph.
	static func probePaths(of draw: Draw) -> [GraphFuzzerNilMockArgumentsDraw.ProbePath] {
		let rounds = 0..<3
		func statements(ofRound round: Int) -> [String] {
			let holder = round == 0 ? "root" : "cache\(round - 1).banner.router\(draw.hasTable ? ".table" : "")"
			var words = ["feed\(round).mark", "feed\(round).feedBuilder.instantiate().mark"]
			if draw.buildsHelper {
				words.append("String(cache\(round).banner.helper.tries)")
			}
			if draw.bannerReadsHint {
				words.append("(cache\(round).banner.hint === cache\(round).hint ? \"hint\" : \"other\")")
			}
			if draw.rootBuildsWatch {
				words += ["String(gate\(round).bars)", "String(gate\(round).postBuilder.instantiate().gateBuilder.instantiate().bars)"]
			}
			return [
				"let cache\(round) = \(holder).cacheBuilder.instantiate()",
				"let feed\(round) = cache\(round).feedBuilder.instantiate()",
			] + (draw.rootBuildsWatch ? ["let gate\(round) = root.watch.step.builder.instantiate().gate"] : []) + [
				"let word\(round): String = [\(words.joined(separator: ", "))].joined(separator: \" \")",
			]
		}
		func probe(_ name: String, arguments: String, mark: String) -> GraphFuzzerNilMockArgumentsDraw.ProbePath {
			let statements = ["let root = \(draw.typePrefix)Root.mock(\(arguments))"] + rounds.flatMap { statements(ofRound: $0) }
			let word = "\(mark) \(mark)" + (draw.buildsHelper ? " 5" : "") + (draw.bannerReadsHint ? " hint" : "") + (draw.rootBuildsWatch ? " 7 7" : "")
			return .init(
				name: name,
				expression: "{ () -> String in \(statements.joined(separator: "; ")); return [\(rounds.map { "word\($0)" }.joined(separator: ", "))].joined(separator: \" \") }()",
				expected: rounds.map { _ in word }.joined(separator: " "),
			)
		}
		return [
			probe("nothing set", arguments: "", mark: "own"),
			probe("override", arguments: "safeDIOverrides: .init(cacheBuilder: .init(feedBuilder: .init { \(draw.feed)(feedBuilder: $0, mark: \"set\") }))", mark: "set"),
		]
	}

	static func graph(of draw: Draw) -> GraphFuzzerNilMockArgumentsOracle.Graph {
		.init(name: "actor in a mock's loop, seed \(draw.seed)", modules: modules(of: draw), probePaths: probePaths(of: draw))
	}
}
