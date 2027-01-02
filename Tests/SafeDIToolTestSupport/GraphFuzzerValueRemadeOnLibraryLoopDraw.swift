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

/// A draw from the template (`GraphFuzzerTemplateDraw`) of a library’s loop that makes a value anew which the library’s type
/// receives from the app. The type that fills the library’s place reads the value, and once got the app’s in every round instead
/// of its own round’s: the library’s type doesn’t receive the value under its own name, so nothing told the app’s code that a
/// later round has another one.
///
/// `Kit`’s seam `Album` has the place `printing`, itself or beneath it, and opens `Page`, which opens an `Album` again and in most
/// seeds has a `token` of its own. `App`’s `Printer` fills the place. Every type’s name starts with `S<seed>_`, so that the
/// comparator compiles many seeds’ graphs into one batch.
///
/// What the probe reads: whether the `Printer` of each of four rounds has the token of its round.
///
/// The axes of the shape matrix the draw draws:
/// - How `Album`’s tree reads the token: drawn (`AlbumRead`). Where it does so only if available, the app does as well.
/// - Where the place stands: drawn (`PlaceForm`).
/// - What a `Page` does with the token: drawn (`PageToken`).
/// - Whether each builder of the loop is `Sendable`: drawn.
/// - How the app reads the token: drawn (`PrinterRead`), itself or in a builder beneath it.
/// - Whether the root makes the token lazily: drawn, where no function of the loop or of the app is `@Sendable`. SafeDI refuses
///   to read such a value inside one, in one module too.
/// - Declaration order: drawn, each type’s properties as listed or in reverse.
/// - Integrations: both are drawn.
/// - Two parents: always. The app’s root and `Page` each build an `Album`.
///
/// Cells not drawn, each with its reason:
/// - `Album` receiving `token` by that name: the library hands it on under its own name, which `GraphFuzzerLaterRoundValueDraw`
///   draws.
/// - A mock: `mock()` takes a library type’s places as its own parameters, and hands them nothing.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it. Its judge is the template’s
/// (`GraphFuzzerTemplateOracle`).
enum GraphFuzzerValueRemadeOnLibraryLoopDraw {
	/// "Remade!!" in ASCII.
	static let randomSeedMask: UInt64 = 0x52656D6164652121

	/// How the tree of an `Album` reads the token.
	enum AlbumRead: CaseIterable, Equatable {
		case underAnotherName
		case beneath
		case beneathOnlyIfAvailable
	}

	/// Where the place `printing` stands.
	enum PlaceForm: CaseIterable, Equatable {
		case inAlbum
		case inDesk
		case inBuiltDesk
	}

	/// What a `Page` does with the token.
	enum PageToken: CaseIterable, Equatable {
		case made
		case forwarded
		case madeLazily
		case none
	}

	/// How a `Printer` reads the token.
	enum PrinterRead: CaseIterable, Equatable {
		case itself
		case inBuilder
		case inSendableBuilder
	}

	/// One seed’s draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		let albumRead: AlbumRead
		let placeForm: PlaceForm
		let pageToken: PageToken
		let albumBuilderIsSendable: Bool
		let pageBuilderIsSendable: Bool
		let printerRead: PrinterRead
		let rootMakesTokenLazily: Bool
		let isReversed: Bool
		/// How the tool is run on the modules: as Bazel runs it, or as the SwiftPM plugin does.
		let integration: MultiModuleIntegration
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let albumBuilderIsSendable = random.percentChance(35)
		let pageBuilderIsSendable = random.percentChance(35)
		let printerRead = random.element(of: PrinterRead.allCases)
		let hasSendableFunction = albumBuilderIsSendable || pageBuilderIsSendable || printerRead == .inSendableBuilder
		// A lazy value is no value that a `@Sendable` function may read, so `Page` makes one only where there is none.
		let pageTokens = hasSendableFunction ? PageToken.allCases.filter { $0 != .madeLazily } : PageToken.allCases
		return Draw(
			seed: seed,
			albumRead: random.element(of: AlbumRead.allCases),
			placeForm: random.element(of: PlaceForm.allCases),
			pageToken: random.element(of: pageTokens),
			albumBuilderIsSendable: albumBuilderIsSendable,
			pageBuilderIsSendable: pageBuilderIsSendable,
			printerRead: printerRead,
			rootMakesTokenLazily: random.percentChance(50) && !hasSendableFunction,
			isReversed: random.percentChance(50),
			integration: random.percentChance(50) ? .moduleInfo : .swiftPackagePlugin,
		)
	}

	/// The graph of `draw` for the template’s oracle.
	/// - Parameter isOneModule: Whether one module declares all of the types, none of them a library’s.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func graph(of draw: Draw, isOneModule: Bool = false) -> GraphFuzzerTemplateOracle.Graph {
		GraphFuzzerTemplateOracle.Graph(
			name: "value remade on library loop seed \(draw.seed)\(isOneModule ? " in one module" : "")",
			modules: modules(of: draw, isOneModule: isOneModule),
			integration: draw.integration,
			probePaths: probePaths(of: draw, isOneModule: isOneModule),
		)
	}

	/// The modules of `draw`: `Kit` and `App` above it, each in a package of its own.
	static func modules(of draw: Draw, isOneModule: Bool = false) -> [ModuleFixture] {
		let prefix = typePrefix(of: draw, isOneModule: isOneModule)
		func declaration(of type: String, macro: String = "@Instantiable", fulfilling place: String? = nil, _ members: [Member] = []) -> String {
			let macro = place.map { "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)\($0)).self])" } ?? macro
			let members = draw.isReversed ? members.reversed() : members
			return """
			\(macro)
			public final class \(prefix)\(type): Instantiable\(place.map { ", \(prefix)\($0)" } ?? ""), @unchecked Sendable {
			    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		func instantiated(_ label: String, _ type: String) -> Member {
			Member(attribute: "@Instantiated", label: label, type: type)
		}
		let token = "\(prefix)Token"
		let printing = instantiated("printing", "any \(prefix)Printing")
		let readsToken = Member(attribute: "@Received", label: "token", type: token)
		let read: (member: Member, declarations: [String]) = switch draw.albumRead {
		case .underAnotherName:
			(Member(attribute: "@Received(fulfilledByDependencyNamed: \"token\", ofType: \(token).self)", label: "mark", type: token), [])
		case .beneath:
			(instantiated("stamp", "\(prefix)Stamp"), [declaration(of: "Stamp", [readsToken])])
		case .beneathOnlyIfAvailable:
			(instantiated("stamp", "\(prefix)Stamp"), [declaration(of: "Stamp", [Member(attribute: "@Received(onlyIfAvailable: true)", label: "token", type: "\(token)?")])])
		}
		let place: (member: Member, declarations: [String]) = switch draw.placeForm {
		case .inAlbum: (printing, [])
		case .inDesk: (instantiated("desk", "\(prefix)Desk"), [declaration(of: "Desk", [printing])])
		case .inBuiltDesk: (instantiated("desk", builder(of: "\(prefix)Desk", isSendable: false)), [declaration(of: "Desk", [printing])])
		}
		let tokenOfPage: [Member] = switch draw.pageToken {
		case .made: [instantiated("token", token)]
		case .forwarded: [Member(attribute: "@Forwarded", label: "token", type: token)]
		case .madeLazily: [instantiated("token", "LazilyInstantiated<\(token)>")]
		case .none: []
		}
		let library = [
			"public protocol \(prefix)Printing: Sendable {}\n",
			declaration(of: "Token"),
			declaration(of: "Album", macro: isOneModule ? "@Instantiable" : "@Instantiable(generateDependencyTree: true)", [
				read.member,
				instantiated("page", builder(of: "\(prefix)Page", isSendable: draw.pageBuilderIsSendable)),
				place.member,
			]),
			declaration(of: "Page", tokenOfPage + [instantiated("next", builder(of: "\(prefix)Album", isSendable: draw.albumBuilderIsSendable))]),
		] + read.declarations + place.declarations
		// Where the library reads the token only if available, SafeDI hands it on as an optional and refuses an app that requires it.
		let readByApp = draw.albumRead == .beneathOnlyIfAvailable
			? Member(attribute: "@Received(onlyIfAvailable: true)", label: "token", type: "\(token)?")
			: readsToken
		let printer: [String] = switch draw.printerRead {
		case .itself:
			[declaration(of: "Printer", fulfilling: "Printing", [readByApp])]
		case .inBuilder, .inSendableBuilder:
			[
				declaration(of: "Printer", fulfilling: "Printing", [instantiated("ink", builder(of: "\(prefix)Ink", isSendable: draw.printerRead == .inSendableBuilder))]),
				declaration(of: "Ink", [readByApp]),
			]
		}
		let app = printer + [
			declaration(of: "Root", macro: "@Instantiable(isRoot: true)", [
				instantiated("token", draw.rootMakesTokenLazily ? "LazilyInstantiated<\(token)>" : token),
				instantiated("album", "\(prefix)Album"),
			]),
		]
		func module(_ name: String, _ content: [String], dependencies: [String]) -> ModuleFixture {
			let imports = (dependencies + ["SafeDI"]).sorted().map { "import \($0)\n" }.joined()
			return ModuleFixture(name: name, packageName: "\(name.lowercased())package", swiftFileContentByFilePath: ["\(name).swift": ([imports] + content).joined(separator: "\n")], dependencies: dependencies)
		}
		return isOneModule
			? [module("App", library + app, dependencies: [])]
			: [module("Kit", library, dependencies: []), module("App", app, dependencies: ["Kit"])]
	}

	/// The probe of `draw`’s graph: it goes through four rounds of the loop and counts those whose `Printer` has the round’s token.
	static func probePaths(of draw: Draw, isOneModule: Bool = false) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = typePrefix(of: draw, isOneModule: isOneModule)
		let place = switch draw.placeForm {
		case .inAlbum: "printing"
		case .inDesk: "desk.printing"
		case .inBuiltDesk: "desk.instantiate().printing"
		}
		let tokenOfPrinter = draw.printerRead == .itself ? "token" : "ink.instantiate().token"
		let nextToken = switch draw.pageToken {
		case .made, .forwarded: "token = page.token; "
		case .madeLazily: "token = page.token.instance; "
		case .none: ""
		}
		let note = "if (album.\(place) as! \(prefix)Printer).\(tokenOfPrinter) === token { right += 1 }"
		let nextRound = "do { let page = album.page.instantiate(\(draw.pageToken == .forwarded ? "\(prefix)Token()" : "")); \(nextToken)album = page.next.instantiate() }"
		let statements = [
			"var right = 0",
			"\(draw.pageToken == .none ? "let" : "var") token = root.token\(draw.rootMakesTokenLazily ? ".instance" : "")",
			"var album = root.album",
			note,
		] + (0..<3).flatMap { _ in [nextRound, note] }
		return [
			GraphFuzzerTemplateDraw.ProbePath(
				name: "tokens of the rounds",
				expression: "{ (root: \(prefix)Root) -> String in \(statements.joined(separator: "; ")); return \"\\(right) right\" }(\(prefix)Root())",
				expected: "4 right",
			),
		]
	}

	/// What starts the name of each of the graph’s types.
	private static func typePrefix(of draw: Draw, isOneModule: Bool) -> String {
		"\(isOneModule ? "M" : "S")\(draw.seed)_"
	}

	/// A builder, or its `Sendable` twin.
	private static func builder(of type: String, isSendable: Bool) -> String {
		"\(isSendable ? "Sendable" : "")Instantiator<\(type)>"
	}

	private struct Member {
		let attribute: String
		let label: String
		let type: String
	}
}
