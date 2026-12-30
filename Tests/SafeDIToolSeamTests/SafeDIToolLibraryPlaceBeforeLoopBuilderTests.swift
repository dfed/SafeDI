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
import Testing
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// Three screens, a library type in a module each, open one another in a loop: `List` opens `Detail`, which opens `Editor`,
/// which opens `List`. The app’s `LiveContent`, a view on `Editor`, receives the builder by which `Editor` opens `List`. A
/// library type hands a place what it declares before it, so whether `LiveContent` gets the builder is up to where `Editor`
/// declares the content. No screen’s module sees another screen.
struct SafeDIToolLibraryPlaceBeforeLoopBuilderTests: ~Copyable {
	// MARK: Initialization

	init() {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	@Test
	mutating func generate_namesTheOrderThatHandsOverTheBuilder_whenContentStandsBeforeTheBuilderOfALoop() async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):9:2: error: `LiveContent` receives `listBuilder: ErasedInstantiator<(), any Screen>`, which `Editor`’s tree builds only after it calls the builder for `Editor`’s `contentBuilder: ErasedInstantiator<(), any Content>` (`contentBuilder` of `liveContent_ContentBuilder`), so SafeDI does not hand it to that builder. Move `LiveContent` to module `Editors` or a module that `Editors` lists among its SafeDI dependencies, or declare `contentBuilder` after `listBuilder` in `Editor`.
			\(fixtures["Editors"]!["Editors.swift"]):7:2: note: `Editor` declares `listBuilder: ErasedInstantiator<(), any Screen>` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(editorDeclares: ["contentBuilder", "listBuilder"]).modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// Each of the two places has to stand after the builder.
	@Test
	mutating func generate_namesBothPlacesToMove_whenTwoContentsStandBeforeTheBuilderOfALoop() async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):9:2: error: `LiveContent` receives `listBuilder: ErasedInstantiator<(), any Screen>`, which `Editor`’s tree builds only after it calls the builders for `Editor`’s `contentBuilder: ErasedInstantiator<(), any Content>` (`contentBuilder` of `liveContent_ContentBuilder_`) and `Editor`’s `footerBuilder: ErasedInstantiator<(), any Content>` (`footerBuilder` of `liveContent_ContentBuilder__`), so SafeDI does not hand it to those builders. Move `LiveContent` to module `Editors` or a module that `Editors` lists among its SafeDI dependencies, or declare `contentBuilder` and `footerBuilder` after `listBuilder` in `Editor`.
			\(fixtures["Editors"]!["Editors.swift"]):8:2: note: `Editor` declares `listBuilder: ErasedInstantiator<(), any Screen>` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(editorDeclares: ["contentBuilder", "footerBuilder", "listBuilder"]).modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// Each error names the last of the builders, since moving the content behind each in turn could leave it between them.
	@Test
	mutating func generate_namesTheLastBuilderInEachError_whenContentStandsBeforeTwoBuildersItReceives() async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):9:2: error: `LiveContent` receives `detailBuilder: ErasedInstantiator<(), any Screen>`, which `Editor`’s tree builds only after it calls the builder for `Editor`’s `contentBuilder: ErasedInstantiator<(), any Content>` (`contentBuilder` of `liveContent_ContentBuilder`), so SafeDI does not hand it to that builder. Move `LiveContent` to module `Editors` or a module that `Editors` lists among its SafeDI dependencies, or declare `contentBuilder` after `listBuilder` in `Editor`.
			\(fixtures["Editors"]!["Editors.swift"]):7:2: note: `Editor` declares `detailBuilder: ErasedInstantiator<(), any Screen>` here.
			\(fixtures["App"]!["App.swift"]):10:2: error: `LiveContent` receives `listBuilder: ErasedInstantiator<(), any Screen>`, which `Editor`’s tree builds only after it calls the builder for `Editor`’s `contentBuilder: ErasedInstantiator<(), any Content>` (`contentBuilder` of `liveContent_ContentBuilder`), so SafeDI does not hand it to that builder. Move `LiveContent` to module `Editors` or a module that `Editors` lists among its SafeDI dependencies, or declare `contentBuilder` after `listBuilder` in `Editor`.
			\(fixtures["Editors"]!["Editors.swift"]):8:2: note: `Editor` declares `listBuilder: ErasedInstantiator<(), any Screen>` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(editorDeclares: ["contentBuilder", "detailBuilder", "listBuilder"], contentReceives: ["detailBuilder", "listBuilder"]).modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// A `@Sendable` function builds the content, which reads nothing that `Editor` declares outside of it, in any order.
	@Test
	mutating func generate_namesNoOrder_whenThreadSafeContentStandsBeforeTheBuilderOfALoop() async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):9:2: error: `LiveContent` receives `listBuilder: ErasedInstantiator<(), any Screen>`, which `Editor`’s tree builds only after it calls the builder for `Editor`’s `contentBuilder: SendableErasedInstantiator<(), any Content>` (`contentBuilder` of `liveContent_ContentSendableBuilder`), so SafeDI does not hand it to that builder. Move `LiveContent` to module `Editors` or a module that `Editors` lists among its SafeDI dependencies.
			\(fixtures["Editors"]!["Editors.swift"]):7:2: note: `Editor` declares `listBuilder: ErasedInstantiator<(), any Screen>` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(editorDeclares: ["contentBuilder", "listBuilder"], isContentThreadSafe: true).modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// `Editor` has to build the content before a `Header` that receives it, wherever it declares the content: the header stands
	/// above the content, between the two, or receives it through a `Pen` declared last.
	@Test(arguments: [
		(editorDeclares: ["header", "contentBuilder", "listBuilder"], headerReceives: "contentBuilder", builderLine: 8),
		(editorDeclares: ["contentBuilder", "header", "listBuilder"], headerReceives: "contentBuilder", builderLine: 8),
		(editorDeclares: ["contentBuilder", "header", "listBuilder", "pen"], headerReceives: "pen", builderLine: 8),
		(editorDeclares: ["contentBuilder", "header", "listBuilder"], headerReceives: "bodyBuilder", builderLine: 8),
	])
	mutating func generate_namesNoOrder_whenASiblingReceivesTheContent(editorDeclares: [String], headerReceives: String, builderLine: Int) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):9:2: error: `LiveContent` receives `listBuilder: ErasedInstantiator<(), any Screen>`, which `Editor`’s tree builds only after it calls the builder for `Editor`’s `contentBuilder: ErasedInstantiator<(), any Content>` (`contentBuilder` of `liveContent_ContentBuilder`), so SafeDI does not hand it to that builder. Move `LiveContent` to module `Editors` or a module that `Editors` lists among its SafeDI dependencies.
			\(fixtures["Editors"]!["Editors.swift"]):\(builderLine):2: note: `Editor` declares `listBuilder: ErasedInstantiator<(), any Screen>` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(editorDeclares: editorDeclares, headerReceives: headerReceives).modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The content builds a `Shade` that `Editors` can’t see, so it moves with the content: a type of the content’s own module,
	/// or one with which `App` fills a place of the content, a library type.
	@Test(arguments: [ShadeOfContent.typeOfItsModule, .placeThatAppFills])
	mutating func generate_namesTheTypesToMoveWithTheContent_whenItInstantiatesATypeOutOfTheLibrarysSight(shade: ShadeOfContent) async {
		let (contentModule, contentLine) = shade == .typeOfItsModule ? ("App", 9) : ("Contents", 7)
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures[contentModule]!["\(contentModule).swift"]):\(contentLine):2: error: `LiveContent` receives `listBuilder: ErasedInstantiator<(), any Screen>`, which `Editor`’s tree builds only after it calls the builder for `Editor`’s `contentBuilder: ErasedInstantiator<(), any Content>` (`contentBuilder` of `liveContent_ContentBuilder`), so SafeDI does not hand it to that builder. Move `LiveContent` and the types it instantiates to module `Editors` or a module that `Editors` lists among its SafeDI dependencies, or declare `contentBuilder` after `listBuilder` in `Editor`.
			\(fixtures["Editors"]!["Editors.swift"]):7:2: note: `Editor` declares `listBuilder: ErasedInstantiator<(), any Screen>` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(editorDeclares: ["contentBuilder", "listBuilder"], shade: shade).modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// Where `List` is no library type and opens `Editor` itself, the builder can stand before the content, unless that is
	/// thread-safe or `Editor` builds it for a header that it declares above the content.
	@Test(arguments: [
		(editorDeclares: ["contentBuilder", "listBuilder"], isContentThreadSafe: false),
		(editorDeclares: ["contentBuilder", "listBuilder"], isContentThreadSafe: true),
		(editorDeclares: ["header", "contentBuilder", "listBuilder"], isContentThreadSafe: false),
	])
	mutating func generate_namesTheOrderOnlyWhereItHelps_whenContentStandsBeforeTheBuilderOfALoopOfTwoScreens(editorDeclares: [String], isContentThreadSafe: Bool) async {
		let isOrderAWayOut = !isContentThreadSafe && editorDeclares.first == "contentBuilder"
		let contentBuilder = isContentThreadSafe ? "SendableErasedInstantiator" : "ErasedInstantiator"
		let function = isContentThreadSafe ? "liveContent_ContentSendableBuilder" : "liveContent_ContentBuilder"
		let builderLine = editorDeclares.count + 5
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):7:2: error: `LiveContent` receives `listBuilder: ErasedInstantiator<(), any Screen>`, which `Editor`’s tree builds only after it calls the builder for `Editor`’s `contentBuilder: \(contentBuilder)<(), any Content>` (`contentBuilder` of `\(function)`), so SafeDI does not hand it to that builder. Instantiate `listBuilder` on a type above `Editor`, and receive it on `Editor` in place of its @Instantiated declaration, so that the caller’s tree builds it\(isOrderAWayOut ? "; move" : ", or move") `LiveContent` to module `Editors` or a module that `Editors` lists among its SafeDI dependencies\(isOrderAWayOut ? "; or declare `listBuilder` before `contentBuilder` in `Editor`" : "").
			\(fixtures["Editors"]!["Editors.swift"]):\(builderLine):2: note: `Editor` declares `listBuilder: ErasedInstantiator<(), any Screen>` here.
			\(fixtures["App"]!["App.swift"]):7:2: error: `LiveContent` receives `listBuilder: ErasedInstantiator<(), any Screen>`, which `Editor`’s tree is building where it calls the builder for `Editor`’s `listBuilder: ErasedInstantiator<(), any Screen>` (`listBuilder` of `list_ScreenBuilder`). Inline, `LiveContent` can get an instantiator of its own, made from the function `Editor`’s initializer declares for `listBuilder`, which code generated outside module `Editors` cannot refer to. Instantiate `listBuilder` on a type above `Editor`, and receive it on `Editor` in place of its @Instantiated declaration, so that the caller’s tree builds it, or move `List` and the types it instantiates to module `Editors` or a module that `Editors` lists among its SafeDI dependencies.
			\(fixtures["Editors"]!["Editors.swift"]):\(builderLine):2: note: `Editor` instantiates `listBuilder: ErasedInstantiator<(), any Screen>` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.appOfTwoScreens(editorDeclares: editorDeclares, isContentThreadSafe: isContentThreadSafe).modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		}
	}

	/// The order that the error for two screens names.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsContentTheBuilderInEveryRound_whenItStandsAfterTheBuilderOfALoopOfTwoScreens() async throws {
		try await compareWithOneModule(Self.appOfTwoScreens(editorDeclares: ["listBuilder", "contentBuilder"]))
	}

	/// The way out that the error for a content with a `Shade` names: both move to `Editors`.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsContentTheBuilderInEveryRound_whenItMovesWithTheTypeItInstantiates() async throws {
		try await compareWithOneModule(Self.app(editorDeclares: ["contentBuilder", "listBuilder"], isContentInEditors: true, shade: .typeOfItsModule))
	}

	/// The two ways out that the errors above name: the order, and the content among what `Editors` builds itself.
	@Test(arguments: [
		(editorDeclares: ["listBuilder", "contentBuilder"], contentReceives: ["listBuilder"], isContentInEditors: false),
		(editorDeclares: ["contentBuilder", "listBuilder"], contentReceives: ["listBuilder"], isContentInEditors: true),
		(editorDeclares: ["listBuilder", "contentBuilder", "footerBuilder"], contentReceives: ["listBuilder"], isContentInEditors: false),
		(editorDeclares: ["contentBuilder", "footerBuilder", "listBuilder"], contentReceives: ["listBuilder"], isContentInEditors: true),
		(editorDeclares: ["detailBuilder", "listBuilder", "contentBuilder"], contentReceives: ["detailBuilder", "listBuilder"], isContentInEditors: false),
		(editorDeclares: ["contentBuilder", "detailBuilder", "listBuilder"], contentReceives: ["detailBuilder", "listBuilder"], isContentInEditors: true),
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsContentTheBuildersInEveryRound_whenAppFollowsAWayOutOfTheError(editorDeclares: [String], contentReceives: [String], isContentInEditors: Bool) async throws {
		try await compareWithOneModule(Self.app(editorDeclares: editorDeclares, contentReceives: contentReceives, isContentInEditors: isContentInEditors))
	}

	// MARK: ShadeOfContent

	/// What the content instantiates beside the builder that it receives.
	enum ShadeOfContent {
		case typeOfItsModule
		case placeThatAppFills
	}

	// MARK: Private

	private var filesToDelete: [URL]

	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func compareWithOneModule(_ app: LibraryOwnTreeApp) async throws {
		var files = [URL]()
		defer { filesToDelete += files }
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: false),
			oneModule: app.oneModule(reversed: false),
			probe: app.probe,
			limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops,
			filesToDelete: &files,
		)
	}

	private static func app(editorDeclares labels: [String], contentReceives: [String] = ["listBuilder"], isContentInEditors: Bool = false, isContentThreadSafe: Bool = false, headerReceives: String? = nil, shade: ShadeOfContent? = nil) -> LibraryOwnTreeApp {
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
		let shadeOfContent: String? = switch shade {
		case .typeOfItsModule: "@Instantiated let shade: Shade"
		case .placeThatAppFills: "@Instantiated let shade: any Shade"
		case nil: nil
		}
		let isLibraryType = shade == .placeThatAppFills
		let content = type.type("LiveContent", isLibraryType: isLibraryType, conformance: "Content", fulfilling: "Content", contentReceives.map { "@Received let \($0): ErasedInstantiator<(), any Screen>" } + (shadeOfContent.map { [$0] } ?? []))
			+ (shade == .typeOfItsModule ? "\n\(type.type("Shade", []))" : "")
		return LibraryOwnTreeApp(
			name: "screens-\(labels.joined(separator: "-"))-\(isContentInEditors ? "library" : "app")",
			text: """
			// module: Base package: shop
			public protocol Screen: Sendable {}
			// module: Editors package: shop
			import Base
			public protocol Content: Sendable {}
			\(editor(declaring: labels, isContentThreadSafe: isContentThreadSafe, headerReceives: headerReceives))
			\(isContentInEditors ? content : "")
			// module: Lists package: shop
			import Base
			\(type.type("List", isLibraryType: true, conformance: "Screen", [builder("detailBuilder", of: "Detail")]))
			// module: Details package: shop
			import Base
			\(type.type("Detail", isLibraryType: true, conformance: "Screen", [builder("editorBuilder", of: "Editor")]))
			// module: Shared package: shop
			import Base
			import Details
			import Editors
			import Lists
			\(type.type("Shell", isLibraryType: true, [builder("listBuilder", of: "List")]))
			\(isLibraryType ? """
			// module: Contents package: shop
			import Base
			import Editors
			public protocol Shade: Sendable {}
			\(content)

			""" : "")// module: App package: shop
			import Base
			\(isLibraryType ? "import Contents\n" : "")import Details
			import Editors
			import Lists
			import Shared
			\(isLibraryType ? type.type("LiveShade", conformance: "Shade", fulfilling: "Shade", []) : isContentInEditors ? "" : content)
			\(type.type("Root", isRoot: true, ["@Instantiated let shell: Shell"]))
			""",
			openAsWrittenUntil: nil,
			openReversedUntil: nil,
			rejection: nil,
			reversedRejection: nil,
			dependsOnlyOnImports: true,
		)
	}

	/// `List` opens `Editor`, which opens `List`, and the app makes an `Editor`. `List` is no library type.
	private static func appOfTwoScreens(editorDeclares labels: [String], isContentThreadSafe: Bool = false) -> LibraryOwnTreeApp {
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
		return LibraryOwnTreeApp(
			name: "two-screens-\(labels.joined(separator: "-"))",
			text: """
			// module: Base package: shop
			public protocol Screen: Sendable {}
			// module: Editors package: shop
			import Base
			public protocol Content: Sendable {}
			\(editor(declaring: labels, isContentThreadSafe: isContentThreadSafe, headerReceives: "contentBuilder"))
			// module: Lists package: shop
			import Base
			\(type.type("List", conformance: "Screen", [builder("editorBuilder", of: "Editor")]))
			// module: App package: shop
			import Base
			import Editors
			import Lists
			\(type.type("LiveContent", conformance: "Content", fulfilling: "Content", ["@Received let listBuilder: ErasedInstantiator<(), any Screen>"]))
			\(type.type("Root", isRoot: true, ["@Instantiated let editor: Editor"]))
			""",
			openAsWrittenUntil: nil,
			openReversedUntil: nil,
			rejection: nil,
			reversedRejection: nil,
			dependsOnlyOnImports: true,
		)
	}

	/// `Editor` with a property for each label, in this order, and the `Header` and `Pen` among them. A header receives what
	/// `headerReceives` names, the content’s builder, that one as `bodyBuilder` or the pen, and the pen receives the content’s builder.
	private static func editor(declaring labels: [String], isContentThreadSafe: Bool, headerReceives: String?) -> String {
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
		let contentBuilder = "@Received let contentBuilder: ErasedInstantiator<(), any Content>"
		let contentBuilderByAnotherName = "@Received(fulfilledByDependencyNamed: \"contentBuilder\", ofType: ErasedInstantiator<(), any Content>.self) let bodyBuilder: ErasedInstantiator<(), any Content>"
		let properties = labels.map { label in
			switch label {
			case "listBuilder": builder(label, of: "List")
			case "detailBuilder": builder(label, of: "Detail")
			case "header": "@Instantiated let header: Header"
			case "pen": "@Instantiated let pen: Pen"
			default: builder(label, of: "LiveContent", as: "Content", isThreadSafe: isContentThreadSafe)
			}
		}
		return ([type.type("Editor", isLibraryType: true, conformance: "Screen", properties)]
			+ (labels.contains("header") ? [type.type("Header", [headerReceives == "pen" ? "@Received let pen: Pen" : headerReceives == "bodyBuilder" ? contentBuilderByAnotherName : contentBuilder])] : [])
			+ (labels.contains("pen") ? [type.type("Pen", [contentBuilder])] : [])).joined(separator: "\n")
	}

	private static func builder(_ label: String, of name: String, as existential: String = "Screen", isThreadSafe: Bool = false) -> String {
		"@Instantiated(fulfilledByType: \"\(name)\") let \(label): \(isThreadSafe ? "Sendable" : "")ErasedInstantiator<(), any \(existential)>"
	}
}
