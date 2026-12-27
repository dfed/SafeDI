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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library with the three screens most features have: a list that
/// opens a detail, a detail that opens an editor, and an editor that can open a detail again.
///
/// `List`, in `Library`, has a dependency tree of its own, builds the `Store` its screens share, and has the place
/// `formatter: Formatter`, which the app fills with a type that reads the app's `Region`. `Detail` is forwarded an `item`;
/// `Editor` is forwarded a `draft` and receives the `item` of the `Detail` that opened it. In a loop (`editorsLoop`) `Editor`
/// opens another `Detail`. Every type's name starts with `S<seed>_`, so that the comparator compiles many seeds' graphs into
/// one batch.
///
/// What each probe reads: that each `Editor` a walk opens holds its own draft, the item of the `Detail` right above it, the
/// list's store and formatter, and that the formatter holds the app's region.
///
/// The axes of the shape matrix the draw draws:
/// - The builder of each screen (plain or `Sendable`): drawn for each.
/// - The formatter's place (by value, only if available, lazy), and whether `Detail` reads it too or `Editor` alone: drawn.
/// - Whether `Editor` opens a `Detail` again, by a builder of its own or by the list's, which it receives: drawn.
/// - The type's own property versus the tree's: every graph with a loop. Each `Detail` is forwarded an `item` of its own, which
///   the `Editor` beneath it reads in place of the outer one's.
/// - Two lists in one app: drawn.
/// - Declaration order: drawn, the library types' and the app types' properties each as listed or reversed.
/// - Integrations: both are drawn.
/// - A type under two parents: `Detail`, which the list and, where it has a builder of its own, `Editor` build.
///
/// Cells not drawn, each with its reason:
/// - A library between: `GraphFuzzerPlaceBeingBuiltDraw` draws it.
/// - A public mock of the list: `GraphFuzzerMockValueInTwoFormsDraw` draws public mocks with loops.
/// - An internal mock of the list: `mock()` takes the formatter’s place as a parameter, and `GraphFuzzerMockOnlyFakeDraw` and
///   the base corpus draw mocks.
/// - A renamed receive: `GraphFuzzerSeveralFormsInLoopDraw` draws receives renamed in a loop.
/// - Other spellings of the received types: `GraphFuzzerSpellingDraw` writes a property in each spelling it lists at every place, and says
///   where the others are drawn.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template's
/// (`GraphFuzzerTemplateOracle`).
///
/// Cost: the ordinary suite judges 60 seeds (`SafeDIToolGraphFuzzerListDetailEditorDrawTests`), with its other tests
/// about 55 s of processor time in a debug build.
enum GraphFuzzerListDetailEditorDraw {
	/// "ListEdit" in ASCII.
	static let randomSeedMask: UInt64 = 0x4C69737445646974

	/// How `List` declares the place the app fills, and how its screens read it.
	enum PlaceForm: CaseIterable, Equatable {
		case value
		case onlyIfAvailable
		case lazy
	}

	/// How `Editor` opens a `Detail` again.
	enum EditorsLoop: CaseIterable, Equatable {
		case absent
		case ownBuilder
		case receivedBuilder
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let detailBuilderIsSendable: Bool
		let editorBuilderIsSendable: Bool
		let placeForm: PlaceForm
		let detailReadsFormatter: Bool
		let editorsLoop: EditorsLoop
		let hasSecondList: Bool
		let librarysPropertiesAreReversed: Bool
		let appsPropertiesAreReversed: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration

		/// What starts the name of each of the graph's types.
		var typePrefix: String {
			"S\(seed)_"
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let detailBuilderIsSendable = random.percentChance(50)
		let editorBuilderIsSendable = random.percentChance(50)
		let placeForm = random.element(of: PlaceForm.allCases)
		let detailReadsFormatter = random.percentChance(50)
		let editorsLoop = random.element(of: EditorsLoop.allCases)
		return Draw(
			seed: seed,
			// A `Sendable` builder's closure captures only a `Sendable` builder.
			detailBuilderIsSendable: detailBuilderIsSendable || (editorBuilderIsSendable && editorsLoop == .receivedBuilder),
			editorBuilderIsSendable: editorBuilderIsSendable,
			placeForm: placeForm,
			detailReadsFormatter: detailReadsFormatter,
			editorsLoop: editorsLoop,
			hasSecondList: random.percentChance(35),
			librarysPropertiesAreReversed: random.percentChance(50),
			appsPropertiesAreReversed: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template's oracle.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(name: "list detail editor seed \(draw.seed)", modules: modules(of: draw), integration: draw.integration, probePaths: probePaths(of: draw))
	}

	/// The modules of `draw`: `Library`, and `App`, which depends on it, each in a package of its own.
	static func modules(of draw: Draw) -> [ModuleFixture] {
		let prefix = draw.typePrefix
		let formatter = "any \(prefix)Formatter"
		let capturesInSendableBuilder = draw.detailBuilderIsSendable || draw.editorBuilderIsSendable
		let lazyFormatter = "\(capturesInSendableBuilder ? "Sendable" : "")LazilyInstantiated<\(formatter)>"
		func declaration(of type: String, macro: String = "@Instantiable", conformingTo conformance: String? = nil, isReversed: Bool = draw.librarysPropertiesAreReversed, _ members: [Member]) -> String {
			self.declaration(of: "\(prefix)\(type)", macro: macro, conformance: conformance.map { "\(prefix)\($0)" }, members: isReversed ? members.reversed() : members)
		}
		let place = switch draw.placeForm {
		case .value:
			Member(attribute: "@Instantiated", label: "formatter", type: formatter)
		case .onlyIfAvailable:
			Member(attribute: "@Instantiated(onlyIfAvailable: true)", label: "formatter", type: "(\(formatter))?")
		case .lazy:
			Member(attribute: "@Instantiated", label: "formatter", type: lazyFormatter)
		}
		let readFormatter = switch draw.placeForm {
		case .value:
			Member(attribute: "@Received", label: "formatter", type: formatter)
		case .onlyIfAvailable:
			Member(attribute: "@Received(onlyIfAvailable: true)", label: "formatter", type: "(\(formatter))?")
		case .lazy:
			Member(attribute: "@Received", label: "formatter", type: lazyFormatter)
		}
		let readStore = Member(attribute: "@Received", label: "store", type: "\(prefix)Store")
		func detailBuilder(_ attribute: String) -> Member {
			Member(attribute: attribute, label: "detailBuilder", type: "\(draw.detailBuilderIsSendable ? "Sendable" : "")Instantiator<\(prefix)Detail>")
		}
		let editorsDetailBuilder = switch draw.editorsLoop {
		case .absent:
			[Member]()
		case .ownBuilder:
			[detailBuilder("@Instantiated")]
		case .receivedBuilder:
			[detailBuilder("@Received")]
		}
		var detailMembers = [Member(attribute: "@Forwarded", label: "item", type: "String"), readStore]
		if draw.detailReadsFormatter {
			detailMembers.append(readFormatter)
		}
		detailMembers.append(Member(attribute: "@Instantiated", label: "editorBuilder", type: "\(draw.editorBuilderIsSendable ? "Sendable" : "")Instantiator<\(prefix)Editor>"))
		var editorMembers = [Member(attribute: "@Forwarded", label: "draft", type: "String"), Member(attribute: "@Received", label: "item", type: "String"), readStore, readFormatter]
		editorMembers += editorsDetailBuilder
		let library = [
			"import SafeDI\n",
			"public protocol \(prefix)Formatter: AnyObject, Sendable {}\n",
			declaration(of: "Store", []),
			declaration(of: "List", macro: "@Instantiable(generateDependencyTree: true)", [Member(attribute: "@Instantiated", label: "store", type: "\(prefix)Store"), place, detailBuilder("@Instantiated")]),
			declaration(of: "Detail", detailMembers),
			declaration(of: "Editor", editorMembers),
		]
		var rootsMembers = [
			Member(attribute: "@Instantiated", label: "region", type: "\(prefix)Region"),
			Member(attribute: "@Instantiated", label: "list", type: "\(prefix)List"),
		]
		if draw.hasSecondList {
			rootsMembers.append(Member(attribute: "@Instantiated", label: "archive", type: "\(prefix)List"))
		}
		let app = [
			"import Library\nimport SafeDI\n",
			declaration(of: "Region", isReversed: draw.appsPropertiesAreReversed, []),
			declaration(of: "AppFormatter", macro: "@Instantiable(fulfillingAdditionalTypes: [\(prefix)Formatter.self])", conformingTo: "Formatter", isReversed: draw.appsPropertiesAreReversed, [Member(attribute: "@Received", label: "region", type: "\(prefix)Region")]),
			declaration(of: "Root", macro: "@Instantiable(isRoot: true)", isReversed: draw.appsPropertiesAreReversed, rootsMembers),
		]
		return [
			ModuleFixture(name: "Library", packageName: "librarypackage", swiftFileContentByFilePath: ["Library.swift": library.joined(separator: "\n")]),
			ModuleFixture(name: "App", packageName: "apppackage", swiftFileContentByFilePath: ["App.swift": app.joined(separator: "\n")], dependencies: ["Library"]),
		]
	}

	/// The probes of `draw`'s graph: what the editor of each list and round holds.
	static func probePaths(of draw: Draw) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = draw.typePrefix
		let formatterStep = draw.placeForm == .lazy ? "formatter.instance" : "formatter"
		let firstEditor = "list.detailBuilder.instantiate(\"first item\").editorBuilder.instantiate(\"first draft\")"
		let rounds = [("first", firstEditor)] + (draw.editorsLoop == .absent ? [] : [("second", "\(firstEditor).detailBuilder.instantiate(\"second item\").editorBuilder.instantiate(\"second draft\")")])
		return (["list"] + (draw.hasSecondList ? ["archive"] : [])).flatMap { list in
			rounds.map { round, editor in
				GraphFuzzerTemplateDraw.ProbePath(
					name: "\(list)'s \(round) editor",
					expression: """
					{ () -> String in let root = \(prefix)Root(); let list = root.\(list); let editor = \(editor); \
					let formatter: (any \(prefix)Formatter)? = editor.\(formatterStep); let listsFormatter: (any \(prefix)Formatter)? = list.\(formatterStep); \
					return withExtendedLifetime(root) { "\\(editor.item), \\(editor.draft), store \\(editor.store === list.store), formatter \\(formatter === listsFormatter), region \\((formatter as? \(prefix)AppFormatter)?.region === root.region)" } }()
					""",
					expected: "\(round) item, \(round) draft, store true, formatter true, region true",
				)
			}
		}
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}

	private static func declaration(of type: String, macro: String, conformance: String?, members: [Member]) -> String {
		"""
		\(macro)
		public final class \(type): Instantiable\(conformance.map { ", \($0)" } ?? ""), @unchecked Sendable {
		    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

		\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

		"""
	}
}
