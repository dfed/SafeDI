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

/// An internal mock root one of whose variants is called where the calls answer a receive only if available apart: a
/// required receive, the mocked type’s own or one on a cycle, pins the label at some calls (`OnlyIfAvailableAnswers`),
/// and the variant reads the mock root’s override, named apart in its own form or its optional
/// (`NodeRecords+MockNamesApart.swift`), at the others; or a rename only if available reads a label its calls answer
/// apart. Each shape is laid out from its world’s node records, and its
/// values equal those the mock’s walk builds, which writes what 2.4.5 writes.
struct SafeDIToolNodeRecordsMockOnlyIfAvailableApartTests: ~Copyable {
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

	@Test(arguments: [
		Self.promotedDependencyBesidePin,
		Self.pinnedPlaceWithFunctionBesidePromotedDependency,
		Self.pinnedPlaceBeneathChildBesidePromotedDependency,
		Self.pinnedPlaceBeneathChildBuiltAfterPromotedDependency,
		Self.requiredReceiveOnSecondLap,
		Self.requiredReceiveAbovePins,
		Self.renameOfRenameBuiltBesideAndBeneathItsFulfillingRename,
		Self.renameOfRenameBuiltBeforeItsFulfillingRename,
		Self.instantiatedBuilderBesideAliasReadingOverride,
		Self.rootCallAfterRootBindsLabelFirstCallPassedNil,
		Self.builderCalledWhereNoDeclarationSitsAbove,
		Self.uncoveredValueOnCycleBackToMockedType,
		Self.uncoveredLazyValueOnCycleBackToMockedType,
		Self.uncoveredLazyValueOfChildOnCycleBackToMockedType,
		Self.uncoveredValueBesidePromotedLazyReceiveOnCycleBackToMockedType,
		Self.renameBeneathMockedTypesReceiveOfLabelInAnotherForm,
		Self.nearestFunctionAboveRendererTakesRootsName,
		Self.nearestFunctionAboveRenameReaderTakesRootsName,
		Self.nearestFunctionAboveRendererTakesRootsNameInWorldWithCycleFacts,
		Self.lazyVariantTakesNameItsCallsSeeApartInWorldWithCycleFacts,
		Self.renameBeneathPromotedReceiveOfLabelInAnotherFormRootBindsUnderLabel,
		Self.cycleVariantPinnedBeneathChildReadsLabelRootBindsInItsForm,
		Self.placePinnedBeneathChildSharesFunctionWithCycleVariant,
	])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenCallsOfOneVariantAnswerReceiveOnlyIfAvailableApart(shape: OnlyIfAvailableApartShape) async throws {
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: shape.files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: shape.files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter { $0.isMockRoot && $0.root == shape.mockRoot }.map(\.isLaidOutFromNodeRecords) == [true], "\(shape.name)")
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: shape.files, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: shape.files, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: ([shape.mockCall ?? "\(shape.mockRoot).mock()"] + shape.laterProbes).map { DifferentialValueProbe($0) },
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(shape.name): \(comparison.report)")
	}

	/// `Pane`’s one function serves its place beneath `Plain`, which sees the mock root’s `token`, and its places beneath
	/// `Opener` and `Drawer`, each of which builds its own: the lazy `Reader` each builds reads the `token` its caller
	/// passes, as 2.4.5 builds it, where the mock’s walk reads the mock root’s for all three (corpus seed 938).
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsTokenItsCallerBuilds_whenOneFunctionServesPlacesThatSeeTheMockRootsNameApart() async throws {
		let shape = Self.mergedFunctionReadsItsOwnParameterBesideRootsName
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: shape.files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter { $0.isMockRoot && $0.root == shape.mockRoot }.map(\.isLaidOutFromNodeRecords) == [true])
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: shape.files, generatedFiles: #require(output.generatedFiles)),
			probes: shape.laterProbes.map { DifferentialValueProbe($0) },
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		#expect(description == """
		probe Screen.mock().opener.paneBuilder.instantiate().reader.instance.token?.instance
		<1> Token
		probe Screen.mock().drawer.pane.instance.reader.instance.token?.instance
		<1> Token

		""")
	}

	/// `Cache` receives `session` only if available, by value, and is built before `Feed`, whose lazy `session` the mock
	/// root names apart from `Entry`’s `session` of another type. The walk passes `Cache` `nil`, since no `session` is
	/// declared where it is built, so its builder function binds no wrapper under the label: the records lay the root out
	/// and pass `nil`, as 2.4.5 does (public corpus seed 591).
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesNilToReceiveOnlyIfAvailable_whenLazyWrapperRootNamesApartIsDeclaredAfterIt() async throws {
		let files = [
			"Screen.swift": """
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(cache: Cache, feed: Feed) {
			        self.cache = cache
			        self.feed = feed
			    }
			    @Instantiated let cache: Cache
			    @Instantiated let feed: Feed
			}

			@Instantiable
			public final class Cache: Instantiable {
			    public init(session: Session?, entry: Entry) {
			        self.session = session
			        self.entry = entry
			    }
			    @Received(onlyIfAvailable: true) let session: Session?
			    @Instantiated let entry: Entry
			}

			@Instantiable
			public final class Entry: Instantiable {
			    public init(session: Mark) {
			        self.session = session
			    }
			    @Received let session: Mark
			}

			@Instantiable
			public final class Mark: Instantiable {
			    public init() {}
			}

			@Instantiable
			public final class Feed: Instantiable {
			    public init(session: LazilyInstantiated<Session>) {
			        self.session = session
			    }
			    @Received let session: LazilyInstantiated<Session>
			}

			@Instantiable
			public final class Session: Instantiable {
			    public init() {}
			}
			""",
		]
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: files, generatedFiles: #require(output.generatedFiles)),
			probes: [DifferentialValueProbe("Screen.mock().cache.session"), DifferentialValueProbe("Screen.mock().feed.session.instance")],
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		#expect(description == """
		probe Screen.mock().cache.session
		nil
		probe Screen.mock().feed.session.instance
		<1> Session

		""")
	}

	/// `Holder`’s mock function builds `Screen` beneath `Owner`, which builds its own `value`, and beneath `Plain`, which sees
	/// the mock root’s: the `Screen` beneath `Owner` reads `Owner`’s `value`, in either declaration order, as 2.4.5
	/// builds it, where the records’ layout before it read the mock root’s there (corpus seed 938, in reverse declaration order).
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_readsValueItsCallerBuilds_whenOneFunctionBuildsTypeBeneathCallerThatBuildsValueAndBeneathMockRoot(declaresInReverse: Bool) async throws {
		let files = ["Fixture.swift": declaresInReverse ? Self.callerBuildsValueBesideMockRootsInReverse : Self.callerBuildsValueBesideMockRoots]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["Fixture+SafeDIMock.swift"] == generatedFileHeader + """
		#if canImport(SafeDI)
		import SafeDI
		#endif

		#if DEBUG
		extension Holder {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            screen: Screen.SafeDIMockConfiguration = .init(),
		            value: Value? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screen: screen
		            )
		            self.value = value
		        }

		        var screen: Screen.SafeDIMockConfiguration { __safeDI_storage.screen }
		        let value: Value?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screen: Screen.SafeDIMockConfiguration
		            ) {
		                self.screen = screen
		            }

		            let screen: Screen.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        flag: Int = 0,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Holder {
		        let value: Value? = safeDIOverrides.value
		        let value_sendableLazilyInstantiated = value.map { instance in SendableLazilyInstantiated<Value> { instance } }
		        func __safeDI_reader(safeDIOverrides: Reader.SafeDIMockConfiguration) -> Reader {
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(value_sendableLazilyInstantiated, safeDIOverrides.flag) } else { Reader(value: value_sendableLazilyInstantiated, flag: safeDIOverrides.flag) }
		        }
		        func __safeDI_screen(safeDIOverrides: Screen.SafeDIMockConfiguration) -> Screen {
		            let reader: Reader = __safeDI_reader(safeDIOverrides: safeDIOverrides.reader)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(reader, value_sendableLazilyInstantiated, safeDIOverrides.flag) } else { Screen(reader: reader, value: value_sendableLazilyInstantiated, flag: safeDIOverrides.flag) }
		        }
		        let screen: Screen = __safeDI_screen(safeDIOverrides: safeDIOverrides.screen)
		        return Holder(screen: screen, flag: flag)
		    }
		}
		#endif

		#if DEBUG
		extension Holder {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            screen: Screen.SafeDIMockConfiguration = .init(),
		            flag: Int = 0,
		            _ safeDIBuilder: ((Screen, Int) -> Holder)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                screen: screen,
		                flag: flag,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var screen: Screen.SafeDIMockConfiguration { __safeDI_storage.screen }
		        var flag: Int { __safeDI_storage.flag }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Screen, Int) -> Holder)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                screen: Screen.SafeDIMockConfiguration,
		                flag: Int,
		                safeDIBuilder: ((Screen, Int) -> Holder)?
		            ) {
		                self.screen = screen
		                self.flag = flag
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let screen: Screen.SafeDIMockConfiguration
		            let flag: Int
		            let safeDIBuilder: ((Screen, Int) -> Holder)?
		        }
		    }
		}
		#endif

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            plain: Plain.SafeDIMockConfiguration = .init(),
		            owner: Owner.SafeDIMockConfiguration = .init(),
		            value: Value? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                plain: plain,
		                owner: owner
		            )
		            self.value = value
		        }

		        var plain: Plain.SafeDIMockConfiguration { __safeDI_storage.plain }
		        var owner: Owner.SafeDIMockConfiguration { __safeDI_storage.owner }
		        let value: Value?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                plain: Plain.SafeDIMockConfiguration,
		                owner: Owner.SafeDIMockConfiguration
		            ) {
		                self.plain = plain
		                self.owner = owner
		            }

		            let plain: Plain.SafeDIMockConfiguration
		            let owner: Owner.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        flag: Int = 0,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let value: Value? = safeDIOverrides.value
		        let value_sendableLazilyInstantiated = value.map { instance in SendableLazilyInstantiated<Value> { instance } }
		        func __safeDI_holder(value: SendableLazilyInstantiated<Value>?, safeDIOverrides: Holder.SafeDIMockConfiguration) -> Holder {
		            let screen: Screen = __safeDI_screen(value: value, safeDIOverrides: safeDIOverrides.screen)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(screen, safeDIOverrides.flag) } else { Holder(screen: screen, flag: safeDIOverrides.flag) }
		        }
		        func __safeDI_screen(value: SendableLazilyInstantiated<Value>?, safeDIOverrides: Screen.SafeDIMockConfiguration) -> Screen {
		            let reader: Reader = __safeDI_reader(value: value, safeDIOverrides: safeDIOverrides.reader)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(reader, value, safeDIOverrides.flag) } else { Screen(reader: reader, value: value, flag: safeDIOverrides.flag) }
		        }
		        func __safeDI_reader(value: SendableLazilyInstantiated<Value>?, safeDIOverrides: Reader.SafeDIMockConfiguration) -> Reader {
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(value, safeDIOverrides.flag) } else { Reader(value: value, flag: safeDIOverrides.flag) }
		        }
		        func __safeDI_lazyHolder(value: SendableLazilyInstantiated<Value>?, safeDIOverrides: LazyHolder.SafeDIMockConfiguration) -> LazyHolder {
		            let screen = LazilyInstantiated<Screen> {
		                __safeDI_screen_(value: value, safeDIOverrides: safeDIOverrides.screen)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(screen, safeDIOverrides.flag) } else { LazyHolder(screen: screen, flag: safeDIOverrides.flag) }
		        }
		        func __safeDI_screen_(value: SendableLazilyInstantiated<Value>?, safeDIOverrides: Screen.SafeDIMockConfiguration) -> Screen {
		            let reader: Reader = __safeDI_reader(value: value, safeDIOverrides: safeDIOverrides.reader)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(reader, value_sendableLazilyInstantiated, safeDIOverrides.flag) } else { Screen(reader: reader, value: value_sendableLazilyInstantiated, flag: safeDIOverrides.flag) }
		        }
		        func __safeDI_plain(value: SendableLazilyInstantiated<Value>?, safeDIOverrides: Plain.SafeDIMockConfiguration) -> Plain {
		            let holder: Holder = __safeDI_holder(value: value, safeDIOverrides: safeDIOverrides.holder)
		            let lazyHolder: LazyHolder = __safeDI_lazyHolder(value: value, safeDIOverrides: safeDIOverrides.lazyHolder)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(holder, lazyHolder, safeDIOverrides.flag) } else { Plain(holder: holder, lazyHolder: lazyHolder, flag: safeDIOverrides.flag) }
		        }
		        let plain: Plain = __safeDI_plain(value: value_sendableLazilyInstantiated, safeDIOverrides: safeDIOverrides.plain)
		        @Sendable nonisolated func __safeDI_value(safeDIOverrides: Value.SafeDIMockConfiguration) -> Value {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.flag()) } else { Value(flag: safeDIOverrides.flag()) }
		        }
		        func __safeDI_owner(safeDIOverrides: Owner.SafeDIMockConfiguration) -> Owner {
		            let __safeDI_value__overrides = safeDIOverrides.value
		            let value = SendableLazilyInstantiated<Value> {
		                __safeDI_value(safeDIOverrides: __safeDI_value__overrides)
		            }
		            let holder: Holder = __safeDI_holder(value: value, safeDIOverrides: safeDIOverrides.holder)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(holder, value, safeDIOverrides.flag) } else { Owner(holder: holder, value: value, flag: safeDIOverrides.flag) }
		        }
		        let owner: Owner = __safeDI_owner(safeDIOverrides: safeDIOverrides.owner)
		        return Root(plain: plain, owner: owner, flag: flag)
		    }
		}
		#endif

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            reader: Reader.SafeDIMockConfiguration = .init(),
		            value: Value? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                reader: reader
		            )
		            self.value = value
		        }

		        var reader: Reader.SafeDIMockConfiguration { __safeDI_storage.reader }
		        let value: Value?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                reader: Reader.SafeDIMockConfiguration
		            ) {
		                self.reader = reader
		            }

		            let reader: Reader.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        flag: Int = 0,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let value: Value? = safeDIOverrides.value
		        let value_sendableLazilyInstantiated = value.map { instance in SendableLazilyInstantiated<Value> { instance } }
		        func __safeDI_reader() -> Reader {
		            return if let safeDIBuilder = safeDIOverrides.reader.safeDIBuilder { safeDIBuilder(value_sendableLazilyInstantiated, safeDIOverrides.reader.flag) } else { Reader(value: value_sendableLazilyInstantiated, flag: safeDIOverrides.reader.flag) }
		        }
		        let reader: Reader = __safeDI_reader()
		        return Screen(reader: reader, value: value_sendableLazilyInstantiated, flag: flag)
		    }
		}
		#endif

		#if DEBUG
		extension Screen {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            reader: Reader.SafeDIMockConfiguration = .init(),
		            flag: Int = 0,
		            _ safeDIBuilder: ((Reader, SendableLazilyInstantiated<Value>?, Int) -> Screen)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                reader: reader,
		                flag: flag,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var reader: Reader.SafeDIMockConfiguration { __safeDI_storage.reader }
		        var flag: Int { __safeDI_storage.flag }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Reader, SendableLazilyInstantiated<Value>?, Int) -> Screen)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                reader: Reader.SafeDIMockConfiguration,
		                flag: Int,
		                safeDIBuilder: ((Reader, SendableLazilyInstantiated<Value>?, Int) -> Screen)?
		            ) {
		                self.reader = reader
		                self.flag = flag
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let reader: Reader.SafeDIMockConfiguration
		            let flag: Int
		            let safeDIBuilder: ((Reader, SendableLazilyInstantiated<Value>?, Int) -> Screen)?
		        }
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Fixture+SafeDIMock.swift"] ?? "")")
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: files, generatedFiles: #require(output.generatedFiles)),
			probes: [DifferentialValueProbe("Root.mock().owner")],
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		#expect(description == """
		probe Root.mock().owner
		<1> Owner
		  holder: <2> Holder
		    screen: <3> Screen
		      reader: <4> Reader
		        value: <5> SendableLazilyInstantiated<Value> (instance read last)
		      value: <6> SendableLazilyInstantiated<Value> (instance read last)
		  value: <7> SendableLazilyInstantiated<Value> (instance read last)
		<5>.instance: <8> Value
		<6>.instance: <8> Value (seen)
		<7>.instance: <8> Value (seen)

		""")
	}

	/// `Root` builds `Pinner`, whose required `token: Badge` pins the `token: Token?` that `Reader` receives only if
	/// available beneath it, and `Holder`, which builds `Token`, which builds `Reader` while `Token` is still being built
	/// around the call; `Spinner`’s builder makes the world hold a cycle. Each call hands `Reader`’s read `nil`, so the calls
	/// do not answer it apart wherever `Reader`’s one function is written (`answersNilAtEveryCall`): the root is laid out and
	/// passes `nil` at both calls, as 2.4.5 does.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesNilAtBothCalls_whenScopeBeingBuiltHidesLabelPinnedAtOtherCallInWorldWithCycle() async throws {
		let files = [
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(pinner: Pinner, holder: Holder) {
			        self.pinner = pinner
			        self.holder = holder
			    }
			    @Instantiated let pinner: Pinner
			    @Instantiated let holder: Holder
			}

			@Instantiable
			public final class Holder: Instantiable {
			    public init(token: Token) {
			        self.token = token
			    }
			    @Instantiated let token: Token
			}

			@Instantiable
			public final class Pinner: Instantiable {
			    public init(token: Badge, readerBuilder: Instantiator<Reader>) {
			        self.token = token
			        self.readerBuilder = readerBuilder
			    }
			    @Received let token: Badge
			    @Instantiated let readerBuilder: Instantiator<Reader>
			}

			@Instantiable
			public final class Token: Instantiable {
			    public init(readerBuilder: Instantiator<Reader>, spinner: Spinner) {
			        self.readerBuilder = readerBuilder
			        self.spinner = spinner
			    }
			    @Instantiated let readerBuilder: Instantiator<Reader>
			    @Instantiated let spinner: Spinner
			}

			@Instantiable
			public final class Reader: Instantiable {
			    public init(token: Token?) {
			        self.token = token
			    }
			    @Received(onlyIfAvailable: true) let token: Token?
			}

			@Instantiable
			public final class Spinner: Instantiable {
			    public init(spinnerBuilder: Instantiator<Spinner>) {
			        self.spinnerBuilder = spinnerBuilder
			    }
			    @Instantiated let spinnerBuilder: Instantiator<Spinner>
			}

			@Instantiable
			public final class Badge: Instantiable {
			    public init() {}
			}
			""",
		]
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            token: (() -> Badge)? = nil,
		            pinner: Pinner.SafeDIMockConfiguration = .init(),
		            holder: Holder.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                token: token,
		                pinner: pinner,
		                holder: holder
		            )
		        }

		        var token: (() -> Badge)? { __safeDI_storage.token }
		        var pinner: Pinner.SafeDIMockConfiguration { __safeDI_storage.pinner }
		        var holder: Holder.SafeDIMockConfiguration { __safeDI_storage.holder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                token: (() -> Badge)?,
		                pinner: Pinner.SafeDIMockConfiguration,
		                holder: Holder.SafeDIMockConfiguration
		            ) {
		                self.token = token
		                self.pinner = pinner
		                self.holder = holder
		            }

		            let token: (() -> Badge)?
		            let pinner: Pinner.SafeDIMockConfiguration
		            let holder: Holder.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Badge() }
		        func __safeDI_readerBuilder(safeDIOverrides: ((Token?) -> Reader)?) -> Reader {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder(nil) } else { Reader(token: nil) }
		        }
		        func __safeDI_pinner(safeDIOverrides: Pinner.SafeDIMockConfiguration) -> Pinner {
		            let readerBuilder = Instantiator<Reader> {
		                __safeDI_readerBuilder(safeDIOverrides: safeDIOverrides.readerBuilder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, readerBuilder) } else { Pinner(token: token, readerBuilder: readerBuilder) }
		        }
		        let pinner: Pinner = __safeDI_pinner(safeDIOverrides: safeDIOverrides.pinner)
		        func __safeDI_token(safeDIOverrides: Token.SafeDIMockConfiguration) -> Token {
		            let readerBuilder = Instantiator<Reader> {
		                __safeDI_readerBuilder(safeDIOverrides: safeDIOverrides.readerBuilder)
		            }
		            let spinner: Spinner = __safeDI_spinner(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.spinner))
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(readerBuilder, spinner) } else { Token(readerBuilder: readerBuilder, spinner: spinner) }
		        }
		        func __safeDI_spinner(__safeDI_entered: __safeDI_Entered<Spinner.SafeDIMockConfiguration>) -> Spinner {
		            let spinnerBuilder = Instantiator<Spinner> { __safeDI_spinner(__safeDI_entered: __safeDI_entered.entering(0, Spinner.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(spinnerBuilder) } else { Spinner(spinnerBuilder: spinnerBuilder) }
		        }
		        func __safeDI_holder(safeDIOverrides: Holder.SafeDIMockConfiguration) -> Holder {
		            let token: Token = __safeDI_token(safeDIOverrides: safeDIOverrides.token)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token) } else { Holder(token: token) }
		        }
		        let holder: Holder = __safeDI_holder(safeDIOverrides: safeDIOverrides.holder)
		        return Root(pinner: pinner, holder: holder)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Root+SafeDIMock.swift"] ?? "")")
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: files, generatedFiles: #require(output.generatedFiles)),
			probes: [
				DifferentialValueProbe("Root.mock().pinner.readerBuilder.instantiate().token"),
				DifferentialValueProbe("Root.mock().holder.token.readerBuilder.instantiate().token"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		#expect(description == """
		probe Root.mock().pinner.readerBuilder.instantiate().token
		nil
		probe Root.mock().holder.token.readerBuilder.instantiate().token
		nil

		""")
	}

	/// `Hub`’s mock builds `Feed` in a `@Sendable` builder, which builds `Hub` again and `Tray`, whose `Panel` receives
	/// `hubBuilder` and `feedBuilder` only if available; `Hub`’s own builder of itself makes the world hold a cycle. A
	/// scope still being built around one call of `Panel`’s builder hides a label `Panel` reads from it, and the calls
	/// answer `Panel`’s reads of it in more than one way, so each call passes `Panel`’s one function its own answer, and
	/// the values are the walk’s (graph fuzzer seed 8034638).
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesEachCallsOwnAnswer_whenScopeBeingBuiltHidesLabelFromOneCallOfBuilderInSendableCycle() async throws {
		let files = [
			"Feed.swift": """
			@Instantiable
			public final class Feed: Instantiable, Sendable {
			    public init(hubBuilder: SendableInstantiator<Hub>, trayBuilder: SendableInstantiator<Tray>) {
			        self.hubBuilder = hubBuilder
			        self.trayBuilder = trayBuilder
			    }

			    @Instantiated let hubBuilder: SendableInstantiator<Hub>
			    @Instantiated let trayBuilder: SendableInstantiator<Tray>
			}
			""",
			"Panel.swift": """
			@Instantiable
			public final class Panel: Instantiable, Sendable {
			    public init(feedBuilder: SendableInstantiator<Feed>?, hubBuilder: SendableInstantiator<Hub>?) {
			        self.feedBuilder = feedBuilder
			        self.hubBuilder = hubBuilder
			    }

			    @Received(onlyIfAvailable: true) let feedBuilder: SendableInstantiator<Feed>?
			    @Received(onlyIfAvailable: true) let hubBuilder: SendableInstantiator<Hub>?
			}
			""",
			"Hub.swift": """
			@Instantiable(generateMock: true)
			public final class Hub: Instantiable, Sendable {
			    public init(feedBuilder: SendableInstantiator<Feed>, nextHubBuilder: SendableInstantiator<Hub>) {
			        self.feedBuilder = feedBuilder
			        self.nextHubBuilder = nextHubBuilder
			    }

			    @Instantiated let feedBuilder: SendableInstantiator<Feed>
			    @Instantiated let nextHubBuilder: SendableInstantiator<Hub>
			}
			""",
			"Tray.swift": """
			@Instantiable
			public final class Tray: Instantiable, Sendable {
			    public init(panelBuilder: SendableInstantiator<Panel>) {
			        self.panelBuilder = panelBuilder
			    }

			    @Received let panelBuilder: SendableInstantiator<Panel>
			}
			""",
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["Hub+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Hub {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            feedBuilder: Feed.SafeDIMockConfiguration = .init(),
		            panelBuilder: (@Sendable (SendableInstantiator<Feed>?, SendableInstantiator<Hub>?) -> Panel)? = nil,
		            nextHubBuilder: Hub.SafeDIMockConfiguration = .init(),
		            hubBuilder: SendableInstantiator<Hub>? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                feedBuilder: feedBuilder,
		                panelBuilder: panelBuilder,
		                nextHubBuilder: nextHubBuilder
		            )
		            self.hubBuilder = hubBuilder
		        }

		        var feedBuilder: Feed.SafeDIMockConfiguration { __safeDI_storage.feedBuilder }
		        var panelBuilder: (@Sendable (SendableInstantiator<Feed>?, SendableInstantiator<Hub>?) -> Panel)? { __safeDI_storage.panelBuilder }
		        var nextHubBuilder: Hub.SafeDIMockConfiguration { __safeDI_storage.nextHubBuilder }
		        let hubBuilder: SendableInstantiator<Hub>?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                feedBuilder: Feed.SafeDIMockConfiguration,
		                panelBuilder: (@Sendable (SendableInstantiator<Feed>?, SendableInstantiator<Hub>?) -> Panel)?,
		                nextHubBuilder: Hub.SafeDIMockConfiguration
		            ) {
		                self.feedBuilder = feedBuilder
		                self.panelBuilder = panelBuilder
		                self.nextHubBuilder = nextHubBuilder
		            }

		            let feedBuilder: Feed.SafeDIMockConfiguration
		            let panelBuilder: (@Sendable (SendableInstantiator<Feed>?, SendableInstantiator<Hub>?) -> Panel)?
		            let nextHubBuilder: Hub.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Hub {
		        let hubBuilder: SendableInstantiator<Hub>? = safeDIOverrides.hubBuilder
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
		        nonisolated struct __safeDI_Hub_LoopOverrides: Sendable {
		            let feedBuilder: Feed.SafeDIMockConfiguration
		        }
		        let __safeDI_feedBuilder__overrides = safeDIOverrides.feedBuilder
		        let __safeDI_panelBuilder__safeDIBuilder = safeDIOverrides.panelBuilder
		        let __safeDI_Hub_loopConfiguration = __safeDI_Hub_LoopOverrides(feedBuilder: __safeDI_feedBuilder__overrides)
		        @Sendable nonisolated func __safeDI_feedBuilder(__safeDI_entered: __safeDI_Entered<Feed.SafeDIMockConfiguration>, __safeDI_Hub_loopConfiguration: __safeDI_Hub_LoopOverrides) -> Feed {
		            let panelBuilder = SendableInstantiator<Panel> {
		                __safeDI_panelBuilder(__safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration)
		            }
		            let hubBuilder = SendableInstantiator<Hub> { __safeDI_hubBuilder(__safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.hubBuilder, nearestOfType: true)) }
		            let __safeDI_trayBuilder__safeDIBuilder = __safeDI_entered.configuration.trayBuilder
		            let trayBuilder = SendableInstantiator<Tray> {
		                __safeDI_trayBuilder(panelBuilder: panelBuilder, safeDIOverrides: __safeDI_trayBuilder__safeDIBuilder)
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(hubBuilder, trayBuilder) } else { Feed(hubBuilder: hubBuilder, trayBuilder: trayBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_hubBuilder(__safeDI_Hub_loopConfiguration: __safeDI_Hub_LoopOverrides, __safeDI_entered: __safeDI_Entered<Hub.SafeDIMockConfiguration>) -> Hub {
		            let feedBuilder = SendableInstantiator<Feed> { __safeDI_feedBuilder(__safeDI_entered: __safeDI_entered.entering(0, Feed.SafeDIMockConfiguration()), __safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration) }
		            let nextHubBuilder = SendableInstantiator<Hub> { __safeDI_hubBuilder(__safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration, __safeDI_entered: __safeDI_entered.entering(2, Hub.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(feedBuilder, nextHubBuilder) } else { Hub(feedBuilder: feedBuilder, nextHubBuilder: nextHubBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_panelBuilder(__safeDI_Hub_loopConfiguration: __safeDI_Hub_LoopOverrides) -> Panel {
		            let feedBuilder = SendableInstantiator<Feed> { __safeDI_feedBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_Hub_loopConfiguration.feedBuilder), __safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration) }
		            return if let safeDIBuilder = __safeDI_panelBuilder__safeDIBuilder { safeDIBuilder(feedBuilder, hubBuilder) } else { Panel(feedBuilder: feedBuilder, hubBuilder: hubBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_trayBuilder(panelBuilder: SendableInstantiator<Panel>, safeDIOverrides: (@Sendable (SendableInstantiator<Panel>) -> Tray)?) -> Tray {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder(panelBuilder) } else { Tray(panelBuilder: panelBuilder) }
		        }
		        let feedBuilder = SendableInstantiator<Feed> { __safeDI_feedBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_feedBuilder__overrides), __safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration) }
		        let panelBuilder = SendableInstantiator<Panel> {
		            __safeDI_panelBuilder(__safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration)
		        }
		        let __safeDI_nextHubBuilder__overrides = safeDIOverrides.nextHubBuilder
		        @Sendable nonisolated func __safeDI_nextHubBuilder(__safeDI_entered: __safeDI_Entered<Hub.SafeDIMockConfiguration>) -> Hub {
		            let feedBuilder = SendableInstantiator<Feed> { __safeDI_feedBuilder_(__safeDI_entered: __safeDI_entered.entering(0, Feed.SafeDIMockConfiguration()), __safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration) }
		            let nextHubBuilder = SendableInstantiator<Hub> { __safeDI_nextHubBuilder(__safeDI_entered: __safeDI_entered.entering(2, Hub.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(feedBuilder, nextHubBuilder) } else { Hub(feedBuilder: feedBuilder, nextHubBuilder: nextHubBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_feedBuilder_(__safeDI_entered: __safeDI_Entered<Feed.SafeDIMockConfiguration>, __safeDI_Hub_loopConfiguration: __safeDI_Hub_LoopOverrides) -> Feed {
		            let hubBuilder = SendableInstantiator<Hub> { __safeDI_hubBuilder_(__safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.hubBuilder, nearestOfType: true)) }
		            let __safeDI_trayBuilder__safeDIBuilder = __safeDI_entered.configuration.trayBuilder
		            let trayBuilder = SendableInstantiator<Tray> {
		                __safeDI_trayBuilder(panelBuilder: panelBuilder, safeDIOverrides: __safeDI_trayBuilder__safeDIBuilder)
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(hubBuilder, trayBuilder) } else { Feed(hubBuilder: hubBuilder, trayBuilder: trayBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_hubBuilder_(__safeDI_Hub_loopConfiguration: __safeDI_Hub_LoopOverrides, __safeDI_entered: __safeDI_Entered<Hub.SafeDIMockConfiguration>) -> Hub {
		            let feedBuilder = SendableInstantiator<Feed> { __safeDI_feedBuilder_(__safeDI_entered: __safeDI_entered.entering(0, Feed.SafeDIMockConfiguration()), __safeDI_Hub_loopConfiguration: __safeDI_Hub_loopConfiguration) }
		            let nextHubBuilder = SendableInstantiator<Hub> { __safeDI_nextHubBuilder(__safeDI_entered: __safeDI_entered.entering(2, Hub.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(feedBuilder, nextHubBuilder) } else { Hub(feedBuilder: feedBuilder, nextHubBuilder: nextHubBuilder) }
		        }
		        let nextHubBuilder = SendableInstantiator<Hub> { __safeDI_nextHubBuilder(__safeDI_entered: __safeDI_entered.entering(2, __safeDI_nextHubBuilder__overrides, nearestOfType: true)) }
		        return Hub(feedBuilder: feedBuilder, nextHubBuilder: nextHubBuilder)
		    }
		}
		#endif

		#if DEBUG
		extension Hub {
		    /// Configuration for how this type is constructed within a mock tree.
		    nonisolated struct SafeDIMockConfiguration: Sendable {
		        init(
		            _ safeDIBuilder: (@Sendable (SendableInstantiator<Feed>, SendableInstantiator<Hub>) -> Hub)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@Sendable (SendableInstantiator<Feed>, SendableInstantiator<Hub>) -> Hub)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage: Sendable {
		            init(
		                safeDIBuilder: (@Sendable (SendableInstantiator<Feed>, SendableInstantiator<Hub>) -> Hub)?
		            ) {
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let safeDIBuilder: (@Sendable (SendableInstantiator<Feed>, SendableInstantiator<Hub>) -> Hub)?
		        }
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Hub+SafeDIMock.swift"] ?? "")")
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: files, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: files, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: [
				DifferentialValueProbe("Hub.mock().feedBuilder.instantiate().trayBuilder.instantiate().panelBuilder.instantiate().hubBuilder == nil"),
				DifferentialValueProbe("Hub.mock().feedBuilder.instantiate().trayBuilder.instantiate().panelBuilder.instantiate().feedBuilder == nil"),
				DifferentialValueProbe("Hub.mock().nextHubBuilder.instantiate().feedBuilder.instantiate().trayBuilder.instantiate().panelBuilder.instantiate().hubBuilder == nil"),
				DifferentialValueProbe("Hub.mock(safeDIOverrides: .init(hubBuilder: SendableInstantiator<Hub> { Hub.mock() })).feedBuilder.instantiate().trayBuilder.instantiate().panelBuilder.instantiate().hubBuilder == nil"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	/// `Pane`’s builder on a cycle serves the place beneath `pane`, where `Screen`’s lazy `entry` pins the label, and the
	/// alias’s `paneBuilder`, which reads the mock root’s `entry: Instantiator<Entry>?`, bound under the label itself: the
	/// one function takes `entry` as a parameter, which `pane`’s body binds to `nil` and the root’s call passes the
	/// binding, as 2.4.5 passes each call (release acceptance seed 2005).
	@Test
	mutating func mock_takesLabelRootBindsAsParameterOfCycleFunction_whenReceivePinnedBeneathChildIsBoundUnderItsLabel() async throws {
		let shape = Self.cycleVariantPinnedBeneathChildReadsLabelRootBindsInItsForm
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: shape.files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            pane: Pane.SafeDIMockConfiguration = .init(),
		            paneBuilder: Pane.SafeDIMockConfiguration = .init(),
		            entry: Instantiator<Entry>? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                pane: pane,
		                paneBuilder: paneBuilder
		            )
		            self.entry = entry
		        }

		        var pane: Pane.SafeDIMockConfiguration { __safeDI_storage.pane }
		        var paneBuilder: Pane.SafeDIMockConfiguration { __safeDI_storage.paneBuilder }
		        let entry: Instantiator<Entry>?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                pane: Pane.SafeDIMockConfiguration,
		                paneBuilder: Pane.SafeDIMockConfiguration
		            ) {
		                self.pane = pane
		                self.paneBuilder = paneBuilder
		            }

		            let pane: Pane.SafeDIMockConfiguration
		            let paneBuilder: Pane.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        entry_Entry: Entry,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let entry: Instantiator<Entry>? = safeDIOverrides.entry
		        let entry_lazilyInstantiated = LazilyInstantiated<Entry> { entry_Entry }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_paneBuilder(entry: Instantiator<Entry>?, __safeDI_entered: __safeDI_Entered<Pane.SafeDIMockConfiguration>) -> Pane {
		            let paneBuilder = Instantiator<Pane> { __safeDI_paneBuilder(entry: entry, __safeDI_entered: __safeDI_entered.entering(0, Pane.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(paneBuilder, entry) } else { Pane(paneBuilder: paneBuilder, entry: entry) }
		        }
		        func __safeDI_pane(__safeDI_entered: __safeDI_Entered<Pane.SafeDIMockConfiguration>) -> Pane {
		            let entry: Instantiator<Entry>? = nil
		            let paneBuilder = Instantiator<Pane> { __safeDI_paneBuilder(entry: entry, __safeDI_entered: __safeDI_entered.entering(0, Pane.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(paneBuilder, nil) } else { Pane(paneBuilder: paneBuilder, entry: nil) }
		        }
		        let pane: Pane = __safeDI_pane(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.pane))
		        let paneBuilder = Instantiator<Pane> { __safeDI_paneBuilder(entry: entry, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.paneBuilder, nearestOfType: true)) }
		        let paneBuilderAlias: Instantiator<Pane> = paneBuilder // Declared as Screen.paneBuilderAlias
		        return Screen(pane: pane, paneBuilderAlias: paneBuilderAlias, entry: entry_lazilyInstantiated)
		    }
		}
		#endif
		""")
	}

	/// `Screen`’s required `entry: LazilyInstantiated<Entry>` pins the `entry` `Pane` receives only if available beneath
	/// `Mid`, and not where `paneBuilderAlias` builds it: `Mid`’s body binds `entry` to `nil`, and `Pane`’s one function
	/// takes `entry`, which `Mid`’s call passes that binding and the root’s call the mock root’s, as 2.4.5 passes each
	/// place (release acceptance seed 2005, with a child between the mock root and the pinned place).
	@Test
	mutating func mock_sharesOneFunctionBetweenPinnedPlaceAndCycle_whenChildBindsPinnedLabelToNil() async throws {
		let shape = Self.placePinnedBeneathChildSharesFunctionWithCycleVariant
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: shape.files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            mid: Mid.SafeDIMockConfiguration = .init(),
		            paneBuilder: Pane.SafeDIMockConfiguration = .init(),
		            entry: Instantiator<Entry>? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                mid: mid,
		                paneBuilder: paneBuilder
		            )
		            self.entry = entry
		        }

		        var mid: Mid.SafeDIMockConfiguration { __safeDI_storage.mid }
		        var paneBuilder: Pane.SafeDIMockConfiguration { __safeDI_storage.paneBuilder }
		        let entry: Instantiator<Entry>?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                mid: Mid.SafeDIMockConfiguration,
		                paneBuilder: Pane.SafeDIMockConfiguration
		            ) {
		                self.mid = mid
		                self.paneBuilder = paneBuilder
		            }

		            let mid: Mid.SafeDIMockConfiguration
		            let paneBuilder: Pane.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        entry_Entry: Entry,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let entry: Instantiator<Entry>? = safeDIOverrides.entry
		        let entry_lazilyInstantiated = LazilyInstantiated<Entry> { entry_Entry }
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_pane(entry: Instantiator<Entry>?, __safeDI_entered: __safeDI_Entered<Pane.SafeDIMockConfiguration>) -> Pane {
		            let paneBuilder = Instantiator<Pane> { __safeDI_pane(entry: entry, __safeDI_entered: __safeDI_entered.entering(0, Pane.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(paneBuilder, entry) } else { Pane(paneBuilder: paneBuilder, entry: entry) }
		        }
		        func __safeDI_mid(safeDIOverrides: Mid.SafeDIMockConfiguration) -> Mid {
		            let entry: Instantiator<Entry>? = nil
		            let pane: Pane = __safeDI_pane(entry: entry, __safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.pane))
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(pane) } else { Mid(pane: pane) }
		        }
		        let mid: Mid = __safeDI_mid(safeDIOverrides: safeDIOverrides.mid)
		        let paneBuilder = Instantiator<Pane> { __safeDI_pane(entry: entry, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.paneBuilder, nearestOfType: true)) }
		        let paneBuilderAlias: Instantiator<Pane> = paneBuilder // Declared as Screen.paneBuilderAlias
		        return Screen(mid: mid, paneBuilderAlias: paneBuilderAlias, entry: entry_lazilyInstantiated)
		    }
		}
		#endif
		""")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The types of `mock_readsValueItsCallerBuilds_…`, `Value` declared first.
	private static let callerBuildsValueBesideMockRoots = """
	import SafeDI

	@Instantiable
	public final class Value: Instantiable, Sendable {
		public init(flag: Int = 0) {}
	}

	@Instantiable
	public final class Reader: Instantiable, Sendable {
		public init(value: SendableLazilyInstantiated<Value>?, flag: Int = 0) { self.value = value }
		@Received(onlyIfAvailable: true) let value: SendableLazilyInstantiated<Value>?
	}

	@Instantiable(generateMock: true)
	public final class Screen: Instantiable, Sendable {
		public init(reader: Reader, value: SendableLazilyInstantiated<Value>?, flag: Int = 0) { self.reader = reader; self.value = value }
		@Instantiated let reader: Reader
		@Received(onlyIfAvailable: true) let value: SendableLazilyInstantiated<Value>?
	}

	@Instantiable(generateMock: true)
	public final class Holder: Instantiable, Sendable {
		public init(screen: Screen, flag: Int = 0) { self.screen = screen }
		@Instantiated let screen: Screen
	}

	@Instantiable
	public final class LazyHolder: Instantiable {
		public init(screen: LazilyInstantiated<Screen>, flag: Int = 0) { self.screen = screen }
		@Instantiated let screen: LazilyInstantiated<Screen>
	}

	@Instantiable
	public final class Owner: Instantiable, Sendable {
		public init(holder: Holder, value: SendableLazilyInstantiated<Value>, flag: Int = 0) { self.holder = holder; self.value = value }
		@Instantiated let holder: Holder
		@Instantiated let value: SendableLazilyInstantiated<Value>
	}

	@Instantiable
	public final class Plain: Instantiable {
		public init(holder: Holder, lazyHolder: LazyHolder, flag: Int = 0) { self.holder = holder; self.lazyHolder = lazyHolder }
		@Instantiated let holder: Holder
		@Instantiated let lazyHolder: LazyHolder
	}

	@Instantiable(isRoot: true, generateMock: true)
	public final class Root: Instantiable {
		public init(plain: Plain, owner: Owner, flag: Int = 0) { self.plain = plain; self.owner = owner }
		@Instantiated let plain: Plain
		@Instantiated let owner: Owner
	}
	"""

	/// The types of `callerBuildsValueBesideMockRoots`, declared in reverse order, as the corpus seed declares them.
	private static let callerBuildsValueBesideMockRootsInReverse = """
	import SafeDI

	@Instantiable(isRoot: true, generateMock: true)
	public final class Root: Instantiable {
		public init(plain: Plain, owner: Owner, flag: Int = 0) { self.plain = plain; self.owner = owner }
		@Instantiated let plain: Plain
		@Instantiated let owner: Owner
	}

	@Instantiable
	public final class Plain: Instantiable {
		public init(holder: Holder, lazyHolder: LazyHolder, flag: Int = 0) { self.holder = holder; self.lazyHolder = lazyHolder }
		@Instantiated let holder: Holder
		@Instantiated let lazyHolder: LazyHolder
	}

	@Instantiable
	public final class Owner: Instantiable, Sendable {
		public init(holder: Holder, value: SendableLazilyInstantiated<Value>, flag: Int = 0) { self.holder = holder; self.value = value }
		@Instantiated let holder: Holder
		@Instantiated let value: SendableLazilyInstantiated<Value>
	}

	@Instantiable
	public final class LazyHolder: Instantiable {
		public init(screen: LazilyInstantiated<Screen>, flag: Int = 0) { self.screen = screen }
		@Instantiated let screen: LazilyInstantiated<Screen>
	}

	@Instantiable(generateMock: true)
	public final class Holder: Instantiable, Sendable {
		public init(screen: Screen, flag: Int = 0) { self.screen = screen }
		@Instantiated let screen: Screen
	}

	@Instantiable(generateMock: true)
	public final class Screen: Instantiable, Sendable {
		public init(reader: Reader, value: SendableLazilyInstantiated<Value>?, flag: Int = 0) { self.reader = reader; self.value = value }
		@Instantiated let reader: Reader
		@Received(onlyIfAvailable: true) let value: SendableLazilyInstantiated<Value>?
	}

	@Instantiable
	public final class Reader: Instantiable, Sendable {
		public init(value: SendableLazilyInstantiated<Value>?, flag: Int = 0) { self.value = value }
		@Received(onlyIfAvailable: true) let value: SendableLazilyInstantiated<Value>?
	}

	@Instantiable
	public final class Value: Instantiable, Sendable {
		public init(flag: Int = 0) {}
	}
	"""

	/// The mocked type’s required receive pins its own `Leaf`, and the `Leaf` beneath the promoted `Source` reads the
	/// token `Reader` requires.
	private static let promotedDependencyBesidePin: OnlyIfAvailableApartShape = .init(
		name: "promotedDependencyBesidePin",
		mockRoot: "Screen",
		files: [
			"Screen.swift": """
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(token: Instantiator<Token>, leaf: Leaf, source: Source) {
			        self.token = token
			        self.leaf = leaf
			        self.source = source
			    }

			    @Received let token: Instantiator<Token>
			    @Instantiated let leaf: Leaf
			    @Received let source: Source
			}
			""",
			"Source.swift": """
			@Instantiable
			public final class Source: Instantiable {
			    public init(reader: Reader, leaf: Leaf) {
			        self.reader = reader
			        self.leaf = leaf
			    }

			    @Instantiated let reader: Reader
			    @Instantiated let leaf: Leaf
			}
			""",
			"Reader.swift": """
			@Instantiable
			public final class Reader: Instantiable {
			    public init(token: Token) {
			        self.token = token
			    }

			    @Received let token: Token
			}
			""",
			"Leaf.swift": """
			@Instantiable
			public final class Leaf: Instantiable {
			    public init(token: Token?) {
			        self.token = token
			    }

			    @Received(onlyIfAvailable: true) let token: Token?
			}
			""",
			"Token.swift": """
			@Instantiable
			public final class Token: Instantiable {
			    public init() {}
			}
			""",
		],
	)

	/// The mocked type’s required receive pins its own `Leaf`, which builds a child, so that its one function takes the
	/// token, and the `Leaf` beneath the promoted `Source` reads the token `Reader` requires.
	private static let pinnedPlaceWithFunctionBesidePromotedDependency: OnlyIfAvailableApartShape = .init(
		name: "pinnedPlaceWithFunctionBesidePromotedDependency",
		mockRoot: "Screen",
		files: [
			"Screen.swift": """
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(token: Instantiator<Token>, leaf: Leaf, source: Source) {
			        self.token = token
			        self.leaf = leaf
			        self.source = source
			    }

			    @Received let token: Instantiator<Token>
			    @Instantiated let leaf: Leaf
			    @Received let source: Source
			}
			""",
			"Source.swift": """
			@Instantiable
			public final class Source: Instantiable {
			    public init(reader: Reader, leaf: Leaf) {
			        self.reader = reader
			        self.leaf = leaf
			    }

			    @Instantiated let reader: Reader
			    @Instantiated let leaf: Leaf
			}
			""",
			"Reader.swift": """
			@Instantiable
			public final class Reader: Instantiable {
			    public init(token: Token) {
			        self.token = token
			    }

			    @Received let token: Token
			}
			""",
			"Leaf.swift": """
			@Instantiable
			public final class Leaf: Instantiable {
			    public init(token: Token?, detail: Detail) {
			        self.token = token
			        self.detail = detail
			    }

			    @Received(onlyIfAvailable: true) let token: Token?
			    @Instantiated let detail: Detail
			}
			""",
			"Detail.swift": """
			@Instantiable
			public final class Detail: Instantiable {
			    public init() {}
			}
			""",
			"Token.swift": """
			@Instantiable
			public final class Token: Instantiable {
			    public init() {}
			}
			""",
		],
	)

	/// The mocked type’s required receive pins the `Leaf`, which builds a child, beneath its own `Holder`, and the `Leaf`
	/// beneath the promoted `Source` reads the token `Reader` requires.
	private static let pinnedPlaceBeneathChildBesidePromotedDependency: OnlyIfAvailableApartShape = .init(
		name: "pinnedPlaceBeneathChildBesidePromotedDependency",
		mockRoot: "Screen",
		files: [
			"Screen.swift": """
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(token: Instantiator<Token>, holder: Holder, source: Source) {
			        self.token = token
			        self.holder = holder
			        self.source = source
			    }

			    @Received let token: Instantiator<Token>
			    @Instantiated let holder: Holder
			    @Received let source: Source
			}
			""",
			"Holder.swift": """
			@Instantiable
			public final class Holder: Instantiable {
			    public init(leaf: Leaf) {
			        self.leaf = leaf
			    }

			    @Instantiated let leaf: Leaf
			}
			""",
			"Source.swift": """
			@Instantiable
			public final class Source: Instantiable {
			    public init(reader: Reader, leaf: Leaf) {
			        self.reader = reader
			        self.leaf = leaf
			    }

			    @Instantiated let reader: Reader
			    @Instantiated let leaf: Leaf
			}
			""",
			"Reader.swift": """
			@Instantiable
			public final class Reader: Instantiable {
			    public init(token: Token) {
			        self.token = token
			    }

			    @Received let token: Token
			}
			""",
			"Leaf.swift": """
			@Instantiable
			public final class Leaf: Instantiable {
			    public init(token: Token?, detail: Detail) {
			        self.token = token
			        self.detail = detail
			    }

			    @Received(onlyIfAvailable: true) let token: Token?
			    @Instantiated let detail: Detail
			}
			""",
			"Detail.swift": """
			@Instantiable
			public final class Detail: Instantiable {
			    public init() {}
			}
			""",
			"Token.swift": """
			@Instantiable
			public final class Token: Instantiable {
			    public init() {}
			}
			""",
		],
	)

	/// The mocked type’s required receive pins the `Leaf`, which builds a child, beneath its own `Holder`, declared after
	/// the promoted `Source`, and the `Leaf` beneath the promoted `Source` reads the token `Reader` requires.
	private static let pinnedPlaceBeneathChildBuiltAfterPromotedDependency: OnlyIfAvailableApartShape = .init(
		name: "pinnedPlaceBeneathChildBuiltAfterPromotedDependency",
		mockRoot: "Screen",
		files: [
			"Screen.swift": """
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(token: Instantiator<Token>, source: Source, holder: Holder) {
			        self.token = token
			        self.source = source
			        self.holder = holder
			    }

			    @Received let token: Instantiator<Token>
			    @Received let source: Source
			    @Instantiated let holder: Holder
			}
			""",
			"Holder.swift": """
			@Instantiable
			public final class Holder: Instantiable {
			    public init(leaf: Leaf) {
			        self.leaf = leaf
			    }

			    @Instantiated let leaf: Leaf
			}
			""",
			"Source.swift": """
			@Instantiable
			public final class Source: Instantiable {
			    public init(reader: Reader, leaf: Leaf) {
			        self.reader = reader
			        self.leaf = leaf
			    }

			    @Instantiated let reader: Reader
			    @Instantiated let leaf: Leaf
			}
			""",
			"Reader.swift": """
			@Instantiable
			public final class Reader: Instantiable {
			    public init(token: Token) {
			        self.token = token
			    }

			    @Received let token: Token
			}
			""",
			"Leaf.swift": """
			@Instantiable
			public final class Leaf: Instantiable {
			    public init(token: Token?, detail: Detail) {
			        self.token = token
			        self.detail = detail
			    }

			    @Received(onlyIfAvailable: true) let token: Token?
			    @Instantiated let detail: Detail
			}
			""",
			"Detail.swift": """
			@Instantiable
			public final class Detail: Instantiable {
			    public init() {}
			}
			""",
			"Token.swift": """
			@Instantiable
			public final class Token: Instantiable {
			    public init() {}
			}
			""",
		],
	)

	/// A required receive on a lazy cycle is above the receive only on the second lap, which calls the member’s one
	/// function again, so that it reads the override as the first lap does.
	private static let requiredReceiveOnSecondLap: OnlyIfAvailableApartShape = .init(
		name: "requiredReceiveOnSecondLap",
		mockRoot: "Root",
		laterProbes: ["Root.mock(safeDIOverrides: .init(token_Token: Token())).aBuilder.instantiate().b.aBuilder.instantiate()"],
		files: [
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(aBuilder: Instantiator<A>) {
			        self.aBuilder = aBuilder
			    }

			    @Instantiated let aBuilder: Instantiator<A>
			}
			""",
			"A.swift": """
			@Instantiable
			public final class A: Instantiable {
			    public init(leaf: Leaf, b: B) {
			        self.leaf = leaf
			        self.b = b
			    }

			    @Instantiated let leaf: Leaf
			    @Instantiated let b: B
			}
			""",
			"B.swift": """
			@Instantiable
			public final class B: Instantiable {
			    public init(token: Instantiator<Token>, aBuilder: Instantiator<A>) {
			        self.token = token
			        self.aBuilder = aBuilder
			    }

			    @Received let token: Instantiator<Token>
			    @Instantiated let aBuilder: Instantiator<A>
			}
			""",
			"Leaf.swift": """
			@Instantiable
			public final class Leaf: Instantiable {
			    public init(token: Token?) {
			        self.token = token
			    }

			    @Received(onlyIfAvailable: true) let token: Token?
			}
			""",
			"Token.swift": """
			@Instantiable
			public final class Token: Instantiable {
			    public init() {}
			}
			""",
		],
	)

	/// A required receive above pins the receive at every lap while the mocked type’s own `Other` reads the override.
	private static let requiredReceiveAbovePins: OnlyIfAvailableApartShape = .init(
		name: "requiredReceiveAbovePins",
		mockRoot: "Screen",
		laterProbes: ["Screen.mock(safeDIOverrides: .init(value_Draft: Draft())).nextBuilder.instantiate().screenBuilder.instantiate()"],
		files: [
			"Screen.swift": """
			@Instantiable(generateMock: true) public final class Screen: Instantiable {
			    @Instantiated let other: Other
			    @Instantiated let nextBuilder: Instantiator<Next>
			    public init(other: Other, nextBuilder: Instantiator<Next>) { self.other = other; self.nextBuilder = nextBuilder }
			}

			@Instantiable public final class Value: Instantiable { public init() {} }

			public final class Draft {}

			@Instantiable public final class Next: Instantiable {
			    @Received let value: Value
			    @Instantiated let detail: Detail
			    @Instantiated let screenBuilder: Instantiator<Screen>
			    public init(value: Value, detail: Detail, screenBuilder: Instantiator<Screen>) { self.value = value; self.detail = detail; self.screenBuilder = screenBuilder }
			}

			@Instantiable public final class Detail: Instantiable {
			    @Received(onlyIfAvailable: true) let value: Draft?
			    public init(value: Draft?) { self.value = value }
			}

			@Instantiable public final class Other: Instantiable {
			    @Received(onlyIfAvailable: true) let value: Draft?
			    public init(value: Draft?) { self.value = value }
			}
			""",
		],
	)

	/// `Relay` renames the rename `Holder` declares: beneath `Holder` it reads the rename, and beside it the mock root’s
	/// override of the rename’s label.
	private static let renameOfRenameBuiltBesideAndBeneathItsFulfillingRename: OnlyIfAvailableApartShape = .init(
		name: "renameOfRenameBuiltBesideAndBeneathItsFulfillingRename",
		mockRoot: "Screen",
		laterProbes: ["Screen.mock(safeDIOverrides: .init(renamedService: Service()))"],
		files: [
			"Screen.swift": """
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(service: Service, holder: Holder, relay: Relay) {
			        self.service = service
			        self.holder = holder
			        self.relay = relay
			    }

			    @Instantiated let service: Service
			    @Instantiated let holder: Holder
			    @Instantiated let relay: Relay
			}
			""",
			"Holder.swift": """
			@Instantiable
			public final class Holder: Instantiable {
			    public init(renamedService: Service?, relay: Relay) {
			        self.renamedService = renamedService
			        self.relay = relay
			    }

			    @Received(fulfilledByDependencyNamed: "service", ofType: Service.self, onlyIfAvailable: true) let renamedService: Service?
			    @Instantiated let relay: Relay
			}
			""",
			"Relay.swift": """
			@Instantiable
			public final class Relay: Instantiable {
			    public init(renamedAgain: Service?) {
			        self.renamedAgain = renamedAgain
			    }

			    @Received(fulfilledByDependencyNamed: "renamedService", ofType: Service?.self, onlyIfAvailable: true) let renamedAgain: Service?
			}
			""",
			"Service.swift": """
			@Instantiable
			public final class Service: Instantiable {
			    public init() {}
			}
			""",
		],
	)

	/// `Relay`, built before `Holder`, renames the rename `Holder` declares: beside `Holder` it reads the mock root’s
	/// override of the rename’s label, and beneath it the rename, so that its one function takes the label as a parameter.
	private static let renameOfRenameBuiltBeforeItsFulfillingRename: OnlyIfAvailableApartShape = .init(
		name: "renameOfRenameBuiltBeforeItsFulfillingRename",
		mockRoot: "Screen",
		laterProbes: ["Screen.mock(safeDIOverrides: .init(renamedService: Service()))"],
		files: [
			"Screen.swift": """
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(relay: Relay, service: Service, holder: Holder) {
			        self.relay = relay
			        self.service = service
			        self.holder = holder
			    }

			    @Instantiated let relay: Relay
			    @Instantiated let service: Service
			    @Instantiated let holder: Holder
			}
			""",
			"Holder.swift": """
			@Instantiable
			public final class Holder: Instantiable {
			    public init(renamedService: Service?, relay: Relay) {
			        self.renamedService = renamedService
			        self.relay = relay
			    }

			    @Received(fulfilledByDependencyNamed: "service", ofType: Service.self, onlyIfAvailable: true) let renamedService: Service?
			    @Instantiated let relay: Relay
			}
			""",
			"Relay.swift": """
			@Instantiable
			public final class Relay: Instantiable {
			    public init(renamedAgain: Service?) {
			        self.renamedAgain = renamedAgain
			    }

			    @Received(fulfilledByDependencyNamed: "renamedService", ofType: Service?.self, onlyIfAvailable: true) let renamedAgain: Service?
			}
			""",
			"Service.swift": """
			@Instantiable
			public final class Service: Instantiable {
			    public init() {}
			}
			""",
		],
	)

	/// The mocked type receives a label in one form and instantiates a builder whose tree receives it only if available in
	/// another, which the mock root binds from its override; a received alias of that builder reads the override. The
	/// instantiated builder’s call passes `nil`, since the type’s own receive hides the override, and the alias’s call
	/// passes the override, though one function serves both.
	private static let instantiatedBuilderBesideAliasReadingOverride: OnlyIfAvailableApartShape = .init(
		name: "instantiatedBuilderBesideAliasReadingOverride",
		mockRoot: "Panel",
		mockCall: "Panel.mock(items_Value: Value(), safeDIOverrides: .init(items: Instantiator { Value() }))",
		laterProbes: ["Panel.mock(items_Value: Value(), safeDIOverrides: .init(items: Instantiator { Value() })).pageBuilder.instantiate()", "Panel.mock(items_Value: Value(), safeDIOverrides: .init(items: Instantiator { Value() })).pageBuilderAlias?.instantiate()"],
		files: [
			"Value.swift": """
			public final class Value: Instantiable {}
			""",
			"Leaf.swift": """
			@Instantiable
			public final class Leaf: Instantiable {
			    public init() {}
			}
			""",
			"Panel.swift": """
			@Instantiable(generateMock: true)
			public final class Panel: Instantiable {
			    public init(pageBuilder: Instantiator<Page>, pageBuilderAlias: Instantiator<Page>?, items: LazilyInstantiated<Value>) {
			        self.pageBuilder = pageBuilder
			        self.pageBuilderAlias = pageBuilderAlias
			        self.items = items
			    }

			    @Instantiated let pageBuilder: Instantiator<Page>
			    @Received let pageBuilderAlias: Instantiator<Page>?
			    @Received let items: LazilyInstantiated<Value>
			}
			""",
			"Page.swift": """
			@Instantiable(generateMock: true)
			public final class Page: Instantiable {
			    public init(leafBuilder: Instantiator<Leaf>, items: Instantiator<Value>?) {
			        self.leafBuilder = leafBuilder
			        self.items = items
			    }

			    @Instantiated let leafBuilder: Instantiator<Leaf>
			    @Received(onlyIfAvailable: true) let items: Instantiator<Value>?
			}
			""",
		],
	)

	/// A place built beneath an instantiated child receives itself only if available beneath its own builder, and a later
	/// sibling instantiates a builder of the same type: no declaration sits above the first place’s call, which passes
	/// `nil` already, and the builder’s call passes the mock root’s override.
	/// `Screen` receives `token` only if available as a `Badge`, and the `Reader` it builds renames `token` only if
	/// available as a `Token`, a form the receive above does not provide: the mock names the two overrides of `token`
	/// apart, and the rename reads the `Token` one, as the walk binds it.
	private static let renameBeneathMockedTypesReceiveOfLabelInAnotherForm: OnlyIfAvailableApartShape = .init(
		name: "renameBeneathMockedTypesReceiveOfLabelInAnotherForm",
		mockRoot: "Screen",
		laterProbes: ["Screen.mock(safeDIOverrides: .init(token_Token: Token())).reader.tokenAlias"],
		files: [
			"Screen.swift": """
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(token: Badge?, reader: Reader) {
			        self.token = token
			        self.reader = reader
			    }

			    @Received(onlyIfAvailable: true) let token: Badge?
			    @Instantiated let reader: Reader
			}
			""",
			"Reader.swift": """
			@Instantiable
			public final class Reader: Instantiable {
			    public init(tokenAlias: Token?) {
			        self.tokenAlias = tokenAlias
			    }

			    @Received(fulfilledByDependencyNamed: "token", ofType: Token.self, onlyIfAvailable: true) let tokenAlias: Token?
			}
			""",
			"Badge.swift": """
			@Instantiable
			public final class Badge: Instantiable {
			    public init() {}
			}
			""",
			"Token.swift": """
			@Instantiable
			public final class Token: Instantiable {
			    public init() {}
			}
			""",
		],
	)

	/// A constant beneath the mock root’s call of a function, `Reader` built by `Feed`, receives `session` only if available,
	/// and a sibling, `Profile`, builds its own `session` lazily beside another `Reader`: the two calls of `Reader` see the
	/// label under the names apart the mock binds (the override’s wrapper) and `Profile`’s own. `Feed`’s function takes
	/// `session`, which the mock root’s body passes its wrapper of the override, as the walk’s nested function reads it.
	private static let nearestFunctionAboveRendererTakesRootsName: OnlyIfAvailableApartShape = .init(
		name: "nearestFunctionAboveRendererTakesRootsName",
		mockRoot: "Hub",
		laterProbes: ["Hub.mock(safeDIOverrides: .init(session: Session())).feed.reader.session?.instance"],
		files: [
			"Session.swift": """
			@Instantiable
			public final class Session: Instantiable {
			    public init() {}
			}
			""",
			"Reader.swift": """
			@Instantiable
			public final class Reader: Instantiable {
			    public init(session: LazilyInstantiated<Session>?) {
			        self.session = session
			    }
			    @Received(onlyIfAvailable: true) let session: LazilyInstantiated<Session>?
			}
			""",
			"Feed.swift": """
			@Instantiable
			public final class Feed: Instantiable {
			    public init(reader: Reader) {
			        self.reader = reader
			    }
			    @Instantiated let reader: Reader
			}
			""",
			"Profile.swift": """
			@Instantiable
			public final class Profile: Instantiable {
			    public init(reader: Reader, session: LazilyInstantiated<Session>) {
			        self.reader = reader
			        self.session = session
			    }
			    @Instantiated let reader: Reader
			    @Instantiated let session: LazilyInstantiated<Session>
			}
			""",
			"Hub.swift": """
			@Instantiable(generateMock: true)
			public final class Hub: Instantiable {
			    public init(feed: Feed, profile: Profile) {
			        self.feed = feed
			        self.profile = profile
			    }
			    @Instantiated let feed: Feed
			    @Instantiated let profile: Profile
			}
			""",
		],
	)

	/// As above, where `Reader` builds a `Gauge` first and reads `session` through a rename only if available: `Feed`’s
	/// function takes the label in the optional form the rename receives.
	private static let nearestFunctionAboveRenameReaderTakesRootsName: OnlyIfAvailableApartShape = .init(
		name: "nearestFunctionAboveRenameReaderTakesRootsName",
		mockRoot: "Hub",
		laterProbes: ["Hub.mock(safeDIOverrides: .init(session: Session())).feed.reader.renamedSession?.instance"],
		files: [
			"Session.swift": """
			@Instantiable
			public final class Session: Instantiable {
			    public init() {}
			}
			""",
			"Gauge.swift": """
			@Instantiable
			public final class Gauge: Instantiable {
			    public init() {}
			}
			""",
			"Reader.swift": """
			@Instantiable
			public final class Reader: Instantiable {
			    public init(gauge: Gauge, renamedSession: LazilyInstantiated<Session>?) {
			        self.gauge = gauge
			        self.renamedSession = renamedSession
			    }
			    @Instantiated let gauge: Gauge
			    @Received(fulfilledByDependencyNamed: "session", ofType: LazilyInstantiated<Session>.self, onlyIfAvailable: true) let renamedSession: LazilyInstantiated<Session>?
			}
			""",
			"Feed.swift": """
			@Instantiable
			public final class Feed: Instantiable {
			    public init(reader: Reader) {
			        self.reader = reader
			    }
			    @Instantiated let reader: Reader
			}
			""",
			"Profile.swift": """
			@Instantiable
			public final class Profile: Instantiable {
			    public init(reader: Reader, session: LazilyInstantiated<Session>) {
			        self.reader = reader
			        self.session = session
			    }
			    @Instantiated let reader: Reader
			    @Instantiated let session: LazilyInstantiated<Session>
			}
			""",
			"Hub.swift": """
			@Instantiable(generateMock: true)
			public final class Hub: Instantiable {
			    public init(feed: Feed, profile: Profile) {
			        self.feed = feed
			        self.profile = profile
			    }
			    @Instantiated let feed: Feed
			    @Instantiated let profile: Profile
			}
			""",
		],
	)

	/// As above, where the world holds builders whose facts the records fold (`Inbox` holds an `Instantiator<Store>`): the
	/// function the root’s body calls above `Store`, `Feed`’s, takes the label too.
	/// A type that holds a wrapper that is not `Sendable` is `@unchecked Sendable` here only so that the fixture compiles:
	/// SafeDI reads no conformance.
	private static let nearestFunctionAboveRendererTakesRootsNameInWorldWithCycleFacts: OnlyIfAvailableApartShape = .init(
		name: "nearestFunctionAboveRendererTakesRootsNameInWorldWithCycleFacts",
		mockRoot: "Hub",
		laterProbes: ["Hub.mock(safeDIOverrides: .init(session: Session())).feed.store.reader.session?.instance"],
		files: [
			"Session.swift": """
			@Instantiable
			public final class Session: Instantiable, Sendable {
			    public init() {}
			}
			""",
			"Reader.swift": """
			@Instantiable
			public final class Reader: Instantiable, Sendable {
			    public init(session: SendableLazilyInstantiated<Session>?) {
			        self.session = session
			    }
			    @Received(onlyIfAvailable: true) let session: SendableLazilyInstantiated<Session>?
			}
			""",
			"Avatar.swift": """
			@Instantiable
			public final class Avatar: Instantiable, Sendable {
			    public init() {}
			}
			""",
			"Badge.swift": """
			@Instantiable
			public final class Badge: Instantiable, Sendable {
			    public init() {}
			}
			""",
			"Store.swift": """
			@Instantiable
			public final class Store: Instantiable, Sendable {
			    public init(avatar: SendableLazilyInstantiated<Avatar>, badge: Badge, reader: Reader) {
			        self.avatar = avatar
			        self.badge = badge
			        self.reader = reader
			    }
			    @Instantiated let avatar: SendableLazilyInstantiated<Avatar>
			    @Instantiated let badge: Badge
			    @Instantiated let reader: Reader
			}
			""",
			"Feed.swift": """
			@Instantiable
			public final class Feed: Instantiable, Sendable {
			    public init(store: Store) {
			        self.store = store
			    }
			    @Instantiated let store: Store
			}
			""",
			"Inbox.swift": """
			@Instantiable
			public final class Inbox: Instantiable, @unchecked Sendable {
			    public init(session: SendableLazilyInstantiated<Session>, storeBuilder: Instantiator<Store>) {
			        self.session = session
			        self.storeBuilder = storeBuilder
			    }
			    @Instantiated let session: SendableLazilyInstantiated<Session>
			    @Instantiated let storeBuilder: Instantiator<Store>
			}
			""",
			"Profile.swift": """
			@Instantiable
			public final class Profile: Instantiable, @unchecked Sendable {
			    public init(store: LazilyInstantiated<Store>, session: SendableLazilyInstantiated<Session>) {
			        self.store = store
			        self.session = session
			    }
			    @Instantiated let store: LazilyInstantiated<Store>
			    @Instantiated let session: SendableLazilyInstantiated<Session>
			}
			""",
			"Hub.swift": """
			@Instantiable(generateMock: true)
			public final class Hub: Instantiable, Sendable {
			    public init(feed: Feed, inbox: Inbox, profile: Profile) {
			        self.feed = feed
			        self.inbox = inbox
			        self.profile = profile
			    }
			    @Instantiated let feed: Feed
			    @Instantiated let inbox: Inbox
			    @Instantiated let profile: Profile
			}
			""",
		],
	)

	/// A `LazilyInstantiated<Reader>`, whose own function builds `Reader`, is built beneath `Shelf`, where `Reader` reads the
	/// mock root’s `session` override, and beneath `Store`, which instantiates `session` itself: the function takes `session`,
	/// which each call passes the name its body sees.
	private static let lazyVariantTakesNameItsCallsSeeApartInWorldWithCycleFacts: OnlyIfAvailableApartShape = .init(
		name: "lazyVariantTakesNameItsCallsSeeApartInWorldWithCycleFacts",
		mockRoot: "Profile",
		laterProbes: ["Profile.mock(safeDIOverrides: .init(session: Session())).shelf.reader.instance.session?.instance", "Profile.mock().store.reader.instance.session?.instance"],
		files: [
			"Session.swift": """
			@Instantiable
			public final class Session: Instantiable, Sendable {
			    public init() {}
			}
			""",
			"Badge.swift": """
			@Instantiable
			public final class Badge: Instantiable, Sendable {
			    public init() {}
			}
			""",
			"Reader.swift": """
			@Instantiable
			public final class Reader: Instantiable, Sendable {
			    public init(session: SendableLazilyInstantiated<Session>?) {
			        self.session = session
			    }
			    @Received(onlyIfAvailable: true) let session: SendableLazilyInstantiated<Session>?
			}
			""",
			"Store.swift": """
			@Instantiable
			public final class Store: Instantiable, @unchecked Sendable {
			    public init(session: SendableLazilyInstantiated<Session>, badge: Badge, reader: LazilyInstantiated<Reader>) {
			        self.session = session
			        self.badge = badge
			        self.reader = reader
			    }
			    @Instantiated let session: SendableLazilyInstantiated<Session>
			    @Instantiated let badge: Badge
			    @Instantiated let reader: LazilyInstantiated<Reader>
			}
			""",
			"Shelf.swift": """
			@Instantiable
			public final class Shelf: Instantiable, @unchecked Sendable {
			    public init(reader: LazilyInstantiated<Reader>) {
			        self.reader = reader
			    }
			    @Instantiated let reader: LazilyInstantiated<Reader>
			}
			""",
			"Desk.swift": """
			@Instantiable
			public final class Desk: Instantiable, @unchecked Sendable {
			    public init(badgeBuilder: Instantiator<Badge>, reader: Reader, shelfBuilder: SendableInstantiator<Shelf>) {
			        self.badgeBuilder = badgeBuilder
			        self.reader = reader
			        self.shelfBuilder = shelfBuilder
			    }
			    @Instantiated let badgeBuilder: Instantiator<Badge>
			    @Instantiated let reader: Reader
			    @Instantiated let shelfBuilder: SendableInstantiator<Shelf>
			}
			""",
			"Feed.swift": """
			@Instantiable
			public final class Feed: Instantiable, @unchecked Sendable {
			    public init(storeBuilder: Instantiator<Store>, shelf: Shelf, session: SendableLazilyInstantiated<Session>) {
			        self.storeBuilder = storeBuilder
			        self.shelf = shelf
			        self.session = session
			    }
			    @Instantiated let storeBuilder: Instantiator<Store>
			    @Instantiated let shelf: Shelf
			    @Instantiated let session: SendableLazilyInstantiated<Session>
			}
			""",
			"Inbox.swift": """
			@Instantiable
			public final class Inbox: Instantiable, Sendable {
			    public init(deskBuilder: SendableInstantiator<Desk>, session: SendableLazilyInstantiated<Session>) {
			        self.deskBuilder = deskBuilder
			        self.session = session
			    }
			    @Instantiated let deskBuilder: SendableInstantiator<Desk>
			    @Instantiated let session: SendableLazilyInstantiated<Session>
			}
			""",
			"Profile.swift": """
			@Instantiable(generateMock: true)
			public final class Profile: Instantiable, @unchecked Sendable {
			    public init(desk: LazilyInstantiated<Desk>, store: Store, shelf: Shelf) {
			        self.desk = desk
			        self.store = store
			        self.shelf = shelf
			    }
			    @Instantiated let desk: LazilyInstantiated<Desk>
			    @Instantiated let store: Store
			    @Instantiated let shelf: Shelf
			}
			""",
			"Outbox.swift": """
			@Instantiable
			public final class Outbox: Instantiable, @unchecked Sendable {
			    public init(session: SendableLazilyInstantiated<Session>, shelfBuilder: Instantiator<Shelf>) {
			        self.session = session
			        self.shelfBuilder = shelfBuilder
			    }
			    @Instantiated let session: SendableLazilyInstantiated<Session>
			    @Instantiated let shelfBuilder: Instantiator<Shelf>
			}
			""",
			"Hub.swift": """
			@Instantiable
			public final class Hub: Instantiable, @unchecked Sendable {
			    public init(feedBuilder: Instantiator<Feed>, inbox: Inbox, profile: Profile, outbox: Outbox) {
			        self.feedBuilder = feedBuilder
			        self.inbox = inbox
			        self.profile = profile
			        self.outbox = outbox
			    }
			    @Instantiated let feedBuilder: Instantiator<Feed>
			    @Instantiated let inbox: Inbox
			    @Instantiated let profile: Profile
			    @Instantiated let outbox: Outbox
			}
			""",
		],
	)

	/// `Pane`’s one function serves its place beneath `Plain`, which sees the mock root’s `token`, and its places beneath
	/// `Opener` and `Drawer`, which build their own: it takes `token` as a parameter, and its lazy `Reader` reads that
	/// parameter, not the mock root’s name apart (corpus seed 938).
	private static let mergedFunctionReadsItsOwnParameterBesideRootsName: OnlyIfAvailableApartShape = .init(
		name: "mergedFunctionReadsItsOwnParameterBesideRootsName",
		mockRoot: "Screen",
		laterProbes: ["Screen.mock().opener.paneBuilder.instantiate().reader.instance.token?.instance", "Screen.mock().drawer.pane.instance.reader.instance.token?.instance"],
		files: [
			"Token.swift": """
			@Instantiable
			public final class Token: Instantiable, Sendable {
			    public init() {}
			}
			""",
			"Helper.swift": """
			@Instantiable
			public final class Helper: Instantiable {
			    public init() {}
			}
			""",
			"Leaf.swift": """
			@Instantiable
			public final class Leaf: Instantiable {
			    public init(token: SendableLazilyInstantiated<Token>?) {
			        self.token = token
			    }

			    @Received(onlyIfAvailable: true) let token: SendableLazilyInstantiated<Token>?
			}
			""",
			"Reader.swift": """
			@Instantiable(generateMock: true)
			public final class Reader: Instantiable {
			    public init(token: SendableLazilyInstantiated<Token>?, helper: Instantiator<Helper>?, leaf: Leaf) {
			        self.token = token
			        self.helper = helper
			        self.leaf = leaf
			    }

			    @Received(onlyIfAvailable: true) let token: SendableLazilyInstantiated<Token>?
			    @Received(onlyIfAvailable: true) let helper: Instantiator<Helper>?
			    @Instantiated let leaf: Leaf
			}
			""",
			"Panel.swift": """
			@Instantiable(generateMock: true)
			public final class Panel: Instantiable {
			    public init(reader: Reader) {
			        self.reader = reader
			    }

			    @Instantiated let reader: Reader
			}
			""",
			"Pane.swift": """
			@Instantiable
			public final class Pane: Instantiable {
			    public init(reader: LazilyInstantiated<Reader>) {
			        self.reader = reader
			    }

			    @Instantiated let reader: LazilyInstantiated<Reader>
			}
			""",
			"Holder.swift": """
			@Instantiable
			public final class Holder: Instantiable {
			    public init(token: SendableLazilyInstantiated<Token>, panel: Panel, helper: Instantiator<Helper>) {
			        self.token = token
			        self.panel = panel
			        self.helper = helper
			    }

			    @Instantiated let token: SendableLazilyInstantiated<Token>
			    @Instantiated let panel: Panel
			    @Instantiated let helper: Instantiator<Helper>
			}
			""",
			"Plain.swift": """
			@Instantiable
			public final class Plain: Instantiable {
			    public init(helper: Instantiator<Helper>, pane: Pane, panel: Panel) {
			        self.helper = helper
			        self.pane = pane
			        self.panel = panel
			    }

			    @Instantiated let helper: Instantiator<Helper>
			    @Instantiated let pane: Pane
			    @Instantiated let panel: Panel
			}
			""",
			"Opener.swift": """
			@Instantiable(generateMock: true)
			public final class Opener: Instantiable {
			    public init(paneBuilder: Instantiator<Pane>, token: SendableLazilyInstantiated<Token>, helper: Instantiator<Helper>) {
			        self.paneBuilder = paneBuilder
			        self.token = token
			        self.helper = helper
			    }

			    @Instantiated let paneBuilder: Instantiator<Pane>
			    @Instantiated let token: SendableLazilyInstantiated<Token>
			    @Instantiated let helper: Instantiator<Helper>
			}
			""",
			"Drawer.swift": """
			@Instantiable(generateMock: true)
			public final class Drawer: Instantiable {
			    public init(token: SendableLazilyInstantiated<Token>, helper: Instantiator<Helper>, pane: LazilyInstantiated<Pane>) {
			        self.token = token
			        self.helper = helper
			        self.pane = pane
			    }

			    @Instantiated let token: SendableLazilyInstantiated<Token>
			    @Instantiated let helper: Instantiator<Helper>
			    @Instantiated let pane: LazilyInstantiated<Pane>
			}
			""",
			"Screen.swift": """
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(holder: Holder, plain: Plain, opener: Opener, helper: Instantiator<Helper>, drawer: Drawer) {
			        self.holder = holder
			        self.plain = plain
			        self.opener = opener
			        self.helper = helper
			        self.drawer = drawer
			    }

			    @Instantiated let holder: Holder
			    @Instantiated let plain: Plain
			    @Instantiated let opener: Opener
			    @Instantiated let helper: Instantiator<Helper>
			    @Instantiated let drawer: Drawer
			}
			""",
		],
	)

	/// `Screen` receives `token` as a `Token` and the `Holder` it promotes receives `token` only if available as a
	/// `Badge`, which the mock names apart; the `Reader` `Holder` builds renames `token` only if available as a `Token`, a
	/// form the receive above does not provide, and reads the mock root’s `token`, bound under its label, as the walk
	/// binds it.
	private static let renameBeneathPromotedReceiveOfLabelInAnotherFormRootBindsUnderLabel: OnlyIfAvailableApartShape = .init(
		name: "renameBeneathPromotedReceiveOfLabelInAnotherFormRootBindsUnderLabel",
		mockRoot: "Screen",
		laterProbes: ["Screen.mock().holder.reader.tokenAlias"],
		files: [
			"Screen.swift": """
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(token: Token, holder: Holder) {
			        self.token = token
			        self.holder = holder
			    }

			    @Received let token: Token
			    @Received let holder: Holder
			}
			""",
			"Holder.swift": """
			@Instantiable
			public final class Holder: Instantiable {
			    public init(token: Badge?, reader: Reader) {
			        self.token = token
			        self.reader = reader
			    }

			    @Received(onlyIfAvailable: true) let token: Badge?
			    @Instantiated let reader: Reader
			}
			""",
			"Reader.swift": """
			@Instantiable
			public final class Reader: Instantiable {
			    public init(tokenAlias: Token?) {
			        self.tokenAlias = tokenAlias
			    }

			    @Received(fulfilledByDependencyNamed: "token", ofType: Token.self, onlyIfAvailable: true) let tokenAlias: Token?
			}
			""",
			"Badge.swift": """
			@Instantiable
			public final class Badge: Instantiable {
			    public init() {}
			}
			""",
			"Token.swift": """
			@Instantiable
			public final class Token: Instantiable {
			    public init() {}
			}
			""",
		],
	)

	/// `Screen` receives `entry` as a lazy wrapper of a type no `@Instantiable` declares, which the mock takes as a value
	/// and binds apart, and binds the `entry: Instantiator<Entry>?` that `Pane` receives only if available under the label
	/// itself. `Pane`’s builder, on a cycle, is one function for its place beneath `pane`, where `Screen`’s wrapper pins
	/// the label and `Pane` is passed `nil`, and for `paneBuilder`, which `Screen`’s alias reads and whose `Pane` is passed
	/// the mock root’s binding: the function takes the label as a parameter, as 2.4.5 passes each call (release
	/// acceptance seed 2005).
	private static let cycleVariantPinnedBeneathChildReadsLabelRootBindsInItsForm: OnlyIfAvailableApartShape = .init(
		name: "cycleVariantPinnedBeneathChildReadsLabelRootBindsInItsForm",
		mockRoot: "Screen",
		mockCall: "Screen.mock(entry_Entry: Entry(), safeDIOverrides: .init(entry: Instantiator<Entry> { Entry() }))",
		laterProbes: [
			"Screen.mock(entry_Entry: Entry(), safeDIOverrides: .init(entry: Instantiator<Entry> { Entry() })).pane.entry",
			"Screen.mock(entry_Entry: Entry(), safeDIOverrides: .init(entry: Instantiator<Entry> { Entry() })).pane.paneBuilder.instantiate().entry",
			"Screen.mock(entry_Entry: Entry(), safeDIOverrides: .init(entry: Instantiator<Entry> { Entry() })).paneBuilderAlias.instantiate().entry?.instantiate()",
			"Screen.mock(entry_Entry: Entry(), safeDIOverrides: .init(entry: Instantiator<Entry> { Entry() })).paneBuilderAlias.instantiate().paneBuilder.instantiate().entry?.instantiate()",
		],
		files: [
			"Screen.swift": """
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(pane: Pane, paneBuilderAlias: Instantiator<Pane>, entry: LazilyInstantiated<Entry>) {
			        self.pane = pane
			        self.paneBuilderAlias = paneBuilderAlias
			        self.entry = entry
			    }

			    @Instantiated let pane: Pane
			    @Received(fulfilledByDependencyNamed: "paneBuilder", ofType: Instantiator<Pane>.self) let paneBuilderAlias: Instantiator<Pane>
			    @Received let entry: LazilyInstantiated<Entry>
			}
			""",
			"Pane.swift": """
			@Instantiable
			public final class Pane: Instantiable {
			    public init(paneBuilder: Instantiator<Pane>, entry: Instantiator<Entry>?) {
			        self.paneBuilder = paneBuilder
			        self.entry = entry
			    }

			    @Instantiated let paneBuilder: Instantiator<Pane>
			    @Received(onlyIfAvailable: true) let entry: Instantiator<Entry>?
			}
			""",
			"Entry.swift": """
			public final class Entry: Instantiable {
			    public init() {}
			}
			""",
		],
	)

	/// `Screen` requires `entry: LazilyInstantiated<Entry>`, which pins the `entry: Instantiator<Entry>?` that `Pane`
	/// receives only if available wherever `Mid`, its child, builds it, while the `Pane`s that `paneBuilderAlias` builds read the
	/// mock root’s binding of `entry`: `Mid`’s body binds `entry` to `nil`, and `Pane`’s one function, which serves its place
	/// beneath `Mid` and its cycle’s, takes `entry` as a parameter, as 2.4.5 passes each place (release acceptance seed 2005,
	/// a child between the mock root and the pinned place).
	private static let placePinnedBeneathChildSharesFunctionWithCycleVariant: OnlyIfAvailableApartShape = .init(
		name: "placePinnedBeneathChildSharesFunctionWithCycleVariant",
		mockRoot: "Screen",
		mockCall: "Screen.mock(entry_Entry: Entry(), safeDIOverrides: .init(entry: Instantiator<Entry> { Entry() }))",
		laterProbes: [
			"Screen.mock(entry_Entry: Entry(), safeDIOverrides: .init(entry: Instantiator<Entry> { Entry() })).mid.pane.entry",
			"Screen.mock(entry_Entry: Entry(), safeDIOverrides: .init(entry: Instantiator<Entry> { Entry() })).mid.pane.paneBuilder.instantiate().entry",
			"Screen.mock(entry_Entry: Entry(), safeDIOverrides: .init(entry: Instantiator<Entry> { Entry() })).paneBuilderAlias.instantiate().entry?.instantiate()",
			"Screen.mock(entry_Entry: Entry(), safeDIOverrides: .init(entry: Instantiator<Entry> { Entry() })).paneBuilderAlias.instantiate().paneBuilder.instantiate().entry?.instantiate()",
		],
		files: [
			"Screen.swift": """
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(mid: Mid, paneBuilderAlias: Instantiator<Pane>, entry: LazilyInstantiated<Entry>) {
			        self.mid = mid
			        self.paneBuilderAlias = paneBuilderAlias
			        self.entry = entry
			    }

			    @Instantiated let mid: Mid
			    @Received(fulfilledByDependencyNamed: "paneBuilder", ofType: Instantiator<Pane>.self) let paneBuilderAlias: Instantiator<Pane>
			    @Received let entry: LazilyInstantiated<Entry>
			}
			""",
			"Mid.swift": """
			@Instantiable
			public final class Mid: Instantiable {
			    public init(pane: Pane) {
			        self.pane = pane
			    }

			    @Instantiated let pane: Pane
			}
			""",
			"Pane.swift": """
			@Instantiable
			public final class Pane: Instantiable {
			    public init(paneBuilder: Instantiator<Pane>, entry: Instantiator<Entry>?) {
			        self.paneBuilder = paneBuilder
			        self.entry = entry
			    }

			    @Instantiated let paneBuilder: Instantiator<Pane>
			    @Received(onlyIfAvailable: true) let entry: Instantiator<Entry>?
			}
			""",
			"Entry.swift": """
			public final class Entry: Instantiable {
			    public init() {}
			}
			""",
		],
	)

	private static let builderCalledWhereNoDeclarationSitsAbove: OnlyIfAvailableApartShape = .init(
		name: "builderCalledWhereNoDeclarationSitsAbove",
		mockRoot: "Panel",
		laterProbes: ["Panel.mock().second.holder.badgeBuilder.instantiate()", "Panel.mock().first.holderBuilder.instantiate().badgeBuilder.instantiate()"],
		files: [
			"Panel.swift": """
			@Instantiable(generateMock: true)
			public final class Panel: Instantiable {
			    public init(second: Second, first: First) {
			        self.second = second
			        self.first = first
			    }

			    @Instantiated let second: Second
			    @Instantiated let first: First
			}
			""",
			"Second.swift": """
			@Instantiable
			public final class Second: Instantiable {
			    public init(holder: Holder) {
			        self.holder = holder
			    }

			    @Instantiated let holder: Holder
			}
			""",
			"First.swift": """
			@Instantiable
			public final class First: Instantiable {
			    public init(holderBuilder: Instantiator<Holder>) {
			        self.holderBuilder = holderBuilder
			    }

			    @Instantiated let holderBuilder: Instantiator<Holder>
			}
			""",
			"Holder.swift": """
			@Instantiable
			public final class Holder: Instantiable {
			    public init(badgeBuilder: Instantiator<Badge>) {
			        self.badgeBuilder = badgeBuilder
			    }

			    @Instantiated let badgeBuilder: Instantiator<Badge>
			}
			""",
			"Badge.swift": """
			@Instantiable
			public final class Badge: Instantiable {
			    public init(holder: Holder?) {
			        self.holder = holder
			    }

			    @Received(onlyIfAvailable: true) let holder: Holder?
			}
			""",
		],
	)

	/// The mock root’s own call of a member of a builder loop comes after the root binds the label the member receives only
	/// if available, while the variant’s first call, beneath a lazy instance the root binds before that label, passes `nil`:
	/// the root’s call passes the root’s binding, as the walk does.
	private static let rootCallAfterRootBindsLabelFirstCallPassedNil: OnlyIfAvailableApartShape = .init(
		name: "rootCallAfterRootBindsLabelFirstCallPassedNil",
		mockRoot: "Panel",
		laterProbes: ["Panel.mock().pageBuilder.instantiate()", "Panel.mock().pageBuilder.instantiate().shelf.pageBuilder.instantiate()"],
		files: [
			"Root.swift": """
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(lazyShelf: LazilyInstantiated<Shelf>, hub: Hub, pageBuilder: Instantiator<Page>, host: Host) {
			        self.lazyShelf = lazyShelf
			        self.hub = hub
			        self.pageBuilder = pageBuilder
			        self.host = host
			    }

			    @Instantiated let lazyShelf: LazilyInstantiated<Shelf>
			    @Instantiated let hub: Hub
			    @Instantiated let pageBuilder: Instantiator<Page>
			    @Instantiated let host: Host
			}
			""",
			"Hub.swift": """
			@Instantiable
			public final class Hub: Instantiable {
			    public init(cardBuilder: Instantiator<Card>, lazyShelf: LazilyInstantiated<Shelf>?) {
			        self.cardBuilder = cardBuilder
			        self.lazyShelf = lazyShelf
			    }

			    @Instantiated let cardBuilder: Instantiator<Card>
			    @Received(onlyIfAvailable: true) let lazyShelf: LazilyInstantiated<Shelf>?
			}
			""",
			"Host.swift": """
			@Instantiable
			public final class Host: Instantiable {
			    public init(panel: Panel) {
			        self.panel = panel
			    }

			    @Instantiated let panel: Panel
			}
			""",
			"Panel.swift": """
			@Instantiable(generateMock: true)
			public final class Panel: Instantiable {
			    public init(pageBuilder: Instantiator<Page>, hub: Hub) {
			        self.pageBuilder = pageBuilder
			        self.hub = hub
			    }

			    @Received let pageBuilder: Instantiator<Page>
			    @Received let hub: Hub
			}
			""",
			"Page.swift": """
			@Instantiable
			public final class Page: Instantiable {
			    public init(shelf: Shelf, hub: Hub?) {
			        self.shelf = shelf
			        self.hub = hub
			    }

			    @Instantiated let shelf: Shelf
			    @Received(onlyIfAvailable: true) let hub: Hub?
			}
			""",
			"Shelf.swift": """
			@Instantiable
			public final class Shelf: Instantiable {
			    public init(pageBuilder: Instantiator<Page>) {
			        self.pageBuilder = pageBuilder
			    }

			    @Instantiated let pageBuilder: Instantiator<Page>
			}
			""",
			"Card.swift": """
			@Instantiable
			public final class Card: Instantiable {
			    public init(hub: Hub?, pageBuilder: Instantiator<Page>, lazyShelf: LazilyInstantiated<Shelf>) {
			        self.hub = hub
			        self.pageBuilder = pageBuilder
			        self.lazyShelf = lazyShelf
			    }

			    @Forwarded let hub: Hub?
			    @Instantiated let pageBuilder: Instantiator<Page>
			    @Received let lazyShelf: LazilyInstantiated<Shelf>
			}
			""",
		],
	)

	/// The mocked type receives `token` only if available, under its override, beside the parameter
	/// `mock()` takes, named apart, for `Detail`, which builds it and opens a cycle back to the mocked type: the mocked type built on
	/// the root reads the override, and built on the cycle reads `Detail`’s value, so its one function takes the name.
	private static let uncoveredValueOnCycleBackToMockedType: OnlyIfAvailableApartShape = .init(
		name: "uncoveredValueOnCycleBackToMockedType",
		mockRoot: "Screen",
		mockCall: "Screen.mock(token_Token: Token())",
		laterProbes: [
			"Screen.mock(token_Token: Token()).detailBuilder.instantiate()",
			"Screen.mock(token_Token: Token()).detailBuilder.instantiate().listBuilder.instantiate().screenBuilder.instantiate()",
		],
		files: [
			"Token.swift": """
			public final class Token {
			    public init() {}
			}
			""",
			"Screen.swift": """
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(detailBuilder: Instantiator<Detail>, token: Token?) {
			        self.detailBuilder = detailBuilder
			        self.token = token
			    }

			    @Instantiated let detailBuilder: Instantiator<Detail>
			    @Received(onlyIfAvailable: true) let token: Token?
			}
			""",
			"Detail.swift": """
			@Instantiable
			public final class Detail: Instantiable {
			    public init(listBuilder: Instantiator<List>, token: Token) {
			        self.listBuilder = listBuilder
			        self.token = token
			    }

			    @Instantiated let listBuilder: Instantiator<List>
			    @Instantiated let token: Token
			}
			""",
			"List.swift": """
			@Instantiable
			public final class List: Instantiable {
			    public init(screenBuilder: Instantiator<Screen>) {
			        self.screenBuilder = screenBuilder
			    }

			    @Instantiated let screenBuilder: Instantiator<Screen>
			}
			""",
		],
	)

	/// The mocked type builds `token` lazily, which `mock()` takes, and opens a cycle back to itself through `Detail`,
	/// which receives it only if available, while a promoted `Helper` receives it through the other wrapper kind: `Detail`
	/// built from the root reads the root’s wrapper, and built on the cycle the wrapper the mocked type built again binds.
	private static let uncoveredLazyValueOnCycleBackToMockedType: OnlyIfAvailableApartShape = .init(
		name: "uncoveredLazyValueOnCycleBackToMockedType",
		mockRoot: "Screen",
		mockCall: "Screen.mock(token: Token(), token_LazilyInstantiated__Token: LazilyInstantiated { Token() })",
		laterProbes: [
			"Screen.mock(token: Token(), token_LazilyInstantiated__Token: LazilyInstantiated { Token() }).detailBuilder.instantiate()",
			"Screen.mock(token: Token(), token_LazilyInstantiated__Token: LazilyInstantiated { Token() }).detailBuilder.instantiate().listBuilder.instantiate().screenBuilder.instantiate().detailBuilder.instantiate()",
		],
		files: [
			"Token.swift": """
			public final class Token: Sendable {
			    public init() {}
			}
			""",
			"Screen.swift": """
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(detailBuilder: Instantiator<Detail>, token: LazilyInstantiated<Token>, helper: Helper) {
			        self.detailBuilder = detailBuilder
			        self.token = token
			        self.helper = helper
			    }

			    @Instantiated let detailBuilder: Instantiator<Detail>
			    @Instantiated let token: LazilyInstantiated<Token>
			    @Received let helper: Helper
			}
			""",
			"Helper.swift": """
			@Instantiable
			public final class Helper: Instantiable {
			    public init(token: SendableLazilyInstantiated<Token>) {
			        self.token = token
			    }

			    @Received let token: SendableLazilyInstantiated<Token>
			}
			""",
			"Detail.swift": """
			@Instantiable
			public final class Detail: Instantiable {
			    public init(listBuilder: Instantiator<List>, token: Token?) {
			        self.listBuilder = listBuilder
			        self.token = token
			    }

			    @Instantiated let listBuilder: Instantiator<List>
			    @Received(onlyIfAvailable: true) let token: Token?
			}
			""",
			"List.swift": """
			@Instantiable
			public final class List: Instantiable {
			    public init(screenBuilder: Instantiator<Screen>) {
			        self.screenBuilder = screenBuilder
			    }

			    @Instantiated let screenBuilder: Instantiator<Screen>
			}
			""",
		],
	)

	/// The mocked type declares `token`, which the mock cannot build, so `mock()` takes it, and makes a lazy wrapper of it
	/// apart for the promoted `Helper`, which receives the wrapper; the mocked type opens a cycle back to itself, and
	/// `Detail`, built from the root and on the cycle, receives `token` by value. The mocked type built again on the cycle
	/// declares `token` by value, which hides the wrapper from what it builds, but nothing beneath reads the wrapper, so
	/// both calls of `Detail` read `token` alike and its one function serves them.
	private static let uncoveredValueBesidePromotedLazyReceiveOnCycleBackToMockedType: OnlyIfAvailableApartShape = .init(
		name: "uncoveredValueBesidePromotedLazyReceiveOnCycleBackToMockedType",
		mockRoot: "Screen",
		mockCall: "Screen.mock(token: Token())",
		laterProbes: [
			"Screen.mock(token: Token()).detailBuilder.instantiate()",
			"Screen.mock(token: Token()).screenBuilder.instantiate().detailBuilder.instantiate()",
		],
		files: [
			"Token.swift": """
			public final class Token: Sendable {
			    public init() {}
			}
			""",
			"Screen.swift": """
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(screenBuilder: Instantiator<Screen>, detailBuilder: Instantiator<Detail>, token: Token, helper: Helper) {
			        self.screenBuilder = screenBuilder
			        self.detailBuilder = detailBuilder
			        self.token = token
			        self.helper = helper
			    }

			    @Instantiated let screenBuilder: Instantiator<Screen>
			    @Instantiated let detailBuilder: Instantiator<Detail>
			    @Instantiated let token: Token
			    @Received let helper: Helper
			}
			""",
			"Helper.swift": """
			@Instantiable
			public final class Helper: Instantiable {
			    public init(token: LazilyInstantiated<Token>) {
			        self.token = token
			    }

			    @Received let token: LazilyInstantiated<Token>
			}
			""",
			"Detail.swift": """
			@Instantiable
			public final class Detail: Instantiable {
			    public init(token: Token) {
			        self.token = token
			    }

			    @Received let token: Token
			}
			""",
		],
	)

	/// `Screen`, beneath the mocked type, builds `token` lazily, which `mock()` takes under its label beside the instance
	/// it takes for the promoted `Helper`’s other wrapper kind, named apart, and opens a cycle back to the mocked type
	/// through `Detail`, which receives `token` only if available: every `Detail` reads the instance of its own `Screen`’s
	/// wrapper, never the name apart.
	private static let uncoveredLazyValueOfChildOnCycleBackToMockedType: OnlyIfAvailableApartShape = .init(
		name: "uncoveredLazyValueOfChildOnCycleBackToMockedType",
		mockRoot: "Host",
		mockCall: "Host.mock(token_Token: Token(), token: LazilyInstantiated { Token() })",
		laterProbes: [
			"Host.mock(token_Token: Token(), token: LazilyInstantiated { Token() }).screenBuilder.instantiate().detailBuilder.instantiate()",
			"Host.mock(token_Token: Token(), token: LazilyInstantiated { Token() }).screenBuilder.instantiate().detailBuilder.instantiate().listBuilder.instantiate().hostBuilder.instantiate().screenBuilder.instantiate().detailBuilder.instantiate()",
		],
		files: [
			"Token.swift": """
			public final class Token: Sendable {
			    public init() {}
			}
			""",
			"Host.swift": """
			@Instantiable(generateMock: true)
			public final class Host: Instantiable {
			    public init(screenBuilder: Instantiator<Screen>) {
			        self.screenBuilder = screenBuilder
			    }

			    @Instantiated let screenBuilder: Instantiator<Screen>
			}
			""",
			"Screen.swift": """
			@Instantiable
			public final class Screen: Instantiable {
			    public init(detailBuilder: Instantiator<Detail>, token: LazilyInstantiated<Token>, helper: Helper) {
			        self.detailBuilder = detailBuilder
			        self.token = token
			        self.helper = helper
			    }

			    @Instantiated let detailBuilder: Instantiator<Detail>
			    @Instantiated let token: LazilyInstantiated<Token>
			    @Received let helper: Helper
			}
			""",
			"Helper.swift": """
			@Instantiable
			public final class Helper: Instantiable {
			    public init(token: SendableLazilyInstantiated<Token>) {
			        self.token = token
			    }

			    @Received let token: SendableLazilyInstantiated<Token>
			}
			""",
			"Detail.swift": """
			@Instantiable
			public final class Detail: Instantiable {
			    public init(listBuilder: Instantiator<List>, token: Token?) {
			        self.listBuilder = listBuilder
			        self.token = token
			    }

			    @Instantiated let listBuilder: Instantiator<List>
			    @Received(onlyIfAvailable: true) let token: Token?
			}
			""",
			"List.swift": """
			@Instantiable
			public final class List: Instantiable {
			    public init(hostBuilder: Instantiator<Host>) {
			        self.hostBuilder = hostBuilder
			    }

			    @Instantiated let hostBuilder: Instantiator<Host>
			}
			""",
		],
	)

	/// `X` receives `logger` only if available and is built by the mock root `Top`, which receives `logger` as a `String`,
	/// and by `B`, which builds its own `Logger` before it. `Top`'s receive pins the label at the mock root's call of `X`
	/// only, not at `B`'s, so `X`'s one function takes `logger` from its calls: the mock root's call passes `nil` and `B`'s
	/// call passes `B`'s logger, as 2.4.5 builds them, where every call was passed `nil` before.
	@Test
	mutating func mock_passesReceiveItsCallerDeclares_whenMockRootPinsLabelAsAnotherTypeAtOnlyItsOwnCall() async throws {
		let fixture = """
		@Instantiable
		public final class Logger: Instantiable {
		    public init() {
		    }
		}

		@Instantiable
		public final class X: Instantiable {
		    public init(logger: Logger?) {
		        self.logger = logger
		    }
		    @Received(onlyIfAvailable: true) public let logger: Logger?
		}

		@Instantiable
		public final class B: Instantiable {
		    public init(logger: Logger, x: X) {
		        self.logger = logger
		        self.x = x
		    }
		    @Instantiated public let logger: Logger
		    @Instantiated public let x: X
		}

		@Instantiable(generateMock: true)
		public final class Top: Instantiable {
		    public init(x: X, logger: String, b: B) {
		        self.x = x
		        self.logger = logger
		        self.b = b
		    }
		    @Instantiated public let x: X
		    @Received public let logger: String
		    @Instantiated public let b: B
		}
		"""
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [fixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map { "\($0.root) \($0.isLaidOutFromNodeRecords)" }.sorted() == ["Top true"])
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: ["Fixture.swift": fixture], generatedFiles: #require(output.generatedFiles)),
			probes: [
				DifferentialValueProbe(name: "the mock root's X has no logger", expression: "Top.mock(logger: \"top\").x.logger == nil"),
				DifferentialValueProbe(name: "B's X reads B's logger", expression: "{ let b = Top.mock(logger: \"top\").b; return b.x.logger === b.logger }()"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		#expect(description == """
		probe the mock root's X has no logger
		Bool true
		probe B's X reads B's logger
		Bool true

		""")
	}

	/// `Reader` receives `journal` only if available and is built by `Keeper`, which builds its own `Journal` before it,
	/// and by `Plain`, which declares no `journal`. The mock root `Screen` receives `journal` as a `String`, which pins the
	/// label at `Plain`'s call only, and binds no name apart of `Journal`: `Reader`'s one function takes `journal` from its
	/// calls, which `Plain` passes `nil` and `Keeper` its own journal, as 2.4.5 builds them, where the mock was refused.
	@Test
	mutating func mock_passesEachCallItsOwnAnswer_whenMockRootsReceiveOfLabelAsAnotherTypePinsOnlySomeCallsThroughAParent() async throws {
		let fixture = """
		@Instantiable
		public final class Journal: Instantiable {
		    public init() {
		    }
		}

		@Instantiable
		public final class Leaf: Instantiable {
		    public init() {
		    }
		}

		@Instantiable
		public final class Reader: Instantiable {
		    public init(journal: Journal?, leaf: Leaf) {
		        self.journal = journal
		        self.leaf = leaf
		    }
		    @Received(onlyIfAvailable: true) public let journal: Journal?
		    @Instantiated public let leaf: Leaf
		}

		@Instantiable
		public final class Keeper: Instantiable {
		    public init(journal: Journal, reader: Reader) {
		        self.journal = journal
		        self.reader = reader
		    }
		    @Instantiated public let journal: Journal
		    @Instantiated public let reader: Reader
		}

		@Instantiable
		public final class Plain: Instantiable {
		    public init(reader: Reader) {
		        self.reader = reader
		    }
		    @Instantiated public let reader: Reader
		}

		@Instantiable(generateMock: true)
		public final class Screen: Instantiable {
		    public init(journal: String, keeper: Keeper, plain: Plain) {
		        self.journal = journal
		        self.keeper = keeper
		        self.plain = plain
		    }
		    @Received public let journal: String
		    @Instantiated public let keeper: Keeper
		    @Instantiated public let plain: Plain
		}
		"""
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [fixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map { "\($0.root) \($0.isLaidOutFromNodeRecords)" }.sorted() == ["Screen true"])
		#expect(output.mockFiles["Journal+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            keeper: Keeper.SafeDIMockConfiguration = .init(),
		            plain: Plain.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                keeper: keeper,
		                plain: plain
		            )
		        }

		        var keeper: Keeper.SafeDIMockConfiguration { __safeDI_storage.keeper }
		        var plain: Plain.SafeDIMockConfiguration { __safeDI_storage.plain }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                keeper: Keeper.SafeDIMockConfiguration,
		                plain: Plain.SafeDIMockConfiguration
		            ) {
		                self.keeper = keeper
		                self.plain = plain
		            }

		            let keeper: Keeper.SafeDIMockConfiguration
		            let plain: Plain.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        journal: String,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        func __safeDI_reader(journal: Journal?, safeDIOverrides: Reader.SafeDIMockConfiguration) -> Reader {
		            let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(journal, leaf) } else { Reader(journal: journal, leaf: leaf) }
		        }
		        func __safeDI_keeper(safeDIOverrides: Keeper.SafeDIMockConfiguration) -> Keeper {
		            let journal = if let safeDIBuilder = safeDIOverrides.journal { safeDIBuilder() } else { Journal() }
		            let reader: Reader = __safeDI_reader(journal: journal, safeDIOverrides: safeDIOverrides.reader)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(journal, reader) } else { Keeper(journal: journal, reader: reader) }
		        }
		        let keeper: Keeper = __safeDI_keeper(safeDIOverrides: safeDIOverrides.keeper)
		        func __safeDI_plain(safeDIOverrides: Plain.SafeDIMockConfiguration) -> Plain {
		            let reader: Reader = __safeDI_reader(journal: nil, safeDIOverrides: safeDIOverrides.reader)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(reader) } else { Plain(reader: reader) }
		        }
		        let plain: Plain = __safeDI_plain(safeDIOverrides: safeDIOverrides.plain)
		        return Screen(journal: journal, keeper: keeper, plain: plain)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Journal+SafeDIMock.swift"] ?? "")")
	}

	/// `Reader` receives `journal` only if available and is built by `Titled`, whose required receive of `journal` as a
	/// `String` pins the label for what it builds, and by `Keeper`, which builds its own `Journal` before it. The mock root
	/// binds no name apart of `Journal`: `Reader`'s one function takes `journal` from its calls, which `Titled` passes `nil`
	/// and `Keeper` its own journal, as 2.4.5 builds them, where the mock was refused.
	@Test
	mutating func mock_passesEachCallItsOwnAnswer_whenParentsRequiredReceiveOfLabelAsAnotherTypePinsOnlyItsCall() async throws {
		let fixture = """
		@Instantiable
		public final class Journal: Instantiable {
		    public init() {
		    }
		}

		@Instantiable
		public final class Leaf: Instantiable {
		    public init() {
		    }
		}

		@Instantiable
		public final class Reader: Instantiable {
		    public init(journal: Journal?, leaf: Leaf) {
		        self.journal = journal
		        self.leaf = leaf
		    }
		    @Received(onlyIfAvailable: true) public let journal: Journal?
		    @Instantiated public let leaf: Leaf
		}

		@Instantiable
		public final class Titled: Instantiable {
		    public init(journal: String, reader: Reader) {
		        self.journal = journal
		        self.reader = reader
		    }
		    @Received public let journal: String
		    @Instantiated public let reader: Reader
		}

		@Instantiable
		public final class Keeper: Instantiable {
		    public init(journal: Journal, reader: Reader) {
		        self.journal = journal
		        self.reader = reader
		    }
		    @Instantiated public let journal: Journal
		    @Instantiated public let reader: Reader
		}

		@Instantiable(generateMock: true)
		public final class Screen: Instantiable {
		    public init(journal: String, titled: Titled, keeper: Keeper) {
		        self.journal = journal
		        self.titled = titled
		        self.keeper = keeper
		    }
		    @Received public let journal: String
		    @Instantiated public let titled: Titled
		    @Instantiated public let keeper: Keeper
		}
		"""
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [fixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map { "\($0.root) \($0.isLaidOutFromNodeRecords)" }.sorted() == ["Screen true"])
		#expect(output.mockFiles["Journal+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            titled: Titled.SafeDIMockConfiguration = .init(),
		            keeper: Keeper.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                titled: titled,
		                keeper: keeper
		            )
		        }

		        var titled: Titled.SafeDIMockConfiguration { __safeDI_storage.titled }
		        var keeper: Keeper.SafeDIMockConfiguration { __safeDI_storage.keeper }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                titled: Titled.SafeDIMockConfiguration,
		                keeper: Keeper.SafeDIMockConfiguration
		            ) {
		                self.titled = titled
		                self.keeper = keeper
		            }

		            let titled: Titled.SafeDIMockConfiguration
		            let keeper: Keeper.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        journal: String,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        func __safeDI_reader(journal: Journal?, safeDIOverrides: Reader.SafeDIMockConfiguration) -> Reader {
		            let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(journal, leaf) } else { Reader(journal: journal, leaf: leaf) }
		        }
		        func __safeDI_titled(safeDIOverrides: Titled.SafeDIMockConfiguration) -> Titled {
		            let reader: Reader = __safeDI_reader(journal: nil, safeDIOverrides: safeDIOverrides.reader)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(journal, reader) } else { Titled(journal: journal, reader: reader) }
		        }
		        let titled: Titled = __safeDI_titled(safeDIOverrides: safeDIOverrides.titled)
		        func __safeDI_keeper(safeDIOverrides: Keeper.SafeDIMockConfiguration) -> Keeper {
		            let journal = if let safeDIBuilder = safeDIOverrides.journal { safeDIBuilder() } else { Journal() }
		            let reader: Reader = __safeDI_reader(journal: journal, safeDIOverrides: safeDIOverrides.reader)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(journal, reader) } else { Keeper(journal: journal, reader: reader) }
		        }
		        let keeper: Keeper = __safeDI_keeper(safeDIOverrides: safeDIOverrides.keeper)
		        return Screen(journal: journal, titled: titled, keeper: keeper)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Journal+SafeDIMock.swift"] ?? "")")
	}

	/// `Reader` receives `journal` only if available and builds itself again through `readerBuilder`; `Titled`, whose
	/// required receive of `journal` as a `String` pins the label, builds it, and so does `Keeper`, which builds its own
	/// `Journal` first. `Reader`’s one function takes `journal`, which `Titled`’s call passes `nil`, `Keeper`’s its journal,
	/// and the cycle’s closing call what its own call was passed, as 2.4.5 builds each path.
	@Test
	mutating func mock_passesEachCallItsOwnAnswerAroundCycle_whenParentsRequiredReceiveOfLabelAsAnotherTypePinsOnlyItsCallOfCycleMember() async throws {
		let fixture = """
		@Instantiable
		public final class Journal: Instantiable {
		    public init() {
		    }
		}

		@Instantiable
		public final class Reader: Instantiable {
		    public init(journal: Journal?, readerBuilder: Instantiator<Reader>) {
		        self.journal = journal
		        self.readerBuilder = readerBuilder
		    }
		    @Received(onlyIfAvailable: true) public let journal: Journal?
		    @Instantiated public let readerBuilder: Instantiator<Reader>
		}

		@Instantiable
		public final class Titled: Instantiable {
		    public init(journal: String, reader: Reader) {
		        self.journal = journal
		        self.reader = reader
		    }
		    @Received public let journal: String
		    @Instantiated public let reader: Reader
		}

		@Instantiable
		public final class Keeper: Instantiable {
		    public init(journal: Journal, reader: Reader) {
		        self.journal = journal
		        self.reader = reader
		    }
		    @Instantiated public let journal: Journal
		    @Instantiated public let reader: Reader
		}

		@Instantiable(generateMock: true)
		public final class Screen: Instantiable {
		    public init(journal: String, titled: Titled, keeper: Keeper) {
		        self.journal = journal
		        self.titled = titled
		        self.keeper = keeper
		    }
		    @Received public let journal: String
		    @Instantiated public let titled: Titled
		    @Instantiated public let keeper: Keeper
		}
		"""
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [fixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map { "\($0.root) \($0.isLaidOutFromNodeRecords)" }.sorted() == ["Screen true"])
		#expect(output.mockFiles["Journal+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            titled: Titled.SafeDIMockConfiguration = .init(),
		            keeper: Keeper.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                titled: titled,
		                keeper: keeper
		            )
		        }

		        var titled: Titled.SafeDIMockConfiguration { __safeDI_storage.titled }
		        var keeper: Keeper.SafeDIMockConfiguration { __safeDI_storage.keeper }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                titled: Titled.SafeDIMockConfiguration,
		                keeper: Keeper.SafeDIMockConfiguration
		            ) {
		                self.titled = titled
		                self.keeper = keeper
		            }

		            let titled: Titled.SafeDIMockConfiguration
		            let keeper: Keeper.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        journal: String,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_reader(journal: Journal?, __safeDI_entered: __safeDI_Entered<Reader.SafeDIMockConfiguration>) -> Reader {
		            let readerBuilder = Instantiator<Reader> { __safeDI_reader(journal: journal, __safeDI_entered: __safeDI_entered.entering(0, Reader.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(journal, readerBuilder) } else { Reader(journal: journal, readerBuilder: readerBuilder) }
		        }
		        func __safeDI_titled(safeDIOverrides: Titled.SafeDIMockConfiguration) -> Titled {
		            let reader: Reader = __safeDI_reader(journal: nil, __safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.reader))
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(journal, reader) } else { Titled(journal: journal, reader: reader) }
		        }
		        let titled: Titled = __safeDI_titled(safeDIOverrides: safeDIOverrides.titled)
		        func __safeDI_keeper(safeDIOverrides: Keeper.SafeDIMockConfiguration) -> Keeper {
		            let journal = if let safeDIBuilder = safeDIOverrides.journal { safeDIBuilder() } else { Journal() }
		            let reader: Reader = __safeDI_reader(journal: journal, __safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.reader))
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(journal, reader) } else { Keeper(journal: journal, reader: reader) }
		        }
		        let keeper: Keeper = __safeDI_keeper(safeDIOverrides: safeDIOverrides.keeper)
		        return Screen(journal: journal, titled: titled, keeper: keeper)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Journal+SafeDIMock.swift"] ?? "")")
	}

	/// The shape above with `Sendable` types and a `SendableInstantiator<Reader>`: the cycle’s `@Sendable` function takes
	/// `journal` as the other does, and each call passes its own answer, as 2.4.5 builds each path.
	@Test
	mutating func mock_passesEachCallItsOwnAnswerAroundSendableCycle_whenParentsRequiredReceiveOfLabelAsAnotherTypePinsOnlyItsCallOfCycleMember() async throws {
		let fixture = """
		@Instantiable
		public final class Journal: Instantiable, Sendable {
		    public init() {
		    }
		}

		@Instantiable
		public final class Reader: Instantiable, Sendable {
		    public init(journal: Journal?, readerBuilder: SendableInstantiator<Reader>) {
		        self.journal = journal
		        self.readerBuilder = readerBuilder
		    }
		    @Received(onlyIfAvailable: true) public let journal: Journal?
		    @Instantiated public let readerBuilder: SendableInstantiator<Reader>
		}

		@Instantiable
		public final class Titled: Instantiable, Sendable {
		    public init(journal: String, reader: Reader) {
		        self.journal = journal
		        self.reader = reader
		    }
		    @Received public let journal: String
		    @Instantiated public let reader: Reader
		}

		@Instantiable
		public final class Keeper: Instantiable, Sendable {
		    public init(journal: Journal, reader: Reader) {
		        self.journal = journal
		        self.reader = reader
		    }
		    @Instantiated public let journal: Journal
		    @Instantiated public let reader: Reader
		}

		@Instantiable(generateMock: true)
		public final class Screen: Instantiable, Sendable {
		    public init(journal: String, titled: Titled, keeper: Keeper) {
		        self.journal = journal
		        self.titled = titled
		        self.keeper = keeper
		    }
		    @Received public let journal: String
		    @Instantiated public let titled: Titled
		    @Instantiated public let keeper: Keeper
		}
		"""
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [fixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map { "\($0.root) \($0.isLaidOutFromNodeRecords)" }.sorted() == ["Screen true"])
		#expect(output.mockFiles["Journal+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            titled: Titled.SafeDIMockConfiguration = .init(),
		            keeper: Keeper.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                titled: titled,
		                keeper: keeper
		            )
		        }

		        var titled: Titled.SafeDIMockConfiguration { __safeDI_storage.titled }
		        var keeper: Keeper.SafeDIMockConfiguration { __safeDI_storage.keeper }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                titled: Titled.SafeDIMockConfiguration,
		                keeper: Keeper.SafeDIMockConfiguration
		            ) {
		                self.titled = titled
		                self.keeper = keeper
		            }

		            let titled: Titled.SafeDIMockConfiguration
		            let keeper: Keeper.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        journal: String,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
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
		        func __safeDI_reader(journal: Journal?, __safeDI_entered: __safeDI_Entered<Reader.SafeDIMockConfiguration>) -> Reader {
		            let readerBuilder = SendableInstantiator<Reader> { __safeDI_readerBuilder(journal: journal, __safeDI_entered: __safeDI_entered.entering(0, Reader.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(journal, readerBuilder) } else { Reader(journal: journal, readerBuilder: readerBuilder) }
		        }
		        @Sendable nonisolated func __safeDI_readerBuilder(journal: Journal?, __safeDI_entered: __safeDI_Entered<Reader.SafeDIMockConfiguration>) -> Reader {
		            let readerBuilder = SendableInstantiator<Reader> { __safeDI_readerBuilder(journal: journal, __safeDI_entered: __safeDI_entered.entering(0, Reader.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(journal, readerBuilder) } else { Reader(journal: journal, readerBuilder: readerBuilder) }
		        }
		        func __safeDI_titled(safeDIOverrides: Titled.SafeDIMockConfiguration) -> Titled {
		            let reader: Reader = __safeDI_reader(journal: nil, __safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.reader))
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(journal, reader) } else { Titled(journal: journal, reader: reader) }
		        }
		        let titled: Titled = __safeDI_titled(safeDIOverrides: safeDIOverrides.titled)
		        func __safeDI_keeper(safeDIOverrides: Keeper.SafeDIMockConfiguration) -> Keeper {
		            let journal = if let safeDIBuilder = safeDIOverrides.journal { safeDIBuilder() } else { Journal() }
		            let reader: Reader = __safeDI_reader(journal: journal, __safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.reader))
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(journal, reader) } else { Keeper(journal: journal, reader: reader) }
		        }
		        let keeper: Keeper = __safeDI_keeper(safeDIOverrides: safeDIOverrides.keeper)
		        return Screen(journal: journal, titled: titled, keeper: keeper)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Journal+SafeDIMock.swift"] ?? "")")
	}

	/// `Reader` receives `journal` only if available and is built by `Mid`, which declares it before its own `Journal` and
	/// so builds the journal first, by `Titled`, whose required receive of `journal` as a `String` pins the label, and by the
	/// mock root `Screen`, which receives `journal` as a `String`. `Mid`’s call passes its journal and the two pinned calls
	/// `nil`, as 2.4.5 does, where binding the label to `nil` for the whole function would pass `nil` at `Mid`’s call too.
	@Test
	mutating func mock_passesSiblingsDeclarationAtItsCall_whenSiblingDeclaredAfterCallIsBuiltBeforeItAndOtherCallsArePinned() async throws {
		let fixture = """
		@Instantiable
		public final class Journal: Instantiable {
		    public init() {
		    }
		}

		@Instantiable
		public final class Reader: Instantiable {
		    public init(journal: Journal?) {
		        self.journal = journal
		    }
		    @Received(onlyIfAvailable: true) public let journal: Journal?
		}

		@Instantiable
		public final class Titled: Instantiable {
		    public init(journal: String, reader: Reader) {
		        self.journal = journal
		        self.reader = reader
		    }
		    @Received public let journal: String
		    @Instantiated public let reader: Reader
		}

		@Instantiable
		public final class Keeper: Instantiable {
		    public init(journal: Journal, reader: Reader) {
		        self.journal = journal
		        self.reader = reader
		    }
		    @Instantiated public let journal: Journal
		    @Instantiated public let reader: Reader
		}

		@Instantiable
		public final class Mid: Instantiable {
		    public init(reader: Reader, journal: Journal) {
		        self.reader = reader
		        self.journal = journal
		    }
		    @Instantiated public let reader: Reader
		    @Instantiated public let journal: Journal
		}

		@Instantiable(generateMock: true)
		public final class Screen: Instantiable {
		    public init(journal: String, mid: Mid, titled: Titled, reader: Reader) {
		        self.journal = journal
		        self.mid = mid
		        self.titled = titled
		        self.reader = reader
		    }
		    @Received public let journal: String
		    @Instantiated public let mid: Mid
		    @Instantiated public let titled: Titled
		    @Instantiated public let reader: Reader
		}
		"""
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [fixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map { "\($0.root) \($0.isLaidOutFromNodeRecords)" }.sorted() == ["Screen true"])
		#expect(output.mockFiles["Journal+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            mid: Mid.SafeDIMockConfiguration = .init(),
		            titled: Titled.SafeDIMockConfiguration = .init(),
		            reader: ((Journal?) -> Reader)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                mid: mid,
		                titled: titled,
		                reader: reader
		            )
		        }

		        var mid: Mid.SafeDIMockConfiguration { __safeDI_storage.mid }
		        var titled: Titled.SafeDIMockConfiguration { __safeDI_storage.titled }
		        var reader: ((Journal?) -> Reader)? { __safeDI_storage.reader }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                mid: Mid.SafeDIMockConfiguration,
		                titled: Titled.SafeDIMockConfiguration,
		                reader: ((Journal?) -> Reader)?
		            ) {
		                self.mid = mid
		                self.titled = titled
		                self.reader = reader
		            }

		            let mid: Mid.SafeDIMockConfiguration
		            let titled: Titled.SafeDIMockConfiguration
		            let reader: ((Journal?) -> Reader)?
		        }
		    }

		    static func mock(
		        journal: String,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        func __safeDI_mid(safeDIOverrides: Mid.SafeDIMockConfiguration) -> Mid {
		            let journal = if let safeDIBuilder = safeDIOverrides.journal { safeDIBuilder() } else { Journal() }
		            let reader = if let safeDIBuilder = safeDIOverrides.reader { safeDIBuilder(journal) } else { Reader(journal: journal) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(reader, journal) } else { Mid(reader: reader, journal: journal) }
		        }
		        let mid: Mid = __safeDI_mid(safeDIOverrides: safeDIOverrides.mid)
		        func __safeDI_titled(safeDIOverrides: Titled.SafeDIMockConfiguration) -> Titled {
		            let reader = if let safeDIBuilder = safeDIOverrides.reader { safeDIBuilder(nil) } else { Reader(journal: nil) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(journal, reader) } else { Titled(journal: journal, reader: reader) }
		        }
		        let titled: Titled = __safeDI_titled(safeDIOverrides: safeDIOverrides.titled)
		        let reader = if let safeDIBuilder = safeDIOverrides.reader { safeDIBuilder(nil) } else { Reader(journal: nil) }
		        return Screen(journal: journal, mid: mid, titled: titled, reader: reader)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Journal+SafeDIMock.swift"] ?? "")")
	}

	/// `Reader` receives `journal` only if available and builds `Keeper` through `keeperBuilder`, which builds its own
	/// `Journal` and a `Reader` again; `Titled`, whose required receive of `journal` as a `String` pins the label, builds a
	/// `Reader`, and so does `Keeper`. 2.4.5 closes the cycle on the function its path entered it by: beneath `Titled` its
	/// `Reader` reads `nil` again, and beneath the mock root’s `Keeper` the closing `Keeper`’s journal. One function of
	/// `keeperBuilder` serves both paths and cannot pass both, so the records refuse the world rather than pass the
	/// journal beneath `Titled`.
	@Test
	mutating func mock_refusesWorld_whenCallClosingCycleOnPinnedCycleMemberHandsItsOwnDeclaration() async {
		let fixture = """
		@Instantiable
		public final class Journal: Instantiable {
		    public init() {
		    }
		}

		@Instantiable
		public final class Reader: Instantiable {
		    public init(journal: Journal?, keeperBuilder: Instantiator<Keeper>) {
		        self.journal = journal
		        self.keeperBuilder = keeperBuilder
		    }
		    @Received(onlyIfAvailable: true) public let journal: Journal?
		    @Instantiated public let keeperBuilder: Instantiator<Keeper>
		}

		@Instantiable
		public final class Titled: Instantiable {
		    public init(journal: String, reader: Reader) {
		        self.journal = journal
		        self.reader = reader
		    }
		    @Received public let journal: String
		    @Instantiated public let reader: Reader
		}

		@Instantiable
		public final class Keeper: Instantiable {
		    public init(journal: Journal, reader: Reader) {
		        self.journal = journal
		        self.reader = reader
		    }
		    @Instantiated public let journal: Journal
		    @Instantiated public let reader: Reader
		}

		@Instantiable(generateMock: true)
		public final class Screen: Instantiable {
		    public init(journal: String, titled: Titled, keeper: Keeper) {
		        self.journal = journal
		        self.titled = titled
		        self.keeper = keeper
		    }
		    @Received public let journal: String
		    @Instantiated public let titled: Titled
		    @Instantiated public let keeper: Keeper
		}
		"""
		await assertThrowsError(diagnostics: { fixtures in
			"""
			\(fixtures["Journal.swift"]):37:1: error: SafeDI cannot yet generate code for `Screen`: mock built after records refused (onlyIfAvailableAnsweredApart). Please file an issue with this graph.
			"""
		}) {
			try await executeSafeDIToolTest(swiftFileContent: [fixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
	}

	/// `Reader` receives `journal` only if available and builds `W` through `wBuilder`; `W` builds its own `Journal` and a
	/// `Mid`, which builds a `Reader` again. `Titled`, whose required receive of `journal` as a `String` pins the label, builds
	/// a `Reader`, and so does `Keeper`. `Mid` hands `Reader` its own answer, which `W`’s call hands it as `W`’s journal:
	/// 2.4.5 re-enters the function its path entered the cycle by, so beneath `Titled` the `Reader` `Mid` builds reads `nil`.
	/// One function of `Mid` serves both paths and cannot pass both, so the records refuse the world.
	@Test
	mutating func mock_refusesWorld_whenCallOnCycleHandsItsDeclarationThroughMemberHandingItOnToPinnedCycleMember() async {
		let fixture = """
		@Instantiable
		public final class Journal: Instantiable {
		    public init() {
		    }
		}

		@Instantiable
		public final class Reader: Instantiable {
		    public init(journal: Journal?, wBuilder: Instantiator<W>) {
		        self.journal = journal
		        self.wBuilder = wBuilder
		    }
		    @Received(onlyIfAvailable: true) public let journal: Journal?
		    @Instantiated public let wBuilder: Instantiator<W>
		}

		@Instantiable
		public final class W: Instantiable {
		    public init(journal: Journal, mid: Mid) {
		        self.journal = journal
		        self.mid = mid
		    }
		    @Instantiated public let journal: Journal
		    @Instantiated public let mid: Mid
		}

		@Instantiable
		public final class Mid: Instantiable {
		    public init(reader: Reader) {
		        self.reader = reader
		    }
		    @Instantiated public let reader: Reader
		}

		@Instantiable
		public final class Titled: Instantiable {
		    public init(journal: String, reader: Reader) {
		        self.journal = journal
		        self.reader = reader
		    }
		    @Received public let journal: String
		    @Instantiated public let reader: Reader
		}

		@Instantiable
		public final class Keeper: Instantiable {
		    public init(journal: Journal, reader: Reader) {
		        self.journal = journal
		        self.reader = reader
		    }
		    @Instantiated public let journal: Journal
		    @Instantiated public let reader: Reader
		}

		@Instantiable(generateMock: true)
		public final class Screen: Instantiable {
		    public init(journal: String, titled: Titled, keeper: Keeper) {
		        self.journal = journal
		        self.titled = titled
		        self.keeper = keeper
		    }
		    @Received public let journal: String
		    @Instantiated public let titled: Titled
		    @Instantiated public let keeper: Keeper
		}
		"""
		await assertThrowsError(diagnostics: { fixtures in
			"""
			\(fixtures["Journal.swift"]):55:1: error: SafeDI cannot yet generate code for `Screen`: mock built after records refused (onlyIfAvailableAnsweredApart). Please file an issue with this graph.
			"""
		}) {
			try await executeSafeDIToolTest(swiftFileContent: [fixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
	}

	/// The shape above with `W` declaring its `Journal` after the `Mid` it hands it to: the records refuse it alike.
	@Test
	mutating func mock_refusesWorld_whenMemberOnCycleDeclaresLabelAfterBuildingMemberHandingItOnToPinnedCycleMember() async {
		let fixture = """
		@Instantiable
		public final class Journal: Instantiable {
		    public init() {
		    }
		}

		@Instantiable
		public final class Reader: Instantiable {
		    public init(journal: Journal?, wBuilder: Instantiator<W>) {
		        self.journal = journal
		        self.wBuilder = wBuilder
		    }
		    @Received(onlyIfAvailable: true) public let journal: Journal?
		    @Instantiated public let wBuilder: Instantiator<W>
		}

		@Instantiable
		public final class W: Instantiable {
		    public init(mid: Mid, journal: Journal) {
		        self.mid = mid
		        self.journal = journal
		    }
		    @Instantiated public let mid: Mid
		    @Instantiated public let journal: Journal
		}

		@Instantiable
		public final class Mid: Instantiable {
		    public init(reader: Reader) {
		        self.reader = reader
		    }
		    @Instantiated public let reader: Reader
		}

		@Instantiable
		public final class Titled: Instantiable {
		    public init(journal: String, reader: Reader) {
		        self.journal = journal
		        self.reader = reader
		    }
		    @Received public let journal: String
		    @Instantiated public let reader: Reader
		}

		@Instantiable
		public final class Keeper: Instantiable {
		    public init(journal: Journal, reader: Reader) {
		        self.journal = journal
		        self.reader = reader
		    }
		    @Instantiated public let journal: Journal
		    @Instantiated public let reader: Reader
		}

		@Instantiable(generateMock: true)
		public final class Screen: Instantiable {
		    public init(journal: String, titled: Titled, keeper: Keeper) {
		        self.journal = journal
		        self.titled = titled
		        self.keeper = keeper
		    }
		    @Received public let journal: String
		    @Instantiated public let titled: Titled
		    @Instantiated public let keeper: Keeper
		}
		"""
		await assertThrowsError(diagnostics: { fixtures in
			"""
			\(fixtures["Journal.swift"]):55:1: error: SafeDI cannot yet generate code for `Screen`: mock built after records refused (onlyIfAvailableAnsweredApart). Please file an issue with this graph.
			"""
		}) {
			try await executeSafeDIToolTest(swiftFileContent: [fixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
	}

	/// `Inner` receives `journal` only if available; `Reader` builds it and `Keeper` through `keeperBuilder`, and `Keeper`
	/// builds its own `Journal` and a `Reader` again. `Titled`, whose required receive of `journal` as a `String` pins the
	/// label, builds a `Reader`. `Reader` hands `Inner` its own answer, which `Keeper`’s closing call hands it as `Keeper`’s
	/// journal: 2.4.5 re-enters the function its path entered by, so beneath `Titled` that `Inner` reads `nil`, and the
	/// records refuse the world.
	@Test
	mutating func mock_refusesWorld_whenCallClosingCycleHandsItsDeclarationToMemberHandingItOnToPinnedReceive() async {
		let fixture = """
		@Instantiable
		public final class Journal: Instantiable {
		    public init() {
		    }
		}

		@Instantiable
		public final class Inner: Instantiable {
		    public init(journal: Journal?) {
		        self.journal = journal
		    }
		    @Received(onlyIfAvailable: true) public let journal: Journal?
		}

		@Instantiable
		public final class Reader: Instantiable {
		    public init(inner: Inner, keeperBuilder: Instantiator<Keeper>) {
		        self.inner = inner
		        self.keeperBuilder = keeperBuilder
		    }
		    @Instantiated public let inner: Inner
		    @Instantiated public let keeperBuilder: Instantiator<Keeper>
		}

		@Instantiable
		public final class Keeper: Instantiable {
		    public init(journal: Journal, reader: Reader) {
		        self.journal = journal
		        self.reader = reader
		    }
		    @Instantiated public let journal: Journal
		    @Instantiated public let reader: Reader
		}

		@Instantiable
		public final class Titled: Instantiable {
		    public init(journal: String, reader: Reader) {
		        self.journal = journal
		        self.reader = reader
		    }
		    @Received public let journal: String
		    @Instantiated public let reader: Reader
		}

		@Instantiable(generateMock: true)
		public final class Screen: Instantiable {
		    public init(journal: String, titled: Titled, keeper: Keeper) {
		        self.journal = journal
		        self.titled = titled
		        self.keeper = keeper
		    }
		    @Received public let journal: String
		    @Instantiated public let titled: Titled
		    @Instantiated public let keeper: Keeper
		}
		"""
		await assertThrowsError(diagnostics: { fixtures in
			"""
			\(fixtures["Journal.swift"]):45:1: error: SafeDI cannot yet generate code for `Screen`: mock built after records refused (onlyIfAvailableAnsweredApart). Please file an issue with this graph.
			"""
		}) {
			try await executeSafeDIToolTest(swiftFileContent: [fixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
	}

	/// The refused shape of `mock_refusesWorld_whenCallClosingCycleOnPinnedCycleMemberHandsItsOwnDeclaration` with `Sendable`
	/// types and a `SendableInstantiator<Keeper>`: the `Reader` the `@Sendable` builder’s `Keeper` builds is a variant of its
	/// own, which no call answers `nil`, while 2.4.5 re-enters the function its path entered by, so the records refuse it alike.
	@Test
	mutating func mock_refusesWorld_whenSendableCallClosingCycleOnPinnedCycleMemberHandsItsOwnDeclaration() async {
		let fixture = """
		@Instantiable
		public final class Journal: Instantiable, Sendable {
		    public init() {
		    }
		}

		@Instantiable
		public final class Reader: Instantiable, Sendable {
		    public init(journal: Journal?, keeperBuilder: SendableInstantiator<Keeper>) {
		        self.journal = journal
		        self.keeperBuilder = keeperBuilder
		    }
		    @Received(onlyIfAvailable: true) public let journal: Journal?
		    @Instantiated public let keeperBuilder: SendableInstantiator<Keeper>
		}

		@Instantiable
		public final class Titled: Instantiable, Sendable {
		    public init(journal: String, reader: Reader) {
		        self.journal = journal
		        self.reader = reader
		    }
		    @Received public let journal: String
		    @Instantiated public let reader: Reader
		}

		@Instantiable
		public final class Keeper: Instantiable, Sendable {
		    public init(journal: Journal, reader: Reader) {
		        self.journal = journal
		        self.reader = reader
		    }
		    @Instantiated public let journal: Journal
		    @Instantiated public let reader: Reader
		}

		@Instantiable(generateMock: true)
		public final class Screen: Instantiable, Sendable {
		    public init(journal: String, titled: Titled, keeper: Keeper) {
		        self.journal = journal
		        self.titled = titled
		        self.keeper = keeper
		    }
		    @Received public let journal: String
		    @Instantiated public let titled: Titled
		    @Instantiated public let keeper: Keeper
		}
		"""
		await assertThrowsError(diagnostics: { fixtures in
			"""
			\(fixtures["Journal.swift"]):37:1: error: SafeDI cannot yet generate code for `Screen`: mock built after records refused (onlyIfAvailableAnsweredApart). Please file an issue with this graph.
			"""
		}) {
			try await executeSafeDIToolTest(swiftFileContent: [fixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
	}

	/// `M` receives `token` only if available on the cycle `M` → `C` → `M`, and `Token` builds an `M` while it is being built,
	/// so that call passes `nil`; `Pinner`, whose required receive of `token` as a `Badge` pins the label, builds a `Reader`
	/// beside them, and so does `Keeper`. No pin reaches `M`, so its cycle is laid out with each call’s own answer, as 2.4.5
	/// builds it, and `Keeper`’s `Reader` reads `Keeper`’s token.
	@Test
	mutating func mock_passesEachCallItsOwnAnswer_whenCycleMemberReadsPinnedLabelNilWhereNoPinIsAboveIt() async throws {
		let fixture = """
		@Instantiable
		public final class Badge: Instantiable {
		    public init() {
		    }
		}

		@Instantiable
		public final class Token: Instantiable {
		    public init(m: M) {
		        self.m = m
		    }
		    @Instantiated public let m: M
		}

		@Instantiable
		public final class M: Instantiable {
		    public init(token: Token?, cBuilder: Instantiator<C>) {
		        self.token = token
		        self.cBuilder = cBuilder
		    }
		    @Received(onlyIfAvailable: true) public let token: Token?
		    @Instantiated public let cBuilder: Instantiator<C>
		}

		@Instantiable
		public final class C: Instantiable {
		    public init(token: Token, m: M) {
		        self.token = token
		        self.m = m
		    }
		    @Instantiated public let token: Token
		    @Instantiated public let m: M
		}

		@Instantiable
		public final class Reader: Instantiable {
		    public init(token: Token?) {
		        self.token = token
		    }
		    @Received(onlyIfAvailable: true) public let token: Token?
		}

		@Instantiable
		public final class Pinner: Instantiable {
		    public init(token: Badge, reader: Reader) {
		        self.token = token
		        self.reader = reader
		    }
		    @Received public let token: Badge
		    @Instantiated public let reader: Reader
		}

		@Instantiable
		public final class Keeper: Instantiable {
		    public init(token: Token, reader: Reader) {
		        self.token = token
		        self.reader = reader
		    }
		    @Instantiated public let token: Token
		    @Instantiated public let reader: Reader
		}

		@Instantiable(generateMock: true)
		public final class Root: Instantiable {
		    public init(c: C, pinner: Pinner, keeper: Keeper) {
		        self.c = c
		        self.pinner = pinner
		        self.keeper = keeper
		    }
		    @Instantiated public let c: C
		    @Instantiated public let pinner: Pinner
		    @Instantiated public let keeper: Keeper
		}
		"""
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [fixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map { "\($0.root) \($0.isLaidOutFromNodeRecords)" }.sorted() == ["Root true"])
		#expect(output.mockFiles["Badge+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            c: C.SafeDIMockConfiguration = .init(),
		            token: (() -> Badge)? = nil,
		            pinner: Pinner.SafeDIMockConfiguration = .init(),
		            keeper: Keeper.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                c: c,
		                token: token,
		                pinner: pinner,
		                keeper: keeper
		            )
		        }

		        var c: C.SafeDIMockConfiguration { __safeDI_storage.c }
		        var token: (() -> Badge)? { __safeDI_storage.token }
		        var pinner: Pinner.SafeDIMockConfiguration { __safeDI_storage.pinner }
		        var keeper: Keeper.SafeDIMockConfiguration { __safeDI_storage.keeper }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                c: C.SafeDIMockConfiguration,
		                token: (() -> Badge)?,
		                pinner: Pinner.SafeDIMockConfiguration,
		                keeper: Keeper.SafeDIMockConfiguration
		            ) {
		                self.c = c
		                self.token = token
		                self.pinner = pinner
		                self.keeper = keeper
		            }

		            let c: C.SafeDIMockConfiguration
		            let token: (() -> Badge)?
		            let pinner: Pinner.SafeDIMockConfiguration
		            let keeper: Keeper.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_c(__safeDI_entered: __safeDI_Entered<C.SafeDIMockConfiguration>) -> C {
		            let token: Token = __safeDI_token(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.token))
		            let m: M = __safeDI_m(token: token, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.m))
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(token, m) } else { C(token: token, m: m) }
		        }
		        func __safeDI_token(__safeDI_entered: __safeDI_Entered<Token.SafeDIMockConfiguration>) -> Token {
		            let m: M = __safeDI_m(token: nil, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.m))
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(m) } else { Token(m: m) }
		        }
		        func __safeDI_m(token: Token?, __safeDI_entered: __safeDI_Entered<M.SafeDIMockConfiguration>) -> M {
		            let cBuilder = Instantiator<C> { __safeDI_c(__safeDI_entered: __safeDI_entered.entering(2, C.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(token, cBuilder) } else { M(token: token, cBuilder: cBuilder) }
		        }
		        let c: C = __safeDI_c(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.c))
		        let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Badge() }
		        func __safeDI_pinner(safeDIOverrides: Pinner.SafeDIMockConfiguration) -> Pinner {
		            let reader = if let safeDIBuilder = safeDIOverrides.reader { safeDIBuilder(nil) } else { Reader(token: nil) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, reader) } else { Pinner(token: token, reader: reader) }
		        }
		        let pinner: Pinner = __safeDI_pinner(safeDIOverrides: safeDIOverrides.pinner)
		        func __safeDI_keeper(safeDIOverrides: Keeper.SafeDIMockConfiguration) -> Keeper {
		            let token: Token = __safeDI_token(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.token))
		            let reader = if let safeDIBuilder = safeDIOverrides.reader { safeDIBuilder(token) } else { Reader(token: token) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, reader) } else { Keeper(token: token, reader: reader) }
		        }
		        let keeper: Keeper = __safeDI_keeper(safeDIOverrides: safeDIOverrides.keeper)
		        return Root(c: c, pinner: pinner, keeper: keeper)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Badge+SafeDIMock.swift"] ?? "")")
	}

	/// `Mid` builds a `Reader` that receives `token` only if available before the `Token` it declares, which 2.4.5 hands it;
	/// `Pinner`’s required receive of `token` as a `String` pins the label for its `Reader`, beside the cycle `M` → `C` → `M`,
	/// whose `M` `Token` builds while it is being built. Each call passes its own answer, as 2.4.5 builds each.
	@Test
	mutating func mock_passesSiblingsDeclarationAtItsCall_whenWorldHoldsCycleWhoseMemberReadsLabelNilAroundItsCall() async throws {
		let fixture = """
		@Instantiable
		public final class Token: Instantiable {
		    public init(m: M) {
		        self.m = m
		    }
		    @Instantiated public let m: M
		}

		@Instantiable
		public final class M: Instantiable {
		    public init(token: Token?, cBuilder: Instantiator<C>) {
		        self.token = token
		        self.cBuilder = cBuilder
		    }
		    @Received(onlyIfAvailable: true) public let token: Token?
		    @Instantiated public let cBuilder: Instantiator<C>
		}

		@Instantiable
		public final class C: Instantiable {
		    public init(token: Token, m: M) {
		        self.token = token
		        self.m = m
		    }
		    @Instantiated public let token: Token
		    @Instantiated public let m: M
		}

		@Instantiable
		public final class Reader: Instantiable {
		    public init(token: Token?) {
		        self.token = token
		    }
		    @Received(onlyIfAvailable: true) public let token: Token?
		}

		@Instantiable
		public final class Badge: Instantiable {
		    public init() {
		    }
		}

		@Instantiable
		public final class Pinner: Instantiable {
		    public init(token: String, reader: Reader) {
		        self.token = token
		        self.reader = reader
		    }
		    @Received public let token: String
		    @Instantiated public let reader: Reader
		}

		@Instantiable
		public final class Mid: Instantiable {
		    public init(reader: Reader, token: Token) {
		        self.reader = reader
		        self.token = token
		    }
		    @Instantiated public let reader: Reader
		    @Instantiated public let token: Token
		}

		@Instantiable(generateMock: true)
		public final class Root: Instantiable {
		    public init(c: C, pinner: Pinner, mid: Mid) {
		        self.c = c
		        self.pinner = pinner
		        self.mid = mid
		    }
		    @Instantiated public let c: C
		    @Instantiated public let pinner: Pinner
		    @Instantiated public let mid: Mid
		}
		"""
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [fixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map { "\($0.root) \($0.isLaidOutFromNodeRecords)" }.sorted() == ["Root true"])
		#expect(output.mockFiles["Token+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            c: C.SafeDIMockConfiguration = .init(),
		            pinner: Pinner.SafeDIMockConfiguration = .init(),
		            mid: Mid.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                c: c,
		                pinner: pinner,
		                mid: mid
		            )
		        }

		        var c: C.SafeDIMockConfiguration { __safeDI_storage.c }
		        var pinner: Pinner.SafeDIMockConfiguration { __safeDI_storage.pinner }
		        var mid: Mid.SafeDIMockConfiguration { __safeDI_storage.mid }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                c: C.SafeDIMockConfiguration,
		                pinner: Pinner.SafeDIMockConfiguration,
		                mid: Mid.SafeDIMockConfiguration
		            ) {
		                self.c = c
		                self.pinner = pinner
		                self.mid = mid
		            }

		            let c: C.SafeDIMockConfiguration
		            let pinner: Pinner.SafeDIMockConfiguration
		            let mid: Mid.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        token: String,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_c(__safeDI_entered: __safeDI_Entered<C.SafeDIMockConfiguration>) -> C {
		            let token: Token = __safeDI_token(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.token))
		            let m: M = __safeDI_m(token: token, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.m))
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(token, m) } else { C(token: token, m: m) }
		        }
		        func __safeDI_token(__safeDI_entered: __safeDI_Entered<Token.SafeDIMockConfiguration>) -> Token {
		            let m: M = __safeDI_m(token: nil, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.m))
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(m) } else { Token(m: m) }
		        }
		        func __safeDI_m(token: Token?, __safeDI_entered: __safeDI_Entered<M.SafeDIMockConfiguration>) -> M {
		            let cBuilder = Instantiator<C> { __safeDI_c(__safeDI_entered: __safeDI_entered.entering(2, C.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(token, cBuilder) } else { M(token: token, cBuilder: cBuilder) }
		        }
		        let c: C = __safeDI_c(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.c))
		        func __safeDI_pinner(safeDIOverrides: Pinner.SafeDIMockConfiguration) -> Pinner {
		            let reader = if let safeDIBuilder = safeDIOverrides.reader { safeDIBuilder(nil) } else { Reader(token: nil) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, reader) } else { Pinner(token: token, reader: reader) }
		        }
		        let pinner: Pinner = __safeDI_pinner(safeDIOverrides: safeDIOverrides.pinner)
		        func __safeDI_mid(safeDIOverrides: Mid.SafeDIMockConfiguration) -> Mid {
		            let token: Token = __safeDI_token(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.token))
		            let reader = if let safeDIBuilder = safeDIOverrides.reader { safeDIBuilder(token) } else { Reader(token: token) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(reader, token) } else { Mid(reader: reader, token: token) }
		        }
		        let mid: Mid = __safeDI_mid(safeDIOverrides: safeDIOverrides.mid)
		        return Root(c: c, pinner: pinner, mid: mid)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Token+SafeDIMock.swift"] ?? "")")
	}

	/// `Reader`, another module’s public mock, receives `journal` only if available; `Titled`, whose required receive of
	/// `journal` as a `String` pins the label, calls its mock, and so does `Keeper` beneath its own `Journal`. A public mock’s
	/// call is built in each caller’s body, so no call of it is pinned apart: `Titled`’s call passes `nil` and `Keeper`’s its
	/// journal, as 2.4.5 builds each.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesEachCallItsOwnAnswer_whenPublicMockOfAnotherModuleIsCalledBeneathPinAndBeneathDeclaration() async throws {
		let dependentModuleOutput = try await executeSafeDIToolTest(
			swiftFileContent: [
				"""
				@Instantiable
				public final class Journal: Instantiable {
				    public init() {
				    }
				}

				@Instantiable(generateMock: .public)
				public final class Reader: Instantiable {
				    public init(journal: Journal?) {
				        self.journal = journal
				    }
				    @Received(onlyIfAvailable: true) public let journal: Journal?
				}
				""",
			],
			filesToDelete: &filesToDelete,
			moduleMembershipArguments: ["--module-name", "DependentModule", "--package-name", "Example"],
		)
		let fixture = """
			import DependentModule

			@Instantiable
			public final class Titled: Instantiable {
			    public init(journal: String, reader: Reader) {
			        self.journal = journal
			        self.reader = reader
			    }
			    @Received public let journal: String
			    @Instantiated public let reader: Reader
			}

			@Instantiable
			public final class Keeper: Instantiable {
			    public init(journal: Journal, reader: Reader) {
			        self.journal = journal
			        self.reader = reader
			    }
			    @Instantiated public let journal: Journal
			    @Instantiated public let reader: Reader
			}

			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(journal: String, titled: Titled, keeper: Keeper) {
			        self.journal = journal
			        self.titled = titled
			        self.keeper = keeper
			    }
			    @Received public let journal: String
			    @Instantiated public let titled: Titled
			    @Instantiated public let keeper: Keeper
			}
		"""
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [fixture],
				dependentModuleInfoPaths: [dependentModuleOutput.writtenModuleInfoOutputPath],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
				// The verifier compiles one module, and `Reader` is declared in another.
				skipCompileVerification: true,
			)
		}
		#expect(reports.filter(\.isMockRoot).map { "\($0.root) \($0.isLaidOutFromNodeRecords)" }.sorted() == ["Screen true"])
		#expect(output.mockFiles["Titled+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if canImport(DependentModule)
		import DependentModule
		#endif

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            titled: Titled.SafeDIMockConfiguration = .init(),
		            keeper: Keeper.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                titled: titled,
		                keeper: keeper
		            )
		        }

		        var titled: Titled.SafeDIMockConfiguration { __safeDI_storage.titled }
		        var keeper: Keeper.SafeDIMockConfiguration { __safeDI_storage.keeper }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                titled: Titled.SafeDIMockConfiguration,
		                keeper: Keeper.SafeDIMockConfiguration
		            ) {
		                self.titled = titled
		                self.keeper = keeper
		            }

		            let titled: Titled.SafeDIMockConfiguration
		            let keeper: Keeper.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        journal: String,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        func __safeDI_titled(safeDIOverrides: Titled.SafeDIMockConfiguration) -> Titled {
		            let reader = if let safeDIBuilder = safeDIOverrides.reader { safeDIBuilder(nil) } else { Reader(journal: nil) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(journal, reader) } else { Titled(journal: journal, reader: reader) }
		        }
		        let titled: Titled = __safeDI_titled(safeDIOverrides: safeDIOverrides.titled)
		        func __safeDI_keeper(safeDIOverrides: Keeper.SafeDIMockConfiguration) -> Keeper {
		            let journal = if let safeDIBuilder = safeDIOverrides.journal { safeDIBuilder() } else { Journal() }
		            let reader = if let safeDIBuilder = safeDIOverrides.reader { safeDIBuilder(journal) } else { Reader(journal: journal) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(journal, reader) } else { Keeper(journal: journal, reader: reader) }
		        }
		        let keeper: Keeper = __safeDI_keeper(safeDIOverrides: safeDIOverrides.keeper)
		        return Screen(journal: journal, titled: titled, keeper: keeper)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Titled+SafeDIMock.swift"] ?? "")")
	}

	/// `Reader` receives `journal` only if available and builds `W` through `wBuilder`, whose `journal` is a `Journal` that
	/// builds a `Reader` again while it is being built, so that closing call passes `nil`, as 2.4.5’s does. `Titled`, whose
	/// required receive of `journal` as a `String` pins the label, builds a `Reader`, and so does `Keeper` beneath its own
	/// `Journal`. A closing call that passes `nil` is not one the records refuse on a pinned cycle member.
	@Test
	mutating func mock_refusesNothingOnPinnedCycleMember_whenCallClosingCyclePassesNilWhileTheMemberDeclaringItsLabelIsBeingBuilt() async {
		let fixture = """
		@Instantiable
		public final class Journal: Instantiable {
		    public init(reader: Reader) {
		        self.reader = reader
		    }
		    @Instantiated public let reader: Reader
		}

		@Instantiable
		public final class Reader: Instantiable {
		    public init(journal: Journal?, wBuilder: Instantiator<W>) {
		        self.journal = journal
		        self.wBuilder = wBuilder
		    }
		    @Received(onlyIfAvailable: true) public let journal: Journal?
		    @Instantiated public let wBuilder: Instantiator<W>
		}

		@Instantiable
		public final class W: Instantiable {
		    public init(journal: Journal) {
		        self.journal = journal
		    }
		    @Instantiated public let journal: Journal
		}

		@Instantiable
		public final class Titled: Instantiable {
		    public init(journal: String, reader: Reader) {
		        self.journal = journal
		        self.reader = reader
		    }
		    @Received public let journal: String
		    @Instantiated public let reader: Reader
		}

		@Instantiable
		public final class Keeper: Instantiable {
		    public init(journal: Journal, reader: Reader) {
		        self.journal = journal
		        self.reader = reader
		    }
		    @Instantiated public let journal: Journal
		    @Instantiated public let reader: Reader
		}

		@Instantiable(generateMock: true)
		public final class Screen: Instantiable {
		    public init(journal: String, titled: Titled, keeper: Keeper) {
		        self.journal = journal
		        self.titled = titled
		        self.keeper = keeper
		    }
		    @Received public let journal: String
		    @Instantiated public let titled: Titled
		    @Instantiated public let keeper: Keeper
		}
		"""
		do {
			_ = try await executeSafeDIToolTest(swiftFileContent: [fixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		} catch {
			#expect(!"\(error)".contains("onlyIfAvailableAnsweredApart"), "\(error)")
		}
	}

	/// `X` receives `logger` only if available and is built by the mock root `Top`, which receives `logger` as a `String`,
	/// and by `Helper`, which `Top` receives and `mock()` builds, so `Helper`’s call reads `mock()`’s override of `logger`.
	/// `Top`’s receive pins the label at its own call only: that call passes `nil` and `Helper`’s the override, as 2.4.5
	/// builds each, where the records refused the world.
	@Test
	mutating func mock_passesNilAtRootsCallAndOverrideAtOtherCall_whenMockRootsReceiveOfLabelAsAnotherTypePinsOnlyItsOwnCall() async throws {
		let fixture = """
		@Instantiable
		public final class Logger: Instantiable {
		    public init() {
		    }
		}

		@Instantiable
		public final class X: Instantiable {
		    public init(logger: Logger?) {
		        self.logger = logger
		    }
		    @Received(onlyIfAvailable: true) public let logger: Logger?
		}

		@Instantiable
		public final class Helper: Instantiable {
		    public init(x: X) {
		        self.x = x
		    }
		    @Instantiated public let x: X
		}

		@Instantiable(generateMock: true)
		public final class Top: Instantiable {
		    public init(logger: String, helper: Helper, x: X) {
		        self.logger = logger
		        self.helper = helper
		        self.x = x
		    }
		    @Received public let logger: String
		    @Received public let helper: Helper
		    @Instantiated public let x: X
		}
		"""
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [fixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map { "\($0.root) \($0.isLaidOutFromNodeRecords)" }.sorted() == ["Top true"])
		#expect(output.mockFiles["Logger+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Top {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            x: ((Logger?) -> X)? = nil,
		            helper: Helper.SafeDIMockConfiguration = .init(),
		            logger: Logger? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                x: x,
		                helper: helper
		            )
		            self.logger = logger
		        }

		        var x: ((Logger?) -> X)? { __safeDI_storage.x }
		        var helper: Helper.SafeDIMockConfiguration { __safeDI_storage.helper }
		        let logger: Logger?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                x: ((Logger?) -> X)?,
		                helper: Helper.SafeDIMockConfiguration
		            ) {
		                self.x = x
		                self.helper = helper
		            }

		            let x: ((Logger?) -> X)?
		            let helper: Helper.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        logger_String: String,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Top {
		        let logger: Logger? = safeDIOverrides.logger
		        let x = if let safeDIBuilder = safeDIOverrides.x { safeDIBuilder(nil) } else { X(logger: nil) }
		        func __safeDI_helper(safeDIOverrides: Helper.SafeDIMockConfiguration) -> Helper {
		            let x = if let safeDIBuilder = safeDIOverrides.x { safeDIBuilder(logger) } else { X(logger: logger) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(x) } else { Helper(x: x) }
		        }
		        let helper: Helper = __safeDI_helper(safeDIOverrides: safeDIOverrides.helper)
		        return Top(logger: logger_String, helper: helper, x: x)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Logger+SafeDIMock.swift"] ?? "")")
	}

	/// `X` receives `logger` only if available and is built by the mock root `Top`, which receives `logger` as a `String`,
	/// and by `B`, which builds its own `Logger`; `Helper`, which `Top` receives, reads `mock()`’s override of `logger`
	/// itself. No call of `X` reads the override, so `X` binds no name apart its root call could pass `nil` while `B`’s
	/// passes `B`’s logger, and the records refuse the world rather than pass `nil` to `B`’s.
	@Test
	mutating func mock_refusesWorld_whenMockRootPinsOwnCallAndNoOtherCallReadsItsOverride() async {
		let fixture = """
		@Instantiable
		public final class Logger: Instantiable {
		    public init() {
		    }
		}

		@Instantiable
		public final class X: Instantiable {
		    public init(logger: Logger?) {
		        self.logger = logger
		    }
		    @Received(onlyIfAvailable: true) public let logger: Logger?
		}

		@Instantiable
		public final class B: Instantiable {
		    public init(logger: Logger, x: X) {
		        self.logger = logger
		        self.x = x
		    }
		    @Instantiated public let logger: Logger
		    @Instantiated public let x: X
		}

		@Instantiable
		public final class Helper: Instantiable {
		    public init(logger: Logger?) {
		        self.logger = logger
		    }
		    @Received(onlyIfAvailable: true) public let logger: Logger?
		}

		@Instantiable(generateMock: true)
		public final class Top: Instantiable {
		    public init(logger: String, helper: Helper, x: X, b: B) {
		        self.logger = logger
		        self.helper = helper
		        self.x = x
		        self.b = b
		    }
		    @Received public let logger: String
		    @Received public let helper: Helper
		    @Instantiated public let x: X
		    @Instantiated public let b: B
		}
		"""
		await assertThrowsError(diagnostics: { fixtures in
			"""
			\(fixtures["Logger.swift"]):33:1: error: SafeDI cannot yet generate code for `Top`: mock built after records refused (onlyIfAvailableAnsweredApart). Please file an issue with this graph.
			"""
		}) {
			try await executeSafeDIToolTest(swiftFileContent: [fixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
	}

	/// `X` receives `logger` only if available and is built through a `SendableInstantiator` by the mock root `Top`, which
	/// receives `logger` as a `String`, and by `H`, which `Top` receives, so `H`’s builder reads `mock()`’s override of
	/// `logger`. Both builders call one `@Sendable` function, which captures the override rather than taking it, so the
	/// root’s builder cannot pass `nil`, and the records refuse the world rather than pass the override at `Top`’s.
	@Test
	mutating func mock_refusesWorld_whenMockRootPinsOwnCallOfSendableBuilderWhoseOtherCallReadsItsOverride() async {
		let fixture = """
		@Instantiable
		public final class Logger: Instantiable, Sendable {
		    public init() {
		    }
		}

		@Instantiable
		public final class X: Instantiable, Sendable {
		    public init(logger: Logger?) {
		        self.logger = logger
		    }
		    @Received(onlyIfAvailable: true) public let logger: Logger?
		}

		@Instantiable
		public final class H: Instantiable {
		    public init(xBuilder: SendableInstantiator<X>) {
		        self.xBuilder = xBuilder
		    }
		    @Instantiated public let xBuilder: SendableInstantiator<X>
		}

		@Instantiable(generateMock: true)
		public final class Top: Instantiable {
		    public init(holder: H, xBuilder: SendableInstantiator<X>, logger: String) {
		        self.holder = holder
		        self.xBuilder = xBuilder
		        self.logger = logger
		    }
		    @Received public let holder: H
		    @Instantiated public let xBuilder: SendableInstantiator<X>
		    @Received public let logger: String
		}
		"""
		await assertThrowsError(diagnostics: { fixtures in
			"""
			\(fixtures["Logger.swift"]):23:1: error: SafeDI cannot yet generate code for `Top`: mock built after records refused (onlyIfAvailableAnsweredApart). Please file an issue with this graph.
			"""
		}) {
			try await executeSafeDIToolTest(swiftFileContent: [fixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
	}

	/// `M` builds a `Reader`, which receives `token` only if available, on the cycle `M` → `C` → `M`, where `C` builds its
	/// own `Token`; `Pinner`, whose required receive of `token` as a `Badge` pins the label, builds a `Reader`, and so does
	/// `Keeper` beside a `Token` it declares after it. No path enters the cycle beneath the pin, so `M` takes `token` from
	/// each call, as 2.4.5 builds each.
	@Test
	mutating func mock_passesEachCallItsOwnAnswer_whenNoPathEntersCycleMemberHandingPinnedReadOnBeneathThePin() async throws {
		let fixture = """
		@Instantiable
		public final class Badge: Instantiable {
		    public init() {
		    }
		}

		@Instantiable
		public final class Token: Instantiable {
		    public init() {
		    }
		}

		@Instantiable
		public final class Reader: Instantiable {
		    public init(token: Token?) {
		        self.token = token
		    }
		    @Received(onlyIfAvailable: true) public let token: Token?
		}

		@Instantiable
		public final class M: Instantiable {
		    public init(reader: Reader, cBuilder: Instantiator<C>) {
		        self.reader = reader
		        self.cBuilder = cBuilder
		    }
		    @Instantiated public let reader: Reader
		    @Instantiated public let cBuilder: Instantiator<C>
		}

		@Instantiable
		public final class C: Instantiable {
		    public init(token: Token, m: M) {
		        self.token = token
		        self.m = m
		    }
		    @Instantiated public let token: Token
		    @Instantiated public let m: M
		}

		@Instantiable
		public final class Pinner: Instantiable {
		    public init(token: Badge, reader: Reader) {
		        self.token = token
		        self.reader = reader
		    }
		    @Received public let token: Badge
		    @Instantiated public let reader: Reader
		}

		@Instantiable
		public final class Keeper: Instantiable {
		    public init(reader: Reader, token: Token) {
		        self.reader = reader
		        self.token = token
		    }
		    @Instantiated public let reader: Reader
		    @Instantiated public let token: Token
		}

		@Instantiable(generateMock: true)
		public final class Root: Instantiable {
		    public init(cBuilder: Instantiator<C>, pinner: Pinner, keeper: Keeper) {
		        self.cBuilder = cBuilder
		        self.pinner = pinner
		        self.keeper = keeper
		    }
		    @Instantiated public let cBuilder: Instantiator<C>
		    @Instantiated public let pinner: Pinner
		    @Instantiated public let keeper: Keeper
		}
		"""
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [fixture], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map { "\($0.root) \($0.isLaidOutFromNodeRecords)" }.sorted() == ["Root true"])
		#expect(output.mockFiles["Badge+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            cBuilder: C.SafeDIMockConfiguration = .init(),
		            token: (() -> Badge)? = nil,
		            pinner: Pinner.SafeDIMockConfiguration = .init(),
		            keeper: Keeper.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                cBuilder: cBuilder,
		                token: token,
		                pinner: pinner,
		                keeper: keeper
		            )
		        }

		        var cBuilder: C.SafeDIMockConfiguration { __safeDI_storage.cBuilder }
		        var token: (() -> Badge)? { __safeDI_storage.token }
		        var pinner: Pinner.SafeDIMockConfiguration { __safeDI_storage.pinner }
		        var keeper: Keeper.SafeDIMockConfiguration { __safeDI_storage.keeper }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                cBuilder: C.SafeDIMockConfiguration,
		                token: (() -> Badge)?,
		                pinner: Pinner.SafeDIMockConfiguration,
		                keeper: Keeper.SafeDIMockConfiguration
		            ) {
		                self.cBuilder = cBuilder
		                self.token = token
		                self.pinner = pinner
		                self.keeper = keeper
		            }

		            let cBuilder: C.SafeDIMockConfiguration
		            let token: (() -> Badge)?
		            let pinner: Pinner.SafeDIMockConfiguration
		            let keeper: Keeper.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_cBuilder(__safeDI_entered: __safeDI_Entered<C.SafeDIMockConfiguration>) -> C {
		            let token = if let safeDIBuilder = __safeDI_entered.configuration.token { safeDIBuilder() } else { Token() }
		            let m: M = __safeDI_m(token: token, __safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.m))
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(token, m) } else { C(token: token, m: m) }
		        }
		        func __safeDI_m(token: Token?, __safeDI_entered: __safeDI_Entered<M.SafeDIMockConfiguration>) -> M {
		            let reader = if let safeDIBuilder = __safeDI_entered.configuration.reader { safeDIBuilder(token) } else { Reader(token: token) }
		            let cBuilder = Instantiator<C> { __safeDI_cBuilder(__safeDI_entered: __safeDI_entered.entering(0, C.SafeDIMockConfiguration())) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(reader, cBuilder) } else { M(reader: reader, cBuilder: cBuilder) }
		        }
		        let cBuilder = Instantiator<C> { __safeDI_cBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.cBuilder)) }
		        let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Badge() }
		        func __safeDI_pinner(safeDIOverrides: Pinner.SafeDIMockConfiguration) -> Pinner {
		            let reader = if let safeDIBuilder = safeDIOverrides.reader { safeDIBuilder(nil) } else { Reader(token: nil) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, reader) } else { Pinner(token: token, reader: reader) }
		        }
		        let pinner: Pinner = __safeDI_pinner(safeDIOverrides: safeDIOverrides.pinner)
		        func __safeDI_keeper(safeDIOverrides: Keeper.SafeDIMockConfiguration) -> Keeper {
		            let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Token() }
		            let reader = if let safeDIBuilder = safeDIOverrides.reader { safeDIBuilder(token) } else { Reader(token: token) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(reader, token) } else { Keeper(reader: reader, token: token) }
		        }
		        let keeper: Keeper = __safeDI_keeper(safeDIOverrides: safeDIOverrides.keeper)
		        return Root(cBuilder: cBuilder, pinner: pinner, keeper: keeper)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Badge+SafeDIMock.swift"] ?? "")")
	}

	/// What `body` returns with every internal mock root node records accept laid out from them, and the report of each
	/// root of the run.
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
		return (output, reports)
	}
}

/// A fixture whose mock root’s calls answer a receive only if available apart.
struct OnlyIfAvailableApartShape: Sendable, CustomTestStringConvertible {
	let name: String
	let mockRoot: String
	/// The call of the mock root’s `mock()`, where it takes a parameter.
	var mockCall: String?
	/// Values the mock builds only when a builder it returns is called, such as a cycle’s second lap.
	var laterProbes: [String] = []
	let files: [String: String]

	var testDescription: String {
		name
	}
}
