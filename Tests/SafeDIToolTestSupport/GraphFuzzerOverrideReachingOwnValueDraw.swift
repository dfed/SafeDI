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

/// The draw of a value that a test sets in `mock()`’s overrides, whose label a type beneath instantiates for itself too: every
/// type that instantiates the value holds one, and none of them is left with `nil`.
///
/// `Screen`, the mocked type, builds `Room`, on its own or through `Floor`. One of the types above `Room` (`Holder`) and `Room`
/// each instantiate `badge: any Badge`, the upper one only if available, and `Sign`, which `Room` builds, receives `Room`’s. No
/// type of the mock’s module builds a `Badge`. In half the graphs `Room` opens the type beneath `Screen` again, so that the walk
/// goes three rounds around a loop.
///
/// What each type should hold is what an app gives it. So the graph holds that app too: `Start` builds the same types beside a
/// `Medal`, which builds the `Badge`. The app makes a `Badge` for each type that instantiates one, and a `Sign` gets its
/// `Room`’s. The mock hands out the one that the test set in their place, and that is the one difference between the two.
///
/// Every type’s name starts with `W<seed>_`, so that the comparator compiles many seeds’ graphs into one batch, which
/// `GraphFuzzerNilMockArgumentsOracle` judges. The draw takes a stream of its own, so no corpus graph changes with it.
///
/// Cells not drawn, each with its reason:
/// - An override whose value would have to pass a `@Sendable` function of a loop, two of them in a row, or one that a type
///   beneath the mocked one opens: SafeDI hands no value on there that nothing builds, the same as 2.4.6, and
///   `GraphFuzzerSetOptionalMockValueDraw` holds which types stay without it.
/// - A public mock: a caller hands it a builder of such a value, which `SafeDIToolPublicMockReleasedValueTests` holds.
/// - A `Badge` that isn’t `Sendable`: Swift 6 refuses its capture in a `Sendable` builder, in the app and in the mock.
/// - Declaration order: each type’s order is drawn as written or reversed, not every permutation, since no type here has more
///   than three properties.
enum GraphFuzzerOverrideReachingOwnValueDraw {
	/// "OwnValue" in ASCII.
	static let randomSeedMask: UInt64 = 0x4F776E56616C7565

	/// How a type builds the one beneath it.
	enum Edge: String, CaseIterable, Equatable {
		case value
		case instantiator
		case sendableInstantiator
		case lazy
		case sendableLazy

		func spelling(of type: String) -> String {
			switch self {
			case .value:
				type
			case .instantiator:
				"Instantiator<\(type)>"
			case .sendableInstantiator:
				"SendableInstantiator<\(type)>"
			case .lazy:
				"LazilyInstantiated<\(type)>"
			case .sendableLazy:
				"SendableLazilyInstantiated<\(type)>"
			}
		}

		var isSendable: Bool {
			switch self {
			case .value, .instantiator, .lazy:
				false
			case .sendableInstantiator, .sendableLazy:
				true
			}
		}

		/// This edge without a `@Sendable` function.
		var withoutSendableFunction: Edge {
			switch self {
			case .value, .instantiator, .lazy:
				self
			case .sendableInstantiator:
				.instantiator
			case .sendableLazy:
				.lazy
			}
		}

		/// The step a walk takes across this edge, after the property’s label.
		var step: String {
			switch self {
			case .value:
				""
			case .instantiator, .sendableInstantiator:
				".instantiate()"
			case .lazy, .sendableLazy:
				".instance"
			}
		}
	}

	/// The type above `Room` that instantiates `badge` too.
	enum Holder: String, CaseIterable, Equatable {
		/// `Screen` holds one, and builds `Room`.
		case mockedTypeDirectlyAbove
		/// `Screen` holds one, and builds `Floor`, which builds `Room`.
		case mockedTypeTwoLevelsAbove
		/// `Floor` holds one, and `Screen`, which builds it, has none.
		case typeBeneathMockedType

		var hasFloor: Bool {
			switch self {
			case .mockedTypeDirectlyAbove:
				false
			case .mockedTypeTwoLevelsAbove, .typeBeneathMockedType:
				true
			}
		}

		var isMockedType: Bool {
			switch self {
			case .mockedTypeDirectlyAbove, .mockedTypeTwoLevelsAbove:
				true
			case .typeBeneathMockedType:
				false
			}
		}
	}

	/// Where the mocked types are declared.
	enum Placement: String, CaseIterable, Equatable {
		/// In the app’s module, whose production types are declared a second time beside the `Medal`: with a `Medal` in reach
		/// the mock would build one itself.
		case app
		/// In `Kit`, which the app’s own tree builds in full.
		case kit
		/// In `Kit`, where `Screen` has a dependency tree of its own, and the app fills its places with the `Medal`.
		case kitWithOwnTree
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let holder: Holder
		let placement: Placement
		/// How `Screen` builds the type beneath it.
		let upperEdge: Edge
		/// How `Floor` builds `Room`, where there is a `Floor`.
		let lowerEdge: Edge
		/// How `Room` builds `Sign`.
		let signEdge: Edge
		/// How `Room` opens the type beneath `Screen` again, or `nil` without a loop.
		let loopEdge: Edge?
		/// Whether `Room` needs a `Badge`: `mock()` then takes one for it beside the override.
		let isRequired: Bool
		let isReversed: Bool
		let integration: MultiModuleIntegration

		var typePrefix: String {
			"W\(seed)_"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let holder = random.element(of: Holder.allCases)
		let loopEdge: Edge? = random.percentChance(40) ? random.element(of: [.instantiator, .sendableInstantiator]) : nil
		let isRequired = random.percentChance(25)
		let upperEdge = random.element(of: Edge.allCases)
		let lowerEdge = random.element(of: Edge.allCases)
		let signEdge = random.element(of: Edge.allCases)
		// The override’s value passes one `@Sendable` function, which the mocked type that holds it opens, outside a loop.
		let upperIsPlain = !holder.isMockedType || (!isRequired && loopEdge != nil)
		let lowerIsPlain = !isRequired || (!holder.isMockedType && loopEdge != nil)
		let signIsPlain = !isRequired && !upperIsPlain && upperEdge.isSendable
		return Draw(
			seed: seed,
			holder: holder,
			placement: random.element(of: Placement.allCases),
			upperEdge: upperIsPlain ? upperEdge.withoutSendableFunction : upperEdge,
			lowerEdge: lowerIsPlain ? lowerEdge.withoutSendableFunction : lowerEdge,
			signEdge: signIsPlain ? signEdge.withoutSendableFunction : signEdge,
			loopEdge: upperIsPlain ? loopEdge?.withoutSendableFunction : loopEdge,
			isRequired: isRequired,
			isReversed: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The modules of `draw`: `App`, and in most `Kit`, which it depends on, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		func module(_ name: String, dependencies: [String] = [], _ declarations: [String]) -> ModuleFixture {
			let imports = (["SafeDI"] + dependencies).map { "import \($0)\n" }.joined()
			return ModuleFixture(
				name: name,
				packageName: "\(name.lowercased())pkg",
				swiftFileContentByFilePath: ["\(name).swift": imports + "\n" + declarations.joined(separator: "\n")],
				dependencies: dependencies,
				activeCompilationConditions: ["DEBUG"],
			)
		}
		let mocked = treeDeclarations(of: draw, typePrefix: draw.typePrefix, isMocked: true)
		let start = startDeclarations(of: draw)
		return switch draw.placement {
		case .app:
			[module("App", mocked + treeDeclarations(of: draw, typePrefix: productionTypePrefix(of: draw), isMocked: false) + start)]
		case .kit, .kitWithOwnTree:
			[module("Kit", mocked), module("App", dependencies: ["Kit"], start)]
		}
	}

	/// The probes of `draw`’s graph: what the app’s types hold, what the mock’s do, and whether the same ones hold a `Badge`.
	static func probePaths(of draw: Draw) -> [GraphFuzzerNilMockArgumentsDraw.ProbePath] {
		let prefix = draw.typePrefix
		let production = "\(productionTypePrefix(of: draw))badges(of: \(prefix)Start().screen)"
		let mock = "\(prefix)badges(of: \(prefix)mockedScreen(set: set, given: given))"
		let badges = "let set = \(prefix)Spare(), given = \(prefix)Spare()"
		// Each round reads `Floor`’s `Badge` where it holds one, then `Room`’s and `Sign`’s.
		let rounds = draw.loopEdge == nil ? 1 : 3
		var madeByApp = draw.holder.isMockedType ? ["1"] : []
		var made = madeByApp.count
		for _ in 0..<rounds {
			if !draw.holder.isMockedType {
				made += 1
				madeByApp.append("\(made)")
			}
			made += 1
			madeByApp += ["\(made)", "\(made)"]
		}
		let ofRoom = draw.isRequired ? "given" : "set"
		let ofRound = (draw.holder.isMockedType ? [] : ["set"]) + [ofRoom, ofRoom]
		let handedByMock = (draw.holder.isMockedType ? ["set"] : []) + Array(repeating: ofRound, count: rounds).flatMap(\.self)
		return [
			.init(
				name: "production",
				expression: "{ () -> String in var made = [any \(productionTypePrefix(of: draw))Badge](); return \(production).map { badge in guard let badge else { return \"nil\" }; if let index = made.firstIndex(where: { $0 === badge }) { return \"\\(index + 1)\" } else { made.append(badge); return \"\\(made.count)\" } }.joined(separator: \" \") }()",
				expected: madeByApp.joined(separator: " "),
			),
			.init(
				name: "mock",
				expression: "{ () -> String in \(badges); return \(mock).map { $0 == nil ? \"nil\" : $0 === set ? \"set\" : $0 === given ? \"given\" : \"another\" }.joined(separator: \" \") }()",
				expected: handedByMock.joined(separator: " "),
			),
			.init(
				name: "mockAgainstProduction",
				expression: "{ () -> String in \(badges); let mock = \(mock).map { $0 == nil ? \"nil\" : \"badge\" }, production = \(production).map { $0 == nil ? \"nil\" : \"badge\" }; return mock == production ? \"alike\" : \"mock \\(mock.joined(separator: \" \")), production \\(production.joined(separator: \" \"))\" }()",
				expected: "alike",
			),
		]
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerNilMockArgumentsOracle.Graph {
		.init(name: "override reaching own value seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: probePaths(of: draw))
	}

	// MARK: Private

	private struct Property {
		let attribute: String
		let label: String
		let type: String
	}

	/// The prefix of the types that `Start` builds.
	private static func productionTypePrefix(of draw: Draw) -> String {
		switch draw.placement {
		case .app:
			"\(draw.typePrefix)Production"
		case .kit, .kitWithOwnTree:
			draw.typePrefix
		}
	}

	/// `Screen` and the types beneath it, and the walk that reads each one’s `badge`; for the mocked ones also `Badge`, a
	/// `Spare` for a test to pass, and the call of `mock()`.
	private static func treeDeclarations(of draw: Draw, typePrefix: String, isMocked: Bool) -> [String] {
		let badge = "\(typePrefix)Badge"
		func type(_ name: String, arguments: [String] = [], _ properties: [Property]) -> String {
			declaration(of: typePrefix + name, arguments: arguments, draw.isReversed ? properties.reversed() : properties)
		}
		func built(_ label: String, _ name: String, _ edge: Edge) -> Property {
			Property(attribute: "@Instantiated", label: label, type: edge.spelling(of: typePrefix + name))
		}
		let badgeOfHolder = Property(attribute: "@Instantiated(onlyIfAvailable: true)", label: "badge", type: "(any \(badge))?")
		let second = draw.holder.hasFloor ? "Floor" : "Room"
		let secondLabel = second.lowercased()
		var screenArguments = isMocked ? ["generateMock: true"] : []
		switch draw.placement {
		case .app, .kit:
			break
		case .kitWithOwnTree:
			screenArguments.insert("generateDependencyTree: true", at: 0)
		}
		var declarations = ["public protocol \(badge): AnyObject, Sendable {}\n"]
		if isMocked {
			let (badgeArgument, override) = mockArgumentNames(of: draw)
			declarations += [
				"public final class \(typePrefix)Spare: \(badge) { public init() {} }\n",
				"""
				#if DEBUG
				public func \(typePrefix)mockedScreen(set: any \(badge), given: any \(badge)) -> \(typePrefix)Screen {
				    .mock(\(badgeArgument.map { "\($0), " } ?? "")safeDIOverrides: .init(\(override): set))
				}
				#endif

				""",
			]
		}
		declarations.append(type("Screen", arguments: screenArguments, [built(secondLabel, second, draw.upperEdge)] + (draw.holder.isMockedType ? [badgeOfHolder] : [])))
		if draw.holder.hasFloor {
			declarations.append(type("Floor", [built("room", "Room", draw.lowerEdge)] + (draw.holder.isMockedType ? [] : [badgeOfHolder])))
		}
		declarations.append(type("Room", [
			draw.isRequired ? Property(attribute: "@Instantiated", label: "badge", type: "any \(badge)") : badgeOfHolder,
			built("sign", "Sign", draw.signEdge),
		] + (draw.loopEdge.map { [built("again", second, $0)] } ?? [])))
		declarations.append(type("Sign", [
			draw.isRequired ? Property(attribute: "@Received", label: "badge", type: "any \(badge)") : Property(attribute: "@Received(onlyIfAvailable: true)", label: "badge", type: "(any \(badge))?"),
		]))
		// Reads `Floor` where there is one, then `Room` and its `Sign`.
		let round = (draw.holder.hasFloor ? (draw.holder.isMockedType ? [] : ["badges.append(second.badge)"]) + ["let room = second.room\(draw.lowerEdge.step)"] : ["let room = second"])
			+ ["badges += [room.badge, room.sign\(draw.signEdge.step).badge]"]
		var walk = (draw.holder.isMockedType ? ["badges.append(screen.badge)"] : []) + ["\(draw.loopEdge == nil ? "let" : "var") second = screen.\(secondLabel)\(draw.upperEdge.step)"]
		if let loopEdge = draw.loopEdge {
			walk += ["for _ in 0..<3 {"] + (round + ["second = room.again\(loopEdge.step)"]).map { "    " + $0 } + ["}"]
		} else {
			walk += round
		}
		declarations.append("""
		public func \(typePrefix)badges(of screen: \(typePrefix)Screen) -> [(any \(badge))?] {
		    var badges = [(any \(badge))?]()
		\(walk.map { "    " + $0 }.joined(separator: "\n"))
		    return badges
		}

		""")
		return declarations
	}

	/// The argument that hands `mock()` the `Badge` `Room` needs, or `nil` where `Room` needs none, and the override’s name.
	private static func mockArgumentNames(of draw: Draw) -> (badgeArgument: String?, override: String) {
		guard draw.isRequired else { return (nil, "badge") }
		switch draw.placement {
		case .app, .kit:
			// Of the two values named `badge`, the one further from the mocked type is named after its type as well.
			let longName = "badge_\(draw.typePrefix)Badge"
			return draw.holder.isMockedType ? ("badge: given", longName) : ("\(longName): given", "badge")
		case .kitWithOwnTree:
			// The mock takes a builder of what `Screen`’s own tree leaves open.
			let isBuiltInSendableFunction = draw.upperEdge.isSendable || (draw.holder.hasFloor && draw.lowerEdge.isSendable) || draw.loopEdge?.isSendable == true
			return ("w\(draw.seed)_Badge\(isBuiltInSendableFunction ? "Sendable" : "")Builder: { given }", "badge")
		}
	}

	/// `Start`, the app’s root, and the `Medal` that builds each `Badge` beneath it.
	private static func startDeclarations(of draw: Draw) -> [String] {
		let productionPrefix = productionTypePrefix(of: draw)
		return [
			declaration(of: "\(draw.typePrefix)Start", arguments: ["isRoot: true"], [Property(attribute: "@Instantiated", label: "screen", type: "\(productionPrefix)Screen")]),
			declaration(of: "\(draw.typePrefix)Medal", arguments: ["fulfillingAdditionalTypes: [(any \(productionPrefix)Badge).self]"], conformances: ", \(productionPrefix)Badge", []),
		]
	}

	private static func declaration(of name: String, arguments: [String], conformances: String = "", _ properties: [Property]) -> String {
		"""
		@Instantiable\(arguments.isEmpty ? "" : "(\(arguments.joined(separator: ", ")))")
		public final class \(name): Instantiable\(conformances), @unchecked Sendable {
		    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(properties.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
		    }

		\(properties.map { "    \($0.attribute) public let \($0.label): \($0.type)" }.joined(separator: "\n"))
		}

		"""
	}
}
