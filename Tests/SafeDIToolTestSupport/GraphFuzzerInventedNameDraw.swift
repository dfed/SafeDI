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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of an app and a library whose property is labelled like a name the
/// generated code invents for a parameter or a captured value (`InventedName`), the shape of a fault where the closure that
/// a library type's place calls named the place's values `values` or `values_<label>`: a value from above under such a
/// label was hidden, so the app's type silently got the place's own value, or the code did not compile.
///
/// The seam `Lib` builds a `Holder`, once or twice (`holderIsBuiltTwice`), whose properties `hole` and `second` only the app
/// can build: `Fill` and `OtherFill`. `Holder` builds a `Token` under `token`, and as many other values as `valueCount` says,
/// which `Fill` and `OtherFill` receive. One property of the library takes the drawn label (`labelled`), and `Fill` receives
/// it where it is a value. Every type's name starts with `S<seed>_`, so that the comparator compiles many seeds' graphs into
/// one batch.
///
/// In the other graphs (`mock`) `Screen`, whose mock is generated, holds a `Token` under the drawn label, which it builds or
/// receives from `Home`, and builds a `Row` that receives it and, in a loop, builds `Screen` again. A mock's code invents
/// names of its own (`inventedMockNames`) where a loop enters a type again.
///
/// From seed 140 on (`firstLoopSeed`), a graph is of one module's production code (`Loop`): `Root` declares a `Token` under
/// the drawn label and holds a builder of `Screen`, whose `Row` reads the label and builds `Screen` again. A loop's functions
/// take the values they hand from round to round as parameters, whose names a label can equal.
///
/// From seed 200 on (`firstMiddleLibrarySeed`), a library stands between the two (`MiddleLibrary`): `Middle` fills the place
/// that `Feature`’s `Screen` holds in an instantiator with `Service`, which takes a value under the drawn label and leaves a
/// place of its own to the app. The closure `Middle`’s code hands `Screen` captures the builder of the app’s place beside
/// that value, so a value labeled `up_builder` hid the builder where that was its only name.
///
/// What each probe reads: in a library's graph, that `Fill` and `OtherFill` hold the `Token` and the first and last other
/// value of their own `Holder`, and that `Fill` holds, under the drawn label, the value the library declares there; in a
/// mock's, that `Row` holds its own `Screen`'s `Token` in each round, and which closure made it where the mock is given one;
/// in a loop's, that `Row` and `Badge` hold the `Token` of the nearest type that declares the label, in three rounds; with a
/// library between, that `Service` holds the labelled `Token` that `Middle` declares, and so does `Gadget`, the app's type at
/// its place, where it receives it.
///
/// The axes of the shape matrix the draw draws:
/// - A production root above a library, and a mock: drawn. In a mock: a loop or none, a value the mocked type builds or
///   receives, and one whose initializer has a default value, which a function named after the label builds, or none.
/// - The label: each in turn, the names a level's closure, a shared level's function and a function's parameter for a value
///   from above can take, beside a `token` that the place holds, and a mock's. `values`, `values_token` and `entered` have
///   more turns.
/// - What has the label: drawn (`Labelled`), a value above the place that the place's type receives or doesn't, a value of
///   the place's type, a value it is forwarded, the property that leads to the place, and the place.
/// - How many values the place hands over: drawn, few, which are parameters, or many, which are fields of one struct.
/// - Declaration order: drawn, each type's properties as listed or reversed.
/// - Integrations: both are drawn.
/// - Two callers of one function: drawn (`holderIsBuiltTwice`), and `Fill` and `OtherFill` are two places of one type.
/// - The wrapper of the place: drawn, by value and through an erased instantiator.
/// - A loop in production: drawn, with each label a library's or a mock's code invents. `Screen` declares the label again or
///   leaves it to `Root`, and the label is read by `Row` alone, as a required value or only if available, or by `Row` and a
///   `Badge` beneath it, both only if available. The builders are plain or `Sendable`.
/// - A type under two parents: `Screen`, which `Root` and `Row` build, in each loop.
/// - A library between the app and another library: drawn, with each label. The builder of `Screen`'s place is plain or
///   `Sendable`, `Service` takes its `Token` from the type that builds `Screen` or from the library type above it, and its own
///   place is held by value or in an instantiator, with a type that receives the `Token` or doesn't.
///
/// Cells not drawn, each with its reason:
/// - One module: a place is filled only where the library is another module.
/// - A `Sendable` place: the names of a closure's parameters do not depend on its attributes.
/// - A public mock, and a mock of a library's type: they pass their places' values as a library does, which the production
///   graphs draw.
/// - A name that starts with `__safeDI_`: the macro reserves the prefix.
/// - Other spellings of the type of the property with the label: `GraphFuzzerSpellingDraw` writes a property in each spelling it lists at every place, and says
///   where the others are drawn.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template's
/// (`GraphFuzzerTemplateOracle`).
///
/// Cost: the ordinary suite judges 260 seeds (`SafeDIToolGraphFuzzerInventedNameDrawTests`), with its other tests
/// about 175 s of processor time in a debug build.
enum GraphFuzzerInventedNameDraw {
	/// "Invented" in ASCII.
	static let randomSeedMask: UInt64 = 0x496E76656E746564

	/// The labels of a library's graph: names the generated code invents, beside a property `token`.
	static let inventedNames = [
		"values", "values_token", "values1_token", "valuesInstance_token", "token_handed", "token_handed2", "token_above",
		"token_above2", "handed", "level", "previous", "up", "up_above", "up_hole", "up_first", "up_builder",
	]

	/// The labels of a mock's graph: names a mock's code invents.
	static let inventedMockNames = [
		"entered", "entering", "leavingOut", "isLeftOut", "passing", "noScope", "handedToChildrenByPlacingBody", "mockBuilder",
		"values", "handed", "level",
	]

	/// The first seed whose graph is of a loop in production.
	static let firstLoopSeed: UInt64 = 140

	/// The first seed whose graph has a library between the app and another library.
	static let firstMiddleLibrarySeed: UInt64 = 200

	/// The labels of a loop's graph: every name a library's or a mock's code invents, each once.
	static let inventedLoopNames = inventedNames + inventedMockNames.filter { !inventedNames.contains($0) }

	/// The graph of a loop in production.
	struct Loop: Equatable {
		/// What reads the label beneath `Screen`.
		enum Readers: CaseIterable, Equatable {
			/// `Row`, which requires the value.
			case required
			/// `Row`, only if the value is available.
			case onlyIfAvailable
			/// `Row` and the `Badge` it builds, each only if the value is available.
			case twoOnlyIfAvailable
		}

		/// Whether `Screen` declares the label again, so that each round has a `Token` of its own.
		let screenDeclaresLabel: Bool
		let readers: Readers
		let buildersAreSendable: Bool
	}

	/// The graph of a library between the app and another library.
	struct MiddleLibrary: Equatable {
		/// Whether the builder of `Screen`'s place is `Sendable`.
		let builderIsSendable: Bool
		/// Whether `Middle`'s library type declares the labelled `Token`, rather than the type beneath it that builds `Screen`.
		let libraryTypeDeclaresToken: Bool
		/// Whether `Service` holds its own place in an instantiator.
		let placeIsErased: Bool
		/// Whether the app's type at that place receives the labelled `Token`. Never beneath a `Sendable` builder, whose
		/// function binds no value declared outside it: SafeDI refuses such an app.
		let gadgetReceivesToken: Bool
	}

	/// The graph of a mock.
	struct Mock: Equatable {
		/// Whether `Row` builds `Screen` again.
		let isInLoop: Bool
		/// Whether `Screen` receives the labelled `Token` from `Home`, whose mock is read then, rather than builds it.
		let screenReceivesToken: Bool
		/// Whether `Token`'s initializer has a parameter with a default value, so that the mock builds it in a function of its
		/// own, which is named after the label.
		let tokenHasDefaultValue: Bool
	}

	/// The property that has the drawn label.
	enum Labelled: CaseIterable, Equatable {
		/// A `Token` of `Lib`, which `Fill` receives.
		case valueAbove
		/// The same, which `Holder` receives too.
		case valueAboveHolderReceives
		/// A second `Token` that `Holder` builds, which `Fill` receives.
		case holderValue
		/// A `String` that `Holder` is forwarded, which `Fill` receives.
		case forwardedValue
		/// `Lib`'s property that holds the first `Holder`.
		case holder
		/// `Holder`'s property that holds `Fill`.
		case hole
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let label: String
		let labelled: Labelled
		/// How many values `Holder` builds beside its `token`.
		let valueCount: Int
		/// Whether `Holder` holds `Fill` through an `ErasedInstantiator` rather than by value.
		let holeIsErased: Bool
		let holderIsBuiltTwice: Bool
		let propertiesAreReversed: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration
		/// The graph of a mock, which takes the place of the library's graph and reads only `label`, `propertiesAreReversed`
		/// and `integration` of the rest, or `nil`.
		let mock: Mock?
		/// The graph of a loop in production, which takes the place of the library's graph and reads only `label`,
		/// `propertiesAreReversed` and `integration` of the rest, or `nil`.
		let loop: Loop?
		/// The graph with a library between the two, which takes the place of the library's graph and reads only `label`,
		/// `propertiesAreReversed` and `integration` of the rest, or `nil`.
		let middleLibrary: MiddleLibrary?

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"S\(seed)_"
		}

		/// Whether this is the shape of the fault: a value from above whose label is a name of the closure that takes the
		/// place's values, `values_token` for one of them or `values` where many come as one struct, or a mock's
		/// loop whose label is `entered`, with a function that builds the value, or a value beside the builder that a middle
		/// library's closure captures, whose label is `up_builder`.
		var isTheFixShape: Bool {
			guard middleLibrary == nil else { return label == "up_builder" }
			guard loop == nil else { return false }
			guard mock == nil else { return label == "entered" && mock?.isInLoop == true && mock?.tokenHasDefaultValue == true }
			return switch labelled {
			case .valueAbove, .valueAboveHolderReceives:
				label == "values_token" || label == "values" && valueCount >= 7
			case .holderValue, .forwardedValue, .holder, .hole:
				false
			}
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		guard seed < firstMiddleLibrarySeed else {
			let turn = Int(seed - firstMiddleLibrarySeed)
			let builderIsSendable = random.percentChance(30)
			return Draw(
				seed: seed,
				// Every second seed has the label of the fault.
				label: turn.isMultiple(of: 2) ? "up_builder" : inventedLoopNames[turn / 2 % inventedLoopNames.count],
				labelled: .valueAbove,
				valueCount: 0,
				holeIsErased: false,
				holderIsBuiltTwice: false,
				propertiesAreReversed: random.percentChance(50),
				integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
				mock: nil,
				loop: nil,
				middleLibrary: MiddleLibrary(builderIsSendable: builderIsSendable, libraryTypeDeclaresToken: random.percentChance(40), placeIsErased: random.percentChance(40), gadgetReceivesToken: !builderIsSendable && random.percentChance(50)),
			)
		}
		guard seed < firstLoopSeed else {
			let turn = Int(seed - firstLoopSeed)
			let readers = Loop.Readers.allCases
			return Draw(
				seed: seed,
				label: inventedLoopNames[turn % inventedLoopNames.count],
				labelled: .valueAbove,
				valueCount: 0,
				holeIsErased: false,
				holderIsBuiltTwice: false,
				propertiesAreReversed: random.percentChance(50),
				integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
				mock: nil,
				loop: Loop(screenDeclaresLabel: random.percentChance(60), readers: random.element(of: readers), buildersAreSendable: random.percentChance(40)),
				middleLibrary: nil,
			)
		}
		// The labels take turns over the seeds, so that a floor of few seeds holds each of them.
		let tens = Int(seed / 10)
		let ones = Int(seed % 10)
		guard ones < 7 else {
			let turn = tens * 3 + ones - 7
			return Draw(
				seed: seed,
				label: turn.isMultiple(of: 6) ? "entered" : inventedMockNames[turn % inventedMockNames.count],
				labelled: .holderValue,
				valueCount: 0,
				holeIsErased: false,
				holderIsBuiltTwice: false,
				propertiesAreReversed: random.percentChance(50),
				integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
				mock: Mock(isInLoop: turn % 4 != 3, screenReceivesToken: random.percentChance(40), tokenHasDefaultValue: random.percentChance(60)),
				loop: nil,
				middleLibrary: nil,
			)
		}
		let turn = tens * 7 + ones
		let takesPlaceValuesName = turn.isMultiple(of: 3)
		let label = takesPlaceValuesName ? inventedNames[turn / 3 % 2] : inventedNames[(turn - turn / 3 - 1) % inventedNames.count]
		let labelled: Labelled = if takesPlaceValuesName, (turn / 6).isMultiple(of: 2) {
			random.element(of: [.valueAbove, .valueAboveHolderReceives])
		} else if takesPlaceValuesName {
			Labelled.allCases[turn / 12 % Labelled.allCases.count]
		} else {
			random.element(of: Labelled.allCases)
		}
		return Draw(
			seed: seed,
			label: label,
			labelled: labelled,
			// Only many values come as one struct, whose name `values` hides.
			valueCount: random.element(of: label == "values" ? [7, 8, 10] : [0, 2, 7, 8, 10]),
			holeIsErased: random.percentChance(30),
			holderIsBuiltTwice: random.percentChance(30),
			propertiesAreReversed: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
			mock: nil,
			loop: nil,
			middleLibrary: nil,
		)
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "invented name seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: probePaths(of: draw))
	}

	/// The modules of `draw`: `Feature`, which holds the library's types, and `App`, which depends on it, each in a package
	/// of its own, with `Middle` between them in some.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		if let middleLibrary = draw.middleLibrary {
			modules(of: draw, middleLibrary: middleLibrary)
		} else if let loop = draw.loop {
			modules(of: draw, loop: loop)
		} else if let mock = draw.mock {
			modules(of: draw, mock: mock)
		} else {
			libraryModules(of: draw)
		}
	}

	private static func libraryModules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let receivedValueIndices = receivedValueIndices(of: draw)
		let labelledToken = Member(attribute: "@Instantiated", label: draw.label, type: "\(prefix)Token")
		let receivedToken = Member(attribute: "@Received", label: draw.label, type: "\(prefix)Token")
		var holder = (0..<draw.valueCount).map { Member(attribute: "@Instantiated", label: "value\($0)", type: "\(prefix)Value\($0)") }
		var library = [Member]()
		var fill = receivedValueIndices.map { Member(attribute: "@Received(onlyIfAvailable: true)", label: "value\($0)", type: "\(prefix)Value\($0)?") }
		switch draw.labelled {
		case .valueAbove:
			library.append(labelledToken)
			fill.append(receivedToken)
		case .valueAboveHolderReceives:
			library.append(labelledToken)
			holder.append(receivedToken)
			fill.append(receivedToken)
		case .holderValue:
			holder.append(labelledToken)
			fill.append(receivedToken)
		case .forwardedValue:
			holder.append(Member(attribute: "@Forwarded", label: draw.label, type: "String"))
			fill.append(Member(attribute: "@Received", label: draw.label, type: "String"))
		case .holder, .hole:
			break
		}
		let filled = "any \(prefix)Filling"
		holder.append(Member(attribute: "@Instantiated", label: "token", type: "\(prefix)Token"))
		holder.append(Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)Fill\")", label: holeLabel(of: draw), type: draw.holeIsErased ? "ErasedInstantiator<(), \(filled)>" : filled))
		holder.append(Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)OtherFill\")", label: "second", type: filled))
		library += holderLabels(of: draw).map { Member(attribute: "@Instantiated", label: $0, type: draw.labelled == .forwardedValue ? "Instantiator<\(prefix)Holder>" : "\(prefix)Holder") }
		let token = Member(attribute: "@Received(onlyIfAvailable: true)", label: "token", type: "\(prefix)Token?")
		fill.append(token)
		func declaration(of type: String, macro: String = "@Instantiable", conformances: String = "", _ members: [Member] = []) -> String {
			self.declaration(of: type, macro: macro, conformances: conformances, members: members, in: draw)
		}
		let feature = [
			"import SafeDI\n",
			"public protocol \(prefix)Filling: AnyObject {}\n",
			declaration(of: "Token"),
		] + (0..<draw.valueCount).map { declaration(of: "Value\($0)") } + [
			declaration(of: "Holder", holder),
			declaration(of: "Library", macro: "@Instantiable(generateDependencyTree: true)", library),
		]
		let app = [
			"import Feature\nimport SafeDI\n",
			declaration(of: "Fill", conformances: ", \(prefix)Filling", fill),
			declaration(of: "OtherFill", conformances: ", \(prefix)Filling", [token]),
			declaration(of: "Root", macro: "@Instantiable(isRoot: true)", [Member(attribute: "@Instantiated", label: "library", type: "\(prefix)Library")]),
		]
		return fixtures(feature: feature, app: app)
	}

	private static func modules(of draw: Draw, mock: Mock) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		func declaration(of type: String, macro: String = "@Instantiable", _ members: [Member]) -> String {
			self.declaration(of: type, macro: macro, conformances: "", members: members, in: draw)
		}
		let mocked = "@Instantiable(generateMock: true)"
		let builtToken = Member(attribute: "@Instantiated", label: draw.label, type: "\(prefix)Token")
		let receivedToken = Member(attribute: "@Received", label: draw.label, type: "\(prefix)Token")
		var rowMembers = [receivedToken]
		if mock.isInLoop {
			rowMembers.append(Member(attribute: "@Instantiated", label: "screenBuilder", type: "Instantiator<\(prefix)Screen>"))
		}
		var app = [
			"import Feature\nimport SafeDI\n",
			"""
			@Instantiable
			public final class \(prefix)Token: Instantiable {
			    public init(\(mock.tokenHasDefaultValue ? "origin: String = \"built\"" : "")) {\(mock.tokenHasDefaultValue ? "\n        self.origin = origin\n    " : "")}

			    public var origin\(mock.tokenHasDefaultValue ? ": String" : " = \"built\"")
			}

			""",
			declaration(of: "Screen", macro: mocked, [mock.screenReceivesToken ? receivedToken : builtToken, Member(attribute: "@Instantiated", label: "rowBuilder", type: "Instantiator<\(prefix)Row>")]),
			declaration(of: "Row", rowMembers),
		]
		if mock.screenReceivesToken {
			app.append(declaration(of: "Home", macro: mocked, [builtToken, Member(attribute: "@Instantiated", label: "screen", type: "\(prefix)Screen")]))
		}
		// `Feature` holds a declaration in every graph, so that one compile takes the graphs of both kinds.
		return fixtures(feature: ["public enum \(prefix)Feature {}\n"], app: app)
	}

	private static func modules(of draw: Draw, loop: Loop) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		func declaration(of type: String, macro: String = "@Instantiable", conformances: String = "", _ members: [Member] = []) -> String {
			self.declaration(of: type, macro: macro, conformances: conformances, members: members, in: draw)
		}
		let sendable = loop.buildersAreSendable ? "Sendable" : ""
		let conformances = loop.buildersAreSendable ? ", @unchecked Sendable" : ""
		let token = Member(attribute: "@Instantiated", label: draw.label, type: "\(prefix)Token")
		let screenBuilder = Member(attribute: "@Instantiated", label: "screenBuilder", type: "\(sendable)Instantiator<\(prefix)Screen>")
		let onlyIfAvailable = Member(attribute: "@Received(onlyIfAvailable: true)", label: draw.label, type: "\(prefix)Token?")
		let rowsReads = switch loop.readers {
		case .required:
			[Member(attribute: "@Received", label: draw.label, type: "\(prefix)Token")]
		case .onlyIfAvailable:
			[onlyIfAvailable]
		case .twoOnlyIfAvailable:
			[onlyIfAvailable, Member(attribute: "@Instantiated", label: "badge", type: "\(prefix)Badge")]
		}
		var screensMembers = [Member(attribute: "@Instantiated", label: "rowBuilder", type: "\(sendable)Instantiator<\(prefix)Row>")]
		if loop.screenDeclaresLabel {
			screensMembers.insert(token, at: 0)
		}
		var rowsMembers = rowsReads
		rowsMembers.append(screenBuilder)
		var app = [
			"import Feature\nimport SafeDI\n",
			declaration(of: "Token", conformances: conformances),
			declaration(of: "Root", macro: "@Instantiable(isRoot: true)", conformances: conformances, [token, screenBuilder]),
			declaration(of: "Screen", conformances: conformances, screensMembers),
			declaration(of: "Row", conformances: conformances, rowsMembers),
		]
		if loop.readers == .twoOnlyIfAvailable {
			app.append(declaration(of: "Badge", conformances: conformances, [onlyIfAvailable]))
		}
		// `Feature` holds a declaration in every graph, so that one compile takes the graphs of every kind.
		return fixtures(feature: ["public enum \(prefix)Feature {}\n"], app: app)
	}

	private static func modules(of draw: Draw, middleLibrary: MiddleLibrary) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		func declaration(of type: String, macro: String = "@Instantiable", conformances: String = "", _ members: [Member] = []) -> String {
			self.declaration(of: type, macro: macro, conformances: conformances, members: members, in: draw)
		}
		let library = "@Instantiable(generateDependencyTree: true)"
		let conformances = middleLibrary.builderIsSendable ? ", @unchecked Sendable" : ""
		let builtToken = Member(attribute: "@Instantiated", label: draw.label, type: "\(prefix)Token")
		let receivedToken = Member(attribute: "@Received", label: draw.label, type: "\(prefix)Token")
		let gadget = "any \(prefix)Gadget"
		let middle = [
			"import Feature\nimport SafeDI\n",
			"public protocol \(prefix)Gadget: AnyObject {}\n",
			declaration(of: "Token", conformances: conformances),
			declaration(of: "Service", conformances: ", \(prefix)Serving\(conformances)", [
				Member(attribute: "@Forwarded", label: "name", type: "String"),
				receivedToken,
				Member(attribute: middleLibrary.placeIsErased ? "@Instantiated(fulfilledByType: \"\(prefix)LiveGadget\")" : "@Instantiated", label: "gadget", type: middleLibrary.placeIsErased ? "ErasedInstantiator<(), \(gadget)>" : gadget),
			]),
			declaration(of: "Pane", [Member(attribute: "@Instantiated", label: "screen", type: "\(prefix)Screen")] + (middleLibrary.libraryTypeDeclaresToken ? [] : [builtToken])),
			declaration(of: "Library", macro: library, [Member(attribute: "@Instantiated", label: "pane", type: "\(prefix)Pane")] + (middleLibrary.libraryTypeDeclaresToken ? [builtToken] : [])),
		]
		return [
			ModuleFixture(name: "Feature", packageName: "featurepackage", swiftFileContentByFilePath: ["Feature.swift": [
				"import SafeDI\n",
				"public protocol \(prefix)Serving: AnyObject {}\n",
				declaration(of: "Screen", macro: library, [Member(attribute: "@Instantiated(fulfilledByType: \"\(prefix)Service\")", label: "serviceBuilder", type: "\(middleLibrary.builderIsSendable ? "Sendable" : "")ErasedInstantiator<String, any \(prefix)Serving>")]),
			].joined(separator: "\n")]),
			ModuleFixture(name: "Middle", packageName: "middlepackage", swiftFileContentByFilePath: ["Middle.swift": middle.joined(separator: "\n")], dependencies: ["Feature"]),
			ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": [
				"import Feature\nimport Middle\nimport SafeDI\n",
				declaration(of: "LiveGadget", macro: "@Instantiable(fulfillingAdditionalTypes: [(\(gadget)).self])", conformances: ", \(prefix)Gadget\(conformances)", middleLibrary.gadgetReceivesToken ? [receivedToken] : []),
				declaration(of: "Root", macro: "@Instantiable(isRoot: true)", [Member(attribute: "@Instantiated", label: "library", type: "\(prefix)Library")]),
			].joined(separator: "\n")], dependencies: ["Feature", "Middle"]),
		]
	}

	private static func fixtures(feature: [String], app: [String]) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Feature", packageName: "featurepackage", swiftFileContentByFilePath: ["Feature.swift": feature.joined(separator: "\n")]),
			ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": app.joined(separator: "\n")], dependencies: ["Feature"]),
		]
	}

	/// The probes of `draw`'s graph: whether each value a type holds is the one its label names there.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		if let middleLibrary = draw.middleLibrary {
			probePaths(of: draw, middleLibrary: middleLibrary)
		} else if let loop = draw.loop {
			probePaths(of: draw, loop: loop)
		} else if let mock = draw.mock {
			probePaths(of: draw, mock: mock)
		} else {
			libraryProbePaths(of: draw)
		}
	}

	/// Whether each round's `Row` holds its `Screen`'s `Token`, with no overrides and with a closure for each `Token` that has
	/// an entry of its own: the mocked `Screen`'s, and the one of the `Screen` its `Row` builds again. A `Home`'s `Token` is one
	/// for every round.
	private static func probePaths(of draw: Draw, mock: Mock) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		let mocked = prefix + (mock.screenReceivesToken ? "Home" : "Screen")
		let rounds = mock.isInLoop ? ["first", "again"] : ["first"]
		func entry(_ origin: String) -> String {
			let closure = "{ \(mock.tokenHasDefaultValue ? "_ in " : "")let token = \(prefix)Token(); token.origin = \"\(origin)\"; return token }"
			return "\(draw.label): \(mock.tokenHasDefaultValue ? ".init(\(closure))" : closure)"
		}
		let buildsAgain = mock.isInLoop && !mock.screenReceivesToken
		let overrides = ".init(\(entry("replaced"))\(buildsAgain ? ", rowBuilder: .init(screenBuilder: .init(\(entry("replaced again"))))" : ""))"
		return [("built", "", "built", "built"), ("replaced", "safeDIOverrides: \(overrides)", "replaced", buildsAgain ? "replaced again" : "replaced")].flatMap { name, arguments, first, again in
			rounds.map { round in
				let isAgain = round == "again"
				let nextRound = isAgain ? " let screen = row.screenBuilder.instantiate(); let row = screen.rowBuilder.instantiate();" : ""
				return GraphFuzzerTemplateDraw.ProbePath(
					name: "\(round) row's \(draw.label) \(name)",
					expression: "{ () -> String in let mocked = \(mocked).mock(\(arguments)); let screen = mocked\(mock.screenReceivesToken ? ".screen" : ""); let row = screen.rowBuilder.instantiate(); return { () -> String in\(nextRound) return withExtendedLifetime(mocked) { row.\(draw.label) === screen.\(draw.label) ? row.\(draw.label).origin : \"another\" } }() }()",
					expected: isAgain ? again : first,
				)
			}
		}
	}

	/// Whether `Service`, and the app's type at its place where it receives the value, hold the `Token` that `Middle` declares.
	private static func probePaths(of draw: Draw, middleLibrary: MiddleLibrary) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		let gadget = "(service.gadget\(middleLibrary.placeIsErased ? ".instantiate()" : "") as! \(prefix)LiveGadget).\(draw.label)"
		return (["service.\(draw.label)"] + (middleLibrary.gadgetReceivesToken ? [gadget] : [])).map { read in
			GraphFuzzerTemplateDraw.ProbePath(
				name: "\(read == gadget ? "gadget" : "service")'s \(draw.label)",
				expression: "{ () -> String in let library = \(prefix)Root().library; let service = library.pane.screen.serviceBuilder.instantiate(\"name\") as! \(prefix)Service; return \(read) === library\(middleLibrary.libraryTypeDeclaresToken ? "" : ".pane").\(draw.label) ? \"declared\" : \"another\" }()",
				expected: "declared",
			)
		}
	}

	/// Whether each reader holds the `Token` of the nearest type that declares the label, in each of three rounds.
	private static func probePaths(of draw: Draw, loop: Loop) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let label = draw.label
		let nearest = "\(loop.screenDeclaresLabel ? "screen" : "root").\(label)"
		let reads = ["row.\(label)"] + (loop.readers == .twoOnlyIfAvailable ? ["row.badge.\(label)"] : [])
		return (0..<3).map { round in
			let laterRounds = String(repeating: "screen = row.screenBuilder.instantiate(); row = screen.rowBuilder.instantiate(); ", count: round)
			return GraphFuzzerTemplateDraw.ProbePath(
				name: "\(label) in round \(round + 1)",
				expression: "{ () -> String in let root = \(draw.typePrefix)Root(); var screen = root.screenBuilder.instantiate(); var row = screen.rowBuilder.instantiate(); \(laterRounds)return withExtendedLifetime((root, screen, row)) { \(reads.map { "\($0) === \(nearest)" }.joined(separator: " && ")) ? \"same\" : \"another\" } }()",
				expected: "same",
			)
		}
	}

	private static func libraryProbePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		return holderLabels(of: draw).flatMap { holderLabel in
			func probe(_ read: String, _ condition: String) -> GraphFuzzerTemplateDraw.ProbePath {
				let holder = "library.\(holderLabel)" + (draw.labelled == .forwardedValue ? ".instantiate(\"forwarded\")" : "")
				let hole = "holder.\(holeLabel(of: draw))" + (draw.holeIsErased ? ".instantiate()" : "")
				return GraphFuzzerTemplateDraw.ProbePath(
					name: "\(holderLabel) \(read)",
					expression: "{ () -> String in let library = \(prefix)Root().library; let holder = \(holder); let fill = \(hole) as! \(prefix)Fill; let second = holder.second as! \(prefix)OtherFill; return withExtendedLifetime((library, fill, second)) { \(condition) ? \"same\" : \"another\" } }()",
					expected: "same",
				)
			}
			var probes = [
				probe("fill token", "fill.token === holder.token"),
				probe("second token", "second.token === holder.token"),
			]
			probes += receivedValueIndices(of: draw).map { probe("fill value\($0)", "fill.value\($0) === holder.value\($0)") }
			switch draw.labelled {
			case .valueAbove, .valueAboveHolderReceives:
				probes.append(probe("fill \(draw.label)", "fill.\(draw.label) === library.\(draw.label)"))
			case .holderValue:
				probes.append(probe("fill \(draw.label)", "fill.\(draw.label) === holder.\(draw.label)"))
			case .forwardedValue:
				probes.append(probe("fill \(draw.label)", "fill.\(draw.label) == \"forwarded\""))
			case .holder, .hole:
				break
			}
			return probes
		}
	}

	private static func holderLabels(of draw: Draw) -> [String] {
		[draw.labelled == .holder ? draw.label : "first"] + (draw.holderIsBuiltTwice ? ["again"] : [])
	}

	private static func holeLabel(of draw: Draw) -> String {
		draw.labelled == .hole ? draw.label : "hole"
	}

	/// The first and the last of the values `Holder` builds beside its `token`, which `Fill` receives.
	private static func receivedValueIndices(of draw: Draw) -> [Int] {
		draw.valueCount == 0 ? [] : [0, draw.valueCount - 1]
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}

	private static func declaration(of type: String, macro: String, conformances: String, members: [Member], in draw: Draw) -> String {
		let members = draw.propertiesAreReversed ? members.reversed() : members
		return """
		\(macro)
		public final class \(draw.typePrefix)\(type): Instantiable\(conformances) {
		    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

		\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

		"""
	}
}
