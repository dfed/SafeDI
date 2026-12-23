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
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// The shapes the capture check's fold over the per-type facts must judge as the walk of each chain judges them today
/// (`ScopeGenerator.nonSendableWrapperCaptures`): one declaration's `@Sendable` builder function reached from parents
/// that each declare the wrapper it captures, which are two bodies and two errors; a type built inside a `@Sendable`
/// function at one place and outside every one at another, which only the first place reports; and a receive only if
/// available of a sibling built after the receiver's type, which is passed `nil` and captures nothing.
struct SafeDIToolSendableCaptureShapeTests: ~Copyable {
	// MARK: Initialization

	init() throws {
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
	mutating func run_namesEachParentsDeclarationInOneReport_whenParentsOfOneSendableBuilderEachDeclareWrapperItCaptures() async {
		// `ScreenA` and `ScreenB` declare one `settingsBuilder`, whose function captures each parent's own `childBuilder`:
		// the receive is reported once, along its shortest chain, and its remedy names both declarations.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Settings.swift"]):7:5: error: @Received property `childBuilder: Instantiator<Child>` cannot be received inside a `@Sendable` function in chain: Root -> ScreenA -> Settings. SafeDI builds `settingsBuilder: SendableInstantiator<Settings>` on `ScreenA` in a `@Sendable` function, which cannot capture `childBuilder: Instantiator<Child>` on `ScreenA`, because `Instantiator<Child>` is not `Sendable`. Declare `childBuilder` on `ScreenA` and `ScreenB`, and this property, as `SendableInstantiator<Child>` to fix. `SendableInstantiator<Child>` builds `Child` in a `@Sendable` function, so what the tree of `Child` receives from outside that function must be `Sendable` too. Or, where it need not be `Sendable`, declare `settingsBuilder` on `ScreenA` as `Instantiator<Settings>`.
				\(fixtures["ScreenA.swift"]):7:5: note: `childBuilder: Instantiator<Child>` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(screenA: ScreenA, screenB: ScreenB) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let screenA: ScreenA
					    @Instantiated let screenB: ScreenB
					}
					""",
					"""
					@Instantiable
					public final class ScreenA: Instantiable {
					    public init(childBuilder: Instantiator<Child>, settingsBuilder: SendableInstantiator<Settings>) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let childBuilder: Instantiator<Child>
					    @Instantiated let settingsBuilder: SendableInstantiator<Settings>
					}
					""",
					"""
					@Instantiable
					public final class ScreenB: Instantiable {
					    public init(childBuilder: Instantiator<Child>, settingsBuilder: SendableInstantiator<Settings>) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let childBuilder: Instantiator<Child>
					    @Instantiated let settingsBuilder: SendableInstantiator<Settings>
					}
					""",
					Self.child,
					Self.settings,
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_namesBothParentsInEachReport_whenTwoParentsEachBuildTwoSendableReadersOfWrapperTheyDeclare() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Profile.swift"]):7:5: error: @Received property `childBuilder: Instantiator<Child>` cannot be received inside a `@Sendable` function in chain: Root -> ScreenA -> Profile. SafeDI builds `profileBuilder: SendableInstantiator<Profile>` on `ScreenA` in a `@Sendable` function, which cannot capture `childBuilder: Instantiator<Child>` on `ScreenA`, because `Instantiator<Child>` is not `Sendable`. Declare `childBuilder` on `ScreenA` and `ScreenB`, and this property, as `SendableInstantiator<Child>` to fix. `SendableInstantiator<Child>` builds `Child` in a `@Sendable` function, so what the tree of `Child` receives from outside that function must be `Sendable` too. Or, where it need not be `Sendable`, declare `profileBuilder` on `ScreenA` as `Instantiator<Profile>`.
				\(fixtures["ScreenA.swift"]):7:5: note: `childBuilder: Instantiator<Child>` is declared here
				\(fixtures["Settings.swift"]):7:5: error: @Received property `childBuilder: Instantiator<Child>` cannot be received inside a `@Sendable` function in chain: Root -> ScreenA -> Settings. SafeDI builds `settingsBuilder: SendableInstantiator<Settings>` on `ScreenA` in a `@Sendable` function, which cannot capture `childBuilder: Instantiator<Child>` on `ScreenA`, because `Instantiator<Child>` is not `Sendable`. Declare `childBuilder` on `ScreenA` and `ScreenB`, and this property, as `SendableInstantiator<Child>` to fix. `SendableInstantiator<Child>` builds `Child` in a `@Sendable` function, so what the tree of `Child` receives from outside that function must be `Sendable` too. Or, where it need not be `Sendable`, declare `settingsBuilder` on `ScreenA` as `Instantiator<Settings>`.
				\(fixtures["ScreenA.swift"]):7:5: note: `childBuilder: Instantiator<Child>` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(screenA: ScreenA, screenB: ScreenB) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let screenA: ScreenA
					    @Instantiated let screenB: ScreenB
					}
					""",
					"""
					@Instantiable
					public final class ScreenA: Instantiable {
					    public init(childBuilder: Instantiator<Child>, settingsBuilder: SendableInstantiator<Settings>, profileBuilder: SendableInstantiator<Profile>) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let childBuilder: Instantiator<Child>
					    @Instantiated let settingsBuilder: SendableInstantiator<Settings>
					    @Instantiated let profileBuilder: SendableInstantiator<Profile>
					}
					""",
					"""
					@Instantiable
					public final class ScreenB: Instantiable {
					    public init(childBuilder: Instantiator<Child>, settingsBuilder: SendableInstantiator<Settings>, profileBuilder: SendableInstantiator<Profile>) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let childBuilder: Instantiator<Child>
					    @Instantiated let settingsBuilder: SendableInstantiator<Settings>
					    @Instantiated let profileBuilder: SendableInstantiator<Profile>
					}
					""",
					Self.child,
					Self.settings,
					"""
					@Instantiable
					public final class Profile: Instantiable {
					    public init(childBuilder: Instantiator<Child>) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Received let childBuilder: Instantiator<Child>
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_namesFirstFiveScreensAboveEachReader_whenReadersAreBuiltByOverlappingGroupsOfScreens() async {
		// Eight screens declare `childBuilder`, and each reader is built by some of them. Each reader builds `Last`, which all
		// eight reach, so its remedy names the first five and says there are others. The groups overlap in every way: one holds another, two share a half, two have nothing in common.
		let screensByReader = [("ReaderA", [0, 1, 4, 5]), ("ReaderB", [2, 3, 6, 7]), ("ReaderC", [2, 6]), ("ReaderD", [0, 1]), ("ReaderE", [0, 1, 2, 3])]
		let fixture = [
			seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: (0..<8).map { "@Instantiated let screen\($0): Screen\($0)" }),
			Self.child,
			seamFixtureType(named: "Last", isFinalClass: true, declarations: ["@Received let childBuilder: Instantiator<Child>"]),
		] + (0..<8).map { screen in
			seamFixtureType(named: "Screen\(screen)", isFinalClass: true, declarations: ["@Instantiated let childBuilder: Instantiator<Child>"] + screensByReader.filter { $0.1.contains(screen) }.map { "@Instantiated let r\($0.0.dropFirst())Builder: SendableInstantiator<\($0.0)>" })
		} + screensByReader.map { reader, _ in
			seamFixtureType(named: reader, isFinalClass: true, declarations: ["@Received let childBuilder: Instantiator<Child>", "@Instantiated let last: Last"])
		}
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Last.swift"]):7:5: error: @Received property `childBuilder: Instantiator<Child>` cannot be received inside a `@Sendable` function in chain: Root -> Screen0 -> ReaderA -> Last. SafeDI builds `readerABuilder: SendableInstantiator<ReaderA>` on `Screen0` in a `@Sendable` function, which cannot capture `childBuilder: Instantiator<Child>` on `Screen0`, because `Instantiator<Child>` is not `Sendable`. Declare `childBuilder` on `Screen0`, `Screen1`, `Screen2`, `Screen3`, `Screen4`, and others, and this property, as `SendableInstantiator<Child>` to fix. `SendableInstantiator<Child>` builds `Child` in a `@Sendable` function, so what the tree of `Child` receives from outside that function must be `Sendable` too. Or, where it need not be `Sendable`, declare `readerABuilder` on `Screen0` as `Instantiator<ReaderA>`.
				\(fixtures["Screen0.swift"]):10:5: note: `childBuilder: Instantiator<Child>` is declared here
				\(fixtures["ReaderA.swift"]):8:5: error: @Received property `childBuilder: Instantiator<Child>` cannot be received inside a `@Sendable` function in chain: Root -> Screen0 -> ReaderA. SafeDI builds `readerABuilder: SendableInstantiator<ReaderA>` on `Screen0` in a `@Sendable` function, which cannot capture `childBuilder: Instantiator<Child>` on `Screen0`, because `Instantiator<Child>` is not `Sendable`. Declare `childBuilder` on `Screen0`, `Screen1`, `Screen4`, and `Screen5`, and this property, as `SendableInstantiator<Child>` to fix. `SendableInstantiator<Child>` builds `Child` in a `@Sendable` function, so what the tree of `Child` receives from outside that function must be `Sendable` too. Or, where it need not be `Sendable`, declare `readerABuilder` on `Screen0` as `Instantiator<ReaderA>`.
				\(fixtures["Screen0.swift"]):10:5: note: `childBuilder: Instantiator<Child>` is declared here
				\(fixtures["ReaderB.swift"]):8:5: error: @Received property `childBuilder: Instantiator<Child>` cannot be received inside a `@Sendable` function in chain: Root -> Screen2 -> ReaderB. SafeDI builds `readerBBuilder: SendableInstantiator<ReaderB>` on `Screen2` in a `@Sendable` function, which cannot capture `childBuilder: Instantiator<Child>` on `Screen2`, because `Instantiator<Child>` is not `Sendable`. Declare `childBuilder` on `Screen2`, `Screen3`, `Screen6`, and `Screen7`, and this property, as `SendableInstantiator<Child>` to fix. `SendableInstantiator<Child>` builds `Child` in a `@Sendable` function, so what the tree of `Child` receives from outside that function must be `Sendable` too. Or, where it need not be `Sendable`, declare `readerBBuilder` on `Screen2` as `Instantiator<ReaderB>`.
				\(fixtures["Screen2.swift"]):10:5: note: `childBuilder: Instantiator<Child>` is declared here
				\(fixtures["ReaderC.swift"]):8:5: error: @Received property `childBuilder: Instantiator<Child>` cannot be received inside a `@Sendable` function in chain: Root -> Screen2 -> ReaderC. SafeDI builds `readerCBuilder: SendableInstantiator<ReaderC>` on `Screen2` in a `@Sendable` function, which cannot capture `childBuilder: Instantiator<Child>` on `Screen2`, because `Instantiator<Child>` is not `Sendable`. Declare `childBuilder` on `Screen2` and `Screen6`, and this property, as `SendableInstantiator<Child>` to fix. `SendableInstantiator<Child>` builds `Child` in a `@Sendable` function, so what the tree of `Child` receives from outside that function must be `Sendable` too. Or, where it need not be `Sendable`, declare `readerCBuilder` on `Screen2` as `Instantiator<ReaderC>`.
				\(fixtures["Screen2.swift"]):10:5: note: `childBuilder: Instantiator<Child>` is declared here
				\(fixtures["ReaderD.swift"]):8:5: error: @Received property `childBuilder: Instantiator<Child>` cannot be received inside a `@Sendable` function in chain: Root -> Screen0 -> ReaderD. SafeDI builds `readerDBuilder: SendableInstantiator<ReaderD>` on `Screen0` in a `@Sendable` function, which cannot capture `childBuilder: Instantiator<Child>` on `Screen0`, because `Instantiator<Child>` is not `Sendable`. Declare `childBuilder` on `Screen0` and `Screen1`, and this property, as `SendableInstantiator<Child>` to fix. `SendableInstantiator<Child>` builds `Child` in a `@Sendable` function, so what the tree of `Child` receives from outside that function must be `Sendable` too. Or, where it need not be `Sendable`, declare `readerDBuilder` on `Screen0` as `Instantiator<ReaderD>`.
				\(fixtures["Screen0.swift"]):10:5: note: `childBuilder: Instantiator<Child>` is declared here
				\(fixtures["ReaderE.swift"]):8:5: error: @Received property `childBuilder: Instantiator<Child>` cannot be received inside a `@Sendable` function in chain: Root -> Screen0 -> ReaderE. SafeDI builds `readerEBuilder: SendableInstantiator<ReaderE>` on `Screen0` in a `@Sendable` function, which cannot capture `childBuilder: Instantiator<Child>` on `Screen0`, because `Instantiator<Child>` is not `Sendable`. Declare `childBuilder` on `Screen0`, `Screen1`, `Screen2`, and `Screen3`, and this property, as `SendableInstantiator<Child>` to fix. `SendableInstantiator<Child>` builds `Child` in a `@Sendable` function, so what the tree of `Child` receives from outside that function must be `Sendable` too. Or, where it need not be `Sendable`, declare `readerEBuilder` on `Screen0` as `Instantiator<ReaderE>`.
				\(fixtures["Screen0.swift"]):10:5: note: `childBuilder: Instantiator<Child>` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: fixture,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_namesFirstFiveDeclaringTypesInSourceOrderAndOthers_whenSixTypesBesideCapturedOneDeclareWrapper() async {
		await assertThrowsError(diagnostics: Self.sixScreensBesideCapturedOneDiagnostics) {
			try await executeSafeDIToolTest(swiftFileContent: Self.sixScreensBesideCapturedOne, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_namesFirstFiveDeclaringTypesInSourceOrderAndOthers_whenSixTypesBesideCapturedOneDeclareWrapperInModuleWithLibraryType() async {
		await assertThrowsError(diagnostics: Self.sixScreensBesideCapturedOneDiagnostics) {
			try await executeSafeDIToolTest(swiftFileContent: Self.sixScreensBesideCapturedOne + [unrelatedLibraryType], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_reportsOnlySendablePlace_whenTypeIsBuiltInsideSendableFunctionAtOnePlaceAndOutsideAtAnother() async {
		// `Settings` is built in a `@Sendable` function under `ScreenA` and in a plain one under `ScreenB`: the two places
		// are two families of one declaration's body, and only the `@Sendable` one captures `childBuilder`.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Settings.swift"]):7:5: error: @Received property `childBuilder: Instantiator<Child>` cannot be received inside a `@Sendable` function in chain: Root -> ScreenA -> Settings. SafeDI builds `settingsBuilder: SendableInstantiator<Settings>` on `ScreenA` in a `@Sendable` function, which cannot capture `childBuilder: Instantiator<Child>` on `Root`, because `Instantiator<Child>` is not `Sendable`. Declare `childBuilder` on `Root`, and this property, as `SendableInstantiator<Child>` to fix. `SendableInstantiator<Child>` builds `Child` in a `@Sendable` function, so what the tree of `Child` receives from outside that function must be `Sendable` too. Or, where it need not be `Sendable`, declare `settingsBuilder` on `ScreenA` as `Instantiator<Settings>`.
				\(fixtures["Root.swift"]):7:5: note: `childBuilder: Instantiator<Child>` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(childBuilder: Instantiator<Child>, screenA: ScreenA, screenB: ScreenB) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let childBuilder: Instantiator<Child>
					    @Instantiated let screenA: ScreenA
					    @Instantiated let screenB: ScreenB
					}
					""",
					"""
					@Instantiable
					public final class ScreenA: Instantiable {
					    public init(settingsBuilder: SendableInstantiator<Settings>) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let settingsBuilder: SendableInstantiator<Settings>
					}
					""",
					"""
					@Instantiable
					public final class ScreenB: Instantiable {
					    public init(settingsBuilder: Instantiator<Settings>) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let settingsBuilder: Instantiator<Settings>
					}
					""",
					Self.child,
					Self.settings,
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_generatesCode_whenSendableBuilderReceivesOnlyIfAvailableWrapperOfSiblingBuiltAfterIt() async throws {
		// `childBuilder`'s tree requires `log`, whose tree requires `settingsBuilder`, so `settingsBuilder` is built first,
		// and its receive of `childBuilder` only if available is passed `nil`: the loop it would close holds a value, `log`,
		// so no rebinding hands it the wrapper, and its `@Sendable` function captures nothing.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    public init(childBuilder: Instantiator<Child>, log: Log, settingsBuilder: SendableInstantiator<Settings>) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Instantiated let childBuilder: Instantiator<Child>
				    @Instantiated let log: Log
				    @Instantiated let settingsBuilder: SendableInstantiator<Settings>
				}
				""",
				"""
				@Instantiable
				public final class Child: Instantiable {
				    public init(log: Log) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Received let log: Log
				}
				""",
				"""
				@Instantiable
				public final class Log: Instantiable {
				    public init(settingsBuilder: SendableInstantiator<Settings>) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Received let settingsBuilder: SendableInstantiator<Settings>
				}
				""",
				"""
				@Instantiable
				public final class Settings: Instantiable {
				    public init(childBuilder: Instantiator<Child>?) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Received(onlyIfAvailable: true) let childBuilder: Instantiator<Child>?
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        @Sendable nonisolated func __safeDI_settingsBuilder() -> Settings {
			            Settings(childBuilder: nil)
			        }
			        let settingsBuilder = SendableInstantiator<Settings>(__safeDI_settingsBuilder)
			        let log = Log(settingsBuilder: settingsBuilder)
			        func __safeDI_childBuilder() -> Child {
			            Child(log: log)
			        }
			        let childBuilder = Instantiator<Child>(__safeDI_childBuilder)
			        self.init(childBuilder: childBuilder, log: log, settingsBuilder: settingsBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_generatesCode_whenSendableFunctionOfTypeBuiltTwoWaysTakesReceivedWrapperAsParameter() async throws {
		// `Card` is built beneath `Panel`'s `cardBuilder` outside every `@Sendable` function and again beneath `Loader`'s
		// `SendableInstantiator<Panel>`, so the type's one function is `@Sendable`. It takes `badgeBuilder` as a parameter,
		// which each `cardBuilder` closure passes from its own `Panel`: no `@Sendable` function captures it.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    public init(shelf: Shelf) {
				        self.shelf = shelf
				    }

				    @Instantiated let shelf: Shelf
				}
				""",
				"""
				@Instantiable
				public final class Shelf: Instantiable {
				    public init(panelBuilder: Instantiator<Panel>, loader: Loader) {
				        self.panelBuilder = panelBuilder
				        self.loader = loader
				    }

				    @Instantiated let panelBuilder: Instantiator<Panel>
				    @Instantiated let loader: Loader
				}
				""",
				"""
				@Instantiable
				public final class Loader: Instantiable {
				    public init(panelBuilder: SendableInstantiator<Panel>) {
				        self.panelBuilder = panelBuilder
				    }

				    @Instantiated let panelBuilder: SendableInstantiator<Panel>
				}
				""",
				"""
				@Instantiable
				public final class Panel: Instantiable {
				    public init(cardBuilder: Instantiator<Card>, badgeBuilder: Instantiator<Badge>) {
				        self.cardBuilder = cardBuilder
				        self.badgeBuilder = badgeBuilder
				    }

				    @Instantiated let cardBuilder: Instantiator<Card>
				    @Instantiated let badgeBuilder: Instantiator<Badge>
				}
				""",
				"""
				@Instantiable
				public final class Card: Instantiable {
				    public init(loaderBuilder: SendableInstantiator<Loader>, badgeBuilder: Instantiator<Badge>) {
				        self.loaderBuilder = loaderBuilder
				        self.badgeBuilder = badgeBuilder
				    }

				    @Instantiated let loaderBuilder: SendableInstantiator<Loader>
				    @Received let badgeBuilder: Instantiator<Badge>
				}
				""",
				"""
				@Instantiable
				public final class Badge: Instantiable {
				    public init() {}
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_panelBuilder() -> Panel {
			            let badgeBuilder = Instantiator<Badge>(__safeDI_badgeBuilder)
			            let cardBuilder = Instantiator<Card> {
			                __safeDI_cardBuilder(badgeBuilder: badgeBuilder)
			            }
			            return Panel(cardBuilder: cardBuilder, badgeBuilder: badgeBuilder)
			        }
			        func __safeDI_badgeBuilder() -> Badge {
			            Badge()
			        }
			        func __safeDI_cardBuilder(badgeBuilder: Instantiator<Badge>) -> Card {
			            let loaderBuilder = SendableInstantiator<Loader>(__safeDI_loaderBuilder)
			            return Card(loaderBuilder: loaderBuilder, badgeBuilder: badgeBuilder)
			        }
			        @Sendable nonisolated func __safeDI_loaderBuilder() -> Loader {
			            let panelBuilder = SendableInstantiator<Panel>(__safeDI_panelBuilder_)
			            return Loader(panelBuilder: panelBuilder)
			        }
			        @Sendable nonisolated func __safeDI_panelBuilder_() -> Panel {
			            let badgeBuilder = Instantiator<Badge>(__safeDI_badgeBuilder_)
			            let cardBuilder = Instantiator<Card> {
			                __safeDI_cardBuilder_(badgeBuilder: badgeBuilder)
			            }
			            return Panel(cardBuilder: cardBuilder, badgeBuilder: badgeBuilder)
			        }
			        @Sendable nonisolated func __safeDI_cardBuilder_(badgeBuilder: Instantiator<Badge>) -> Card {
			            let loaderBuilder = SendableInstantiator<Loader>(__safeDI_loaderBuilder)
			            return Card(loaderBuilder: loaderBuilder, badgeBuilder: badgeBuilder)
			        }
			        @Sendable nonisolated func __safeDI_badgeBuilder_() -> Badge {
			            Badge()
			        }
			        func __safeDI_loader() -> Loader {
			            let panelBuilder = SendableInstantiator<Panel>(__safeDI_panelBuilder_)
			            return Loader(panelBuilder: panelBuilder)
			        }
			        func __safeDI_shelf() -> Shelf {
			            let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
			            let loader: Loader = __safeDI_loader()
			            return Shelf(panelBuilder: panelBuilder, loader: loader)
			        }
			        let shelf: Shelf = __safeDI_shelf()
			        self.init(shelf: shelf)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_reportsReceiveOnce_whenTwoSendableBuildersOfOneTypeInOneTreeCaptureOneDeclaration() async {
		// `Root` builds `Settings` in two `@Sendable` functions, under `otherSettingsBuilder` and `settingsBuilder`, and
		// each captures `Root`'s one `childBuilder`: one error, since a receive is reported once whichever functions capture
		// it, through the first of its shortest chains in declaration order.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Settings.swift"]):7:5: error: @Received property `childBuilder: Instantiator<Child>` cannot be received inside a `@Sendable` function in chain: Root -> Settings. SafeDI builds `otherSettingsBuilder: SendableInstantiator<Settings>` on `Root` in a `@Sendable` function, which cannot capture `childBuilder: Instantiator<Child>` on `Root`, because `Instantiator<Child>` is not `Sendable`. Declare `childBuilder` on `Root`, and this property, as `SendableInstantiator<Child>` to fix. `SendableInstantiator<Child>` builds `Child` in a `@Sendable` function, so what the tree of `Child` receives from outside that function must be `Sendable` too. Or, where it need not be `Sendable`, declare `otherSettingsBuilder` on `Root` as `Instantiator<Settings>`.
				\(fixtures["Root.swift"]):7:5: note: `childBuilder: Instantiator<Child>` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(childBuilder: Instantiator<Child>, otherSettingsBuilder: SendableInstantiator<Settings>, settingsBuilder: SendableInstantiator<Settings>) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let childBuilder: Instantiator<Child>
					    @Instantiated let otherSettingsBuilder: SendableInstantiator<Settings>
					    @Instantiated let settingsBuilder: SendableInstantiator<Settings>
					}
					""",
					Self.child,
					Self.settings,
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_reportsReceiveOnce_whenLayersOfScreensUnderSendableInstantiatorsReachOneCapture() async {
		// Four layers of screens, each built under two `SendableInstantiator`s of the layer above, so 16 chains reach
		// `Layer4`, whose receive of `Root`'s `childBuilder` each chain captures: one error, not one per chain or per
		// outermost `@Sendable` builder, so the count never grows with the chains.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Layer4.swift"]):7:5: error: @Received property `childBuilder: Instantiator<Child>` cannot be received inside a `@Sendable` function in chain: Root -> Layer1 -> Layer2 -> Layer3 -> Layer4. SafeDI builds `layer1LeftBuilder: SendableInstantiator<Layer1>` on `Root` in a `@Sendable` function, which cannot capture `childBuilder: Instantiator<Child>` on `Root`, because `Instantiator<Child>` is not `Sendable`. Declare `childBuilder` on `Root`, and this property, as `SendableInstantiator<Child>` to fix. `SendableInstantiator<Child>` builds `Child` in a `@Sendable` function, so what the tree of `Child` receives from outside that function must be `Sendable` too. Or, where it need not be `Sendable`, declare `layer1LeftBuilder` on `Root` as `Instantiator<Layer1>`.
				\(fixtures["Root.swift"]):7:5: note: `childBuilder: Instantiator<Child>` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(childBuilder: Instantiator<Child>, layer1LeftBuilder: SendableInstantiator<Layer1>, layer1RightBuilder: SendableInstantiator<Layer1>) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let childBuilder: Instantiator<Child>
					    @Instantiated let layer1LeftBuilder: SendableInstantiator<Layer1>
					    @Instantiated let layer1RightBuilder: SendableInstantiator<Layer1>
					}
					""",
					"""
					@Instantiable
					public final class Layer1: Instantiable {
					    public init(layer2LeftBuilder: SendableInstantiator<Layer2>, layer2RightBuilder: SendableInstantiator<Layer2>) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let layer2LeftBuilder: SendableInstantiator<Layer2>
					    @Instantiated let layer2RightBuilder: SendableInstantiator<Layer2>
					}
					""",
					"""
					@Instantiable
					public final class Layer2: Instantiable {
					    public init(layer3LeftBuilder: SendableInstantiator<Layer3>, layer3RightBuilder: SendableInstantiator<Layer3>) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let layer3LeftBuilder: SendableInstantiator<Layer3>
					    @Instantiated let layer3RightBuilder: SendableInstantiator<Layer3>
					}
					""",
					"""
					@Instantiable
					public final class Layer3: Instantiable {
					    public init(layer4LeftBuilder: SendableInstantiator<Layer4>, layer4RightBuilder: SendableInstantiator<Layer4>) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let layer4LeftBuilder: SendableInstantiator<Layer4>
					    @Instantiated let layer4RightBuilder: SendableInstantiator<Layer4>
					}
					""",
					"""
					@Instantiable
					public final class Layer4: Instantiable {
					    public init(childBuilder: Instantiator<Child>) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Received let childBuilder: Instantiator<Child>
					}
					""",
					Self.child,
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_reportsCaptureOnceForOneFunctionPerMember_whenTypeOnCycleIsReachedOnPathsThatCloseItsCycleApart() async {
		// `Tray` is built by `Root` and by `Tile`. Below `Tab`'s `@Sendable` `tileBuilder`, the cycle closes on `Tile`'s
		// `trayBuilder` on the path through `Tile` and on `Tray`'s `tabBuilder` on the path from `Root`. Each member has one
		// function for the calls outside `tileBuilder` and one `@Sendable` function for the calls inside it, so the capture is
		// reported once, through the shortest chain that enters `tileBuilder`.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Tab.swift"]):8:5: error: @Received property `tagBuilder: Instantiator<Tag>` cannot be received inside a `@Sendable` function in chain: Root -> Tray -> Tab -> Tile -> Tray -> Tab. SafeDI builds `tileBuilder: SendableInstantiator<Tile>` on `Tab` in a `@Sendable` function, which cannot capture `tagBuilder: Instantiator<Tag>` on `Root`, because `Instantiator<Tag>` is not `Sendable`. Declare `tagBuilder` on `Root`, and this property, as `SendableInstantiator<Tag>` to fix. `SendableInstantiator<Tag>` builds `Tag` in a `@Sendable` function, so what the tree of `Tag` receives from outside that function must be `Sendable` too. Or, where it need not be `Sendable`, declare `tileBuilder` on `Tab` as `Instantiator<Tile>`.
				\(fixtures["Root.swift"]):8:5: note: `tagBuilder: Instantiator<Tag>` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(tileBuilder: Instantiator<Tile>, tagBuilder: Instantiator<Tag>, trayRootBuilder: Instantiator<Tray>) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let tileBuilder: Instantiator<Tile>
					    @Instantiated let tagBuilder: Instantiator<Tag>
					    @Instantiated let trayRootBuilder: Instantiator<Tray>
					}
					""",
					"""
					@Instantiable
					public final class Tab: Instantiable {
					    public init(tileBuilder: SendableInstantiator<Tile>, tagBuilder: Instantiator<Tag>) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let tileBuilder: SendableInstantiator<Tile>
					    @Received let tagBuilder: Instantiator<Tag>
					}
					""",
					"""
					@Instantiable
					public final class Tag: Instantiable {
					    public init() {}
					}
					""",
					"""
					@Instantiable
					public final class Tile: Instantiable {
					    public init(trayBuilder: Instantiator<Tray>) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let trayBuilder: Instantiator<Tray>
					}
					""",
					"""
					@Instantiable
					public final class Tray: Instantiable {
					    public init(tabBuilder: Instantiator<Tab>) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let tabBuilder: Instantiator<Tab>
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_reportsEachReceiveOfCycleParameterOnce_whenFunctionCycleClosesOnIsCalledInsideSendableBuilder() async {
		// `Loop` and `Node` are a cycle that `Root` opens inside its `@Sendable` `anyLoopBuilder` and plainly through
		// `nodeBuilder`, so each member's function takes `leafBuilder` as a parameter, which the call inside `anyLoopBuilder`
		// passes `Root`'s `Instantiator`. Each receive of the parameter in the function's body reads that capture, so both
		// `Loop`'s and `Node`'s are reported, each once, through its shortest chain, as 2.4.5 reported them.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Loop.swift"]):8:5: error: @Received property `leafBuilder: Instantiator<Leaf>` cannot be received inside a `@Sendable` function in chain: Root -> Loop. SafeDI builds `anyLoopBuilder: SendableErasedInstantiator<(), AnyLoop>` on `Root` in a `@Sendable` function, which cannot capture `leafBuilder: Instantiator<Leaf>` on `Root`, because `Instantiator<Leaf>` is not `Sendable`. Declare `leafBuilder` on `Root`, and this property, as `SendableInstantiator<Leaf>` to fix. `SendableInstantiator<Leaf>` builds `Leaf` in a `@Sendable` function, so what the tree of `Leaf` receives from outside that function must be `Sendable` too. Or, where it need not be `Sendable`, declare `anyLoopBuilder` on `Root` as `ErasedInstantiator<(), AnyLoop>`.
				\(fixtures["Root.swift"]):7:5: note: `leafBuilder: Instantiator<Leaf>` is declared here
				\(fixtures["Node.swift"]):9:5: error: @Received property `leafBuilder: Instantiator<Leaf>` cannot be received inside a `@Sendable` function in chain: Root -> Loop -> Node. SafeDI builds `anyLoopBuilder: SendableErasedInstantiator<(), AnyLoop>` on `Root` in a `@Sendable` function, which cannot capture `leafBuilder: Instantiator<Leaf>` on `Root`, because `Instantiator<Leaf>` is not `Sendable`. Declare `leafBuilder` on `Root`, and this property, as `SendableInstantiator<Leaf>` to fix. `SendableInstantiator<Leaf>` builds `Leaf` in a `@Sendable` function, so what the tree of `Leaf` receives from outside that function must be `Sendable` too. Or, where it need not be `Sendable`, declare `anyLoopBuilder` on `Root` as `ErasedInstantiator<(), AnyLoop>`.
				\(fixtures["Root.swift"]):7:5: note: `leafBuilder: Instantiator<Leaf>` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(leafBuilder: Instantiator<Leaf>, anyLoopBuilder: SendableErasedInstantiator<(), AnyLoop>, nodeBuilder: Instantiator<Node>) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let leafBuilder: Instantiator<Leaf>
					    @Instantiated(fulfilledByType: "Loop", erasedToConcreteExistential: true) let anyLoopBuilder: SendableErasedInstantiator<(), AnyLoop>
					    @Instantiated let nodeBuilder: Instantiator<Node>
					}
					""",
					"""
					@Instantiable
					public final class Loop: Instantiable {
					    public init(nodeBuilder: Instantiator<Node>, leafBuilder: Instantiator<Leaf>) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let nodeBuilder: Instantiator<Node>
					    @Received let leafBuilder: Instantiator<Leaf>
					}

					public final class AnyLoop: Sendable {
					    public init(_ loop: Loop) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }
					}
					""",
					"""
					@Instantiable
					public final class Node: Instantiable {
					    public init(nodeBuilder: Instantiator<Node>, anyLoopBuilder: ErasedInstantiator<(), AnyLoop>, leafBuilder: Instantiator<Leaf>) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let nodeBuilder: Instantiator<Node>
					    @Instantiated(fulfilledByType: "Loop", erasedToConcreteExistential: true) let anyLoopBuilder: ErasedInstantiator<(), AnyLoop>
					    @Received let leafBuilder: Instantiator<Leaf>
					}
					""",
					"""
					@Instantiable
					public final class Leaf: Instantiable {
					    public init(nodeBuilder: Instantiator<Node>?) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Received(onlyIfAvailable: true) let nodeBuilder: Instantiator<Node>?
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_reportsReadOfEachCallOfCycleParameter_whenCallsOfOneTypeOnCyclePassItApart() async {
		// `Sheet` is built by `Root`, which has no `lazyStamp` to pass, and by `Slot`, which passes its own: the `@Sendable`
		// function of `anySheetBuilder` captures `Slot`'s, so the error names that declaration.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Sheet.swift"]):9:5: error: @Received property `lazyStamp: LazilyInstantiated<Stamp>?` cannot be received inside a `@Sendable` function in chain: Root -> Sheet -> Slot -> Sheet -> Sheet. SafeDI builds `anySheetBuilder: SendableErasedInstantiator<(), AnySheet>` on `Sheet` in a `@Sendable` function, which cannot capture `lazyStamp: LazilyInstantiated<Stamp>` on `Slot`, because `LazilyInstantiated<Stamp>` is not `Sendable`. Declare `lazyStamp` on `Slot`, and this property, as `SendableLazilyInstantiated<Stamp>` to fix. A `SendableLazilyInstantiated` requires its instance type, `Stamp`, to be `Sendable`. Or, where it need not be `Sendable`, declare `anySheetBuilder` on `Sheet` as `ErasedInstantiator<(), AnySheet>`.
				\(fixtures["Slot.swift"]):7:5: note: `lazyStamp: LazilyInstantiated<Stamp>` is declared here
				\(fixtures["Slot.swift"]):9:5: error: @Received property `stampBuilder: Instantiator<Stamp>` cannot be received inside a `@Sendable` function in chain: Root -> Sheet -> Slot. SafeDI builds `slotBuilder: SendableInstantiator<Slot>` on `Sheet` in a `@Sendable` function, which cannot capture `stampBuilder: Instantiator<Stamp>` on `Root`, because `Instantiator<Stamp>` is not `Sendable`. Declare `stampBuilder` on `Root`, and this property, as `SendableInstantiator<Stamp>` to fix. `SendableInstantiator<Stamp>` builds `Stamp` in a `@Sendable` function, so what the tree of `Stamp` receives from outside that function must be `Sendable` too. Or, where it need not be `Sendable`, declare `slotBuilder` on `Sheet` as `Instantiator<Slot>`.
				\(fixtures["Root.swift"]):8:5: note: `stampBuilder: Instantiator<Stamp>` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(sheetBuilder: Instantiator<Sheet>, stampBuilder: Instantiator<Stamp>) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let sheetBuilder: Instantiator<Sheet>
					    @Instantiated let stampBuilder: Instantiator<Stamp>
					}
					""",
					"""
					@Instantiable
					public final class Sheet: Instantiable {
					    public init(anySheetBuilder: SendableErasedInstantiator<(), AnySheet>, slotBuilder: SendableInstantiator<Slot>, lazyStamp: LazilyInstantiated<Stamp>?) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated(fulfilledByType: "Sheet", erasedToConcreteExistential: true) let anySheetBuilder: SendableErasedInstantiator<(), AnySheet>
					    @Instantiated let slotBuilder: SendableInstantiator<Slot>
					    @Received(onlyIfAvailable: true) let lazyStamp: LazilyInstantiated<Stamp>?
					}

					public final class AnySheet: Sendable {
					    public init(_ sheet: Sheet) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }
					}
					""",
					"""
					@Instantiable
					public final class Slot: Instantiable {
					    public init(lazyStamp: LazilyInstantiated<Stamp>, innerSheetBuilder: Instantiator<Sheet>, stampBuilder: Instantiator<Stamp>) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let lazyStamp: LazilyInstantiated<Stamp>
					    @Instantiated let innerSheetBuilder: Instantiator<Sheet>
					    @Received let stampBuilder: Instantiator<Stamp>
					}
					""",
					"""
					@Instantiable
					public final class Stamp: Instantiable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func run_foldsCapturesWithWorkLinearInRungs_whenLadderOfDiamondsSitsInCycleWhoseVariantPathsCloseApart() async throws {
		// The graph of `run_reportsCaptureOnceForOneFunctionPerMember_whenTypeOnCycleIsReachedOnPathsThatCloseItsCycleApart`, with a ladder
		// of diamonds between `Tray` and `Tab`: the world shares variants between paths whose cycles close apart, so the fold
		// goes path by path, where the tree's walk doubled with each rung. Only `Tile` and `Tray`, where paths enter the cycle,
		// are ever closed on, and the fold's states carry only those, so its work grows with the rungs. The records lay the cycle
		// out as one function per member, so one capture is reported, as in that test.
		var workByRungCount = [Int: Int]()
		var errorCounts = [Int]()
		for rungCount in [3, 6] {
			var swiftFileContent = ["""
			@Instantiable(isRoot: true) public final class Root: Instantiable {
			    @Instantiated let tileBuilder: Instantiator<Tile>
			    @Instantiated let tagBuilder: Instantiator<Tag>
			    @Instantiated let trayRootBuilder: Instantiator<Tray>
			    public init(tileBuilder: Instantiator<Tile>, tagBuilder: Instantiator<Tag>, trayRootBuilder: Instantiator<Tray>) { self.tileBuilder = tileBuilder; self.tagBuilder = tagBuilder; self.trayRootBuilder = trayRootBuilder }
			}
			""", """
			@Instantiable public final class Tab: Instantiable {
			    @Instantiated let tileBuilder: SendableInstantiator<Tile>
			    @Received let tagBuilder: Instantiator<Tag>
			    public init(tileBuilder: SendableInstantiator<Tile>, tagBuilder: Instantiator<Tag>) { self.tileBuilder = tileBuilder; self.tagBuilder = tagBuilder }
			}
			""", """
			@Instantiable public final class Tag: Instantiable { public init() {} }
			""", """
			@Instantiable public final class Tile: Instantiable {
			    @Instantiated let trayBuilder: Instantiator<Tray>
			    public init(trayBuilder: Instantiator<Tray>) { self.trayBuilder = trayBuilder }
			}
			""", """
			@Instantiable public final class Tray: Instantiable {
			    @Instantiated let l0Builder: Instantiator<L0>
			    public init(l0Builder: Instantiator<L0>) { self.l0Builder = l0Builder }
			}
			"""]
			for rung in 0..<rungCount {
				swiftFileContent.append("""
				@Instantiable public final class L\(rung): Instantiable {
				    @Instantiated let aBuilder: Instantiator<A\(rung)>
				    @Instantiated let bBuilder: Instantiator<B\(rung)>
				    public init(aBuilder: Instantiator<A\(rung)>, bBuilder: Instantiator<B\(rung)>) { self.aBuilder = aBuilder; self.bBuilder = bBuilder }
				}
				""")
				let next = rung + 1 < rungCount ? "L\(rung + 1)" : "Tab"
				let nextLabel = rung + 1 < rungCount ? "l\(rung + 1)Builder" : "tabBuilder"
				for opener in ["A", "B"] {
					swiftFileContent.append("""
					@Instantiable public final class \(opener)\(rung): Instantiable {
					    @Instantiated let \(nextLabel): Instantiator<\(next)>
					    public init(\(nextLabel): Instantiator<\(next)>) { self.\(nextLabel) = \(nextLabel) }
					}
					""")
				}
			}
			let count = GenerationWorkCount(of: [.foldingWorldCaptures])
			let errorCount: Int = await GenerationWork.$observer.withValue(count.observer) {
				do {
					_ = try await executeSafeDIToolTest(swiftFileContent: swiftFileContent + [unrelatedLibraryType], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
					return 0
				} catch {
					return "\(error)".components(separatedBy: "\n").count { $0.contains(": error: ") }
				}
			}
			workByRungCount[rungCount] = count.elementCount
			errorCounts.append(errorCount)
		}
		#expect(errorCounts == [1, 1])
		let smallerWork = try #require(workByRungCount[3])
		let largerWork = try #require(workByRungCount[6])
		#expect(smallerWork > 0)
		#expect(Double(largerWork) / Double(smallerWork) <= 2 * 1.1, "The fold does \(smallerWork) units of work over 3 rungs and \(largerWork) over 6")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_generatesCode_whenTypeOnCycleIsBuiltBesideRootsDeclarationOfLabelItReceivesOnlyIfAvailable() async throws {
		// `T3`, `T0` and `T2` are a cycle that `RootB` enters at two places, `t3` and `anyT3Builder`, and `T0`'s lazily
		// instantiated `lazyAnyT1` is received only if available by `T2` inside `T3`'s `@Sendable` `t0Builder`. Each read is
		// answered inside the function that makes it, so nothing is captured: 2.4.5 generates the graph, and its code compiles.
		_ = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public final class RootB: Instantiable {
					public init(t1: T1, t1_T1: Leaf, anyT3Builder: SendableErasedInstantiator<(), AnyT3>, t3: T3) {
						self.t1 = t1
						self.t1_T1 = t1_T1
						self.anyT3Builder = anyT3Builder
						self.t3 = t3
					}

					@Instantiated let t1: T1
					@Instantiated let t1_T1: Leaf
					@Instantiated(fulfilledByType: "T3", erasedToConcreteExistential: true) let anyT3Builder: SendableErasedInstantiator<(), AnyT3>
					@Instantiated let t3: T3
				}

				@Instantiable
				public final class T3: Instantiable, T3Protocol, @unchecked Sendable {
					public init(t0Builder: SendableInstantiator<T0>, t1: T1?) {
						self.t0Builder = t0Builder
						self.t1 = t1
					}

					@Instantiated let t0Builder: SendableInstantiator<T0>
					@Received(onlyIfAvailable: true) let t1: T1?
				}

				public protocol T3Protocol: AnyObject, Sendable {}

				public final class AnyT3: Sendable {
					public init(_ value: T3) {
						self.value = value
					}

					public let value: T3
				}

				@Instantiable
				public final class T0: Instantiable, T0Protocol, @unchecked Sendable {
					public init(lazyAnyT1: LazilyInstantiated<AnyT1>, t2Builder: Instantiator<T2>, anyT1Alias: AnyT1) {
						self.lazyAnyT1 = lazyAnyT1
						self.t2Builder = t2Builder
						self.anyT1Alias = anyT1Alias
					}

					@Instantiated(fulfilledByType: "T1", erasedToConcreteExistential: true) let lazyAnyT1: LazilyInstantiated<AnyT1>
					@Instantiated let t2Builder: Instantiator<T2>
					@Received(fulfilledByDependencyNamed: "t1", ofType: T1.self, erasedToConcreteExistential: true) let anyT1Alias: AnyT1
				}

				public protocol T0Protocol: AnyObject, Sendable {}

				public final class AnyT0: Sendable {
					public init(_ value: T0) {
						self.value = value
					}

					public let value: T0
				}

				@Instantiable
				public final class T2: Instantiable, T2Protocol, @unchecked Sendable {
					public init(t1_T1: Leaf, anyT3Builder: SendableErasedInstantiator<(), AnyT3>, t3: T3, lazyAnyT1: LazilyInstantiated<AnyT1>?) {
						self.t1_T1 = t1_T1
						self.anyT3Builder = anyT3Builder
						self.t3 = t3
						self.lazyAnyT1 = lazyAnyT1
					}

					@Instantiated let t1_T1: Leaf
					@Instantiated(fulfilledByType: "T3", erasedToConcreteExistential: true) let anyT3Builder: SendableErasedInstantiator<(), AnyT3>
					@Instantiated let t3: T3
					@Received(onlyIfAvailable: true) let lazyAnyT1: LazilyInstantiated<AnyT1>?
				}

				public protocol T2Protocol: AnyObject, Sendable {}

				public final class AnyT2: Sendable {
					public init(_ value: T2) {
						self.value = value
					}

					public let value: T2
				}

				@Instantiable
				public final class T1: Instantiable, T1Protocol, @unchecked Sendable {
					public init() {}
				}

				public protocol T1Protocol: AnyObject, Sendable {}

				public final class AnyT1: Sendable {
					public init(_ value: T1) {
						self.value = value
					}

					public let value: T1
				}

				@Instantiable
				public final class Leaf: Instantiable {
					public init() {}
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_throwsSendableCaptureError_whenMockRootsSendableBuilderBuildsItAgainAndItsAliasReceivesBuilderOnlyIfAvailable() async {
		// `Screen`'s `@Sendable` builder function builds `Screen` again, whose alias reads `detailBuilder` only if available.
		// `mock()` binds `detailBuilder` at the root, outside that function, so the function would capture it: the alias's
		// label is one `mock()` may bind, as a receive's is.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Screen.swift"]):8:5: error: @Received property `detailBuilder: Instantiator<Detail>` cannot be received inside a `@Sendable` function in chain: Screen -> Screen. SafeDI builds `screenBuilder: SendableInstantiator<Screen>` on `Screen` in a `@Sendable` function, which cannot capture `detailBuilder: Instantiator<Detail>`, which the tree of `Screen` receives from outside it, because `Instantiator<Detail>` is not `Sendable`. Declare `detailBuilder` as `SendableInstantiator<Detail>` where it is declared and where it is received as `Instantiator<Detail>` to fix. `SendableInstantiator<Detail>` builds `Detail` in a `@Sendable` function, so what the tree of `Detail` receives from outside that function must be `Sendable` too. Or, where it need not be `Sendable`, declare `screenBuilder` on `Screen` as `Instantiator<Screen>`.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable, @unchecked Sendable {
					    public init(screenBuilder: SendableInstantiator<Screen>, detailBuilderAlias: Instantiator<Detail>?) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let screenBuilder: SendableInstantiator<Screen>
					    @Received(fulfilledByDependencyNamed: "detailBuilder", ofType: Instantiator<Detail>.self, onlyIfAvailable: true) let detailBuilderAlias: Instantiator<Detail>?
					}
					""",
					"""
					@Instantiable
					public final class Detail: Instantiable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_reportsReceiveOnceThroughOutermostSendableFunction_whenTypeBuiltInsideSendableBuilderBuildsItselfAgainInsideItsOwn() async {
		// `Sheet` is built inside `Panel`'s `@Sendable` builder function and again inside its own, which nests in the first: its
		// alias reads `Panel`'s `detailBuilderAlias` through both, and fixing the outer capture clears the inner one, so the
		// receive is reported once, through the shortest chain, as 2.4.6 reports it.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Sheet.swift"]):9:5: error: @Received property `detailBuilderAlias: Instantiator<Detail>?` cannot be received inside a `@Sendable` function in chain: Screen -> Panel -> Sheet. SafeDI builds `sheetBuilder: SendableInstantiator<Sheet>` on `Panel` in a `@Sendable` function, which cannot capture `detailBuilderAlias: Instantiator<Detail>?` on `Panel`, because `Instantiator<Detail>` is not `Sendable`. Declare `detailBuilderAlias` on `Panel`, and this property, as `SendableInstantiator<Detail>` to fix. `SendableInstantiator<Detail>` builds `Detail` in a `@Sendable` function, so what the tree of `Detail` receives from outside that function must be `Sendable` too. Or, where it need not be `Sendable`, declare `sheetBuilder` on `Panel` as `Instantiator<Sheet>`.
				\(fixtures["Panel.swift"]):9:5: note: `detailBuilderAlias: Instantiator<Detail>?` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(panel: Panel) {
					        self.panel = panel
					    }

					    @Received let panel: Panel
					}
					""",
					"""
					@Instantiable
					public final class Panel: Instantiable, @unchecked Sendable {
					    public init(sheetBuilder: SendableInstantiator<Sheet>, detailBuilderAlias: Instantiator<Detail>?) {
					        self.sheetBuilder = sheetBuilder
					        self.detailBuilderAlias = detailBuilderAlias
					    }

					    @Instantiated let sheetBuilder: SendableInstantiator<Sheet>
					    @Received(fulfilledByDependencyNamed: "detailBuilder", ofType: Instantiator<Detail>.self, onlyIfAvailable: true) let detailBuilderAlias: Instantiator<Detail>?
					}
					""",
					"""
					@Instantiable
					public final class Sheet: Instantiable, @unchecked Sendable {
					    public init(sheetBuilder: SendableInstantiator<Sheet>, detailBuilderAliasAlias: Instantiator<Detail>?) {
					        self.sheetBuilder = sheetBuilder
					        self.detailBuilderAliasAlias = detailBuilderAliasAlias
					    }

					    @Instantiated let sheetBuilder: SendableInstantiator<Sheet>
					    @Received(fulfilledByDependencyNamed: "detailBuilderAlias", ofType: Instantiator<Detail>?.self, onlyIfAvailable: true) let detailBuilderAliasAlias: Instantiator<Detail>?
					}
					""",
					"""
					@Instantiable
					public final class Detail: Instantiable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsSendableCaptureError_whenTypeBuiltByPlainBuilderInsideSendableBuilderReceivesWrapperDeclaredAboveIt() async {
		// `Panel` is built by `Screen`'s plain builder, inside `Root`'s `@Sendable` builder function of `Screen`, and receives
		// `Root`'s `detailBuilder`: a capture of a wrapper declared above the `@Sendable` function, reported at `Panel`'s receive,
		// as 2.4.6 reports it, also where no other receive of the label is reported.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Panel.swift"]):4:5: error: @Received property `detailBuilder: Instantiator<Detail>` cannot be received inside a `@Sendable` function in chain: Root -> Screen -> Panel. SafeDI builds `screenBuilder: SendableInstantiator<Screen>` on `Root` in a `@Sendable` function, which cannot capture `detailBuilder: Instantiator<Detail>` on `Root`, because `Instantiator<Detail>` is not `Sendable`. Declare `detailBuilder` on `Root`, and this property, as `SendableInstantiator<Detail>` to fix. `SendableInstantiator<Detail>` builds `Detail` in a `@Sendable` function, so what the tree of `Detail` receives from outside that function must be `Sendable` too. Or, where it need not be `Sendable`, declare `screenBuilder` on `Root` as `Instantiator<Screen>`.
				\(fixtures["Root.swift"]):4:5: note: `detailBuilder: Instantiator<Detail>` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(detailBuilder: Instantiator<Detail>, screenBuilder: SendableInstantiator<Screen>) { self.detailBuilder = detailBuilder; self.screenBuilder = screenBuilder }
					    @Instantiated let detailBuilder: Instantiator<Detail>
					    @Instantiated let screenBuilder: SendableInstantiator<Screen>
					}
					""",
					"""
					@Instantiable
					public final class Screen: Instantiable, @unchecked Sendable {
					    public init(panelBuilder: Instantiator<Panel>) { self.panelBuilder = panelBuilder }
					    @Instantiated let panelBuilder: Instantiator<Panel>
					}
					""",
					"""
					@Instantiable
					public final class Panel: Instantiable, @unchecked Sendable {
					    public init(detailBuilder: Instantiator<Detail>) { self.detailBuilder = detailBuilder }
					    @Received let detailBuilder: Instantiator<Detail>
					}
					""",
					"""
					@Instantiable
					public final class Detail: Instantiable, @unchecked Sendable {
					    public init() {}
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_namesRootsDeclarationOfWrapper_whenPlaceOutsideCycleOpenedInBothFamiliesIsHandedMateItMakesAgain() async {
		// `Row`’s cycle is opened plainly (`Root`’s `rowBuilder`) and inside a `@Sendable` function (`Screen`’s), so the world
		// is laid out one function per variant. `Screen`, outside the cycle, makes again the mate `anyPanelBuilder` of its loop
		// of builders (`Panel` receives `screenBuilder`) and takes it as a parameter, which `Root` passes its own declaration
		// of, not `nil`: the capture inside `detailBuilder` is of `Root`’s wrapper, as the tree reports it.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Detail.swift"]):7:5: error: @Received property `anyPanelBuilder: ErasedInstantiator<(), AnyPanel>` cannot be received inside a `@Sendable` function in chain: Root -> Screen -> Detail. SafeDI builds `detailBuilder: SendableInstantiator<Detail>` on `Screen` in a `@Sendable` function, which cannot capture `anyPanelBuilder: ErasedInstantiator<(), AnyPanel>` on `Root`, because `ErasedInstantiator<(), AnyPanel>` is not `Sendable`. Declare `anyPanelBuilder` on `Root`, and this property, as `SendableErasedInstantiator<(), AnyPanel>` to fix. `SendableErasedInstantiator<(), AnyPanel>` builds `AnyPanel` in a `@Sendable` function, so what the tree of `AnyPanel` receives from outside that function must be `Sendable` too. Or, where it need not be `Sendable`, declare `detailBuilder` on `Screen` as `Instantiator<Detail>`.
				\(fixtures["Root.swift"]):8:5: note: `anyPanelBuilder: ErasedInstantiator<(), AnyPanel>` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(screenBuilder: Instantiator<Screen>, anyPanelBuilder: ErasedInstantiator<(), AnyPanel>, rowBuilder: Instantiator<Row>) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let screenBuilder: Instantiator<Screen>
					    @Instantiated(fulfilledByType: "Panel", erasedToConcreteExistential: true) let anyPanelBuilder: ErasedInstantiator<(), AnyPanel>
					    @Instantiated let rowBuilder: Instantiator<Row>
					}
					""",
					"""
					@Instantiable
					public final class Panel: Instantiable {
					    public init(screenBuilder: Instantiator<Screen>?) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Received(onlyIfAvailable: true) let screenBuilder: Instantiator<Screen>?
					}

					public final class AnyPanel {
					    public init(_ value: Panel) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }
					}
					""",
					"""
					@Instantiable
					public final class Screen: Instantiable {
					    public init(detailBuilder: SendableInstantiator<Detail>, rowBuilder: SendableInstantiator<Row>, anyPanelBuilder: ErasedInstantiator<(), AnyPanel>) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let detailBuilder: SendableInstantiator<Detail>
					    @Instantiated let rowBuilder: SendableInstantiator<Row>
					    @Received let anyPanelBuilder: ErasedInstantiator<(), AnyPanel>
					}
					""",
					"""
					@Instantiable
					public final class Detail: Instantiable {
					    public init(anyPanelBuilder: ErasedInstantiator<(), AnyPanel>) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Received let anyPanelBuilder: ErasedInstantiator<(), AnyPanel>
					}
					""",
					"""
					@Instantiable
					public final class Row: Instantiable, Sendable {
					    public init(row: Row?, anyRowBuilder: SendableErasedInstantiator<Row?, AnyRow>) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Forwarded let row: Row?
					    @Instantiated(fulfilledByType: "Row", erasedToConcreteExistential: true) let anyRowBuilder: SendableErasedInstantiator<Row?, AnyRow>
					}

					public final class AnyRow: Sendable {
					    public init(_ value: Row) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_generatesCode_whenCallPassingNilToSendableCycleFunctionSitsInsideLazyDeclarationOfLabelBeingBuilt() async throws {
		// `Panel`'s `item` closes a cycle on `Root`'s `item` inside `Row`'s `@Sendable` `panelBuilder`, so the builder
		// function of `Row` that cycle runs through is `@Sendable`, and takes `Row`'s receive of `item` only if available as
		// a parameter. `Item`'s call of it sits inside `Root`'s `item`, which is still being built there, so it passes `nil`
		// and captures nothing; `Root`'s own call is made outside every `@Sendable` function. 2.4.5 generates this code.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    public init(item: LazilyInstantiated<Item>, rowBuilder: Instantiator<Row>) { self.item = item; self.rowBuilder = rowBuilder }
				    @Instantiated let item: LazilyInstantiated<Item>
				    @Instantiated let rowBuilder: Instantiator<Row>
				}
				""",
				"""
				@Instantiable
				public final class Item: Instantiable, @unchecked Sendable {
				    public init(rowBuilder: Instantiator<Row>) { self.rowBuilder = rowBuilder }
				    @Instantiated let rowBuilder: Instantiator<Row>
				}
				""",
				"""
				@Instantiable
				public final class Row: Instantiable, @unchecked Sendable {
				    public init(item: Item?, panelBuilder: SendableInstantiator<Panel>) { self.item = item; self.panelBuilder = panelBuilder }
				    @Received(onlyIfAvailable: true) let item: Item?
				    @Instantiated let panelBuilder: SendableInstantiator<Panel>
				}
				""",
				"""
				@Instantiable
				public final class Panel: Instantiable, @unchecked Sendable {
				    public init(item: SendableLazilyInstantiated<Item>) { self.item = item }
				    @Instantiated let item: SendableLazilyInstantiated<Item>
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_rowBuilder(item: LazilyInstantiated<Item?>) -> Row {
			            let panelBuilder = SendableInstantiator<Panel>(__safeDI_panelBuilder)
			            return Row(item: item.instance, panelBuilder: panelBuilder)
			        }
			        @Sendable nonisolated func __safeDI_panelBuilder() -> Panel {
			            let item = SendableLazilyInstantiated<Item>(__safeDI_item_)
			            return Panel(item: item)
			        }
			        @Sendable nonisolated func __safeDI_item_() -> Item {
			            let rowBuilder = Instantiator<Row>(__safeDI_rowBuilder_)
			            return Item(rowBuilder: rowBuilder)
			        }
			        @Sendable nonisolated func __safeDI_rowBuilder_() -> Row {
			            let panelBuilder = SendableInstantiator<Panel>(__safeDI_panelBuilder)
			            return Row(item: nil, panelBuilder: panelBuilder)
			        }
			        func __safeDI_item() -> Item {
			            let rowBuilder = Instantiator<Row> {
			                __safeDI_rowBuilder(item: LazilyInstantiated<Item?> { nil })
			            }
			            return Item(rowBuilder: rowBuilder)
			        }
			        let item = LazilyInstantiated<Item>(__safeDI_item)
			        let rowBuilder = Instantiator<Row> {
			            __safeDI_rowBuilder(item: LazilyInstantiated<Item?> { item.instance })
			        }
			        self.init(item: item, rowBuilder: rowBuilder)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsSendableCaptureError_whenSendableBuilderCallsSendableCycleFunctionWithLazyDeclarationNotBeingBuilt() async {
		// As in `run_generatesCode_whenCallPassingNilToSendableCycleFunctionSitsInsideLazyDeclarationOfLabelBeingBuilt`, but
		// `Sheet`'s call of `Row`'s builder function is made inside `Root`'s `@Sendable` `sheetBuilder`, where `Root`'s `item`
		// is built: the call passes it, so the function captures the wrapper, as 2.4.5 reports.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Row.swift"]):4:5: error: @Received property `item: Item?` cannot be received inside a `@Sendable` function in chain: Root -> Sheet -> Row. SafeDI builds `sheetBuilder: SendableInstantiator<Sheet>` on `Root` in a `@Sendable` function, which cannot capture `item: LazilyInstantiated<Item>` on `Root`, because `LazilyInstantiated<Item>` is not `Sendable`. Declare `item` on `Root` as `SendableLazilyInstantiated<Item>` to fix. A `SendableLazilyInstantiated` requires its instance type, `Item`, to be `Sendable`. Or, where it need not be `Sendable`, declare `sheetBuilder` on `Root` as `Instantiator<Sheet>`.
				\(fixtures["Root.swift"]):4:5: note: `item: LazilyInstantiated<Item>` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(item: LazilyInstantiated<Item>, rowBuilder: Instantiator<Row>, sheetBuilder: SendableInstantiator<Sheet>) { self.item = item; self.rowBuilder = rowBuilder; self.sheetBuilder = sheetBuilder }
					    @Instantiated let item: LazilyInstantiated<Item>
					    @Instantiated let rowBuilder: Instantiator<Row>
					    @Instantiated let sheetBuilder: SendableInstantiator<Sheet>
					}
					""",
					"""
					@Instantiable
					public final class Sheet: Instantiable, @unchecked Sendable {
					    public init(rowBuilder: Instantiator<Row>) { self.rowBuilder = rowBuilder }
					    @Instantiated let rowBuilder: Instantiator<Row>
					}
					""",
					"""
					@Instantiable
					public final class Item: Instantiable, @unchecked Sendable {
					    public init(rowBuilder: Instantiator<Row>) { self.rowBuilder = rowBuilder }
					    @Instantiated let rowBuilder: Instantiator<Row>
					}
					""",
					"""
					@Instantiable
					public final class Row: Instantiable, @unchecked Sendable {
					    public init(item: Item?, panelBuilder: SendableInstantiator<Panel>) { self.item = item; self.panelBuilder = panelBuilder }
					    @Received(onlyIfAvailable: true) let item: Item?
					    @Instantiated let panelBuilder: SendableInstantiator<Panel>
					}
					""",
					"""
					@Instantiable
					public final class Panel: Instantiable, @unchecked Sendable {
					    public init(item: SendableLazilyInstantiated<Item>) { self.item = item }
					    @Instantiated let item: SendableLazilyInstantiated<Item>
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_throwsSendableCaptureError_whenSendableBuilderEntersSendableCycleFunctionWithLazyDeclarationNotBeingBuilt() async {
		// As in `run_generatesCode_whenCallPassingNilToSendableCycleFunctionSitsInsideLazyDeclarationOfLabelBeingBuilt`, but
		// `Root`'s `rowBuilder` is `Sendable`: `Row`, built inside it, reads `Root`'s `item`, which is built there, as 2.4.5
		// reports.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Row.swift"]):4:5: error: @Received property `item: Item?` cannot be received inside a `@Sendable` function in chain: Root -> Row. SafeDI builds `rowBuilder: SendableInstantiator<Row>` on `Root` in a `@Sendable` function, which cannot capture `item: LazilyInstantiated<Item>` on `Root`, because `LazilyInstantiated<Item>` is not `Sendable`. Declare `item` on `Root` as `SendableLazilyInstantiated<Item>` to fix. A `SendableLazilyInstantiated` requires its instance type, `Item`, to be `Sendable`. Or, where it need not be `Sendable`, declare `rowBuilder` on `Root` as `Instantiator<Row>`.
				\(fixtures["Root.swift"]):4:5: note: `item: LazilyInstantiated<Item>` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true)
					public final class Root: Instantiable {
					    public init(item: LazilyInstantiated<Item>, rowBuilder: SendableInstantiator<Row>) { self.item = item; self.rowBuilder = rowBuilder }
					    @Instantiated let item: LazilyInstantiated<Item>
					    @Instantiated let rowBuilder: SendableInstantiator<Row>
					}
					""",
					"""
					@Instantiable
					public final class Item: Instantiable, @unchecked Sendable {
					    public init(rowBuilder: Instantiator<Row>) { self.rowBuilder = rowBuilder }
					    @Instantiated let rowBuilder: Instantiator<Row>
					}
					""",
					"""
					@Instantiable
					public final class Row: Instantiable, @unchecked Sendable {
					    public init(item: Item?, panelBuilder: SendableInstantiator<Panel>) { self.item = item; self.panelBuilder = panelBuilder }
					    @Received(onlyIfAvailable: true) let item: Item?
					    @Instantiated let panelBuilder: SendableInstantiator<Panel>
					}
					""",
					"""
					@Instantiable
					public final class Panel: Instantiable, @unchecked Sendable {
					    public init(item: SendableLazilyInstantiated<Item>) { self.item = item }
					    @Instantiated let item: SendableLazilyInstantiated<Item>
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// A root that builds `Zeta` first and six screens after it, each of which declares `childBuilder` and builds `Settings`,
	/// which receives it, in a `@Sendable` function. `Zeta`'s file comes last in source order.
	private static let sixScreensBesideCapturedOne = [
		seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let zeta: Zeta"] + (0..<6).map { "@Instantiated let screen\($0): Screen\($0)" }),
		child,
		settings,
	] + (["Zeta"] + (0..<6).map { "Screen\($0)" }).map { screen in
		seamFixtureType(named: screen, isFinalClass: true, declarations: ["@Instantiated let childBuilder: Instantiator<Child>", "@Instantiated let settingsBuilder: SendableInstantiator<Settings>"])
	}

	private static func sixScreensBesideCapturedOneDiagnostics(_ fixtures: FixturePaths) -> String {
		"""
		\(fixtures["Settings.swift"]):7:5: error: @Received property `childBuilder: Instantiator<Child>` cannot be received inside a `@Sendable` function in chain: Root -> Zeta -> Settings. SafeDI builds `settingsBuilder: SendableInstantiator<Settings>` on `Zeta` in a `@Sendable` function, which cannot capture `childBuilder: Instantiator<Child>` on `Zeta`, because `Instantiator<Child>` is not `Sendable`. Declare `childBuilder` on `Screen0`, `Screen1`, `Screen2`, `Screen3`, `Screen4`, and others, and this property, as `SendableInstantiator<Child>` to fix. `SendableInstantiator<Child>` builds `Child` in a `@Sendable` function, so what the tree of `Child` receives from outside that function must be `Sendable` too. Or, where it need not be `Sendable`, declare `settingsBuilder` on `Zeta` as `Instantiator<Settings>`.
		\(fixtures["Zeta.swift"]):8:5: note: `childBuilder: Instantiator<Child>` is declared here
		"""
	}

	private static let child = """
	@Instantiable
	public final class Child: Instantiable {
	    public init() {}
	}
	"""

	private static let settings = """
	@Instantiable
	public final class Settings: Instantiable {
	    public init(childBuilder: Instantiator<Child>) {
	        fatalError("SafeDI doesn't inspect the initializer body")
	    }

	    @Received let childBuilder: Instantiator<Child>
	}
	"""

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_generatesCode_whenSendableCallHoldsValueItWrapsForLoopFunctionTakingLazyWrapper() async throws {
		// `Opener` holds `leaf` lazily and builds `Hub` again, so `Hub`'s function takes the wrapper and `Reader` reads its
		// instance. `Provider`'s `SendableLazilyInstantiated<Hub>` is a `@Sendable` call of that function, but it holds
		// `leaf` as a `Sendable` value and wraps it inside the closure, which captures only the value: it compiles, and is
		// not refused as a `@Sendable` call that would pass a `LazilyInstantiated` it holds.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    public init(hub: Hub) {
				        self.hub = hub
				    }

				    @Instantiated let hub: Hub
				}
				""",
				"""
				@Instantiable
				public final class Hub: Instantiable, @unchecked Sendable {
				    public init(readerBuilder: Instantiator<Reader>, providerBuilder: Instantiator<Provider>) {
				        self.readerBuilder = readerBuilder
				        self.providerBuilder = providerBuilder
				    }

				    @Instantiated let readerBuilder: Instantiator<Reader>
				    @Instantiated let providerBuilder: Instantiator<Provider>
				}
				""",
				"""
				@Instantiable
				public final class Reader: Instantiable {
				    public init(opener: Opener, leaf: Leaf?) {
				        self.opener = opener
				        self.leaf = leaf
				    }

				    @Instantiated let opener: Opener
				    @Received(onlyIfAvailable: true) let leaf: Leaf?
				}
				""",
				"""
				@Instantiable
				public final class Opener: Instantiable {
				    public init(leaf: LazilyInstantiated<Leaf>, hub: Hub) {
				        self.leaf = leaf
				        self.hub = hub
				    }

				    @Instantiated let leaf: LazilyInstantiated<Leaf>
				    @Instantiated let hub: Hub
				}
				""",
				"""
				@Instantiable
				public final class Provider: Instantiable {
				    public init(leaf: Leaf, hubLazy: SendableLazilyInstantiated<Hub>) {
				        self.leaf = leaf
				        self.hubLazy = hubLazy
				    }

				    @Instantiated let leaf: Leaf
				    @Instantiated let hubLazy: SendableLazilyInstantiated<Hub>
				}
				""",
				"""
				@Instantiable
				public final class Leaf: Instantiable, Sendable {
				    public init() {}
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_hub(leaf: LazilyInstantiated<Leaf?>) -> Hub {
			            let readerBuilder = Instantiator<Reader> {
			                __safeDI_readerBuilder(leaf: leaf)
			            }
			            let providerBuilder = Instantiator<Provider>(__safeDI_providerBuilder)
			            return Hub(readerBuilder: readerBuilder, providerBuilder: providerBuilder)
			        }
			        func __safeDI_readerBuilder(leaf: LazilyInstantiated<Leaf?>) -> Reader {
			            let opener: Opener = __safeDI_opener()
			            return Reader(opener: opener, leaf: leaf.instance)
			        }
			        func __safeDI_opener() -> Opener {
			            let leaf = LazilyInstantiated<Leaf>(__safeDI_leaf)
			            let hub: Hub = __safeDI_hub(leaf: LazilyInstantiated<Leaf?> { leaf.instance })
			            return Opener(leaf: leaf, hub: hub)
			        }
			        func __safeDI_leaf() -> Leaf {
			            Leaf()
			        }
			        func __safeDI_providerBuilder() -> Provider {
			            let leaf = Leaf()
			            let hubLazy = SendableLazilyInstantiated<Hub> {
			                __safeDI_hubLazy(leaf: LazilyInstantiated<Leaf> { leaf })
			            }
			            return Provider(leaf: leaf, hubLazy: hubLazy)
			        }
			        @Sendable nonisolated func __safeDI_hubLazy(leaf: LazilyInstantiated<Leaf>) -> Hub {
			            let readerBuilder = Instantiator<Reader> {
			                __safeDI_readerBuilder_(leaf: leaf)
			            }
			            let providerBuilder = Instantiator<Provider>(__safeDI_providerBuilder_)
			            return Hub(readerBuilder: readerBuilder, providerBuilder: providerBuilder)
			        }
			        @Sendable nonisolated func __safeDI_readerBuilder_(leaf: LazilyInstantiated<Leaf>) -> Reader {
			            let opener: Opener = __safeDI_opener_()
			            return Reader(opener: opener, leaf: leaf.instance)
			        }
			        @Sendable nonisolated func __safeDI_opener_() -> Opener {
			            let leaf = LazilyInstantiated<Leaf>(__safeDI_leaf_)
			            let hub: Hub = __safeDI_hubLazy(leaf: leaf)
			            return Opener(leaf: leaf, hub: hub)
			        }
			        @Sendable nonisolated func __safeDI_providerBuilder_() -> Provider {
			            let leaf = Leaf()
			            let hubLazy = SendableLazilyInstantiated<Hub> {
			                __safeDI_hubLazy(leaf: LazilyInstantiated<Leaf> { leaf })
			            }
			            return Provider(leaf: leaf, hubLazy: hubLazy)
			        }
			        @Sendable nonisolated func __safeDI_leaf_() -> Leaf {
			            Leaf()
			        }
			        let hub: Hub = __safeDI_hub(leaf: LazilyInstantiated<Leaf?> { nil })
			        self.init(hub: hub)
			    }
			}
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_capturesTheRootsPlainWrapper_whenAnotherClassesCallsOfTheLoopFunctionHoldASendableOne() async throws {
		// `Root` holds `leaf` in a `LazilyInstantiated`, which `Hub`’s `@Sendable` function of `readerBuilder` captures. SafeDI
		// leaves that to the compiler, since `Hub` is in a loop: it warns in the Swift 5 language mode, and refuses the capture in Swift 6 (6.2: "capture of 'leaf' with non-Sendable type 'LazilyInstantiated<Leaf>' in a
		// '@Sendable' closure"). `Provider` and `Opener` hold theirs in a `SendableLazilyInstantiated` and build `Hub` again.
		let swiftFileContent = [
			"""
			@Instantiable(isRoot: true)
			public final class Root: Instantiable, @unchecked Sendable {
			    public init(leaf: LazilyInstantiated<Leaf>, hub: Hub) { self.leaf = leaf; self.hub = hub }
			    @Instantiated let leaf: LazilyInstantiated<Leaf>
			    @Instantiated let hub: Hub
			}
			""",
			"""
			@Instantiable
			public final class Hub: Instantiable, @unchecked Sendable {
			    public init(readerBuilder: SendableInstantiator<Reader>, providerBuilder: SendableInstantiator<Provider>) { self.readerBuilder = readerBuilder; self.providerBuilder = providerBuilder }
			    @Instantiated let readerBuilder: SendableInstantiator<Reader>
			    @Instantiated let providerBuilder: SendableInstantiator<Provider>
			}
			""",
			"""
			@Instantiable
			public final class Reader: Instantiable, @unchecked Sendable {
			    public init(opener: Opener, leaf: Leaf?, inner: Instantiator<Inner>) { self.opener = opener; self.leaf = leaf; self.inner = inner }
			    @Instantiated let opener: Opener
			    @Received(onlyIfAvailable: true) let leaf: Leaf?
			    @Instantiated let inner: Instantiator<Inner>
			}
			""",
			"""
			@Instantiable
			public final class Inner: Instantiable, @unchecked Sendable {
			    public init(leaf: Leaf?) { self.leaf = leaf }
			    @Received(onlyIfAvailable: true) let leaf: Leaf?
			}
			""",
			"""
			@Instantiable
			public final class Opener: Instantiable, @unchecked Sendable {
			    public init(leaf: SendableLazilyInstantiated<Leaf>, hub: LazilyInstantiated<Hub>) { self.leaf = leaf; self.hub = hub }
			    @Instantiated let leaf: SendableLazilyInstantiated<Leaf>
			    @Instantiated let hub: LazilyInstantiated<Hub>
			}
			""",
			"""
			@Instantiable
			public final class Provider: Instantiable, @unchecked Sendable {
			    public init(leaf: SendableLazilyInstantiated<Leaf>, hubLazy: SendableInstantiator<Hub>) { self.leaf = leaf; self.hubLazy = hubLazy }
			    @Instantiated let leaf: SendableLazilyInstantiated<Leaf>
			    @Instantiated let hubLazy: SendableInstantiator<Hub>
			}
			""",
			"""
			@Instantiable
			public final class Leaf: Instantiable, Sendable {
			    public init() {}
			}
			""",
		]
		let output = try await executeSafeDIToolTest(
			swiftFileContent: swiftFileContent,
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
			skipCompileVerification: true,
		)

		#expect(output.dependencyTreeFiles == ["Root+SafeDI.swift": """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		extension Root {
		    public convenience init() {
		        func __safeDI_leaf() -> Leaf {
		            Leaf()
		        }
		        let leaf = LazilyInstantiated<Leaf>(__safeDI_leaf)
		        @Sendable nonisolated func __safeDI_readerBuilder(leaf: LazilyInstantiated<Leaf>) -> Reader {
		            let opener: Opener = __safeDI_opener()
		            let inner = Instantiator<Inner> {
		                __safeDI_inner(leaf: leaf)
		            }
		            return Reader(opener: opener, leaf: leaf.instance, inner: inner)
		        }
		        @Sendable nonisolated func __safeDI_opener() -> Opener {
		            let leaf = SendableLazilyInstantiated<Leaf>(__safeDI_leaf_)
		            let hub = LazilyInstantiated<Hub> {
		                __safeDI_hub_(leaf: leaf)
		            }
		            return Opener(leaf: leaf, hub: hub)
		        }
		        @Sendable nonisolated func __safeDI_hub_(leaf: SendableLazilyInstantiated<Leaf>) -> Hub {
		            let readerBuilder = SendableInstantiator<Reader> {
		                __safeDI_readerBuilder(leaf: LazilyInstantiated<Leaf> { leaf.instance })
		            }
		            let providerBuilder = SendableInstantiator<Provider>(__safeDI_providerBuilder)
		            return Hub(readerBuilder: readerBuilder, providerBuilder: providerBuilder)
		        }
		        @Sendable nonisolated func __safeDI_providerBuilder() -> Provider {
		            let leaf = SendableLazilyInstantiated<Leaf>(__safeDI_leaf_)
		            let hubLazy = SendableInstantiator<Hub> {
		                __safeDI_hub_(leaf: leaf)
		            }
		            return Provider(leaf: leaf, hubLazy: hubLazy)
		        }
		        @Sendable nonisolated func __safeDI_leaf_() -> Leaf {
		            Leaf()
		        }
		        @Sendable nonisolated func __safeDI_inner(leaf: LazilyInstantiated<Leaf>) -> Inner {
		            Inner(leaf: leaf.instance)
		        }
		        func __safeDI_hub() -> Hub {
		            let readerBuilder = SendableInstantiator<Reader> {
		                __safeDI_readerBuilder(leaf: leaf)
		            }
		            let providerBuilder = SendableInstantiator<Provider>(__safeDI_providerBuilder)
		            return Hub(readerBuilder: readerBuilder, providerBuilder: providerBuilder)
		        }
		        let hub: Hub = __safeDI_hub()
		        self.init(leaf: leaf, hub: hub)
		    }
		}
		"""])

		let warnings = try await warningsGeneratedCodeDrawsInSwift5(besideFixture: swiftFileContent, generatedFiles: output.generatedFiles ?? [:], filesToDelete: &filesToDelete)
		#expect(warnings == nil || warnings == [
			"capture of 'leaf' with non-Sendable type 'LazilyInstantiated<Leaf>' in a '@Sendable' closure; this is an error in the Swift 6 language mode",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesLazyLeafOnThroughReceivedFunction_whenLoopTypeReceivesItsOwnBuilder() async throws {
		// `Reader` receives its own `readerBuilder`, so the mock calls `Reader`'s function from a `_received` function, a
		// call made by a function statement rather than inside a builder's closure, which captures nothing `@Sendable`:
		// the function takes `Opener`'s `LazilyInstantiated` and the `_received` function wraps the value it is passed.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true, generateMock: true)
				public final class Root: Instantiable {
				    public init(hub: Hub) { self.hub = hub }
				    @Instantiated public let hub: Hub
				}
				""",
				"""
				@Instantiable
				public final class Hub: Instantiable {
				    public init(readerBuilder: Instantiator<Reader>, providerBuilder: Instantiator<Provider>) { self.readerBuilder = readerBuilder; self.providerBuilder = providerBuilder }
				    @Instantiated public let readerBuilder: Instantiator<Reader>
				    @Instantiated public let providerBuilder: Instantiator<Provider>
				}
				""",
				"""
				@Instantiable
				public final class Reader: Instantiable {
				    public init(openerBuilder: Instantiator<Opener>, readerBuilder: Instantiator<Reader>, leaf: Leaf?) { self.openerBuilder = openerBuilder; self.readerBuilder = readerBuilder; self.leaf = leaf }
				    @Instantiated public let openerBuilder: Instantiator<Opener>
				    @Received public let readerBuilder: Instantiator<Reader>
				    @Received(onlyIfAvailable: true) public let leaf: Leaf?
				}
				""",
				"""
				@Instantiable
				public final class Opener: Instantiable {
				    public init(hub: Hub, leaf: LazilyInstantiated<Leaf>) { self.hub = hub; self.leaf = leaf }
				    @Instantiated public let hub: Hub
				    @Instantiated public let leaf: LazilyInstantiated<Leaf>
				}
				""",
				"""
				@Instantiable
				public final class Leaf: Instantiable, Sendable {
				    public init() {}
				}
				""",
				"""
				@Instantiable
				public final class Provider: Instantiable {
				    public init(readerBuilder: Instantiator<Reader>, leaf: Leaf) { self.readerBuilder = readerBuilder; self.leaf = leaf }
				    @Instantiated public let readerBuilder: Instantiator<Reader>
				    @Instantiated public let leaf: Leaf
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Root+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            hub: Hub.SafeDIMockConfiguration = .init(),
		            leaf: Leaf? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                hub: hub
		            )
		            self.leaf = leaf
		        }

		        var hub: Hub.SafeDIMockConfiguration { __safeDI_storage.hub }
		        let leaf: Leaf?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                hub: Hub.SafeDIMockConfiguration
		            ) {
		                self.hub = hub
		            }

		            let hub: Hub.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let leaf: Leaf? = safeDIOverrides.leaf
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_readerBuilder(leaf: LazilyInstantiated<Leaf>?, __safeDI_entered: __safeDI_Entered<Reader.SafeDIMockConfiguration>) -> Reader {
		            let readerBuilder = Instantiator<Reader> {
		                __safeDI_readerBuilder(leaf: leaf, __safeDI_entered: __safeDI_entered)
		            }
		            let openerBuilder = Instantiator<Opener> { __safeDI_openerBuilder(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.openerBuilder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(openerBuilder, readerBuilder, leaf?.instance) } else { Reader(openerBuilder: openerBuilder, readerBuilder: readerBuilder, leaf: leaf?.instance) }
		        }
		        func __safeDI_openerBuilder(__safeDI_entered: __safeDI_Entered<Opener.SafeDIMockConfiguration>) -> Opener {
		            let leaf = LazilyInstantiated<Leaf> {
		                __safeDI_leaf(safeDIOverrides: __safeDI_entered.configuration.leaf)
		            }
		            let hub: Hub = __safeDI_hub_(leaf: leaf, __safeDI_entered: __safeDI_entered.entering(0, Hub.SafeDIMockConfiguration()))
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(hub, leaf) } else { Opener(hub: hub, leaf: leaf) }
		        }
		        func __safeDI_hub_(leaf: LazilyInstantiated<Leaf>, __safeDI_entered: __safeDI_Entered<Hub.SafeDIMockConfiguration>) -> Hub {
		            let readerBuilder = Instantiator<Reader> {
		                __safeDI_readerBuilder(leaf: leaf, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.readerBuilder))
		            }
		            let providerBuilder = Instantiator<Provider> { __safeDI_providerBuilder(__safeDI_entered: __safeDI_entered.entering(3, __safeDI_entered.configuration.providerBuilder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(readerBuilder, providerBuilder) } else { Hub(readerBuilder: readerBuilder, providerBuilder: providerBuilder) }
		        }
		        func __safeDI_providerBuilder(__safeDI_entered: __safeDI_Entered<Provider.SafeDIMockConfiguration>) -> Provider {
		            let leaf = if let safeDIBuilder = __safeDI_entered.configuration.leaf { safeDIBuilder() } else { Leaf() }
		            let readerBuilder = Instantiator<Reader> {
		                __safeDI_readerBuilder(leaf: LazilyInstantiated<Leaf> { leaf }, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.readerBuilder))
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(readerBuilder, leaf) } else { Provider(readerBuilder: readerBuilder, leaf: leaf) }
		        }
		        func __safeDI_leaf(safeDIOverrides: (() -> Leaf)?) -> Leaf {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder() } else { Leaf() }
		        }
		        func __safeDI_readerBuilder_received(__safeDI_entered: __safeDI_Entered<Reader.SafeDIMockConfiguration>, leaf: Leaf?) -> Reader {
		            __safeDI_readerBuilder(leaf: leaf.map { value in LazilyInstantiated<Leaf>({ value }) }, __safeDI_entered: __safeDI_entered)
		        }
		        func __safeDI_providerBuilder_(__safeDI_entered: __safeDI_Entered<Provider.SafeDIMockConfiguration>) -> Provider {
		            let leaf = if let safeDIBuilder = __safeDI_entered.configuration.leaf { safeDIBuilder() } else { Leaf() }
		            let readerBuilder = Instantiator<Reader> {
		                __safeDI_readerBuilder_received_(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.readerBuilder), leaf: leaf)
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(readerBuilder, leaf) } else { Provider(readerBuilder: readerBuilder, leaf: leaf) }
		        }
		        func __safeDI_readerBuilder_received_(__safeDI_entered: __safeDI_Entered<Reader.SafeDIMockConfiguration>, leaf: Leaf?) -> Reader {
		            __safeDI_readerBuilder(leaf: leaf.map { value in LazilyInstantiated<Leaf>({ value }) }, __safeDI_entered: __safeDI_entered)
		        }
		        func __safeDI_hub(__safeDI_entered: __safeDI_Entered<Hub.SafeDIMockConfiguration>) -> Hub {
		            let readerBuilder = Instantiator<Reader> {
		                __safeDI_readerBuilder_received(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.readerBuilder), leaf: leaf)
		            }
		            let providerBuilder = Instantiator<Provider> { __safeDI_providerBuilder_(__safeDI_entered: __safeDI_entered.entering(3, __safeDI_entered.configuration.providerBuilder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(readerBuilder, providerBuilder) } else { Hub(readerBuilder: readerBuilder, providerBuilder: providerBuilder) }
		        }
		        let hub: Hub = __safeDI_hub(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.hub))
		        return Root(hub: hub)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Root+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_passesNilBeneathLazyWrapper_whenSendableBuilderOfItsOwnTypeReceivesSendableLazyWrapperOnlyIfAvailable() async throws {
		// `Card` builds itself through a `SendableInstantiator` and receives `pin` only if available as a
		// `SendableLazilyInstantiated`. Beneath `Panel`, the only `pin` above `Card` is `Root`'s `LazilyInstantiated`, which
		// does not answer that read, so every `Card` there is passed `nil`: a `SendableLazilyInstantiated` of that `pin`'s
		// instance would hand it `Root`'s `Pin`. Beneath `Drawer`, whose own `pin` answers the read, each `Card` hands it on.
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			"""
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(shelf: Shelf, pin: LazilyInstantiated<Pin>, panelBuilder: Instantiator<Panel>) { self.shelf = shelf; self.pin = pin; self.panelBuilder = panelBuilder }
			    @Instantiated let shelf: Shelf
			    @Instantiated let pin: LazilyInstantiated<Pin>
			    @Instantiated let panelBuilder: Instantiator<Panel>
			}
			""",
			"""
			@Instantiable
			public final class Panel: Instantiable {
			    public init(cardBuilder: ErasedInstantiator<Void, Card>) { self.cardBuilder = cardBuilder }
			    @Instantiated(fulfilledByType: "Card") let cardBuilder: ErasedInstantiator<Void, Card>
			}
			""",
			"""
			@Instantiable
			public final class Shelf: Instantiable {
			    public init(drawer: Instantiator<Drawer>, panelBuilder: ErasedInstantiator<Void, Panel>) { self.drawer = drawer; self.panelBuilder = panelBuilder }
			    @Instantiated let drawer: Instantiator<Drawer>
			    @Instantiated(fulfilledByType: "Panel") let panelBuilder: ErasedInstantiator<Void, Panel>
			}
			""",
			"""
			@Instantiable
			public final class Drawer: Instantiable {
			    public init(card: SendableLazilyInstantiated<Card>, pin: SendableLazilyInstantiated<Pin>) { self.card = card; self.pin = pin }
			    @Instantiated let card: SendableLazilyInstantiated<Card>
			    @Instantiated let pin: SendableLazilyInstantiated<Pin>
			}
			""",
			"""
			@Instantiable
			public final class Card: Instantiable, @unchecked Sendable {
			    public init(cardBuilder: SendableInstantiator<Card>, pin: SendableLazilyInstantiated<Pin>?) { self.cardBuilder = cardBuilder; self.pin = pin }
			    @Instantiated let cardBuilder: SendableInstantiator<Card>
			    @Received(onlyIfAvailable: true) let pin: SendableLazilyInstantiated<Pin>?
			}
			""",
			"""
			@Instantiable
			public final class Pin: Instantiable, Sendable {
			    public init() {}
			}
			""",
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)

		#expect(output.dependencyTreeFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_drawer() -> Drawer {
		            let pin = SendableLazilyInstantiated<Pin>(__safeDI_pin)
		            let card = SendableLazilyInstantiated<Card> {
		                __safeDI_card(pin: pin)
		            }
		            return Drawer(card: card, pin: pin)
		        }
		        @Sendable nonisolated func __safeDI_pin() -> Pin {
		            Pin()
		        }
		        @Sendable nonisolated func __safeDI_card(pin: SendableLazilyInstantiated<Pin>?) -> Card {
		            let cardBuilder = SendableInstantiator<Card> {
		                __safeDI_card(pin: pin)
		            }
		            return Card(cardBuilder: cardBuilder, pin: pin)
		        }
		        func __safeDI_panelBuilder() -> Panel {
		            let cardBuilder = ErasedInstantiator<Void, Card>(__safeDI_cardBuilder)
		            return Panel(cardBuilder: cardBuilder)
		        }
		        func __safeDI_cardBuilder() -> Card {
		            let cardBuilder = SendableInstantiator<Card> {
		                __safeDI_card(pin: nil)
		            }
		            return Card(cardBuilder: cardBuilder, pin: nil)
		        }
		        func __safeDI_shelf() -> Shelf {
		            let drawer = Instantiator<Drawer>(__safeDI_drawer)
		            let panelBuilder = ErasedInstantiator<Void, Panel>(__safeDI_panelBuilder)
		            return Shelf(drawer: drawer, panelBuilder: panelBuilder)
		        }
		        let shelf: Shelf = __safeDI_shelf()
		        func __safeDI_pin_() -> Pin {
		            Pin()
		        }
		        let pin = LazilyInstantiated<Pin>(__safeDI_pin_)
		        let panelBuilder = Instantiator<Panel>(__safeDI_panelBuilder)
		        self.init(shelf: shelf, pin: pin, panelBuilder: panelBuilder)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func run_capturesTheOpenersPlainWrapper_whenALoopsSecondLapReadsItsValueInASendableFunction() async throws {
		// `Hub` builds `Reader` through a `SendableInstantiator`; `Reader` renames the `leaf` above it and builds `Opener`,
		// which declares `leaf` as a plain `LazilyInstantiated` and builds `Hub` again. On that second lap the `@Sendable`
		// function of `readerBuilder` captures `Opener`’s wrapper, which SafeDI leaves
		// to the compiler: it warns in the Swift 5 language mode, and refuses the capture in Swift 6
		// (6.2: "capture of 'leaf' with non-Sendable type 'LazilyInstantiated<Leaf>' in a '@Sendable' closure").
		let swiftFileContent = [
			"""
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(hub: Hub, leaf: Leaf) { self.hub = hub; self.leaf = leaf }
			    @Instantiated let hub: Hub
			    @Instantiated let leaf: Leaf
			}
			""",
			"""
			@Instantiable
			public final class Hub: Instantiable {
			    public init(readerBuilder: SendableInstantiator<Reader>) { self.readerBuilder = readerBuilder }
			    @Instantiated let readerBuilder: SendableInstantiator<Reader>
			}
			""",
			"""
			@Instantiable
			public final class Reader: Instantiable {
			    public init(opener: Opener, currentLeaf: Leaf) { self.opener = opener; self.currentLeaf = currentLeaf }
			    @Instantiated let opener: Opener
			    @Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self) let currentLeaf: Leaf
			}
			""",
			"""
			@Instantiable
			public final class Opener: Instantiable {
			    public init(leaf: LazilyInstantiated<Leaf>, hub: Hub) { self.leaf = leaf; self.hub = hub }
			    @Instantiated let leaf: LazilyInstantiated<Leaf>
			    @Instantiated let hub: Hub
			}
			""",
			"""
			@Instantiable
			public final class Leaf: Instantiable, Sendable {
			    public init() {}
			}
			""",
		]
		let output = try await executeSafeDIToolTest(
			swiftFileContent: swiftFileContent,
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
			skipCompileVerification: true,
		)

		#expect(output.dependencyTreeFiles == ["Root+SafeDI.swift": """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		extension Root {
		    public convenience init() {
		        let leaf = Leaf()
		        @Sendable nonisolated func __safeDI_readerBuilder(leaf: LazilyInstantiated<Leaf>) -> Reader {
		            let opener: Opener = __safeDI_opener()
		            let currentLeaf: Leaf = leaf.instance // Declared as Reader.currentLeaf
		            return Reader(opener: opener, currentLeaf: currentLeaf)
		        }
		        @Sendable nonisolated func __safeDI_opener() -> Opener {
		            let leaf = LazilyInstantiated<Leaf>(__safeDI_leaf)
		            let hub: Hub = __safeDI_hub_(leaf: leaf)
		            return Opener(leaf: leaf, hub: hub)
		        }
		        @Sendable nonisolated func __safeDI_hub_(leaf: LazilyInstantiated<Leaf>) -> Hub {
		            let readerBuilder = SendableInstantiator<Reader> {
		                __safeDI_readerBuilder(leaf: leaf)
		            }
		            return Hub(readerBuilder: readerBuilder)
		        }
		        @Sendable nonisolated func __safeDI_leaf() -> Leaf {
		            Leaf()
		        }
		        func __safeDI_hub() -> Hub {
		            let readerBuilder = SendableInstantiator<Reader> {
		                __safeDI_readerBuilder(leaf: LazilyInstantiated<Leaf> { leaf })
		            }
		            return Hub(readerBuilder: readerBuilder)
		        }
		        let hub: Hub = __safeDI_hub()
		        self.init(hub: hub, leaf: leaf)
		    }
		}
		"""])

		let warnings = try await warningsGeneratedCodeDrawsInSwift5(besideFixture: swiftFileContent, generatedFiles: output.generatedFiles ?? [:], filesToDelete: &filesToDelete)
		#expect(warnings == nil || warnings == [
			"capture of 'leaf' with non-Sendable type 'LazilyInstantiated<Leaf>' in a '@Sendable' closure; this is an error in the Swift 6 language mode",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_typesARenameOfAnotherClassesParameterAsTheLine_whenItsLoopTypeBuildsItselfThroughASendableInstantiator() async throws {
		// `T4` renames `T2`'s `SendableLazilyInstantiated` `leaf` and builds itself through a `SendableInstantiator`; `T2` is
		// built both inside `Root`'s `@Sendable` builder and beneath `T1`. The mock's rename reads `leaf` as the mock's path
		// key binds it, so the class whose parameter it reads takes the wrapper its calls hold: a mock that compiled stays
		// generated. This typing is the mock's alone (`TypeKeyLayout.computeParameterTypes()`), and the test pins that the mock
		// compiles with it, not that it has to differ from production.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""

				""",
				"""
				@Instantiable(generateMock: true)
				public final class Root: Instantiable {
				    public init(t2: SendableInstantiator<T2>, t1: LazilyInstantiated<T1>) { self.t2 = t2; self.t1 = t1 }
				    @Instantiated let t2: SendableInstantiator<T2>
				    @Instantiated let t1: LazilyInstantiated<T1>
				}
				""",
				"""
				@Instantiable
				public final class T1: Instantiable {
				    public init(t2: Instantiator<T2>) { self.t2 = t2 }
				    @Instantiated let t2: Instantiator<T2>
				}
				""",
				"""
				@Instantiable
				public final class T2: Instantiable {
				    public init(leaf: SendableLazilyInstantiated<Leaf>, t3: T3, t2: Instantiator<T2>) { self.leaf = leaf; self.t3 = t3; self.t2 = t2 }
				    @Instantiated let leaf: SendableLazilyInstantiated<Leaf>
				    @Instantiated let t3: T3
				    @Instantiated let t2: Instantiator<T2>
				}
				""",
				"""
				@Instantiable
				public final class T3: Instantiable {
				    public init(t4: T4, t2: Instantiator<T2>) { self.t4 = t4; self.t2 = t2 }
				    @Instantiated let t4: T4
				    @Instantiated let t2: Instantiator<T2>
				}
				""",
				"""
				@Instantiable
				public final class T4: Instantiable {
				    public init(t4Lazy: SendableInstantiator<T4>, leafAlias: Leaf) { self.t4Lazy = t4Lazy; self.leafAlias = leafAlias }
				    @Instantiated let t4Lazy: SendableInstantiator<T4>
				    @Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self) let leafAlias: Leaf
				}
				""",
				"""
				@Instantiable
				public final class Leaf: Instantiable, Sendable { public init() {} }
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Root+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            t2: T2.SafeDIMockConfiguration = .init(),
		            t1: T1.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                t2: t2,
		                t1: t1
		            )
		        }

		        var t2: T2.SafeDIMockConfiguration { __safeDI_storage.t2 }
		        var t1: T1.SafeDIMockConfiguration { __safeDI_storage.t1 }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                t2: T2.SafeDIMockConfiguration,
		                t1: T1.SafeDIMockConfiguration
		            ) {
		                self.t2 = t2
		                self.t1 = t1
		            }

		            let t2: T2.SafeDIMockConfiguration
		            let t1: T1.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        nonisolated struct __safeDI_Configured<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		        }
		        nonisolated final class __safeDI_Place: Sendable {
		            let slot: Int?
		            let isNearestOfType: Bool
		            let configured: any Sendable
		            let above: __safeDI_Place?
		            let jump: __safeDI_Place?
		            let nearestOfTypeAbove: __safeDI_Place?
		            let configuredType: ObjectIdentifier
		            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_Place]
		            let depth: Int
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: any Sendable, above: __safeDI_Place?) {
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
		        nonisolated struct __safeDI_Entered<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		            var top: __safeDI_Place?
		            func nearest<Handed: Sendable>(_: Handed.Type) -> Handed? {
		                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
		                return found.configuration
		            }
		            func entering<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_Configured<Handed> {
		                        return .init(configuration: found.configuration, top: place)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(configuration: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(configuration: nearest), above: top))
		                }
		                let configuration = handed()
		                return .init(configuration: configuration, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(configuration: configuration), above: top))
		            }
		            func enteringNearest<Handed: Sendable>(_ handed: Handed) -> __safeDI_Entered<Handed> {
		                .init(configuration: handed, top: __safeDI_Place(slot: nil, isNearestOfType: true, configured: __safeDI_Configured(configuration: handed), above: top))
		            }
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        let __safeDI_t2__overrides = safeDIOverrides.t2
		        @Sendable nonisolated func __safeDI_t2(__safeDI_entered: __safeDI_Entered<T2.SafeDIMockConfiguration>) -> T2 {
		            let __safeDI_leaf__safeDIBuilder = __safeDI_entered.configuration.leaf
		            let leaf = SendableLazilyInstantiated<Leaf> {
		                __safeDI_leaf(safeDIOverrides: __safeDI_leaf__safeDIBuilder)
		            }
		            let t3: T3 = __safeDI_t3(leaf: leaf, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.t3))
		            let t2 = Instantiator<T2> { __safeDI_t2(__safeDI_entered: __safeDI_entered.entering(2, T2.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(leaf, t3, t2) } else { T2(leaf: leaf, t3: t3, t2: t2) }
		        }
		        @Sendable nonisolated func __safeDI_t3(leaf: SendableLazilyInstantiated<Leaf>, __safeDI_entered: __safeDI_Entered<T3.SafeDIMockConfiguration>) -> T3 {
		            let t4: T4 = __safeDI_t4(leaf: leaf.instance, __safeDI_entered: __safeDI_entered.enteringNearest(__safeDI_entered.configuration.t4))
		            let t2 = Instantiator<T2> { __safeDI_t2(__safeDI_entered: __safeDI_entered.entering(2, T2.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t4, t2) } else { T3(t4: t4, t2: t2) }
		        }
		        @Sendable nonisolated func __safeDI_leaf(safeDIOverrides: (@Sendable () -> Leaf)?) -> Leaf {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder() } else { Leaf() }
		        }
		        @Sendable nonisolated func __safeDI_t4(leaf: Leaf, __safeDI_entered: __safeDI_Entered<T4.SafeDIMockConfiguration>) -> T4 {
		            let t4Lazy = SendableInstantiator<T4> {
		                __safeDI_t4(leaf: leaf, __safeDI_entered: __safeDI_entered.entering(1, T4.SafeDIMockConfiguration(), nearestOfType: true))
		            }
		            let leafAlias: Leaf = leaf // Declared as T4.leafAlias
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t4Lazy, leafAlias) } else { T4(t4Lazy: t4Lazy, leafAlias: leafAlias) }
		        }
		        let t2 = SendableInstantiator<T2> { __safeDI_t2(__safeDI_entered: __safeDI_entered.enteringNearest(__safeDI_t2__overrides)) }
		        func __safeDI_t1(safeDIOverrides: T1.SafeDIMockConfiguration) -> T1 {
		            func __safeDI_t2(__safeDI_entered: __safeDI_Entered<T2.SafeDIMockConfiguration>) -> T2 {
		                let __safeDI_leaf__safeDIBuilder = __safeDI_entered.configuration.leaf
		                let leaf = SendableLazilyInstantiated<Leaf> {
		                    __safeDI_leaf(safeDIOverrides: __safeDI_leaf__safeDIBuilder)
		                }
		                let t3: T3 = __safeDI_t3(leaf: leaf, __safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.t3))
		                let t2 = Instantiator<T2> { __safeDI_t2(__safeDI_entered: __safeDI_entered.entering(2, T2.SafeDIMockConfiguration(), nearestOfType: true)) }
		                return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(leaf, t3, t2) } else { T2(leaf: leaf, t3: t3, t2: t2) }
		            }
		            func __safeDI_t3(leaf: SendableLazilyInstantiated<Leaf>, __safeDI_entered: __safeDI_Entered<T3.SafeDIMockConfiguration>) -> T3 {
		                func __safeDI_t4_(__safeDI_entered: __safeDI_Entered<T4.SafeDIMockConfiguration>) -> T4 {
		                    let t4Lazy = SendableInstantiator<T4> {
		                        __safeDI_t4(leaf: leaf.instance, __safeDI_entered: __safeDI_entered.entering(1, T4.SafeDIMockConfiguration(), nearestOfType: true))
		                    }
		                    let leafAlias: Leaf = leaf.instance // Declared as T4.leafAlias
		                    return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t4Lazy, leafAlias) } else { T4(t4Lazy: t4Lazy, leafAlias: leafAlias) }
		                }
		                let t4: T4 = __safeDI_t4_(__safeDI_entered: __safeDI_entered.enteringNearest(__safeDI_entered.configuration.t4))
		                let t2 = Instantiator<T2> { __safeDI_t2(__safeDI_entered: __safeDI_entered.entering(2, T2.SafeDIMockConfiguration(), nearestOfType: true)) }
		                return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t4, t2) } else { T3(t4: t4, t2: t2) }
		            }
		            let t2 = Instantiator<T2> { __safeDI_t2(__safeDI_entered: __safeDI_entered.entering(2, safeDIOverrides.t2, nearestOfType: true)) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(t2) } else { T1(t2: t2) }
		        }
		        let t1 = LazilyInstantiated<T1> {
		            __safeDI_t1(safeDIOverrides: safeDIOverrides.t1)
		        }
		        return Root(t2: t2, t1: t1)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Root+SafeDIMock.swift"] ?? "")")
	}
}
