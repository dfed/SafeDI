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

/// The draw of an override that a test nests in another, in a mock whose types depend on each other in a loop: which rounds of
/// the loop it reaches. One graph is one mock.
///
/// `Home`, the mocked type, builds a `Service`. That builds a `Panel` in its builder, and a `Store`, whose `Screen` builds a
/// `Panel` of its own. Each `Panel` builds the next `Screen`, and a `Row`, which builds the `Service` again. The test sets
/// `isSet` of the `Panel` that `Service`’s builder builds, nested in the override of `Home`’s `Service`. No override describes
/// the `Panel` of `Screen`. In half of the graphs `Home` holds a second builder of `Service`, `Sendable` where the first is
/// plain and plain where it is `Sendable`, which enters the loop too. The probe reads `isSet` of every `Panel` on every way of up
/// to `mostPanelsOnWay` of them.
///
/// Which `Panel`s are set follows from the way. The one that `Service`’s builder builds is set in every round, as the
/// override names that builder, and in an application the builder builds the same thing however often a way comes to it. A
/// `Screen`’s first `Panel` is set as the nearest `Panel` above it is, and not set where there is none, and each later one as
/// that first one was. An application’s `Screen` never builds the `Panel` of `Service`’s builder, so there a mock hands the
/// value to more `Panel`s than an application does, as SafeDI 2.4.6 does.
///
/// SafeDI 2.4.6 doesn’t set every `Panel` of `Service`’s builder in most public mocks whose loop has a `@Sendable` function,
/// and in some internal ones, a few of them in one order of the properties alone.
///
/// Every type’s name starts with `N<seed>_`, so that the comparator compiles many seeds’ graphs into one batch, which
/// `GraphFuzzerNilMockArgumentsOracle` judges.
///
/// Cells not drawn, each with its reason:
/// - A closure in place of the override’s values: it stands at the same place and reaches the same rounds.
/// - A loop that builds a type both as itself and as a protocol: `SafeDIToolMockLoopRepeatedTypeReleasedValueTests` holds what
///   its rounds take.
/// - The mocked type inside the loop, or two mocks of one loop: `GraphFuzzerMockLoopEntryDraw` draws both.
/// - A name of the mocked type that sorts after the loop’s: `mock()` then has no entry for the nested override.
enum GraphFuzzerMockNestedOverrideInLoopDraw {
	/// "NestLoop" in ASCII.
	static let randomSeedMask: UInt64 = 0x4E6573744C6F6F70

	/// How many `Panel`s the longest way passes.
	static let mostPanelsOnWay = 3

	/// The property that builds a `Panel`, and how the way comes to it from the `Panel` before.
	enum Step: CaseIterable, Equatable {
		/// The builder of the `Service` beneath the `Panel`’s `Row`.
		case serviceBuilder
		/// The `Screen` of the `Store` of that `Service`.
		case screenOfStore
		/// The `Screen` that the `Panel` builds itself.
		case nextScreen
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// The builder of `Home`, which builds the loop.
		let serviceBuilderIsSendable: Bool
		let panelBuilderIsSendable: Bool
		let screenBuilderIsSendable: Bool
		let isPublic: Bool
		/// Whether each type’s properties are declared the other way round.
		let isReversed: Bool
		/// Whether `Home` builds a `Tag` that `Service` and `Screen` receive.
		let hasTag: Bool
		/// Whether `Service`, `Store` and `Row` have a default of their own too.
		let othersHaveDefaults: Bool
		/// Whether `Home` holds a second builder of `Service`, of the other kind than the first.
		let isEnteredTwice: Bool

		/// What starts the name of each of the graph’s types.
		var typePrefix: String {
			"N\(seed)_"
		}

		/// The ways the probe reads, each by the steps to its `Panel`s.
		var ways: [[Step]] {
			var ways = [[Step]]()
			var last: [[Step]] = [[.serviceBuilder], [.screenOfStore]]
			for _ in 1...mostPanelsOnWay {
				ways += last
				last = last.flatMap { way in Step.allCases.map { way + [$0] } }
			}
			return ways
		}

		/// Whether the last `Panel` of `way` is set.
		func isSet(at way: [Step]) -> Bool {
			var nearest: Bool?
			var panelOfScreen: Bool?
			for step in way {
				switch step {
				case .serviceBuilder:
					nearest = true
				case .screenOfStore, .nextScreen:
					panelOfScreen = panelOfScreen ?? nearest ?? false
					nearest = panelOfScreen
				}
			}
			return nearest == true
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		return Draw(
			seed: seed,
			serviceBuilderIsSendable: random.percentChance(40),
			panelBuilderIsSendable: random.percentChance(40),
			screenBuilderIsSendable: random.percentChance(50),
			isPublic: random.percentChance(40),
			isReversed: random.percentChance(50),
			hasTag: random.percentChance(50),
			othersHaveDefaults: random.percentChance(50),
			isEnteredTwice: random.percentChance(50),
		)
	}

	/// Every kind of the three builders, entered once and through both kinds of builder, in an internal and a public mock and
	/// both orders of the properties, with no `Tag` and no default beside the `Panel`’s: 64 draws.
	static var everyForm: [Draw] {
		(UInt64(0)..<64).map { form in
			func isChosen(_ bit: UInt64) -> Bool {
				form >> bit & 1 == 1
			}
			return Draw(
				seed: 1_000 + form,
				serviceBuilderIsSendable: isChosen(0),
				panelBuilderIsSendable: isChosen(1),
				screenBuilderIsSendable: isChosen(2),
				isPublic: isChosen(3),
				isReversed: isChosen(4),
				hasTag: false,
				othersHaveDefaults: false,
				isEnteredTwice: isChosen(5),
			)
		}
	}

	/// `App`, the one module of `draw`.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		func instantiated(_ label: String, _ type: String, isSendable: Bool? = nil) -> Property {
			let spelling = switch isSendable {
			case true:
				"SendableInstantiator<\(prefix)\(type)>"
			case false:
				"Instantiator<\(prefix)\(type)>"
			case nil:
				"\(prefix)\(type)"
			}
			return Property(attribute: "@Instantiated", label: label, type: spelling)
		}
		func declaration(of type: String, macro: String = "@Instantiable", defaultParameter: String? = nil, _ properties: [Property]) -> String {
			let properties = draw.isReversed ? properties.reversed() : properties
			let parameters = properties.map { "\($0.label): \($0.type)" } + (defaultParameter.map { [$0] } ?? [])
			return """
			\(macro)
			public final class \(prefix)\(type): Instantiable, @unchecked Sendable {
			    public init(\(parameters.joined(separator: ", "))) {
			\(properties.map { "        self.\($0.label) = \($0.label)\n" }.joined())\(type == "Panel" ? "        self.isSet = isSet\n" : "")    }

			\(properties.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())\(type == "Panel" ? "    public let isSet: Bool\n" : "")}

			"""
		}
		let received = draw.hasTag ? [Property(attribute: "@Received", label: "tag", type: "\(prefix)Tag")] : []
		let note = draw.othersHaveDefaults ? "note: String = \"\"" : nil
		let declarations = [
			declaration(of: "Home", macro: "@Instantiable(generateMock: \(draw.isPublic ? ".public" : "true"))", (draw.hasTag ? [instantiated("tag", "Tag")] : []) + [instantiated("serviceBuilder", "Service", isSendable: draw.serviceBuilderIsSendable)] + (draw.isEnteredTwice ? [instantiated("nextServiceBuilder", "Service", isSendable: !draw.serviceBuilderIsSendable)] : [])),
			declaration(of: "Service", defaultParameter: note, received + [instantiated("panelBuilder", "Panel", isSendable: draw.panelBuilderIsSendable), instantiated("store", "Store")]),
			declaration(of: "Store", defaultParameter: note, [instantiated("screenBuilder", "Screen", isSendable: draw.screenBuilderIsSendable)]),
			declaration(of: "Screen", received + [instantiated("panel", "Panel")]),
			declaration(of: "Panel", defaultParameter: "isSet: Bool = false", [instantiated("screenBuilder", "Screen", isSendable: draw.screenBuilderIsSendable), instantiated("row", "Row")]),
			declaration(of: "Row", defaultParameter: note, [instantiated("service", "Service")]),
			declaration(of: "Tag", []),
		]
		return [ModuleFixture(name: "App", packageName: "apppkg", swiftFileContentByFilePath: ["App.swift": "import SafeDI\n\n" + declarations.joined(separator: "\n")])]
	}

	/// The probe of `draw`’s graph, which sets `isSet` and reads the `Panel` at the end of every way.
	static func probePaths(of draw: Draw) -> [GraphFuzzerNilMockArgumentsDraw.ProbePath] {
		let panels = draw.ways.map { way in
			way.enumerated().reduce("home.serviceBuilder.instantiate()") { path, step in
				let service = step.offset == 0 ? path : "\(path).row.service"
				return switch step.element {
				case .serviceBuilder:
					"\(service).panelBuilder.instantiate()"
				case .screenOfStore:
					"\(service).store.screenBuilder.instantiate().panel"
				case .nextScreen:
					"\(path).screenBuilder.instantiate().panel"
				}
			}
		}
		return [
			.init(
				name: "panels",
				expression: "{ () -> String in let home = \(draw.typePrefix)Home.mock(safeDIOverrides: .init(serviceBuilder: .init(panelBuilder: .init(isSet: true)))); let panels: [\(draw.typePrefix)Panel] = [\(panels.joined(separator: ", "))]; return panels.map { $0.isSet ? \"set\" : \"own\" }.joined(separator: \" \") }()",
				expected: draw.ways.map { draw.isSet(at: $0) ? "set" : "own" }.joined(separator: " "),
			),
		]
	}

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerNilMockArgumentsOracle.Graph {
		.init(name: "mock nested override in loop seed \(draw.seed)", modules: modules(of: draw), probePaths: probePaths(of: draw))
	}

	// MARK: Private

	private struct Property {
		let attribute: String
		let label: String
		let type: String
	}
}
