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
@testable import SafeDICore
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// How the type key lays out a root's body in a module that holds a seam: by type, one builder function per type, where
/// no loop place stands for several places, and one function per place where the places' reads differ.
struct SafeDIToolSeamModuleRootLayoutTests: ~Copyable {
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
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootByType_whenSeamCallMakesLoopMemberAgain() async throws {
		// `Screen`'s call makes `screenBuilder` again, a rebinding of a loop member. A seam call's rebindings stand for no
		// loop place the path key writes once, so `Badge`'s builder function is hoisted beside `Token`'s, as the type key
		// lays out a root with no loop.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
					public init(screenBuilder: Instantiator<Screen>, token: Token) { self.screenBuilder = screenBuilder; self.token = token }
					@Instantiated let screenBuilder: Instantiator<Screen>
					@Instantiated let token: Token
				}
				""",
				"""
				@Instantiable(generateDependencyTree: true)
				public final class Screen: Instantiable {
					public init(detailBuilder: Instantiator<Detail>) { self.detailBuilder = detailBuilder }
					@Instantiated let detailBuilder: Instantiator<Detail>
				}
				""",
				"""
				@Instantiable
				public final class Detail: Instantiable {
					public init(screenBuilder: Instantiator<Screen>) { self.screenBuilder = screenBuilder }
					@Received let screenBuilder: Instantiator<Screen>
				}
				""",
				"""
				@Instantiable
				public final class Token: Instantiable {
					public init(badgeBuilder: Instantiator<Badge>) { self.badgeBuilder = badgeBuilder }
					@Instantiated let badgeBuilder: Instantiator<Badge>
				}
				""",
				"""
				@Instantiable
				public final class Badge: Instantiable {
					public init(auth: Token?) { self.auth = auth }
					@Received(fulfilledByDependencyNamed: "token", ofType: Token.self, onlyIfAvailable: true) let auth: Token?
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_screenBuilder() -> Screen {
		            let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
		            _ = Screen.__safeDI_Screen_9DB7FC661D3DD133.self
		            return Screen(__safeDI_screenBuilder: screenBuilder)
		        }
		        let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
		        func __safeDI_badgeBuilder() -> Badge {
		            let auth: Token? = nil // Declared as Badge.auth
		            return Badge(auth: auth)
		        }
		        func __safeDI_token() -> Token {
		            let badgeBuilder = Instantiator<Badge>(__safeDI_badgeBuilder)
		            return Token(badgeBuilder: badgeBuilder)
		        }
		        let token: Token = __safeDI_token()
		        self.init(screenBuilder: screenBuilder, token: token)
		    }
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesFunctionPerPlace_whenSeamCallPassesNilAtOnePlaceAndValueAtAnother() async throws {
		// `Card`'s call of `Sheet` passes `nil` for `panel` beneath `panel`, which is still being built, and `panel` beneath
		// `panelBuilder`. The two calls are two statements, so each `Card` place keeps its own function.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
					public init(panel: Panel, sheetBuilder: Instantiator<Sheet>, panelBuilder: Instantiator<Panel>, shared: Shared) { self.panel = panel; self.sheetBuilder = sheetBuilder; self.panelBuilder = panelBuilder; self.shared = shared }
					@Instantiated let panel: Panel
					@Instantiated let sheetBuilder: Instantiator<Sheet>
					@Instantiated let panelBuilder: Instantiator<Panel>
					@Instantiated let shared: Shared
				}
				""",
				"""
				@Instantiable
				public final class Panel: Instantiable {
					public init(leaf: Leaf, anyCardBuilder: ErasedInstantiator<(), AnyCard>, sheetBuilder: Instantiator<Sheet>?) { self.leaf = leaf; self.anyCardBuilder = anyCardBuilder; self.sheetBuilder = sheetBuilder }
					@Instantiated let leaf: Leaf
					@Instantiated(fulfilledByType: "Card", erasedToConcreteExistential: true) let anyCardBuilder: ErasedInstantiator<(), AnyCard>
					@Received(onlyIfAvailable: true) let sheetBuilder: Instantiator<Sheet>?
				}
				""",
				"""
				@Instantiable
				public final class Card: Instantiable {
					public init(rowBuilder: Instantiator<Row>, leaf: Leaf, sheetBuilder: Instantiator<Sheet>) { self.rowBuilder = rowBuilder; self.leaf = leaf; self.sheetBuilder = sheetBuilder }
					@Instantiated let rowBuilder: Instantiator<Row>
					@Instantiated let leaf: Leaf
					@Instantiated let sheetBuilder: Instantiator<Sheet>
				}

				public final class AnyCard {
					public init(_ value: Card) { self.value = value }
					public let value: Card
				}
				""",
				"""
				@Instantiable
				public final class Leaf: Instantiable {
					public init() {}
				}
				""",
				"""
				@Instantiable
				public final class Row: Instantiable {
					public init(shared: Shared?) { self.shared = shared }
					@Received(onlyIfAvailable: true) let shared: Shared?
				}
				""",
				"""
				@Instantiable
				public final class Shared: Instantiable {
					public init() {}
				}
				""",
				"""
				@Instantiable(generateDependencyTree: true)
				public final class Sheet: Instantiable {
					public init(rowBuilder: Instantiator<Row>, panel: Panel?) { self.rowBuilder = rowBuilder; self.panel = panel }
					@Instantiated let rowBuilder: Instantiator<Row>
					@Received(onlyIfAvailable: true) let panel: Panel?
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        let shared = Shared()
		        func __safeDI_sheetBuilder() -> Sheet {
		            _ = Sheet.__safeDI_Sheet_94D7E7B637A2B8C3.self
		            return Sheet(__safeDI_panel: nil, __safeDI_shared: shared)
		        }
		        let sheetBuilder = Instantiator<Sheet>(__safeDI_sheetBuilder)
		        func __safeDI_anyCardBuilder() -> Card {
		            let rowBuilder = Instantiator<Row>(__safeDI_rowBuilder)
		            let leaf = Leaf()
		            func __safeDI_sheetBuilder() -> Sheet {
		                _ = Sheet.__safeDI_Sheet_94D7E7B637A2B8C3.self
		                return Sheet(__safeDI_panel: nil, __safeDI_shared: shared)
		            }
		            let sheetBuilder = Instantiator<Sheet>(__safeDI_sheetBuilder)
		            return Card(rowBuilder: rowBuilder, leaf: leaf, sheetBuilder: sheetBuilder)
		        }
		        func __safeDI_rowBuilder() -> Row {
		            Row(shared: shared)
		        }
		        func __safeDI_panel() -> Panel {
		            let leaf = Leaf()
		            let anyCardBuilder = ErasedInstantiator<(), AnyCard> {
		                AnyCard(__safeDI_anyCardBuilder())
		            }
		            return Panel(leaf: leaf, anyCardBuilder: anyCardBuilder, sheetBuilder: sheetBuilder)
		        }
		        let panel: Panel = __safeDI_panel()
		        func __safeDI_anyCardBuilder_() -> Card {
		            let rowBuilder = Instantiator<Row>(__safeDI_rowBuilder)
		            let leaf = Leaf()
		            func __safeDI_sheetBuilder() -> Sheet {
		                _ = Sheet.__safeDI_Sheet_94D7E7B637A2B8C3.self
		                return Sheet(__safeDI_panel: panel, __safeDI_shared: shared)
		            }
		            let sheetBuilder = Instantiator<Sheet>(__safeDI_sheetBuilder)
		            return Card(rowBuilder: rowBuilder, leaf: leaf, sheetBuilder: sheetBuilder)
		        }
		        func __safeDI_panelBuilder() -> Panel {
		            let leaf = Leaf()
		            let anyCardBuilder = ErasedInstantiator<(), AnyCard> {
		                AnyCard(__safeDI_anyCardBuilder_())
		            }
		            return Panel(leaf: leaf, anyCardBuilder: anyCardBuilder, sheetBuilder: sheetBuilder)
		        }
		        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		        self.init(panel: panel, sheetBuilder: sheetBuilder, panelBuilder: panelBuilder, shared: shared)
		    }
		}
		""")
	}

	@Test
	mutating func generate_laysOutRootFromNodeRecords_whenSeamCallReadsForwardedValueNothingInItsFunctionRequires() async throws {
		// `Seam`'s call, written as text, passes `key` to `Vault`, which receives it only if available, so nothing in
		// `Holder`'s function requires it. The function takes `key` as `Host` forwards it, `Key`, which the call's text reads
		// as the path key reads it, rather than an optional the text was not written for.
		let files = [
			"""
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
				public init(hostBuilder: Instantiator<Host>) { self.hostBuilder = hostBuilder }
				@Instantiated let hostBuilder: Instantiator<Host>
			}
			""",
			"""
			@Instantiable
			public final class Host: Instantiable {
				public init(key: Key, holder: Holder) { self.key = key; self.holder = holder }
				@Forwarded let key: Key
				@Instantiated let holder: Holder
			}
			""",
			"""
			@Instantiable
			public final class Holder: Instantiable {
				public init(seam: Seam) { self.seam = seam }
				@Instantiated let seam: Seam
			}
			""",
			"""
			@Instantiable(generateDependencyTree: true)
			public final class Seam: Instantiable {
				public init(vault: Vault) { self.vault = vault }
				@Instantiated let vault: Vault
			}
			""",
			"""
			@Instantiable
			public final class Vault: Instantiable {
				public init(key: Key?) { self.key = key }
				@Received(onlyIfAvailable: true) let key: Key?
			}

			public final class Key {
				public init() {}
			}
			""",
		]
		let treeOutput = try await NodeRecordsObservation.$laysOutSeamWorldRoots.withValue(false) {
			try await executeSafeDIToolTest(swiftFileContent: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		let (stream, continuation) = AsyncStream.makeStream(of: TreeFallback.self)
		var filesMade = [URL]()
		let output = try await TreeFallbackObservation.$observer.withValue(TaskLocalFunction { root, fallback in
			if root == "Root" {
				continuation.yield(fallback)
			}
		}) {
			try await executeSafeDIToolTest(swiftFileContent: files, buildSwiftOutputDirectory: true, filesToDelete: &filesMade)
		}
		filesToDelete += filesMade
		continuation.finish()
		var fallbacks = [TreeFallback]()
		for await fallback in stream {
			fallbacks.append(fallback)
		}
		#expect(fallbacks.isEmpty, "The root built a tree: \(fallbacks)")
		#expect(output.generatedFiles == treeOutput.generatedFiles)
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
