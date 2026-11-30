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
		            let worker: Worker = __safeDI_worker(safeDIOverrides: safeDIOverrides.worker)
		            let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(worker, leaf, counter) } else { Store(worker: worker, leaf: leaf, counter: counter) }
		        }
		        func __safeDI_worker(safeDIOverrides: Worker.SafeDIMockConfiguration) -> Worker {
		            let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(leaf) } else { Worker(leaf: leaf) }
		        }
		        let store: Store = __safeDI_store(safeDIOverrides: safeDIOverrides.store)
		        let storeBuilder = Instantiator<Store> {
		            __safeDI_store(safeDIOverrides: safeDIOverrides.storeBuilder)
		        }
		        return Root(store: store, counter: counter, storeBuilder: storeBuilder)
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

	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenEveryPlaceOfActorsTreeIsOverridden() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: Self.fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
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
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: Self.fixture, generatedFiles: #require(output.generatedFiles)),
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
		// Nothing is described where compile verification is off.
		guard let description else { return }
		MockEndState.expectValues(description, """
		probe Root.mock()
		<1> Root
		  store: <2> Store
		    $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
		    worker: <3> Worker
		      leaf: <4> Leaf
		        marker: String "built"
		      marker: String "built"
		    leaf: <5> Leaf
		      marker: String "built"
		    counter: <6> Counter
		      $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
		      marker: String "built"
		  counter: <6> Counter (seen)
		  storeBuilder: <7> Instantiator<Store>
		    instantiate(): <8> Store
		      $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
		      worker: <9> Worker
		        leaf: <10> Leaf
		          marker: String "built"
		        marker: String "built"
		      leaf: <11> Leaf
		        marker: String "built"
		      counter: <6> Counter (seen)
		    instantiate() again: <12> Store
		      $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
		      worker: <13> Worker
		        leaf: <14> Leaf
		          marker: String "built"
		        marker: String "built"
		      leaf: <15> Leaf
		        marker: String "built"
		      counter: <6> Counter (seen)
		probe Root.mock().storeBuilder.instantiate()
		<1> Store
		  $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
		  worker: <2> Worker
		    leaf: <3> Leaf
		      marker: String "built"
		    marker: String "built"
		  leaf: <4> Leaf
		    marker: String "built"
		  counter: <5> Counter
		    $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
		    marker: String "built"
		probe overridden root
		<1> Root
		  store: <2> Store
		    $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
		    worker: <3> Worker
		      leaf: <4> Leaf
		        marker: String "store.worker.leaf"
		      marker: String "store.worker"
		    leaf: <5> Leaf
		      marker: String "store.leaf"
		    counter: <6> Counter
		      $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
		      marker: String "store’s own counter"
		  counter: <7> Counter
		    $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
		    marker: String "counter"
		  storeBuilder: <8> Instantiator<Store>
		    instantiate(): <9> Store
		      $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
		      worker: <10> Worker
		        leaf: <11> Leaf
		          marker: String "storeBuilder.worker.leaf"
		        marker: String "storeBuilder.worker"
		      leaf: <12> Leaf
		        marker: String "storeBuilder.leaf"
		      counter: <13> Counter
		        $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
		        marker: String "storeBuilder’s own counter"
		    instantiate() again: <14> Store
		      $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
		      worker: <15> Worker
		        leaf: <16> Leaf
		          marker: String "storeBuilder.worker.leaf"
		        marker: String "storeBuilder.worker"
		      leaf: <17> Leaf
		        marker: String "storeBuilder.leaf"
		      counter: <18> Counter
		        $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
		        marker: String "storeBuilder’s own counter"
		probe overridden instantiator
		<1> Store
		  $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
		  worker: <2> Worker
		    leaf: <3> Leaf
		      marker: String "storeBuilder.worker.leaf"
		    marker: String "storeBuilder.worker"
		  leaf: <4> Leaf
		    marker: String "storeBuilder.leaf"
		  counter: <5> Counter
		    $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
		    marker: String "storeBuilder’s own counter"
		probe Store.mock()
		<1> Store
		  $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
		  worker: <2> Worker
		    leaf: <3> Leaf
		      marker: String "built"
		    marker: String "built"
		  leaf: <4> Leaf
		    marker: String "built"
		  counter: <5> Counter
		    $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
		    marker: String "built"
		probe overridden actor root
		<1> Store
		  $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
		  worker: <2> Worker
		    leaf: <3> Leaf
		      marker: String "worker.leaf"
		    marker: String "worker"
		  leaf: <4> Leaf
		    marker: String "leaf"
		  counter: <5> Counter
		    $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
		    marker: String "counter"

		""")
		// Every override was read: each marks a value its closure built.
		for marker in ["counter", "store.leaf", "store.worker.leaf", "store.worker", "store’s own counter", "storeBuilder.leaf", "storeBuilder.worker.leaf", "storeBuilder.worker", "storeBuilder’s own counter", "leaf", "worker.leaf", "worker"] {
			#expect(description.contains("\"\(marker)\""), "No value is marked \(marker):\n\(description)")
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

		/// What the walk built for the shape’s probes, recorded where the walk and the mock laid out from node records agreed.
		var values: String {
			switch self {
			case .actorIsRoot:
				"""
				probe Store.mock()
				<1> Store
				  $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				  worker: <2> Worker
				    storeBuilder: <3> Instantiator<Store>
				      instantiate(): <4> Store
				        $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				        worker: <5> Worker
				          storeBuilder: <6> Instantiator<Store>
				            instantiate(): <7> Store
				              $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				              worker: <8> Worker
				                storeBuilder: <9> Instantiator<Store> (not called: Worker.storeBuilder is being called twice on this path)
				            instantiate() again: <10> Store
				              $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				              worker: <11> Worker
				                storeBuilder: <12> Instantiator<Store> (not called: Worker.storeBuilder is being called twice on this path)
				      instantiate() again: <13> Store
				        $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				        worker: <14> Worker
				          storeBuilder: <15> Instantiator<Store>
				            instantiate(): <16> Store
				              $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				              worker: <17> Worker
				                storeBuilder: <18> Instantiator<Store> (not called: Worker.storeBuilder is being called twice on this path)
				probe second lap
				<1> Store
				  $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				  worker: <2> Worker
				    storeBuilder: <3> Instantiator<Store>
				      instantiate(): <4> Store
				        $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				        worker: <5> Worker
				          storeBuilder: <6> Instantiator<Store>
				            instantiate(): <7> Store
				              $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				              worker: <8> Worker
				                storeBuilder: <9> Instantiator<Store> (not called: Worker.storeBuilder is being called twice on this path)
				            instantiate() again: <10> Store
				              $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				              worker: <11> Worker
				                storeBuilder: <12> Instantiator<Store> (not called: Worker.storeBuilder is being called twice on this path)
				      instantiate() again: <13> Store
				        $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				        worker: <14> Worker
				          storeBuilder: <15> Instantiator<Store>
				            instantiate(): <16> Store
				              $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				              worker: <17> Worker
				                storeBuilder: <18> Instantiator<Store> (not called: Worker.storeBuilder is being called twice on this path)
				probe overridden
				<1> Store
				  $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				  worker: <2> Worker
				    storeBuilder: <3> Instantiator<Store>
				      instantiate(): <4> Store
				        $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				        worker: <5> Worker
				          storeBuilder: <6> Instantiator<Store>
				            instantiate(): <7> Store
				              $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				              worker: <8> Worker
				                storeBuilder: <9> Instantiator<Store> (not called: Worker.storeBuilder is being called twice on this path)
				            instantiate() again: <10> Store
				              $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				              worker: <11> Worker
				                storeBuilder: <12> Instantiator<Store> (not called: Worker.storeBuilder is being called twice on this path)
				      instantiate() again: <13> Store
				        $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				        worker: <14> Worker
				          storeBuilder: <15> Instantiator<Store>
				            instantiate(): <16> Store
				              $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				              worker: <17> Worker
				                storeBuilder: <18> Instantiator<Store> (not called: Worker.storeBuilder is being called twice on this path)

				"""
			case .actorIsBeneathRoot:
				"""
				probe Root.mock()
				<1> Root
				  store: <2> Store
				    $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				    worker: <3> Worker
				      storeBuilder: <4> Instantiator<Store>
				        instantiate(): <5> Store
				          $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				          worker: <6> Worker
				            storeBuilder: <7> Instantiator<Store>
				              instantiate(): <8> Store
				                $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				                worker: <9> Worker
				                  storeBuilder: <10> Instantiator<Store> (not called: Worker.storeBuilder is being called twice on this path)
				              instantiate() again: <11> Store
				                $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				                worker: <12> Worker
				                  storeBuilder: <13> Instantiator<Store> (not called: Worker.storeBuilder is being called twice on this path)
				        instantiate() again: <14> Store
				          $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				          worker: <15> Worker
				            storeBuilder: <16> Instantiator<Store>
				              instantiate(): <17> Store
				                $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				                worker: <18> Worker
				                  storeBuilder: <19> Instantiator<Store> (not called: Worker.storeBuilder is being called twice on this path)
				probe Store.mock()
				<1> Store
				  $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				  worker: <2> Worker
				    storeBuilder: <3> Instantiator<Store>
				      instantiate(): <4> Store
				        $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				        worker: <5> Worker
				          storeBuilder: <6> Instantiator<Store>
				            instantiate(): <7> Store
				              $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				              worker: <8> Worker
				                storeBuilder: <9> Instantiator<Store> (not called: Worker.storeBuilder is being called twice on this path)
				            instantiate() again: <10> Store
				              $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				              worker: <11> Worker
				                storeBuilder: <12> Instantiator<Store> (not called: Worker.storeBuilder is being called twice on this path)
				      instantiate() again: <13> Store
				        $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				        worker: <14> Worker
				          storeBuilder: <15> Instantiator<Store>
				            instantiate(): <16> Store
				              $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				              worker: <17> Worker
				                storeBuilder: <18> Instantiator<Store> (not called: Worker.storeBuilder is being called twice on this path)
				probe second lap
				<1> Store
				  $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				  worker: <2> Worker
				    storeBuilder: <3> Instantiator<Store>
				      instantiate(): <4> Store
				        $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				        worker: <5> Worker
				          storeBuilder: <6> Instantiator<Store>
				            instantiate(): <7> Store
				              $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				              worker: <8> Worker
				                storeBuilder: <9> Instantiator<Store> (not called: Worker.storeBuilder is being called twice on this path)
				            instantiate() again: <10> Store
				              $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				              worker: <11> Worker
				                storeBuilder: <12> Instantiator<Store> (not called: Worker.storeBuilder is being called twice on this path)
				      instantiate() again: <13> Store
				        $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				        worker: <14> Worker
				          storeBuilder: <15> Instantiator<Store>
				            instantiate(): <16> Store
				              $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				              worker: <17> Worker
				                storeBuilder: <18> Instantiator<Store> (not called: Worker.storeBuilder is being called twice on this path)
				probe overridden
				<1> Store
				  $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				  worker: <2> Worker
				    storeBuilder: <3> Instantiator<Store>
				      instantiate(): <4> Store
				        $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				        worker: <5> Worker
				          storeBuilder: <6> Instantiator<Store>
				            instantiate(): <7> Store
				              $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				              worker: <8> Worker
				                storeBuilder: <9> Instantiator<Store> (not called: Worker.storeBuilder is being called twice on this path)
				            instantiate() again: <10> Store
				              $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				              worker: <11> Worker
				                storeBuilder: <12> Instantiator<Store> (not called: Worker.storeBuilder is being called twice on this path)
				      instantiate() again: <13> Store
				        $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				        worker: <14> Worker
				          storeBuilder: <15> Instantiator<Store>
				            instantiate(): <16> Store
				              $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				              worker: <17> Worker
				                storeBuilder: <18> Instantiator<Store> (not called: Worker.storeBuilder is being called twice on this path)

				"""
			case .ringOfThree:
				"""
				probe Alpha.mock()
				<1> Alpha
				  bravoBuilder: <2> Instantiator<Bravo>
				    instantiate(): <3> Bravo
				      $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				      charlie: <4> Charlie
				        alphaBuilder: <5> Instantiator<Alpha>
				          instantiate(): <6> Alpha
				            bravoBuilder: <7> Instantiator<Bravo>
				              instantiate(): <8> Bravo
				                $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				                charlie: <9> Charlie
				                  alphaBuilder: <10> Instantiator<Alpha>
				                    instantiate(): <11> Alpha
				                      bravoBuilder: <12> Instantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
				                    instantiate() again: <13> Alpha
				                      bravoBuilder: <14> Instantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
				              instantiate() again: <15> Bravo
				                $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				                charlie: <16> Charlie
				                  alphaBuilder: <17> Instantiator<Alpha>
				                    instantiate(): <18> Alpha
				                      bravoBuilder: <19> Instantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
				          instantiate() again: <20> Alpha
				            bravoBuilder: <21> Instantiator<Bravo>
				              instantiate(): <22> Bravo
				                $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				                charlie: <23> Charlie
				                  alphaBuilder: <24> Instantiator<Alpha>
				                    instantiate(): <25> Alpha
				                      bravoBuilder: <26> Instantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
				    instantiate() again: <27> Bravo
				      $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				      charlie: <28> Charlie
				        alphaBuilder: <29> Instantiator<Alpha>
				          instantiate(): <30> Alpha
				            bravoBuilder: <31> Instantiator<Bravo>
				              instantiate(): <32> Bravo
				                $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				                charlie: <33> Charlie
				                  alphaBuilder: <34> Instantiator<Alpha>
				                    instantiate(): <35> Alpha
				                      bravoBuilder: <36> Instantiator<Bravo> (not called: Alpha.bravoBuilder is being called twice on this path)
				probe Bravo.mock()
				<1> Bravo
				  $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				  charlie: <2> Charlie
				    alphaBuilder: <3> Instantiator<Alpha>
				      instantiate(): <4> Alpha
				        bravoBuilder: <5> Instantiator<Bravo>
				          instantiate(): <6> Bravo
				            $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				            charlie: <7> Charlie
				              alphaBuilder: <8> Instantiator<Alpha>
				                instantiate(): <9> Alpha
				                  bravoBuilder: <10> Instantiator<Bravo>
				                    instantiate(): <11> Bravo
				                      $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				                      charlie: <12> Charlie
				                        alphaBuilder: <13> Instantiator<Alpha> (not called: Charlie.alphaBuilder is being called twice on this path)
				                    instantiate() again: <14> Bravo
				                      $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				                      charlie: <15> Charlie
				                        alphaBuilder: <16> Instantiator<Alpha> (not called: Charlie.alphaBuilder is being called twice on this path)
				                instantiate() again: <17> Alpha
				                  bravoBuilder: <18> Instantiator<Bravo>
				                    instantiate(): <19> Bravo
				                      $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				                      charlie: <20> Charlie
				                        alphaBuilder: <21> Instantiator<Alpha> (not called: Charlie.alphaBuilder is being called twice on this path)
				          instantiate() again: <22> Bravo
				            $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				            charlie: <23> Charlie
				              alphaBuilder: <24> Instantiator<Alpha>
				                instantiate(): <25> Alpha
				                  bravoBuilder: <26> Instantiator<Bravo>
				                    instantiate(): <27> Bravo
				                      $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				                      charlie: <28> Charlie
				                        alphaBuilder: <29> Instantiator<Alpha> (not called: Charlie.alphaBuilder is being called twice on this path)
				      instantiate() again: <30> Alpha
				        bravoBuilder: <31> Instantiator<Bravo>
				          instantiate(): <32> Bravo
				            $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				            charlie: <33> Charlie
				              alphaBuilder: <34> Instantiator<Alpha>
				                instantiate(): <35> Alpha
				                  bravoBuilder: <36> Instantiator<Bravo>
				                    instantiate(): <37> Bravo
				                      $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				                      charlie: <38> Charlie
				                        alphaBuilder: <39> Instantiator<Alpha> (not called: Charlie.alphaBuilder is being called twice on this path)
				probe Charlie.mock()
				<1> Charlie
				  alphaBuilder: <2> Instantiator<Alpha>
				    instantiate(): <3> Alpha
				      bravoBuilder: <4> Instantiator<Bravo>
				        instantiate(): <5> Bravo
				          $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				          charlie: <6> Charlie
				            alphaBuilder: <7> Instantiator<Alpha>
				              instantiate(): <8> Alpha
				                bravoBuilder: <9> Instantiator<Bravo>
				                  instantiate(): <10> Bravo
				                    $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				                    charlie: <11> Charlie
				                      alphaBuilder: <12> Instantiator<Alpha> (not called: Charlie.alphaBuilder is being called twice on this path)
				                  instantiate() again: <13> Bravo
				                    $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				                    charlie: <14> Charlie
				                      alphaBuilder: <15> Instantiator<Alpha> (not called: Charlie.alphaBuilder is being called twice on this path)
				              instantiate() again: <16> Alpha
				                bravoBuilder: <17> Instantiator<Bravo>
				                  instantiate(): <18> Bravo
				                    $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				                    charlie: <19> Charlie
				                      alphaBuilder: <20> Instantiator<Alpha> (not called: Charlie.alphaBuilder is being called twice on this path)
				        instantiate() again: <21> Bravo
				          $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				          charlie: <22> Charlie
				            alphaBuilder: <23> Instantiator<Alpha>
				              instantiate(): <24> Alpha
				                bravoBuilder: <25> Instantiator<Bravo>
				                  instantiate(): <26> Bravo
				                    $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				                    charlie: <27> Charlie
				                      alphaBuilder: <28> Instantiator<Alpha> (not called: Charlie.alphaBuilder is being called twice on this path)
				    instantiate() again: <29> Alpha
				      bravoBuilder: <30> Instantiator<Bravo>
				        instantiate(): <31> Bravo
				          $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				          charlie: <32> Charlie
				            alphaBuilder: <33> Instantiator<Alpha>
				              instantiate(): <34> Alpha
				                bravoBuilder: <35> Instantiator<Bravo>
				                  instantiate(): <36> Bravo
				                    $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				                    charlie: <37> Charlie
				                      alphaBuilder: <38> Instantiator<Alpha> (not called: Charlie.alphaBuilder is being called twice on this path)
				probe second lap
				<1> Bravo
				  $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				  charlie: <2> Charlie
				    alphaBuilder: <3> Instantiator<Alpha>
				      instantiate(): <4> Alpha
				        bravoBuilder: <5> Instantiator<Bravo>
				          instantiate(): <6> Bravo
				            $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				            charlie: <7> Charlie
				              alphaBuilder: <8> Instantiator<Alpha>
				                instantiate(): <9> Alpha
				                  bravoBuilder: <10> Instantiator<Bravo>
				                    instantiate(): <11> Bravo
				                      $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				                      charlie: <12> Charlie
				                        alphaBuilder: <13> Instantiator<Alpha> (not called: Charlie.alphaBuilder is being called twice on this path)
				                    instantiate() again: <14> Bravo
				                      $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				                      charlie: <15> Charlie
				                        alphaBuilder: <16> Instantiator<Alpha> (not called: Charlie.alphaBuilder is being called twice on this path)
				                instantiate() again: <17> Alpha
				                  bravoBuilder: <18> Instantiator<Bravo>
				                    instantiate(): <19> Bravo
				                      $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				                      charlie: <20> Charlie
				                        alphaBuilder: <21> Instantiator<Alpha> (not called: Charlie.alphaBuilder is being called twice on this path)
				          instantiate() again: <22> Bravo
				            $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				            charlie: <23> Charlie
				              alphaBuilder: <24> Instantiator<Alpha>
				                instantiate(): <25> Alpha
				                  bravoBuilder: <26> Instantiator<Bravo>
				                    instantiate(): <27> Bravo
				                      $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				                      charlie: <28> Charlie
				                        alphaBuilder: <29> Instantiator<Alpha> (not called: Charlie.alphaBuilder is being called twice on this path)
				      instantiate() again: <30> Alpha
				        bravoBuilder: <31> Instantiator<Bravo>
				          instantiate(): <32> Bravo
				            $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				            charlie: <33> Charlie
				              alphaBuilder: <34> Instantiator<Alpha>
				                instantiate(): <35> Alpha
				                  bravoBuilder: <36> Instantiator<Bravo>
				                    instantiate(): <37> Bravo
				                      $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				                      charlie: <38> Charlie
				                        alphaBuilder: <39> Instantiator<Alpha> (not called: Charlie.alphaBuilder is being called twice on this path)
				probe overridden
				<1> Bravo
				  $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				  charlie: <2> Charlie
				    alphaBuilder: <3> Instantiator<Alpha>
				      instantiate(): <4> Alpha
				        bravoBuilder: <5> Instantiator<Bravo>
				          instantiate(): <6> Bravo
				            $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				            charlie: <7> Charlie
				              alphaBuilder: <8> Instantiator<Alpha>
				                instantiate(): <9> Alpha
				                  bravoBuilder: <10> Instantiator<Bravo>
				                    instantiate(): <11> Bravo
				                      $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				                      charlie: <12> Charlie
				                        alphaBuilder: <13> Instantiator<Alpha> (not called: Charlie.alphaBuilder is being called twice on this path)
				                    instantiate() again: <14> Bravo
				                      $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				                      charlie: <15> Charlie
				                        alphaBuilder: <16> Instantiator<Alpha> (not called: Charlie.alphaBuilder is being called twice on this path)
				                instantiate() again: <17> Alpha
				                  bravoBuilder: <18> Instantiator<Bravo>
				                    instantiate(): <19> Bravo
				                      $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				                      charlie: <20> Charlie
				                        alphaBuilder: <21> Instantiator<Alpha> (not called: Charlie.alphaBuilder is being called twice on this path)
				          instantiate() again: <22> Bravo
				            $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				            charlie: <23> Charlie
				              alphaBuilder: <24> Instantiator<Alpha>
				                instantiate(): <25> Alpha
				                  bravoBuilder: <26> Instantiator<Bravo>
				                    instantiate(): <27> Bravo
				                      $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				                      charlie: <28> Charlie
				                        alphaBuilder: <29> Instantiator<Alpha> (not called: Charlie.alphaBuilder is being called twice on this path)
				      instantiate() again: <30> Alpha
				        bravoBuilder: <31> Instantiator<Bravo>
				          instantiate(): <32> Bravo
				            $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				            charlie: <33> Charlie
				              alphaBuilder: <34> Instantiator<Alpha>
				                instantiate(): <35> Alpha
				                  bravoBuilder: <36> Instantiator<Bravo>
				                    instantiate(): <37> Bravo
				                      $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				                      charlie: <38> Charlie
				                        alphaBuilder: <39> Instantiator<Alpha> (not called: Charlie.alphaBuilder is being called twice on this path)

				"""
			case .besideCycleBeneathNoActor:
				"""
				probe Root.mock()
				<1> Root
				  store: <2> Store
				    $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				    worker: <3> Worker
				      storeBuilder: <4> Instantiator<Store>
				        instantiate(): <5> Store
				          $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				          worker: <6> Worker
				            storeBuilder: <7> Instantiator<Store>
				              instantiate(): <8> Store
				                $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				                worker: <9> Worker
				                  storeBuilder: <10> Instantiator<Store> (not called: Worker.storeBuilder is being called twice on this path)
				              instantiate() again: <11> Store
				                $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				                worker: <12> Worker
				                  storeBuilder: <13> Instantiator<Store> (not called: Worker.storeBuilder is being called twice on this path)
				        instantiate() again: <14> Store
				          $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				          worker: <15> Worker
				            storeBuilder: <16> Instantiator<Store>
				              instantiate(): <17> Store
				                $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				                worker: <18> Worker
				                  storeBuilder: <19> Instantiator<Store> (not called: Worker.storeBuilder is being called twice on this path)
				  left: <20> Left
				    rightBuilder: <21> Instantiator<Right>
				      instantiate(): <22> Right
				        leftBuilder: <23> Instantiator<Left>
				          instantiate(): <24> Left
				            rightBuilder: <25> Instantiator<Right>
				              instantiate(): <26> Right
				                leftBuilder: <27> Instantiator<Left>
				                  instantiate(): <28> Left
				                    rightBuilder: <29> Instantiator<Right> (not called: Left.rightBuilder is being called twice on this path)
				                  instantiate() again: <30> Left
				                    rightBuilder: <31> Instantiator<Right> (not called: Left.rightBuilder is being called twice on this path)
				              instantiate() again: <32> Right
				                leftBuilder: <33> Instantiator<Left>
				                  instantiate(): <34> Left
				                    rightBuilder: <35> Instantiator<Right> (not called: Left.rightBuilder is being called twice on this path)
				          instantiate() again: <36> Left
				            rightBuilder: <37> Instantiator<Right>
				              instantiate(): <38> Right
				                leftBuilder: <39> Instantiator<Left>
				                  instantiate(): <40> Left
				                    rightBuilder: <41> Instantiator<Right> (not called: Left.rightBuilder is being called twice on this path)
				      instantiate() again: <42> Right
				        leftBuilder: <43> Instantiator<Left>
				          instantiate(): <44> Left
				            rightBuilder: <45> Instantiator<Right>
				              instantiate(): <46> Right
				                leftBuilder: <47> Instantiator<Left>
				                  instantiate(): <48> Left
				                    rightBuilder: <49> Instantiator<Right> (not called: Left.rightBuilder is being called twice on this path)
				probe second lap of the actor's cycle
				<1> Store
				  $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				  worker: <2> Worker
				    storeBuilder: <3> Instantiator<Store>
				      instantiate(): <4> Store
				        $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				        worker: <5> Worker
				          storeBuilder: <6> Instantiator<Store>
				            instantiate(): <7> Store
				              $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				              worker: <8> Worker
				                storeBuilder: <9> Instantiator<Store> (not called: Worker.storeBuilder is being called twice on this path)
				            instantiate() again: <10> Store
				              $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				              worker: <11> Worker
				                storeBuilder: <12> Instantiator<Store> (not called: Worker.storeBuilder is being called twice on this path)
				      instantiate() again: <13> Store
				        $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				        worker: <14> Worker
				          storeBuilder: <15> Instantiator<Store>
				            instantiate(): <16> Store
				              $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				              worker: <17> Worker
				                storeBuilder: <18> Instantiator<Store> (not called: Worker.storeBuilder is being called twice on this path)
				probe second lap of the plain cycle
				<1> Left
				  rightBuilder: <2> Instantiator<Right>
				    instantiate(): <3> Right
				      leftBuilder: <4> Instantiator<Left>
				        instantiate(): <5> Left
				          rightBuilder: <6> Instantiator<Right>
				            instantiate(): <7> Right
				              leftBuilder: <8> Instantiator<Left>
				                instantiate(): <9> Left
				                  rightBuilder: <10> Instantiator<Right> (not called: Left.rightBuilder is being called twice on this path)
				                instantiate() again: <11> Left
				                  rightBuilder: <12> Instantiator<Right> (not called: Left.rightBuilder is being called twice on this path)
				            instantiate() again: <13> Right
				              leftBuilder: <14> Instantiator<Left>
				                instantiate(): <15> Left
				                  rightBuilder: <16> Instantiator<Right> (not called: Left.rightBuilder is being called twice on this path)
				        instantiate() again: <17> Left
				          rightBuilder: <18> Instantiator<Right>
				            instantiate(): <19> Right
				              leftBuilder: <20> Instantiator<Left>
				                instantiate(): <21> Left
				                  rightBuilder: <22> Instantiator<Right> (not called: Left.rightBuilder is being called twice on this path)
				    instantiate() again: <23> Right
				      leftBuilder: <24> Instantiator<Left>
				        instantiate(): <25> Left
				          rightBuilder: <26> Instantiator<Right>
				            instantiate(): <27> Right
				              leftBuilder: <28> Instantiator<Left>
				                instantiate(): <29> Left
				                  rightBuilder: <30> Instantiator<Right> (not called: Left.rightBuilder is being called twice on this path)
				probe overridden
				<1> Right
				  leftBuilder: <2> Instantiator<Left>
				    instantiate(): <3> Left
				      rightBuilder: <4> Instantiator<Right>
				        instantiate(): <5> Right
				          leftBuilder: <6> Instantiator<Left>
				            instantiate(): <7> Left
				              rightBuilder: <8> Instantiator<Right>
				                instantiate(): <9> Right
				                  leftBuilder: <10> Instantiator<Left> (not called: Right.leftBuilder is being called twice on this path)
				                instantiate() again: <11> Right
				                  leftBuilder: <12> Instantiator<Left> (not called: Right.leftBuilder is being called twice on this path)
				            instantiate() again: <13> Left
				              rightBuilder: <14> Instantiator<Right>
				                instantiate(): <15> Right
				                  leftBuilder: <16> Instantiator<Left> (not called: Right.leftBuilder is being called twice on this path)
				        instantiate() again: <17> Right
				          leftBuilder: <18> Instantiator<Left>
				            instantiate(): <19> Left
				              rightBuilder: <20> Instantiator<Right>
				                instantiate(): <21> Right
				                  leftBuilder: <22> Instantiator<Left> (not called: Right.leftBuilder is being called twice on this path)
				    instantiate() again: <23> Left
				      rightBuilder: <24> Instantiator<Right>
				        instantiate(): <25> Right
				          leftBuilder: <26> Instantiator<Left>
				            instantiate(): <27> Left
				              rightBuilder: <28> Instantiator<Right>
				                instantiate(): <29> Right
				                  leftBuilder: <30> Instantiator<Left> (not called: Right.leftBuilder is being called twice on this path)

				"""
			case .actorInRingOfInstantiators:
				"""
				probe Screen.mock()
				<1> Screen
				  ring0Builder: <2> Instantiator<Ring0>
				    instantiate(): <3> Ring0
				      ring1Builder: <4> Instantiator<Ring1>
				        instantiate(): <5> Ring1
				          $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				          ring2Builder: <6> Instantiator<Ring2>
				            instantiate(): <7> Ring2
				              ring0Builder: <8> Instantiator<Ring0>
				                instantiate(): <9> Ring0
				                  ring1Builder: <10> Instantiator<Ring1>
				                    instantiate(): <11> Ring1
				                      $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				                      ring2Builder: <12> Instantiator<Ring2>
				                        instantiate(): <13> Ring2
				                          ring0Builder: <14> Instantiator<Ring0>
				                            instantiate(): <15> Ring0
				                              ring1Builder: <16> Instantiator<Ring1> (not called: Ring0.ring1Builder is being called twice on this path)
				                            instantiate() again: <17> Ring0
				                              ring1Builder: <18> Instantiator<Ring1> (not called: Ring0.ring1Builder is being called twice on this path)
				                        instantiate() again: <19> Ring2
				                          ring0Builder: <20> Instantiator<Ring0>
				                            instantiate(): <21> Ring0
				                              ring1Builder: <22> Instantiator<Ring1> (not called: Ring0.ring1Builder is being called twice on this path)
				                    instantiate() again: <23> Ring1
				                      $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				                      ring2Builder: <24> Instantiator<Ring2>
				                        instantiate(): <25> Ring2
				                          ring0Builder: <26> Instantiator<Ring0>
				                            instantiate(): <27> Ring0
				                              ring1Builder: <28> Instantiator<Ring1> (not called: Ring0.ring1Builder is being called twice on this path)
				                instantiate() again: <29> Ring0
				                  ring1Builder: <30> Instantiator<Ring1>
				                    instantiate(): <31> Ring1
				                      $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				                      ring2Builder: <32> Instantiator<Ring2>
				                        instantiate(): <33> Ring2
				                          ring0Builder: <34> Instantiator<Ring0>
				                            instantiate(): <35> Ring0
				                              ring1Builder: <36> Instantiator<Ring1> (not called: Ring0.ring1Builder is being called twice on this path)
				            instantiate() again: <37> Ring2
				              ring0Builder: <38> Instantiator<Ring0>
				                instantiate(): <39> Ring0
				                  ring1Builder: <40> Instantiator<Ring1>
				                    instantiate(): <41> Ring1
				                      $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				                      ring2Builder: <42> Instantiator<Ring2>
				                        instantiate(): <43> Ring2
				                          ring0Builder: <44> Instantiator<Ring0>
				                            instantiate(): <45> Ring0
				                              ring1Builder: <46> Instantiator<Ring1> (not called: Ring0.ring1Builder is being called twice on this path)
				        instantiate() again: <47> Ring1
				          $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				          ring2Builder: <48> Instantiator<Ring2>
				            instantiate(): <49> Ring2
				              ring0Builder: <50> Instantiator<Ring0>
				                instantiate(): <51> Ring0
				                  ring1Builder: <52> Instantiator<Ring1>
				                    instantiate(): <53> Ring1
				                      $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				                      ring2Builder: <54> Instantiator<Ring2>
				                        instantiate(): <55> Ring2
				                          ring0Builder: <56> Instantiator<Ring0>
				                            instantiate(): <57> Ring0
				                              ring1Builder: <58> Instantiator<Ring1> (not called: Ring0.ring1Builder is being called twice on this path)
				    instantiate() again: <59> Ring0
				      ring1Builder: <60> Instantiator<Ring1>
				        instantiate(): <61> Ring1
				          $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				          ring2Builder: <62> Instantiator<Ring2>
				            instantiate(): <63> Ring2
				              ring0Builder: <64> Instantiator<Ring0>
				                instantiate(): <65> Ring0
				                  ring1Builder: <66> Instantiator<Ring1>
				                    instantiate(): <67> Ring1
				                      $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				                      ring2Builder: <68> Instantiator<Ring2>
				                        instantiate(): <69> Ring2
				                          ring0Builder: <70> Instantiator<Ring0>
				                            instantiate(): <71> Ring0
				                              ring1Builder: <72> Instantiator<Ring1> (not called: Ring0.ring1Builder is being called twice on this path)
				probe a lap of the ring
				<1> Ring2
				  ring0Builder: <2> Instantiator<Ring0>
				    instantiate(): <3> Ring0
				      ring1Builder: <4> Instantiator<Ring1>
				        instantiate(): <5> Ring1
				          $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				          ring2Builder: <6> Instantiator<Ring2>
				            instantiate(): <7> Ring2
				              ring0Builder: <8> Instantiator<Ring0>
				                instantiate(): <9> Ring0
				                  ring1Builder: <10> Instantiator<Ring1>
				                    instantiate(): <11> Ring1
				                      $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				                      ring2Builder: <12> Instantiator<Ring2>
				                        instantiate(): <13> Ring2
				                          ring0Builder: <14> Instantiator<Ring0> (not called: Ring2.ring0Builder is being called twice on this path)
				                        instantiate() again: <15> Ring2
				                          ring0Builder: <16> Instantiator<Ring0> (not called: Ring2.ring0Builder is being called twice on this path)
				                    instantiate() again: <17> Ring1
				                      $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				                      ring2Builder: <18> Instantiator<Ring2>
				                        instantiate(): <19> Ring2
				                          ring0Builder: <20> Instantiator<Ring0> (not called: Ring2.ring0Builder is being called twice on this path)
				                instantiate() again: <21> Ring0
				                  ring1Builder: <22> Instantiator<Ring1>
				                    instantiate(): <23> Ring1
				                      $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				                      ring2Builder: <24> Instantiator<Ring2>
				                        instantiate(): <25> Ring2
				                          ring0Builder: <26> Instantiator<Ring0> (not called: Ring2.ring0Builder is being called twice on this path)
				            instantiate() again: <27> Ring2
				              ring0Builder: <28> Instantiator<Ring0>
				                instantiate(): <29> Ring0
				                  ring1Builder: <30> Instantiator<Ring1>
				                    instantiate(): <31> Ring1
				                      $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				                      ring2Builder: <32> Instantiator<Ring2>
				                        instantiate(): <33> Ring2
				                          ring0Builder: <34> Instantiator<Ring0> (not called: Ring2.ring0Builder is being called twice on this path)
				        instantiate() again: <35> Ring1
				          $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				          ring2Builder: <36> Instantiator<Ring2>
				            instantiate(): <37> Ring2
				              ring0Builder: <38> Instantiator<Ring0>
				                instantiate(): <39> Ring0
				                  ring1Builder: <40> Instantiator<Ring1>
				                    instantiate(): <41> Ring1
				                      $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				                      ring2Builder: <42> Instantiator<Ring2>
				                        instantiate(): <43> Ring2
				                          ring0Builder: <44> Instantiator<Ring0> (not called: Ring2.ring0Builder is being called twice on this path)
				    instantiate() again: <45> Ring0
				      ring1Builder: <46> Instantiator<Ring1>
				        instantiate(): <47> Ring1
				          $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				          ring2Builder: <48> Instantiator<Ring2>
				            instantiate(): <49> Ring2
				              ring0Builder: <50> Instantiator<Ring0>
				                instantiate(): <51> Ring0
				                  ring1Builder: <52> Instantiator<Ring1>
				                    instantiate(): <53> Ring1
				                      $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				                      ring2Builder: <54> Instantiator<Ring2>
				                        instantiate(): <55> Ring2
				                          ring0Builder: <56> Instantiator<Ring0> (not called: Ring2.ring0Builder is being called twice on this path)
				probe overridden
				<1> Ring1
				  $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				  ring2Builder: <2> Instantiator<Ring2>
				    instantiate(): <3> Ring2
				      ring0Builder: <4> Instantiator<Ring0>
				        instantiate(): <5> Ring0
				          ring1Builder: <6> Instantiator<Ring1>
				            instantiate(): <7> Ring1
				              $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				              ring2Builder: <8> Instantiator<Ring2>
				                instantiate(): <9> Ring2
				                  ring0Builder: <10> Instantiator<Ring0>
				                    instantiate(): <11> Ring0
				                      ring1Builder: <12> Instantiator<Ring1>
				                        instantiate(): <13> Ring1
				                          $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				                          ring2Builder: <14> Instantiator<Ring2> (not called: Ring1.ring2Builder is being called twice on this path)
				                        instantiate() again: <15> Ring1
				                          $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				                          ring2Builder: <16> Instantiator<Ring2> (not called: Ring1.ring2Builder is being called twice on this path)
				                    instantiate() again: <17> Ring0
				                      ring1Builder: <18> Instantiator<Ring1>
				                        instantiate(): <19> Ring1
				                          $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				                          ring2Builder: <20> Instantiator<Ring2> (not called: Ring1.ring2Builder is being called twice on this path)
				                instantiate() again: <21> Ring2
				                  ring0Builder: <22> Instantiator<Ring0>
				                    instantiate(): <23> Ring0
				                      ring1Builder: <24> Instantiator<Ring1>
				                        instantiate(): <25> Ring1
				                          $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				                          ring2Builder: <26> Instantiator<Ring2> (not called: Ring1.ring2Builder is being called twice on this path)
				            instantiate() again: <27> Ring1
				              $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				              ring2Builder: <28> Instantiator<Ring2>
				                instantiate(): <29> Ring2
				                  ring0Builder: <30> Instantiator<Ring0>
				                    instantiate(): <31> Ring0
				                      ring1Builder: <32> Instantiator<Ring1>
				                        instantiate(): <33> Ring1
				                          $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				                          ring2Builder: <34> Instantiator<Ring2> (not called: Ring1.ring2Builder is being called twice on this path)
				        instantiate() again: <35> Ring0
				          ring1Builder: <36> Instantiator<Ring1>
				            instantiate(): <37> Ring1
				              $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				              ring2Builder: <38> Instantiator<Ring2>
				                instantiate(): <39> Ring2
				                  ring0Builder: <40> Instantiator<Ring0>
				                    instantiate(): <41> Ring0
				                      ring1Builder: <42> Instantiator<Ring1>
				                        instantiate(): <43> Ring1
				                          $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				                          ring2Builder: <44> Instantiator<Ring2> (not called: Ring1.ring2Builder is being called twice on this path)
				    instantiate() again: <45> Ring2
				      ring0Builder: <46> Instantiator<Ring0>
				        instantiate(): <47> Ring0
				          ring1Builder: <48> Instantiator<Ring1>
				            instantiate(): <49> Ring1
				              $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				              ring2Builder: <50> Instantiator<Ring2>
				                instantiate(): <51> Ring2
				                  ring0Builder: <52> Instantiator<Ring0>
				                    instantiate(): <53> Ring0
				                      ring1Builder: <54> Instantiator<Ring1>
				                        instantiate(): <55> Ring1
				                          $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
				                          ring2Builder: <56> Instantiator<Ring2> (not called: Ring1.ring2Builder is being called twice on this path)

				"""
			}
		}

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
		try await MockKindsAcceptance.expectLaidOutValues(fixtureFiles: shape.fixtureFiles, probes: shape.probes, values: shape.values, filesToDelete: &filesToDelete)
	}

	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_compiles_whenModuleDefaultsToMainActorAndActorIsSentValueFunctionOnCycleBuilds() async throws {
		// The compile check is the assertion: the generated mock compiles in a module that defaults to the main actor.
		_ = try await executeSafeDIToolTest(
			swiftFileContent: Self.actorOnCycleFixture,
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
			verificationCompilerSettings: VerificationCompilerSettings(defaultIsolation: "MainActor"),
		)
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
		        struct __safeDI_Configured<Configuration> {
		            let configuration: Configuration
		        }
		        final class __safeDI_Place {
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
		        struct __safeDI_Entered<Configuration> {
		            let configuration: Configuration
		            var top: __safeDI_Place?
		            func nearest<Handed>(_: Handed.Type) -> Handed? {
		                let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		                var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		                if let candidate = place, candidate.configuredType != type {
		                    place = candidate.nearestOfEachTypeAbove[type]
		                }
		                guard let place, let found = place.configured as? __safeDI_Configured<Handed> else { return nil }
		                return found.configuration
		            }
		            func entering<Handed>(_ slot: Int, _ handed: @autoclosure () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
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
		            func enteringNearest<Handed>(_ handed: Handed) -> __safeDI_Entered<Handed> {
		                .init(configuration: handed, top: __safeDI_Place(slot: nil, isNearestOfType: true, configured: __safeDI_Configured(configuration: handed), above: top))
		            }
		        }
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
		        func __safeDI_workerBuilder(safeDIOverrides: Worker.SafeDIMockConfiguration) -> Worker {
		            let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(leaf) } else { Worker(leaf: leaf) }
		        }
		        func __safeDI_lazyLeaf(safeDIOverrides: (() -> Leaf)?) -> Leaf {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder() } else { Leaf() }
		        }
		        func __safeDI_serviceBuilder(safeDIOverrides: (() -> AnyService)?) -> AnyService {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder() } else { AnyService(DefaultService()) }
		        }
		        func __safeDI_store(safeDIOverrides: Store.SafeDIMockConfiguration) -> Store {
		            let __safeDI_workerBuilder__overrides = safeDIOverrides.workerBuilder
		            let workerBuilder = Instantiator<Worker> {
		                __safeDI_workerBuilder(safeDIOverrides: __safeDI_workerBuilder__overrides)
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

	@Test(.mockEndState, arguments: [false, true], [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenActorAndClassBuildSameInstantiatorOfLeaf(buildsClassFirst: Bool, leafIsSendable: Bool) async throws {
		// The generated mock is compiled as it ships, with a leaf that is `Sendable` and one that is not, and with the
		// actor or the class built first. The override is set through both, through the actor alone, and through the class
		// alone.
		let fixture = Self.sharedWrapperFixture(buildsClassFirst: buildsClassFirst, leafIsSendable: leafIsSendable)
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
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
		// What the walk built for each argument, recorded where the walk and the mock laid out from node records agreed.
		let values = switch (buildsClassFirst, leafIsSendable) {
		case (false, false):
			"""
			probe Root.mock()
			<1> Root
			  a: <2> A
			    $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
			    leafBuilder: <3> Instantiator<Leaf>
			      instantiate(): <4> Leaf
			        marker: String "built"
			      instantiate() again: <5> Leaf
			        marker: String "built"
			  b: <6> B
			    leafBuilder: <7> Instantiator<Leaf>
			      instantiate(): <8> Leaf
			        marker: String "built"
			      instantiate() again: <9> Leaf
			        marker: String "built"
			probe overridden through both
			<1> Root
			  a: <2> A
			    $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
			    leafBuilder: <3> Instantiator<Leaf>
			      instantiate(): <4> Leaf
			        marker: String "a.leafBuilder"
			      instantiate() again: <5> Leaf
			        marker: String "a.leafBuilder"
			  b: <6> B
			    leafBuilder: <7> Instantiator<Leaf>
			      instantiate(): <8> Leaf
			        marker: String "b.leafBuilder"
			      instantiate() again: <9> Leaf
			        marker: String "b.leafBuilder"
			probe overridden through the actor
			<1> Root
			  a: <2> A
			    $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
			    leafBuilder: <3> Instantiator<Leaf>
			      instantiate(): <4> Leaf
			        marker: String "a.leafBuilder"
			      instantiate() again: <5> Leaf
			        marker: String "a.leafBuilder"
			  b: <6> B
			    leafBuilder: <7> Instantiator<Leaf>
			      instantiate(): <8> Leaf
			        marker: String "built"
			      instantiate() again: <9> Leaf
			        marker: String "built"
			probe overridden through the class
			<1> Root
			  a: <2> A
			    $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
			    leafBuilder: <3> Instantiator<Leaf>
			      instantiate(): <4> Leaf
			        marker: String "built"
			      instantiate() again: <5> Leaf
			        marker: String "built"
			  b: <6> B
			    leafBuilder: <7> Instantiator<Leaf>
			      instantiate(): <8> Leaf
			        marker: String "b.leafBuilder"
			      instantiate() again: <9> Leaf
			        marker: String "b.leafBuilder"

			"""
		case (false, true):
			"""
			probe Root.mock()
			<1> Root
			  a: <2> A
			    $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
			    leafBuilder: <3> Instantiator<Leaf>
			      instantiate(): Leaf
			        marker: String "built"
			      instantiate() again: Leaf
			        marker: String "built"
			  b: <4> B
			    leafBuilder: <5> Instantiator<Leaf>
			      instantiate(): Leaf
			        marker: String "built"
			      instantiate() again: Leaf
			        marker: String "built"
			probe overridden through both
			<1> Root
			  a: <2> A
			    $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
			    leafBuilder: <3> Instantiator<Leaf>
			      instantiate(): Leaf
			        marker: String "a.leafBuilder"
			      instantiate() again: Leaf
			        marker: String "a.leafBuilder"
			  b: <4> B
			    leafBuilder: <5> Instantiator<Leaf>
			      instantiate(): Leaf
			        marker: String "b.leafBuilder"
			      instantiate() again: Leaf
			        marker: String "b.leafBuilder"
			probe overridden through the actor
			<1> Root
			  a: <2> A
			    $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
			    leafBuilder: <3> Instantiator<Leaf>
			      instantiate(): Leaf
			        marker: String "a.leafBuilder"
			      instantiate() again: Leaf
			        marker: String "a.leafBuilder"
			  b: <4> B
			    leafBuilder: <5> Instantiator<Leaf>
			      instantiate(): Leaf
			        marker: String "built"
			      instantiate() again: Leaf
			        marker: String "built"
			probe overridden through the class
			<1> Root
			  a: <2> A
			    $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
			    leafBuilder: <3> Instantiator<Leaf>
			      instantiate(): Leaf
			        marker: String "built"
			      instantiate() again: Leaf
			        marker: String "built"
			  b: <4> B
			    leafBuilder: <5> Instantiator<Leaf>
			      instantiate(): Leaf
			        marker: String "b.leafBuilder"
			      instantiate() again: Leaf
			        marker: String "b.leafBuilder"

			"""
		case (true, false):
			"""
			probe Root.mock()
			<1> Root
			  b: <2> B
			    leafBuilder: <3> Instantiator<Leaf>
			      instantiate(): <4> Leaf
			        marker: String "built"
			      instantiate() again: <5> Leaf
			        marker: String "built"
			  a: <6> A
			    $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
			    leafBuilder: <7> Instantiator<Leaf>
			      instantiate(): <8> Leaf
			        marker: String "built"
			      instantiate() again: <9> Leaf
			        marker: String "built"
			probe overridden through both
			<1> Root
			  b: <2> B
			    leafBuilder: <3> Instantiator<Leaf>
			      instantiate(): <4> Leaf
			        marker: String "b.leafBuilder"
			      instantiate() again: <5> Leaf
			        marker: String "b.leafBuilder"
			  a: <6> A
			    $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
			    leafBuilder: <7> Instantiator<Leaf>
			      instantiate(): <8> Leaf
			        marker: String "a.leafBuilder"
			      instantiate() again: <9> Leaf
			        marker: String "a.leafBuilder"
			probe overridden through the actor
			<1> Root
			  b: <2> B
			    leafBuilder: <3> Instantiator<Leaf>
			      instantiate(): <4> Leaf
			        marker: String "built"
			      instantiate() again: <5> Leaf
			        marker: String "built"
			  a: <6> A
			    $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
			    leafBuilder: <7> Instantiator<Leaf>
			      instantiate(): <8> Leaf
			        marker: String "a.leafBuilder"
			      instantiate() again: <9> Leaf
			        marker: String "a.leafBuilder"
			probe overridden through the class
			<1> Root
			  b: <2> B
			    leafBuilder: <3> Instantiator<Leaf>
			      instantiate(): <4> Leaf
			        marker: String "b.leafBuilder"
			      instantiate() again: <5> Leaf
			        marker: String "b.leafBuilder"
			  a: <6> A
			    $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
			    leafBuilder: <7> Instantiator<Leaf>
			      instantiate(): <8> Leaf
			        marker: String "built"
			      instantiate() again: <9> Leaf
			        marker: String "built"

			"""
		case (true, true):
			"""
			probe Root.mock()
			<1> Root
			  b: <2> B
			    leafBuilder: <3> Instantiator<Leaf>
			      instantiate(): Leaf
			        marker: String "built"
			      instantiate() again: Leaf
			        marker: String "built"
			  a: <4> A
			    $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
			    leafBuilder: <5> Instantiator<Leaf>
			      instantiate(): Leaf
			        marker: String "built"
			      instantiate() again: Leaf
			        marker: String "built"
			probe overridden through both
			<1> Root
			  b: <2> B
			    leafBuilder: <3> Instantiator<Leaf>
			      instantiate(): Leaf
			        marker: String "b.leafBuilder"
			      instantiate() again: Leaf
			        marker: String "b.leafBuilder"
			  a: <4> A
			    $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
			    leafBuilder: <5> Instantiator<Leaf>
			      instantiate(): Leaf
			        marker: String "a.leafBuilder"
			      instantiate() again: Leaf
			        marker: String "a.leafBuilder"
			probe overridden through the actor
			<1> Root
			  b: <2> B
			    leafBuilder: <3> Instantiator<Leaf>
			      instantiate(): Leaf
			        marker: String "built"
			      instantiate() again: Leaf
			        marker: String "built"
			  a: <4> A
			    $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
			    leafBuilder: <5> Instantiator<Leaf>
			      instantiate(): Leaf
			        marker: String "a.leafBuilder"
			      instantiate() again: Leaf
			        marker: String "a.leafBuilder"
			probe overridden through the class
			<1> Root
			  b: <2> B
			    leafBuilder: <3> Instantiator<Leaf>
			      instantiate(): Leaf
			        marker: String "b.leafBuilder"
			      instantiate() again: Leaf
			        marker: String "b.leafBuilder"
			  a: <4> A
			    $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
			    leafBuilder: <5> Instantiator<Leaf>
			      instantiate(): Leaf
			        marker: String "built"
			      instantiate() again: Leaf
			        marker: String "built"

			"""
		}
		MockEndState.expectValues(description, values)
		// Each override is read where it alone is set: the other place builds its leaf.
		let described = description.components(separatedBy: "probe ")
		for (probe, markers) in [("overridden through both", ["a.leafBuilder", "b.leafBuilder"]), ("overridden through the actor", ["a.leafBuilder", "built"]), ("overridden through the class", ["b.leafBuilder", "built"])] {
			let probeDescription = described.first { $0.hasPrefix(probe) } ?? ""
			for marker in markers {
				#expect(probeDescription.contains("\"\(marker)\""), "No value of \(probe) is marked \(marker):\n\(description)")
			}
		}
	}

	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenActorBuildsEveryKindOfWrapperAndEachIsOverridden() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: Self.wrapperFixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let store = """
		.init(\
		workerBuilder: .init(leaf: { marked(Leaf(), "workerBuilder.leaf") }, { marked(Worker(leaf: $0), "workerBuilder") }), \
		lazyLeaf: { marked(Leaf(), "lazyLeaf") }, \
		serviceBuilder: { AnyService(marked(DefaultService(), "serviceBuilder")) })
		"""
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: Self.wrapperFixture, generatedFiles: #require(output.generatedFiles)),
			probes: [
				DifferentialValueProbe("Root.mock()"),
				DifferentialValueProbe(name: "overridden root", expression: "Root.mock(safeDIOverrides: .init(store: \(store), mockedStore: .init(leafBuilder: { marked(Leaf(), \"mockedStore.leafBuilder\") })))"),
				DifferentialValueProbe("Store.mock()"),
				DifferentialValueProbe(name: "overridden actor root", expression: "Store.mock(safeDIOverrides: \(store))"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		MockEndState.expectValues(description, """
		probe Root.mock()
		<1> Root
		  store: <2> Store
		    $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
		    workerBuilder: <3> Instantiator<Worker>
		      instantiate(): <4> Worker
		        leaf: <5> Leaf
		          marker: String "built"
		        marker: String "built"
		      instantiate() again: <6> Worker
		        leaf: <7> Leaf
		          marker: String "built"
		        marker: String "built"
		    lazyLeaf: <8> LazilyInstantiated<Leaf> (instance read last)
		    serviceBuilder: <9> ErasedInstantiator<(), AnyService> (not traversed)
		  mockedStore: <10> MockedStore
		    $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
		    leafBuilder: <11> Instantiator<Leaf>
		      instantiate(): <12> Leaf
		        marker: String "built"
		      instantiate() again: <13> Leaf
		        marker: String "built"
		    marker: String "built"
		<8>.instance: <14> Leaf
		  marker: String "built"
		probe overridden root
		<1> Root
		  store: <2> Store
		    $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
		    workerBuilder: <3> Instantiator<Worker>
		      instantiate(): <4> Worker
		        leaf: <5> Leaf
		          marker: String "workerBuilder.leaf"
		        marker: String "workerBuilder"
		      instantiate() again: <6> Worker
		        leaf: <7> Leaf
		          marker: String "workerBuilder.leaf"
		        marker: String "workerBuilder"
		    lazyLeaf: <8> LazilyInstantiated<Leaf> (instance read last)
		    serviceBuilder: <9> ErasedInstantiator<(), AnyService> (not traversed)
		  mockedStore: <10> MockedStore
		    $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
		    leafBuilder: <11> Instantiator<Leaf>
		      instantiate(): <12> Leaf
		        marker: String "built"
		      instantiate() again: <13> Leaf
		        marker: String "built"
		    marker: String "mockedStore.leafBuilder"
		<8>.instance: <14> Leaf
		  marker: String "lazyLeaf"
		probe Store.mock()
		<1> Store
		  $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
		  workerBuilder: <2> Instantiator<Worker>
		    instantiate(): <3> Worker
		      leaf: <4> Leaf
		        marker: String "built"
		      marker: String "built"
		    instantiate() again: <5> Worker
		      leaf: <6> Leaf
		        marker: String "built"
		      marker: String "built"
		  lazyLeaf: <7> LazilyInstantiated<Leaf> (instance read last)
		  serviceBuilder: <8> ErasedInstantiator<(), AnyService> (not traversed)
		<7>.instance: <9> Leaf
		  marker: String "built"
		probe overridden actor root
		<1> Store
		  $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
		  workerBuilder: <2> Instantiator<Worker>
		    instantiate(): <3> Worker
		      leaf: <4> Leaf
		        marker: String "workerBuilder.leaf"
		      marker: String "workerBuilder"
		    instantiate() again: <5> Worker
		      leaf: <6> Leaf
		        marker: String "workerBuilder.leaf"
		      marker: String "workerBuilder"
		  lazyLeaf: <7> LazilyInstantiated<Leaf> (instance read last)
		  serviceBuilder: <8> ErasedInstantiator<(), AnyService> (not traversed)
		<7>.instance: <9> Leaf
		  marker: String "lazyLeaf"

		""")
		// The comparator calls no `ErasedInstantiator`, so the erased wrapper's override is compared as present only.
		for marker in ["workerBuilder", "workerBuilder.leaf", "lazyLeaf", "mockedStore.leafBuilder"] {
			#expect(description.contains("\"\(marker)\""), "No value is marked \(marker):\n\(description)")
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
		let walkOutput = try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}

		#expect(reports.filter(\.isMockRoot).map(\.everyRefusal) == [[]])
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(walkOutput.mockFiles["Root+SafeDIMock.swift"]?.contains("let __safeDI_leafBuilder__safeDIBuilder_ = safeDIOverrides.store.leafBuilder") == true)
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
	mutating func mock_keepsTheWalksStatements_whenNodeOutsideActorTakesNameOfLocalActorsWrapperReads() async throws {
		// The local's name is taken by a node the actor does not build, which the records cannot tell the walk's body
		// reserves, so the world is refused, and the walk writes it.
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
		let walkOutput = try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}

		#expect(reports.filter(\.isMockRoot).map(\.everyRefusal) == [["mockActor"]])
		#expect(output.generatedFiles == walkOutput.generatedFiles)
	}

	@Test(.mockEndState)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesOverrideToFunctionWithoutLocal_whenActorBuildsNodeReadingRename() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: Self.renameReaderFixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)

		// The records' function reads the reader's override from `mock()`'s overrides, with no local before it: an actor's
		// mock makes them `Sendable` (its storage is a `Sendable` class of `@Sendable` closures), so capturing them is no
		// transfer of a region and a local would have nothing to do.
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
		MockEndState.expectValues(description, """
		probe Shelf.mock()
		<1> Shelf
		  $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
		  source: <2> Source
		  reader: <3> Reader
		    namedSource: <2> Source (seen)
		    marker: String "built"
		probe overridden reader
		<1> Shelf
		  $defaultActor: Builtin.DefaultActorStorage (Opaque Value)
		  source: <2> Source
		  reader: <3> Reader
		    namedSource: <2> Source (seen)
		    marker: String "reader"

		""")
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
		let output = try await NodeRecordsObservation.$laysOutMockRoots.withValue(true) {
			try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
				try await body(&filesMade)
			}
		}
		continuation.finish()
		var reports = [NodeRecordsReport]()
		for await report in stream {
			reports.append(report)
		}
		return (output, reports.sorted { $0.root < $1.root })
	}
}
