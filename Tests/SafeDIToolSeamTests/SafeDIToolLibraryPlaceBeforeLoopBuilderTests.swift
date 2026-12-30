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

	/// `Toolbar` receives the content’s builder as `bodyBuilder`. Declared last, the content’s builder would stand after `Toolbar`,
	/// so SafeDI would still build it ahead of the list’s: an error that named that order would lead to the same error again.
	@Test
	mutating func generate_namesNoOrder_whenTypeBetweenContentAndBuilderReceivesContentByAnotherName() async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["App.swift"]):9:2: error: `LiveContent` receives `listBuilder: ErasedInstantiator<(), any Screen>`, which `Editor`’s tree builds only after it calls the builder for `Editor`’s `contentBuilder: ErasedInstantiator<(), any Content>` (`contentBuilder` of `liveContent_ContentBuilder`), so SafeDI does not hand it to that builder. Move `LiveContent` to module `Editors` or a module that `Editors` lists among its SafeDI dependencies.
			\(fixtures["Editors"]!["Editors.swift"]):8:2: note: `Editor` declares `listBuilder: ErasedInstantiator<(), any Screen>` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(modules: Self.app(editorDeclares: ["contentBuilder", "toolbar", "listBuilder"]).modules(reversed: false), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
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

	/// The two ways out that the errors above name: the order, and the content among what `Editors` builds itself.
	@Test(arguments: [
		(editorDeclares: ["listBuilder", "contentBuilder"], contentReceives: ["listBuilder"], isContentInEditors: false),
		(editorDeclares: ["contentBuilder", "listBuilder"], contentReceives: ["listBuilder"], isContentInEditors: true),
		(editorDeclares: ["listBuilder", "toolbar", "contentBuilder"], contentReceives: ["listBuilder"], isContentInEditors: false),
		(editorDeclares: ["listBuilder", "contentBuilder", "footerBuilder"], contentReceives: ["listBuilder"], isContentInEditors: false),
		(editorDeclares: ["contentBuilder", "footerBuilder", "listBuilder"], contentReceives: ["listBuilder"], isContentInEditors: true),
		(editorDeclares: ["detailBuilder", "listBuilder", "contentBuilder"], contentReceives: ["detailBuilder", "listBuilder"], isContentInEditors: false),
		(editorDeclares: ["contentBuilder", "detailBuilder", "listBuilder"], contentReceives: ["detailBuilder", "listBuilder"], isContentInEditors: true),
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsContentTheBuildersInEveryRound_whenAppFollowsAWayOutOfTheError(editorDeclares: [String], contentReceives: [String], isContentInEditors: Bool) async throws {
		let app = Self.app(editorDeclares: editorDeclares, contentReceives: contentReceives, isContentInEditors: isContentInEditors)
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

	// MARK: Private

	private var filesToDelete: [URL]

	private static func app(editorDeclares labels: [String], contentReceives: [String] = ["listBuilder"], isContentInEditors: Bool = false) -> LibraryOwnTreeApp {
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
		func builder(_ label: String, of name: String, as existential: String = "Screen") -> String {
			"@Instantiated(fulfilledByType: \"\(name)\") let \(label): ErasedInstantiator<(), any \(existential)>"
		}
		func opened(_ label: String) -> String {
			label == "toolbar" ? "@Instantiated let toolbar: Toolbar" : label == "listBuilder" ? builder(label, of: "List") : label == "detailBuilder" ? builder(label, of: "Detail") : builder(label, of: "LiveContent", as: "Content")
		}
		let content = type.type("LiveContent", conformance: "Content", fulfilling: "Content", contentReceives.map { "@Received let \($0): ErasedInstantiator<(), any Screen>" })
		return LibraryOwnTreeApp(
			name: "screens-\(labels.joined(separator: "-"))-\(isContentInEditors ? "library" : "app")",
			text: """
			// module: Base package: shop
			public protocol Screen: Sendable {}
			// module: Editors package: shop
			import Base
			public protocol Content: Sendable {}
			\(type.type("Editor", isLibraryType: true, conformance: "Screen", labels.map(opened)))
			\(isContentInEditors ? content : "")
			\(labels.contains("toolbar") ? type.type("Toolbar", ["@Received(fulfilledByDependencyNamed: \"contentBuilder\", ofType: ErasedInstantiator<(), any Content>.self) let bodyBuilder: ErasedInstantiator<(), any Content>"]) : "")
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
			// module: App package: shop
			import Base
			import Details
			import Editors
			import Lists
			import Shared
			\(isContentInEditors ? "" : content)
			\(type.type("Root", isRoot: true, ["@Instantiated let shell: Shell"]))
			""",
			openAsWrittenUntil: nil,
			openReversedUntil: nil,
			rejection: nil,
			reversedRejection: nil,
			dependsOnlyOnImports: true,
		)
	}
}
