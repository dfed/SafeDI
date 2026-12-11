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

/// Mocks whose cycle place a second caller below the root's body enters, where the place's tree receives a label only if
/// available: the records check each later place against what its caller sees (`labelsPassedNilByLaterPlace`), and lay
/// the root out where the one place answers every caller as the walk does, which each cell's value oracle checks.
struct SafeDIToolNodeRecordsMockDrawnRenameValueTests: ~Copyable {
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
	mutating func mock_laysOutRootFromNodeRecords_whenDrawnScreensCyclePlaceIsEnteredByCallsThatMayAnswerTheRenameApart() async throws {
		// Seed 94 draws `Screen0`, whose mock builds `Screen3` beneath `Screen2`, which binds `renamedService`.
		var files = [String: String]()
		for (index, content) in SafeDIToolReceivedPropertiesByComponentTests.screensWithOnlyIfAvailableAliases(seed: 94).enumerated() {
			files["F\(index).swift"] = content
		}
		let walkOutput = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		// Each root's report is read here rather than checked against the tree's records: a cycle's functions, which the
		// walk nests, are written in the mock root's body.
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		var filesMade = [URL]()
		let output = try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesMade)
		}
		continuation.finish()
		filesToDelete += filesMade
		var screenReports = [NodeRecordsReport]()
		for await report in stream where report.root == "Screen0" {
			screenReports.append(report)
		}
		#expect(screenReports.map(\.refusal) == [nil])
		let generatedFiles = try #require(output.generatedFiles)
		let walkGeneratedFiles = try #require(walkOutput.generatedFiles)
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: files, generatedFiles: generatedFiles),
			knownRight: DifferentialValuePath(fixtureFiles: files, generatedFiles: walkGeneratedFiles),
			probes: ["Screen0.mock()", "Screen2.mock()", "Entry0.mock()", "Entry1.mock()"].map { DifferentialValueProbe($0) },
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutRootFromNodeRecords_whenLaterCallerOfDrawnCyclePlaceDeclaresLabelTheFirstCallSeesStillBeingBuilt() async throws {
		// Base seed 3502 draws `S3502_T1`, whose mock first enters the cycle of its `T2` place while `anyT0Builder` is still
		// being built, and enters it again beneath a place that declares it: the place's one function takes `anyT0Builder`,
		// which the first call passes `nil` and the later call its own declaration, as the walk passes each.
		var files = [String: String]()
		for (index, content) in GraphFuzzerGenerator.fixture(forSeed: 3_502).swiftFileContent.enumerated() {
			files["F\(index).swift"] = content
		}
		let walkOutput = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		var filesMade = [URL]()
		let output = try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesMade)
		}
		continuation.finish()
		filesToDelete += filesMade
		var rootReports = [NodeRecordsReport]()
		for await report in stream where report.root == "S3502_T1" {
			rootReports.append(report)
		}
		#expect(rootReports.map(\.refusal) == [nil])
		let generatedFiles = try #require(output.generatedFiles)
		let walkGeneratedFiles = try #require(walkOutput.generatedFiles)
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: files, generatedFiles: generatedFiles),
			knownRight: DifferentialValuePath(fixtureFiles: files, generatedFiles: walkGeneratedFiles),
			probes: [DifferentialValueProbe("S3502_T1.mock()")],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	/// `First` builds `Page` in an `Instantiator` and `Second` builds it as a constant, and `Page` builds itself again and
	/// receives `value` only if available, which nothing in the mock declares: both callers read the mock root's own
	/// override, so the one place answers both (a real adopter's shape).
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutRootFromNodeRecords_whenCyclePlacesCallersAnswerOnlyIfAvailableLabelAlike() async throws {
		let refusals = try await rootRefusalsAndValueDifferences(of: """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
				public init(firstBuilder: Instantiator<First>, secondBuilder: Instantiator<Second>) { self.firstBuilder = firstBuilder; self.secondBuilder = secondBuilder }
				@Instantiated let firstBuilder: Instantiator<First>
				@Instantiated let secondBuilder: Instantiator<Second>
			}

			@Instantiable
			public final class First: Instantiable {
				public init(pageBuilder: Instantiator<Page>) { self.pageBuilder = pageBuilder }
				@Instantiated let pageBuilder: Instantiator<Page>
			}

			@Instantiable
			public final class Second: Instantiable {
				public init(page: Page) { self.page = page }
				@Instantiated let page: Page
			}

			@Instantiable
			public final class Page: Instantiable {
				public init(pageBuilder: Instantiator<Page>, value: Value?) { self.pageBuilder = pageBuilder; self.value = value }
				@Instantiated let pageBuilder: Instantiator<Page>
				@Received(onlyIfAvailable: true) let value: Value?
			}

			@Instantiable
			public final class Value: Instantiable {
				public init() {}
			}
		""")
		#expect(refusals.refusals == [nil])
		#expect(refusals.valueDifferences == [])
	}

	/// `Zone` builds itself in a loop of builders and builds `Spin`, which the configuration of `Zone` leaves out, whose erased
	/// builder makes `Zone` again: the walk hands that `Zone` the configuration of the lap that built the `Spin`, so an
	/// override of the loop reaches every lap, through the erased builder too (corpus base seed 526). The records enter
	/// `Spin`'s place left out, and its erased builder's place then reads the nearest configuration of `Zone`.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_handsLoopsOverrideToErasedBuilderBeneathMemberLeftOut_whenLapBuildsIt() async throws {
		let output = try await executeSafeDIToolTest(swiftFileContent: [
			"""
			@Instantiable(generateMock: true)
			public final class Zone: Instantiable {
			    public init(mark: Mark, zoneBuilder: Instantiator<Zone>, spinBuilder: Instantiator<Spin>) { self.mark = mark; self.zoneBuilder = zoneBuilder; self.spinBuilder = spinBuilder }
			    @Instantiated let mark: Mark
			    @Instantiated let zoneBuilder: Instantiator<Zone>
			    @Instantiated let spinBuilder: Instantiator<Spin>
			}
			""",
			"""
			@Instantiable
			public final class Spin: Instantiable {
			    public init(anyZoneBuilder: ErasedInstantiator<(), AnyZone>) { self.anyZoneBuilder = anyZoneBuilder }
			    @Instantiated(fulfilledByType: "Zone", erasedToConcreteExistential: true) let anyZoneBuilder: ErasedInstantiator<(), AnyZone>
			}

			public final class AnyZone {
			    public init(_ value: Zone) { self.value = value }
			    public let value: Zone
			}
			""",
			"""
			@Instantiable
			public final class Mark: Instantiable {
			    public init() {}
			}
			""",
		], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["Zone+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Zone {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            mark: (() -> Mark)? = nil,
		            zoneBuilder: Zone.SafeDIMockConfiguration = .init(),
		            spinBuilder: Spin.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                mark: mark,
		                zoneBuilder: zoneBuilder,
		                spinBuilder: spinBuilder
		            )
		        }

		        var mark: (() -> Mark)? { __safeDI_storage.mark }
		        var zoneBuilder: Zone.SafeDIMockConfiguration { __safeDI_storage.zoneBuilder }
		        var spinBuilder: Spin.SafeDIMockConfiguration { __safeDI_storage.spinBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                mark: (() -> Mark)?,
		                zoneBuilder: Zone.SafeDIMockConfiguration,
		                spinBuilder: Spin.SafeDIMockConfiguration
		            ) {
		                self.mark = mark
		                self.zoneBuilder = zoneBuilder
		                self.spinBuilder = spinBuilder
		            }

		            let mark: (() -> Mark)?
		            let zoneBuilder: Zone.SafeDIMockConfiguration
		            let spinBuilder: Spin.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Zone {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        let mark = if let safeDIBuilder = safeDIOverrides.mark { safeDIBuilder() } else { Mark() }
		        func __safeDI_zoneBuilder(__safeDI_entered: __safeDI_Entered<Zone.SafeDIMockConfiguration>) -> Zone {
		            let mark = if let safeDIBuilder = __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.mark { safeDIBuilder() } else { Mark() }
		            let zoneBuilder = Instantiator<Zone> { __safeDI_zoneBuilder(__safeDI_entered: __safeDI_entered.leavingOut.enteringFieldFirst(0, Zone.SafeDIMockConfiguration(), ownFieldLeftOut: true)) }
		            let spinBuilder = Instantiator<Spin> { __safeDI_spinBuilder(__safeDI_entered: __safeDI_entered.leavingOut.enteringFieldFirst(1, Spin.SafeDIMockConfiguration(), ownFieldLeftOut: true)) }
		            return if __safeDI_entered.isLeftOut { Zone(mark: mark, zoneBuilder: zoneBuilder, spinBuilder: spinBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(mark, zoneBuilder, spinBuilder) } else { Zone(mark: mark, zoneBuilder: zoneBuilder, spinBuilder: spinBuilder) }
		        }
		        func __safeDI_spinBuilder(__safeDI_entered: __safeDI_Entered<Spin.SafeDIMockConfiguration>) -> Spin {
		            let anyZoneBuilder = ErasedInstantiator<(), AnyZone> { __safeDI_anyZoneBuilder(__safeDI_entered: __safeDI_entered.enteringFieldFirst(2, __safeDI_entered.isLeftOut ? Zone.SafeDIMockConfiguration() : __safeDI_entered.configuration.anyZoneBuilder)) }
		            return if __safeDI_entered.isLeftOut { Spin(anyZoneBuilder: anyZoneBuilder) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(anyZoneBuilder) } else { Spin(anyZoneBuilder: anyZoneBuilder) }
		        }
		        func __safeDI_anyZoneBuilder(__safeDI_entered: __safeDI_Entered<Zone.SafeDIMockConfiguration>) -> AnyZone {
		            let mark = if let safeDIBuilder = __safeDI_entered.isLeftOut ? nil : __safeDI_entered.configuration.mark { safeDIBuilder() } else { Mark() }
		            let zoneBuilder = Instantiator<Zone> { __safeDI_zoneBuilder(__safeDI_entered: __safeDI_entered.leavingOut.enteringFieldFirst(0, Zone.SafeDIMockConfiguration(), ownFieldLeftOut: true)) }
		            let spinBuilder = Instantiator<Spin> { __safeDI_spinBuilder(__safeDI_entered: __safeDI_entered.leavingOut.enteringFieldFirst(1, Spin.SafeDIMockConfiguration(), ownFieldLeftOut: true)) }
		            return if __safeDI_entered.isLeftOut { AnyZone(Zone(mark: mark, zoneBuilder: zoneBuilder, spinBuilder: spinBuilder)) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { AnyZone(safeDIBuilder(mark, zoneBuilder, spinBuilder)) } else { AnyZone(Zone(mark: mark, zoneBuilder: zoneBuilder, spinBuilder: spinBuilder)) }
		        }
		        let zoneBuilder = Instantiator<Zone> { __safeDI_zoneBuilder(__safeDI_entered: __safeDI_entered.enteringFieldFirst(0, safeDIOverrides.zoneBuilder)) }
		        let spinBuilder = Instantiator<Spin> { __safeDI_spinBuilder(__safeDI_entered: __safeDI_entered.enteringFieldFirst(1, safeDIOverrides.spinBuilder)) }
		        return Zone(mark: mark, zoneBuilder: zoneBuilder, spinBuilder: spinBuilder)
		    }
		}
		#endif

		#if DEBUG
		extension Zone {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            mark: (() -> Mark)? = nil,
		            _ safeDIBuilder: ((Mark, Instantiator<Zone>, Instantiator<Spin>) -> Zone)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                mark: mark,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var mark: (() -> Mark)? { __safeDI_storage.mark }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Mark, Instantiator<Zone>, Instantiator<Spin>) -> Zone)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                mark: (() -> Mark)?,
		                safeDIBuilder: ((Mark, Instantiator<Zone>, Instantiator<Spin>) -> Zone)?
		            ) {
		                self.mark = mark
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let mark: (() -> Mark)?
		            let safeDIBuilder: ((Mark, Instantiator<Zone>, Instantiator<Spin>) -> Zone)?
		        }
		    }
		}
		#endif
		""")
	}

	/// `First` declares `value`, which `Page` receives only if available, and `Second` does not: the calls of `Page`'s cycle
	/// answer `value` apart, so `Page`'s one function takes `value` as a parameter, which each call passes what it sees.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutRootFromNodeRecords_whenCyclePlacesCallersAnswerOnlyIfAvailableLabelApart() async throws {
		let refusals = try await rootRefusalsAndValueDifferences(of: """
			@Instantiable(generateMock: true)
			public struct Root: Instantiable {
				public init(first: First, second: Second) { self.first = first; self.second = second }
				@Instantiated let first: First
				@Instantiated let second: Second
			}

			@Instantiable
			public struct First: Instantiable {
				public init(value: Value, pageBuilder: Instantiator<Page>) { self.value = value; self.pageBuilder = pageBuilder }
				@Instantiated let value: Value
				@Instantiated let pageBuilder: Instantiator<Page>
			}

			@Instantiable
			public struct Second: Instantiable {
				public init(pageBuilder: Instantiator<Page>) { self.pageBuilder = pageBuilder }
				@Instantiated let pageBuilder: Instantiator<Page>
			}

			@Instantiable
			public struct Page: Instantiable {
				public init(value: Value?, detailBuilder: Instantiator<Detail>) { self.value = value; self.detailBuilder = detailBuilder }
				@Received(onlyIfAvailable: true) let value: Value?
				@Instantiated let detailBuilder: Instantiator<Detail>
			}

			@Instantiable
			public struct Detail: Instantiable {
				public init(pageBuilder: Instantiator<Page>) { self.pageBuilder = pageBuilder }
				@Instantiated let pageBuilder: Instantiator<Page>
			}

			@Instantiable
			public struct Value: Instantiable {
				public init() {}
			}
		""")
		#expect(refusals.refusals == [nil])
		#expect(refusals.valueDifferences == [])
	}

	/// `Root` builds `Reader`'s `@Sendable` builder and `Holder`, which declares `value` and builds `Reader`'s builder too;
	/// `Reader` receives `value` only if available, and the mock binds `value`'s wrapper apart. `Reader`'s one function takes
	/// `value` as a parameter, which the root's call passes the mock's wrapper and `Holder`'s call passes `Holder`'s own
	/// `value`, as 2.4.5 hands each its own (families seed 748).
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesEachCallTheValueItSees_whenPlaceWithoutCycleReadsLabelWhoseWrapperMockBindsApart() async throws {
		let fixture = ["F0.swift": """
			public protocol Value: Sendable {}

			@Instantiable(generateMock: true)
			public final class Root: Instantiable, Sendable {
				public init(readerBuilder: SendableInstantiator<Reader>, holder: Holder) { self.readerBuilder = readerBuilder; self.holder = holder }
				@Instantiated let readerBuilder: SendableInstantiator<Reader>
				@Instantiated let holder: Holder
			}

			@Instantiable
			public final class Holder: Instantiable, Sendable {
				public init(value: SendableLazilyInstantiated<Value>, readerBuilder: SendableInstantiator<Reader>) { self.value = value; self.readerBuilder = readerBuilder }
				@Instantiated(fulfilledByType: "DefaultValue") let value: SendableLazilyInstantiated<Value>
				@Instantiated let readerBuilder: SendableInstantiator<Reader>
			}

			@Instantiable
			public final class Reader: Instantiable, Sendable {
				public init(value: SendableLazilyInstantiated<Value>?) { self.value = value }
				@Received(onlyIfAvailable: true) let value: SendableLazilyInstantiated<Value>?
			}

			@Instantiable
			public final class DefaultValue: Instantiable, Value {
				public init() {}
			}
		"""]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["F0+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            readerBuilder: (@Sendable (SendableLazilyInstantiated<Value>?) -> Reader)? = nil,
		            holder: Holder.SafeDIMockConfiguration = .init(),
		            value: Value? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                readerBuilder: readerBuilder,
		                holder: holder
		            )
		            self.value = value
		        }

		        var readerBuilder: (@Sendable (SendableLazilyInstantiated<Value>?) -> Reader)? { __safeDI_storage.readerBuilder }
		        var holder: Holder.SafeDIMockConfiguration { __safeDI_storage.holder }
		        let value: Value?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                readerBuilder: (@Sendable (SendableLazilyInstantiated<Value>?) -> Reader)?,
		                holder: Holder.SafeDIMockConfiguration
		            ) {
		                self.readerBuilder = readerBuilder
		                self.holder = holder
		            }

		            let readerBuilder: (@Sendable (SendableLazilyInstantiated<Value>?) -> Reader)?
		            let holder: Holder.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let value: Value? = safeDIOverrides.value
		        let value_sendableLazilyInstantiated = value.map { instance in SendableLazilyInstantiated<Value> { instance } }
		        let __safeDI_readerBuilder__safeDIBuilder = safeDIOverrides.readerBuilder
		        @Sendable nonisolated func __safeDI_readerBuilder(value: SendableLazilyInstantiated<Value>?, safeDIOverrides: (@Sendable (SendableLazilyInstantiated<Value>?) -> Reader)?) -> Reader {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder(value) } else { Reader(value: value) }
		        }
		        let readerBuilder = SendableInstantiator<Reader> {
		            __safeDI_readerBuilder(value: value_sendableLazilyInstantiated, safeDIOverrides: __safeDI_readerBuilder__safeDIBuilder)
		        }
		        @Sendable nonisolated func __safeDI_value(safeDIOverrides: (@Sendable () -> Value)?) -> Value {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder() } else { DefaultValue() }
		        }
		        func __safeDI_holder(safeDIOverrides: Holder.SafeDIMockConfiguration) -> Holder {
		            let __safeDI_value__safeDIBuilder = safeDIOverrides.value
		            let value = SendableLazilyInstantiated<Value> {
		                __safeDI_value(safeDIOverrides: __safeDI_value__safeDIBuilder)
		            }
		            let __safeDI_readerBuilder__safeDIBuilder = safeDIOverrides.readerBuilder
		            let readerBuilder = SendableInstantiator<Reader> {
		                __safeDI_readerBuilder(value: value, safeDIOverrides: __safeDI_readerBuilder__safeDIBuilder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(value, readerBuilder) } else { Holder(value: value, readerBuilder: readerBuilder) }
		        }
		        let holder: Holder = __safeDI_holder(safeDIOverrides: safeDIOverrides.holder)
		        return Root(readerBuilder: readerBuilder, holder: holder)
		    }
		}
		#endif
		""")
	}

	/// `Root` and `Holder` each build `Middle`, which builds `Inner`, which builds `Reader`, which receives `value` only if
	/// available; `Holder` declares `value` as a `LazilyInstantiated`, and the root sees `mock()`'s override, so one function
	/// per type serves both routes. `Middle`'s and `Inner`'s functions take `value` in the form `Reader` receives, the
	/// wrapper: the root's call passes the wrapper `mock()` makes and `Holder`'s call its own `value`, unforced, as 2.4.5
	/// hands `Reader` beneath `Holder` the `Holder`'s value (the value harness's `mock-holder-reader-gets-root-lazy-value`).
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesHolderItsOwnLazyValueThroughSharedFunctions_whenReaderBeneathTypeBuiltOnTwoRoutesReceivesValueOnlyIfAvailable() async throws {
		let fixture = ["F0.swift": """
			public protocol Value {}

			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
				public init(middleBuilder: Instantiator<Middle>, holder: Holder) { self.middleBuilder = middleBuilder; self.holder = holder }
				@Instantiated let middleBuilder: Instantiator<Middle>
				@Instantiated let holder: Holder
			}

			@Instantiable
			public final class Holder: Instantiable {
				public init(value: LazilyInstantiated<Value>, middleBuilder: Instantiator<Middle>) { self.value = value; self.middleBuilder = middleBuilder }
				@Instantiated(fulfilledByType: "DefaultValue") let value: LazilyInstantiated<Value>
				@Instantiated let middleBuilder: Instantiator<Middle>
			}

			@Instantiable
			public final class Middle: Instantiable {
				public init(innerBuilder: Instantiator<Inner>) { self.innerBuilder = innerBuilder }
				@Instantiated let innerBuilder: Instantiator<Inner>
			}

			@Instantiable
			public final class Inner: Instantiable {
				public init(readerBuilder: Instantiator<Reader>) { self.readerBuilder = readerBuilder }
				@Instantiated let readerBuilder: Instantiator<Reader>
			}

			@Instantiable
			public final class Reader: Instantiable {
				public init(value: LazilyInstantiated<Value>?) { self.value = value }
				@Received(onlyIfAvailable: true) let value: LazilyInstantiated<Value>?
			}

			@Instantiable
			public final class DefaultValue: Instantiable, Value {
				public init() {}
			}
		"""]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["F0+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            middleBuilder: Middle.SafeDIMockConfiguration = .init(),
		            holder: Holder.SafeDIMockConfiguration = .init(),
		            value: Value? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                middleBuilder: middleBuilder,
		                holder: holder
		            )
		            self.value = value
		        }

		        var middleBuilder: Middle.SafeDIMockConfiguration { __safeDI_storage.middleBuilder }
		        var holder: Holder.SafeDIMockConfiguration { __safeDI_storage.holder }
		        let value: Value?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                middleBuilder: Middle.SafeDIMockConfiguration,
		                holder: Holder.SafeDIMockConfiguration
		            ) {
		                self.middleBuilder = middleBuilder
		                self.holder = holder
		            }

		            let middleBuilder: Middle.SafeDIMockConfiguration
		            let holder: Holder.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let value: Value? = safeDIOverrides.value
		        let value_lazilyInstantiated = value.map { instance in LazilyInstantiated<Value> { instance } }
		        func __safeDI_middleBuilder(value: LazilyInstantiated<Value>?, safeDIOverrides: Middle.SafeDIMockConfiguration) -> Middle {
		            let innerBuilder = Instantiator<Inner> {
		                __safeDI_innerBuilder(value: value, safeDIOverrides: safeDIOverrides.innerBuilder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(innerBuilder) } else { Middle(innerBuilder: innerBuilder) }
		        }
		        func __safeDI_innerBuilder(value: LazilyInstantiated<Value>?, safeDIOverrides: Inner.SafeDIMockConfiguration) -> Inner {
		            let readerBuilder = Instantiator<Reader> {
		                __safeDI_readerBuilder(value: value, safeDIOverrides: safeDIOverrides.readerBuilder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(readerBuilder) } else { Inner(readerBuilder: readerBuilder) }
		        }
		        func __safeDI_readerBuilder(value: LazilyInstantiated<Value>?, safeDIOverrides: ((LazilyInstantiated<Value>?) -> Reader)?) -> Reader {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder(value) } else { Reader(value: value) }
		        }
		        let middleBuilder = Instantiator<Middle> {
		            __safeDI_middleBuilder(value: value_lazilyInstantiated, safeDIOverrides: safeDIOverrides.middleBuilder)
		        }
		        func __safeDI_value(safeDIOverrides: (() -> Value)?) -> Value {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder() } else { DefaultValue() }
		        }
		        func __safeDI_holder(safeDIOverrides: Holder.SafeDIMockConfiguration) -> Holder {
		            let value = LazilyInstantiated<Value> {
		                __safeDI_value(safeDIOverrides: safeDIOverrides.value)
		            }
		            let middleBuilder = Instantiator<Middle> {
		                __safeDI_middleBuilder(value: value, safeDIOverrides: safeDIOverrides.middleBuilder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(value, middleBuilder) } else { Holder(value: value, middleBuilder: middleBuilder) }
		        }
		        let holder: Holder = __safeDI_holder(safeDIOverrides: safeDIOverrides.holder)
		        return Root(middleBuilder: middleBuilder, holder: holder)
		    }
		}
		#endif
		""")
	}

	/// `Root` builds `T5` and `T3`'s erased builder, a loop of `@Sendable` builders that make each other again, and `T1`,
	/// which receives `T3`'s builder only if available; `T5`'s and `T3`'s functions take the places the mock's cycles
	/// entered, and each makes the other again with no level's overrides to hand. Each rebinding hands the other's
	/// function the root's override entered beneath the places entered above it, as the walk makes it again there, so the
	/// records lay the root out, and its values equal the walk's (a drawn graph's shape).
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutLoopFromNodeRecords_whenLoopMembersTakingEnteredPlacesMakeEachOtherAgainWithNoLevel() async throws {
		let refusals = try await rootRefusalsAndValueDifferences(of: """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
				public init(t5Builder: SendableInstantiator<T5>, t1: T1, t0: T0, anyT3Builder: SendableErasedInstantiator<T3?, AnyT3>, service: Service) {
					self.t5Builder = t5Builder
					self.t1 = t1
					self.t0 = t0
					self.anyT3Builder = anyT3Builder
					self.service = service
				}
				@Instantiated let t5Builder: SendableInstantiator<T5>
				@Instantiated let t1: T1
				@Instantiated let t0: T0
				@Instantiated(fulfilledByType: "T3", erasedToConcreteExistential: true) let anyT3Builder: SendableErasedInstantiator<T3?, AnyT3>
				@Instantiated let service: Service
			}

			@Instantiable
			public final class Service: Instantiable, Sendable {
				public init() {}
			}

			@Instantiable
			public final class T0: Instantiable, @unchecked Sendable {
				public init(t2: T2) { self.t2 = t2 }
				@Instantiated let t2: T2
			}

			@Instantiable
			public final class T1: Instantiable, @unchecked Sendable {
				public init(anyT5Builder: ErasedInstantiator<T2, AnyT5>, anyT3Builder: SendableErasedInstantiator<T3?, AnyT3>?) {
					self.anyT5Builder = anyT5Builder
					self.anyT3Builder = anyT3Builder
				}
				@Instantiated(fulfilledByType: "T5", erasedToConcreteExistential: true) let anyT5Builder: ErasedInstantiator<T2, AnyT5>
				@Received(onlyIfAvailable: true) let anyT3Builder: SendableErasedInstantiator<T3?, AnyT3>?
			}

			@Instantiable
			public final class T2: Instantiable, @unchecked Sendable {
				public init(t3Builder: Instantiator<T3>, t5Builder: SendableInstantiator<T5>) {
					self.t3Builder = t3Builder
					self.t5Builder = t5Builder
				}
				@Instantiated let t3Builder: Instantiator<T3>
				@Received let t5Builder: SendableInstantiator<T5>
			}

			@Instantiable
			public final class T3: Instantiable, @unchecked Sendable {
				public init(t1: T3?, t2Builder: SendableInstantiator<T2>, t5Builder: SendableInstantiator<T5>) {
					self.t1 = t1
					self.t2Builder = t2Builder
					self.t5Builder = t5Builder
				}
				@Forwarded let t1: T3?
				@Instantiated let t2Builder: SendableInstantiator<T2>
				@Received let t5Builder: SendableInstantiator<T5>
			}

			public final class AnyT3: Sendable {
				public init(_ value: T3) { self.value = value }
				public let value: T3
			}

			@Instantiable
			public final class T5: Instantiable, @unchecked Sendable {
				public init(t2: T2, t1Builder: SendableInstantiator<T1>, service: Service) {
					self.t2 = t2
					self.t1Builder = t1Builder
					self.service = service
				}
				@Forwarded let t2: T2
				@Instantiated let t1Builder: SendableInstantiator<T1>
				@Received let service: Service
			}

			public final class AnyT5: Sendable {
				public init(_ value: T5) { self.value = value }
				public let value: T5
			}
		""")
		#expect(refusals.refusals == [nil])
		#expect(refusals.valueDifferences == [])
	}

	// MARK: Private

	/// The refusals reported for `Root`'s mock, and the differences between its values laid out from node records and by
	/// the walk, where compile verification is on.
	private mutating func rootRefusalsAndValueDifferences(of source: String) async throws -> (refusals: [String?], valueDifferences: [String]) {
		let files = ["F0.swift": source]
		let walkOutput = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		var filesMade = [URL]()
		let output = try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesMade)
		}
		continuation.finish()
		filesToDelete += filesMade
		var refusals = [String?]()
		for await report in stream where report.root == "Root" {
			refusals.append(report.refusal)
		}
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: files, generatedFiles: try #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: files, generatedFiles: try #require(walkOutput.generatedFiles)),
			probes: [DifferentialValueProbe("Root.mock()")],
			filesToDelete: &filesToDelete,
		)
		return (refusals, comparison.map { $0.differences.isEmpty ? [] : ["\($0.report)"] } ?? [])
	}

	private var filesToDelete: [URL]
}
