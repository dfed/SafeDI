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
import SafeDICore
import Testing
@testable import SafeDIToolTestSupport

/// A production root above a cycle of builders (`Home` opens `Menu`, which opens `Home` again), where a type the cycle
/// builds, `Picker`, receives `Home`'s `editorBuilder` only if available through a rename. Each test changes one part of
/// that graph and pins the code the inline build writes, which 2.4.5 and 2.4.6 write too: the rename reads the
/// builder `Home` declares, handed to `Menu`'s builder function as an optional parameter.
struct SafeDIToolOnlyIfAvailableAliasAboveBuilderCycleTests: ~Copyable {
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
	mutating func generate_writesTheInlineBuild_whenOnlyIfAvailableRenameReadsBuilderDeclaredAboveTheCycle() async throws {
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    public init(home: Home) {
				        self.home = home
				    }

				    @Instantiated let home: Home
				}

				@Instantiable
				public final class Home: Instantiable {
				    public init(menuBuilder: Instantiator<Menu>, editorBuilder: Instantiator<Editor>) {
				        self.menuBuilder = menuBuilder
				        self.editorBuilder = editorBuilder
				    }

				    @Instantiated let menuBuilder: Instantiator<Menu>
				    @Instantiated let editorBuilder: Instantiator<Editor>
				}

				@Instantiable
				public final class Menu: Instantiable {
				    public init(homeBuilder: Instantiator<Home>, pickerBuilder: Instantiator<Picker>) {
				        self.homeBuilder = homeBuilder
				        self.pickerBuilder = pickerBuilder
				    }

				    @Instantiated let homeBuilder: Instantiator<Home>
				    @Instantiated let pickerBuilder: Instantiator<Picker>
				}

				@Instantiable
				public final class Picker: Instantiable {
				    public init(editorBuilderAlias: Instantiator<Editor>?) {
				        self.editorBuilderAlias = editorBuilderAlias
				    }

				    @Received(fulfilledByDependencyNamed: "editorBuilder", ofType: Instantiator<Editor>.self, onlyIfAvailable: true) let editorBuilderAlias: Instantiator<Editor>?
				}

				@Instantiable
				public final class Editor: Instantiable {
				    public init() {}
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles?["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_home() -> Home {
		            let editorBuilder = Instantiator<Editor>(__safeDI_editorBuilder)
		            let menuBuilder = Instantiator<Menu> {
		                __safeDI_menuBuilder(editorBuilder: editorBuilder)
		            }
		            return Home(menuBuilder: menuBuilder, editorBuilder: editorBuilder)
		        }
		        func __safeDI_menuBuilder(editorBuilder: Instantiator<Editor>?) -> Menu {
		            let homeBuilder = Instantiator<Home>(__safeDI_home)
		            let pickerBuilder = Instantiator<Picker> {
		                __safeDI_pickerBuilder(editorBuilder: editorBuilder)
		            }
		            return Menu(homeBuilder: homeBuilder, pickerBuilder: pickerBuilder)
		        }
		        func __safeDI_editorBuilder() -> Editor {
		            Editor()
		        }
		        func __safeDI_pickerBuilder(editorBuilder: Instantiator<Editor>?) -> Picker {
		            let editorBuilderAlias: Instantiator<Editor>? = editorBuilder // Declared as Picker.editorBuilderAlias
		            return Picker(editorBuilderAlias: editorBuilderAlias)
		        }
		        let home: Home = __safeDI_home()
		        self.init(home: home)
		    }
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesTheInlineBuild_whenAliasReaderIsBuiltAsAConstantBeneathTheCycle() async throws {
		// As `generate_writesTheInlineBuild_whenOnlyIfAvailableRenameReadsBuilderDeclaredAboveTheCycle`, but `Menu` builds `Picker` as a constant rather than through an instantiator.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    public init(home: Home) {
				        self.home = home
				    }

				    @Instantiated let home: Home
				}

				@Instantiable
				public final class Home: Instantiable {
				    public init(menuBuilder: Instantiator<Menu>, editorBuilder: Instantiator<Editor>) {
				        self.menuBuilder = menuBuilder
				        self.editorBuilder = editorBuilder
				    }

				    @Instantiated let menuBuilder: Instantiator<Menu>
				    @Instantiated let editorBuilder: Instantiator<Editor>
				}

				@Instantiable
				public final class Menu: Instantiable {
				    public init(homeBuilder: Instantiator<Home>, picker: Picker) {
				        self.homeBuilder = homeBuilder
				        self.picker = picker
				    }

				    @Instantiated let homeBuilder: Instantiator<Home>
				    @Instantiated let picker: Picker
				}

				@Instantiable
				public final class Picker: Instantiable {
				    public init(editorBuilderAlias: Instantiator<Editor>?) {
				        self.editorBuilderAlias = editorBuilderAlias
				    }

				    @Received(fulfilledByDependencyNamed: "editorBuilder", ofType: Instantiator<Editor>.self, onlyIfAvailable: true) let editorBuilderAlias: Instantiator<Editor>?
				}

				@Instantiable
				public final class Editor: Instantiable {
				    public init() {}
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles?["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_home() -> Home {
		            let editorBuilder = Instantiator<Editor>(__safeDI_editorBuilder)
		            let menuBuilder = Instantiator<Menu> {
		                __safeDI_menuBuilder(editorBuilder: editorBuilder)
		            }
		            return Home(menuBuilder: menuBuilder, editorBuilder: editorBuilder)
		        }
		        func __safeDI_menuBuilder(editorBuilder: Instantiator<Editor>?) -> Menu {
		            let homeBuilder = Instantiator<Home>(__safeDI_home)
		            let picker: Picker = __safeDI_picker(editorBuilder: editorBuilder)
		            return Menu(homeBuilder: homeBuilder, picker: picker)
		        }
		        func __safeDI_editorBuilder() -> Editor {
		            Editor()
		        }
		        func __safeDI_picker(editorBuilder: Instantiator<Editor>?) -> Picker {
		            let editorBuilderAlias: Instantiator<Editor>? = editorBuilder // Declared as Picker.editorBuilderAlias
		            return Picker(editorBuilderAlias: editorBuilderAlias)
		        }
		        let home: Home = __safeDI_home()
		        self.init(home: home)
		    }
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesTheInlineBuild_whenRootAlsoGeneratesAMock() async throws {
		// As `generate_writesTheInlineBuild_whenOnlyIfAvailableRenameReadsBuilderDeclaredAboveTheCycle`, but `Root` also generates a mock, whose tree builds the same cycle.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true, generateMock: true)
				public final class Root: Instantiable {
				    public init(home: Home) {
				        self.home = home
				    }

				    @Instantiated let home: Home
				}

				@Instantiable
				public final class Home: Instantiable {
				    public init(menuBuilder: Instantiator<Menu>, editorBuilder: Instantiator<Editor>) {
				        self.menuBuilder = menuBuilder
				        self.editorBuilder = editorBuilder
				    }

				    @Instantiated let menuBuilder: Instantiator<Menu>
				    @Instantiated let editorBuilder: Instantiator<Editor>
				}

				@Instantiable
				public final class Menu: Instantiable {
				    public init(homeBuilder: Instantiator<Home>, pickerBuilder: Instantiator<Picker>) {
				        self.homeBuilder = homeBuilder
				        self.pickerBuilder = pickerBuilder
				    }

				    @Instantiated let homeBuilder: Instantiator<Home>
				    @Instantiated let pickerBuilder: Instantiator<Picker>
				}

				@Instantiable
				public final class Picker: Instantiable {
				    public init(editorBuilderAlias: Instantiator<Editor>?) {
				        self.editorBuilderAlias = editorBuilderAlias
				    }

				    @Received(fulfilledByDependencyNamed: "editorBuilder", ofType: Instantiator<Editor>.self, onlyIfAvailable: true) let editorBuilderAlias: Instantiator<Editor>?
				}

				@Instantiable
				public final class Editor: Instantiable {
				    public init() {}
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles?["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_home() -> Home {
		            let editorBuilder = Instantiator<Editor>(__safeDI_editorBuilder)
		            let menuBuilder = Instantiator<Menu> {
		                __safeDI_menuBuilder(editorBuilder: editorBuilder)
		            }
		            return Home(menuBuilder: menuBuilder, editorBuilder: editorBuilder)
		        }
		        func __safeDI_menuBuilder(editorBuilder: Instantiator<Editor>?) -> Menu {
		            let homeBuilder = Instantiator<Home>(__safeDI_home)
		            let pickerBuilder = Instantiator<Picker> {
		                __safeDI_pickerBuilder(editorBuilder: editorBuilder)
		            }
		            return Menu(homeBuilder: homeBuilder, pickerBuilder: pickerBuilder)
		        }
		        func __safeDI_editorBuilder() -> Editor {
		            Editor()
		        }
		        func __safeDI_pickerBuilder(editorBuilder: Instantiator<Editor>?) -> Picker {
		            let editorBuilderAlias: Instantiator<Editor>? = editorBuilder // Declared as Picker.editorBuilderAlias
		            return Picker(editorBuilderAlias: editorBuilderAlias)
		        }
		        let home: Home = __safeDI_home()
		        self.init(home: home)
		    }
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesTheInlineBuild_whenTypeOnTheCycleGeneratesAMock() async throws {
		// As `generate_writesTheInlineBuild_whenOnlyIfAvailableRenameReadsBuilderDeclaredAboveTheCycle`, but `Home`, on the cycle, generates a mock.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    public init(home: Home) {
				        self.home = home
				    }

				    @Instantiated let home: Home
				}

				@Instantiable(generateMock: true)
				public final class Home: Instantiable {
				    public init(menuBuilder: Instantiator<Menu>, editorBuilder: Instantiator<Editor>) {
				        self.menuBuilder = menuBuilder
				        self.editorBuilder = editorBuilder
				    }

				    @Instantiated let menuBuilder: Instantiator<Menu>
				    @Instantiated let editorBuilder: Instantiator<Editor>
				}

				@Instantiable
				public final class Menu: Instantiable {
				    public init(homeBuilder: Instantiator<Home>, pickerBuilder: Instantiator<Picker>) {
				        self.homeBuilder = homeBuilder
				        self.pickerBuilder = pickerBuilder
				    }

				    @Instantiated let homeBuilder: Instantiator<Home>
				    @Instantiated let pickerBuilder: Instantiator<Picker>
				}

				@Instantiable
				public final class Picker: Instantiable {
				    public init(editorBuilderAlias: Instantiator<Editor>?) {
				        self.editorBuilderAlias = editorBuilderAlias
				    }

				    @Received(fulfilledByDependencyNamed: "editorBuilder", ofType: Instantiator<Editor>.self, onlyIfAvailable: true) let editorBuilderAlias: Instantiator<Editor>?
				}

				@Instantiable
				public final class Editor: Instantiable {
				    public init() {}
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles?["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_home() -> Home {
		            let editorBuilder = Instantiator<Editor>(__safeDI_editorBuilder)
		            let menuBuilder = Instantiator<Menu> {
		                __safeDI_menuBuilder(editorBuilder: editorBuilder)
		            }
		            return Home(menuBuilder: menuBuilder, editorBuilder: editorBuilder)
		        }
		        func __safeDI_menuBuilder(editorBuilder: Instantiator<Editor>?) -> Menu {
		            let homeBuilder = Instantiator<Home>(__safeDI_home)
		            let pickerBuilder = Instantiator<Picker> {
		                __safeDI_pickerBuilder(editorBuilder: editorBuilder)
		            }
		            return Menu(homeBuilder: homeBuilder, pickerBuilder: pickerBuilder)
		        }
		        func __safeDI_editorBuilder() -> Editor {
		            Editor()
		        }
		        func __safeDI_pickerBuilder(editorBuilder: Instantiator<Editor>?) -> Picker {
		            let editorBuilderAlias: Instantiator<Editor>? = editorBuilder // Declared as Picker.editorBuilderAlias
		            return Picker(editorBuilderAlias: editorBuilderAlias)
		        }
		        let home: Home = __safeDI_home()
		        self.init(home: home)
		    }
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesTheInlineBuild_whenAliasedBuilderIsASendableInstantiator() async throws {
		// As `generate_writesTheInlineBuild_whenOnlyIfAvailableRenameReadsBuilderDeclaredAboveTheCycle`, but the aliased builder is a `SendableInstantiator`.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    public init(home: Home) {
				        self.home = home
				    }

				    @Instantiated let home: Home
				}

				@Instantiable
				public final class Home: Instantiable {
				    public init(menuBuilder: Instantiator<Menu>, editorBuilder: SendableInstantiator<Editor>) {
				        self.menuBuilder = menuBuilder
				        self.editorBuilder = editorBuilder
				    }

				    @Instantiated let menuBuilder: Instantiator<Menu>
				    @Instantiated let editorBuilder: SendableInstantiator<Editor>
				}

				@Instantiable
				public final class Menu: Instantiable {
				    public init(homeBuilder: Instantiator<Home>, pickerBuilder: Instantiator<Picker>) {
				        self.homeBuilder = homeBuilder
				        self.pickerBuilder = pickerBuilder
				    }

				    @Instantiated let homeBuilder: Instantiator<Home>
				    @Instantiated let pickerBuilder: Instantiator<Picker>
				}

				@Instantiable
				public final class Picker: Instantiable {
				    public init(editorBuilderAlias: SendableInstantiator<Editor>?) {
				        self.editorBuilderAlias = editorBuilderAlias
				    }

				    @Received(fulfilledByDependencyNamed: "editorBuilder", ofType: SendableInstantiator<Editor>.self, onlyIfAvailable: true) let editorBuilderAlias: SendableInstantiator<Editor>?
				}

				@Instantiable
				public final class Editor: Instantiable {
				    public init() {}
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles?["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_home() -> Home {
		            let editorBuilder = SendableInstantiator<Editor>(__safeDI_editorBuilder)
		            let menuBuilder = Instantiator<Menu> {
		                __safeDI_menuBuilder(editorBuilder: editorBuilder)
		            }
		            return Home(menuBuilder: menuBuilder, editorBuilder: editorBuilder)
		        }
		        func __safeDI_menuBuilder(editorBuilder: SendableInstantiator<Editor>?) -> Menu {
		            let homeBuilder = Instantiator<Home>(__safeDI_home)
		            let pickerBuilder = Instantiator<Picker> {
		                __safeDI_pickerBuilder(editorBuilder: editorBuilder)
		            }
		            return Menu(homeBuilder: homeBuilder, pickerBuilder: pickerBuilder)
		        }
		        @Sendable nonisolated func __safeDI_editorBuilder() -> Editor {
		            Editor()
		        }
		        func __safeDI_pickerBuilder(editorBuilder: SendableInstantiator<Editor>?) -> Picker {
		            let editorBuilderAlias: SendableInstantiator<Editor>? = editorBuilder // Declared as Picker.editorBuilderAlias
		            return Picker(editorBuilderAlias: editorBuilderAlias)
		        }
		        let home: Home = __safeDI_home()
		        self.init(home: home)
		    }
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesTheInlineBuild_whenAliasedBuilderIsAnErasedInstantiator() async throws {
		// As `generate_writesTheInlineBuild_whenOnlyIfAvailableRenameReadsBuilderDeclaredAboveTheCycle`, but the aliased builder is an `ErasedInstantiator` that forwards nothing.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    public init(home: Home) {
				        self.home = home
				    }

				    @Instantiated let home: Home
				}

				@Instantiable
				public final class Home: Instantiable {
				    public init(menuBuilder: Instantiator<Menu>, editorBuilder: ErasedInstantiator<(), Editor>) {
				        self.menuBuilder = menuBuilder
				        self.editorBuilder = editorBuilder
				    }

				    @Instantiated let menuBuilder: Instantiator<Menu>
				    @Instantiated let editorBuilder: ErasedInstantiator<(), Editor>
				}

				@Instantiable
				public final class Menu: Instantiable {
				    public init(homeBuilder: Instantiator<Home>, pickerBuilder: Instantiator<Picker>) {
				        self.homeBuilder = homeBuilder
				        self.pickerBuilder = pickerBuilder
				    }

				    @Instantiated let homeBuilder: Instantiator<Home>
				    @Instantiated let pickerBuilder: Instantiator<Picker>
				}

				@Instantiable
				public final class Picker: Instantiable {
				    public init(editorBuilderAlias: ErasedInstantiator<(), Editor>?) {
				        self.editorBuilderAlias = editorBuilderAlias
				    }

				    @Received(fulfilledByDependencyNamed: "editorBuilder", ofType: ErasedInstantiator<(), Editor>.self, onlyIfAvailable: true) let editorBuilderAlias: ErasedInstantiator<(), Editor>?
				}

				@Instantiable
				public final class Editor: Instantiable {
				    public init() {}
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles?["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_home() -> Home {
		            let editorBuilder = ErasedInstantiator<(), Editor>(__safeDI_editorBuilder)
		            let menuBuilder = Instantiator<Menu> {
		                __safeDI_menuBuilder(editorBuilder: editorBuilder)
		            }
		            return Home(menuBuilder: menuBuilder, editorBuilder: editorBuilder)
		        }
		        func __safeDI_menuBuilder(editorBuilder: ErasedInstantiator<(), Editor>?) -> Menu {
		            let homeBuilder = Instantiator<Home>(__safeDI_home)
		            let pickerBuilder = Instantiator<Picker> {
		                __safeDI_pickerBuilder(editorBuilder: editorBuilder)
		            }
		            return Menu(homeBuilder: homeBuilder, pickerBuilder: pickerBuilder)
		        }
		        func __safeDI_editorBuilder() -> Editor {
		            Editor()
		        }
		        func __safeDI_pickerBuilder(editorBuilder: ErasedInstantiator<(), Editor>?) -> Picker {
		            let editorBuilderAlias: ErasedInstantiator<(), Editor>? = editorBuilder // Declared as Picker.editorBuilderAlias
		            return Picker(editorBuilderAlias: editorBuilderAlias)
		        }
		        let home: Home = __safeDI_home()
		        self.init(home: home)
		    }
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesTheInlineBuild_whenAliasedBuilderIsASendableErasedInstantiator() async throws {
		// As `generate_writesTheInlineBuild_whenOnlyIfAvailableRenameReadsBuilderDeclaredAboveTheCycle`, but the aliased builder is a `SendableErasedInstantiator` that forwards nothing.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    public init(home: Home) {
				        self.home = home
				    }

				    @Instantiated let home: Home
				}

				@Instantiable
				public final class Home: Instantiable {
				    public init(menuBuilder: Instantiator<Menu>, editorBuilder: SendableErasedInstantiator<(), Editor>) {
				        self.menuBuilder = menuBuilder
				        self.editorBuilder = editorBuilder
				    }

				    @Instantiated let menuBuilder: Instantiator<Menu>
				    @Instantiated let editorBuilder: SendableErasedInstantiator<(), Editor>
				}

				@Instantiable
				public final class Menu: Instantiable {
				    public init(homeBuilder: Instantiator<Home>, pickerBuilder: Instantiator<Picker>) {
				        self.homeBuilder = homeBuilder
				        self.pickerBuilder = pickerBuilder
				    }

				    @Instantiated let homeBuilder: Instantiator<Home>
				    @Instantiated let pickerBuilder: Instantiator<Picker>
				}

				@Instantiable
				public final class Picker: Instantiable {
				    public init(editorBuilderAlias: SendableErasedInstantiator<(), Editor>?) {
				        self.editorBuilderAlias = editorBuilderAlias
				    }

				    @Received(fulfilledByDependencyNamed: "editorBuilder", ofType: SendableErasedInstantiator<(), Editor>.self, onlyIfAvailable: true) let editorBuilderAlias: SendableErasedInstantiator<(), Editor>?
				}

				@Instantiable
				public final class Editor: Instantiable {
				    public init() {}
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles?["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_home() -> Home {
		            let editorBuilder = SendableErasedInstantiator<(), Editor>(__safeDI_editorBuilder)
		            let menuBuilder = Instantiator<Menu> {
		                __safeDI_menuBuilder(editorBuilder: editorBuilder)
		            }
		            return Home(menuBuilder: menuBuilder, editorBuilder: editorBuilder)
		        }
		        func __safeDI_menuBuilder(editorBuilder: SendableErasedInstantiator<(), Editor>?) -> Menu {
		            let homeBuilder = Instantiator<Home>(__safeDI_home)
		            let pickerBuilder = Instantiator<Picker> {
		                __safeDI_pickerBuilder(editorBuilder: editorBuilder)
		            }
		            return Menu(homeBuilder: homeBuilder, pickerBuilder: pickerBuilder)
		        }
		        @Sendable nonisolated func __safeDI_editorBuilder() -> Editor {
		            Editor()
		        }
		        func __safeDI_pickerBuilder(editorBuilder: SendableErasedInstantiator<(), Editor>?) -> Picker {
		            let editorBuilderAlias: SendableErasedInstantiator<(), Editor>? = editorBuilder // Declared as Picker.editorBuilderAlias
		            return Picker(editorBuilderAlias: editorBuilderAlias)
		        }
		        let home: Home = __safeDI_home()
		        self.init(home: home)
		    }
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesTheInlineBuild_whenAliasedValueIsLazilyInstantiated() async throws {
		// As `generate_writesTheInlineBuild_whenOnlyIfAvailableRenameReadsBuilderDeclaredAboveTheCycle`, but the aliased value is a `LazilyInstantiated`.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    public init(home: Home) {
				        self.home = home
				    }

				    @Instantiated let home: Home
				}

				@Instantiable
				public final class Home: Instantiable {
				    public init(menuBuilder: Instantiator<Menu>, editorBuilder: LazilyInstantiated<Editor>) {
				        self.menuBuilder = menuBuilder
				        self.editorBuilder = editorBuilder
				    }

				    @Instantiated let menuBuilder: Instantiator<Menu>
				    @Instantiated let editorBuilder: LazilyInstantiated<Editor>
				}

				@Instantiable
				public final class Menu: Instantiable {
				    public init(homeBuilder: Instantiator<Home>, pickerBuilder: Instantiator<Picker>) {
				        self.homeBuilder = homeBuilder
				        self.pickerBuilder = pickerBuilder
				    }

				    @Instantiated let homeBuilder: Instantiator<Home>
				    @Instantiated let pickerBuilder: Instantiator<Picker>
				}

				@Instantiable
				public final class Picker: Instantiable {
				    public init(editorBuilderAlias: LazilyInstantiated<Editor>?) {
				        self.editorBuilderAlias = editorBuilderAlias
				    }

				    @Received(fulfilledByDependencyNamed: "editorBuilder", ofType: LazilyInstantiated<Editor>.self, onlyIfAvailable: true) let editorBuilderAlias: LazilyInstantiated<Editor>?
				}

				@Instantiable
				public final class Editor: Instantiable {
				    public init() {}
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles?["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_home() -> Home {
		            func __safeDI_editorBuilder() -> Editor {
		                Editor()
		            }
		            let editorBuilder = LazilyInstantiated<Editor>(__safeDI_editorBuilder)
		            func __safeDI_menuBuilder(editorBuilder: LazilyInstantiated<Editor>?) -> Menu {
		                func __safeDI_homeBuilder() -> Home {
		                    func __safeDI_editorBuilder() -> Editor {
		                        Editor()
		                    }
		                    let editorBuilder = LazilyInstantiated<Editor>(__safeDI_editorBuilder)
		                    let menuBuilder = Instantiator<Menu> {
		                        __safeDI_menuBuilder(editorBuilder: editorBuilder)
		                    }
		                    return Home(menuBuilder: menuBuilder, editorBuilder: editorBuilder)
		                }
		                let homeBuilder = Instantiator<Home>(__safeDI_homeBuilder)
		                func __safeDI_pickerBuilder() -> Picker {
		                    let editorBuilderAlias: LazilyInstantiated<Editor>? = editorBuilder // Declared as Picker.editorBuilderAlias
		                    return Picker(editorBuilderAlias: editorBuilderAlias)
		                }
		                let pickerBuilder = Instantiator<Picker>(__safeDI_pickerBuilder)
		                return Menu(homeBuilder: homeBuilder, pickerBuilder: pickerBuilder)
		            }
		            let menuBuilder = Instantiator<Menu> {
		                __safeDI_menuBuilder(editorBuilder: editorBuilder)
		            }
		            return Home(menuBuilder: menuBuilder, editorBuilder: editorBuilder)
		        }
		        let home: Home = __safeDI_home()
		        self.init(home: home)
		    }
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesTheInlineBuild_whenAliasedValueIsSendableLazilyInstantiated() async throws {
		// As `generate_writesTheInlineBuild_whenOnlyIfAvailableRenameReadsBuilderDeclaredAboveTheCycle`, but the aliased value is a `SendableLazilyInstantiated`.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    public init(home: Home) {
				        self.home = home
				    }

				    @Instantiated let home: Home
				}

				@Instantiable
				public final class Home: Instantiable {
				    public init(menuBuilder: Instantiator<Menu>, editorBuilder: SendableLazilyInstantiated<Editor>) {
				        self.menuBuilder = menuBuilder
				        self.editorBuilder = editorBuilder
				    }

				    @Instantiated let menuBuilder: Instantiator<Menu>
				    @Instantiated let editorBuilder: SendableLazilyInstantiated<Editor>
				}

				@Instantiable
				public final class Menu: Instantiable {
				    public init(homeBuilder: Instantiator<Home>, pickerBuilder: Instantiator<Picker>) {
				        self.homeBuilder = homeBuilder
				        self.pickerBuilder = pickerBuilder
				    }

				    @Instantiated let homeBuilder: Instantiator<Home>
				    @Instantiated let pickerBuilder: Instantiator<Picker>
				}

				@Instantiable
				public final class Picker: Instantiable {
				    public init(editorBuilderAlias: SendableLazilyInstantiated<Editor>?) {
				        self.editorBuilderAlias = editorBuilderAlias
				    }

				    @Received(fulfilledByDependencyNamed: "editorBuilder", ofType: SendableLazilyInstantiated<Editor>.self, onlyIfAvailable: true) let editorBuilderAlias: SendableLazilyInstantiated<Editor>?
				}

				@Instantiable
				public final class Editor: Instantiable {
				    public init() {}
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles?["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_home() -> Home {
		            @Sendable nonisolated func __safeDI_editorBuilder() -> Editor {
		                Editor()
		            }
		            let editorBuilder = SendableLazilyInstantiated<Editor>(__safeDI_editorBuilder)
		            func __safeDI_menuBuilder(editorBuilder: SendableLazilyInstantiated<Editor>?) -> Menu {
		                func __safeDI_homeBuilder() -> Home {
		                    @Sendable nonisolated func __safeDI_editorBuilder() -> Editor {
		                        Editor()
		                    }
		                    let editorBuilder = SendableLazilyInstantiated<Editor>(__safeDI_editorBuilder)
		                    let menuBuilder = Instantiator<Menu> {
		                        __safeDI_menuBuilder(editorBuilder: editorBuilder)
		                    }
		                    return Home(menuBuilder: menuBuilder, editorBuilder: editorBuilder)
		                }
		                let homeBuilder = Instantiator<Home>(__safeDI_homeBuilder)
		                func __safeDI_pickerBuilder() -> Picker {
		                    let editorBuilderAlias: SendableLazilyInstantiated<Editor>? = editorBuilder // Declared as Picker.editorBuilderAlias
		                    return Picker(editorBuilderAlias: editorBuilderAlias)
		                }
		                let pickerBuilder = Instantiator<Picker>(__safeDI_pickerBuilder)
		                return Menu(homeBuilder: homeBuilder, pickerBuilder: pickerBuilder)
		            }
		            let menuBuilder = Instantiator<Menu> {
		                __safeDI_menuBuilder(editorBuilder: editorBuilder)
		            }
		            return Home(menuBuilder: menuBuilder, editorBuilder: editorBuilder)
		        }
		        let home: Home = __safeDI_home()
		        self.init(home: home)
		    }
		}
		""")
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
