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

/// An internal mock root whose world holds an actor, laid out from the node records of its world
/// (`NodeRecords+MockConstruction.swift`). An actor is a node as any other: its override takes each argument `sending`,
/// and what it is sent is built by functions that are each handed their configuration, so none captures `mock()`'s
/// overrides, which the walk keeps its functions from doing by reading them into a local before each.
/// A wrapper the actor builds is sent with its closure, so the override of each is read into a local before it, which
/// the closure captures and hands the wrapper's function.
struct SafeDIToolNodeRecordsMockActorTests: ~Copyable {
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
	mutating func mock_capturesItsSendableConfiguration_whenActorIsHandedTypeTakingSendableAutoclosureDefault() async throws {
		// `Root`'s `Worker`, an actor, is handed `Leaf`, whose configuration takes the `Sendable` form beneath the actor, so the
		// `@Sendable` `@autoclosure` of its field captures the configuration its function is handed, read once where `Leaf` is
		// built, as the walk reads it of the local it binds the actor's overrides into.
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public actor Root: Instantiable {
					    public init(worker: Worker) {
					        self.worker = worker
					    }

					    @Instantiated let worker: Worker
					}
					""",
					"""
					@Instantiable
					public actor Worker: Instantiable {
					    public init(leaf: Leaf) {
					        self.leaf = leaf
					    }

					    @Instantiated let leaf: Leaf
					}
					""",
					"""
					@Instantiable
					public final class Leaf: Instantiable, Sendable {
					    public init(tag: @autoclosure @escaping @Sendable () -> String = "tag") {
					        self.tag = tag
					    }

					    let tag: @Sendable () -> String
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}

		#expect(reports.filter { $0.isMockRoot && $0.root == "Root" }.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            worker: Worker.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                worker: worker
		            )
		        }

		        var worker: Worker.SafeDIMockConfiguration { __safeDI_storage.worker }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                worker: Worker.SafeDIMockConfiguration
		            ) {
		                self.worker = worker
		            }

		            let worker: Worker.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_leaf(safeDIOverrides: Leaf.SafeDIMockConfiguration) -> Leaf {
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.tag()) } else { Leaf(tag: safeDIOverrides.tag()) }
		        }
		        func __safeDI_worker(safeDIOverrides: Worker.SafeDIMockConfiguration) -> Worker {
		            let leaf: Leaf = __safeDI_leaf(safeDIOverrides: safeDIOverrides.leaf)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(leaf) } else { Worker(leaf: leaf) }
		        }
		        let worker: Worker = __safeDI_worker(safeDIOverrides: safeDIOverrides.worker)
		        return Root(worker: worker)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Root+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsEachFunctionItsConfiguration_whenRootBuildsActorWithConfiguredAndLeafArguments() async throws {
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: Self.fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}

		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true, true])
		// The actor's function and its argument's are each declared once, for the constant and the `Instantiator` alike, and
		// no function reads `mock()`'s own overrides: `safeDIOverrides` inside one is its own argument.
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            counter: (() -> Counter)? = nil,
		            store: Store.SafeDIMockConfiguration = .init(),
		            storeBuilder: Store.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                counter: counter,
		                store: store,
		                storeBuilder: storeBuilder
		            )
		        }

		        var counter: (() -> Counter)? { __safeDI_storage.counter }
		        var store: Store.SafeDIMockConfiguration { __safeDI_storage.store }
		        var storeBuilder: Store.SafeDIMockConfiguration { __safeDI_storage.storeBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                counter: (() -> Counter)?,
		                store: Store.SafeDIMockConfiguration,
		                storeBuilder: Store.SafeDIMockConfiguration
		            ) {
		                self.counter = counter
		                self.store = store
		                self.storeBuilder = storeBuilder
		            }

		            let counter: (() -> Counter)?
		            let store: Store.SafeDIMockConfiguration
		            let storeBuilder: Store.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let counter = if let safeDIBuilder = safeDIOverrides.counter { safeDIBuilder() } else { Counter() }
		        func __safeDI_store(safeDIOverrides: Store.SafeDIMockConfiguration) -> Store {
		            let worker: Worker = Worker.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.worker)
		            let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(worker, leaf, counter) } else { Store(worker: worker, leaf: leaf, counter: counter) }
		        }
		        let store: Store = __safeDI_store(safeDIOverrides: safeDIOverrides.store)
		        let storeBuilder = Instantiator<Store> {
		            __safeDI_store(safeDIOverrides: safeDIOverrides.storeBuilder)
		        }
		        return Root(store: store, counter: counter, storeBuilder: storeBuilder)
		    }
		}
		#endif

		#if DEBUG
		extension Worker {
		    static func __safeDI_mockBuilder(safeDIOverrides: Worker.SafeDIMockConfiguration) -> Worker {
		        let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(leaf) } else { Worker(leaf: leaf) }
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Root+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsArgumentsFunctionItsConfiguration_whenMockedTypeIsActor() async throws {
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: Self.fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}

		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true, true])
		#expect(output.mockFiles["Store+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Store {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            worker: Worker.SafeDIMockConfiguration = .init(),
		            leaf: (@Sendable () -> Leaf)? = nil,
		            counter: (@Sendable () -> Counter)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                worker: worker,
		                leaf: leaf,
		                counter: counter
		            )
		        }

		        var worker: Worker.SafeDIMockConfiguration { __safeDI_storage.worker }
		        var leaf: (@Sendable () -> Leaf)? { __safeDI_storage.leaf }
		        var counter: (@Sendable () -> Counter)? { __safeDI_storage.counter }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                worker: Worker.SafeDIMockConfiguration,
		                leaf: (@Sendable () -> Leaf)?,
		                counter: (@Sendable () -> Counter)?
		            ) {
		                self.worker = worker
		                self.leaf = leaf
		                self.counter = counter
		            }

		            let worker: Worker.SafeDIMockConfiguration
		            let leaf: (@Sendable () -> Leaf)?
		            let counter: (@Sendable () -> Counter)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Store {
		        func __safeDI_worker(safeDIOverrides: Worker.SafeDIMockConfiguration) -> Worker {
		            let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(leaf) } else { Worker(leaf: leaf) }
		        }
		        let worker: Worker = __safeDI_worker(safeDIOverrides: safeDIOverrides.worker)
		        let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		        let counter = if let safeDIBuilder = safeDIOverrides.counter { safeDIBuilder() } else { Counter() }
		        return Store(worker: worker, leaf: leaf, counter: counter)
		    }
		}
		#endif

		#if DEBUG
		extension Store {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            worker: Worker.SafeDIMockConfiguration = .init(),
		            leaf: (@Sendable () -> Leaf)? = nil,
		            _ safeDIBuilder: ((sending Worker, sending Leaf, sending Counter) -> Store)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                worker: worker,
		                leaf: leaf,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var worker: Worker.SafeDIMockConfiguration { __safeDI_storage.worker }
		        var leaf: (@Sendable () -> Leaf)? { __safeDI_storage.leaf }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((sending Worker, sending Leaf, sending Counter) -> Store)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                worker: Worker.SafeDIMockConfiguration,
		                leaf: (@Sendable () -> Leaf)?,
		                safeDIBuilder: ((sending Worker, sending Leaf, sending Counter) -> Store)?
		            ) {
		                self.worker = worker
		                self.leaf = leaf
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let worker: Worker.SafeDIMockConfiguration
		            let leaf: (@Sendable () -> Leaf)?
		            let safeDIBuilder: ((sending Worker, sending Leaf, sending Counter) -> Store)?
		        }
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Store+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenEveryPlaceOfActorsTreeIsOverridden() async throws {
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: Self.fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, _) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: Self.fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		// The two write other text, so the comparison is of two programs.
		#expect(output.mockFiles["Root+SafeDIMock.swift"] != walkOutput.mockFiles["Root+SafeDIMock.swift"])
		// An actor has no member an override can set from outside it, so the override of the received actor builds it with a
		// marker, and the override of the actor that receives it hands it another one, marked for the place.
		func store(_ place: String) -> String {
			"""
			.init(\
			worker: .init(leaf: { marked(Leaf(), "\(place).worker.leaf") }, { marked(Worker(leaf: $0), "\(place).worker") }), \
			leaf: { marked(Leaf(), "\(place).leaf") }, \
			{ worker, leaf, _ in Store(worker: worker, leaf: leaf, counter: Counter(marker: "\(place)’s own counter")) })
			"""
		}
		let overridden = "Root.mock(safeDIOverrides: .init(counter: { Counter(marker: \"counter\") }, store: \(store("store")), storeBuilder: \(store("storeBuilder"))))"
		let actorOverridden = "Store.mock(safeDIOverrides: .init(worker: .init(leaf: { marked(Leaf(), \"worker.leaf\") }, { marked(Worker(leaf: $0), \"worker\") }), leaf: { marked(Leaf(), \"leaf\") }, counter: { Counter(marker: \"counter\") }))"
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: Self.fixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: Self.fixture, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: [
				DifferentialValueProbe("Root.mock()"),
				DifferentialValueProbe("Root.mock().storeBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden root", expression: overridden),
				DifferentialValueProbe(name: "overridden instantiator", expression: "\(overridden).storeBuilder.instantiate()"),
				DifferentialValueProbe("Store.mock()"),
				DifferentialValueProbe(name: "overridden actor root", expression: actorOverridden),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
		// Every override was read: each marks a value its closure built.
		for marker in ["counter", "store.leaf", "store.worker.leaf", "store.worker", "store’s own counter", "storeBuilder.leaf", "storeBuilder.worker.leaf", "storeBuilder.worker", "storeBuilder’s own counter", "leaf", "worker.leaf", "worker"] {
			#expect(comparison.featureDescription.contains("\"\(marker)\""), "No value is marked \(marker):\n\(comparison.featureDescription)")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_declaresPlacesEnteredSendable_whenActorIsSentValueFunctionOnCycleBuilds() async throws {
		// An actor whose argument builds the actor again through an `Instantiator`. A function on the cycle is handed the
		// places entered, and the worker it builds is sent to the actor, so the places are declared in their `Sendable`
		// form: the worker is then built of nothing that cannot be sent.
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: Self.actorOnCycleFixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}

		#expect(reports.filter(\.isMockRoot).map(\.everyRefusal) == [[]])
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Store+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Store {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            worker: Worker.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                worker: worker
		            )
		        }

		        var worker: Worker.SafeDIMockConfiguration { __safeDI_storage.worker }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                worker: Worker.SafeDIMockConfiguration
		            ) {
		                self.worker = worker
		            }

		            let worker: Worker.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Store {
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
		        }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_worker(__safeDI_entered: __safeDI_Entered<Worker.SafeDIMockConfiguration>) -> Worker {
		            let storeBuilder = Instantiator<Store> { __safeDI_storeBuilder(__safeDI_entered: __safeDI_entered.entering(1, Store.SafeDIMockConfiguration())) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(storeBuilder) } else { Worker(storeBuilder: storeBuilder) }
		        }
		        func __safeDI_storeBuilder(__safeDI_entered: __safeDI_Entered<Store.SafeDIMockConfiguration>) -> Store {
		            let worker: Worker = __safeDI_worker(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.worker))
		            return Store(worker: worker)
		        }
		        let worker: Worker = __safeDI_worker(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.worker))
		        return Store(worker: worker)
		    }
		}
		#endif

		#if DEBUG
		extension Store {
		    /// Configuration for how this type is constructed within a mock tree.
		    nonisolated struct SafeDIMockConfiguration: Sendable {
		        init(
		            worker: Worker.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: (@Sendable (sending Worker) -> Store)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                worker: worker,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var worker: Worker.SafeDIMockConfiguration { __safeDI_storage.worker }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@Sendable (sending Worker) -> Store)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                worker: Worker.SafeDIMockConfiguration,
		                safeDIBuilder: (@Sendable (sending Worker) -> Store)?
		            ) {
		                self.worker = worker
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let worker: Worker.SafeDIMockConfiguration
		            let safeDIBuilder: (@Sendable (sending Worker) -> Store)?
		        }
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Store+SafeDIMock.swift"] ?? "")")
	}

	/// A world in which an actor is sent a value a function handed the places entered builds.
	enum ActorOnCycle: String, CaseIterable {
		/// The mocked actor's argument builds the actor again.
		case actorIsRoot
		/// A mocked class builds the actor, whose argument builds the actor again.
		case actorIsBeneathRoot
		/// A ring of three mocked types, of which the second is an actor that holds the third by value.
		case ringOfThree
		/// A mocked class builds the actor, whose argument builds the actor again, and a second cycle beneath no actor.
		case besideCycleBeneathNoActor
		/// A mocked class builds the first of a ring of three types, each building the next in an `Instantiator`, of which the
		/// second is an actor: the first's configuration, which the mocked type's overrides hold, nests the actor's, though
		/// only the first is closed on inside the actor's argument.
		case actorInRingOfInstantiators

		var fixtureFiles: [String: String] {
			let dig = """
			func child<Value>(_ label: String, of value: Any) -> Value {
			    Mirror(reflecting: value).children.first { $0.label == label }!.value as! Value
			}
			"""
			switch self {
			case .actorIsRoot:
				return ["Dig.swift": dig, "Store.swift": SafeDIToolNodeRecordsMockActorTests.actorOnCycleFixture[0], "Worker.swift": SafeDIToolNodeRecordsMockActorTests.actorOnCycleFixture[1]]
			case .actorIsBeneathRoot:
				return [
					"Dig.swift": dig,
					"Root.swift": """
					@Instantiable(generateMock: true)
					public final class Root: Instantiable {
					    public init(store: Store) {
					        self.store = store
					    }

					    @Instantiated let store: Store
					}
					""",
					"Store.swift": SafeDIToolNodeRecordsMockActorTests.actorOnCycleFixture[0],
					"Worker.swift": SafeDIToolNodeRecordsMockActorTests.actorOnCycleFixture[1],
				]
			case .ringOfThree:
				return [
					"Dig.swift": dig,
					"Alpha.swift": """
					@Instantiable(generateMock: true)
					public final class Alpha: Instantiable {
					    public init(bravoBuilder: Instantiator<Bravo>) {
					        self.bravoBuilder = bravoBuilder
					    }

					    @Instantiated let bravoBuilder: Instantiator<Bravo>
					}
					""",
					"Bravo.swift": """
					@Instantiable(generateMock: true)
					public actor Bravo: Instantiable {
					    public init(charlie: Charlie) {
					        self.charlie = charlie
					    }

					    @Instantiated let charlie: Charlie
					}
					""",
					"Charlie.swift": """
					@Instantiable(generateMock: true)
					public final class Charlie: Instantiable {
					    public init(alphaBuilder: Instantiator<Alpha>) {
					        self.alphaBuilder = alphaBuilder
					    }

					    @Instantiated let alphaBuilder: Instantiator<Alpha>
					}
					""",
				]
			case .besideCycleBeneathNoActor:
				return [
					"Dig.swift": dig,
					"Root.swift": """
					@Instantiable(generateMock: true)
					public final class Root: Instantiable {
					    public init(store: Store, left: Left) {
					        self.store = store
					        self.left = left
					    }

					    @Instantiated let store: Store
					    @Instantiated let left: Left
					}
					""",
					"Store.swift": """
					@Instantiable
					public actor Store: Instantiable {
					    public init(worker: Worker) {
					        self.worker = worker
					    }

					    @Instantiated let worker: Worker
					}
					""",
					"Worker.swift": SafeDIToolNodeRecordsMockActorTests.actorOnCycleFixture[1],
					"Left.swift": """
					@Instantiable
					public final class Left: Instantiable {
					    public init(rightBuilder: Instantiator<Right>) {
					        self.rightBuilder = rightBuilder
					    }

					    @Instantiated let rightBuilder: Instantiator<Right>
					}
					""",
					"Right.swift": """
					@Instantiable
					public final class Right: Instantiable {
					    public init(leftBuilder: Instantiator<Left>) {
					        self.leftBuilder = leftBuilder
					    }

					    @Instantiated let leftBuilder: Instantiator<Left>
					}
					""",
				]
			case .actorInRingOfInstantiators:
				return [
					"Dig.swift": dig,
					"Screen.swift": """
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(ring0Builder: Instantiator<Ring0>) {
					        self.ring0Builder = ring0Builder
					    }

					    @Instantiated let ring0Builder: Instantiator<Ring0>
					}
					""",
					"Ring0.swift": """
					@Instantiable
					public final class Ring0: Instantiable {
					    public init(ring1Builder: Instantiator<Ring1>) {
					        self.ring1Builder = ring1Builder
					    }

					    @Instantiated let ring1Builder: Instantiator<Ring1>
					}
					""",
					"Ring1.swift": """
					@Instantiable
					public actor Ring1: Instantiable {
					    public init(ring2Builder: Instantiator<Ring2>) {
					        self.ring2Builder = ring2Builder
					    }

					    @Instantiated let ring2Builder: Instantiator<Ring2>
					}
					""",
					"Ring2.swift": """
					@Instantiable
					public final class Ring2: Instantiable {
					    public init(ring0Builder: Instantiator<Ring0>) {
					        self.ring0Builder = ring0Builder
					    }

					    @Instantiated let ring0Builder: Instantiator<Ring0>
					}
					""",
				]
			}
		}

		var mockRoots: [String] {
			switch self {
			case .actorIsRoot: ["Store"]
			case .actorIsBeneathRoot: ["Root", "Store"]
			case .ringOfThree: ["Alpha", "Bravo", "Charlie"]
			case .besideCycleBeneathNoActor: ["Root"]
			case .actorInRingOfInstantiators: ["Screen"]
			}
		}

		/// Each mock as it is, a second lap of the cycle, and a lap of a mock whose override builds the value the actor is
		/// sent.
		var probes: [DifferentialValueProbe] {
			switch self {
			case .actorIsRoot:
				[
					DifferentialValueProbe("Store.mock()"),
					DifferentialValueProbe(name: "second lap", expression: #"{ let worker: Worker = child("worker", of: Store.mock()); return worker.storeBuilder.instantiate() }()"#),
					DifferentialValueProbe(name: "overridden", expression: #"{ let worker: Worker = child("worker", of: Store.mock(safeDIOverrides: .init(worker: .init({ Worker(storeBuilder: $0) })))); return worker.storeBuilder.instantiate() }()"#),
				]
			case .actorIsBeneathRoot:
				[
					DifferentialValueProbe("Root.mock()"),
					DifferentialValueProbe("Store.mock()"),
					DifferentialValueProbe(name: "second lap", expression: #"{ let worker: Worker = child("worker", of: Root.mock().store); return worker.storeBuilder.instantiate() }()"#),
					DifferentialValueProbe(name: "overridden", expression: #"{ let worker: Worker = child("worker", of: Root.mock(safeDIOverrides: .init(store: .init(worker: .init({ Worker(storeBuilder: $0) })))).store); return worker.storeBuilder.instantiate() }()"#),
				]
			case .ringOfThree:
				[
					DifferentialValueProbe("Alpha.mock()"),
					DifferentialValueProbe("Bravo.mock()"),
					DifferentialValueProbe("Charlie.mock()"),
					DifferentialValueProbe(name: "second lap", expression: #"{ let charlie: Charlie = child("charlie", of: Alpha.mock().bravoBuilder.instantiate()); return charlie.alphaBuilder.instantiate().bravoBuilder.instantiate() }()"#),
					DifferentialValueProbe(name: "overridden", expression: #"{ let charlie: Charlie = child("charlie", of: Alpha.mock(safeDIOverrides: .init(bravoBuilder: .init(charlie: .init({ Charlie(alphaBuilder: $0) })))).bravoBuilder.instantiate()); return charlie.alphaBuilder.instantiate().bravoBuilder.instantiate() }()"#),
				]
			case .besideCycleBeneathNoActor:
				[
					DifferentialValueProbe("Root.mock()"),
					DifferentialValueProbe(name: "second lap of the actor's cycle", expression: #"{ let worker: Worker = child("worker", of: Root.mock().store); return worker.storeBuilder.instantiate() }()"#),
					DifferentialValueProbe(name: "second lap of the plain cycle", expression: #"{ let rightBuilder: Instantiator<Right> = child("rightBuilder", of: Root.mock().left); let leftBuilder: Instantiator<Left> = child("leftBuilder", of: rightBuilder.instantiate()); return leftBuilder.instantiate() }()"#),
					DifferentialValueProbe(name: "overridden", expression: #"{ let rightBuilder: Instantiator<Right> = child("rightBuilder", of: Root.mock(safeDIOverrides: .init(store: .init(worker: .init({ Worker(storeBuilder: $0) })), left: .init(rightBuilder: .init({ Right(leftBuilder: $0) })))).left); return rightBuilder.instantiate() }()"#),
				]
			case .actorInRingOfInstantiators:
				[
					DifferentialValueProbe("Screen.mock()"),
					DifferentialValueProbe(name: "a lap of the ring", expression: #"{ let ring0Builder: Instantiator<Ring0> = child("ring0Builder", of: Screen.mock()); let ring1Builder: Instantiator<Ring1> = child("ring1Builder", of: ring0Builder.instantiate()); let ring2Builder: Instantiator<Ring2> = child("ring2Builder", of: ring1Builder.instantiate()); return ring2Builder.instantiate() }()"#),
					DifferentialValueProbe(name: "overridden", expression: #"{ let ring0Builder: Instantiator<Ring0> = child("ring0Builder", of: Screen.mock(safeDIOverrides: .init(ring0Builder: .init(ring1Builder: .init(ring2Builder: .init({ Ring2(ring0Builder: $0) })))))); let ring1Builder: Instantiator<Ring1> = child("ring1Builder", of: ring0Builder.instantiate()); return ring1Builder.instantiate() }()"#),
				]
			}
		}
	}

	@Test(arguments: ActorOnCycle.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenActorIsSentValueFunctionOnCycleBuilds(shape: ActorOnCycle) async throws {
		let (_, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: shape.fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.root) == shape.mockRoots)
		#expect(reports.filter(\.isMockRoot).map(\.everyRefusal) == shape.mockRoots.map { _ in [] })
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == shape.mockRoots.map { _ in true })
		try await MockKindsAcceptance.expectLaidOutValuesEqualWalks(fixtureFiles: shape.fixtureFiles, probes: shape.probes, filesToDelete: &filesToDelete)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_compilesLaidOut_whenModuleDefaultsToMainActorAndActorIsSentValueFunctionOnCycleBuilds() async throws {
		let (_, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: Self.actorOnCycleFixture,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
				verificationCompilerSettings: VerificationCompilerSettings(defaultIsolation: "MainActor"),
			)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_declaresSendablePlacesBesidePlainPlaces_whenFunctionHandedPlacesIsBuiltBeneathNoActorBesideActorOnCycle() async throws {
		// The places entered take their `Sendable` form for the actor's cycle, which holds only configurations of that
		// form; `Left` and `Right`, a second cycle beneath no actor, have plain ones, so its functions are handed plain
		// places, declared beside the `Sendable` places and named apart from them.
		let fixtureFiles = [
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(store: Store, left: Left) {
			        self.store = store
			        self.left = left
			    }

			    @Instantiated let store: Store
			    @Instantiated let left: Left
			}
			""",
			"Store.swift": """
			@Instantiable
			public actor Store: Instantiable {
			    public init(worker: Worker) {
			        self.worker = worker
			    }

			    @Instantiated let worker: Worker
			}
			""",
			"Worker.swift": Self.actorOnCycleFixture[1],
			"Left.swift": """
			@Instantiable
			public final class Left: Instantiable {
			    public init(rightBuilder: Instantiator<Right>) {
			        self.rightBuilder = rightBuilder
			    }

			    @Instantiated let rightBuilder: Instantiator<Right>
			}
			""",
			"Right.swift": """
			@Instantiable
			public final class Right: Instantiable {
			    public init(leftBuilder: Instantiator<Left>) {
			        self.leftBuilder = leftBuilder
			    }

			    @Instantiated let leftBuilder: Instantiator<Left>
			}
			""",
		]
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}

		#expect(reports.filter(\.isMockRoot).map(\.everyRefusal) == [[]])
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            store: Store.SafeDIMockConfiguration = .init(),
		            left: Left.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                store: store,
		                left: left
		            )
		        }

		        var store: Store.SafeDIMockConfiguration { __safeDI_storage.store }
		        var left: Left.SafeDIMockConfiguration { __safeDI_storage.left }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                store: Store.SafeDIMockConfiguration,
		                left: Left.SafeDIMockConfiguration
		            ) {
		                self.store = store
		                self.left = left
		            }

		            let store: Store.SafeDIMockConfiguration
		            let left: Left.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        nonisolated struct __safeDI_SendableConfigured<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		        }
		        nonisolated final class __safeDI_SendablePlace: Sendable {
		            let slot: Int?
		            let isNearestOfType: Bool
		            let configured: any Sendable
		            let above: __safeDI_SendablePlace?
		            let jump: __safeDI_SendablePlace?
		            let nearestOfTypeAbove: __safeDI_SendablePlace?
		            let configuredType: ObjectIdentifier
		            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_SendablePlace]
		            let depth: Int
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: any Sendable, above: __safeDI_SendablePlace?) {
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
		        nonisolated struct __safeDI_SendableEntered<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		            var top: __safeDI_SendablePlace?
		            func nearest<Handed: Sendable>(_: Handed.Type) -> Handed? {
		                let type = ObjectIdentifier(__safeDI_SendableConfigured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_SendableConfigured<Handed> else { return nil }
		                return found.configuration
		            }
		            func entering<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_SendableEntered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_SendableConfigured<Handed> {
		                        return .init(configuration: found.configuration, top: place)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(configuration: nearest, top: __safeDI_SendablePlace(slot: slot, isNearestOfType: true, configured: __safeDI_SendableConfigured(configuration: nearest), above: top))
		                }
		                let configuration = handed()
		                return .init(configuration: configuration, top: __safeDI_SendablePlace(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_SendableConfigured(configuration: configuration), above: top))
		            }
		            func enteringNearest<Handed: Sendable>(_ handed: Handed) -> __safeDI_SendableEntered<Handed> {
		                .init(configuration: handed, top: __safeDI_SendablePlace(slot: nil, isNearestOfType: true, configured: __safeDI_SendableConfigured(configuration: handed), above: top))
		            }
		        }
		        let __safeDI_enteredSendable = __safeDI_SendableEntered(configuration: ())
		        func __safeDI_store(__safeDI_entered: __safeDI_SendableEntered<Store.SafeDIMockConfiguration>) -> Store {
		            let worker: Worker = __safeDI_worker(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.worker))
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(worker) } else { Store(worker: worker) }
		        }
		        func __safeDI_worker(__safeDI_entered: __safeDI_SendableEntered<Worker.SafeDIMockConfiguration>) -> Worker {
		            let storeBuilder = Instantiator<Store> { __safeDI_store(__safeDI_entered: __safeDI_entered.entering(1, Store.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(storeBuilder) } else { Worker(storeBuilder: storeBuilder) }
		        }
		        let store: Store = __safeDI_store(__safeDI_entered: __safeDI_enteredSendable.enteringNearest(safeDIOverrides.store))
		        func __safeDI_left(__safeDI_entered: __safeDI_Entered<Left.SafeDIMockConfiguration>) -> Left {
		            let rightBuilder = Instantiator<Right> { __safeDI_rightBuilder(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.rightBuilder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(rightBuilder) } else { Left(rightBuilder: rightBuilder) }
		        }
		        func __safeDI_rightBuilder(__safeDI_entered: __safeDI_Entered<Right.SafeDIMockConfiguration>) -> Right {
		            let leftBuilder = Instantiator<Left> { __safeDI_left(__safeDI_entered: __safeDI_entered.entering(3, Left.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(leftBuilder) } else { Right(leftBuilder: leftBuilder) }
		        }
		        let left: Left = __safeDI_left(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.left))
		        return Root(store: store, left: left)
		    }
		}
		#endif
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_declaresSendablePlacesBesidePlainPlaces_whenPlainCycleFunctionBuildsSendableCycleFunction() async throws {
		// `Outer` builds itself again outside every `@Sendable` function, and `First` and `Second` build each other
		// inside one. `Outer`'s configuration is plain, so its function keeps plain places, and hands `First`'s
		// `@Sendable` function the `Sendable` places with none entered and `First`'s configuration in a local.
		let fixtureFiles = [
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(outerBuilder: Instantiator<Outer>) {
			        self.outerBuilder = outerBuilder
			    }

			    @Instantiated let outerBuilder: Instantiator<Outer>
			}
			""",
			"Outer.swift": """
			@Instantiable
			public final class Outer: Instantiable {
			    public init(outerBuilder: Instantiator<Outer>, firstBuilder: SendableInstantiator<First>) {
			        self.outerBuilder = outerBuilder
			        self.firstBuilder = firstBuilder
			    }

			    @Instantiated let outerBuilder: Instantiator<Outer>
			    @Instantiated let firstBuilder: SendableInstantiator<First>
			}
			""",
			"First.swift": """
			@Instantiable
			public final class First: Instantiable, Sendable {
			    public init(secondBuilder: SendableInstantiator<Second>) {
			        self.secondBuilder = secondBuilder
			    }

			    @Instantiated let secondBuilder: SendableInstantiator<Second>
			}
			""",
			"Second.swift": """
			@Instantiable
			public final class Second: Instantiable, Sendable {
			    public init(firstBuilder: SendableInstantiator<First>) {
			        self.firstBuilder = firstBuilder
			    }

			    @Instantiated let firstBuilder: SendableInstantiator<First>
			}
			""",
		]
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}

		#expect(reports.filter(\.isMockRoot).map(\.everyRefusal) == [[]])
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            outerBuilder: Outer.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                outerBuilder: outerBuilder
		            )
		        }

		        var outerBuilder: Outer.SafeDIMockConfiguration { __safeDI_storage.outerBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                outerBuilder: Outer.SafeDIMockConfiguration
		            ) {
		                self.outerBuilder = outerBuilder
		            }

		            let outerBuilder: Outer.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        nonisolated struct __safeDI_SendableConfigured<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		        }
		        nonisolated final class __safeDI_SendablePlace: Sendable {
		            let slot: Int?
		            let isNearestOfType: Bool
		            let configured: any Sendable
		            let above: __safeDI_SendablePlace?
		            let jump: __safeDI_SendablePlace?
		            let nearestOfTypeAbove: __safeDI_SendablePlace?
		            let configuredType: ObjectIdentifier
		            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_SendablePlace]
		            let depth: Int
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: any Sendable, above: __safeDI_SendablePlace?) {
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
		        nonisolated struct __safeDI_SendableEntered<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		            var top: __safeDI_SendablePlace?
		            func nearest<Handed: Sendable>(_: Handed.Type) -> Handed? {
		                let type = ObjectIdentifier(__safeDI_SendableConfigured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_SendableConfigured<Handed> else { return nil }
		                return found.configuration
		            }
		            func entering<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_SendableEntered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_SendableConfigured<Handed> {
		                        return .init(configuration: found.configuration, top: place)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(configuration: nearest, top: __safeDI_SendablePlace(slot: slot, isNearestOfType: true, configured: __safeDI_SendableConfigured(configuration: nearest), above: top))
		                }
		                let configuration = handed()
		                return .init(configuration: configuration, top: __safeDI_SendablePlace(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_SendableConfigured(configuration: configuration), above: top))
		            }
		        }
		        let __safeDI_enteredSendable = __safeDI_SendableEntered(configuration: ())
		        func __safeDI_outerBuilder(__safeDI_entered: __safeDI_Entered<Outer.SafeDIMockConfiguration>) -> Outer {
		            let outerBuilder = Instantiator<Outer> { __safeDI_outerBuilder(__safeDI_entered: __safeDI_entered.entering(0, Outer.SafeDIMockConfiguration())) }
		            let __safeDI_firstBuilder__overrides = __safeDI_entered.configuration.firstBuilder
		            let firstBuilder = SendableInstantiator<First> { __safeDI_firstBuilder(__safeDI_entered: __safeDI_enteredSendable.entering(1, __safeDI_firstBuilder__overrides)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(outerBuilder, firstBuilder) } else { Outer(outerBuilder: outerBuilder, firstBuilder: firstBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_firstBuilder(__safeDI_entered: __safeDI_SendableEntered<First.SafeDIMockConfiguration>) -> First {
		            let secondBuilder = SendableInstantiator<Second> { __safeDI_secondBuilder(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_entered.configuration.secondBuilder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(secondBuilder) } else { First(secondBuilder: secondBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_secondBuilder(__safeDI_entered: __safeDI_SendableEntered<Second.SafeDIMockConfiguration>) -> Second {
		            let firstBuilder = SendableInstantiator<First> { __safeDI_firstBuilder(__safeDI_entered: __safeDI_entered.entering(1, First.SafeDIMockConfiguration())) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(firstBuilder) } else { Second(firstBuilder: firstBuilder) }
		        }
		        let outerBuilder = Instantiator<Outer> { __safeDI_outerBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.outerBuilder)) }
		        return Root(outerBuilder: outerBuilder)
		    }
		}
		#endif
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_declaresSendablePlacesBesidePlainPlaces_whenCycleIsEnteredInsideSendableFunctionAndBesideIt() async throws {
		// `Outer` builds itself again outside every `@Sendable` function, and `Holder` there. `Leaf` builds itself again
		// too, and is built both by the `leafBuilder` `Outer` receives, outside every `@Sendable` function, and inside
		// `Holder`'s `@Sendable` function. No `Leaf` built outside is above one built inside, so the groups part: `Outer`'s
		// plain configuration keeps the plain places, where the joined groups held it in the `Sendable` places and refused
		// the mock.
		let fixtureFiles = [
			"Outer.swift": """
			@Instantiable(generateMock: true)
			public final class Outer: Instantiable {
			    public init(outerBuilder: Instantiator<Outer>, holderBuilder: Instantiator<Holder>, lazyHolder: SendableLazilyInstantiated<Holder>, leafBuilder: Instantiator<Leaf>) {
			        self.outerBuilder = outerBuilder
			        self.holderBuilder = holderBuilder
			        self.lazyHolder = lazyHolder
			        self.leafBuilder = leafBuilder
			    }

			    @Instantiated let outerBuilder: Instantiator<Outer>
			    @Instantiated let holderBuilder: Instantiator<Holder>
			    @Received let lazyHolder: SendableLazilyInstantiated<Holder>
			    @Received let leafBuilder: Instantiator<Leaf>
			}
			""",
			"Holder.swift": """
			@Instantiable
			public final class Holder: Instantiable, Sendable {
			    public init(leaf: SendableLazilyInstantiated<Leaf>) {
			        self.leaf = leaf
			    }

			    @Instantiated let leaf: SendableLazilyInstantiated<Leaf>
			}
			""",
			"Leaf.swift": """
			@Instantiable
			public final class Leaf: Instantiable, @unchecked Sendable {
			    public init(leafBuilder: Instantiator<Leaf>, count: Int = 0) {
			        self.leafBuilder = leafBuilder
			        self.count = count
			    }

			    @Instantiated let leafBuilder: Instantiator<Leaf>
			    let count: Int
			}
			""",
		]
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}

		#expect(reports.filter(\.isMockRoot).map(\.everyRefusal) == [[]])
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Outer+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Outer {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            lazyHolder: Holder.SafeDIMockConfiguration = .init(),
		            leafBuilder: Leaf.SafeDIMockConfiguration = .init(),
		            outerBuilder: Outer.SafeDIMockConfiguration = .init(),
		            holderBuilder: Holder.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                lazyHolder: lazyHolder,
		                leafBuilder: leafBuilder,
		                outerBuilder: outerBuilder,
		                holderBuilder: holderBuilder
		            )
		        }

		        var lazyHolder: Holder.SafeDIMockConfiguration { __safeDI_storage.lazyHolder }
		        var leafBuilder: Leaf.SafeDIMockConfiguration { __safeDI_storage.leafBuilder }
		        var outerBuilder: Outer.SafeDIMockConfiguration { __safeDI_storage.outerBuilder }
		        var holderBuilder: Holder.SafeDIMockConfiguration { __safeDI_storage.holderBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                lazyHolder: Holder.SafeDIMockConfiguration,
		                leafBuilder: Leaf.SafeDIMockConfiguration,
		                outerBuilder: Outer.SafeDIMockConfiguration,
		                holderBuilder: Holder.SafeDIMockConfiguration
		            ) {
		                self.lazyHolder = lazyHolder
		                self.leafBuilder = leafBuilder
		                self.outerBuilder = outerBuilder
		                self.holderBuilder = holderBuilder
		            }

		            let lazyHolder: Holder.SafeDIMockConfiguration
		            let leafBuilder: Leaf.SafeDIMockConfiguration
		            let outerBuilder: Outer.SafeDIMockConfiguration
		            let holderBuilder: Holder.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Outer {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        nonisolated struct __safeDI_SendableConfigured<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		        }
		        nonisolated final class __safeDI_SendablePlace: Sendable {
		            let slot: Int?
		            let isNearestOfType: Bool
		            let configured: any Sendable
		            let above: __safeDI_SendablePlace?
		            let jump: __safeDI_SendablePlace?
		            let nearestOfTypeAbove: __safeDI_SendablePlace?
		            let configuredType: ObjectIdentifier
		            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_SendablePlace]
		            let depth: Int
		            let isLeftOut: Bool
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: any Sendable, isLeftOut: Bool, above: __safeDI_SendablePlace?) {
		                self.slot = slot
		                self.isNearestOfType = isNearestOfType
		                self.configured = configured
		                self.above = above
		                self.isLeftOut = isLeftOut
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
		        nonisolated struct __safeDI_SendableEntered<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		            var top: __safeDI_SendablePlace?
		            var isLeftOut = false
		            var leavingOut: __safeDI_SendableEntered<Configuration> { .init(configuration: configuration, top: top, isLeftOut: true) }
		            func nearest<Handed: Sendable>(_: Handed.Type) -> Handed? {
		                let type = ObjectIdentifier(__safeDI_SendableConfigured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_SendableConfigured<Handed>, !place.isLeftOut else { return nil }
		                return found.configuration
		            }
		            func entering<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_SendableEntered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_SendableConfigured<Handed> {
		                        return .init(configuration: place.isLeftOut ? handed() : found.configuration, top: place, isLeftOut: place.isLeftOut)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(configuration: nearest, top: __safeDI_SendablePlace(slot: slot, isNearestOfType: true, configured: __safeDI_SendableConfigured(configuration: nearest), isLeftOut: false, above: top))
		                }
		                let configuration = handed()
		                return .init(configuration: configuration, top: __safeDI_SendablePlace(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_SendableConfigured(configuration: configuration), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
		            }
		            func enteringNearest<Handed: Sendable>(_ handed: Handed) -> __safeDI_SendableEntered<Handed> {
		                .init(configuration: handed, top: __safeDI_SendablePlace(slot: nil, isNearestOfType: true, configured: __safeDI_SendableConfigured(configuration: handed), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
		            }
		            func passing<Handed: Sendable>(_ handed: Handed) -> __safeDI_SendableEntered<Handed> {
		                .init(configuration: handed, top: top, isLeftOut: isLeftOut)
		            }
		        }
		        let __safeDI_enteredSendable = __safeDI_SendableEntered(configuration: ())
		        let __safeDI_lazyHolder__overrides = safeDIOverrides.lazyHolder
		        @Sendable nonisolated func __safeDI_leaf(__safeDI_entered: __safeDI_SendableEntered<Leaf.SafeDIMockConfiguration>) -> Leaf {
		            let leafBuilder = Instantiator<Leaf> { __safeDI_leaf(__safeDI_entered: __safeDI_entered.leavingOut.entering(1, Leaf.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if __safeDI_entered.isLeftOut { Leaf(leafBuilder: leafBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(leafBuilder, __safeDI_entered.configuration.count()) } else { Leaf(leafBuilder: leafBuilder, count: __safeDI_entered.configuration.count()) }
		        }
		        @Sendable nonisolated func __safeDI_lazyHolder() -> Holder {
		            let __safeDI_leaf__overrides = __safeDI_lazyHolder__overrides.leaf
		            let leaf = SendableLazilyInstantiated<Leaf> { __safeDI_leaf(__safeDI_entered: __safeDI_enteredSendable.enteringNearest(__safeDI_leaf__overrides)) }
		            return if let safeDIBuilder = __safeDI_lazyHolder__overrides.safeDIBuilder { safeDIBuilder(leaf) } else { Holder(leaf: leaf) }
		        }
		        let lazyHolder = SendableLazilyInstantiated<Holder>(__safeDI_lazyHolder)
		        func __safeDI_leafBuilder(__safeDI_entered: __safeDI_SendableEntered<Leaf.SafeDIMockConfiguration>) -> Leaf {
		            let leafBuilder = Instantiator<Leaf> { __safeDI_leafBuilder(__safeDI_entered: __safeDI_entered.leavingOut.entering(1, Leaf.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if __safeDI_entered.isLeftOut { Leaf(leafBuilder: leafBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(leafBuilder, __safeDI_entered.configuration.count()) } else { Leaf(leafBuilder: leafBuilder, count: __safeDI_entered.configuration.count()) }
		        }
		        let leafBuilder = Instantiator<Leaf> { __safeDI_leafBuilder(__safeDI_entered: __safeDI_enteredSendable.entering(1, safeDIOverrides.leafBuilder, nearestOfType: true)) }
		        func __safeDI_outerBuilder(__safeDI_entered: __safeDI_Entered<Outer.SafeDIMockConfiguration>) -> Outer {
		            let outerBuilder = Instantiator<Outer> { __safeDI_outerBuilder(__safeDI_entered: __safeDI_entered.leavingOut.entering(0, Outer.SafeDIMockConfiguration())) }
		            let holderBuilder = Instantiator<Holder> { __safeDI_holderBuilder(__safeDI_entered: __safeDI_entered.passing(__safeDI_entered.isLeftOut ? Holder.SafeDIMockConfiguration() : __safeDI_entered.configuration.holderBuilder)) }
		            return if __safeDI_entered.isLeftOut { Outer(outerBuilder: outerBuilder, holderBuilder: holderBuilder, lazyHolder: lazyHolder, leafBuilder: leafBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(outerBuilder, holderBuilder, lazyHolder, leafBuilder) } else { Outer(outerBuilder: outerBuilder, holderBuilder: holderBuilder, lazyHolder: lazyHolder, leafBuilder: leafBuilder) }
		        }
		        func __safeDI_holderBuilder(__safeDI_entered: __safeDI_Entered<Holder.SafeDIMockConfiguration>) -> Holder {
		            let __safeDI_leaf__overrides = __safeDI_entered.isLeftOut ? Leaf.SafeDIMockConfiguration() : __safeDI_entered.configuration.leaf
		            let leaf = SendableLazilyInstantiated<Leaf> { __safeDI_leaf(__safeDI_entered: __safeDI_enteredSendable.enteringNearest(__safeDI_leaf__overrides)) }
		            return if __safeDI_entered.isLeftOut { Holder(leaf: leaf) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(leaf) } else { Holder(leaf: leaf) }
		        }
		        let outerBuilder = Instantiator<Outer> { __safeDI_outerBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.outerBuilder)) }
		        let holderBuilder = Instantiator<Holder> { __safeDI_holderBuilder(__safeDI_entered: __safeDI_entered.passing(safeDIOverrides.holderBuilder)) }
		        return Outer(outerBuilder: outerBuilder, holderBuilder: holderBuilder, lazyHolder: lazyHolder, leafBuilder: leafBuilder)
		    }
		}
		#endif

		#if DEBUG
		extension Outer {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            holderBuilder: Holder.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Instantiator<Outer>, Instantiator<Holder>, SendableLazilyInstantiated<Holder>, Instantiator<Leaf>) -> Outer)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                holderBuilder: holderBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var holderBuilder: Holder.SafeDIMockConfiguration { __safeDI_storage.holderBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<Outer>, Instantiator<Holder>, SendableLazilyInstantiated<Holder>, Instantiator<Leaf>) -> Outer)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                holderBuilder: Holder.SafeDIMockConfiguration,
		                safeDIBuilder: ((Instantiator<Outer>, Instantiator<Holder>, SendableLazilyInstantiated<Holder>, Instantiator<Leaf>) -> Outer)?
		            ) {
		                self.holderBuilder = holderBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let holderBuilder: Holder.SafeDIMockConfiguration
		            let safeDIBuilder: ((Instantiator<Outer>, Instantiator<Holder>, SendableLazilyInstantiated<Holder>, Instantiator<Leaf>) -> Outer)?
		        }
		    }
		}
		#endif
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_startsSendableGroupFromCopyOfNearestPlace_whenPlainFunctionAboveBuildsTypeSendableCycleBuildsAgain() async throws {
		// `Flow` builds itself again outside every `@Sendable` function, and `Page` there, which builds `Panel` in a
		// `@Sendable` function. `Panel` builds `Page` again inside it, which reads the nearest `Page` above as its
		// configuration. `Page`'s body copies its configuration into a local the `@Sendable` function's group starts its
		// places from, so the groups part and `Flow`'s plain configuration keeps the plain places, where the joined groups
		// held it in the `Sendable` places and refused the mock.
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: NearestCopiedIntoSendableGroup.typeSendableCycleBuildsAgain.fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}

		#expect(reports.filter(\.isMockRoot).map(\.everyRefusal) == [[]])
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            flow: Flow.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                flow: flow
		            )
		        }

		        var flow: Flow.SafeDIMockConfiguration { __safeDI_storage.flow }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                flow: Flow.SafeDIMockConfiguration
		            ) {
		                self.flow = flow
		            }

		            let flow: Flow.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        nonisolated struct __safeDI_SendableConfigured<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		        }
		        nonisolated final class __safeDI_SendablePlace: Sendable {
		            let slot: Int?
		            let isNearestOfType: Bool
		            let configured: any Sendable
		            let above: __safeDI_SendablePlace?
		            let jump: __safeDI_SendablePlace?
		            let nearestOfTypeAbove: __safeDI_SendablePlace?
		            let configuredType: ObjectIdentifier
		            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_SendablePlace]
		            let depth: Int
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: any Sendable, above: __safeDI_SendablePlace?) {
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
		        nonisolated struct __safeDI_SendableEntered<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		            var top: __safeDI_SendablePlace?
		            func nearest<Handed: Sendable>(_: Handed.Type) -> Handed? {
		                let type = ObjectIdentifier(__safeDI_SendableConfigured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_SendableConfigured<Handed> else { return nil }
		                return found.configuration
		            }
		            func entering<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_SendableEntered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_SendableConfigured<Handed> {
		                        return .init(configuration: found.configuration, top: place)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(configuration: nearest, top: __safeDI_SendablePlace(slot: slot, isNearestOfType: true, configured: __safeDI_SendableConfigured(configuration: nearest), above: top))
		                }
		                let configuration = handed()
		                return .init(configuration: configuration, top: __safeDI_SendablePlace(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_SendableConfigured(configuration: configuration), above: top))
		            }
		            func enteringNearest<Handed: Sendable>(_ handed: Handed) -> __safeDI_SendableEntered<Handed> {
		                .init(configuration: handed, top: __safeDI_SendablePlace(slot: nil, isNearestOfType: true, configured: __safeDI_SendableConfigured(configuration: handed), above: top))
		            }
		        }
		        let __safeDI_enteredSendable = __safeDI_SendableEntered(configuration: ())
		        func __safeDI_flow(__safeDI_entered: __safeDI_Entered<Flow.SafeDIMockConfiguration>) -> Flow {
		            let flowBuilder = Instantiator<Flow> { __safeDI_flow(__safeDI_entered: __safeDI_entered.entering(0, Flow.SafeDIMockConfiguration(), nearestOfType: true)) }
		            let pageBuilder = Instantiator<Page> { __safeDI_pageBuilder(__safeDI_entered: __safeDI_entered.enteringNearest(__safeDI_entered.configuration.pageBuilder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(flowBuilder, pageBuilder) } else { Flow(flowBuilder: flowBuilder, pageBuilder: pageBuilder) }
		        }
		        func __safeDI_pageBuilder(__safeDI_entered: __safeDI_Entered<Page.SafeDIMockConfiguration>) -> Page {
		            let __safeDI_panelBuilder__overrides = __safeDI_entered.configuration.panelBuilder
		            let __safeDI_panelBuilder__overrides__entered = __safeDI_enteredSendable.enteringNearest(__safeDI_entered.configuration)
		            let panelBuilder = SendableInstantiator<Panel> { __safeDI_panelBuilder(__safeDI_entered: __safeDI_panelBuilder__overrides__entered.entering(1, __safeDI_panelBuilder__overrides)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(panelBuilder) } else { Page(panelBuilder: panelBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_panelBuilder(__safeDI_entered: __safeDI_SendableEntered<Panel.SafeDIMockConfiguration>) -> Panel {
		            let pageBuilder = SendableInstantiator<Page> { __safeDI_pageBuilder_(__safeDI_entered: __safeDI_entered.entering(2, Page.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(pageBuilder) } else { Panel(pageBuilder: pageBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_pageBuilder_(__safeDI_entered: __safeDI_SendableEntered<Page.SafeDIMockConfiguration>) -> Page {
		            let panelBuilder = SendableInstantiator<Panel> { __safeDI_panelBuilder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.panelBuilder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(panelBuilder) } else { Page(panelBuilder: panelBuilder) }
		        }
		        let flow: Flow = __safeDI_flow(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.flow))
		        return Screen(flow: flow)
		    }
		}
		#endif
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_startsSendableGroupFromCopyOfNearestPlace_whenPlainFunctionBuildsSendableBuilderOfItsOwnType() async throws {
		// `Root` builds itself again outside every `@Sendable` function, and `Item` there, which builds itself again in a
		// `@Sendable` function, along an edge the configurations leave out: the `Item` inside reads the nearest `Item`
		// above as its configuration, which `Item`'s body copies into the local the `@Sendable` function's group starts
		// its places from, beside no local of a configuration.
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: NearestCopiedIntoSendableGroup.sendableBuilderOfOwnType.fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}

		#expect(reports.filter(\.isMockRoot).map(\.everyRefusal) == [[]])
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            rootBuilder: Root.SafeDIMockConfiguration = .init(),
		            itemBuilder: Item.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                rootBuilder: rootBuilder,
		                itemBuilder: itemBuilder
		            )
		        }

		        var rootBuilder: Root.SafeDIMockConfiguration { __safeDI_storage.rootBuilder }
		        var itemBuilder: Item.SafeDIMockConfiguration { __safeDI_storage.itemBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                rootBuilder: Root.SafeDIMockConfiguration,
		                itemBuilder: Item.SafeDIMockConfiguration
		            ) {
		                self.rootBuilder = rootBuilder
		                self.itemBuilder = itemBuilder
		            }

		            let rootBuilder: Root.SafeDIMockConfiguration
		            let itemBuilder: Item.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        nonisolated struct __safeDI_SendableConfigured<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		        }
		        nonisolated final class __safeDI_SendablePlace: Sendable {
		            let slot: Int?
		            let isNearestOfType: Bool
		            let configured: any Sendable
		            let above: __safeDI_SendablePlace?
		            let jump: __safeDI_SendablePlace?
		            let nearestOfTypeAbove: __safeDI_SendablePlace?
		            let configuredType: ObjectIdentifier
		            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_SendablePlace]
		            let depth: Int
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: any Sendable, above: __safeDI_SendablePlace?) {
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
		        nonisolated struct __safeDI_SendableEntered<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		            var top: __safeDI_SendablePlace?
		            func nearest<Handed: Sendable>(_: Handed.Type) -> Handed? {
		                let type = ObjectIdentifier(__safeDI_SendableConfigured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_SendableConfigured<Handed> else { return nil }
		                return found.configuration
		            }
		            func entering<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_SendableEntered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_SendableConfigured<Handed> {
		                        return .init(configuration: found.configuration, top: place)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(configuration: nearest, top: __safeDI_SendablePlace(slot: slot, isNearestOfType: true, configured: __safeDI_SendableConfigured(configuration: nearest), above: top))
		                }
		                let configuration = handed()
		                return .init(configuration: configuration, top: __safeDI_SendablePlace(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_SendableConfigured(configuration: configuration), above: top))
		            }
		            func enteringNearest<Handed: Sendable>(_ handed: Handed) -> __safeDI_SendableEntered<Handed> {
		                .init(configuration: handed, top: __safeDI_SendablePlace(slot: nil, isNearestOfType: true, configured: __safeDI_SendableConfigured(configuration: handed), above: top))
		            }
		        }
		        let __safeDI_enteredSendable = __safeDI_SendableEntered(configuration: ())
		        func __safeDI_rootBuilder(__safeDI_entered: __safeDI_Entered<Root.SafeDIMockConfiguration>) -> Root {
		            let rootBuilder = Instantiator<Root> { __safeDI_rootBuilder(__safeDI_entered: __safeDI_entered.entering(0, Root.SafeDIMockConfiguration())) }
		            let itemBuilder = Instantiator<Item> { __safeDI_itemBuilder(__safeDI_entered: __safeDI_entered.enteringNearest(__safeDI_entered.configuration.itemBuilder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(rootBuilder, itemBuilder) } else { Root(rootBuilder: rootBuilder, itemBuilder: itemBuilder) }
		        }
		        func __safeDI_itemBuilder(__safeDI_entered: __safeDI_Entered<Item.SafeDIMockConfiguration>) -> Item {
		            let __safeDI_itemBuilder__overrides__entered = __safeDI_enteredSendable.enteringNearest(__safeDI_entered.configuration)
		            let itemBuilder = SendableInstantiator<Item> { __safeDI_itemBuilder_(__safeDI_entered: __safeDI_itemBuilder__overrides__entered.entering(1, Item.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(itemBuilder) } else { Item(itemBuilder: itemBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_itemBuilder_(__safeDI_entered: __safeDI_SendableEntered<Item.SafeDIMockConfiguration>) -> Item {
		            let itemBuilder = SendableInstantiator<Item> { __safeDI_itemBuilder_(__safeDI_entered: __safeDI_entered.entering(1, Item.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(itemBuilder) } else { Item(itemBuilder: itemBuilder) }
		        }
		        let rootBuilder = Instantiator<Root> { __safeDI_rootBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.rootBuilder)) }
		        let itemBuilder = Instantiator<Item> { __safeDI_itemBuilder(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.itemBuilder)) }
		        return Root(rootBuilder: rootBuilder, itemBuilder: itemBuilder)
		    }
		}
		#endif

		#if DEBUG
		extension Root {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            itemBuilder: Item.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Instantiator<Root>, Instantiator<Item>) -> Root)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                itemBuilder: itemBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var itemBuilder: Item.SafeDIMockConfiguration { __safeDI_storage.itemBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<Root>, Instantiator<Item>) -> Root)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                itemBuilder: Item.SafeDIMockConfiguration,
		                safeDIBuilder: ((Instantiator<Root>, Instantiator<Item>) -> Root)?
		            ) {
		                self.itemBuilder = itemBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let itemBuilder: Item.SafeDIMockConfiguration
		            let safeDIBuilder: ((Instantiator<Root>, Instantiator<Item>) -> Root)?
		        }
		    }
		}
		#endif
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_copiesNearestPlaceLeftOut_whenPlainFunctionThatMayBeEnteredLeftOutBuildsSendableBuilderOfItsOwnType() async throws {
		// As above, where `Item` takes a default-valued parameter: the `Item` a lap of `Root` builds again, along the edge
		// the configurations leave out, is entered left out, and its copy is entered left out too, so that the `Item`
		// inside reads no configuration a lookup outside would not.
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: NearestCopiedIntoSendableGroup.sendableBuilderOfOwnTypeEnteredLeftOut.fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}

		#expect(reports.filter(\.isMockRoot).map(\.everyRefusal) == [[]])
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            rootBuilder: Root.SafeDIMockConfiguration = .init(),
		            itemBuilder: Item.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                rootBuilder: rootBuilder,
		                itemBuilder: itemBuilder
		            )
		        }

		        var rootBuilder: Root.SafeDIMockConfiguration { __safeDI_storage.rootBuilder }
		        var itemBuilder: Item.SafeDIMockConfiguration { __safeDI_storage.itemBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                rootBuilder: Root.SafeDIMockConfiguration,
		                itemBuilder: Item.SafeDIMockConfiguration
		            ) {
		                self.rootBuilder = rootBuilder
		                self.itemBuilder = itemBuilder
		            }

		            let rootBuilder: Root.SafeDIMockConfiguration
		            let itemBuilder: Item.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        nonisolated struct __safeDI_SendableConfigured<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		        }
		        nonisolated final class __safeDI_SendablePlace: Sendable {
		            let slot: Int?
		            let isNearestOfType: Bool
		            let configured: any Sendable
		            let above: __safeDI_SendablePlace?
		            let jump: __safeDI_SendablePlace?
		            let nearestOfTypeAbove: __safeDI_SendablePlace?
		            let configuredType: ObjectIdentifier
		            let nearestOfEachTypeAbove: [ObjectIdentifier: __safeDI_SendablePlace]
		            let depth: Int
		            let isLeftOut: Bool
		            let entered0: UInt64
		            init(slot: Int?, isNearestOfType: Bool, configured: any Sendable, isLeftOut: Bool, above: __safeDI_SendablePlace?) {
		                self.slot = slot
		                self.isNearestOfType = isNearestOfType
		                self.configured = configured
		                self.above = above
		                self.isLeftOut = isLeftOut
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
		        nonisolated struct __safeDI_SendableEntered<Configuration: Sendable>: Sendable {
		            let configuration: Configuration
		            var top: __safeDI_SendablePlace?
		            var isLeftOut = false
		            var leavingOut: __safeDI_SendableEntered<Configuration> { .init(configuration: configuration, top: top, isLeftOut: true) }
		            func nearest<Handed: Sendable>(_: Handed.Type) -> Handed? {
		                let type = ObjectIdentifier(__safeDI_SendableConfigured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_SendableConfigured<Handed>, !place.isLeftOut else { return nil }
		                return found.configuration
		            }
		            func entering<Handed: Sendable>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_SendableEntered<Handed> {
		                if var place = top, place.has(slot) {
		                    while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                        place = next
		                    }
		                    if let found = place.configured as? __safeDI_SendableConfigured<Handed> {
		                        return .init(configuration: place.isLeftOut ? handed() : found.configuration, top: place, isLeftOut: place.isLeftOut)
		                    }
		                }
		                if nearestOfType, let nearest = nearest(Handed.self) {
		                    return .init(configuration: nearest, top: __safeDI_SendablePlace(slot: slot, isNearestOfType: true, configured: __safeDI_SendableConfigured(configuration: nearest), isLeftOut: false, above: top))
		                }
		                let configuration = handed()
		                return .init(configuration: configuration, top: __safeDI_SendablePlace(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_SendableConfigured(configuration: configuration), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
		            }
		            func enteringNearest<Handed: Sendable>(_ handed: Handed) -> __safeDI_SendableEntered<Handed> {
		                .init(configuration: handed, top: __safeDI_SendablePlace(slot: nil, isNearestOfType: true, configured: __safeDI_SendableConfigured(configuration: handed), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
		            }
		        }
		        let __safeDI_enteredSendable = __safeDI_SendableEntered(configuration: ())
		        func __safeDI_rootBuilder(__safeDI_entered: __safeDI_Entered<Root.SafeDIMockConfiguration>) -> Root {
		            let rootBuilder = Instantiator<Root> { __safeDI_rootBuilder(__safeDI_entered: __safeDI_entered.leavingOut.entering(0, Root.SafeDIMockConfiguration())) }
		            let itemBuilder = Instantiator<Item> { __safeDI_itemBuilder(__safeDI_entered: __safeDI_entered.enteringNearest(__safeDI_entered.isLeftOut ? Item.SafeDIMockConfiguration() : __safeDI_entered.configuration.itemBuilder)) }
		            return if __safeDI_entered.isLeftOut { Root(rootBuilder: rootBuilder, itemBuilder: itemBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(rootBuilder, itemBuilder) } else { Root(rootBuilder: rootBuilder, itemBuilder: itemBuilder) }
		        }
		        func __safeDI_itemBuilder(__safeDI_entered: __safeDI_Entered<Item.SafeDIMockConfiguration>) -> Item {
		            let __safeDI_itemBuilder__overrides__entered = __safeDI_entered.isLeftOut ? __safeDI_enteredSendable.leavingOut.enteringNearest(__safeDI_entered.configuration) : __safeDI_enteredSendable.enteringNearest(__safeDI_entered.configuration)
		            let itemBuilder = SendableInstantiator<Item> { __safeDI_itemBuilder_(__safeDI_entered: __safeDI_itemBuilder__overrides__entered.leavingOut.entering(1, Item.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if __safeDI_entered.isLeftOut { Item(itemBuilder: itemBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(itemBuilder, __safeDI_entered.configuration.title()) } else { Item(itemBuilder: itemBuilder, title: __safeDI_entered.configuration.title()) }
		        }
		        @Sendable nonisolated func __safeDI_itemBuilder_(__safeDI_entered: __safeDI_SendableEntered<Item.SafeDIMockConfiguration>) -> Item {
		            let itemBuilder = SendableInstantiator<Item> { __safeDI_itemBuilder_(__safeDI_entered: __safeDI_entered.leavingOut.entering(1, Item.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if __safeDI_entered.isLeftOut { Item(itemBuilder: itemBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(itemBuilder, __safeDI_entered.configuration.title()) } else { Item(itemBuilder: itemBuilder, title: __safeDI_entered.configuration.title()) }
		        }
		        let rootBuilder = Instantiator<Root> { __safeDI_rootBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.rootBuilder)) }
		        let itemBuilder = Instantiator<Item> { __safeDI_itemBuilder(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.itemBuilder)) }
		        return Root(rootBuilder: rootBuilder, itemBuilder: itemBuilder)
		    }
		}
		#endif

		#if DEBUG
		extension Root {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            itemBuilder: Item.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Instantiator<Root>, Instantiator<Item>) -> Root)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                itemBuilder: itemBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var itemBuilder: Item.SafeDIMockConfiguration { __safeDI_storage.itemBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<Root>, Instantiator<Item>) -> Root)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                itemBuilder: Item.SafeDIMockConfiguration,
		                safeDIBuilder: ((Instantiator<Root>, Instantiator<Item>) -> Root)?
		            ) {
		                self.itemBuilder = itemBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let itemBuilder: Item.SafeDIMockConfiguration
		            let safeDIBuilder: ((Instantiator<Root>, Instantiator<Item>) -> Root)?
		        }
		    }
		}
		#endif
		""")
	}

	@Test(arguments: NearestCopiedIntoSendableGroup.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenSendableGroupStartsFromCopyOfNearestPlace(shape: NearestCopiedIntoSendableGroup) async throws {
		let reports = try await MockKindsAcceptance.expectLaidOutValuesEqualWalks(fixtureFiles: shape.fixtureFiles, probes: shape.probes, filesToDelete: &filesToDelete)
		#expect(reports.filter(\.isMockRoot).map(\.everyRefusal) == [[]])
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
	}

	/// A function outside every `@Sendable` function that builds one whose group looks up the nearest place of the
	/// function's own type (`MockEnteredSlots.handsNearestOfItsTypeIntoSendableFunctionByDeclaration`).
	enum NearestCopiedIntoSendableGroup: String, CaseIterable {
		/// A plain loop builds `Page`, whose `@Sendable` `Panel` builds `Page` again on a cycle of the two.
		case typeSendableCycleBuildsAgain
		/// A plain loop builds `Item`, which builds itself again in a `@Sendable` function.
		case sendableBuilderOfOwnType
		/// As `sendableBuilderOfOwnType`, where `Item` takes a default-valued parameter, so its place may be entered left out.
		case sendableBuilderOfOwnTypeEnteredLeftOut
		/// As `sendableBuilderOfOwnType`, beside a loop of builders `Root` builds, whose members are not the `@Sendable` `Item`.
		case sendableBuilderOfOwnTypeBesideLoopOfBuilders

		var fixtureFiles: [String: String] {
			switch self {
			case .typeSendableCycleBuildsAgain:
				[
					"Screen.swift": """
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(flow: Flow) {
					        self.flow = flow
					    }

					    @Instantiated let flow: Flow
					}
					""",
					"Flow.swift": """
					@Instantiable
					public final class Flow: Instantiable {
					    public init(flowBuilder: Instantiator<Flow>, pageBuilder: Instantiator<Page>) {
					        self.flowBuilder = flowBuilder
					        self.pageBuilder = pageBuilder
					    }

					    @Instantiated let flowBuilder: Instantiator<Flow>
					    @Instantiated let pageBuilder: Instantiator<Page>
					}
					""",
					"Page.swift": """
					@Instantiable
					public final class Page: Instantiable, Sendable {
					    public init(panelBuilder: SendableInstantiator<Panel>) {
					        self.panelBuilder = panelBuilder
					    }

					    @Instantiated let panelBuilder: SendableInstantiator<Panel>
					}
					""",
					"Panel.swift": """
					@Instantiable
					public final class Panel: Instantiable, Sendable {
					    public init(pageBuilder: SendableInstantiator<Page>) {
					        self.pageBuilder = pageBuilder
					    }

					    @Instantiated let pageBuilder: SendableInstantiator<Page>
					}
					""",
				]
			case .sendableBuilderOfOwnTypeBesideLoopOfBuilders:
				[
					"Root.swift": """
					@Instantiable(generateMock: true)
					public final class Root: Instantiable {
					    public init(rootBuilder: Instantiator<Root>, itemBuilder: Instantiator<Item>, aBuilder: Instantiator<A>, bBuilder: Instantiator<B>) {
					        self.rootBuilder = rootBuilder
					        self.itemBuilder = itemBuilder
					        self.aBuilder = aBuilder
					        self.bBuilder = bBuilder
					    }

					    @Instantiated let rootBuilder: Instantiator<Root>
					    @Instantiated let itemBuilder: Instantiator<Item>
					    @Instantiated let aBuilder: Instantiator<A>
					    @Instantiated let bBuilder: Instantiator<B>
					}
					""",
					"Item.swift": """
					@Instantiable
					public final class Item: Instantiable, Sendable {
					    public init(itemBuilder: SendableInstantiator<Item>) {
					        self.itemBuilder = itemBuilder
					    }

					    @Instantiated let itemBuilder: SendableInstantiator<Item>
					}
					""",
					"A.swift": """
					@Instantiable
					public final class A: Instantiable {
					    public init(bBuilder: Instantiator<B>) {
					        self.bBuilder = bBuilder
					    }

					    @Received let bBuilder: Instantiator<B>
					}
					""",
					"B.swift": """
					@Instantiable
					public final class B: Instantiable {
					    public init(aBuilder: Instantiator<A>) {
					        self.aBuilder = aBuilder
					    }

					    @Received let aBuilder: Instantiator<A>
					}
					""",
				]
			case .sendableBuilderOfOwnType, .sendableBuilderOfOwnTypeEnteredLeftOut:
				[
					"Root.swift": """
					@Instantiable(generateMock: true)
					public final class Root: Instantiable {
					    public init(rootBuilder: Instantiator<Root>, itemBuilder: Instantiator<Item>) {
					        self.rootBuilder = rootBuilder
					        self.itemBuilder = itemBuilder
					    }

					    @Instantiated let rootBuilder: Instantiator<Root>
					    @Instantiated let itemBuilder: Instantiator<Item>
					}
					""",
					"Item.swift": self == .sendableBuilderOfOwnType ? """
					@Instantiable
					public final class Item: Instantiable, Sendable {
					    public init(itemBuilder: SendableInstantiator<Item>) {
					        self.itemBuilder = itemBuilder
					    }

					    @Instantiated let itemBuilder: SendableInstantiator<Item>
					}
					""" : """
					@Instantiable
					public final class Item: Instantiable, Sendable {
					    public init(itemBuilder: SendableInstantiator<Item>, title: String = "item") {
					        self.itemBuilder = itemBuilder
					        self.title = title
					    }

					    @Instantiated let itemBuilder: SendableInstantiator<Item>
					    let title: String
					}
					""",
				]
			}
		}

		var probes: [DifferentialValueProbe] {
			switch self {
			case .typeSendableCycleBuildsAgain:
				[
					DifferentialValueProbe("Screen.mock()"),
					DifferentialValueProbe(name: "page inside", expression: #"Screen.mock().flow.pageBuilder.instantiate().panelBuilder.instantiate().pageBuilder.instantiate()"#),
					DifferentialValueProbe(name: "page inside of second lap", expression: #"Screen.mock().flow.flowBuilder.instantiate().pageBuilder.instantiate().panelBuilder.instantiate().pageBuilder.instantiate().panelBuilder.instantiate()"#),
					DifferentialValueProbe(name: "overridden", expression: #"Screen.mock(safeDIOverrides: .init(flow: .init(pageBuilder: .init(panelBuilder: .init({ Panel(pageBuilder: $0) }), { Page(panelBuilder: $0) })))).flow.flowBuilder.instantiate().pageBuilder.instantiate().panelBuilder.instantiate().pageBuilder.instantiate()"#),
				]
			case .sendableBuilderOfOwnType:
				[
					DifferentialValueProbe("Root.mock()"),
					DifferentialValueProbe(name: "item inside", expression: "Root.mock().itemBuilder.instantiate().itemBuilder.instantiate().itemBuilder.instantiate()"),
					DifferentialValueProbe(name: "item inside of second lap", expression: "Root.mock().rootBuilder.instantiate().rootBuilder.instantiate().itemBuilder.instantiate().itemBuilder.instantiate()"),
					DifferentialValueProbe(name: "overridden", expression: "Root.mock(safeDIOverrides: .init(rootBuilder: .init(itemBuilder: .init({ Item(itemBuilder: $0) })))).rootBuilder.instantiate().itemBuilder.instantiate().itemBuilder.instantiate()"),
				]
			case .sendableBuilderOfOwnTypeBesideLoopOfBuilders:
				[
					DifferentialValueProbe("Root.mock()"),
					DifferentialValueProbe(name: "item inside of first lap", expression: "Root.mock().rootBuilder.instantiate().itemBuilder.instantiate().itemBuilder.instantiate()"),
					DifferentialValueProbe(name: "a lap of the loop", expression: "Root.mock().aBuilder.instantiate().bBuilder.instantiate().aBuilder.instantiate()"),
				]
			case .sendableBuilderOfOwnTypeEnteredLeftOut:
				[
					DifferentialValueProbe("Root.mock()"),
					DifferentialValueProbe(name: "item inside", expression: #"Root.mock(safeDIOverrides: .init(itemBuilder: .init(title: "first"))).itemBuilder.instantiate().itemBuilder.instantiate().itemBuilder.instantiate()"#),
					DifferentialValueProbe(name: "item inside of first lap", expression: #"Root.mock(safeDIOverrides: .init(rootBuilder: .init(itemBuilder: .init(title: "lap")))).rootBuilder.instantiate().itemBuilder.instantiate().itemBuilder.instantiate()"#),
					DifferentialValueProbe(name: "item inside of lap left out", expression: #"Root.mock(safeDIOverrides: .init(rootBuilder: .init(itemBuilder: .init(title: "lap")))).rootBuilder.instantiate().rootBuilder.instantiate().itemBuilder.instantiate().itemBuilder.instantiate()"#),
					DifferentialValueProbe(name: "overridden", expression: #"Root.mock(safeDIOverrides: .init(itemBuilder: .init({ itemBuilder, _ in Item(itemBuilder: itemBuilder, title: "overridden") }))).itemBuilder.instantiate().itemBuilder.instantiate()"#),
				]
			}
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsOverrideIntoLocalBeforeWrapper_whenActorAndClassBuildSameInstantiatorOfLeaf() async throws {
		// The actor is sent the `Instantiator` it builds, so the instantiator's closure captures a local the override is read
		// into, which is `Sendable`, and not the actor's configuration, which is not. The class's instantiator is the same
		// node of the world, so its closure reads a local too.
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: Self.sharedWrapperFixture(buildsClassFirst: false, leafIsSendable: false), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}

		#expect(reports.filter { $0.isMockRoot && $0.root == "Root" }.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            a: A.SafeDIMockConfiguration = .init(),
		            b: B.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                a: a,
		                b: b
		            )
		        }

		        var a: A.SafeDIMockConfiguration { __safeDI_storage.a }
		        var b: B.SafeDIMockConfiguration { __safeDI_storage.b }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                a: A.SafeDIMockConfiguration,
		                b: B.SafeDIMockConfiguration
		            ) {
		                self.a = a
		                self.b = b
		            }

		            let a: A.SafeDIMockConfiguration
		            let b: B.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_leafBuilder(safeDIOverrides: (() -> Leaf)?) -> Leaf {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder() } else { Leaf() }
		        }
		        func __safeDI_a(safeDIOverrides: A.SafeDIMockConfiguration) -> A {
		            let __safeDI_leafBuilder__safeDIBuilder = safeDIOverrides.leafBuilder
		            let leafBuilder = Instantiator<Leaf> {
		                __safeDI_leafBuilder(safeDIOverrides: __safeDI_leafBuilder__safeDIBuilder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(leafBuilder) } else { A(leafBuilder: leafBuilder) }
		        }
		        let a: A = __safeDI_a(safeDIOverrides: safeDIOverrides.a)
		        func __safeDI_b(safeDIOverrides: B.SafeDIMockConfiguration) -> B {
		            let __safeDI_leafBuilder__safeDIBuilder = safeDIOverrides.leafBuilder
		            let leafBuilder = Instantiator<Leaf> {
		                __safeDI_leafBuilder(safeDIOverrides: __safeDI_leafBuilder__safeDIBuilder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(leafBuilder) } else { B(leafBuilder: leafBuilder) }
		        }
		        let b: B = __safeDI_b(safeDIOverrides: safeDIOverrides.b)
		        return Root(a: a, b: b)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Root+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsEachOverrideIntoLocalBeforeItsWrapper_whenActorBuildsEveryKindOfWrapper() async throws {
		// An actor built with its hand-written mock is sent nothing the mock builds, so its instantiator's closure reads the
		// configuration its function was handed, as the walk's does.
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: Self.wrapperFixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}

		#expect(reports.filter { $0.isMockRoot && $0.root == "Root" }.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            store: Store.SafeDIMockConfiguration = .init(),
		            mockedStore: MockedStore.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                store: store,
		                mockedStore: mockedStore
		            )
		        }

		        var store: Store.SafeDIMockConfiguration { __safeDI_storage.store }
		        var mockedStore: MockedStore.SafeDIMockConfiguration { __safeDI_storage.mockedStore }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                store: Store.SafeDIMockConfiguration,
		                mockedStore: MockedStore.SafeDIMockConfiguration
		            ) {
		                self.store = store
		                self.mockedStore = mockedStore
		            }

		            let store: Store.SafeDIMockConfiguration
		            let mockedStore: MockedStore.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_lazyLeaf(safeDIOverrides: (() -> Leaf)?) -> Leaf {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder() } else { Leaf() }
		        }
		        func __safeDI_serviceBuilder(safeDIOverrides: (() -> AnyService)?) -> AnyService {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder() } else { AnyService(DefaultService()) }
		        }
		        func __safeDI_store(safeDIOverrides: Store.SafeDIMockConfiguration) -> Store {
		            let __safeDI_workerBuilder__overrides = safeDIOverrides.workerBuilder
		            let workerBuilder = Instantiator<Worker> {
		                Worker.__safeDI_mockBuilder(safeDIOverrides: __safeDI_workerBuilder__overrides)
		            }
		            let __safeDI_lazyLeaf__safeDIBuilder = safeDIOverrides.lazyLeaf
		            let lazyLeaf = LazilyInstantiated<Leaf> {
		                __safeDI_lazyLeaf(safeDIOverrides: __safeDI_lazyLeaf__safeDIBuilder)
		            }
		            let __safeDI_serviceBuilder__safeDIBuilder = safeDIOverrides.serviceBuilder
		            let serviceBuilder = ErasedInstantiator<(), AnyService> {
		                __safeDI_serviceBuilder(safeDIOverrides: __safeDI_serviceBuilder__safeDIBuilder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(workerBuilder, lazyLeaf, serviceBuilder) } else { Store(workerBuilder: workerBuilder, lazyLeaf: lazyLeaf, serviceBuilder: serviceBuilder) }
		        }
		        let store: Store = __safeDI_store(safeDIOverrides: safeDIOverrides.store)
		        func __safeDI_mockedStore(safeDIOverrides: MockedStore.SafeDIMockConfiguration) -> MockedStore {
		            let leafBuilder = Instantiator<Leaf> {
		                __safeDI_lazyLeaf(safeDIOverrides: safeDIOverrides.leafBuilder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(leafBuilder) } else { MockedStore.mock(leafBuilder: leafBuilder) }
		        }
		        let mockedStore: MockedStore = __safeDI_mockedStore(safeDIOverrides: safeDIOverrides.mockedStore)
		        return Root(store: store, mockedStore: mockedStore)
		    }
		}
		#endif

		#if DEBUG
		extension Worker {
		    static func __safeDI_mockBuilder(safeDIOverrides: Worker.SafeDIMockConfiguration) -> Worker {
		        let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(leaf) } else { Worker(leaf: leaf) }
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Root+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsEachWrappersFunctionItsLocal_whenMockedTypeIsActor() async throws {
		// `mock()`'s own body binds each local, and hands it to the wrapper's function, which the body declares.
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: Self.wrapperFixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}

		#expect(reports.filter { $0.isMockRoot && $0.root == "Store" }.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Store+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Store {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            workerBuilder: Worker.SafeDIMockConfiguration = .init(),
		            lazyLeaf: (@Sendable () -> Leaf)? = nil,
		            serviceBuilder: (@Sendable () -> AnyService)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                workerBuilder: workerBuilder,
		                lazyLeaf: lazyLeaf,
		                serviceBuilder: serviceBuilder
		            )
		        }

		        var workerBuilder: Worker.SafeDIMockConfiguration { __safeDI_storage.workerBuilder }
		        var lazyLeaf: (@Sendable () -> Leaf)? { __safeDI_storage.lazyLeaf }
		        var serviceBuilder: (@Sendable () -> AnyService)? { __safeDI_storage.serviceBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                workerBuilder: Worker.SafeDIMockConfiguration,
		                lazyLeaf: (@Sendable () -> Leaf)?,
		                serviceBuilder: (@Sendable () -> AnyService)?
		            ) {
		                self.workerBuilder = workerBuilder
		                self.lazyLeaf = lazyLeaf
		                self.serviceBuilder = serviceBuilder
		            }

		            let workerBuilder: Worker.SafeDIMockConfiguration
		            let lazyLeaf: (@Sendable () -> Leaf)?
		            let serviceBuilder: (@Sendable () -> AnyService)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Store {
		        let __safeDI_workerBuilder__overrides = safeDIOverrides.workerBuilder
		        func __safeDI_workerBuilder(safeDIOverrides: Worker.SafeDIMockConfiguration) -> Worker {
		            let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(leaf) } else { Worker(leaf: leaf) }
		        }
		        let workerBuilder = Instantiator<Worker> {
		            __safeDI_workerBuilder(safeDIOverrides: __safeDI_workerBuilder__overrides)
		        }
		        let __safeDI_lazyLeaf__safeDIBuilder = safeDIOverrides.lazyLeaf
		        func __safeDI_lazyLeaf(safeDIOverrides: (() -> Leaf)?) -> Leaf {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder() } else { Leaf() }
		        }
		        let lazyLeaf = LazilyInstantiated<Leaf> {
		            __safeDI_lazyLeaf(safeDIOverrides: __safeDI_lazyLeaf__safeDIBuilder)
		        }
		        let __safeDI_serviceBuilder__safeDIBuilder = safeDIOverrides.serviceBuilder
		        func __safeDI_serviceBuilder(safeDIOverrides: (() -> AnyService)?) -> AnyService {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder() } else { AnyService(DefaultService()) }
		        }
		        let serviceBuilder = ErasedInstantiator<(), AnyService> {
		            __safeDI_serviceBuilder(safeDIOverrides: __safeDI_serviceBuilder__safeDIBuilder)
		        }
		        return Store(workerBuilder: workerBuilder, lazyLeaf: lazyLeaf, serviceBuilder: serviceBuilder)
		    }
		}
		#endif

		#if DEBUG
		extension Store {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            workerBuilder: Worker.SafeDIMockConfiguration = .init(),
		            lazyLeaf: (@Sendable () -> Leaf)? = nil,
		            serviceBuilder: (@Sendable () -> AnyService)? = nil,
		            _ safeDIBuilder: ((sending Instantiator<Worker>, sending LazilyInstantiated<Leaf>, sending ErasedInstantiator<(), AnyService>) -> Store)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                workerBuilder: workerBuilder,
		                lazyLeaf: lazyLeaf,
		                serviceBuilder: serviceBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var workerBuilder: Worker.SafeDIMockConfiguration { __safeDI_storage.workerBuilder }
		        var lazyLeaf: (@Sendable () -> Leaf)? { __safeDI_storage.lazyLeaf }
		        var serviceBuilder: (@Sendable () -> AnyService)? { __safeDI_storage.serviceBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((sending Instantiator<Worker>, sending LazilyInstantiated<Leaf>, sending ErasedInstantiator<(), AnyService>) -> Store)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                workerBuilder: Worker.SafeDIMockConfiguration,
		                lazyLeaf: (@Sendable () -> Leaf)?,
		                serviceBuilder: (@Sendable () -> AnyService)?,
		                safeDIBuilder: ((sending Instantiator<Worker>, sending LazilyInstantiated<Leaf>, sending ErasedInstantiator<(), AnyService>) -> Store)?
		            ) {
		                self.workerBuilder = workerBuilder
		                self.lazyLeaf = lazyLeaf
		                self.serviceBuilder = serviceBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let workerBuilder: Worker.SafeDIMockConfiguration
		            let lazyLeaf: (@Sendable () -> Leaf)?
		            let serviceBuilder: (@Sendable () -> AnyService)?
		            let safeDIBuilder: ((sending Instantiator<Worker>, sending LazilyInstantiated<Leaf>, sending ErasedInstantiator<(), AnyService>) -> Store)?
		        }
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Store+SafeDIMock.swift"] ?? "")")
	}

	@Test(arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsEachOverrideWhereItAloneIsSet_whenActorAndClassBuildSameInstantiatorOfLeaf(buildsClassFirst: Bool, leafIsSendable: Bool) async throws {
		// The generated mock is compiled as it ships, with a leaf that is `Sendable` and one that is not, and with the
		// actor or the class built first. The override is set through both, through the actor alone, and through the class
		// alone.
		let fixture = Self.sharedWrapperFixture(buildsClassFirst: buildsClassFirst, leafIsSendable: leafIsSendable)
		let (output, _) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		let throughActor = "a: .init(leafBuilder: { Leaf(marker: \"a.leafBuilder\") })"
		let throughClass = "b: .init(leafBuilder: { Leaf(marker: \"b.leafBuilder\") })"
		let throughBoth = (buildsClassFirst ? [throughClass, throughActor] : [throughActor, throughClass]).joined(separator: ", ")
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			probes: [
				DifferentialValueProbe("Root.mock()"),
				DifferentialValueProbe(name: "overridden through both", expression: "Root.mock(safeDIOverrides: .init(\(throughBoth)))"),
				DifferentialValueProbe(name: "overridden through the actor", expression: "Root.mock(safeDIOverrides: .init(\(throughActor)))"),
				DifferentialValueProbe(name: "overridden through the class", expression: "Root.mock(safeDIOverrides: .init(\(throughClass)))"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		// Each override is read where it alone is set: the other place builds its leaf.
		let described = description.components(separatedBy: "probe ")
		for (probe, markers) in [("overridden through both", ["a.leafBuilder", "b.leafBuilder"]), ("overridden through the actor", ["a.leafBuilder", "built"]), ("overridden through the class", ["b.leafBuilder", "built"])] {
			let description = described.first { $0.hasPrefix(probe) } ?? ""
			for marker in markers {
				#expect(description.contains("\"\(marker)\""), "No value of \(probe) is marked \(marker):\n\(description)")
			}
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenActorBuildsEveryKindOfWrapperAndEachIsOverridden() async throws {
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: Self.wrapperFixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, _) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: Self.wrapperFixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		// The two write other text, so the comparison is of two programs.
		#expect(output.mockFiles["Root+SafeDIMock.swift"] != walkOutput.mockFiles["Root+SafeDIMock.swift"])
		let store = """
		.init(\
		workerBuilder: .init(leaf: { marked(Leaf(), "workerBuilder.leaf") }, { marked(Worker(leaf: $0), "workerBuilder") }), \
		lazyLeaf: { marked(Leaf(), "lazyLeaf") }, \
		serviceBuilder: { AnyService(marked(DefaultService(), "serviceBuilder")) })
		"""
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: Self.wrapperFixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: Self.wrapperFixture, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: [
				DifferentialValueProbe("Root.mock()"),
				DifferentialValueProbe(name: "overridden root", expression: "Root.mock(safeDIOverrides: .init(store: \(store), mockedStore: .init(leafBuilder: { marked(Leaf(), \"mockedStore.leafBuilder\") })))"),
				DifferentialValueProbe("Store.mock()"),
				DifferentialValueProbe(name: "overridden actor root", expression: "Store.mock(safeDIOverrides: \(store))"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
		// The comparator calls no `ErasedInstantiator`, so the erased wrapper's override is compared as present only.
		for marker in ["workerBuilder", "workerBuilder.leaf", "lazyLeaf", "mockedStore.leafBuilder"] {
			#expect(comparison.featureDescription.contains("\"\(marker)\""), "No value is marked \(marker):\n\(comparison.featureDescription)")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_namesLocalApartAsTheWalk_whenSiblingTakesNameOfLocalActorsWrapperReads() async throws {
		// The override of the actor's instantiator is read into a local named as the function a sibling would be built in,
		// which the records name apart as the walk does, with a `_` appended.
		let fixture = [
			"""
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(store: Store) {
			        self.store = store
			    }

			    @Instantiated let store: Store
			}
			""",
			"""
			@Instantiable
			public actor Store: Instantiable {
			    public init(leafBuilder: Instantiator<Leaf>, leafBuilder__safeDIBuilder: Leaf) {
			        self.leafBuilder = leafBuilder
			        self.leafBuilder__safeDIBuilder = leafBuilder__safeDIBuilder
			    }

			    @Instantiated let leafBuilder: Instantiator<Leaf>
			    @Instantiated let leafBuilder__safeDIBuilder: Leaf
			}
			""",
			"""
			@Instantiable
			public final class Leaf: Instantiable {
			    public init() {}
			}
			""",
		]
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}

		#expect(reports.filter(\.isMockRoot).map(\.everyRefusal) == [[]])
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		// The records hand the actor's function its configuration, as they hand every function its overrides, and read the
		// instantiator's override into the local the walk names, before the instantiator's closure captures it.
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            store: Store.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                store: store
		            )
		        }

		        var store: Store.SafeDIMockConfiguration { __safeDI_storage.store }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                store: Store.SafeDIMockConfiguration
		            ) {
		                self.store = store
		            }

		            let store: Store.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_leafBuilder(safeDIOverrides: (() -> Leaf)?) -> Leaf {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder() } else { Leaf() }
		        }
		        func __safeDI_store(safeDIOverrides: Store.SafeDIMockConfiguration) -> Store {
		            let __safeDI_leafBuilder__safeDIBuilder_ = safeDIOverrides.leafBuilder
		            let leafBuilder = Instantiator<Leaf> {
		                __safeDI_leafBuilder(safeDIOverrides: __safeDI_leafBuilder__safeDIBuilder_)
		            }
		            let leafBuilder__safeDIBuilder = if let safeDIBuilder = safeDIOverrides.leafBuilder__safeDIBuilder { safeDIBuilder() } else { Leaf() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(leafBuilder, leafBuilder__safeDIBuilder) } else { Store(leafBuilder: leafBuilder, leafBuilder__safeDIBuilder: leafBuilder__safeDIBuilder) }
		        }
		        let store: Store = __safeDI_store(safeDIOverrides: safeDIOverrides.store)
		        return Root(store: store)
		    }
		}
		#endif
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutLocalNamedApart_whenNodeOutsideActorTakesNameOfLocalActorsWrapperReads() async throws {
		// The local's name is taken by a node the actor does not build: the records name the local apart from every node's
		// label and function.
		let fixture = [
			"""
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(store: Store, shelf: Shelf) {
			        self.store = store
			        self.shelf = shelf
			    }

			    @Instantiated let store: Store
			    @Instantiated let shelf: Shelf
			}
			""",
			"""
			@Instantiable
			public actor Store: Instantiable {
			    public init(leafBuilder: Instantiator<Leaf>) {
			        self.leafBuilder = leafBuilder
			    }

			    @Instantiated let leafBuilder: Instantiator<Leaf>
			}
			""",
			"""
			@Instantiable
			public final class Shelf: Instantiable {
			    public init(leafBuilder__safeDIBuilder: Leaf) {
			        self.leafBuilder__safeDIBuilder = leafBuilder__safeDIBuilder
			    }

			    @Instantiated let leafBuilder__safeDIBuilder: Leaf
			}
			""",
			"""
			@Instantiable
			public final class Leaf: Instantiable {
			    public init() {}
			}
			""",
		]
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}

		#expect(reports.filter(\.isMockRoot).map(\.everyRefusal) == [[]])
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            store: Store.SafeDIMockConfiguration = .init(),
		            shelf: Shelf.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                store: store,
		                shelf: shelf
		            )
		        }

		        var store: Store.SafeDIMockConfiguration { __safeDI_storage.store }
		        var shelf: Shelf.SafeDIMockConfiguration { __safeDI_storage.shelf }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                store: Store.SafeDIMockConfiguration,
		                shelf: Shelf.SafeDIMockConfiguration
		            ) {
		                self.store = store
		                self.shelf = shelf
		            }

		            let store: Store.SafeDIMockConfiguration
		            let shelf: Shelf.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_leafBuilder(safeDIOverrides: (() -> Leaf)?) -> Leaf {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder() } else { Leaf() }
		        }
		        func __safeDI_store(safeDIOverrides: Store.SafeDIMockConfiguration) -> Store {
		            let __safeDI_leafBuilder__safeDIBuilder_ = safeDIOverrides.leafBuilder
		            let leafBuilder = Instantiator<Leaf> {
		                __safeDI_leafBuilder(safeDIOverrides: __safeDI_leafBuilder__safeDIBuilder_)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(leafBuilder) } else { Store(leafBuilder: leafBuilder) }
		        }
		        let store: Store = __safeDI_store(safeDIOverrides: safeDIOverrides.store)
		        func __safeDI_shelf(safeDIOverrides: Shelf.SafeDIMockConfiguration) -> Shelf {
		            let leafBuilder__safeDIBuilder = if let safeDIBuilder = safeDIOverrides.leafBuilder__safeDIBuilder { safeDIBuilder() } else { Leaf() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(leafBuilder__safeDIBuilder) } else { Shelf(leafBuilder__safeDIBuilder: leafBuilder__safeDIBuilder) }
		        }
		        let shelf: Shelf = __safeDI_shelf(safeDIOverrides: safeDIOverrides.shelf)
		        return Root(store: store, shelf: shelf)
		    }
		}
		#endif
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesOverrideToFunctionWithoutLocal_whenActorBuildsNodeReadingRename() async throws {
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: Self.renameReaderFixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}

		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true, true])
		#expect(output.mockFiles["Shelf+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Shelf {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            source: (@Sendable () -> Source)? = nil,
		            reader: (@Sendable (Source) -> Reader)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                source: source,
		                reader: reader
		            )
		        }

		        var source: (@Sendable () -> Source)? { __safeDI_storage.source }
		        var reader: (@Sendable (Source) -> Reader)? { __safeDI_storage.reader }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                source: (@Sendable () -> Source)?,
		                reader: (@Sendable (Source) -> Reader)?
		            ) {
		                self.source = source
		                self.reader = reader
		            }

		            let source: (@Sendable () -> Source)?
		            let reader: (@Sendable (Source) -> Reader)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Shelf {
		        let source = if let safeDIBuilder = safeDIOverrides.source { safeDIBuilder() } else { Source() }
		        func __safeDI_reader() -> Reader {
		            let namedSource: Source = source // Declared as Reader.namedSource
		            return if let safeDIBuilder = safeDIOverrides.reader { safeDIBuilder(namedSource) } else { Reader(namedSource: namedSource) }
		        }
		        let reader: Reader = __safeDI_reader()
		        return Shelf(source: source, reader: reader)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Shelf+SafeDIMock.swift"] ?? "")")
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: Self.renameReaderFixture, generatedFiles: #require(output.generatedFiles)),
			probes: [
				DifferentialValueProbe("Shelf.mock()"),
				DifferentialValueProbe(name: "overridden reader", expression: "Shelf.mock(safeDIOverrides: .init(reader: { marked(Reader(namedSource: $0), \"reader\") }))"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		#expect(description.contains("\"reader\""), "No value is marked reader:\n\(description)")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// A root that builds an actor in place and through an `Instantiator`, and the actor's own mock. The actor takes a
	/// configured argument, a leaf argument and another actor it receives. Each class carries a marker an override's
	/// closure sets, and the received actor one its second initializer takes.
	/// A root that builds an actor and a class, each handed an `Instantiator` of one leaf it builds: the class first
	/// where `buildsClassFirst`, and a leaf that is a `Sendable` struct where `leafIsSendable`, and a class otherwise.
	/// An actor whose argument builds the actor again through an `Instantiator`.
	private static let actorOnCycleFixture = [
		"""
		@Instantiable(generateMock: true)
		public actor Store: Instantiable {
		    public init(worker: Worker) {
		        self.worker = worker
		    }

		    @Instantiated let worker: Worker
		}
		""",
		"""
		@Instantiable
		public final class Worker: Instantiable {
		    public init(storeBuilder: Instantiator<Store>) {
		        self.storeBuilder = storeBuilder
		    }

		    @Instantiated let storeBuilder: Instantiator<Store>
		}
		""",
	]

	private static func sharedWrapperFixture(buildsClassFirst: Bool, leafIsSendable: Bool) -> [String: String] {
		let properties = buildsClassFirst ? [("b", "B"), ("a", "A")] : [("a", "A"), ("b", "B")]
		return [
			"A.swift": """
			@Instantiable
			public actor A: Instantiable {
			    public init(leafBuilder: Instantiator<Leaf>) {
			        self.leafBuilder = leafBuilder
			    }

			    @Instantiated let leafBuilder: Instantiator<Leaf>
			}
			""",
			"B.swift": """
			@Instantiable
			public final class B: Instantiable {
			    public init(leafBuilder: Instantiator<Leaf>) {
			        self.leafBuilder = leafBuilder
			    }

			    @Instantiated let leafBuilder: Instantiator<Leaf>
			}
			""",
			"Leaf.swift": """
			@Instantiable
			public \(leafIsSendable ? "struct Leaf: Instantiable, Sendable" : "final class Leaf: Instantiable") {
			    public init() {
			        marker = "built"
			    }

			    public init(marker: String) {
			        self.marker = marker
			    }

			    public let marker: String
			}
			""",
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(\(properties.map { "\($0.0): \($0.1)" }.joined(separator: ", "))) {
			        self.a = a
			        self.b = b
			    }

			\(properties.map { "    @Instantiated let \($0.0): \($0.1)" }.joined(separator: "\n"))
			}
			""",
		]
	}

	/// A root that builds an actor handed each kind of wrapper it builds, one of a type that builds a child, and an actor
	/// built with its hand-written mock; the first actor has a mock of its own.
	private static let wrapperFixture: [String: String] = [
		"Leaf.swift": """
		@Instantiable
		public final class Leaf: Instantiable, Marked {
		    public init() {}

		    public var marker = "built"
		}
		""",
		"Marked.swift": """
		public protocol Marked: AnyObject {
		    var marker: String { get set }
		}

		public func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {
		    value.marker = marker
		    return value
		}
		""",
		"MockedStore.swift": """
		@Instantiable
		public actor MockedStore: Instantiable {
		    public init(leafBuilder: Instantiator<Leaf>) {
		        self.leafBuilder = leafBuilder
		        marker = "built"
		    }

		    public static func mock(leafBuilder: Instantiator<Leaf>) -> MockedStore {
		        MockedStore(marker: leafBuilder.instantiate().marker)
		    }

		    private init(marker: String) {
		        leafBuilder = Instantiator { Leaf() }
		        self.marker = marker
		    }

		    @Instantiated public let leafBuilder: Instantiator<Leaf>
		    public nonisolated let marker: String
		}
		""",
		"Root.swift": """
		@Instantiable(generateMock: true)
		public final class Root: Instantiable {
		    public init(store: Store, mockedStore: MockedStore) {
		        self.store = store
		        self.mockedStore = mockedStore
		    }

		    @Instantiated let store: Store
		    @Instantiated let mockedStore: MockedStore
		}
		""",
		"Service.swift": """
		public protocol Service {}

		public final class AnyService: Service {
		    public init(_ service: some Service) {
		        self.service = service
		    }

		    public let service: any Service
		}

		@Instantiable(fulfillingAdditionalTypes: [Service.self])
		public final class DefaultService: Service, Instantiable, Marked {
		    public init() {}

		    public var marker = "built"
		}
		""",
		"Store.swift": """
		@Instantiable(generateMock: true)
		public actor Store: Instantiable {
		    public init(workerBuilder: Instantiator<Worker>, lazyLeaf: LazilyInstantiated<Leaf>, serviceBuilder: ErasedInstantiator<(), AnyService>) {
		        self.workerBuilder = workerBuilder
		        self.lazyLeaf = lazyLeaf
		        self.serviceBuilder = serviceBuilder
		    }

		    @Instantiated public let workerBuilder: Instantiator<Worker>
		    @Instantiated public let lazyLeaf: LazilyInstantiated<Leaf>
		    @Instantiated(fulfilledByType: "DefaultService", erasedToConcreteExistential: true) public let serviceBuilder: ErasedInstantiator<(), AnyService>
		}
		""",
		"Worker.swift": """
		@Instantiable
		public final class Worker: Instantiable, Marked {
		    public init(leaf: Leaf) {
		        self.leaf = leaf
		    }

		    @Instantiated public let leaf: Leaf
		    public var marker = "built"
		}
		""",
	]

	private static let renameReaderFixture: [String: String] = [
		"Marked.swift": """
		public protocol Marked: AnyObject {
		    var marker: String { get set }
		}

		public func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {
		    value.marker = marker
		    return value
		}
		""",
		"Shelf.swift": """
		@Instantiable(generateMock: true)
		public actor Shelf: Instantiable {
		    public init(source: Source, reader: Reader) {
		        self.source = source
		        self.reader = reader
		    }

		    @Instantiated let source: Source
		    @Instantiated let reader: Reader
		}
		""",
		"Source.swift": """
		@Instantiable
		public final class Source: Instantiable, Sendable {
		    public init() {}
		}
		""",
		"Reader.swift": """
		@Instantiable(generateMock: true)
		public final class Reader: Instantiable, Marked {
		    public init(namedSource: Source) {
		        self.namedSource = namedSource
		    }

		    @Received(fulfilledByDependencyNamed: "source", ofType: Source.self) let namedSource: Source
		    public var marker = "built"
		}
		""",
	]

	private static let fixture: [String: String] = [
		"Marked.swift": """
		public protocol Marked: AnyObject {
		    var marker: String { get set }
		}

		public func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {
		    value.marker = marker
		    return value
		}
		""",
		"Root.swift": """
		@Instantiable(generateMock: true)
		public final class Root: Instantiable {
		    public init(store: Store, counter: Counter, storeBuilder: Instantiator<Store>) {
		        self.store = store
		        self.counter = counter
		        self.storeBuilder = storeBuilder
		    }

		    @Instantiated let store: Store
		    @Instantiated let counter: Counter
		    @Instantiated let storeBuilder: Instantiator<Store>
		}
		""",
		"Counter.swift": """
		@Instantiable
		public actor Counter: Instantiable {
		    public init() {
		        marker = "built"
		    }

		    public init(marker: String) {
		        self.marker = marker
		    }

		    public nonisolated let marker: String
		}
		""",
		"Store.swift": """
		@Instantiable(generateMock: true)
		public actor Store: Instantiable {
		    public init(worker: Worker, leaf: Leaf, counter: Counter) {
		        self.worker = worker
		        self.leaf = leaf
		        self.counter = counter
		    }

		    @Instantiated let worker: Worker
		    @Instantiated let leaf: Leaf
		    @Received let counter: Counter
		}
		""",
		"Worker.swift": """
		@Instantiable
		public final class Worker: Instantiable, Marked {
		    public init(leaf: Leaf) {
		        self.leaf = leaf
		    }

		    @Instantiated let leaf: Leaf
		    public var marker = "built"
		}
		""",
		"Leaf.swift": """
		@Instantiable
		public final class Leaf: Instantiable, Marked {
		    public init() {}

		    public var marker = "built"
		}
		""",
	]

	/// What `body` returns with every internal mock root node records accept laid out from them, and the report of each
	/// mock root of the run, in the order of the roots' names.
	private static func layingOutMockRoots<Output>(
		filesToDelete: inout [URL],
		_ body: (inout [URL]) async throws -> Output,
	) async throws -> (Output, [NodeRecordsReport]) {
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		let output = try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await body(&filesMade)
		}
		continuation.finish()
		var reports = [NodeRecordsReport]()
		for await report in stream {
			reports.append(report)
		}
		return (output, reports.sorted { $0.root < $1.root })
	}
}
