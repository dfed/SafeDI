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

struct SafeDIToolMockGenerationErrorTests: ~Copyable {
	// MARK: Initialization

	init() throws {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try! FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Error Tests

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_closesCycleWithConstantCallingEnclosingBuilder_whenPartiallyLazyCycleCrossesInstantiatorBoundary() async throws {
		// `CachedItem.mock(name:)` builds `player`, whose instantiator builds a `CachedItem` again, whose `player` closes the
		// cycle by calling the function the mock builds `player` with.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public struct Player: Instantiable {
				    public init(cachedItemBuilder: Instantiator<CachedItem>) {
				        self.cachedItemBuilder = cachedItemBuilder
				    }
				    @Instantiated let cachedItemBuilder: Instantiator<CachedItem>
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public struct CachedItem: Instantiable {
				    public init(player: Player, name: String) {
				        self.player = player
				        self.name = name
				    }
				    @Instantiated let player: Player
				    @Forwarded let name: String
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"CachedItem+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension CachedItem {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            player: Player.SafeDIMockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                player: player
			            )
			        }

			        var player: Player.SafeDIMockConfiguration { __safeDI_storage.player }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                player: Player.SafeDIMockConfiguration
			            ) {
			                self.player = player
			            }

			            let player: Player.SafeDIMockConfiguration
			        }
			    }

			    static func mock(
			        name: String,
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> CachedItem {
			        let __safeDI_entered = __safeDI_Entered(configuration: ())
			        func __safeDI_player(__safeDI_entered: __safeDI_Entered<Player.SafeDIMockConfiguration>) -> Player {
			            let cachedItemBuilder = Instantiator<CachedItem> {
			                __safeDI_cachedItemBuilder(name: $0, __safeDI_entered: __safeDI_entered.entering(1, CachedItem.SafeDIMockConfiguration()))
			            }
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(cachedItemBuilder) } else { Player(cachedItemBuilder: cachedItemBuilder) }
			        }
			        func __safeDI_cachedItemBuilder(name: String, __safeDI_entered: __safeDI_Entered<CachedItem.SafeDIMockConfiguration>) -> CachedItem {
			            let player: Player = __safeDI_player(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.player))
			            return CachedItem(player: player, name: name)
			        }
			        let player: Player = __safeDI_player(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.player))
			        return CachedItem(player: player, name: name)
			    }
			}
			#endif

			#if DEBUG
			extension CachedItem {
			    /// Configuration for how this type is constructed within a mock tree.
			    struct SafeDIMockConfiguration {
			        init(
			            player: Player.SafeDIMockConfiguration = .init(),
			            _ safeDIBuilder: ((Player, String) -> CachedItem)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                player: player,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var player: Player.SafeDIMockConfiguration { __safeDI_storage.player }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: ((Player, String) -> CachedItem)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                player: Player.SafeDIMockConfiguration,
			                safeDIBuilder: ((Player, String) -> CachedItem)?
			            ) {
			                self.player = player
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let player: Player.SafeDIMockConfiguration
			            let safeDIBuilder: ((Player, String) -> CachedItem)?
			        }
			    }
			}
			#endif
			""",
			"Player+SafeDIMock.swift": generatedFileHeader + """
			#if DEBUG
			extension Player {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            cachedItemBuilder: CachedItem.SafeDIMockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                cachedItemBuilder: cachedItemBuilder
			            )
			        }

			        var cachedItemBuilder: CachedItem.SafeDIMockConfiguration { __safeDI_storage.cachedItemBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                cachedItemBuilder: CachedItem.SafeDIMockConfiguration
			            ) {
			                self.cachedItemBuilder = cachedItemBuilder
			            }

			            let cachedItemBuilder: CachedItem.SafeDIMockConfiguration
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Player {
			        let __safeDI_entered = __safeDI_Entered(configuration: ())
			        func __safeDI_cachedItemBuilder(name: String, __safeDI_entered: __safeDI_Entered<CachedItem.SafeDIMockConfiguration>) -> CachedItem {
			            let player: Player = __safeDI_player(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.player))
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(player, name) } else { CachedItem(player: player, name: name) }
			        }
			        func __safeDI_player(__safeDI_entered: __safeDI_Entered<Player.SafeDIMockConfiguration>) -> Player {
			            let cachedItemBuilder = Instantiator<CachedItem> {
			                __safeDI_cachedItemBuilder(name: $0, __safeDI_entered: __safeDI_entered.entering(1, CachedItem.SafeDIMockConfiguration()))
			            }
			            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(cachedItemBuilder) } else { Player(cachedItemBuilder: cachedItemBuilder) }
			        }
			        let cachedItemBuilder = Instantiator<CachedItem> {
			            __safeDI_cachedItemBuilder(name: $0, __safeDI_entered: __safeDI_entered.entering(1, safeDIOverrides.cachedItemBuilder))
			        }
			        return Player(cachedItemBuilder: cachedItemBuilder)
			    }
			}
			#endif

			#if DEBUG
			extension Player {
			    /// Configuration for how this type is constructed within a mock tree.
			    struct SafeDIMockConfiguration {
			        init(
			            _ safeDIBuilder: ((Instantiator<CachedItem>) -> Player)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: ((Instantiator<CachedItem>) -> Player)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                safeDIBuilder: ((Instantiator<CachedItem>) -> Player)?
			            ) {
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let safeDIBuilder: ((Instantiator<CachedItem>) -> Player)?
			        }
			    }
			}
			#endif
			""",
			"SafeDIMockConfiguration.swift": """
			// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
			// Any modifications made to this file will be overwritten on subsequent builds.
			// Please refrain from editing this file directly.

			#if DEBUG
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
			nonisolated final class __safeDI_Place {
			    let slot: Int
			    let configured: AnyObject
			    let above: __safeDI_Place?
			    init(slot: Int, configured: AnyObject, above: __safeDI_Place?) {
			        self.slot = slot
			        self.configured = configured
			        self.above = above
			    }
			}
			nonisolated struct __safeDI_Entered<Configuration> {
			    init(configuration: @autoclosure @escaping () -> Configuration) {
			        self.init(made: __safeDI_Made<Configuration>(configuration), top: nil)
			    }
			    init(made: __safeDI_Made<Configuration>, top: __safeDI_Place?) {
			        self.made = made
			        self.top = top
			    }
			    let made: __safeDI_Made<Configuration>
			    var configuration: Configuration { made.configuration }
			    let top: __safeDI_Place?
			    func place(of slot: Int) -> __safeDI_Place? {
			        var next = top
			        while let place = next, place.slot != slot {
			            next = place.above
			        }
			        return next
			    }
			    func entering<Handed>(_ slot: Int, _ handed: @autoclosure @escaping () -> Handed) -> __safeDI_Entered<Handed> {
			        if let place = place(of: slot), let found = place.configured as? __safeDI_Made<Handed> {
			            return __safeDI_Entered<Handed>(made: found, top: place)
			        }
			        let made = __safeDI_Made<Handed>(handed)
			        return __safeDI_Entered<Handed>(made: made, top: __safeDI_Place(slot: slot, configured: made, above: top))
			    }
			}
			#endif

			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_throwsError_whenConstantDependencyCycleExists() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["C.swift"]):4:5: error: Dependency cycle: `A` -> `B` -> `C` -> `A`. SafeDI accepts a dependency cycle when one of the dependencies that instantiate along it is an @Instantiated instantiator, such as an `Instantiator` or `ErasedInstantiator`, which builds its type each time it is called. Change one of `a: A`, `b: B`, `c: C` to an instantiator.
				\(fixtures["A.swift"]):1:1: note: `A` is part of the cycle
				\(fixtures["B.swift"]):1:1: note: `B` is part of the cycle
				\(fixtures["C.swift"]):1:1: note: `C` is part of the cycle
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true, generateMock: true)
					public struct Root: Instantiable {
					    public init(a: A) { self.a = a }
					    @Instantiated let a: A
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public struct A: Instantiable {
					    public init(b: B) { self.b = b }
					    @Instantiated let b: B
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public struct B: Instantiable {
					    public init(c: C) { self.c = c }
					    @Instantiated let c: C
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public struct C: Instantiable {
					    public init(a: A) { self.a = a }
					    @Instantiated let a: A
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
	mutating func mock_throwsError_whenRenamedReceiveBeneathSharedSubtreeClosesCycleOnDeclarationAbove() async {
		// Each screen's mock builds `Parent`, whose shared subtree renames `parent` to `owner` beneath `Hub`: the receive
		// closes a constant cycle on the entry of `parent` above the subtree, so the cycle validation that skips subtrees
		// closing no cycle (`MockRootCycleSubtrees`) still walks it and reports the cycle.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Hub.swift"]):4:5: error: Dependency cycle: `Parent` -> `Hub` -> `Parent`. `Hub` receives `owner: Parent`, which is still being built when `Hub` is built. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
				\(fixtures["Parent.swift"]):1:1: note: `Parent` is part of the cycle
				\(fixtures["Hub.swift"]):1:1: note: `Hub` is part of the cycle
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public final class Screen0: Instantiable {
					    public init(parent: Parent) { self.parent = parent }
					    @Instantiated let parent: Parent
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public final class Screen1: Instantiable {
					    public init(parent: Parent) { self.parent = parent }
					    @Instantiated let parent: Parent
					}
					""",
					"""
					@Instantiable
					public final class Parent: Instantiable {
					    public init(hub: Hub) { self.hub = hub }
					    @Instantiated let hub: Hub
					}
					""",
					"""
					@Instantiable
					public final class Hub: Instantiable {
					    public init(owner: Parent) { self.owner = owner }
					    @Received(fulfilledByDependencyNamed: "parent", ofType: Parent.self) let owner: Parent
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
	mutating func mock_throwsError_whenCycleClosesInsideSubtreeOfAdditionalMockRootThatNoEntryAboveCarriesLabelOf() async {
		// `Screen`'s mock exists only because it is listed in additionalMocksToGenerate, so its cycle validation is the only
		// cycle check its tree gets. No entry above `Parent` carries a label of `Parent`'s subtree, but `Leaf` receives the
		// `hub` it is built inside, an entry inside the subtree, so the walk that skips the subtrees closing no cycle
		// (`MockRootCycleSubtrees`) still walks it and reports the cycle.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Leaf.swift"]):4:5: error: Dependency cycle: `Hub` -> `Leaf` -> `Hub`. `Leaf` receives `hub: Hub`, which is still being built when `Leaf` is built. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
				\(fixtures["Hub.swift"]):1:1: note: `Hub` is part of the cycle
				\(fixtures["Leaf.swift"]):1:1: note: `Leaf` is part of the cycle
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					#SafeDIConfiguration(additionalMocksToGenerate: ["Screen"])
					""",
					"""
					@Instantiable
					public final class Screen: Instantiable {
					    public init(parent: Parent) { self.parent = parent }
					    @Instantiated let parent: Parent
					}
					""",
					"""
					@Instantiable
					public final class Parent: Instantiable {
					    public init(hub: Hub) { self.hub = hub }
					    @Instantiated let hub: Hub
					}
					""",
					"""
					@Instantiable
					public final class Hub: Instantiable {
					    public init(leaf: Leaf) { self.leaf = leaf }
					    @Instantiated let leaf: Leaf
					}
					""",
					"""
					@Instantiable
					public final class Leaf: Instantiable {
					    public init(hub: Hub) { self.hub = hub }
					    @Received let hub: Hub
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
	mutating func mock_throwsError_whenCycleClosesOnAdditionalMockRootsOwnChildBesidePromotedDependency() async {
		// `Leaf` receives the `hub` it is built inside, and no record between declares `hub`: the declaration the receive
		// closes on is the mock root's own child, which the walk finds among the mock root's declarations, its promoted
		// `theme` included.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Leaf.swift"]):4:5: error: Dependency cycle: `Hub` -> `Leaf` -> `Hub`. `Leaf` receives `hub: Hub`, which is still being built when `Leaf` is built. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
				\(fixtures["Hub.swift"]):1:1: note: `Hub` is part of the cycle
				\(fixtures["Leaf.swift"]):1:1: note: `Leaf` is part of the cycle
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					#SafeDIConfiguration(additionalMocksToGenerate: ["Screen"])
					""",
					"""
					@Instantiable
					public final class Screen: Instantiable {
					    public init(theme: Theme, hub: Hub) { self.theme = theme; self.hub = hub }
					    @Received let theme: Theme
					    @Instantiated let hub: Hub
					}
					""",
					"""
					@Instantiable
					public final class Theme: Instantiable {
					    public init() {}
					}
					""",
					"""
					@Instantiable
					public final class Hub: Instantiable {
					    public init(leaf: Leaf) { self.leaf = leaf }
					    @Instantiated let leaf: Leaf
					}
					""",
					"""
					@Instantiable
					public final class Leaf: Instantiable {
					    public init(hub: Hub) { self.hub = hub }
					    @Received let hub: Hub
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
	mutating func mock_reportsFirstCycleTheWholeWalkReports_whenCycleClosesAbovePathAndInsideSharedSubtree() async {
		// The first screen's tree closes a cycle on the path above the shared `Parent`, through `Lead`, which receives
		// `screenState`, and another inside `Parent`'s subtree, where `Leaf` receives `hub`. The walk reports the one it
		// reaches first, as the whole walk does, and the second screen's tree the one inside the shared subtree.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Lead.swift"]):4:5: error: Dependency cycle: `ScreenState` -> `Lead` -> `ScreenState`. `Lead` receives `screenState: ScreenState`, which is still being built when `Lead` is built. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
				\(fixtures["ScreenState.swift"]):1:1: note: `ScreenState` is part of the cycle
				\(fixtures["Lead.swift"]):1:1: note: `Lead` is part of the cycle
				\(fixtures["Leaf.swift"]):4:5: error: Dependency cycle: `Hub` -> `Leaf` -> `Hub`. `Leaf` receives `hub: Hub`, which is still being built when `Leaf` is built. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
				\(fixtures["Hub.swift"]):1:1: note: `Hub` is part of the cycle
				\(fixtures["Leaf.swift"]):1:1: note: `Leaf` is part of the cycle
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public final class Screen0: Instantiable {
					    public init(screenState: ScreenState, parent: Parent) { self.screenState = screenState; self.parent = parent }
					    @Instantiated let screenState: ScreenState
					    @Instantiated let parent: Parent
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public final class Screen1: Instantiable {
					    public init(parent: Parent) { self.parent = parent }
					    @Instantiated let parent: Parent
					}
					""",
					"""
					@Instantiable
					public final class ScreenState: Instantiable {
					    public init(lead: Lead) { self.lead = lead }
					    @Instantiated let lead: Lead
					}
					""",
					"""
					@Instantiable
					public final class Lead: Instantiable {
					    public init(screenState: ScreenState) { self.screenState = screenState }
					    @Received let screenState: ScreenState
					}
					""",
					"""
					@Instantiable
					public final class Parent: Instantiable {
					    public init(hub: Hub) { self.hub = hub }
					    @Instantiated let hub: Hub
					}
					""",
					"""
					@Instantiable
					public final class Hub: Instantiable {
					    public init(leaf: Leaf) { self.leaf = leaf }
					    @Instantiated let leaf: Leaf
					}
					""",
					"""
					@Instantiable
					public final class Leaf: Instantiable {
					    public init(hub: Hub) { self.hub = hub }
					    @Received let hub: Hub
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
	mutating func mock_saysDeclaringReceivedPropertyClosesCycle_whenOptionalFormIsRequiredInTreeOfDeclarationStillBeingBuilt() async {
		// A mock binds every property its tree receives from above it, so a required receive is unfulfillable there only
		// where the declaration that would answer its non-optional form is still being built, as `parent: Parent` is where
		// its tree builds Child.
		await assertThrowsError(
			diagnostics: { fixtures in
				"\(fixtures["Child.swift"]):4:5: error: @Received property `parent: Parent?` is not @Instantiated or @Forwarded in chain: Screen -> Parent -> Child. Declaring `@Instantiated let parent: Parent` would close a dependency cycle wherever it is declared, because the tree of `Parent` requires `parent`, which is still being built there. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required."
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(parent: Parent) { self.parent = parent }
					    @Instantiated let parent: Parent
					}
					""",
					"""
					@Instantiable
					public final class Parent: Instantiable {
					    public init(child: Child) { self.child = child }
					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					public final class Child: Instantiable {
					    public init(parent: Parent?) { self.parent = parent }
					    @Received let parent: Parent?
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
	mutating func mock_throwsError_whenReceivedPropertyIsHiddenByAliasReusingItsLabel() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Child.swift"]):4:5: error: @Received property `analytics: Analytics` is hidden in chain: Root -> Mid -> Child. `Mid` declares `analytics: EventTracker` with the same label, so the types below `Mid` receive `analytics: EventTracker` instead. Give `analytics: EventTracker` on `Mid` a different label to fix.
				\(fixtures["Mid.swift"]):4:5: note: `analytics: EventTracker` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public struct Root: Instantiable {
					    public init(analytics: Analytics, mid: Mid) { self.analytics = analytics; self.mid = mid }
					    @Instantiated let analytics: Analytics
					    @Instantiated let mid: Mid
					}
					""",
					"""
					public protocol EventTracker {}
					@Instantiable
					public final class Analytics: Instantiable, EventTracker {
					    public init() {}
					}
					""",
					"""
					@Instantiable
					public struct Mid: Instantiable {
					    public init(analytics: EventTracker, child: Child) { self.analytics = analytics; self.child = child }
					    @Received(fulfilledByDependencyNamed: "analytics", ofType: Analytics.self) let analytics: EventTracker
					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					public struct Child: Instantiable {
					    public init(analytics: Analytics) { self.analytics = analytics }
					    @Received let analytics: Analytics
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
	mutating func mock_throwsError_whenReceivedPropertyIsHiddenByAliasReusingItsLabelInTreeOfTypeListedInAdditionalMocksToGenerate() async throws {
		// Top is defined in a dependent module without generateMock: true.
		let dependentModuleOutput = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable
				public struct Top: Instantiable {
				    public init(analytics: Analytics, mid: Mid) { self.analytics = analytics; self.mid = mid }
				    @Instantiated let analytics: Analytics
				    @Instantiated let mid: Mid
				}
				""",
				"""
				public protocol EventTracker {}
				@Instantiable
				public final class Analytics: Instantiable, EventTracker {
				    public init() {}
				}
				""",
				"""
				@Instantiable
				public struct Mid: Instantiable {
				    public init(analytics: EventTracker, child: Child) { self.analytics = analytics; self.child = child }
				    @Received(fulfilledByDependencyNamed: "analytics", ofType: Analytics.self) let analytics: EventTracker
				    @Instantiated let child: Child
				}
				""",
				"""
				@Instantiable
				public struct Child: Instantiable {
				    public init(analytics: Analytics) { self.analytics = analytics }
				    @Received let analytics: Analytics
				}
				""",
			],
			filesToDelete: &filesToDelete,
			moduleMembershipArguments: ["--module-name", "DependentModule", "--package-name", "Example"],
		)
		let dependentModuleFixtures = dependentModuleOutput.fixtures

		await assertThrowsError(
			diagnostics: { _ in
				"""
				\(dependentModuleFixtures["Child.swift"]):4:5: error: @Received property `analytics: Analytics` is hidden in chain: Top -> Mid -> Child. `Mid` declares `analytics: EventTracker` with the same label, so the types below `Mid` receive `analytics: EventTracker` instead. Give `analytics: EventTracker` on `Mid` a different label to fix.
				\(dependentModuleFixtures["Mid.swift"]):4:5: note: `analytics: EventTracker` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					#SafeDIConfiguration(
					    additionalMocksToGenerate: [
					        "Top",
					    ]
					)
					""",
				],
				dependentModuleInfoPaths: [dependentModuleOutput.writtenModuleInfoOutputPath],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_throwsError_whenMockedTypesRenameNamesAnotherTypeThanInstantiatedPropertyOfItsLabel() async {
		// The mock would bind the rename to an `x_X2` it builds, where the mocked type's own `x: X` is the property the
		// rename refers to.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Child.swift"]):5:5: error: @Received(fulfilledByDependencyNamed:ofType:) property `vendor: Vendor` renames `x: X2`, but `Child` declares `x: X`, and a rename refers to the property of that name on its own type. Write `ofType: X.self` to rename `x: X`, or give `x: X` on `Child` a different label to rename `x: X2` from further up the tree.
				\(fixtures["Child.swift"]):4:5: note: `x: X` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					public protocol Vendor {}

					@Instantiable
					public final class X: Vendor, Instantiable { public init() {} }
					""",
					"""
					@Instantiable
					public final class X2: Vendor, Instantiable { public init() {} }
					""",
					"""
					@Instantiable(generateMock: true)
					public final class Child: Instantiable {
					    public init(x: X, vendor: Vendor) { self.x = x; self.vendor = vendor }
					    @Instantiated let x: X
					    @Received(fulfilledByDependencyNamed: "x", ofType: X2.self) let vendor: Vendor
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
	mutating func mock_throwsError_whenPromotedDependencysRenameNamesAnotherTypeThanInstantiatedPropertyOfItsLabel() async {
		// Child is built only by Parent's mock, which promotes it.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Child.swift"]):5:5: error: @Received(fulfilledByDependencyNamed:ofType:) property `vendor: Vendor` renames `x: X2`, but `Child` declares `x: X`, and a rename refers to the property of that name on its own type. Write `ofType: X.self` to rename `x: X`, or give `x: X` on `Child` a different label to rename `x: X2` from further up the tree.
				\(fixtures["Child.swift"]):4:5: note: `x: X` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					public protocol Vendor {}

					@Instantiable
					public final class X: Vendor, Instantiable { public init() {} }
					""",
					"""
					@Instantiable
					public final class X2: Vendor, Instantiable { public init() {} }
					""",
					"""
					@Instantiable
					public final class Child: Instantiable {
					    public init(x: X, vendor: Vendor) { self.x = x; self.vendor = vendor }
					    @Instantiated let x: X
					    @Received(fulfilledByDependencyNamed: "x", ofType: X2.self) let vendor: Vendor
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public final class Parent: Instantiable {
					    public init(child: Child) { self.child = child }
					    @Received let child: Child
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
	mutating func mock_throwsError_whenRequiredOptionalReceivedPropertyIsHiddenByPropertyOfAnotherTypeWithSameLabel() async {
		// A required `analytics: Analytics?` resolves to a closer `analytics: Analytics`, but not to `Mid`'s
		// `analytics: OtherAnalytics`.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Child.swift"]):4:5: error: @Received property `analytics: Analytics?` is hidden in chain: Root -> Mid -> Child. `Mid` declares `analytics: OtherAnalytics` with the same label, so the types below `Mid` receive `analytics: OtherAnalytics` instead. Give `analytics: OtherAnalytics` on `Mid` a different label to fix.
				\(fixtures["Mid.swift"]):4:5: note: `analytics: OtherAnalytics` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public struct Root: Instantiable {
					    public init(analytics: Analytics, mid: Mid) { self.analytics = analytics; self.mid = mid }
					    @Instantiated let analytics: Analytics
					    @Instantiated let mid: Mid
					}
					""",
					"""
					@Instantiable
					public final class Analytics: Instantiable {
					    public init() {}
					}
					@Instantiable
					public final class OtherAnalytics: Instantiable {
					    public init() {}
					}
					""",
					"""
					@Instantiable
					public struct Mid: Instantiable {
					    public init(analytics: OtherAnalytics, child: Child) { self.analytics = analytics; self.child = child }
					    @Instantiated let analytics: OtherAnalytics
					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					public struct Child: Instantiable {
					    public init(analytics: Analytics?) { self.analytics = analytics }
					    @Received let analytics: Analytics?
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
	mutating func mock_passesNil_whenTypeBetweenHidesOnlyIfAvailableReceivedPropertyNoAncestorProvides() async throws {
		// `Mid` declares `analytics: OtherAnalytics`, which hides any `analytics: Analytics` above it from `Child`. No type
		// requires that one, so an app passes `Child` `nil`, and the mock does too, with no override for it.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true, generateMock: true)
				public struct Root: Instantiable {
				    public init(mid: Mid) { self.mid = mid }
				    @Instantiated let mid: Mid
				}
				""",
				"""
				@Instantiable
				public final class Analytics: Instantiable {
				    public init() {}
				}
				@Instantiable
				public final class OtherAnalytics: Instantiable {
				    public init() {}
				}
				""",
				"""
				@Instantiable
				public struct Mid: Instantiable {
				    public init(analytics: OtherAnalytics, child: Child) { self.analytics = analytics; self.child = child }
				    @Instantiated let analytics: OtherAnalytics
				    @Instantiated let child: Child
				}
				""",
				"""
				@Instantiable
				public struct Child: Instantiable {
				    public init(analytics: Analytics?) { self.analytics = analytics }
				    @Received(onlyIfAvailable: true) let analytics: Analytics?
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
		            mid: Mid.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                mid: mid
		            )
		        }

		        var mid: Mid.SafeDIMockConfiguration { __safeDI_storage.mid }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                mid: Mid.SafeDIMockConfiguration
		            ) {
		                self.mid = mid
		            }

		            let mid: Mid.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_mid(safeDIOverrides: Mid.SafeDIMockConfiguration) -> Mid {
		            let analytics = if let safeDIBuilder = safeDIOverrides.analytics { safeDIBuilder() } else { OtherAnalytics() }
		            let child = if let safeDIBuilder = safeDIOverrides.child { safeDIBuilder(nil) } else { Child(analytics: nil) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(analytics, child) } else { Mid(analytics: analytics, child: child) }
		        }
		        let mid: Mid = __safeDI_mid(safeDIOverrides: safeDIOverrides.mid)
		        return Root(mid: mid)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Root+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_throwsError_whenRequiredReceivedPropertyIsHiddenByForwardedPropertyOfMockedTypeWithSameLabel() async {
		// The mocked type's own tree hides `user: Draft`, as it does under a root. A mock names a required
		// received parameter apart only from what its promotion of received dependencies binds beside it.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Editor.swift"]):4:5: error: @Received property `user: Draft` is hidden in chain: ProfileView -> Editor. `ProfileView` declares `user: User` with the same label, so the types below `ProfileView` receive `user: User` instead. Give `user: User` on `ProfileView` a different label to fix.
				\(fixtures["ProfileView.swift"]):4:5: note: `user: User` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					public final class User {}
					public final class Draft {}
					""",
					"""
					@Instantiable(generateMock: true)
					public final class ProfileView: Instantiable {
					    public init(user: User, editor: Editor) { self.user = user; self.editor = editor }
					    @Forwarded let user: User
					    @Instantiated let editor: Editor
					}
					""",
					"""
					@Instantiable
					public final class Editor: Instantiable {
					    public init(user: Draft) { self.user = user }
					    @Received let user: Draft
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
	mutating func mock_passesNil_whenForwardedPropertyOfMockedTypeHidesOnlyIfAvailableReceivedProperty() async throws {
		// `ProfileView` forwards `user: User`, which hides any `user: Draft` above it from `Editor`. No type requires that one,
		// so an app passes `Editor` `nil`, and the mock does too, with no override for it.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				public final class User {}
				public final class Draft {}
				""",
				"""
				@Instantiable(generateMock: true)
				public final class ProfileView: Instantiable {
				    public init(user: User, editorBuilder: Instantiator<Editor>) { self.user = user; self.editorBuilder = editorBuilder }
				    @Forwarded let user: User
				    @Instantiated let editorBuilder: Instantiator<Editor>
				}
				""",
				"""
				@Instantiable
				public final class Editor: Instantiable {
				    public init(user: Draft?) { self.user = user }
				    @Received(onlyIfAvailable: true) let user: Draft?
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["ProfileView+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension ProfileView {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            editorBuilder: ((Draft?) -> Editor)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                editorBuilder: editorBuilder
		            )
		        }

		        var editorBuilder: ((Draft?) -> Editor)? { __safeDI_storage.editorBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                editorBuilder: ((Draft?) -> Editor)?
		            ) {
		                self.editorBuilder = editorBuilder
		            }

		            let editorBuilder: ((Draft?) -> Editor)?
		        }
		    }

		    static func mock(
		        user: User,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> ProfileView {
		        func __safeDI_editorBuilder(safeDIBuilder: ((Draft?) -> Editor)?) -> Editor {
		            if let safeDIBuilder { safeDIBuilder(nil) } else { Editor(user: nil) }
		        }
		        let editorBuilder = Instantiator<Editor> {
		            __safeDI_editorBuilder(safeDIBuilder: safeDIOverrides.editorBuilder)
		        }
		        return ProfileView(user: user, editorBuilder: editorBuilder)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["ProfileView+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_throwsError_whenLazilyInstantiatedReceivedPropertyIsHiddenByForwardedInstanceOfMockedTypeWithSameLabel() async {
		// `Feed` is built inside `Screen`, beside the forwarded `session: Session`, as in production, which hides
		// `session: LazilyInstantiated<Session>` there. A mock builds another form of a forwarded label only for the
		// dependencies it promotes, which are built beside the mocked type.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Feed.swift"]):4:5: error: @Received property `session: LazilyInstantiated<Session>` is hidden in chain: Screen -> Feed. `Screen` declares `session: Session` with the same label, so the types below `Screen` receive `session: Session` instead. Give `session: Session` on `Screen` a different label to fix.
				\(fixtures["Screen.swift"]):4:5: note: `session: Session` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(session: Session, feed: Feed) { self.session = session; self.feed = feed }
					    @Forwarded let session: Session
					    @Instantiated let feed: Feed
					}
					""",
					"""
					@Instantiable
					public final class Feed: Instantiable {
					    public init(session: LazilyInstantiated<Session>) { self.session = session }
					    @Received let session: LazilyInstantiated<Session>
					}
					""",
					"""
					@Instantiable
					public final class Session: Instantiable {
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
	mutating func mock_throwsError_whenLazilyInstantiatedReceivedPropertyIsHiddenByDependencyOfMockedTypeTheMockCannotBuild() async {
		// `Feed` is built inside `Screen`, beneath the `session: Session` that `Screen` instantiates and the mock takes as
		// a parameter, which hides `session: LazilyInstantiated<Session>` there, as in production.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Feed.swift"]):4:5: error: @Received property `session: LazilyInstantiated<Session>` is hidden in chain: Screen -> Feed. `Screen` declares `session: Session` with the same label, so the types below `Screen` receive `session: Session` instead. Give `session: Session` on `Screen` a different label to fix.
				\(fixtures["Screen.swift"]):6:5: note: `session: Session` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					public final class Session {}

					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(session: Session, feed: Feed) { self.session = session; self.feed = feed }
					    @Instantiated let session: Session
					    @Instantiated let feed: Feed
					}
					""",
					"""
					@Instantiable
					public final class Feed: Instantiable {
					    public init(session: LazilyInstantiated<Session>) { self.session = session }
					    @Received let session: LazilyInstantiated<Session>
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
	mutating func mock_throwsError_whenReceivedPropertyBeneathPromotedDependencyIsHiddenByItsDeclarationOfAnotherType() async {
		// `Car` is built inside the `Garage` that `Dashboard` receives, which the mock builds beside `Dashboard`, beneath the
		// `userService: Profile` that `Garage` instantiates, which hides `userService: UserService` there, as in production
		// wherever `Garage` is built.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Car.swift"]):4:5: error: @Received property `userService: UserService` is hidden in chain: Garage -> Car. `Garage` declares `userService: Profile` with the same label, so the types below `Garage` receive `userService: Profile` instead. Give `userService: Profile` on `Garage` a different label to fix.
				\(fixtures["Garage.swift"]):4:5: note: `userService: Profile` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					public final class UserService {}

					@Instantiable
					public final class Profile: Instantiable {
					    public init() {}
					}

					@Instantiable(generateMock: true)
					public struct Dashboard: Instantiable {
					    public init(userService: UserService, garage: Garage) { self.userService = userService; self.garage = garage }
					    @Instantiated let userService: UserService
					    @Received let garage: Garage
					}
					""",
					"""
					@Instantiable
					public struct Garage: Instantiable {
					    public init(userService: Profile, car: Car) { self.userService = userService; self.car = car }
					    @Instantiated let userService: Profile
					    @Instantiated let car: Car
					}
					""",
					"""
					@Instantiable
					public struct Car: Instantiable {
					    public init(userService: UserService) { self.userService = userService }
					    @Received let userService: UserService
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
	mutating func mock_throwsError_whenLazilyInstantiatedReceivedPropertyBeneathPromotedDependencyIsHiddenByItsDependencyTheMockCannotBuild() async {
		// `Car` is built inside the `Garage` that `Dashboard` receives, which the mock builds beside `Dashboard`, beneath the
		// `userService: UserService` that `Garage` instantiates, which hides `userService: LazilyInstantiated<UserService>`
		// there, as in production wherever `Garage` is built.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Car.swift"]):4:5: error: @Received property `userService: LazilyInstantiated<UserService>` is hidden in chain: Garage -> Car. `Garage` declares `userService: UserService` with the same label, so the types below `Garage` receive `userService: UserService` instead. Give `userService: UserService` on `Garage` a different label to fix.
				\(fixtures["Garage.swift"]):4:5: note: `userService: UserService` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					public final class UserService {}

					@Instantiable(generateMock: true)
					public struct Dashboard: Instantiable {
					    public init(userService: UserService, garage: Garage) { self.userService = userService; self.garage = garage }
					    @Instantiated let userService: UserService
					    @Received let garage: Garage
					}
					""",
					"""
					@Instantiable
					public struct Garage: Instantiable {
					    public init(userService: UserService, car: Car) { self.userService = userService; self.car = car }
					    @Instantiated let userService: UserService
					    @Instantiated let car: Car
					}
					""",
					"""
					@Instantiable
					public struct Car: Instantiable {
					    public init(userService: LazilyInstantiated<UserService>) { self.userService = userService }
					    @Received let userService: LazilyInstantiated<UserService>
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
	mutating func mock_throwsError_whenLazilyInstantiatedReceivedPropertyBeneathPromotedDependencyIsHiddenByItsDeclarationOfAnotherType() async {
		// `Car` is built inside the `Garage` that `Dashboard` receives, which the mock builds beside `Dashboard`, beneath the
		// `userService: Profile` that `Garage` instantiates, which hides `userService: LazilyInstantiated<UserService>` there,
		// as in production wherever `Garage` is built.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Car.swift"]):4:5: error: @Received property `userService: LazilyInstantiated<UserService>` is hidden in chain: Garage -> Car. `Garage` declares `userService: Profile` with the same label, so the types below `Garage` receive `userService: Profile` instead. Give `userService: Profile` on `Garage` a different label to fix.
				\(fixtures["Garage.swift"]):4:5: note: `userService: Profile` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					public final class UserService {}

					@Instantiable
					public final class Profile: Instantiable {
					    public init() {}
					}

					@Instantiable(generateMock: true)
					public struct Dashboard: Instantiable {
					    public init(userService: UserService, garage: Garage) { self.userService = userService; self.garage = garage }
					    @Instantiated let userService: UserService
					    @Received let garage: Garage
					}
					""",
					"""
					@Instantiable
					public struct Garage: Instantiable {
					    public init(userService: Profile, car: Car) { self.userService = userService; self.car = car }
					    @Instantiated let userService: Profile
					    @Instantiated let car: Car
					}
					""",
					"""
					@Instantiable
					public struct Car: Instantiable {
					    public init(userService: LazilyInstantiated<UserService>) { self.userService = userService }
					    @Received let userService: LazilyInstantiated<UserService>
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
	mutating func mock_throwsError_whenSendableLazilyInstantiatedReceivedPropertyBeneathPromotedDependencyIsHiddenByItsLazilyInstantiatedDeclaration() async {
		// `Car` is built inside the `Garage` that `Dashboard` receives, which the mock builds beside `Dashboard`, beneath the
		// `userService: LazilyInstantiated<UserService>` that `Garage` instantiates, which hides
		// `userService: SendableLazilyInstantiated<UserService>` there, as in production wherever `Garage` is built.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Car.swift"]):4:5: error: @Received property `userService: SendableLazilyInstantiated<UserService>` is hidden in chain: Garage -> Car. `Garage` declares `userService: LazilyInstantiated<UserService>` with the same label, so the types below `Garage` receive `userService: LazilyInstantiated<UserService>` instead. Give `userService: LazilyInstantiated<UserService>` on `Garage` a different label to fix.
				\(fixtures["Garage.swift"]):4:5: note: `userService: LazilyInstantiated<UserService>` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					public final class UserService: Sendable {}

					@Instantiable(generateMock: true)
					public struct Dashboard: Instantiable {
					    public init(userService: UserService, garage: Garage) { self.userService = userService; self.garage = garage }
					    @Instantiated let userService: UserService
					    @Received let garage: Garage
					}
					""",
					"""
					@Instantiable
					public struct Garage: Instantiable {
					    public init(userService: LazilyInstantiated<UserService>, car: Car) { self.userService = userService; self.car = car }
					    @Instantiated let userService: LazilyInstantiated<UserService>
					    @Instantiated let car: Car
					}
					""",
					"""
					@Instantiable
					public struct Car: Instantiable {
					    public init(userService: SendableLazilyInstantiated<UserService>) { self.userService = userService }
					    @Received let userService: SendableLazilyInstantiated<UserService>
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
	mutating func mock_throwsError_whenTypeBuiltInsidePromotedDependencyReceivesForwardedPropertyThatInstantiatorOfItsLabelHides() async {
		// The mock passes `Feed` the `Instantiator<Session>` it builds under the label `session`, inside the function that
		// also builds `Row`, where the label then names the `Instantiator` rather than the forwarded `session`. Production
		// rejects the pair under any root.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Row.swift"]):4:5: error: @Received property `session: Session` is hidden in chain: Feed -> Row. In the mock of `Screen`, `Feed` stands for a dependency built above `Screen`, and `Feed` receives `session: Instantiator<Session>` with the same label, so the types below `Feed` receive `session: Instantiator<Session>` instead, as they do wherever `Feed` is built. Receive `session: Session` and `session: Instantiator<Session>` under different labels to fix.
				\(fixtures["Feed.swift"]):4:5: note: `session: Instantiator<Session>` is received here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(session: Session, feed: Feed) { self.session = session; self.feed = feed }
					    @Forwarded let session: Session
					    @Received let feed: Feed
					}
					""",
					"""
					@Instantiable
					public final class Feed: Instantiable {
					    public init(session: Instantiator<Session>, row: Row) { self.session = session; self.row = row }
					    @Received let session: Instantiator<Session>
					    @Instantiated let row: Row
					}
					""",
					"""
					@Instantiable
					public final class Row: Instantiable {
					    public init(session: Session) { self.session = session }
					    @Received let session: Session
					}
					""",
					"""
					@Instantiable
					public final class Session: Instantiable {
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
	mutating func mock_passesTypeBuiltInsidePromotedDependencyInstanceOfItsLazyValue_whenMockedTypeForwardsPropertyOfItsLabel() async throws {
		// An app builds `Feed` above `Screen`, out of sight of the `session` that `Screen` forwards. The one declaration of `session`
		// there is the `LazilyInstantiated<Session>` that `Feed` requires, whose instance `Row` receives.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(session: Session, feed: Feed) { self.session = session; self.feed = feed }
				    @Forwarded let session: Session
				    @Received let feed: Feed
				}
				""",
				"""
				@Instantiable
				public final class Feed: Instantiable {
				    public init(session: LazilyInstantiated<Session>, row: Row) { self.session = session; self.row = row }
				    @Received let session: LazilyInstantiated<Session>
				    @Instantiated let row: Row
				}
				""",
				"""
				@Instantiable
				public final class Row: Instantiable {
				    public init(session: Session) { self.session = session }
				    @Received let session: Session
				}
				""",
				"""
				@Instantiable
				public final class Session: Instantiable {
				    public init() {}
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            session_LazilyInstantiated__Session: (() -> Session)? = nil,
		            feed: Feed.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                session_LazilyInstantiated__Session: session_LazilyInstantiated__Session,
		                feed: feed
		            )
		        }

		        var session_LazilyInstantiated__Session: (() -> Session)? { __safeDI_storage.session_LazilyInstantiated__Session }
		        var feed: Feed.SafeDIMockConfiguration { __safeDI_storage.feed }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                session_LazilyInstantiated__Session: (() -> Session)?,
		                feed: Feed.SafeDIMockConfiguration
		            ) {
		                self.session_LazilyInstantiated__Session = session_LazilyInstantiated__Session
		                self.feed = feed
		            }

		            let session_LazilyInstantiated__Session: (() -> Session)?
		            let feed: Feed.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        session: Session,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        func __safeDI_session(safeDIBuilder: (() -> Session)?) -> Session {
		            if let safeDIBuilder { safeDIBuilder() } else { Session() }
		        }
		        let session_LazilyInstantiated__Session = LazilyInstantiated<Session> {
		            __safeDI_session(safeDIBuilder: safeDIOverrides.session_LazilyInstantiated__Session)
		        }
		        func __safeDI_feed(safeDIOverrides: Feed.SafeDIMockConfiguration) -> Feed {
		            let row = if let safeDIBuilder = safeDIOverrides.row { safeDIBuilder(session_LazilyInstantiated__Session.instance) } else { Row(session: session_LazilyInstantiated__Session.instance) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(session_LazilyInstantiated__Session, row) } else { Feed(session: session_LazilyInstantiated__Session, row: row) }
		        }
		        let feed: Feed = __safeDI_feed(safeDIOverrides: safeDIOverrides.feed)
		        return Screen(session: session, feed: feed)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_throwsError_whenTypeBuiltInsidePromotedDependencyReceivesForwardedPropertyThatParameterOfItsLabelHides() async {
		// No `@Instantiable` declaration fulfills `Draft`, so `mock()` takes `user_Draft`, which it passes to `Editor` under
		// the label `user`, hiding the forwarded `user` from `Row`.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Row.swift"]):4:5: error: @Received property `user: User` is hidden in chain: Editor -> Row. In the mock of `Screen`, `Editor` stands for a dependency built above `Screen`, and `Editor` receives `user: Draft` with the same label, so the types below `Editor` receive `user: Draft` instead, as they do wherever `Editor` is built. Receive `user: User` and `user: Draft` under different labels to fix.
				\(fixtures["Editor.swift"]):4:5: note: `user: Draft` is received here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					public final class User {}
					public final class Draft {}
					""",
					"""
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(user: User, editor: Editor) { self.user = user; self.editor = editor }
					    @Forwarded let user: User
					    @Received let editor: Editor
					}
					""",
					"""
					@Instantiable
					public final class Editor: Instantiable {
					    public init(user: Draft, row: Row) { self.user = user; self.row = row }
					    @Received let user: Draft
					    @Instantiated let row: Row
					}
					""",
					"""
					@Instantiable
					public final class Row: Instantiable {
					    public init(user: User) { self.user = user }
					    @Received let user: User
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
	mutating func mock_throwsError_whenTypeBuiltInsidePromotedDependencyAliasesForwardedPropertyThatInstantiatorOfItsLabelHides() async {
		// `Row` renames the forwarded `session`, which its alias reads by the label that `Feed`'s `Instantiator<Session>`
		// takes inside the function that builds `Row`.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Row.swift"]):4:5: error: @Received property `session: Session` is hidden in chain: Feed -> Row. In the mock of `Screen`, `Feed` stands for a dependency built above `Screen`, and `Feed` receives `session: Instantiator<Session>` with the same label, so the types below `Feed` receive `session: Instantiator<Session>` instead, as they do wherever `Feed` is built. Receive `session: Session` and `session: Instantiator<Session>` under different labels to fix.
				\(fixtures["Feed.swift"]):4:5: note: `session: Instantiator<Session>` is received here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(session: Session, feed: Feed) { self.session = session; self.feed = feed }
					    @Forwarded let session: Session
					    @Received let feed: Feed
					}
					""",
					"""
					@Instantiable
					public final class Feed: Instantiable {
					    public init(session: Instantiator<Session>, row: Row) { self.session = session; self.row = row }
					    @Received let session: Instantiator<Session>
					    @Instantiated let row: Row
					}
					""",
					"""
					@Instantiable
					public final class Row: Instantiable {
					    public init(current: Session) { self.current = current }
					    @Received(fulfilledByDependencyNamed: "session", ofType: Session.self) let current: Session
					}
					""",
					"""
					@Instantiable
					public final class Session: Instantiable {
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
	mutating func mock_throwsError_whenPromotedDependenciesReceiveEachOther() async {
		// Child.mock() promotes `c` (Child receives it) and `b` (C receives it).
		// Worker, built inside `b`, requires `c`, so each promoted dependency must be
		// built before the other. Production rejects the same graph when one root
		// instantiates both `b` and `c`.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["C.swift"]):4:5: error: Dependency cycle: `B` -> `Worker` -> `C` -> `B`. `C` receives `b: B`, which is still being built when `C` is built. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
				\(fixtures["B.swift"]):1:1: note: `B` is part of the cycle
				\(fixtures["Worker.swift"]):1:1: note: `Worker` is part of the cycle
				\(fixtures["C.swift"]):1:1: note: `C` is part of the cycle
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable
					public final class B: Instantiable {
					    public init(worker: Worker) { self.worker = worker }
					    @Instantiated let worker: Worker
					}
					""",
					"""
					@Instantiable
					public final class Worker: Instantiable {
					    public init(c: C) { self.c = c }
					    @Received let c: C
					}
					""",
					"""
					@Instantiable
					public final class C: Instantiable {
					    public init(b: B) { self.b = b }
					    @Received let b: B
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public final class Child: Instantiable {
					    public init(c: C) { self.c = c }
					    @Received let c: C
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
	mutating func mock_throwsError_whenReceiverRequiresOnlyIfAvailableAliasOfOptionalFormOfSiblingThatReceivesTheReceiversAncestor() async {
		// Parent.mock() builds `b` and `x`. D requires C's `onlyIfAvailable` alias `y` of `x: X?`, which no sibling
		// declares exactly, so `x` must be built before `b`, but X requires `b`. Parent is not a root, so only the
		// mock tree is validated.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["X.swift"]):4:5: error: Dependency cycle: @Instantiated `b: B` -> @Received `x: X?` -> @Received `b: B`. `b: B` is received while it is still being instantiated. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public final class Parent: Instantiable {
					    public init(b: B, x: X) { self.b = b; self.x = x }
					    @Instantiated let b: B
					    @Instantiated let x: X
					}
					""",
					"""
					@Instantiable
					public final class X: Instantiable {
					    public init(b: B) { self.b = b }
					    @Received let b: B
					}
					""",
					"""
					@Instantiable
					public final class B: Instantiable {
					    public init(c: C) { self.c = c }
					    @Instantiated let c: C
					}
					""",
					"""
					@Instantiable
					public final class C: Instantiable {
					    public init(y: X?, d: D) { self.y = y; self.d = d }
					    @Received(fulfilledByDependencyNamed: "x", ofType: X?.self, onlyIfAvailable: true) let y: X?
					    @Instantiated let d: D
					}
					""",
					"""
					@Instantiable
					public final class D: Instantiable {
					    public init(y: X?) { self.y = y }
					    @Received let y: X?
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
	mutating func mock_throwsError_whenReceiverRequiresOnlyIfAvailableAliasOfOnlyIfAvailableAliasOfOptionalFormOfSiblingThatReceivesTheReceiversAncestor() async {
		// Parent.mock() builds `b` and `x`. D requires E's `onlyIfAvailable` alias `z` of C's `onlyIfAvailable` alias `y`
		// of `x: X?`, so `x` must be built before `b`, but X requires `b`. Parent is not a root, so only the mock tree is
		// validated.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["X.swift"]):4:5: error: Dependency cycle: @Instantiated `b: B` -> @Received `x: X?` -> @Received `b: B`. `b: B` is received while it is still being instantiated. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public final class Parent: Instantiable {
					    public init(b: B, x: X) { self.b = b; self.x = x }
					    @Instantiated let b: B
					    @Instantiated let x: X
					}
					""",
					"""
					@Instantiable
					public final class X: Instantiable {
					    public init(b: B) { self.b = b }
					    @Received let b: B
					}
					""",
					"""
					@Instantiable
					public final class B: Instantiable {
					    public init(c: C) { self.c = c }
					    @Instantiated let c: C
					}
					""",
					"""
					@Instantiable
					public final class C: Instantiable {
					    public init(y: X?, e: E) { self.y = y; self.e = e }
					    @Received(fulfilledByDependencyNamed: "x", ofType: X?.self, onlyIfAvailable: true) let y: X?
					    @Instantiated let e: E
					}
					""",
					"""
					@Instantiable
					public final class E: Instantiable {
					    public init(z: X?, d: D) { self.z = z; self.d = d }
					    @Received(fulfilledByDependencyNamed: "y", ofType: X?.self, onlyIfAvailable: true) let z: X?
					    @Instantiated let d: D
					}
					""",
					"""
					@Instantiable
					public final class D: Instantiable {
					    public init(z: X?) { self.z = z }
					    @Received let z: X?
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
	mutating func mock_throwsError_whenPromotedDependencyFulfillsOnlyIfAvailableAliasRequiredByReceiverAndReceivesTheReceiversAncestor() async {
		// Parent.mock() promotes `x` (Other receives it). Grand requires Child's
		// `onlyIfAvailable` alias of `x`, so `x` must be built before `child`, but X requires `child`.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Grand.swift"]):4:5: error: Dependency cycle: @Instantiated `x: X` -> @Received `child: Child` -> @Received `x: X`. `x: X` is received while it is still being instantiated. `maybe: Greeter?` renames `x: X` only if available, so a type that receives `maybe` without `onlyIfAvailable` must be built after `x: X`. Receive `maybe` with `@Received(onlyIfAvailable: true)` to be passed `nil` where `x: X` cannot be built first.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public final class Parent: Instantiable {
					    public init(child: Child, other: Other) { self.child = child; self.other = other }
					    @Instantiated let child: Child
					    @Instantiated let other: Other
					}
					""",
					"""
					@Instantiable
					public final class Other: Instantiable {
					    public init(x: X) { self.x = x }
					    @Received let x: X
					}
					""",
					"""
					public protocol Greeter {}

					@Instantiable
					public final class X: Instantiable, Greeter {
					    public init(child: Child) { self.child = child }
					    @Received let child: Child
					}
					""",
					"""
					@Instantiable
					public final class Child: Instantiable {
					    public init(maybe: Greeter?, grand: Grand) { self.maybe = maybe; self.grand = grand }
					    @Received(fulfilledByDependencyNamed: "x", ofType: X.self, onlyIfAvailable: true) let maybe: Greeter?
					    @Instantiated let grand: Grand
					}
					""",
					"""
					@Instantiable
					public final class Grand: Instantiable {
					    public init(maybe: Greeter?) { self.maybe = maybe }
					    @Received let maybe: Greeter?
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
	mutating func mock_throwsError_whenTreeBuildsPropertyMockRootForwardsAndAliasItsTypeReceivesIsRequiredFirst() async {
		// Parent forwards `session`, but Holder builds the `session` that Source receives, so validation follows Session's
		// receives: SecondReceiver requires Child's `onlyIfAvailable` alias `second` of `source`, so `source`, and so
		// `session`, must be built before `child`, but Session requires `x`, which requires `child`.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["X.swift"]):4:5: error: Dependency cycle: @Instantiated `child: Child` -> @Received `second: SecondGreeter?` -> @Received `source: Source` -> @Received `session: Session` -> @Received `x: X` -> @Received `child: Child`. `child: Child` is received while it is still being instantiated. `second: SecondGreeter?` renames `source: Source` only if available, so a type that receives `second` without `onlyIfAvailable` must be built after `source: Source`. Receive `second` with `@Received(onlyIfAvailable: true)` to be passed `nil` where `source: Source` cannot be built first.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public final class Parent: Instantiable {
					    public init(session: Session, holder: Holder) { self.session = session; self.holder = holder }
					    @Forwarded let session: Session
					    @Instantiated let holder: Holder
					}
					""",
					"""
					@Instantiable
					public final class Holder: Instantiable {
					    public init(session: Session, x: X, child: Child, source: Source) { self.session = session; self.x = x; self.child = child; self.source = source }
					    @Instantiated let session: Session
					    @Instantiated let x: X
					    @Instantiated let child: Child
					    @Instantiated let source: Source
					}
					""",
					"""
					public protocol FirstGreeter: AnyObject {}
					public protocol SecondGreeter: AnyObject {}

					@Instantiable
					public final class Source: Instantiable, FirstGreeter, SecondGreeter {
					    public init(session: Session) { self.session = session }
					    @Received let session: Session
					}
					""",
					"""
					@Instantiable
					public final class Session: Instantiable {
					    public init(first: FirstGreeter?, x: X) { self.first = first; self.x = x }
					    @Received let first: FirstGreeter?
					    @Received let x: X
					}
					""",
					"""
					@Instantiable
					public final class X: Instantiable {
					    public init(child: Child) { self.child = child }
					    @Received let child: Child
					}
					""",
					"""
					@Instantiable
					public final class Child: Instantiable {
					    public init(first: FirstGreeter?, second: SecondGreeter?, firstReceiver: FirstReceiver, secondReceiver: SecondReceiver) { self.first = first; self.second = second; self.firstReceiver = firstReceiver; self.secondReceiver = secondReceiver }
					    @Received(fulfilledByDependencyNamed: "source", ofType: Source.self, onlyIfAvailable: true) let first: FirstGreeter?
					    @Received(fulfilledByDependencyNamed: "source", ofType: Source.self, onlyIfAvailable: true) let second: SecondGreeter?
					    @Instantiated let firstReceiver: FirstReceiver
					    @Instantiated let secondReceiver: SecondReceiver
					}
					""",
					"""
					@Instantiable
					public final class FirstReceiver: Instantiable {
					    public init(first: FirstGreeter?) { self.first = first }
					    @Received let first: FirstGreeter?
					}
					""",
					"""
					@Instantiable
					public final class SecondReceiver: Instantiable {
					    public init(second: SecondGreeter?) { self.second = second }
					    @Received let second: SecondGreeter?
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
	mutating func mock_throwsError_whenTreeBuildsPropertyMockRootForwardsAndAliasItsTypeReceivesIsRequiredLast() async {
		// As above, with SecondReceiver declared before FirstReceiver.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["X.swift"]):4:5: error: Dependency cycle: @Instantiated `child: Child` -> @Received `second: SecondGreeter?` -> @Received `source: Source` -> @Received `session: Session` -> @Received `x: X` -> @Received `child: Child`. `child: Child` is received while it is still being instantiated. `second: SecondGreeter?` renames `source: Source` only if available, so a type that receives `second` without `onlyIfAvailable` must be built after `source: Source`. Receive `second` with `@Received(onlyIfAvailable: true)` to be passed `nil` where `source: Source` cannot be built first.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public final class Parent: Instantiable {
					    public init(session: Session, holder: Holder) { self.session = session; self.holder = holder }
					    @Forwarded let session: Session
					    @Instantiated let holder: Holder
					}
					""",
					"""
					@Instantiable
					public final class Holder: Instantiable {
					    public init(session: Session, x: X, child: Child, source: Source) { self.session = session; self.x = x; self.child = child; self.source = source }
					    @Instantiated let session: Session
					    @Instantiated let x: X
					    @Instantiated let child: Child
					    @Instantiated let source: Source
					}
					""",
					"""
					public protocol FirstGreeter: AnyObject {}
					public protocol SecondGreeter: AnyObject {}

					@Instantiable
					public final class Source: Instantiable, FirstGreeter, SecondGreeter {
					    public init(session: Session) { self.session = session }
					    @Received let session: Session
					}
					""",
					"""
					@Instantiable
					public final class Session: Instantiable {
					    public init(first: FirstGreeter?, x: X) { self.first = first; self.x = x }
					    @Received let first: FirstGreeter?
					    @Received let x: X
					}
					""",
					"""
					@Instantiable
					public final class X: Instantiable {
					    public init(child: Child) { self.child = child }
					    @Received let child: Child
					}
					""",
					"""
					@Instantiable
					public final class Child: Instantiable {
					    public init(first: FirstGreeter?, second: SecondGreeter?, secondReceiver: SecondReceiver, firstReceiver: FirstReceiver) { self.first = first; self.second = second; self.secondReceiver = secondReceiver; self.firstReceiver = firstReceiver }
					    @Received(fulfilledByDependencyNamed: "source", ofType: Source.self, onlyIfAvailable: true) let first: FirstGreeter?
					    @Received(fulfilledByDependencyNamed: "source", ofType: Source.self, onlyIfAvailable: true) let second: SecondGreeter?
					    @Instantiated let secondReceiver: SecondReceiver
					    @Instantiated let firstReceiver: FirstReceiver
					}
					""",
					"""
					@Instantiable
					public final class FirstReceiver: Instantiable {
					    public init(first: FirstGreeter?) { self.first = first }
					    @Received let first: FirstGreeter?
					}
					""",
					"""
					@Instantiable
					public final class SecondReceiver: Instantiable {
					    public init(second: SecondGreeter?) { self.second = second }
					    @Received let second: SecondGreeter?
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
	mutating func mock_throwsError_whenPromotedDependencyFulfillsOnlyIfAvailableAliasRequiredByItsOwnTree() async {
		// Mocked.mock() promotes `t`. T requires Mocked's `onlyIfAvailable` alias of `t`, so `t`
		// must be built before T is.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["T.swift"]):4:5: error: Dependency cycle: @Instantiated `t: T` -> @Received `tProtocol: TProtocol?` -> @Received `t: T`. `t: T` is received while it is still being instantiated. `tProtocol: TProtocol?` renames `t: T` only if available, so a type that receives `tProtocol` without `onlyIfAvailable` must be built after `t: T`. Receive `tProtocol` with `@Received(onlyIfAvailable: true)` to be passed `nil` where `t: T` cannot be built first.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					public protocol TProtocol: AnyObject {}

					@Instantiable(generateMock: true)
					public final class Mocked: Instantiable {
					    public init(tProtocol: TProtocol?, t: T) { self.tProtocol = tProtocol; self.t = t }
					    @Received(fulfilledByDependencyNamed: "t", ofType: T.self, onlyIfAvailable: true) let tProtocol: TProtocol?
					    @Received let t: T
					}
					""",
					"""
					@Instantiable
					public final class T: Instantiable, TProtocol {
					    public init(tProtocol: TProtocol?) { self.tProtocol = tProtocol }
					    @Received let tProtocol: TProtocol?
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
	mutating func mock_throwsError_whenInstantiatedDependencyFulfillsOnlyIfAvailableAliasRequiredByItsOwnTree() async {
		// T requires Mocked's `onlyIfAvailable` alias of `t`, so `t` must be built before T is.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["T.swift"]):4:5: error: Dependency cycle: @Instantiated `t: T` -> @Received `tProtocol: TProtocol?` -> @Received `t: T`. `t: T` is received while it is still being instantiated. `tProtocol: TProtocol?` renames `t: T` only if available, so a type that receives `tProtocol` without `onlyIfAvailable` must be built after `t: T`. Receive `tProtocol` with `@Received(onlyIfAvailable: true)` to be passed `nil` where `t: T` cannot be built first.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					public protocol TProtocol: AnyObject {}

					@Instantiable(generateMock: true)
					public final class Mocked: Instantiable {
					    public init(tProtocol: TProtocol?, t: T) { self.tProtocol = tProtocol; self.t = t }
					    @Received(fulfilledByDependencyNamed: "t", ofType: T.self, onlyIfAvailable: true) let tProtocol: TProtocol?
					    @Instantiated let t: T
					}
					""",
					"""
					@Instantiable
					public final class T: Instantiable, TProtocol {
					    public init(tProtocol: TProtocol?) { self.tProtocol = tProtocol }
					    @Received let tProtocol: TProtocol?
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
	mutating func mock_throwsError_whenRootGeneratingMockInstantiatesDependencyFulfillingOnlyIfAvailableAliasRequiredByItsOwnTree() async {
		// T requires Root's `onlyIfAvailable` alias of `t`, so `t` must be built before T is,
		// in Root's dependency tree and in its mock alike.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["T.swift"]):4:5: error: Dependency cycle: @Instantiated `t: T` -> @Received `tProtocol: TProtocol?` -> @Received `t: T`. `t: T` is received while it is still being instantiated. `tProtocol: TProtocol?` renames `t: T` only if available, so a type that receives `tProtocol` without `onlyIfAvailable` must be built after `t: T`. Receive `tProtocol` with `@Received(onlyIfAvailable: true)` to be passed `nil` where `t: T` cannot be built first.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					public protocol TProtocol: AnyObject {}

					@Instantiable(isRoot: true, generateMock: true)
					public final class Root: Instantiable {
					    public init(tProtocol: TProtocol?, t: T) { self.tProtocol = tProtocol; self.t = t }
					    @Received(fulfilledByDependencyNamed: "t", ofType: T.self, onlyIfAvailable: true) let tProtocol: TProtocol?
					    @Instantiated let t: T
					}
					""",
					"""
					@Instantiable
					public final class T: Instantiable, TProtocol {
					    public init(tProtocol: TProtocol?) { self.tProtocol = tProtocol }
					    @Received let tProtocol: TProtocol?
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
	mutating func mock_passesNil_whenReceiverRequiresOnlyIfAvailableAliasOfEnclosingTypesOnlyIfAvailableAliasInsideItsFulfillingProperty() async throws {
		// D requires C's `z`, bound from B's `y`, which B declares as `nil` since `x`, the X it renames, is still being
		// built, so `z` is `nil` too. Parent is no root, so only its mock builds the tree.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Parent: Instantiable {
				    public init(x: X) { self.x = x }
				    @Instantiated let x: X
				}
				""",
				"""
				@Instantiable
				public final class X: Instantiable {
				    public init(b: B) { self.b = b }
				    @Instantiated let b: B
				}
				""",
				"""
				@Instantiable
				public final class B: Instantiable {
				    public init(y: X?, c: C) { self.y = y; self.c = c }
				    @Received(fulfilledByDependencyNamed: "x", ofType: X.self, onlyIfAvailable: true) let y: X?
				    @Instantiated let c: C
				}
				""",
				"""
				@Instantiable
				public final class C: Instantiable {
				    public init(z: X?, d: D) { self.z = z; self.d = d }
				    @Received(fulfilledByDependencyNamed: "y", ofType: X?.self, onlyIfAvailable: true) let z: X?
				    @Instantiated let d: D
				}
				""",
				"""
				@Instantiable
				public final class D: Instantiable {
				    public init(z: X?) { self.z = z }
				    @Received let z: X?
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"Parent+SafeDIMock.swift": """
			// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
			// Any modifications made to this file will be overwritten on subsequent builds.
			// Please refrain from editing this file directly.

			#if DEBUG
			extension Parent {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            x: X.SafeDIMockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                x: x
			            )
			        }

			        var x: X.SafeDIMockConfiguration { __safeDI_storage.x }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                x: X.SafeDIMockConfiguration
			            ) {
			                self.x = x
			            }

			            let x: X.SafeDIMockConfiguration
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Parent {
			        func __safeDI_b(safeDIOverrides: B.SafeDIMockConfiguration) -> B {
			            let y: X? = nil // Declared as B.y
			            let c: C = __safeDI_c(y: y, safeDIOverrides: safeDIOverrides.c)
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(y, c) } else { B(y: y, c: c) }
			        }
			        func __safeDI_c(y: X?, safeDIOverrides: C.SafeDIMockConfiguration) -> C {
			            let z: X? = y // Declared as C.z
			            let d = if let safeDIBuilder = safeDIOverrides.d { safeDIBuilder(z) } else { D(z: z) }
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(z, d) } else { C(z: z, d: d) }
			        }
			        func __safeDI_x(safeDIOverrides: X.SafeDIMockConfiguration) -> X {
			            let b: B = __safeDI_b(safeDIOverrides: safeDIOverrides.b)
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(b) } else { X(b: b) }
			        }
			        let x: X = __safeDI_x(safeDIOverrides: safeDIOverrides.x)
			        return Parent(x: x)
			    }
			}
			#endif
			""",
			"SafeDIMockConfiguration.swift": """
			// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
			// Any modifications made to this file will be overwritten on subsequent builds.
			// Please refrain from editing this file directly.

			#if DEBUG
			extension C {
			    /// Configuration for how this type is constructed within a mock tree.
			    struct SafeDIMockConfiguration {
			        init(
			            d: ((X?) -> D)? = nil,
			            _ safeDIBuilder: ((X?, D) -> C)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                d: d,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var d: ((X?) -> D)? { __safeDI_storage.d }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: ((X?, D) -> C)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                d: ((X?) -> D)?,
			                safeDIBuilder: ((X?, D) -> C)?
			            ) {
			                self.d = d
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let d: ((X?) -> D)?
			            let safeDIBuilder: ((X?, D) -> C)?
			        }
			    }
			}

			extension B {
			    /// Configuration for how this type is constructed within a mock tree.
			    struct SafeDIMockConfiguration {
			        init(
			            c: C.SafeDIMockConfiguration = .init(),
			            _ safeDIBuilder: ((X?, C) -> B)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                c: c,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var c: C.SafeDIMockConfiguration { __safeDI_storage.c }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: ((X?, C) -> B)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                c: C.SafeDIMockConfiguration,
			                safeDIBuilder: ((X?, C) -> B)?
			            ) {
			                self.c = c
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let c: C.SafeDIMockConfiguration
			            let safeDIBuilder: ((X?, C) -> B)?
			        }
			    }
			}

			extension X {
			    /// Configuration for how this type is constructed within a mock tree.
			    struct SafeDIMockConfiguration {
			        init(
			            b: B.SafeDIMockConfiguration = .init(),
			            _ safeDIBuilder: ((B) -> X)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                b: b,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var b: B.SafeDIMockConfiguration { __safeDI_storage.b }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: ((B) -> X)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                b: B.SafeDIMockConfiguration,
			                safeDIBuilder: ((B) -> X)?
			            ) {
			                self.b = b
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let b: B.SafeDIMockConfiguration
			            let safeDIBuilder: ((B) -> X)?
			        }
			    }
			}
			#endif

			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesNil_whenReceiverRequiresOnlyIfAvailableAliasOfEnclosingTypesOnlyIfAvailableAliasOfOptionalFormInsideItsFulfillingProperty() async throws {
		// As above, with B's alias renaming `x: X?`, which the X being built would fulfill.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Parent: Instantiable {
				    public init(x: X) { self.x = x }
				    @Instantiated let x: X
				}
				""",
				"""
				@Instantiable
				public final class X: Instantiable {
				    public init(b: B) { self.b = b }
				    @Instantiated let b: B
				}
				""",
				"""
				@Instantiable
				public final class B: Instantiable {
				    public init(y: X?, c: C) { self.y = y; self.c = c }
				    @Received(fulfilledByDependencyNamed: "x", ofType: X?.self, onlyIfAvailable: true) let y: X?
				    @Instantiated let c: C
				}
				""",
				"""
				@Instantiable
				public final class C: Instantiable {
				    public init(z: X?, d: D) { self.z = z; self.d = d }
				    @Received(fulfilledByDependencyNamed: "y", ofType: X?.self, onlyIfAvailable: true) let z: X?
				    @Instantiated let d: D
				}
				""",
				"""
				@Instantiable
				public final class D: Instantiable {
				    public init(z: X?) { self.z = z }
				    @Received let z: X?
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"Parent+SafeDIMock.swift": """
			// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
			// Any modifications made to this file will be overwritten on subsequent builds.
			// Please refrain from editing this file directly.

			#if DEBUG
			extension Parent {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            x: X.SafeDIMockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                x: x
			            )
			        }

			        var x: X.SafeDIMockConfiguration { __safeDI_storage.x }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                x: X.SafeDIMockConfiguration
			            ) {
			                self.x = x
			            }

			            let x: X.SafeDIMockConfiguration
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Parent {
			        func __safeDI_b(safeDIOverrides: B.SafeDIMockConfiguration) -> B {
			            let y: X? = nil // Declared as B.y
			            let c: C = __safeDI_c(y: y, safeDIOverrides: safeDIOverrides.c)
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(y, c) } else { B(y: y, c: c) }
			        }
			        func __safeDI_c(y: X?, safeDIOverrides: C.SafeDIMockConfiguration) -> C {
			            let z: X? = y // Declared as C.z
			            let d = if let safeDIBuilder = safeDIOverrides.d { safeDIBuilder(z) } else { D(z: z) }
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(z, d) } else { C(z: z, d: d) }
			        }
			        func __safeDI_x(safeDIOverrides: X.SafeDIMockConfiguration) -> X {
			            let b: B = __safeDI_b(safeDIOverrides: safeDIOverrides.b)
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(b) } else { X(b: b) }
			        }
			        let x: X = __safeDI_x(safeDIOverrides: safeDIOverrides.x)
			        return Parent(x: x)
			    }
			}
			#endif
			""",
			"SafeDIMockConfiguration.swift": """
			// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
			// Any modifications made to this file will be overwritten on subsequent builds.
			// Please refrain from editing this file directly.

			#if DEBUG
			extension C {
			    /// Configuration for how this type is constructed within a mock tree.
			    struct SafeDIMockConfiguration {
			        init(
			            d: ((X?) -> D)? = nil,
			            _ safeDIBuilder: ((X?, D) -> C)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                d: d,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var d: ((X?) -> D)? { __safeDI_storage.d }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: ((X?, D) -> C)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                d: ((X?) -> D)?,
			                safeDIBuilder: ((X?, D) -> C)?
			            ) {
			                self.d = d
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let d: ((X?) -> D)?
			            let safeDIBuilder: ((X?, D) -> C)?
			        }
			    }
			}

			extension B {
			    /// Configuration for how this type is constructed within a mock tree.
			    struct SafeDIMockConfiguration {
			        init(
			            c: C.SafeDIMockConfiguration = .init(),
			            _ safeDIBuilder: ((X?, C) -> B)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                c: c,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var c: C.SafeDIMockConfiguration { __safeDI_storage.c }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: ((X?, C) -> B)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                c: C.SafeDIMockConfiguration,
			                safeDIBuilder: ((X?, C) -> B)?
			            ) {
			                self.c = c
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let c: C.SafeDIMockConfiguration
			            let safeDIBuilder: ((X?, C) -> B)?
			        }
			    }
			}

			extension X {
			    /// Configuration for how this type is constructed within a mock tree.
			    struct SafeDIMockConfiguration {
			        init(
			            b: B.SafeDIMockConfiguration = .init(),
			            _ safeDIBuilder: ((B) -> X)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                b: b,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var b: B.SafeDIMockConfiguration { __safeDI_storage.b }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: ((B) -> X)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                b: B.SafeDIMockConfiguration,
			                safeDIBuilder: ((B) -> X)?
			            ) {
			                self.b = b
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let b: B.SafeDIMockConfiguration
			            let safeDIBuilder: ((B) -> X)?
			        }
			    }
			}
			#endif

			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_throwsError_whenPromotedDependencyFulfillsAliasRequiredByItsOwnTree() async {
		// Mocked.mock() promotes `t`. T requires Mocked's alias of `t`, which is built from the T being built.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["T.swift"]):4:5: error: Dependency cycle: @Instantiated `t: T` -> @Received `tProtocol: TProtocol?` -> @Received `t: T`. `t: T` is received while it is still being instantiated. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					public protocol TProtocol: AnyObject {}

					@Instantiable(generateMock: true)
					public final class Mocked: Instantiable {
					    public init(tProtocol: TProtocol?, t: T) { self.tProtocol = tProtocol; self.t = t }
					    @Received(fulfilledByDependencyNamed: "t", ofType: T.self) let tProtocol: TProtocol?
					    @Received let t: T
					}
					""",
					"""
					@Instantiable
					public final class T: Instantiable, TProtocol {
					    public init(tProtocol: TProtocol?) { self.tProtocol = tProtocol }
					    @Received let tProtocol: TProtocol?
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	// No time limit; see `mock_generatesWithinTimeLimit_whenReceivedDependenciesFormDeepChainOfDiamonds`.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_throwsErrorWithinTimeLimit_whenPromotedDependenciesReceiveEachOtherAfterDeepChainOfDiamonds() async {
		// Feature's promoted children require one another (Zeta -> ZetaWorker -> ZetaPeer
		// -> Zeta), so the mock root is walked like a production root. Its other promoted
		// children, which sort first, form a deep chain of diamonds whose received-dependency
		// paths grow exponentially: the walk must stay memoized to reach the cycle.
		let serviceCount = 80
		let serviceFiles = (0..<serviceCount).map { index in
			let receivedIndices = Set([index - 1, index - 2, index / 2])
				.filter { $0 >= 0 && $0 < index }
				.sorted()
			let initializerParameters = receivedIndices.map { "service\($0): Service\($0)" }.joined(separator: ", ")
			let receivedProperties = receivedIndices.map { "    @Received let service\($0): Service\($0)" }.joined(separator: "\n")
			return """
			@Instantiable
			public struct Service\(index): Instantiable {
			    public init(\(initializerParameters)) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			\(receivedProperties)
			}
			"""
		}
		let lastService = serviceCount - 1
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["ZetaPeer.swift"]):4:5: error: Dependency cycle: `Zeta` -> `ZetaWorker` -> `ZetaPeer` -> `Zeta`. `ZetaPeer` receives `zeta: Zeta`, which is still being built when `ZetaPeer` is built. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
				\(fixtures["Zeta.swift"]):1:1: note: `Zeta` is part of the cycle
				\(fixtures["ZetaWorker.swift"]):1:1: note: `ZetaWorker` is part of the cycle
				\(fixtures["ZetaPeer.swift"]):1:1: note: `ZetaPeer` is part of the cycle
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public struct Feature: Instantiable {
					    public init(service\(lastService): Service\(lastService), zeta: Zeta) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Received let service\(lastService): Service\(lastService)
					    @Received let zeta: Zeta
					}
					""",
					"""
					@Instantiable
					public struct Zeta: Instantiable {
					    public init(zetaWorker: ZetaWorker) { self.zetaWorker = zetaWorker }
					    @Instantiated let zetaWorker: ZetaWorker
					}
					""",
					"""
					@Instantiable
					public struct ZetaWorker: Instantiable {
					    public init(zetaPeer: ZetaPeer) { self.zetaPeer = zetaPeer }
					    @Received let zetaPeer: ZetaPeer
					}
					""",
					"""
					@Instantiable
					public struct ZetaPeer: Instantiable {
					    public init(zeta: Zeta) { self.zeta = zeta }
					    @Received let zeta: Zeta
					}
					""",
				] + serviceFiles,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
				skipCompileVerification: true,
			)
		}
	}

	// No time limit; see `mock_generatesWithinTimeLimit_whenReceivedDependenciesFormDeepChainOfDiamonds`.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_throwsReceivedCycleErrorWithinTimeLimit_whenEveryReceivedPathFromEarlierSiblingsEndsInReceivedCycle() async {
		// Each layer holds a Left and a Right service that both receive the two services of the
		// next layer, and the last layer's services receive Ping, which receives Pong, which receives
		// Ping. Validating Feature's `left0` and `right0`, and every promoted service, walks down to
		// that cycle along every path, and the number of paths doubles with each layer. The promoted
		// `ping` sorts after every promoted Left service, so the walk must remember what lies past the
		// cycle to reach the error Ping reports.
		let layerCount = 40
		let layerFiles = (0..<layerCount).flatMap { layer in
			let receivedProperties = layer == layerCount - 1
				? ["ping: Ping"]
				: ["left\(layer + 1): Left\(layer + 1)", "right\(layer + 1): Right\(layer + 1)"]
			return ["Left\(layer)", "Right\(layer)"].map { type in
				"""
				@Instantiable
				public struct \(type): Instantiable {
				    public init(\(receivedProperties.joined(separator: ", "))) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				\(receivedProperties.map { "    @Received let \($0)" }.joined(separator: "\n"))
				}
				"""
			}
		}
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Pong.swift"]):7:5: error: Dependency cycle: @Instantiated `ping: Ping` -> @Received `pong: Pong` -> @Received `ping: Ping`. `ping: Ping` is received while it is still being instantiated. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public struct Feature: Instantiable {
					    public init(left0: Left0, right0: Right0) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let left0: Left0
					    @Instantiated let right0: Right0
					}
					""",
					"""
					@Instantiable
					public struct Ping: Instantiable {
					    public init(pong: Pong) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Received let pong: Pong
					}
					""",
					"""
					@Instantiable
					public struct Pong: Instantiable {
					    public init(ping: Ping) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Received let ping: Ping
					}
					""",
				] + layerFiles,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
				skipCompileVerification: true,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_throwsError_whenUnfulfillableInstantiatedPropertyExists() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Child.swift"]):4:5: error: No @Instantiable type or extension fulfills `Unknown`, which @Instantiated property `unknown: Unknown` instantiates. Decorate `Unknown`, or an extension of it, with @Instantiable, or list `Unknown` in the `fulfillingAdditionalTypes` of an @Instantiable type that conforms to it. \(fulfillingDeclarationInTargetNotReadRemedy(for: "Unknown"))
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true, generateMock: true)
					public struct Root: Instantiable {
					    public init(child: Child) { self.child = child }
					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public struct Child: Instantiable {
					    public init(unknown: Unknown) { self.unknown = unknown }
					    @Instantiated let unknown: Unknown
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
	mutating func mock_throwsError_whenReceivedPropertyIsUnfulfillable() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Child.swift"]):4:5: error: @Received property `service: Service` is not @Instantiated or @Forwarded in chain: Root -> Child. No @Instantiable declaration fulfills `Service`, so SafeDI cannot instantiate it. Decorate `Service`, or an extension of it, with @Instantiable, or list `Service` in the `fulfillingAdditionalTypes` of an @Instantiable type that conforms to it, and declare `@Instantiated let service: Service` on `Root` or on another type in the chain to fix. Or declare `@Forwarded let service: Service` on a type below `Root` in the chain, and pass the value to the `Instantiator` that builds that type.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true, generateMock: true)
					public struct Root: Instantiable {
					    public init(child: Child, other: Other) {
					        self.child = child
					        self.other = other
					    }
					    @Instantiated let child: Child
					    @Instantiated let other: Other
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public struct Child: Instantiable {
					    public init(service: Service) { self.service = service }
					    @Received let service: Service
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public struct Other: Instantiable {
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
	mutating func mock_throwsError_whenInstantiatedPropertyRefersToSelf() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["SelfReferencing.swift"]):4:5: error: Dependency cycle: `SelfReferencing` -> `SelfReferencing`. SafeDI accepts a dependency cycle when one of the dependencies that instantiate along it is an @Instantiated instantiator, such as an `Instantiator` or `ErasedInstantiator`, which builds its type each time it is called. Change `selfReferencing: SelfReferencing` to an instantiator.
				\(fixtures["SelfReferencing.swift"]):1:1: note: `SelfReferencing` is part of the cycle
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true, generateMock: true)
					public struct Root: Instantiable {
					    public init(selfReferencing: SelfReferencing) { self.selfReferencing = selfReferencing }
					    @Instantiated let selfReferencing: SelfReferencing
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public struct SelfReferencing: Instantiable {
					    public init(selfReferencing: SelfReferencing) { self.selfReferencing = selfReferencing }
					    @Instantiated let selfReferencing: SelfReferencing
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
	mutating func mock_throwsError_whenInstantiatedPropertyHasForwardedArgument() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Root.swift"]):4:5: error: `child: Child` on `Root` cannot build `Child`, which has @Forwarded properties that only an instantiator is passed. Declare it as `Instantiator<Child>`.
				\(fixtures["Child.swift"]):4:5: note: @Forwarded property `name: String` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true, generateMock: true)
					public struct Root: Instantiable {
					    public init(child: Child) { self.child = child }
					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public struct Child: Instantiable {
					    public init(name: String) { self.name = name }
					    @Forwarded let name: String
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
	mutating func mock_throwsError_whenReceivedDependencyTheMockBuildsInstantiatesTypeWithForwardedPropertyAsConstant() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Parent.swift"]):4:5: error: `child: Child` on `Parent` cannot build `Child`, which has @Forwarded properties that only an instantiator is passed. Declare it as `Instantiator<Child>`.
				\(fixtures["Child.swift"]):4:5: note: @Forwarded property `name: String` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public struct Root: Instantiable {
					    public init(parent: Parent) { self.parent = parent }
					    @Received let parent: Parent
					}
					""",
					"""
					@Instantiable
					public struct Parent: Instantiable {
					    public init(child: Child) { self.child = child }
					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					public struct Child: Instantiable {
					    public init(name: String) { self.name = name }
					    @Forwarded let name: String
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
	mutating func mock_throwsErrorSuggestingBothInstantiators_whenReceivedDependencyTheMockBuildsConformsToProtocolAndInstantiatesTypeWithForwardedPropertyAsConstant() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Parent.swift"]):4:5: error: `child: Child` on `Parent` cannot build `Child`, which has @Forwarded properties that only an instantiator is passed. Declare it as `Instantiator<Child>`, or as `SendableInstantiator<Child>` if `Parent` is Sendable.
				\(fixtures["Child.swift"]):4:5: note: @Forwarded property `name: String` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public struct Root: Instantiable {
					    public init(parent: Parent) { self.parent = parent }
					    @Received let parent: Parent
					}
					""",
					"""
					@Instantiable
					public struct Parent: Instantiable, ParentProtocol {
					    public init(child: Child) { self.child = child }
					    @Instantiated let child: Child
					}

					public protocol ParentProtocol: Sendable {}
					""",
					"""
					@Instantiable
					public struct Child: Instantiable {
					    public init(name: String) { self.name = name }
					    @Forwarded let name: String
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
	mutating func mock_throwsError_whenInstantiatedDependencyInstantiatesTypeWithForwardedPropertyAsConstant() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Parent.swift"]):4:5: error: `child: Child` on `Parent` cannot build `Child`, which has @Forwarded properties that only an instantiator is passed. Declare it as `Instantiator<Child>`.
				\(fixtures["Child.swift"]):4:5: note: @Forwarded property `name: String` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public struct Root: Instantiable {
					    public init(parent: Parent) { self.parent = parent }
					    @Instantiated let parent: Parent
					}
					""",
					"""
					@Instantiable
					public struct Parent: Instantiable {
					    public init(child: Child) { self.child = child }
					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					public struct Child: Instantiable {
					    public init(name: String) { self.name = name }
					    @Forwarded let name: String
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
	mutating func mock_throwsError_whenTypeAnInstantiatorBuildsInstantiatesTypeWithForwardedPropertyAsConstant() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Parent.swift"]):4:5: error: `child: Child` on `Parent` cannot build `Child`, which has @Forwarded properties that only an instantiator is passed. Declare it as `Instantiator<Child>`.
				\(fixtures["Child.swift"]):4:5: note: @Forwarded property `name: String` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public struct Root: Instantiable {
					    public init(parentBuilder: Instantiator<Parent>) { self.parentBuilder = parentBuilder }
					    @Instantiated let parentBuilder: Instantiator<Parent>
					}
					""",
					"""
					@Instantiable
					public struct Parent: Instantiable {
					    public init(child: Child) { self.child = child }
					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					public struct Child: Instantiable {
					    public init(name: String) { self.name = name }
					    @Forwarded let name: String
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
	mutating func mock_throwsError_whenInstantiatedDependencyInstantiatesTypeWithForwardedPropertyAsLazilyInstantiated() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Parent.swift"]):4:5: error: `child: LazilyInstantiated<Child>` on `Parent` cannot build `Child`, which has @Forwarded properties that only an instantiator is passed. Declare it as `Instantiator<Child>`.
				\(fixtures["Child.swift"]):4:5: note: @Forwarded property `name: String` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public struct Root: Instantiable {
					    public init(parent: Parent) { self.parent = parent }
					    @Instantiated let parent: Parent
					}
					""",
					"""
					@Instantiable
					public struct Parent: Instantiable {
					    public init(child: LazilyInstantiated<Child>) { self.child = child }
					    @Instantiated let child: LazilyInstantiated<Child>
					}
					""",
					"""
					@Instantiable
					public struct Child: Instantiable {
					    public init(name: String) { self.name = name }
					    @Forwarded let name: String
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
	mutating func mock_throwsError_whenReceivedDependencyTheMockBuildsInstantiatesTypeWithForwardedPropertyAsErasedConstant() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Parent.swift"]):7:5: error: `anyChild: AnyChild` on `Parent` cannot build `Child`, which has @Forwarded properties that only an instantiator is passed. Declare it as `ErasedInstantiator<String, AnyChild>`.
				\(fixtures["Child.swift"]):4:5: note: @Forwarded property `name: String` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public struct Root: Instantiable {
					    public init(parent: Parent) { self.parent = parent }
					    @Received let parent: Parent
					}
					""",
					"""
					@Instantiable
					public struct Parent: Instantiable {
					    public init(anyChild: AnyChild, name: String?) {
					        self.anyChild = anyChild
					        self.name = name
					    }
					    @Instantiated(fulfilledByType: "Child", erasedToConcreteExistential: true) let anyChild: AnyChild
					    @Received(onlyIfAvailable: true) let name: String?
					}
					""",
					"""
					public struct AnyChild {
					    public init(_ child: Child) { self.child = child }
					    let child: Child
					}
					""",
					"""
					@Instantiable
					public struct Child: Instantiable {
					    public init(name: String) { self.name = name }
					    @Forwarded let name: String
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
	mutating func mock_throwsErrorsInSourceOrder_whenTwoTypesTheMockBuildsInstantiateTypeWithForwardedPropertyAsConstant() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["AParent.swift"]):4:5: error: `child: Child` on `AParent` cannot build `Child`, which has @Forwarded properties that only an instantiator is passed. Declare it as `Instantiator<Child>`.
				\(fixtures["Child.swift"]):4:5: note: @Forwarded property `name: String` is declared here
				\(fixtures["ZParent.swift"]):4:5: error: `child: Child` on `ZParent` cannot build `Child`, which has @Forwarded properties that only an instantiator is passed. Declare it as `Instantiator<Child>`.
				\(fixtures["Child.swift"]):4:5: note: @Forwarded property `name: String` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public struct Root: Instantiable {
					    public init(zParent: ZParent, aParent: AParent) {
					        self.zParent = zParent
					        self.aParent = aParent
					    }
					    @Instantiated let zParent: ZParent
					    @Received let aParent: AParent
					}
					""",
					"""
					@Instantiable
					public struct AParent: Instantiable {
					    public init(child: Child) { self.child = child }
					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					public struct ZParent: Instantiable {
					    public init(child: Child) { self.child = child }
					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					public struct Child: Instantiable {
					    public init(name: String) { self.name = name }
					    @Forwarded let name: String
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
	mutating func mock_throwsEarlierRootsTreeError_whenEarlierRootsTreeBuildFailsAndLaterRootsPromotionFails() async {
		// Every mock root is promoted before any builds its tree, so `AScreen`'s tree, whose build reports its erased
		// instantiator's mismatch and ends the run, is built after `BScreen`'s promotion failed. `BScreen`'s error waits in
		// its slot, which the run never reaches: the run ends at `AScreen`, as it did when `BScreen` was promoted after it.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["AScreen.swift"]):7:5: error: The first generic argument of `serviceBuilder: ErasedInstantiator<Void, any Service>` on `AScreen` must be the @Forwarded properties of `NamedService`, which it builds. Declare it as `ErasedInstantiator<String, any Service>`.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public final class AScreen: Instantiable {
					    public init(serviceBuilder: ErasedInstantiator<Void, any Service>) {
					        self.serviceBuilder = serviceBuilder
					    }

					    @Instantiated(fulfilledByType: "NamedService") let serviceBuilder: ErasedInstantiator<Void, any Service>
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public struct BScreen: Instantiable {
					    public init(child: Child) { self.child = child }
					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					public struct Child: Instantiable {
					    public init(name: String) { self.name = name }
					    @Forwarded let name: String
					}
					""",
					"""
					@Instantiable
					public final class NamedService: Service, Instantiable {
					    public init(name: String) {
					        self.name = name
					    }

					    @Forwarded let name: String
					}

					public protocol Service {}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_throwsReceivedCycleError_whenChildOfMockRootReceivesAliasOfItself() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["A.swift"]):4:5: error: Dependency cycle: @Instantiated `a: A` -> @Received `renamedA: A` -> @Received `a: A`. `a: A` is received while it is still being instantiated. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public struct Parent: Instantiable {
					    public init(a: A, renamedA: A) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let a: A
					    @Received(fulfilledByDependencyNamed: "a", ofType: A.self) let renamedA: A
					}
					""",
					"""
					@Instantiable
					public final class A: Instantiable {
					    public init(renamedA: A) { self.renamedA = renamedA }
					    @Received let renamedA: A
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
	mutating func mock_throwsReceivedCycleError_whenOptionalReceiveOfSiblingIsRequiredBySiblingThatReceivesIt() async {
		// `user` is built with `x`, received as `X?` from the unwrapped `x: X`, which is built with `user`.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["X.swift"]):4:5: error: Dependency cycle: @Instantiated `user: User` -> @Received `x: X?` -> @Received `user: User`. `user: User` is received while it is still being instantiated. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public struct Parent: Instantiable {
					    public init(user: User, x: X) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let user: User
					    @Instantiated let x: X
					}
					""",
					"""
					@Instantiable
					public final class User: Instantiable {
					    public init(x: X?) { self.x = x }
					    @Received let x: X?
					}
					""",
					"""
					@Instantiable
					public final class X: Instantiable {
					    public init(user: User) { self.user = user }
					    @Received let user: User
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
	mutating func mock_throwsReceivedCycleError_whenConstantSiblingsOfPromotedScopeReceiveEachOther() async {
		// No validation walks the trees of promoted scopes, so the received cycle in `Holder`, which
		// only `Top`'s mock reaches, is reported by the check for children that require one another.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["B.swift"]):4:5: error: Dependency cycle: @Instantiated `a: A` -> @Received `b: B` -> @Received `a: A`. `a: A` is received while it is still being instantiated. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public struct Top: Instantiable {
					    public init(holder: Holder) { self.holder = holder }
					    @Received let holder: Holder
					}
					""",
					"""
					@Instantiable
					public struct Holder: Instantiable {
					    public init(a: A, b: B) {
					        self.a = a
					        self.b = b
					    }

					    @Instantiated let a: A
					    @Instantiated let b: B
					}
					""",
					"""
					@Instantiable
					public struct A: Instantiable {
					    public init(b: B) { self.b = b }
					    @Received let b: B
					}
					""",
					"""
					@Instantiable
					public struct B: Instantiable {
					    public init(a: A) { self.a = a }
					    @Received let a: A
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
	mutating func mock_throwsReceivedCycleError_whenPromotedLazilyInstantiatedPropertyReceivesSiblingThatRequiresOnlyIfAvailableAliasOfOptionalInstance() async {
		// Home requires `tracker: LazilyInstantiated<Tracker>`, which the mock promotes, and Tracker receives Settings. Settings
		// declares an `onlyIfAvailable` alias of `tracker: Tracker?`, which the mock reads from the promoted property rather
		// than being passed it, so the alias that Leaf requires is created only after `tracker`: the siblings require each
		// other, as they do in production.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Leaf.swift"]):7:5: error: Dependency cycle: @Instantiated `tracker: LazilyInstantiated<Tracker>` -> @Received `settings: Settings` -> @Received `tracker: Tracker?` -> @Received `tracker: LazilyInstantiated<Tracker>`. `tracker: LazilyInstantiated<Tracker>` is received while it is still being instantiated. `myTracker: Tracker?` renames `tracker: Tracker?` only if available, so a type that receives `myTracker` without `onlyIfAvailable` must be built after `tracker: Tracker?`. Receive `myTracker` with `@Received(onlyIfAvailable: true)` to be passed `nil` where `tracker: Tracker?` cannot be built first.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(home: Home, settings: Settings) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let home: Home
					    @Instantiated let settings: Settings
					}
					""",
					"""
					@Instantiable
					public final class Home: Instantiable {
					    public init(tracker: LazilyInstantiated<Tracker>) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Received let tracker: LazilyInstantiated<Tracker>
					}
					""",
					"""
					@Instantiable
					public final class Settings: Instantiable {
					    public init(myTracker: Tracker?, leaf: Leaf) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Received(fulfilledByDependencyNamed: "tracker", ofType: Tracker?.self, onlyIfAvailable: true) let myTracker: Tracker?
					    @Instantiated let leaf: Leaf
					}
					""",
					"""
					@Instantiable
					public final class Tracker: Instantiable {
					    public init(settings: Settings) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Received let settings: Settings
					}
					""",
					"""
					@Instantiable
					public final class Leaf: Instantiable {
					    public init(myTracker: Tracker?) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Received let myTracker: Tracker?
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
	mutating func mock_parseErrorWritesErrorStubToMockOutputs() async throws {
		// When source has parse errors, mock outputs should get the error stub too
		// (not be left stale or missing).
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true, generateMock: true)
				public struct Root: Instantiable {
				    public init() {}

				    :::brokenSyntax
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
			// Fixture intentionally contains `:::brokenSyntax` to exercise the parse-error stub path
			skipCompileVerification: true,
		)

		// Both dependency tree AND mock outputs should have the error.
		// Path is dynamic so we check for the #error directive presence.
		let rootDependencyTree = try #require(output.dependencyTreeFiles["Root+SafeDI.swift"])
		#expect(rootDependencyTree.contains("#error"), "Dependency tree output should have #error. Output:\n\(rootDependencyTree)")
		let rootMock = try #require(output.mockFiles["Root+SafeDIMock.swift"])
		#expect(rootMock.contains("#error"), "Mock output should have #error. Output:\n\(rootMock)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_writesErrorStubToMockConfigurationOutput_whenSourceHasParseErrors() async throws {
		// A planned output left unwritten would be missing from a clean build, or keep an earlier build's code.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true, generateMock: true)
				public struct Root: Instantiable {
				    public init() {}

				    :::brokenSyntax
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
			// Fixture intentionally contains `:::brokenSyntax` to exercise the parse-error stub path
			skipCompileVerification: true,
		)

		#expect(output.mockConfigurationFile == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#error(\"""
		SafeDI could not generate code because these files have syntax errors. Fix them and build again:
			\(output.fixtures["Root.swift"])
		\""")
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_throwsError_whenNonRootInstantiatedPropertyHasForwardedArgument() async {
		// Parent is NOT a root — only generateMock: true. Child has @Forwarded.
		// Production validation never sees this graph (no root entry point),
		// but mock generation must still catch the forwarded-property error.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Parent.swift"]):4:5: error: `child: Child` on `Parent` cannot build `Child`, which has @Forwarded properties that only an instantiator is passed. Declare it as `Instantiator<Child>`.
				\(fixtures["Child.swift"]):4:5: note: @Forwarded property `name: String` is declared here
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public struct Parent: Instantiable {
					    public init(child: Child) { self.child = child }
					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable(generateMock: true)
					public struct Child: Instantiable {
					    public init(name: String) { self.name = name }
					    @Forwarded let name: String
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
	mutating func mock_emitsIncorrectlyConfiguredComment_whenNoInitCoversDependenciesAndNoMockMethodExists() async throws {
		// The `@Instantiable` macro rejects this shape at compile time — the
		// init doesn't satisfy the @Instantiated dep and there's no mock
		// method. But the fixture still reaches SafeDITool's generator, which
		// must emit a stub return value (rather than crashing) so the
		// generated file is shaped enough to report the compile error
		// meaningfully alongside the macro diagnostic.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(isRoot: true, generateMock: true)
				public struct Root: Instantiable {
				    public init() {}
				    @Instantiated let bar: Bar
				}
				""",
				"""
				@Instantiable(generateMock: true)
				public struct Bar: Instantiable {
				    public init() {}
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
			// Fixture is macro-invalid (init doesn't match deps). The mock
			// generator produces an incorrectly-configured stub for the
			// return statement.
			skipCompileVerification: true,
		)

		let rootMock = try #require(output.mockFiles["Root+SafeDIMock.swift"])
		#expect(rootMock == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            bar: (() -> Bar)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                bar: bar
		            )
		        }

		        var bar: (() -> Bar)? { __safeDI_storage.bar }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                bar: (() -> Bar)?
		            ) {
		                self.bar = bar
		            }

		            let bar: (() -> Bar)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let bar = if let safeDIBuilder = safeDIOverrides.bar { safeDIBuilder() } else { Bar() }
		        return Root(/* @Instantiable type is incorrectly configured. Fix errors from @Instantiable macro to fix this error. */)
		    }
		}
		#endif
		""", "Unexpected output \(rootMock)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_throwsErrorOfEveryTypeInSourceOrder_whenManyTypesWithGeneratedMocksHaveCycles() async {
		// Every one of the 200 types whose mock is generated is in its own cycle. Their scopes
		// hash by object identity, so a set of them iterates in an order that changes from run
		// to run; every cycle is reported, in source order, whichever order validates them.
		let suffixes = (0..<200).map { index in
			String(repeating: "0", count: 3 - String(index).count) + String(index)
		}
		let swiftFileContent = suffixes.map { suffix in
			"""
			@Instantiable(generateMock: true)
			public struct Mock\(suffix): Instantiable {
			    public init(partner: Partner\(suffix)) { self.partner = partner }
			    @Instantiated let partner: Partner\(suffix)
			}
			@Instantiable
			public struct Partner\(suffix): Instantiable {
			    public init(mock: Mock\(suffix)) { self.mock = mock }
			    @Instantiated let mock: Mock\(suffix)
			}
			"""
		}.joined(separator: "\n")
		await assertThrowsError(
			diagnostics: { fixtures in
				// Each type and its partner take ten lines.
				suffixes.enumerated().map { index, suffix in
					"""
					\(fixtures["Mock000.swift"]):\(10 * index + 4):5: error: Dependency cycle: `Partner\(suffix)` -> `Mock\(suffix)` -> `Partner\(suffix)`. SafeDI accepts a dependency cycle when one of the dependencies that instantiate along it is an @Instantiated instantiator, such as an `Instantiator` or `ErasedInstantiator`, which builds its type each time it is called. Change one of `partner: Partner\(suffix)`, `mock: Mock\(suffix)` to an instantiator.
					\(fixtures["Mock000.swift"]):\(10 * index + 6):1: note: `Partner\(suffix)` is part of the cycle
					\(fixtures["Mock000.swift"]):\(10 * index + 1):1: note: `Mock\(suffix)` is part of the cycle
					"""
				}.joined(separator: "\n")
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [swiftFileContent],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_throwsError_whenSendableInstantiatorSubtreeReceivesInstantiatorMockCannotBuild() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Settings.swift"]):7:5: error: @Received property `childBuilder: Instantiator<Child>` cannot be received inside a `@Sendable` function in chain: Screen -> Settings. SafeDI builds `settingsBuilder: SendableInstantiator<Settings>` on `Screen` in a `@Sendable` function, which cannot capture `childBuilder: Instantiator<Child>`, which the tree of `Screen` receives from outside it, because `Instantiator<Child>` is not `Sendable`. Declare `childBuilder` as `SendableInstantiator<Child>` where it is declared and where it is received as `Instantiator<Child>` to fix. `SendableInstantiator<Child>` builds `Child` in a `@Sendable` function, so what the tree of `Child` receives from outside that function must be `Sendable` too.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(settingsBuilder: SendableInstantiator<Settings>) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let settingsBuilder: SendableInstantiator<Settings>
					}

					public final class Child: Instantiable {}
					""",
					"""
					@Instantiable
					public final class Settings: Instantiable {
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
	mutating func mock_throwsError_whenRootBuiltAgainInSendableFunctionReceivesInstantiatorAndItsWorldNamesNotItsTree() async {
		// `Screen` builds itself again in a `@Sendable` function (`anyScreenBuilder`) and in a plain one (`screenBuilder`), and
		// takes `token`, which nothing builds, so its world does not name its tree (`UnbuiltMockRoot.Refusal.treeNames`). Its
		// world still finds the `@Sendable` function capturing `items`, which is the error, as 2.4.5 reports it.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Screen.swift"]):12:5: error: @Received property `items: Instantiator<Value>` cannot be received inside a `@Sendable` function in chain: Screen -> Screen. SafeDI builds `anyScreenBuilder: SendableErasedInstantiator<(), AnyScreen>` on `Screen` in a `@Sendable` function, which cannot capture `items: Instantiator<Value>`, which the tree of `Screen` receives from outside it, because `Instantiator<Value>` is not `Sendable`. Declare `items` as `SendableInstantiator<Value>` where it is declared and where it is received as `Instantiator<Value>` to fix. `SendableInstantiator<Value>` builds `Value` in a `@Sendable` function, so what the tree of `Value` receives from outside that function must be `Sendable` too.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable, @unchecked Sendable {
					    public init(anyScreenBuilder: SendableErasedInstantiator<(), AnyScreen>, screenBuilder: Instantiator<Screen>, items: Instantiator<Value>, token: SendableLazilyInstantiated<Unbuildable>) {
					        self.anyScreenBuilder = anyScreenBuilder
					        self.screenBuilder = screenBuilder
					        self.items = items
					        self.token = token
					    }

					    @Instantiated(fulfilledByType: "Screen", erasedToConcreteExistential: true) let anyScreenBuilder: SendableErasedInstantiator<(), AnyScreen>
					    @Instantiated let screenBuilder: Instantiator<Screen>
					    @Received let items: Instantiator<Value>
					    @Instantiated let token: SendableLazilyInstantiated<Unbuildable>
					}
					""",
					"""
					public final class AnyScreen: Sendable {
					    public init(_ value: Screen) {
					        self.value = value
					    }

					    public let value: Screen
					}

					public final class Unbuildable: Sendable {}

					@Instantiable
					public final class Value: Instantiable {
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
	mutating func mock_throwsErrorsInSourceOrder_whenEachOfTwentyOneMockRootsBuildsInSendableFunctionTypeReceivingInstantiatorMockCannotBuild() async {
		// The mock roots' trees are walked in parallel, so their captures arrive in any order; the errors are reported in
		// source order.
		let names = (0...20).map { index in "\(index < 10 ? "0" : "")\(index)" }
		var swiftFileContent = [String]()
		for name in names {
			swiftFileContent.append("""
			@Instantiable(generateMock: true)
			public final class Screen\(name): Instantiable {
			    public init(settingsBuilder: SendableInstantiator<Settings\(name)>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Instantiated let settingsBuilder: SendableInstantiator<Settings\(name)>
			}
			""")
			swiftFileContent.append("""
			@Instantiable
			public final class Settings\(name): Instantiable {
			    public init(childBuilder: Instantiator<Child>) {
			        fatalError("SafeDI doesn't inspect the initializer body")
			    }

			    @Received let childBuilder: Instantiator<Child>
			}
			""")
		}
		swiftFileContent[0] += "\n\npublic final class Child: Instantiable {}"
		await assertThrowsError(
			diagnostics: { fixtures in
				names.map { name in
					"\(fixtures["Settings\(name).swift"]):7:5: error: @Received property `childBuilder: Instantiator<Child>` cannot be received inside a `@Sendable` function in chain: Screen\(name) -> Settings\(name). SafeDI builds `settingsBuilder: SendableInstantiator<Settings\(name)>` on `Screen\(name)` in a `@Sendable` function, which cannot capture `childBuilder: Instantiator<Child>`, which the tree of `Screen\(name)` receives from outside it, because `Instantiator<Child>` is not `Sendable`. Declare `childBuilder` as `SendableInstantiator<Child>` where it is declared and where it is received as `Instantiator<Child>` to fix. `SendableInstantiator<Child>` builds `Child` in a `@Sendable` function, so what the tree of `Child` receives from outside that function must be `Sendable` too."
				}.joined(separator: "\n")
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: swiftFileContent,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_throwsError_whenSendableInstantiatorSubtreeReceivesInstantiatorPromotedToMockRoot() async {
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Settings.swift"]):7:5: error: @Received property `childBuilder: Instantiator<Child>` cannot be received inside a `@Sendable` function in chain: Screen -> Settings. SafeDI builds `settingsBuilder: SendableInstantiator<Settings>` on `Screen` in a `@Sendable` function, which cannot capture `childBuilder: Instantiator<Child>`, which the tree of `Screen` receives from outside it, because `Instantiator<Child>` is not `Sendable`. Declare `childBuilder` as `SendableInstantiator<Child>` where it is declared and where it is received as `Instantiator<Child>` to fix. `SendableInstantiator<Child>` builds `Child` in a `@Sendable` function, so what the tree of `Child` receives from outside that function must be `Sendable` too.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(childBuilder: Instantiator<Child>, settingsBuilder: SendableInstantiator<Settings>) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Received let childBuilder: Instantiator<Child>
					    @Instantiated let settingsBuilder: SendableInstantiator<Settings>
					}
					""",
					"""
					@Instantiable
					public final class Child: Instantiable {
					    public init() {}
					}
					""",
					"""
					@Instantiable
					public final class Settings: Instantiable {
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
	mutating func mock_bindsOnlyIfAvailableAliasToWrapperMadeAgain_whenTypeInTreeOfPromotedOptionalInstantiatorRequiresOnlyIfAvailableAliasOfIt() async throws {
		// As above, with the promoted `aBuilder` received as an optional `Instantiator`.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(aBuilder: Instantiator<A>?) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Received let aBuilder: Instantiator<A>?
				}
				""",
				"""
				@Instantiable
				public final class A: Instantiable {
				    public init(b: B) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Instantiated let b: B
				}
				""",
				"""
				@Instantiable
				public final class B: Instantiable {
				    public init(aBuilderAlias: Instantiator<A>?, c: C) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Received(fulfilledByDependencyNamed: "aBuilder", ofType: Instantiator<A>.self, onlyIfAvailable: true) let aBuilderAlias: Instantiator<A>?
				    @Instantiated let c: C
				}
				""",
				"""
				@Instantiable
				public final class C: Instantiable {
				    public init(aBuilderAlias: Instantiator<A>?) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Received let aBuilderAlias: Instantiator<A>?
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"SafeDIMockConfiguration.swift": """
			// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
			// Any modifications made to this file will be overwritten on subsequent builds.
			// Please refrain from editing this file directly.

			#if DEBUG
			extension B {
			    /// Configuration for how this type is constructed within a mock tree.
			    struct SafeDIMockConfiguration {
			        init(
			            c: ((Instantiator<A>?) -> C)? = nil,
			            _ safeDIBuilder: ((Instantiator<A>?, C) -> B)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                c: c,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var c: ((Instantiator<A>?) -> C)? { __safeDI_storage.c }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: ((Instantiator<A>?, C) -> B)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                c: ((Instantiator<A>?) -> C)?,
			                safeDIBuilder: ((Instantiator<A>?, C) -> B)?
			            ) {
			                self.c = c
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let c: ((Instantiator<A>?) -> C)?
			            let safeDIBuilder: ((Instantiator<A>?, C) -> B)?
			        }
			    }
			}

			extension A {
			    /// Configuration for how this type is constructed within a mock tree.
			    struct SafeDIMockConfiguration {
			        init(
			            b: B.SafeDIMockConfiguration = .init(),
			            _ safeDIBuilder: ((B) -> A)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                b: b,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var b: B.SafeDIMockConfiguration { __safeDI_storage.b }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: ((B) -> A)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                b: B.SafeDIMockConfiguration,
			                safeDIBuilder: ((B) -> A)?
			            ) {
			                self.b = b
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let b: B.SafeDIMockConfiguration
			            let safeDIBuilder: ((B) -> A)?
			        }
			    }
			}
			#endif

			""",
			"Screen+SafeDIMock.swift": """
			// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
			// Any modifications made to this file will be overwritten on subsequent builds.
			// Please refrain from editing this file directly.

			#if DEBUG
			extension Screen {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            aBuilder: A.SafeDIMockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                aBuilder: aBuilder
			            )
			        }

			        var aBuilder: A.SafeDIMockConfiguration { __safeDI_storage.aBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                aBuilder: A.SafeDIMockConfiguration
			            ) {
			                self.aBuilder = aBuilder
			            }

			            let aBuilder: A.SafeDIMockConfiguration
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Screen {
			        func __safeDI_b(aBuilder: Instantiator<A>?, safeDIOverrides: B.SafeDIMockConfiguration) -> B {
			            let aBuilderAlias: Instantiator<A>? = aBuilder // Declared as B.aBuilderAlias
			            let c = if let safeDIBuilder = safeDIOverrides.c { safeDIBuilder(aBuilderAlias) } else { C(aBuilderAlias: aBuilderAlias) }
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(aBuilderAlias, c) } else { B(aBuilderAlias: aBuilderAlias, c: c) }
			        }
			        func __safeDI_aBuilder(aBuilder: Instantiator<A>?, safeDIOverrides: A.SafeDIMockConfiguration) -> A {
			            let b: B = __safeDI_b(aBuilder: aBuilder, safeDIOverrides: safeDIOverrides.b)
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(b) } else { A(b: b) }
			        }
			        func __safeDI_make_aBuilder() -> Instantiator<A>? {
			            Instantiator<A> {
			                __safeDI_aBuilder(aBuilder: __safeDI_make_aBuilder(), safeDIOverrides: safeDIOverrides.aBuilder)
			            }
			        }
			        let aBuilder = __safeDI_make_aBuilder()
			        return Screen(aBuilder: aBuilder)
			    }
			}
			#endif
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsOnlyIfAvailableAliasToWrapperMadeAgain_whenTypeInTreeOfPromotedInstantiatorRequiresOnlyIfAvailableAliasOfIt() async throws {
		// B renames the promoted `aBuilder` only if available inside the tree `aBuilder` builds, so the alias is bound to
		// the wrapper `__safeDI_aBuilder` makes again of itself, which C's required receive is passed.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(aBuilder: Instantiator<A>) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Received let aBuilder: Instantiator<A>
				}
				""",
				"""
				@Instantiable
				public final class A: Instantiable {
				    public init(b: B) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Instantiated let b: B
				}
				""",
				"""
				@Instantiable
				public final class B: Instantiable {
				    public init(aBuilderAlias: Instantiator<A>?, c: C) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Received(fulfilledByDependencyNamed: "aBuilder", ofType: Instantiator<A>.self, onlyIfAvailable: true) let aBuilderAlias: Instantiator<A>?
				    @Instantiated let c: C
				}
				""",
				"""
				@Instantiable
				public final class C: Instantiable {
				    public init(aBuilderAlias: Instantiator<A>?) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Received let aBuilderAlias: Instantiator<A>?
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"SafeDIMockConfiguration.swift": """
			// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
			// Any modifications made to this file will be overwritten on subsequent builds.
			// Please refrain from editing this file directly.

			#if DEBUG
			extension B {
			    /// Configuration for how this type is constructed within a mock tree.
			    struct SafeDIMockConfiguration {
			        init(
			            c: ((Instantiator<A>?) -> C)? = nil,
			            _ safeDIBuilder: ((Instantiator<A>?, C) -> B)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                c: c,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var c: ((Instantiator<A>?) -> C)? { __safeDI_storage.c }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: ((Instantiator<A>?, C) -> B)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                c: ((Instantiator<A>?) -> C)?,
			                safeDIBuilder: ((Instantiator<A>?, C) -> B)?
			            ) {
			                self.c = c
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let c: ((Instantiator<A>?) -> C)?
			            let safeDIBuilder: ((Instantiator<A>?, C) -> B)?
			        }
			    }
			}

			extension A {
			    /// Configuration for how this type is constructed within a mock tree.
			    struct SafeDIMockConfiguration {
			        init(
			            b: B.SafeDIMockConfiguration = .init(),
			            _ safeDIBuilder: ((B) -> A)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                b: b,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var b: B.SafeDIMockConfiguration { __safeDI_storage.b }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: ((B) -> A)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                b: B.SafeDIMockConfiguration,
			                safeDIBuilder: ((B) -> A)?
			            ) {
			                self.b = b
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let b: B.SafeDIMockConfiguration
			            let safeDIBuilder: ((B) -> A)?
			        }
			    }
			}
			#endif

			""",
			"Screen+SafeDIMock.swift": """
			// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
			// Any modifications made to this file will be overwritten on subsequent builds.
			// Please refrain from editing this file directly.

			#if DEBUG
			extension Screen {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            aBuilder: A.SafeDIMockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                aBuilder: aBuilder
			            )
			        }

			        var aBuilder: A.SafeDIMockConfiguration { __safeDI_storage.aBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                aBuilder: A.SafeDIMockConfiguration
			            ) {
			                self.aBuilder = aBuilder
			            }

			            let aBuilder: A.SafeDIMockConfiguration
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Screen {
			        func __safeDI_b(aBuilder: Instantiator<A>?, safeDIOverrides: B.SafeDIMockConfiguration) -> B {
			            let aBuilderAlias: Instantiator<A>? = aBuilder // Declared as B.aBuilderAlias
			            let c = if let safeDIBuilder = safeDIOverrides.c { safeDIBuilder(aBuilderAlias) } else { C(aBuilderAlias: aBuilderAlias) }
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(aBuilderAlias, c) } else { B(aBuilderAlias: aBuilderAlias, c: c) }
			        }
			        func __safeDI_aBuilder(aBuilder: Instantiator<A>?, safeDIOverrides: A.SafeDIMockConfiguration) -> A {
			            let b: B = __safeDI_b(aBuilder: aBuilder, safeDIOverrides: safeDIOverrides.b)
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(b) } else { A(b: b) }
			        }
			        func __safeDI_make_aBuilder() -> Instantiator<A> {
			            Instantiator<A> {
			                __safeDI_aBuilder(aBuilder: __safeDI_make_aBuilder(), safeDIOverrides: safeDIOverrides.aBuilder)
			            }
			        }
			        let aBuilder = __safeDI_make_aBuilder()
			        return Screen(aBuilder: aBuilder)
			    }
			}
			#endif
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesNil_whenTypeInTreeOfLazilyInstantiatedPropertyPromotedForRequiredInstanceRequiresOnlyIfAvailableAliasOfOptionalInstance() async throws {
		// Settings requires `tracker: Tracker`, so the mock promotes `tracker: LazilyInstantiated<Tracker>`, whose tree
		// declares an `onlyIfAvailable` alias of `tracker: Tracker?`. The alias is `nil` while `tracker` is being built, so
		// Leaf's required receive of it is passed `nil`, as it is in production.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(home: Home, settings: Settings) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Instantiated let home: Home
				    @Instantiated let settings: Settings
				}
				""",
				"""
				@Instantiable
				public final class Home: Instantiable {
				    public init(tracker: LazilyInstantiated<Tracker>?) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Received(onlyIfAvailable: true) let tracker: LazilyInstantiated<Tracker>?
				}
				""",
				"""
				@Instantiable
				public final class Settings: Instantiable {
				    public init(tracker: Tracker) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Received let tracker: Tracker
				}
				""",
				"""
				@Instantiable
				public final class Tracker: Instantiable {
				    public init(inner: Inner) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Instantiated let inner: Inner
				}
				""",
				"""
				@Instantiable
				public final class Inner: Instantiable {
				    public init(myTracker: Tracker?, leaf: Leaf) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Received(fulfilledByDependencyNamed: "tracker", ofType: Tracker?.self, onlyIfAvailable: true) let myTracker: Tracker?
				    @Instantiated let leaf: Leaf
				}
				""",
				"""
				@Instantiable
				public final class Leaf: Instantiable {
				    public init(myTracker: Tracker?) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Received let myTracker: Tracker?
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"SafeDIMockConfiguration.swift": """
			// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
			// Any modifications made to this file will be overwritten on subsequent builds.
			// Please refrain from editing this file directly.

			#if DEBUG
			extension Inner {
			    /// Configuration for how this type is constructed within a mock tree.
			    struct SafeDIMockConfiguration {
			        init(
			            leaf: ((Tracker?) -> Leaf)? = nil,
			            _ safeDIBuilder: ((Tracker?, Leaf) -> Inner)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                leaf: leaf,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var leaf: ((Tracker?) -> Leaf)? { __safeDI_storage.leaf }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: ((Tracker?, Leaf) -> Inner)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                leaf: ((Tracker?) -> Leaf)?,
			                safeDIBuilder: ((Tracker?, Leaf) -> Inner)?
			            ) {
			                self.leaf = leaf
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let leaf: ((Tracker?) -> Leaf)?
			            let safeDIBuilder: ((Tracker?, Leaf) -> Inner)?
			        }
			    }
			}

			extension Tracker {
			    /// Configuration for how this type is constructed within a mock tree.
			    struct SafeDIMockConfiguration {
			        init(
			            inner: Inner.SafeDIMockConfiguration = .init(),
			            _ safeDIBuilder: ((Inner) -> Tracker)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                inner: inner,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var inner: Inner.SafeDIMockConfiguration { __safeDI_storage.inner }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: ((Inner) -> Tracker)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                inner: Inner.SafeDIMockConfiguration,
			                safeDIBuilder: ((Inner) -> Tracker)?
			            ) {
			                self.inner = inner
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let inner: Inner.SafeDIMockConfiguration
			            let safeDIBuilder: ((Inner) -> Tracker)?
			        }
			    }
			}
			#endif

			""",
			"Screen+SafeDIMock.swift": """
			// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
			// Any modifications made to this file will be overwritten on subsequent builds.
			// Please refrain from editing this file directly.

			#if DEBUG
			extension Screen {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            tracker: Tracker.SafeDIMockConfiguration = .init(),
			            home: ((LazilyInstantiated<Tracker>?) -> Home)? = nil,
			            settings: ((Tracker) -> Settings)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                tracker: tracker,
			                home: home,
			                settings: settings
			            )
			        }

			        var tracker: Tracker.SafeDIMockConfiguration { __safeDI_storage.tracker }
			        var home: ((LazilyInstantiated<Tracker>?) -> Home)? { __safeDI_storage.home }
			        var settings: ((Tracker) -> Settings)? { __safeDI_storage.settings }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                tracker: Tracker.SafeDIMockConfiguration,
			                home: ((LazilyInstantiated<Tracker>?) -> Home)?,
			                settings: ((Tracker) -> Settings)?
			            ) {
			                self.tracker = tracker
			                self.home = home
			                self.settings = settings
			            }

			            let tracker: Tracker.SafeDIMockConfiguration
			            let home: ((LazilyInstantiated<Tracker>?) -> Home)?
			            let settings: ((Tracker) -> Settings)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Screen {
			        func __safeDI_inner(safeDIOverrides: Inner.SafeDIMockConfiguration) -> Inner {
			            let myTracker: Tracker? = nil // Declared as Inner.myTracker
			            let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder(myTracker) } else { Leaf(myTracker: myTracker) }
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(myTracker, leaf) } else { Inner(myTracker: myTracker, leaf: leaf) }
			        }
			        func __safeDI_tracker(safeDIOverrides: Tracker.SafeDIMockConfiguration) -> Tracker {
			            let inner: Inner = __safeDI_inner(safeDIOverrides: safeDIOverrides.inner)
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(inner) } else { Tracker(inner: inner) }
			        }
			        let tracker = LazilyInstantiated<Tracker> {
			            __safeDI_tracker(safeDIOverrides: safeDIOverrides.tracker)
			        }
			        let home = if let safeDIBuilder = safeDIOverrides.home { safeDIBuilder(tracker) } else { Home(tracker: tracker) }
			        let settings = if let safeDIBuilder = safeDIOverrides.settings { safeDIBuilder(tracker.instance) } else { Settings(tracker: tracker.instance) }
			        return Screen(home: home, settings: settings)
			    }
			}
			#endif
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesNil_whenTypeInTreeOfPromotedLazilyInstantiatedPropertyRequiresOnlyIfAvailableAliasOfOptionalInstance() async throws {
		// Home requires `tracker: LazilyInstantiated<Tracker>`, which the mock promotes, and nothing receives the instance.
		// The wrapper's tree declares an `onlyIfAvailable` alias of `tracker: Tracker?`, which is `nil` while `tracker` is
		// being built, so Leaf's required receive of it is passed `nil`, as it is in production.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(home: Home) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Instantiated let home: Home
				}
				""",
				"""
				@Instantiable
				public final class Home: Instantiable {
				    public init(tracker: LazilyInstantiated<Tracker>) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Received let tracker: LazilyInstantiated<Tracker>
				}
				""",
				"""
				@Instantiable
				public final class Tracker: Instantiable {
				    public init(inner: Inner) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Instantiated let inner: Inner
				}
				""",
				"""
				@Instantiable
				public final class Inner: Instantiable {
				    public init(myTracker: Tracker?, leaf: Leaf) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Received(fulfilledByDependencyNamed: "tracker", ofType: Tracker?.self, onlyIfAvailable: true) let myTracker: Tracker?
				    @Instantiated let leaf: Leaf
				}
				""",
				"""
				@Instantiable
				public final class Leaf: Instantiable {
				    public init(myTracker: Tracker?) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Received let myTracker: Tracker?
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"SafeDIMockConfiguration.swift": """
			// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
			// Any modifications made to this file will be overwritten on subsequent builds.
			// Please refrain from editing this file directly.

			#if DEBUG
			extension Inner {
			    /// Configuration for how this type is constructed within a mock tree.
			    struct SafeDIMockConfiguration {
			        init(
			            leaf: ((Tracker?) -> Leaf)? = nil,
			            _ safeDIBuilder: ((Tracker?, Leaf) -> Inner)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                leaf: leaf,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var leaf: ((Tracker?) -> Leaf)? { __safeDI_storage.leaf }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: ((Tracker?, Leaf) -> Inner)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                leaf: ((Tracker?) -> Leaf)?,
			                safeDIBuilder: ((Tracker?, Leaf) -> Inner)?
			            ) {
			                self.leaf = leaf
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let leaf: ((Tracker?) -> Leaf)?
			            let safeDIBuilder: ((Tracker?, Leaf) -> Inner)?
			        }
			    }
			}

			extension Tracker {
			    /// Configuration for how this type is constructed within a mock tree.
			    struct SafeDIMockConfiguration {
			        init(
			            inner: Inner.SafeDIMockConfiguration = .init(),
			            _ safeDIBuilder: ((Inner) -> Tracker)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                inner: inner,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var inner: Inner.SafeDIMockConfiguration { __safeDI_storage.inner }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: ((Inner) -> Tracker)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                inner: Inner.SafeDIMockConfiguration,
			                safeDIBuilder: ((Inner) -> Tracker)?
			            ) {
			                self.inner = inner
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let inner: Inner.SafeDIMockConfiguration
			            let safeDIBuilder: ((Inner) -> Tracker)?
			        }
			    }
			}
			#endif

			""",
			"Screen+SafeDIMock.swift": """
			// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
			// Any modifications made to this file will be overwritten on subsequent builds.
			// Please refrain from editing this file directly.

			#if DEBUG
			extension Screen {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            tracker: Tracker.SafeDIMockConfiguration = .init(),
			            home: ((LazilyInstantiated<Tracker>) -> Home)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                tracker: tracker,
			                home: home
			            )
			        }

			        var tracker: Tracker.SafeDIMockConfiguration { __safeDI_storage.tracker }
			        var home: ((LazilyInstantiated<Tracker>) -> Home)? { __safeDI_storage.home }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                tracker: Tracker.SafeDIMockConfiguration,
			                home: ((LazilyInstantiated<Tracker>) -> Home)?
			            ) {
			                self.tracker = tracker
			                self.home = home
			            }

			            let tracker: Tracker.SafeDIMockConfiguration
			            let home: ((LazilyInstantiated<Tracker>) -> Home)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Screen {
			        func __safeDI_inner(safeDIOverrides: Inner.SafeDIMockConfiguration) -> Inner {
			            let myTracker: Tracker? = nil // Declared as Inner.myTracker
			            let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder(myTracker) } else { Leaf(myTracker: myTracker) }
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(myTracker, leaf) } else { Inner(myTracker: myTracker, leaf: leaf) }
			        }
			        func __safeDI_tracker(safeDIOverrides: Tracker.SafeDIMockConfiguration) -> Tracker {
			            let inner: Inner = __safeDI_inner(safeDIOverrides: safeDIOverrides.inner)
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(inner) } else { Tracker(inner: inner) }
			        }
			        let tracker = LazilyInstantiated<Tracker> {
			            __safeDI_tracker(safeDIOverrides: safeDIOverrides.tracker)
			        }
			        let home = if let safeDIBuilder = safeDIOverrides.home { safeDIBuilder(tracker) } else { Home(tracker: tracker) }
			        return Screen(home: home)
			    }
			}
			#endif
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesNil_whenTypeInTreeOfMockedTypesLazilyInstantiatedPropertyRequiresOnlyIfAvailableAliasOfOptionalInstance() async throws {
		// The mocked type declares `tracker: LazilyInstantiated<Tracker>` itself; its tree's alias of `tracker: Tracker?` is
		// `nil` while `tracker` is being built, as in the tests above.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(tracker: LazilyInstantiated<Tracker>) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Instantiated let tracker: LazilyInstantiated<Tracker>
				}
				""",
				"""
				@Instantiable
				public final class Tracker: Instantiable {
				    public init(inner: Inner) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Instantiated let inner: Inner
				}
				""",
				"""
				@Instantiable
				public final class Inner: Instantiable {
				    public init(myTracker: Tracker?, leaf: Leaf) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Received(fulfilledByDependencyNamed: "tracker", ofType: Tracker?.self, onlyIfAvailable: true) let myTracker: Tracker?
				    @Instantiated let leaf: Leaf
				}
				""",
				"""
				@Instantiable
				public final class Leaf: Instantiable {
				    public init(myTracker: Tracker?) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Received let myTracker: Tracker?
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"SafeDIMockConfiguration.swift": """
			// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
			// Any modifications made to this file will be overwritten on subsequent builds.
			// Please refrain from editing this file directly.

			#if DEBUG
			extension Inner {
			    /// Configuration for how this type is constructed within a mock tree.
			    struct SafeDIMockConfiguration {
			        init(
			            leaf: ((Tracker?) -> Leaf)? = nil,
			            _ safeDIBuilder: ((Tracker?, Leaf) -> Inner)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                leaf: leaf,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var leaf: ((Tracker?) -> Leaf)? { __safeDI_storage.leaf }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: ((Tracker?, Leaf) -> Inner)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                leaf: ((Tracker?) -> Leaf)?,
			                safeDIBuilder: ((Tracker?, Leaf) -> Inner)?
			            ) {
			                self.leaf = leaf
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let leaf: ((Tracker?) -> Leaf)?
			            let safeDIBuilder: ((Tracker?, Leaf) -> Inner)?
			        }
			    }
			}

			extension Tracker {
			    /// Configuration for how this type is constructed within a mock tree.
			    struct SafeDIMockConfiguration {
			        init(
			            inner: Inner.SafeDIMockConfiguration = .init(),
			            _ safeDIBuilder: ((Inner) -> Tracker)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                inner: inner,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var inner: Inner.SafeDIMockConfiguration { __safeDI_storage.inner }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: ((Inner) -> Tracker)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                inner: Inner.SafeDIMockConfiguration,
			                safeDIBuilder: ((Inner) -> Tracker)?
			            ) {
			                self.inner = inner
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let inner: Inner.SafeDIMockConfiguration
			            let safeDIBuilder: ((Inner) -> Tracker)?
			        }
			    }
			}
			#endif

			""",
			"Screen+SafeDIMock.swift": """
			// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
			// Any modifications made to this file will be overwritten on subsequent builds.
			// Please refrain from editing this file directly.

			#if DEBUG
			extension Screen {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            tracker: Tracker.SafeDIMockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                tracker: tracker
			            )
			        }

			        var tracker: Tracker.SafeDIMockConfiguration { __safeDI_storage.tracker }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                tracker: Tracker.SafeDIMockConfiguration
			            ) {
			                self.tracker = tracker
			            }

			            let tracker: Tracker.SafeDIMockConfiguration
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Screen {
			        func __safeDI_inner(safeDIOverrides: Inner.SafeDIMockConfiguration) -> Inner {
			            let myTracker: Tracker? = nil // Declared as Inner.myTracker
			            let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder(myTracker) } else { Leaf(myTracker: myTracker) }
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(myTracker, leaf) } else { Inner(myTracker: myTracker, leaf: leaf) }
			        }
			        func __safeDI_tracker(safeDIOverrides: Tracker.SafeDIMockConfiguration) -> Tracker {
			            let inner: Inner = __safeDI_inner(safeDIOverrides: safeDIOverrides.inner)
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(inner) } else { Tracker(inner: inner) }
			        }
			        let tracker = LazilyInstantiated<Tracker> {
			            __safeDI_tracker(safeDIOverrides: safeDIOverrides.tracker)
			        }
			        return Screen(tracker: tracker)
			    }
			}
			#endif
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesNil_whenTypeInTreeOfPromotedTypesLazilyInstantiatedPropertyRequiresOnlyIfAvailableAliasOfOptionalInstanceThatMockIsAlsoPassed() async throws {
		// The mock promotes A, whose own `tracker: LazilyInstantiated<Tracker>` has a tree that declares an `onlyIfAvailable`
		// alias of `tracker: Tracker?`. The mock is also passed a `tracker: Tracker?` for Other, but inside A the label names
		// A's dependency, still being built, so the alias is `nil` and Leaf's required receive of it is passed `nil`.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(home: Home, other: Other) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Instantiated let home: Home
				    @Instantiated let other: Other
				}
				""",
				"""
				@Instantiable
				public final class Home: Instantiable {
				    public init(a: A) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Received let a: A
				}
				""",
				"""
				@Instantiable
				public final class Other: Instantiable {
				    public init(tracker: Tracker?) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Received(onlyIfAvailable: true) let tracker: Tracker?
				}
				""",
				"""
				@Instantiable
				public final class A: Instantiable {
				    public init(tracker: LazilyInstantiated<Tracker>) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Instantiated let tracker: LazilyInstantiated<Tracker>
				}
				""",
				"""
				@Instantiable
				public final class Tracker: Instantiable {
				    public init(inner: Inner) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Instantiated let inner: Inner
				}
				""",
				"""
				@Instantiable
				public final class Inner: Instantiable {
				    public init(myTracker: Tracker?, leaf: Leaf) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Received(fulfilledByDependencyNamed: "tracker", ofType: Tracker?.self, onlyIfAvailable: true) let myTracker: Tracker?
				    @Instantiated let leaf: Leaf
				}
				""",
				"""
				@Instantiable
				public final class Leaf: Instantiable {
				    public init(myTracker: Tracker?) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Received let myTracker: Tracker?
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"SafeDIMockConfiguration.swift": """
			// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
			// Any modifications made to this file will be overwritten on subsequent builds.
			// Please refrain from editing this file directly.

			#if DEBUG
			extension Inner {
			    /// Configuration for how this type is constructed within a mock tree.
			    struct SafeDIMockConfiguration {
			        init(
			            leaf: ((Tracker?) -> Leaf)? = nil,
			            _ safeDIBuilder: ((Tracker?, Leaf) -> Inner)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                leaf: leaf,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var leaf: ((Tracker?) -> Leaf)? { __safeDI_storage.leaf }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: ((Tracker?, Leaf) -> Inner)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                leaf: ((Tracker?) -> Leaf)?,
			                safeDIBuilder: ((Tracker?, Leaf) -> Inner)?
			            ) {
			                self.leaf = leaf
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let leaf: ((Tracker?) -> Leaf)?
			            let safeDIBuilder: ((Tracker?, Leaf) -> Inner)?
			        }
			    }
			}

			extension Tracker {
			    /// Configuration for how this type is constructed within a mock tree.
			    struct SafeDIMockConfiguration {
			        init(
			            inner: Inner.SafeDIMockConfiguration = .init(),
			            _ safeDIBuilder: ((Inner) -> Tracker)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                inner: inner,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var inner: Inner.SafeDIMockConfiguration { __safeDI_storage.inner }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: ((Inner) -> Tracker)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                inner: Inner.SafeDIMockConfiguration,
			                safeDIBuilder: ((Inner) -> Tracker)?
			            ) {
			                self.inner = inner
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let inner: Inner.SafeDIMockConfiguration
			            let safeDIBuilder: ((Inner) -> Tracker)?
			        }
			    }
			}

			extension A {
			    /// Configuration for how this type is constructed within a mock tree.
			    struct SafeDIMockConfiguration {
			        init(
			            tracker: Tracker.SafeDIMockConfiguration = .init(),
			            _ safeDIBuilder: ((LazilyInstantiated<Tracker>) -> A)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                tracker: tracker,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var tracker: Tracker.SafeDIMockConfiguration { __safeDI_storage.tracker }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: ((LazilyInstantiated<Tracker>) -> A)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                tracker: Tracker.SafeDIMockConfiguration,
			                safeDIBuilder: ((LazilyInstantiated<Tracker>) -> A)?
			            ) {
			                self.tracker = tracker
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let tracker: Tracker.SafeDIMockConfiguration
			            let safeDIBuilder: ((LazilyInstantiated<Tracker>) -> A)?
			        }
			    }
			}
			#endif

			""",
			"Screen+SafeDIMock.swift": """
			// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
			// Any modifications made to this file will be overwritten on subsequent builds.
			// Please refrain from editing this file directly.

			#if DEBUG
			extension Screen {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            a: A.SafeDIMockConfiguration = .init(),
			            home: ((A) -> Home)? = nil,
			            other: ((Tracker?) -> Other)? = nil,
			            tracker: Tracker? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                a: a,
			                home: home,
			                other: other
			            )
			            self.tracker = tracker
			        }

			        var a: A.SafeDIMockConfiguration { __safeDI_storage.a }
			        var home: ((A) -> Home)? { __safeDI_storage.home }
			        var other: ((Tracker?) -> Other)? { __safeDI_storage.other }
			        let tracker: Tracker?

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                a: A.SafeDIMockConfiguration,
			                home: ((A) -> Home)?,
			                other: ((Tracker?) -> Other)?
			            ) {
			                self.a = a
			                self.home = home
			                self.other = other
			            }

			            let a: A.SafeDIMockConfiguration
			            let home: ((A) -> Home)?
			            let other: ((Tracker?) -> Other)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Screen {
			        let tracker: Tracker? = safeDIOverrides.tracker
			        func __safeDI_tracker(safeDIOverrides: Tracker.SafeDIMockConfiguration) -> Tracker {
			            let inner: Inner = __safeDI_inner(safeDIOverrides: safeDIOverrides.inner)
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(inner) } else { Tracker(inner: inner) }
			        }
			        func __safeDI_inner(safeDIOverrides: Inner.SafeDIMockConfiguration) -> Inner {
			            let myTracker: Tracker? = nil // Declared as Inner.myTracker
			            let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder(myTracker) } else { Leaf(myTracker: myTracker) }
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(myTracker, leaf) } else { Inner(myTracker: myTracker, leaf: leaf) }
			        }
			        func __safeDI_a(safeDIOverrides: A.SafeDIMockConfiguration) -> A {
			            let tracker = LazilyInstantiated<Tracker> {
			                __safeDI_tracker(safeDIOverrides: safeDIOverrides.tracker)
			            }
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(tracker) } else { A(tracker: tracker) }
			        }
			        let a: A = __safeDI_a(safeDIOverrides: safeDIOverrides.a)
			        let home = if let safeDIBuilder = safeDIOverrides.home { safeDIBuilder(a) } else { Home(a: a) }
			        let other = if let safeDIBuilder = safeDIOverrides.other { safeDIBuilder(tracker) } else { Other(tracker: tracker) }
			        return Screen(home: home, other: other)
			    }
			}
			#endif
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesNil_whenTypeInTreeOfPromotedTypesPropertyRequiresOnlyIfAvailableAliasOfItsOptionalFormThatMockIsAlsoPassed() async throws {
		// The constant twin of the test above: the alias of `tracker: Tracker?` is `nil` inside the tree that builds
		// `tracker: Tracker`, whatever the mock is passed for Other.
		let output = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable(generateMock: true)
				public final class Screen: Instantiable {
				    public init(home: Home, other: Other) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Instantiated let home: Home
				    @Instantiated let other: Other
				}
				""",
				"""
				@Instantiable
				public final class Home: Instantiable {
				    public init(a: A) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Received let a: A
				}
				""",
				"""
				@Instantiable
				public final class Other: Instantiable {
				    public init(tracker: Tracker?) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Received(onlyIfAvailable: true) let tracker: Tracker?
				}
				""",
				"""
				@Instantiable
				public final class A: Instantiable {
				    public init(tracker: Tracker) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Instantiated let tracker: Tracker
				}
				""",
				"""
				@Instantiable
				public final class Tracker: Instantiable {
				    public init(inner: Inner) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Instantiated let inner: Inner
				}
				""",
				"""
				@Instantiable
				public final class Inner: Instantiable {
				    public init(myTracker: Tracker?, leaf: Leaf) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Received(fulfilledByDependencyNamed: "tracker", ofType: Tracker?.self, onlyIfAvailable: true) let myTracker: Tracker?
				    @Instantiated let leaf: Leaf
				}
				""",
				"""
				@Instantiable
				public final class Leaf: Instantiable {
				    public init(myTracker: Tracker?) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Received let myTracker: Tracker?
				}
				""",
			],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
		)

		#expect(output.generatedFiles == [
			"SafeDIMockConfiguration.swift": """
			// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
			// Any modifications made to this file will be overwritten on subsequent builds.
			// Please refrain from editing this file directly.

			#if DEBUG
			extension Inner {
			    /// Configuration for how this type is constructed within a mock tree.
			    struct SafeDIMockConfiguration {
			        init(
			            leaf: ((Tracker?) -> Leaf)? = nil,
			            _ safeDIBuilder: ((Tracker?, Leaf) -> Inner)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                leaf: leaf,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var leaf: ((Tracker?) -> Leaf)? { __safeDI_storage.leaf }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: ((Tracker?, Leaf) -> Inner)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                leaf: ((Tracker?) -> Leaf)?,
			                safeDIBuilder: ((Tracker?, Leaf) -> Inner)?
			            ) {
			                self.leaf = leaf
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let leaf: ((Tracker?) -> Leaf)?
			            let safeDIBuilder: ((Tracker?, Leaf) -> Inner)?
			        }
			    }
			}

			extension Tracker {
			    /// Configuration for how this type is constructed within a mock tree.
			    struct SafeDIMockConfiguration {
			        init(
			            inner: Inner.SafeDIMockConfiguration = .init(),
			            _ safeDIBuilder: ((Inner) -> Tracker)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                inner: inner,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var inner: Inner.SafeDIMockConfiguration { __safeDI_storage.inner }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: ((Inner) -> Tracker)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                inner: Inner.SafeDIMockConfiguration,
			                safeDIBuilder: ((Inner) -> Tracker)?
			            ) {
			                self.inner = inner
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let inner: Inner.SafeDIMockConfiguration
			            let safeDIBuilder: ((Inner) -> Tracker)?
			        }
			    }
			}

			extension A {
			    /// Configuration for how this type is constructed within a mock tree.
			    struct SafeDIMockConfiguration {
			        init(
			            tracker: Tracker.SafeDIMockConfiguration = .init(),
			            _ safeDIBuilder: ((Tracker) -> A)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                tracker: tracker,
			                safeDIBuilder: safeDIBuilder
			            )
			        }

			        var tracker: Tracker.SafeDIMockConfiguration { __safeDI_storage.tracker }
			        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
			        var safeDIBuilder: ((Tracker) -> A)? { __safeDI_storage.safeDIBuilder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                tracker: Tracker.SafeDIMockConfiguration,
			                safeDIBuilder: ((Tracker) -> A)?
			            ) {
			                self.tracker = tracker
			                self.safeDIBuilder = safeDIBuilder
			            }

			            let tracker: Tracker.SafeDIMockConfiguration
			            let safeDIBuilder: ((Tracker) -> A)?
			        }
			    }
			}
			#endif

			""",
			"Screen+SafeDIMock.swift": """
			// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
			// Any modifications made to this file will be overwritten on subsequent builds.
			// Please refrain from editing this file directly.

			#if DEBUG
			extension Screen {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            a: A.SafeDIMockConfiguration = .init(),
			            home: ((A) -> Home)? = nil,
			            other: ((Tracker?) -> Other)? = nil,
			            tracker: Tracker? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                a: a,
			                home: home,
			                other: other
			            )
			            self.tracker = tracker
			        }

			        var a: A.SafeDIMockConfiguration { __safeDI_storage.a }
			        var home: ((A) -> Home)? { __safeDI_storage.home }
			        var other: ((Tracker?) -> Other)? { __safeDI_storage.other }
			        let tracker: Tracker?

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                a: A.SafeDIMockConfiguration,
			                home: ((A) -> Home)?,
			                other: ((Tracker?) -> Other)?
			            ) {
			                self.a = a
			                self.home = home
			                self.other = other
			            }

			            let a: A.SafeDIMockConfiguration
			            let home: ((A) -> Home)?
			            let other: ((Tracker?) -> Other)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Screen {
			        let tracker: Tracker? = safeDIOverrides.tracker
			        func __safeDI_tracker(safeDIOverrides: Tracker.SafeDIMockConfiguration) -> Tracker {
			            let inner: Inner = __safeDI_inner(safeDIOverrides: safeDIOverrides.inner)
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(inner) } else { Tracker(inner: inner) }
			        }
			        func __safeDI_inner(safeDIOverrides: Inner.SafeDIMockConfiguration) -> Inner {
			            let myTracker: Tracker? = nil // Declared as Inner.myTracker
			            let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder(myTracker) } else { Leaf(myTracker: myTracker) }
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(myTracker, leaf) } else { Inner(myTracker: myTracker, leaf: leaf) }
			        }
			        func __safeDI_a(safeDIOverrides: A.SafeDIMockConfiguration) -> A {
			            let tracker: Tracker = __safeDI_tracker(safeDIOverrides: safeDIOverrides.tracker)
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(tracker) } else { A(tracker: tracker) }
			        }
			        let a: A = __safeDI_a(safeDIOverrides: safeDIOverrides.a)
			        let home = if let safeDIBuilder = safeDIOverrides.home { safeDIBuilder(a) } else { Home(a: a) }
			        let other = if let safeDIBuilder = safeDIOverrides.other { safeDIBuilder(tracker) } else { Other(tracker: tracker) }
			        return Screen(home: home, other: other)
			    }
			}
			#endif
			""",
		])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_throwsErrorAtDeclaration_whenGeneratedMockRootDeclaresErasedInstantiatorWithIncorrectFirstGeneric() async {
		// Parent is not a root, so only its generated mock builds `childBuilder`.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Parent.swift"]):7:5: error: The first generic argument of `childBuilder: ErasedInstantiator<Int, AnyChild>` on `Parent` must be the @Forwarded properties of `Child`, which it builds. Declare it as `ErasedInstantiator<String, AnyChild>`.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public final class Parent: Instantiable {
					    public init(childBuilder: ErasedInstantiator<Int, AnyChild>) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated(fulfilledByType: "Child", erasedToConcreteExistential: true) let childBuilder: ErasedInstantiator<Int, AnyChild>
					}
					""",
					"""
					public final class AnyChild {
					    public init(_ child: Child) {}
					}

					@Instantiable
					public final class Child: Instantiable {
					    public init(name: String) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Forwarded let name: String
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
	mutating func mock_throwsErrorAtDeclaration_whenTypeBelowAdditionalMockRootDeclaresErasedInstantiatorWithIncorrectFirstGeneric() async {
		// Screen's mock exists only because it is listed in additionalMocksToGenerate, and only that mock builds Header.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["Header.swift"]):7:5: error: The first generic argument of `titleBuilder: SendableErasedInstantiator<String, AnyTitle>` on `Header` must be the @Forwarded properties of `Title`, which it builds. Declare it as `SendableErasedInstantiator<(subtitle: String, text: String), AnyTitle>`.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					#SafeDIConfiguration(additionalMocksToGenerate: ["Screen"])
					""",
					"""
					@Instantiable
					public final class Screen: Instantiable {
					    public init(header: Header) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated let header: Header
					}
					""",
					"""
					@Instantiable
					public final class Header: Instantiable {
					    public init(titleBuilder: SendableErasedInstantiator<String, AnyTitle>) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Instantiated(fulfilledByType: "Title", erasedToConcreteExistential: true) let titleBuilder: SendableErasedInstantiator<String, AnyTitle>
					}
					""",
					"""
					public final class AnyTitle: Sendable {
					    public init(_ title: Title) {}
					}

					@Instantiable
					public final class Title: Instantiable, Sendable {
					    public init(text: String, subtitle: String) {
					        fatalError("SafeDI doesn't inspect the initializer body")
					    }

					    @Forwarded let text: String
					    @Forwarded let subtitle: String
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
	mutating func mock_throwsError_whenReceiverRequiresOnlyIfAvailableAliasOfOptionalFormOfSiblingThatReceivesTheReceiversAncestorAndMockRootPromotesTheAliasProperty() async {
		// Parent.mock() builds `b`, `x`, and the promoted `y: X`. D requires C's `onlyIfAvailable` alias `y` of `x: X?`, so
		// where `x` cannot be built before `b` (X requires `b`), D is handed the promoted `y`, which must then be built
		// before `b`; but it requires `b`. Parent is not a root, so only the mock tree is validated.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["D.swift"]):4:5: error: Dependency cycle: @Instantiated `x: X` -> @Received `b: B` -> @Received `x: X?` -> @Received `x: X`. `x: X` is received while it is still being instantiated. `y: X?` renames `x: X?` only if available, so a type that receives `y` without `onlyIfAvailable` must be built after `x: X?`. Receive `y` with `@Received(onlyIfAvailable: true)` to be passed `nil` where `x: X?` cannot be built first.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public final class Parent: Instantiable {
					    public init(b: B, x: X, y: X) { self.b = b; self.x = x; self.y = y }
					    @Instantiated let b: B
					    @Instantiated let x: X
					    @Received let y: X
					}
					""",
					"""
					@Instantiable
					public final class X: Instantiable {
					    public init(b: B) { self.b = b }
					    @Received let b: B
					}
					""",
					"""
					@Instantiable
					public final class B: Instantiable {
					    public init(c: C) { self.c = c }
					    @Instantiated let c: C
					}
					""",
					"""
					@Instantiable
					public final class C: Instantiable {
					    public init(y: X?, d: D) { self.y = y; self.d = d }
					    @Received(fulfilledByDependencyNamed: "x", ofType: X?.self, onlyIfAvailable: true) let y: X?
					    @Instantiated let d: D
					}
					""",
					"""
					@Instantiable
					public final class D: Instantiable {
					    public init(y: X?) { self.y = y }
					    @Received let y: X?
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
	mutating func mock_throwsError_whenReceiverRequiresOnlyIfAvailableAliasOfOnlyIfAvailableAliasOfOptionalFormOfSiblingThatReceivesTheReceiversAncestorAndMockRootPromotesTheSecondAliasProperty() async {
		// Parent.mock() builds `b`, `x`, and the promoted `z: X`. D requires E's `onlyIfAvailable` alias `z` of C's
		// `onlyIfAvailable` alias `y` of `x: X?`, so `x` must be built before `b`; but X requires `b`.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["D.swift"]):4:5: error: Dependency cycle: @Instantiated `x: X` -> @Received `b: B` -> @Received `x: X?` -> @Received `x: X`. `x: X` is received while it is still being instantiated. `y: X?` renames `x: X?` only if available, so a type that receives `y` without `onlyIfAvailable` must be built after `x: X?`. Receive `y` with `@Received(onlyIfAvailable: true)` to be passed `nil` where `x: X?` cannot be built first. `z: X?` renames `y: X?` only if available, so a type that receives `z` without `onlyIfAvailable` must be built after `y: X?`. Receive `z` with `@Received(onlyIfAvailable: true)` to be passed `nil` where `y: X?` cannot be built first.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public final class Parent: Instantiable {
					    public init(b: B, x: X, z: X) { self.b = b; self.x = x; self.z = z }
					    @Instantiated let b: B
					    @Instantiated let x: X
					    @Received let z: X
					}
					""",
					"""
					@Instantiable
					public final class X: Instantiable {
					    public init(b: B) { self.b = b }
					    @Received let b: B
					}
					""",
					"""
					@Instantiable
					public final class B: Instantiable {
					    public init(c: C) { self.c = c }
					    @Instantiated let c: C
					}
					""",
					"""
					@Instantiable
					public final class C: Instantiable {
					    public init(y: X?, e: E) { self.y = y; self.e = e }
					    @Received(fulfilledByDependencyNamed: "x", ofType: X?.self, onlyIfAvailable: true) let y: X?
					    @Instantiated let e: E
					}
					""",
					"""
					@Instantiable
					public final class E: Instantiable {
					    public init(z: X?, d: D) { self.z = z; self.d = d }
					    @Received(fulfilledByDependencyNamed: "y", ofType: X?.self, onlyIfAvailable: true) let z: X?
					    @Instantiated let d: D
					}
					""",
					"""
					@Instantiable
					public final class D: Instantiable {
					    public init(z: X?) { self.z = z }
					    @Received let z: X?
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
	mutating func mock_throwsError_whenReceiverRequiresOnlyIfAvailableAliasOfOptionalFormOfSiblingThatReceivesTheReceiversAncestorAndMockRootDeclaresTheAliasPropertyAsRequiredAliasOfTheSibling() async {
		// Parent.mock() builds `b` and `x` and assigns `y: X` from `x`. D requires C's `onlyIfAvailable` alias `y` of
		// `x: X?`, so where `x` cannot be built before `b` (X requires `b`), D is handed Parent's `y`, which must then be
		// built before `b`; but it is assigned from `x`.
		await assertThrowsError(
			diagnostics: { fixtures in
				"""
				\(fixtures["X.swift"]):4:5: error: Dependency cycle: @Instantiated `b: B` -> @Received `x: X?` -> @Received `b: B`. `b: B` is received while it is still being instantiated. Remove this @Received property, or receive it with `onlyIfAvailable: true` and an optional type so that it is not required.
				"""
			},
		) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public final class Parent: Instantiable {
					    public init(b: B, x: X, y: X) { self.b = b; self.x = x; self.y = y }
					    @Instantiated let b: B
					    @Instantiated let x: X
					    @Received(fulfilledByDependencyNamed: "x", ofType: X.self) let y: X
					}
					""",
					"""
					@Instantiable
					public final class X: Instantiable {
					    public init(b: B) { self.b = b }
					    @Received let b: B
					}
					""",
					"""
					@Instantiable
					public final class B: Instantiable {
					    public init(c: C) { self.c = c }
					    @Instantiated let c: C
					}
					""",
					"""
					@Instantiable
					public final class C: Instantiable {
					    public init(y: X?, d: D) { self.y = y; self.d = d }
					    @Received(fulfilledByDependencyNamed: "x", ofType: X?.self, onlyIfAvailable: true) let y: X?
					    @Instantiated let d: D
					}
					""",
					"""
					@Instantiable
					public final class D: Instantiable {
					    public init(y: X?) { self.y = y }
					    @Received let y: X?
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
	}

	// MARK: Private

	private var filesToDelete = [URL]()
}
