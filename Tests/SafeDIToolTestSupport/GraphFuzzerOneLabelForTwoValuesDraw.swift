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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of two library types that use one label for two different values, one
/// that a type builds and one that is forwarded: the shape of a fault where SafeDI confused the two, handed the type that
/// fills the outer place a silent `nil`, or wrote code that does not compile.
///
/// `Home`’s library type `House` holds a builder of `Core`’s library type `Panel`. One of the two builds a `token`, which
/// `App`’s `RealToken` fulfills, and a `logger`. The other is handed a `String` under the same label or under another one.
/// `RealToken` reads the `logger` beside it. A `Panel` may leave a place open, which `App`’s `RealPlug` fills, reading every
/// label SafeDI lets it read there (`placeRead`), and may open a `Panel` again with another `String`. Every type’s name
/// starts with `S<seed>_`, so that the comparator compiles many seeds’ graphs into one batch.
///
/// What each probe reads: whether `RealToken` holds the `logger` built beside it and `RealPlug` the one of its `Panel`, and
/// which `String` each `Panel` and its `RealPlug` hold. The draw states each answer itself, from the nearest declaration on the way.
///
/// The axes of the shape matrix the draw draws:
/// - Which of the two types is forwarded the `String`: drawn (`isForwardedBeneath`).
/// - Whether both labels are equal: drawn, equal more often (`hasEqualLabels`).
/// - How `House` holds the `Panel`, and how a `Panel` holds its place: drawn, plain or `Sendable`.
/// - A place left open by `Panel`: drawn (`placeForm`).
/// - A `Panel` that opens a `Panel` again: drawn where a `Panel` is forwarded the `String` (`opensPanelAgain`).
/// - `logger` built only if available: drawn (`isLoggerOptional`).
/// - Declaration order: drawn, each type’s properties as listed or in reverse.
/// - Integrations: both are drawn.
///
/// Cells not drawn, each with its reason:
/// - A type that reads the label both types use where the nearest declaration of it has another type: SafeDI refuses it.
/// - A `RealPlug` that reads what `placeRead` leaves out: SafeDI refuses it, and so does release 2.4.6. `House` cannot hand
///   on what it builds, since the caller of `House` supplies the builder of `RealPlug`; and a `Sendable` builder’s function
///   reads nothing `Panel` builds, nor a `String` whose label `House` declares too.
/// - Three library types above one another: `GraphFuzzerLibraryDraw` draws chains of them.
/// - A mock: it builds the library’s types itself and hands their places nothing.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
///
/// Cost: the ordinary suite judges 60 seeds (`SafeDIToolGraphFuzzerOneLabelForTwoValuesDrawTests`), with its other
/// tests in less than 50 s of processor time in a debug build.
enum GraphFuzzerOneLabelForTwoValuesDraw {
	/// "OneLabel" in ASCII.
	static let randomSeedMask: UInt64 = 0x4F6E654C6162656C

	/// Whether a builder can cross threads.
	enum BuilderForm: CaseIterable, Equatable {
		case plain
		case sendable
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// Whether `Panel` is forwarded the `String` and `House` builds the `token`, or the other way around.
		let isForwardedBeneath: Bool
		let hasEqualLabels: Bool
		/// How `House` holds the builder of `Panel`.
		let panelForm: BuilderForm
		/// How a `Panel` holds the place it leaves open, or `nil` for a `Panel` without one.
		let placeForm: BuilderForm?
		/// How a `Panel` holds a builder of a `Panel`, or `nil` for one that opens no other.
		let againForm: BuilderForm?
		let isLoggerOptional: Bool
		let isReversed: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// The value beside or above its place that `RealPlug` reads.
		enum PlaceRead: Equatable {
			case logger
			case forwardedString
		}

		/// What `RealPlug` can read, or `nil` where there is no `RealPlug` or SafeDI refuses each value.
		var placeRead: PlaceRead? {
			switch (placeForm, isForwardedBeneath) {
			case (.plain?, true): .forwardedString
			case (.sendable?, true): hasEqualLabels ? nil : .forwardedString
			case (.plain?, false): .logger
			case (.sendable?, false), (nil, _): nil
			}
		}

		/// What starts the name of each of the graph’s types.
		var typePrefix: String {
			"S\(seed)_"
		}

		/// The label of the forwarded `String`.
		var forwardedLabel: String {
			hasEqualLabels ? "token" : "ticket"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let isForwardedBeneath = random.percentChance(65)
		let hasEqualLabels = random.percentChance(75)
		let panelForm: BuilderForm = random.percentChance(65) ? .sendable : .plain
		let placeForm = random.percentChance(80) ? random.element(of: BuilderForm.allCases) : nil
		let opensPanelAgain = random.percentChance(40)
		let againForm = random.element(of: BuilderForm.allCases)
		return Draw(
			seed: seed,
			isForwardedBeneath: isForwardedBeneath,
			hasEqualLabels: hasEqualLabels,
			panelForm: panelForm,
			placeForm: placeForm,
			againForm: isForwardedBeneath && opensPanelAgain ? againForm : nil,
			isLoggerOptional: random.percentChance(50),
			isReversed: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template’s oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "one label for two values seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: probePaths(of: draw))
	}

	/// The modules of `draw`, each above those before it.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		func builder(of type: String, form: BuilderForm) -> String {
			let sendable = switch form {
			case .plain: ""
			case .sendable: "Sendable"
			}
			return "\(sendable)Instantiator<\(prefix)\(type)>"
		}
		func declaration(of type: String, isLibraryType: Bool = false, isRoot: Bool = false, conformingTo conformance: String? = nil, members: [Member] = []) -> String {
			let arguments = (isRoot ? ["isRoot: true"] : []) + (isLibraryType ? ["generateDependencyTree: true"] : [])
			return Self.declaration(
				of: prefix + type,
				macro: "@Instantiable" + (arguments.isEmpty ? "" : "(\(arguments.joined(separator: ", ")))"),
				conformances: conformance.map { ", \(prefix)\($0)" } ?? "",
				members: draw.isReversed ? members.reversed() : members,
			)
		}
		let forwarded = Member(attribute: "@Forwarded", label: draw.forwardedLabel, type: "String")
		let logger = Member(
			attribute: draw.isLoggerOptional ? "@Instantiated(onlyIfAvailable: true)" : "@Instantiated",
			label: "logger",
			type: "\(prefix)Logger\(draw.isLoggerOptional ? "?" : "")",
		)
		let built = [Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)RealToken\")", label: "token", type: "any \(prefix)TokenProviding"), logger]
		let place = draw.placeForm.map { form in
			let sendable = switch form {
			case .plain: ""
			case .sendable: "Sendable"
			}
			return Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)RealPlug\")", label: "plugBuilder", type: "\(sendable)ErasedInstantiator<(), any \(prefix)Plug>")
		}
		let again = draw.againForm.map { Member(attribute: "@Instantiated", label: "againBuilder", type: builder(of: "Panel", form: $0)) }
		let readsLogger = Member(attribute: "@Received(onlyIfAvailable: true)", label: "logger", type: "\(prefix)Logger?")
		let plugMembers: [Member] = switch draw.placeRead {
		case .logger?: [readsLogger]
		case .forwardedString?: [Member(attribute: "@Received(onlyIfAvailable: true)", label: draw.forwardedLabel, type: "String?")]
		case nil: []
		}
		let core = [
			"import SafeDI\n",
			["Plug", "TokenProviding"].map { "public protocol \(prefix)\($0): AnyObject, Sendable {}\n" }.joined(),
			declaration(of: "Logger"),
			declaration(of: "Panel", isLibraryType: true, members: (draw.isForwardedBeneath ? [forwarded] : built) + [place, again].compactMap(\.self)),
		]
		let home = [
			"import Core\nimport SafeDI\n",
			declaration(of: "House", isLibraryType: true, members: [Member(attribute: "@Instantiated", label: "panelBuilder", type: builder(of: "Panel", form: draw.panelForm))] + (draw.isForwardedBeneath ? built : [forwarded])),
		]
		let app = [
			"import Core\nimport Home\nimport SafeDI\n",
			declaration(of: "RealToken", conformingTo: "TokenProviding", members: [readsLogger]),
			declaration(of: "RealPlug", conformingTo: "Plug", members: plugMembers),
			declaration(of: "Root", isRoot: true, members: [
				draw.isForwardedBeneath
					? Member(attribute: "@Instantiated", label: "house", type: "\(prefix)House")
					: Member(attribute: "@Instantiated", label: "houseBuilder", type: "Instantiator<\(prefix)House>"),
			]),
		]
		return [
			("Core", core, []),
			("Home", home, ["Core"]),
			("App", app, ["Core", "Home"]),
		].map { name, declarations, dependencies in
			ModuleFixture(
				name: name,
				packageName: "town",
				swiftFileContentByFilePath: ["\(name).swift": declarations.joined(separator: "\n")],
				dependencies: dependencies,
			)
		}
	}

	/// The probes of `draw`’s graph: the `logger` of the types that fill places, and the `String` of each `Panel` and of the
	/// type that fills its place.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		let house = draw.isForwardedBeneath ? "\(prefix)Root().house" : "\(prefix)Root().houseBuilder.instantiate(\"outer\")"
		let panel = "house.panelBuilder.instantiate(\(draw.isForwardedBeneath ? "\"first\"" : ""))"
		let builder = draw.isForwardedBeneath ? "house" : "panel"
		func probe(_ name: String, _ value: String, expected: String) -> GraphFuzzerTemplateDraw.ProbePath {
			GraphFuzzerTemplateDraw.ProbePath(
				name: name,
				expression: "{ let house = \(house); let panel = \(panel); return \(value) }()",
				expected: expected,
			)
		}
		let token = [probe("token’s logger", "(\(builder).token as! \(prefix)RealToken).logger === \(builder).logger ? \"the logger beside it\" : \"another logger or none\"", expected: "the logger beside it")]
		let panels = [(name: "panel", path: "panel", text: "first")]
			+ (draw.againForm == nil ? [] : [
				(name: "panel opened again", path: "panel.againBuilder.instantiate(\"second\")", text: "second"),
				(name: "panel opened a third time", path: "panel.againBuilder.instantiate(\"second\").againBuilder.instantiate(\"third\")", text: "third"),
			])
		let plugs = panels.flatMap { name, path, text -> [GraphFuzzerTemplateDraw.ProbePath] in
			switch draw.placeRead {
			case .logger?:
				[probe("logger of the \(name)’s plug", "(\(path).plugBuilder.instantiate() as! \(prefix)RealPlug).logger === \(builder).logger ? \"the logger above it\" : \"another logger or none\"", expected: "the logger above it")]
			case .forwardedString?:
				[probe("text of the \(name)’s plug", "(\(path).plugBuilder.instantiate() as! \(prefix)RealPlug).\(draw.forwardedLabel) ?? \"none\"", expected: text)]
			case nil:
				[]
			}
		}
		return token + (draw.isForwardedBeneath ? panels.map { probe("text of the \($0.name)", "\($0.path).\(draw.forwardedLabel)", expected: $0.text) } : []) + plugs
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
