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
/// the graph `SafeDIToolOnlyIfAvailableRenameTests` pins and pins the code the inline build writes, which 2.4.5 and 2.4.6 write too: the rename reads the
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
	mutating func generate_writesTheInlineBuild_whenAliasReaderIsBuiltAsAConstantBeneathTheCycle() async throws {
		// As `SafeDIToolOnlyIfAvailableRenameTests`' `run_bindsOnlyIfAvailableAliasFromCycleMembersOptionalParameter_whenAliasingTypeIsBuiltBeneathCycleMemberOffTheCycle`, but `Menu` builds `Picker` as a constant rather than through an instantiator.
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
		// As `SafeDIToolOnlyIfAvailableRenameTests`' `run_bindsOnlyIfAvailableAliasFromCycleMembersOptionalParameter_whenAliasingTypeIsBuiltBeneathCycleMemberOffTheCycle`, but `Root` also generates a mock, whose tree builds the same cycle.
		// The mock takes the configuration of each place a cycle enters (`__safeDI_Entered`), where 2.4.6's walk nests a function per
		// path.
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

		#expect(output.generatedFiles?["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            home: Home.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                home: home
		            )
		        }

		        var home: Home.SafeDIMockConfiguration { __safeDI_storage.home }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                home: Home.SafeDIMockConfiguration
		            ) {
		                self.home = home
		            }

		            let home: Home.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_home(__safeDI_entered: __safeDI_Entered<Home.SafeDIMockConfiguration>) -> Home {
		            let editorBuilder = Instantiator<Editor> {
		                __safeDI_editorBuilder(safeDIBuilder: __safeDI_entered.configuration.editorBuilder)
		            }
		            let menuBuilder = Instantiator<Menu> {
		                __safeDI_menuBuilder(editorBuilder: editorBuilder, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.menuBuilder))
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(menuBuilder, editorBuilder) } else { Home(menuBuilder: menuBuilder, editorBuilder: editorBuilder) }
		        }
		        func __safeDI_menuBuilder(editorBuilder: Instantiator<Editor>?, __safeDI_entered: __safeDI_Entered<Menu.SafeDIMockConfiguration>) -> Menu {
		            let homeBuilder = Instantiator<Home> {
		                __safeDI_home(__safeDI_entered: __safeDI_entered.entering(1, Home.SafeDIMockConfiguration(), nearestOfType: true))
		            }
		            let pickerBuilder = Instantiator<Picker> {
		                __safeDI_pickerBuilder(editorBuilder: editorBuilder, safeDIBuilder: __safeDI_entered.configuration.pickerBuilder)
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(homeBuilder, pickerBuilder) } else { Menu(homeBuilder: homeBuilder, pickerBuilder: pickerBuilder) }
		        }
		        func __safeDI_editorBuilder(safeDIBuilder: (() -> Editor)?) -> Editor {
		            if let safeDIBuilder { safeDIBuilder() } else { Editor() }
		        }
		        func __safeDI_pickerBuilder(editorBuilder: Instantiator<Editor>?, safeDIBuilder: ((Instantiator<Editor>?) -> Picker)?) -> Picker {
		            let editorBuilderAlias: Instantiator<Editor>? = editorBuilder // Declared as Picker.editorBuilderAlias
		            return if let safeDIBuilder { safeDIBuilder(editorBuilderAlias) } else { Picker(editorBuilderAlias: editorBuilderAlias) }
		        }
		        let home: Home = __safeDI_home(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.home))
		        return Root(home: home)
		    }
		}
		#endif
		""")

		#expect(output.generatedFiles?["SafeDIMockConfiguration.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Menu {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            pickerBuilder: ((Instantiator<Editor>?) -> Picker)? = nil,
		            _ safeDIBuilder: ((Instantiator<Home>, Instantiator<Picker>) -> Menu)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                pickerBuilder: pickerBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var pickerBuilder: ((Instantiator<Editor>?) -> Picker)? { __safeDI_storage.pickerBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<Home>, Instantiator<Picker>) -> Menu)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                pickerBuilder: ((Instantiator<Editor>?) -> Picker)?,
		                safeDIBuilder: ((Instantiator<Home>, Instantiator<Picker>) -> Menu)?
		            ) {
		                self.pickerBuilder = pickerBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let pickerBuilder: ((Instantiator<Editor>?) -> Picker)?
		            let safeDIBuilder: ((Instantiator<Home>, Instantiator<Picker>) -> Menu)?
		        }
		    }
		}

		extension Home {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            editorBuilder: (() -> Editor)? = nil,
		            menuBuilder: Menu.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Instantiator<Menu>, Instantiator<Editor>) -> Home)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                editorBuilder: editorBuilder,
		                menuBuilder: menuBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var editorBuilder: (() -> Editor)? { __safeDI_storage.editorBuilder }
		        var menuBuilder: Menu.SafeDIMockConfiguration { __safeDI_storage.menuBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<Menu>, Instantiator<Editor>) -> Home)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                editorBuilder: (() -> Editor)?,
		                menuBuilder: Menu.SafeDIMockConfiguration,
		                safeDIBuilder: ((Instantiator<Menu>, Instantiator<Editor>) -> Home)?
		            ) {
		                self.editorBuilder = editorBuilder
		                self.menuBuilder = menuBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let editorBuilder: (() -> Editor)?
		            let menuBuilder: Menu.SafeDIMockConfiguration
		            let safeDIBuilder: ((Instantiator<Menu>, Instantiator<Editor>) -> Home)?
		        }
		    }
		}

		nonisolated final class __safeDI_Made<Configuration> {
		    init(_ make: @escaping () -> Configuration) {
		        self.make = make
		    }
		    var configuration: Configuration {
		        if let kept { return kept }
		        let made = make()
		        kept = made
		        return made
		    }
		    private var kept: Configuration?
		    let make: () -> Configuration
		}
		nonisolated struct __safeDI_Configured<Configuration> {
		    let made: __safeDI_Made<Configuration>
		}
		nonisolated final class __safeDI_Place {
		    let slot: Int?
		    let isNearestOfType: Bool
		    let configured: Any
		    let above: __safeDI_Place?
		    let jump: __safeDI_Place?
		    let nearestOfTypeAbove: __safeDI_Place?
		    let configuredType: ObjectIdentifier
		    let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		    let depth: Int
		    let entered0: UInt64
		    init(slot: Int?, isNearestOfType: Bool, configured: Any, above: __safeDI_Place?) {
		        self.slot = slot
		        self.isNearestOfType = isNearestOfType
		        self.configured = configured
		        self.above = above
		        let depthAbove = above?.depth ?? 0
		        let near = above?.jump
		        let nearDepth = near?.depth ?? 0
		        depth = depthAbove + 1
		        jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		        let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		        nearestOfTypeAbove = nearestAbove
		        configuredType = ObjectIdentifier(type(of: configured))
		        if isNearestOfType, let nearestAbove {
		            var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		            nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		            nearestOfEachTypeAbove = nearestOfEachType
		        } else {
		            nearestOfEachTypeAbove = [:]
		        }
		        let word = slot.map { $0 >> 6 } ?? -1
		        let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		        entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		    }
		    func has(_ slot: Int) -> Bool {
		        let bit: UInt64 = 1 << UInt64(slot & 63)
		        switch slot >> 6 {
		        case 0: return entered0 & bit != 0
		        default: return false
		        }
		    }
		}
		nonisolated struct __safeDI_Entered<Configuration> {
		    init(configuration: @autoclosure @escaping () -> Configuration, top: __safeDI_Place? = nil) {
		        self.init(made: __safeDI_Made(configuration), top: top)
		    }
		    init(made: __safeDI_Made<Configuration>, top: __safeDI_Place?) {
		        self.made = made
		        self.top = top
		    }
		    let made: __safeDI_Made<Configuration>
		    var configuration: Configuration { made.configuration }
		    let top: __safeDI_Place?
		    func nearest<Handed>(_: Handed.Type) -> __safeDI_Made<Handed>? {
		        let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		        var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		        if let candidate = place, candidate.configuredType != type {
		            place = candidate.nearestOfEachTypeAbove[type]
		        }
		        guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
		        return found.made
		    }
		    func entering<Handed>(_ slot: Int, _ handed: @autoclosure @escaping () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		        if var place = top, place.has(slot) {
		            while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                place = next
		            }
		            if let found = place.configured as? __safeDI_Configured<Handed> {
		                return .init(made: found.made, top: place)
		            }
		        }
		        if nearestOfType, let nearest = nearest(Handed.self) {
		            return .init(made: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(made: nearest), above: top))
		        }
		        let made = __safeDI_Made(handed)
		        return .init(made: made, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(made: made), above: top))
		    }
		    func enteringNearest<Handed>(_ handed: @autoclosure @escaping () -> Handed) -> __safeDI_Entered<Handed> {
		        let made = __safeDI_Made(handed)
		        return .init(made: made, top: __safeDI_Place(slot: nil, isNearestOfType: true, configured: __safeDI_Configured(made: made), above: top))
		    }
		}
		#endif

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesTheInlineBuild_whenTypeOnTheCycleGeneratesAMock() async throws {
		// As `SafeDIToolOnlyIfAvailableRenameTests`' `run_bindsOnlyIfAvailableAliasFromCycleMembersOptionalParameter_whenAliasingTypeIsBuiltBeneathCycleMemberOffTheCycle`, but `Home`, on the cycle, generates a mock.
		// The mock takes the configuration of each place a cycle enters (`__safeDI_Entered`), where 2.4.6's walk nests a function per
		// path.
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

		#expect(output.generatedFiles?["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Home {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            editorBuilder: (() -> Editor)? = nil,
		            menuBuilder: Menu.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                editorBuilder: editorBuilder,
		                menuBuilder: menuBuilder
		            )
		        }

		        var editorBuilder: (() -> Editor)? { __safeDI_storage.editorBuilder }
		        var menuBuilder: Menu.SafeDIMockConfiguration { __safeDI_storage.menuBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                editorBuilder: (() -> Editor)?,
		                menuBuilder: Menu.SafeDIMockConfiguration
		            ) {
		                self.editorBuilder = editorBuilder
		                self.menuBuilder = menuBuilder
		            }

		            let editorBuilder: (() -> Editor)?
		            let menuBuilder: Menu.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Home {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_editorBuilder(safeDIBuilder: (() -> Editor)?) -> Editor {
		            if let safeDIBuilder { safeDIBuilder() } else { Editor() }
		        }
		        let editorBuilder = Instantiator<Editor> {
		            __safeDI_editorBuilder(safeDIBuilder: safeDIOverrides.editorBuilder)
		        }
		        func __safeDI_menuBuilder(editorBuilder: Instantiator<Editor>?, __safeDI_entered: __safeDI_Entered<Menu.SafeDIMockConfiguration>) -> Menu {
		            let homeBuilder = Instantiator<Home> {
		                __safeDI_homeBuilder(__safeDI_entered: __safeDI_entered.entering(1, Home.SafeDIMockConfiguration()))
		            }
		            let pickerBuilder = Instantiator<Picker> {
		                __safeDI_pickerBuilder(editorBuilder: editorBuilder, safeDIBuilder: __safeDI_entered.configuration.pickerBuilder)
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(homeBuilder, pickerBuilder) } else { Menu(homeBuilder: homeBuilder, pickerBuilder: pickerBuilder) }
		        }
		        func __safeDI_homeBuilder(__safeDI_entered: __safeDI_Entered<Home.SafeDIMockConfiguration>) -> Home {
		            let editorBuilder = Instantiator<Editor> {
		                __safeDI_editorBuilder(safeDIBuilder: __safeDI_entered.configuration.editorBuilder)
		            }
		            let menuBuilder = Instantiator<Menu> {
		                __safeDI_menuBuilder(editorBuilder: editorBuilder, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.menuBuilder))
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(menuBuilder, editorBuilder) } else { Home(menuBuilder: menuBuilder, editorBuilder: editorBuilder) }
		        }
		        func __safeDI_pickerBuilder(editorBuilder: Instantiator<Editor>?, safeDIBuilder: ((Instantiator<Editor>?) -> Picker)?) -> Picker {
		            let editorBuilderAlias: Instantiator<Editor>? = editorBuilder // Declared as Picker.editorBuilderAlias
		            return if let safeDIBuilder { safeDIBuilder(editorBuilderAlias) } else { Picker(editorBuilderAlias: editorBuilderAlias) }
		        }
		        let menuBuilder = Instantiator<Menu> {
		            __safeDI_menuBuilder(editorBuilder: editorBuilder, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.menuBuilder))
		        }
		        return Home(menuBuilder: menuBuilder, editorBuilder: editorBuilder)
		    }
		}
		#endif

		#if DEBUG
		extension Home {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            editorBuilder: (() -> Editor)? = nil,
		            menuBuilder: Menu.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Instantiator<Menu>, Instantiator<Editor>) -> Home)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                editorBuilder: editorBuilder,
		                menuBuilder: menuBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var editorBuilder: (() -> Editor)? { __safeDI_storage.editorBuilder }
		        var menuBuilder: Menu.SafeDIMockConfiguration { __safeDI_storage.menuBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<Menu>, Instantiator<Editor>) -> Home)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                editorBuilder: (() -> Editor)?,
		                menuBuilder: Menu.SafeDIMockConfiguration,
		                safeDIBuilder: ((Instantiator<Menu>, Instantiator<Editor>) -> Home)?
		            ) {
		                self.editorBuilder = editorBuilder
		                self.menuBuilder = menuBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let editorBuilder: (() -> Editor)?
		            let menuBuilder: Menu.SafeDIMockConfiguration
		            let safeDIBuilder: ((Instantiator<Menu>, Instantiator<Editor>) -> Home)?
		        }
		    }
		}
		#endif
		""")

		#expect(output.generatedFiles?["SafeDIMockConfiguration.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Menu {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            pickerBuilder: ((Instantiator<Editor>?) -> Picker)? = nil,
		            _ safeDIBuilder: ((Instantiator<Home>, Instantiator<Picker>) -> Menu)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                pickerBuilder: pickerBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var pickerBuilder: ((Instantiator<Editor>?) -> Picker)? { __safeDI_storage.pickerBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<Home>, Instantiator<Picker>) -> Menu)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                pickerBuilder: ((Instantiator<Editor>?) -> Picker)?,
		                safeDIBuilder: ((Instantiator<Home>, Instantiator<Picker>) -> Menu)?
		            ) {
		                self.pickerBuilder = pickerBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let pickerBuilder: ((Instantiator<Editor>?) -> Picker)?
		            let safeDIBuilder: ((Instantiator<Home>, Instantiator<Picker>) -> Menu)?
		        }
		    }
		}

		nonisolated final class __safeDI_Made<Configuration> {
		    init(_ make: @escaping () -> Configuration) {
		        self.make = make
		    }
		    var configuration: Configuration {
		        if let kept { return kept }
		        let made = make()
		        kept = made
		        return made
		    }
		    private var kept: Configuration?
		    let make: () -> Configuration
		}
		nonisolated struct __safeDI_Configured<Configuration> {
		    let made: __safeDI_Made<Configuration>
		}
		nonisolated final class __safeDI_Place {
		    let slot: Int?
		    let isNearestOfType: Bool
		    let configured: Any
		    let above: __safeDI_Place?
		    let jump: __safeDI_Place?
		    let nearestOfTypeAbove: __safeDI_Place?
		    let configuredType: ObjectIdentifier
		    let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		    let depth: Int
		    let entered0: UInt64
		    init(slot: Int?, isNearestOfType: Bool, configured: Any, above: __safeDI_Place?) {
		        self.slot = slot
		        self.isNearestOfType = isNearestOfType
		        self.configured = configured
		        self.above = above
		        let depthAbove = above?.depth ?? 0
		        let near = above?.jump
		        let nearDepth = near?.depth ?? 0
		        depth = depthAbove + 1
		        jump = depthAbove - nearDepth == nearDepth - (near?.jump?.depth ?? 0) ? near?.jump : above
		        let nearestAbove = above.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		        nearestOfTypeAbove = nearestAbove
		        configuredType = ObjectIdentifier(type(of: configured))
		        if isNearestOfType, let nearestAbove {
		            var nearestOfEachType = nearestAbove.nearestOfEachTypeAbove
		            nearestOfEachType[nearestAbove.configuredType] = nearestAbove
		            nearestOfEachTypeAbove = nearestOfEachType
		        } else {
		            nearestOfEachTypeAbove = [:]
		        }
		        let word = slot.map { $0 >> 6 } ?? -1
		        let bit: UInt64 = slot.map { 1 << UInt64($0 & 63) } ?? 0
		        entered0 = (above?.entered0 ?? 0) | (word == 0 ? bit : 0)
		    }
		    func has(_ slot: Int) -> Bool {
		        let bit: UInt64 = 1 << UInt64(slot & 63)
		        switch slot >> 6 {
		        case 0: return entered0 & bit != 0
		        default: return false
		        }
		    }
		}
		nonisolated struct __safeDI_Entered<Configuration> {
		    init(configuration: @autoclosure @escaping () -> Configuration, top: __safeDI_Place? = nil) {
		        self.init(made: __safeDI_Made(configuration), top: top)
		    }
		    init(made: __safeDI_Made<Configuration>, top: __safeDI_Place?) {
		        self.made = made
		        self.top = top
		    }
		    let made: __safeDI_Made<Configuration>
		    var configuration: Configuration { made.configuration }
		    let top: __safeDI_Place?
		    func nearest<Handed>(_: Handed.Type) -> __safeDI_Made<Handed>? {
		        let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		        var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		        if let candidate = place, candidate.configuredType != type {
		            place = candidate.nearestOfEachTypeAbove[type]
		        }
		        guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
		        return found.made
		    }
		    func entering<Handed>(_ slot: Int, _ handed: @autoclosure @escaping () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		        if var place = top, place.has(slot) {
		            while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                place = next
		            }
		            if let found = place.configured as? __safeDI_Configured<Handed> {
		                return .init(made: found.made, top: place)
		            }
		        }
		        if nearestOfType, let nearest = nearest(Handed.self) {
		            return .init(made: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(made: nearest), above: top))
		        }
		        let made = __safeDI_Made(handed)
		        return .init(made: made, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(made: made), above: top))
		    }
		}
		#endif

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesTheInlineBuild_whenAliasedBuilderIsASendableInstantiator() async throws {
		// As `SafeDIToolOnlyIfAvailableRenameTests`' `run_bindsOnlyIfAvailableAliasFromCycleMembersOptionalParameter_whenAliasingTypeIsBuiltBeneathCycleMemberOffTheCycle`, but the aliased builder is a `SendableInstantiator`.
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
		// As `SafeDIToolOnlyIfAvailableRenameTests`' `run_bindsOnlyIfAvailableAliasFromCycleMembersOptionalParameter_whenAliasingTypeIsBuiltBeneathCycleMemberOffTheCycle`, but the aliased builder is an `ErasedInstantiator` that forwards nothing.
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
				    @Instantiated(fulfilledByType: "Editor") let editorBuilder: ErasedInstantiator<(), Editor>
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
		// As `SafeDIToolOnlyIfAvailableRenameTests`' `run_bindsOnlyIfAvailableAliasFromCycleMembersOptionalParameter_whenAliasingTypeIsBuiltBeneathCycleMemberOffTheCycle`, but the aliased builder is a `SendableErasedInstantiator` that forwards nothing.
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
				    @Instantiated(fulfilledByType: "Editor") let editorBuilder: SendableErasedInstantiator<(), Editor>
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

	// MARK: Private

	private var filesToDelete: [URL]
}
