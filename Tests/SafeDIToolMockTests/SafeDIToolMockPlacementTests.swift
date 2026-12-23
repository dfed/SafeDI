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

/// Where a generated mock function stands: in a type's own extension, shared by every mock that builds the type there, or
/// nested in one mock. A function shared where it can't be called stops an app from compiling, and one nested in every
/// mock makes the generated code grow. Each test generates one module, compiles the output, and compares every generated
/// file in full.
struct SafeDIToolMockPlacementTests: ~Copyable {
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

	/// `Panel` has its own mock and `mockAttributes: "@MainActor"`, and `Inbox` and `Outbox`, which spell the same
	/// text, build it beneath a child: one function in `Panel`'s own extension spelling `@MainActor`, called by both
	/// mocks.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_sharesOneFunctionInTypesOwnExtensionSpellingItsAttributes_whenTwoMocksWithEqualAttributeTextBuildMockedType() async throws {
		let output = try await generate(Self.ownMockEqualTextFixture)
		#expect(output.generatedFiles == Self.ownMockEqualTextExpected)
	}

	/// As above with a third mock, `Sidebar`, that spells `@MainActor @available(…)`: `Sidebar` nests `Panel`'s
	/// function, and `Inbox` and `Outbox` still call the shared one.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_nestsFunctionOnlyInMockSpellingOtherText_whenThirdMockSpellsOtherAttributeText() async throws {
		let output = try await generate(Self.callerOtherTextFixture)
		#expect(output.generatedFiles == Self.callerOtherTextExpected)
	}

	/// `Panel` is main-actor by its declaration and spells no attribute text, as do `Inbox` and `Outbox`; `Sidebar`
	/// spells `@MainActor`. The texts are compared as text, so `Sidebar` nests `Panel`'s function and the two mocks
	/// that spell none call the shared one.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_nestsFunctionInMockSpellingText_whenMockedTypeIsMainActorByDeclarationAndSpellsNone() async throws {
		let output = try await generate(Self.emptyTextsMainActorByDeclarationFixture)
		#expect(output.generatedFiles == Self.emptyTextsMainActorByDeclarationExpected)
	}

	/// `Panel` is main-actor by its declaration with a construction spelled `nonisolated`: each mock nests its
	/// function.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_nestsFunction_whenMockedTypesConstructionIsSpelledNonisolated() async throws {
		let output = try await generate(Self.nonisolatedConstructionFixture)
		#expect(output.generatedFiles == Self.nonisolatedConstructionExpected)
	}

	/// `Panel`'s mock is public, so a mock that builds it nests its function.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_nestsFunction_whenTypesMockIsPublic() async throws {
		let output = try await generate(Self.publicMockFixture)
		#expect(output.generatedFiles == Self.publicMockExpected)
	}

	/// `Panel` has a hand-written mock method and no generated mock: each mock nests the function that calls it.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_nestsFunction_whenTypeHasHandWrittenMockMethod() async throws {
		let output = try await generate(Self.handWrittenMockFixture)
		#expect(output.generatedFiles == Self.handWrittenMockExpected)
	}

	/// `Panel` has no mock and is declared by an `@Instantiable` extension: each mock nests its function.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_nestsFunction_whenTypeWithoutMockIsDeclaredByExtension() async throws {
		let output = try await generate(Self.declaredByExtensionFixture)
		#expect(output.generatedFiles == Self.declaredByExtensionExpected)
	}

	/// `Frame` builds `Panel` once erased to `any Titled` and once as `Panel`.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_sharesOnlyUnerasedPlace_whenPropertyIsDeclaredAsProtocolAndSameTypeIsBuiltUnerasedBeside() async throws {
		let output = try await generate(Self.erasedAndUnerasedFixture)
		#expect(output.generatedFiles == Self.erasedAndUnerasedExpected)
	}

	/// `Panel` takes nothing and has nothing to configure: no shared function, each mock builds it in place.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_writesNoSharedFunction_whenTypeHasNothingToConfigure() async throws {
		let output = try await generate(Self.nothingToConfigureFixture)
		#expect(output.generatedFiles == Self.nothingToConfigureExpected)
	}

	/// A module with one mock shares nothing.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_sharesNothing_whenModuleHasOneMock() async throws {
		let output = try await generate(Self.oneMockFixture)
		#expect(output.generatedFiles == Self.oneMockExpected)
	}

	/// `Inbox` builds `Panel` itself, `Outbox` and `Sidebar` beneath `Frame`: `Inbox` keeps its own child nested, the
	/// other two call the shared function.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_keepsRootsOwnChildInItsMock_whenOtherMocksBuildSameTypeBeneathChild() async throws {
		let output = try await generate(Self.rootsOwnChildFixture)
		#expect(output.generatedFiles == Self.rootsOwnChildExpected)
	}

	/// `Detail`, on no actor and without a mock, builds the main-actor `Light`. `Inbox` builds `Detail` itself and
	/// again beneath `Frame`, and nests it at both places: shared in its own extension it does not compile.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_nestsTypeWithoutMockOnNoActorBuildingMainActorType_whenMockBuildsItItselfAndAgainBeneathChild() async throws {
		let output = try await generate(Self.rootsOwnChildBuiltAgainFixture)
		#expect(output.generatedFiles == Self.rootsOwnChildBuiltAgainExpected)
	}

	/// Types without a mock in a plain tree with distinct labels beneath two mocks: shared in their own extensions; the
	/// roots' own children stay in each mock.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_sharesFunctionsOfTypesWithoutMock_whenTwoMocksBuildPlainTreeWithDistinctLabels() async throws {
		let output = try await generate(Self.withoutMockLifelikeFixture)
		#expect(output.generatedFiles == Self.withoutMockLifelikeExpected)
	}

	/// A loop of builders judged by labels: `Detail`, built by `Frame`'s `detailBuilder`, receives `rowBuilder`, the
	/// label of `Frame`'s other builder. `Frame`, `Detail` and `Hall`, which reaches them, stay nested; `Row` and
	/// `Gauge` beneath are shared.
	@Test(arguments: PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_nestsTypesWithoutMock_whenBuilderSubtreeReceivesLabelOfSiblingBuilder(propertyOrder: PropertyOrder) async throws {
		let output = try await generate(propertyOrder == .declared ? Self.markBuilderLoopNestedFixture : Self.markBuilderLoopNestedReversedFixture)
		#expect(output.generatedFiles == (propertyOrder == .declared ? Self.markBuilderLoopNestedExpected : Self.markBuilderLoopNestedReversedExpected))
	}

	/// The same module with `Detail` receiving nothing: `Hall`, `Frame`, `Detail`, `Row` and `Gauge` are shared.
	@Test(arguments: PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_sharesTypesWithoutMock_whenNoBuilderSubtreeReceivesLabelOfSiblingBuilder(propertyOrder: PropertyOrder) async throws {
		let output = try await generate(propertyOrder == .declared ? Self.markBuilderLoopSharedFixture : Self.markBuilderLoopSharedReversedFixture)
		#expect(output.generatedFiles == (propertyOrder == .declared ? Self.markBuilderLoopSharedExpected : Self.markBuilderLoopSharedReversedExpected))
	}

	/// `Frame` builds `gauge: Gauge` and `Detail` beneath it `gauge: LazilyInstantiated<Gauge>`: nothing is shared.
	@Test(arguments: PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_nestsTypesWithoutMock_whenOneLabelIsBuiltAsValueAndAsLazyWrapper(propertyOrder: PropertyOrder) async throws {
		let output = try await generate(propertyOrder == .declared ? Self.markTwoFormsNestedFixture : Self.markTwoFormsNestedReversedFixture)
		#expect(output.generatedFiles == (propertyOrder == .declared ? Self.markTwoFormsNestedExpected : Self.markTwoFormsNestedReversedExpected))
	}

	/// The same module with the wrapper labeled `lazyGauge`: `Hall`, `Frame` and `Detail` are shared.
	@Test(arguments: PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_sharesTypesWithoutMock_whenValueAndLazyWrapperHaveDistinctLabels(propertyOrder: PropertyOrder) async throws {
		let output = try await generate(propertyOrder == .declared ? Self.markTwoFormsSharedFixture : Self.markTwoFormsSharedReversedFixture)
		#expect(output.generatedFiles == (propertyOrder == .declared ? Self.markTwoFormsSharedExpected : Self.markTwoFormsSharedReversedExpected))
	}

	/// `Detail` receives `token: Token?` only if available, and `Badge`, in another mock's tree, requires `token:
	/// Token`. `Detail`, `Frame` and `Hall` stay nested; `Gauge` is shared.
	@Test(arguments: PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_nestsTypesWithoutMock_whenOnlyIfAvailableLabelIsRequiredElsewhereInModule(propertyOrder: PropertyOrder) async throws {
		let output = try await generate(propertyOrder == .declared ? Self.markOnlyIfAvailableNestedFixture : Self.markOnlyIfAvailableNestedReversedFixture)
		#expect(output.generatedFiles == (propertyOrder == .declared ? Self.markOnlyIfAvailableNestedExpected : Self.markOnlyIfAvailableNestedReversedExpected))
	}

	/// The same module with `Badge` receiving `token` only if available too: `Hall`, `Frame`, `Detail` and `Gauge` are
	/// shared.
	@Test(arguments: PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_sharesTypesWithoutMock_whenNoTypeRequiresOnlyIfAvailableLabel(propertyOrder: PropertyOrder) async throws {
		let output = try await generate(propertyOrder == .declared ? Self.markOnlyIfAvailableSharedFixture : Self.markOnlyIfAvailableSharedReversedFixture)
		#expect(output.generatedFiles == (propertyOrder == .declared ? Self.markOnlyIfAvailableSharedExpected : Self.markOnlyIfAvailableSharedReversedExpected))
	}

	/// `Detail` builds `Instantiator<Frame>`. Nothing on or beneath the cycle is shared, and nothing above it.
	@Test(arguments: PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_nestsTypesWithoutMock_whenTheyAreOnOrBeneathCycle(propertyOrder: PropertyOrder) async throws {
		let output = try await generate(propertyOrder == .declared ? Self.markCycleNestedFixture : Self.markCycleNestedReversedFixture)
		#expect(output.generatedFiles == (propertyOrder == .declared ? Self.markCycleNestedExpected : Self.markCycleNestedReversedExpected))
	}

	/// The same module with `Detail` building `Instantiator<Gauge>` instead: `Hall`, `Frame` and `Detail` are shared.
	@Test(arguments: PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_sharesTypesWithoutMock_whenBuilderClosesNoCycle(propertyOrder: PropertyOrder) async throws {
		let output = try await generate(propertyOrder == .declared ? Self.markCycleSharedFixture : Self.markCycleSharedReversedFixture)
		#expect(output.generatedFiles == (propertyOrder == .declared ? Self.markCycleSharedExpected : Self.markCycleSharedReversedExpected))
	}

	/// `Badge` requires `token: Ticket` where `Detail` receives `token: Token?` only if available. The label alone decides, so
	/// `Detail`, `Frame` and `Hall` stay nested.
	@Test(arguments: PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_nestsTypesWithoutMock_whenOnlyIfAvailableLabelIsRequiredElsewhereWithOtherType(propertyOrder: PropertyOrder) async throws {
		let output = try await generate(propertyOrder == .declared ? Self.sameNameOtherTypeFixture : Self.sameNameOtherTypeReversedFixture)
		#expect(output.generatedFiles == (propertyOrder == .declared ? Self.sameNameOtherTypeExpected : Self.sameNameOtherTypeReversedExpected))
	}

	/// The module whose `Detail` receives `token` only if available, with `token` and `Token` renamed `pass` and `Pass`
	/// throughout: the same placement, `Gauge` shared and the rest nested.
	@Test(arguments: PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_placesFunctionsAsBefore_whenModuleIsRenamedThroughout(propertyOrder: PropertyOrder) async throws {
		let output = try await generate(propertyOrder == .declared ? Self.renamedThroughoutFixture : Self.renamedThroughoutReversedFixture)
		#expect(output.generatedFiles == (propertyOrder == .declared ? Self.renamedThroughoutExpected : Self.renamedThroughoutReversedExpected))
	}

	/// `Detail`, on no actor and without a mock, builds the main-actor `Light`, beneath mocks that are main-actor by
	/// declaration and spell no text. It receives `token` only if available, and another type requires a `token`, so it stays
	/// nested: shared in its own extension it would not compile (call to main actor-isolated static method in a synchronous
	/// nonisolated context, Swift 6.2.3).
	@Test(arguments: PropertyOrder.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_nestsTypeWithoutMockOnNoActorBuildingMainActorType_whenTableJudgesLabelBySpelledName(propertyOrder: PropertyOrder) async throws {
		let output = try await generate(propertyOrder == .declared ? Self.noActorBuildsMainActorFixture : Self.noActorBuildsMainActorReversedFixture)
		#expect(output.generatedFiles == (propertyOrder == .declared ? Self.noActorBuildsMainActorExpected : Self.noActorBuildsMainActorReversedExpected))
	}

	/// `Detail`, the leaf of `Hall` → `Frame` → `Detail`, instantiates `Token`, which no `@Instantiable` type fulfills, so
	/// each mock takes `token`: `Detail`, `Frame` and `Hall` stay nested, and `Gauge`, beside `Detail` with its own mock, is
	/// shared.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_nestsChainUpToPropertyNothingFulfillsAndSharesRest_whenLeafInstantiatesTypeNoInstantiableFulfills() async throws {
		let output = try await generate(Self.propertyNothingFulfillsFixture)
		#expect(output.generatedFiles == Self.propertyNothingFulfillsExpected)
	}

	/// `Detail`, the leaf of the chain, receives `gauge` renamed `meter`: `Detail`, `Frame` and `Hall` stay nested, and
	/// `Gauge`, with its own mock, is shared.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_nestsChainUpToRenameAndSharesRest_whenLeafReceivesRenamedProperty() async throws {
		let output = try await generate(Self.callsRenameFixture)
		#expect(output.generatedFiles == Self.callsRenameExpected)
	}

	/// `Feature`, with its own mock and built by an `Instantiator`, builds `Client`, declared by an extension with an
	/// autoclosure default: `Feature` is shared in its own extension, and `Client` is nested in it.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_sharesMockedTypeAndCompiles_whenItBuildsTypeWithAutoclosureDefaultDeclaredByExtension() async throws {
		let output = try await generate(Self.rowWithoutRecordFixture)
		#expect(output.generatedFiles == Self.rowWithoutRecordExpected)
	}

	/// `Panel` and its mock are in module `Feature`; `Mid`'s two mocks build it beneath `Frame`. `Mid`'s run does not
	/// write in `Feature`'s extension, so each mock nests `Panel`'s function. Both modules compile.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_nestsFunction_whenTypesMockIsWrittenByAnotherModule() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: [
				ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [Self.mockWrittenElsewhereFeatureFixture]),
				ModuleFixture(name: "Mid", packageName: "Other", swiftFileContent: [Self.mockWrittenElsewhereMidFixture], dependencies: ["Feature"]),
			],
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)
		#expect(try #require(output.modules["Mid"]).generatedFiles == Self.mockWrittenElsewhereExpected)
	}

	// MARK: Private

	enum PropertyOrder: CaseIterable, CustomTestStringConvertible {
		case declared
		case reversed

		var testDescription: String {
			switch self {
			case .declared: "declared"
			case .reversed: "reversed"
			}
		}
	}

	private var filesToDelete: [URL]

	private mutating func generate(_ fixture: String, verificationCompilerSettings: VerificationCompilerSettings = VerificationCompilerSettings()) async throws -> TestOutput {
		try await executeSafeDIToolTest(
			swiftFileContent: [],
			swiftFileContentByFilePath: ["Types.swift": fixture],
			buildSwiftOutputDirectory: true,
			filesToDelete: &filesToDelete,
			verificationCompilerSettings: verificationCompilerSettings,
		)
	}

	private static let ownMockEqualTextFixture = #"""
	@MainActor
	@Instantiable(mockAttributes: "@MainActor", generateMock: true)
	public final class Inbox: Instantiable {
	    public init(frame: Frame) { self.frame = frame }
	    @Instantiated let frame: Frame
	}

	@MainActor
	@Instantiable(mockAttributes: "@MainActor", generateMock: true)
	public final class Outbox: Instantiable {
	    public init(frame: Frame) { self.frame = frame }
	    @Instantiated let frame: Frame
	}

	@MainActor
	@Instantiable
	public final class Frame: Instantiable {
	    public init(panel: Panel) { self.panel = panel }
	    @Instantiated let panel: Panel
	}

	@MainActor
	@Instantiable(mockAttributes: "@MainActor", generateMock: true)
	public final class Panel: Instantiable {
	    public init(title: String = "panel") { self.title = title }
	    let title: String
	}

	"""#

	private static let ownMockEqualTextExpected: [String: String] = [
		"SafeDIMockConfiguration.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Frame {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            panel: Panel.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Panel) -> Frame)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                panel: panel,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var panel: Panel.SafeDIMockConfiguration { __safeDI_storage.panel }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Panel) -> Frame)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                panel: Panel.SafeDIMockConfiguration,
		                safeDIBuilder: ((Panel) -> Frame)?
		            ) {
		                self.panel = panel
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let panel: Panel.SafeDIMockConfiguration
		            let safeDIBuilder: ((Panel) -> Frame)?
		        }
		    }
		}
		#endif

		"""#,
		"Types+SafeDIMock.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Inbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            frame: Frame.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                frame: frame
		            )
		        }

		        var frame: Frame.SafeDIMockConfiguration { __safeDI_storage.frame }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                frame: Frame.SafeDIMockConfiguration
		            ) {
		                self.frame = frame
		            }

		            let frame: Frame.SafeDIMockConfiguration
		        }
		    }

		    @MainActor static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Inbox {
		        func __safeDI_frame(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		            let panel: Panel = Panel.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.panel)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(panel) } else { Frame(panel: panel) }
		        }
		        let frame: Frame = __safeDI_frame(safeDIOverrides: safeDIOverrides.frame)
		        return Inbox(frame: frame)
		    }
		}
		#endif

		#if DEBUG
		extension Outbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            frame: Frame.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                frame: frame
		            )
		        }

		        var frame: Frame.SafeDIMockConfiguration { __safeDI_storage.frame }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                frame: Frame.SafeDIMockConfiguration
		            ) {
		                self.frame = frame
		            }

		            let frame: Frame.SafeDIMockConfiguration
		        }
		    }

		    @MainActor static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Outbox {
		        func __safeDI_frame(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		            let panel: Panel = Panel.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.panel)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(panel) } else { Frame(panel: panel) }
		        }
		        let frame: Frame = __safeDI_frame(safeDIOverrides: safeDIOverrides.frame)
		        return Outbox(frame: frame)
		    }
		}
		#endif

		#if DEBUG
		extension Panel {
		    @MainActor static func mock(
		        title: String = "panel"
		    ) -> Panel {
		        return Panel(title: title)
		    }
		}
		#endif

		#if DEBUG
		extension Panel {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            title: String = "panel",
		            _ safeDIBuilder: (@MainActor (String) -> Panel)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                title: title,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var title: String { __safeDI_storage.title }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@MainActor (String) -> Panel)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                title: String,
		                safeDIBuilder: (@MainActor (String) -> Panel)?
		            ) {
		                self.title = title
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let title: String
		            let safeDIBuilder: (@MainActor (String) -> Panel)?
		        }
		    }
		}
		#endif

		#if DEBUG
		extension Panel {
		    @MainActor static func __safeDI_mockBuilder(safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
		        if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.title) } else { Panel(title: safeDIOverrides.title) }
		    }
		}
		#endif
		"""#,
	]

	private static let callerOtherTextFixture = #"""
	@MainActor
	@Instantiable(mockAttributes: "@MainActor", generateMock: true)
	public final class Inbox: Instantiable {
	    public init(frame: Frame) { self.frame = frame }
	    @Instantiated let frame: Frame
	}

	@MainActor
	@Instantiable(mockAttributes: "@MainActor", generateMock: true)
	public final class Outbox: Instantiable {
	    public init(frame: Frame) { self.frame = frame }
	    @Instantiated let frame: Frame
	}

	@MainActor
	@Instantiable(mockAttributes: "@MainActor @available(iOS 17, macOS 14, *)", generateMock: true)
	public final class Sidebar: Instantiable {
	    public init(frame: Frame) { self.frame = frame }
	    @Instantiated let frame: Frame
	}

	@MainActor
	@Instantiable
	public final class Frame: Instantiable {
	    public init(panel: Panel) { self.panel = panel }
	    @Instantiated let panel: Panel
	}

	@MainActor
	@Instantiable(mockAttributes: "@MainActor", generateMock: true)
	public final class Panel: Instantiable {
	    public init(title: String = "panel") { self.title = title }
	    let title: String
	}

	"""#

	private static let callerOtherTextExpected: [String: String] = [
		"SafeDIMockConfiguration.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Frame {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            panel: Panel.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Panel) -> Frame)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                panel: panel,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var panel: Panel.SafeDIMockConfiguration { __safeDI_storage.panel }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Panel) -> Frame)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                panel: Panel.SafeDIMockConfiguration,
		                safeDIBuilder: ((Panel) -> Frame)?
		            ) {
		                self.panel = panel
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let panel: Panel.SafeDIMockConfiguration
		            let safeDIBuilder: ((Panel) -> Frame)?
		        }
		    }
		}
		#endif

		"""#,
		"Types+SafeDIMock.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Inbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            frame: Frame.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                frame: frame
		            )
		        }

		        var frame: Frame.SafeDIMockConfiguration { __safeDI_storage.frame }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                frame: Frame.SafeDIMockConfiguration
		            ) {
		                self.frame = frame
		            }

		            let frame: Frame.SafeDIMockConfiguration
		        }
		    }

		    @MainActor static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Inbox {
		        func __safeDI_frame(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		            let panel: Panel = Panel.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.panel)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(panel) } else { Frame(panel: panel) }
		        }
		        let frame: Frame = __safeDI_frame(safeDIOverrides: safeDIOverrides.frame)
		        return Inbox(frame: frame)
		    }
		}
		#endif

		#if DEBUG
		extension Outbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            frame: Frame.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                frame: frame
		            )
		        }

		        var frame: Frame.SafeDIMockConfiguration { __safeDI_storage.frame }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                frame: Frame.SafeDIMockConfiguration
		            ) {
		                self.frame = frame
		            }

		            let frame: Frame.SafeDIMockConfiguration
		        }
		    }

		    @MainActor static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Outbox {
		        func __safeDI_frame(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		            let panel: Panel = Panel.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.panel)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(panel) } else { Frame(panel: panel) }
		        }
		        let frame: Frame = __safeDI_frame(safeDIOverrides: safeDIOverrides.frame)
		        return Outbox(frame: frame)
		    }
		}
		#endif

		#if DEBUG
		extension Panel {
		    @MainActor static func mock(
		        title: String = "panel"
		    ) -> Panel {
		        return Panel(title: title)
		    }
		}
		#endif

		#if DEBUG
		extension Panel {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            title: String = "panel",
		            _ safeDIBuilder: (@MainActor (String) -> Panel)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                title: title,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var title: String { __safeDI_storage.title }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: (@MainActor (String) -> Panel)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                title: String,
		                safeDIBuilder: (@MainActor (String) -> Panel)?
		            ) {
		                self.title = title
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let title: String
		            let safeDIBuilder: (@MainActor (String) -> Panel)?
		        }
		    }
		}
		#endif

		#if DEBUG
		extension Panel {
		    @MainActor static func __safeDI_mockBuilder(safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
		        if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.title) } else { Panel(title: safeDIOverrides.title) }
		    }
		}
		#endif

		#if DEBUG
		extension Sidebar {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            frame: Frame.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                frame: frame
		            )
		        }

		        var frame: Frame.SafeDIMockConfiguration { __safeDI_storage.frame }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                frame: Frame.SafeDIMockConfiguration
		            ) {
		                self.frame = frame
		            }

		            let frame: Frame.SafeDIMockConfiguration
		        }
		    }

		    @MainActor @available(iOS 17, macOS 14, *) static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Sidebar {
		        func __safeDI_panel(safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.title) } else { Panel(title: safeDIOverrides.title) }
		        }
		        func __safeDI_frame(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		            let panel: Panel = __safeDI_panel(safeDIOverrides: safeDIOverrides.panel)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(panel) } else { Frame(panel: panel) }
		        }
		        let frame: Frame = __safeDI_frame(safeDIOverrides: safeDIOverrides.frame)
		        return Sidebar(frame: frame)
		    }
		}
		#endif
		"""#,
	]

	private static let emptyTextsMainActorByDeclarationFixture = #"""
	@MainActor
	@Instantiable(generateMock: true)
	public final class Inbox: Instantiable {
	    public init(frame: Frame) { self.frame = frame }
	    @Instantiated let frame: Frame
	}

	@MainActor
	@Instantiable(generateMock: true)
	public final class Outbox: Instantiable {
	    public init(frame: Frame) { self.frame = frame }
	    @Instantiated let frame: Frame
	}

	@MainActor
	@Instantiable(mockAttributes: "@MainActor", generateMock: true)
	public final class Sidebar: Instantiable {
	    public init(frame: Frame) { self.frame = frame }
	    @Instantiated let frame: Frame
	}

	@MainActor
	@Instantiable
	public final class Frame: Instantiable {
	    public init(panel: Panel) { self.panel = panel }
	    @Instantiated let panel: Panel
	}

	@MainActor
	@Instantiable(generateMock: true)
	public final class Panel: Instantiable {
	    public init(title: String = "panel") { self.title = title }
	    let title: String
	}

	"""#

	private static let emptyTextsMainActorByDeclarationExpected: [String: String] = [
		"SafeDIMockConfiguration.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Frame {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            panel: Panel.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Panel) -> Frame)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                panel: panel,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var panel: Panel.SafeDIMockConfiguration { __safeDI_storage.panel }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Panel) -> Frame)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                panel: Panel.SafeDIMockConfiguration,
		                safeDIBuilder: ((Panel) -> Frame)?
		            ) {
		                self.panel = panel
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let panel: Panel.SafeDIMockConfiguration
		            let safeDIBuilder: ((Panel) -> Frame)?
		        }
		    }
		}
		#endif

		"""#,
		"Types+SafeDIMock.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Inbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            frame: Frame.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                frame: frame
		            )
		        }

		        var frame: Frame.SafeDIMockConfiguration { __safeDI_storage.frame }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                frame: Frame.SafeDIMockConfiguration
		            ) {
		                self.frame = frame
		            }

		            let frame: Frame.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Inbox {
		        func __safeDI_frame(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		            let panel: Panel = Panel.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.panel)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(panel) } else { Frame(panel: panel) }
		        }
		        let frame: Frame = __safeDI_frame(safeDIOverrides: safeDIOverrides.frame)
		        return Inbox(frame: frame)
		    }
		}
		#endif

		#if DEBUG
		extension Outbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            frame: Frame.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                frame: frame
		            )
		        }

		        var frame: Frame.SafeDIMockConfiguration { __safeDI_storage.frame }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                frame: Frame.SafeDIMockConfiguration
		            ) {
		                self.frame = frame
		            }

		            let frame: Frame.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Outbox {
		        func __safeDI_frame(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		            let panel: Panel = Panel.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.panel)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(panel) } else { Frame(panel: panel) }
		        }
		        let frame: Frame = __safeDI_frame(safeDIOverrides: safeDIOverrides.frame)
		        return Outbox(frame: frame)
		    }
		}
		#endif

		#if DEBUG
		extension Panel {
		    static func mock(
		        title: String = "panel"
		    ) -> Panel {
		        return Panel(title: title)
		    }
		}
		#endif

		#if DEBUG
		extension Panel {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            title: String = "panel",
		            _ safeDIBuilder: ((String) -> Panel)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                title: title,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var title: String { __safeDI_storage.title }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((String) -> Panel)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                title: String,
		                safeDIBuilder: ((String) -> Panel)?
		            ) {
		                self.title = title
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let title: String
		            let safeDIBuilder: ((String) -> Panel)?
		        }
		    }
		}
		#endif

		#if DEBUG
		extension Panel {
		    static func __safeDI_mockBuilder(safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
		        if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.title) } else { Panel(title: safeDIOverrides.title) }
		    }
		}
		#endif

		#if DEBUG
		extension Sidebar {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            frame: Frame.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                frame: frame
		            )
		        }

		        var frame: Frame.SafeDIMockConfiguration { __safeDI_storage.frame }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                frame: Frame.SafeDIMockConfiguration
		            ) {
		                self.frame = frame
		            }

		            let frame: Frame.SafeDIMockConfiguration
		        }
		    }

		    @MainActor static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Sidebar {
		        func __safeDI_panel(safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.title) } else { Panel(title: safeDIOverrides.title) }
		        }
		        func __safeDI_frame(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		            let panel: Panel = __safeDI_panel(safeDIOverrides: safeDIOverrides.panel)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(panel) } else { Frame(panel: panel) }
		        }
		        let frame: Frame = __safeDI_frame(safeDIOverrides: safeDIOverrides.frame)
		        return Sidebar(frame: frame)
		    }
		}
		#endif
		"""#,
	]

	private static let nonisolatedConstructionFixture = #"""
	@Instantiable(generateMock: true)
	public final class Inbox: Instantiable {
	    public init(frame: Frame) { self.frame = frame }
	    @Instantiated let frame: Frame
	}

	@Instantiable(generateMock: true)
	public final class Outbox: Instantiable {
	    public init(frame: Frame) { self.frame = frame }
	    @Instantiated let frame: Frame
	}

	@Instantiable
	public final class Frame: Instantiable {
	    public init(panel: Panel) { self.panel = panel }
	    @Instantiated let panel: Panel
	}

	@MainActor
	@Instantiable(generateMock: true)
	public final class Panel: Instantiable {
	    nonisolated public init(title: String = "panel") { self.title = title }
	    let title: String
	}

	"""#

	private static let nonisolatedConstructionExpected: [String: String] = [
		"SafeDIMockConfiguration.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Frame {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            panel: Panel.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Panel) -> Frame)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                panel: panel,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var panel: Panel.SafeDIMockConfiguration { __safeDI_storage.panel }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Panel) -> Frame)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                panel: Panel.SafeDIMockConfiguration,
		                safeDIBuilder: ((Panel) -> Frame)?
		            ) {
		                self.panel = panel
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let panel: Panel.SafeDIMockConfiguration
		            let safeDIBuilder: ((Panel) -> Frame)?
		        }
		    }
		}
		#endif

		"""#,
		"Types+SafeDIMock.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Inbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            frame: Frame.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                frame: frame
		            )
		        }

		        var frame: Frame.SafeDIMockConfiguration { __safeDI_storage.frame }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                frame: Frame.SafeDIMockConfiguration
		            ) {
		                self.frame = frame
		            }

		            let frame: Frame.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Inbox {
		        func __safeDI_panel(safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.title) } else { Panel(title: safeDIOverrides.title) }
		        }
		        func __safeDI_frame(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		            let panel: Panel = __safeDI_panel(safeDIOverrides: safeDIOverrides.panel)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(panel) } else { Frame(panel: panel) }
		        }
		        let frame: Frame = __safeDI_frame(safeDIOverrides: safeDIOverrides.frame)
		        return Inbox(frame: frame)
		    }
		}
		#endif

		#if DEBUG
		extension Outbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            frame: Frame.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                frame: frame
		            )
		        }

		        var frame: Frame.SafeDIMockConfiguration { __safeDI_storage.frame }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                frame: Frame.SafeDIMockConfiguration
		            ) {
		                self.frame = frame
		            }

		            let frame: Frame.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Outbox {
		        func __safeDI_panel(safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.title) } else { Panel(title: safeDIOverrides.title) }
		        }
		        func __safeDI_frame(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		            let panel: Panel = __safeDI_panel(safeDIOverrides: safeDIOverrides.panel)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(panel) } else { Frame(panel: panel) }
		        }
		        let frame: Frame = __safeDI_frame(safeDIOverrides: safeDIOverrides.frame)
		        return Outbox(frame: frame)
		    }
		}
		#endif

		#if DEBUG
		extension Panel {
		    static func mock(
		        title: String = "panel"
		    ) -> Panel {
		        return Panel(title: title)
		    }
		}
		#endif

		#if DEBUG
		extension Panel {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            title: String = "panel",
		            _ safeDIBuilder: ((String) -> Panel)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                title: title,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var title: String { __safeDI_storage.title }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((String) -> Panel)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                title: String,
		                safeDIBuilder: ((String) -> Panel)?
		            ) {
		                self.title = title
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let title: String
		            let safeDIBuilder: ((String) -> Panel)?
		        }
		    }
		}
		#endif
		"""#,
	]

	private static let publicMockFixture = #"""
	@Instantiable(generateMock: true)
	public final class Inbox: Instantiable {
	    public init(frame: Frame) { self.frame = frame }
	    @Instantiated let frame: Frame
	}

	@Instantiable(generateMock: true)
	public final class Outbox: Instantiable {
	    public init(frame: Frame) { self.frame = frame }
	    @Instantiated let frame: Frame
	}

	@Instantiable
	public final class Frame: Instantiable {
	    public init(panel: Panel) { self.panel = panel }
	    @Instantiated let panel: Panel
	}

	@Instantiable(generateMock: .public)
	public final class Panel: Instantiable {
	    public init(title: String = "panel") { self.title = title }
	    let title: String
	}

	"""#

	private static let publicMockExpected: [String: String] = [
		"SafeDIMockConfiguration.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Frame {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            panel: Panel.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Panel) -> Frame)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                panel: panel,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var panel: Panel.SafeDIMockConfiguration { __safeDI_storage.panel }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Panel) -> Frame)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                panel: Panel.SafeDIMockConfiguration,
		                safeDIBuilder: ((Panel) -> Frame)?
		            ) {
		                self.panel = panel
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let panel: Panel.SafeDIMockConfiguration
		            let safeDIBuilder: ((Panel) -> Frame)?
		        }
		    }
		}
		#endif

		"""#,
		"Types+SafeDIMock.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Inbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            frame: Frame.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                frame: frame
		            )
		        }

		        var frame: Frame.SafeDIMockConfiguration { __safeDI_storage.frame }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                frame: Frame.SafeDIMockConfiguration
		            ) {
		                self.frame = frame
		            }

		            let frame: Frame.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Inbox {
		        func __safeDI_panel(safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.title) } else { Panel(title: safeDIOverrides.title) }
		        }
		        func __safeDI_frame(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		            let panel: Panel = __safeDI_panel(safeDIOverrides: safeDIOverrides.panel)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(panel) } else { Frame(panel: panel) }
		        }
		        let frame: Frame = __safeDI_frame(safeDIOverrides: safeDIOverrides.frame)
		        return Inbox(frame: frame)
		    }
		}
		#endif

		#if DEBUG
		extension Outbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            frame: Frame.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                frame: frame
		            )
		        }

		        var frame: Frame.SafeDIMockConfiguration { __safeDI_storage.frame }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                frame: Frame.SafeDIMockConfiguration
		            ) {
		                self.frame = frame
		            }

		            let frame: Frame.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Outbox {
		        func __safeDI_panel(safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.title) } else { Panel(title: safeDIOverrides.title) }
		        }
		        func __safeDI_frame(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		            let panel: Panel = __safeDI_panel(safeDIOverrides: safeDIOverrides.panel)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(panel) } else { Frame(panel: panel) }
		        }
		        let frame: Frame = __safeDI_frame(safeDIOverrides: safeDIOverrides.frame)
		        return Outbox(frame: frame)
		    }
		}
		#endif

		#if DEBUG
		extension Panel {
		    public static func mock(
		        title: String? = nil
		    ) -> Panel {
		        Panel.__safeDI_mock(title: title)
		    }

		    /// Only code SafeDI generates calls this function, and its shape can change in any release of SafeDI.
		    public static func __safeDI_mock(
		        title: String? = nil
		    ) -> Panel {
		        let title = title ?? ("panel")
		        return Panel(title: title)
		    }
		}

		extension Panel {
		    public enum __safeDI_Panel_mock_B181F9BB273C12BD {}
		}
		#endif

		#if DEBUG
		extension Panel {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            title: String = "panel",
		            _ safeDIBuilder: ((String) -> Panel)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                title: title,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var title: String { __safeDI_storage.title }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((String) -> Panel)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                title: String,
		                safeDIBuilder: ((String) -> Panel)?
		            ) {
		                self.title = title
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let title: String
		            let safeDIBuilder: ((String) -> Panel)?
		        }
		    }
		}
		#endif
		"""#,
	]

	private static let handWrittenMockFixture = #"""
	@Instantiable(generateMock: true)
	public final class Inbox: Instantiable {
	    public init(frame: Frame) { self.frame = frame }
	    @Instantiated let frame: Frame
	}

	@Instantiable(generateMock: true)
	public final class Outbox: Instantiable {
	    public init(frame: Frame) { self.frame = frame }
	    @Instantiated let frame: Frame
	}

	@Instantiable
	public final class Frame: Instantiable {
	    public init(panel: Panel) { self.panel = panel }
	    @Instantiated let panel: Panel
	}

	@Instantiable
	public final class Panel: Instantiable {
	    public init(title: String = "panel") { self.title = title }
	    let title: String

	    #if DEBUG
	    static func mock(title: String = "mocked") -> Panel {
	        Panel(title: title)
	    }
	    #endif
	}

	"""#

	private static let handWrittenMockExpected: [String: String] = [
		"SafeDIMockConfiguration.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Panel {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            title: String = "mocked",
		            _ safeDIBuilder: ((String) -> Panel)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                title: title,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var title: String { __safeDI_storage.title }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((String) -> Panel)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                title: String,
		                safeDIBuilder: ((String) -> Panel)?
		            ) {
		                self.title = title
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let title: String
		            let safeDIBuilder: ((String) -> Panel)?
		        }
		    }
		}

		extension Frame {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            panel: Panel.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Panel) -> Frame)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                panel: panel,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var panel: Panel.SafeDIMockConfiguration { __safeDI_storage.panel }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Panel) -> Frame)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                panel: Panel.SafeDIMockConfiguration,
		                safeDIBuilder: ((Panel) -> Frame)?
		            ) {
		                self.panel = panel
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let panel: Panel.SafeDIMockConfiguration
		            let safeDIBuilder: ((Panel) -> Frame)?
		        }
		    }
		}
		#endif

		"""#,
		"Types+SafeDIMock.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Inbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            frame: Frame.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                frame: frame
		            )
		        }

		        var frame: Frame.SafeDIMockConfiguration { __safeDI_storage.frame }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                frame: Frame.SafeDIMockConfiguration
		            ) {
		                self.frame = frame
		            }

		            let frame: Frame.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Inbox {
		        func __safeDI_panel(safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.title) } else { Panel.mock(title: safeDIOverrides.title) }
		        }
		        func __safeDI_frame(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		            let panel: Panel = __safeDI_panel(safeDIOverrides: safeDIOverrides.panel)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(panel) } else { Frame(panel: panel) }
		        }
		        let frame: Frame = __safeDI_frame(safeDIOverrides: safeDIOverrides.frame)
		        return Inbox(frame: frame)
		    }
		}
		#endif

		#if DEBUG
		extension Outbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            frame: Frame.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                frame: frame
		            )
		        }

		        var frame: Frame.SafeDIMockConfiguration { __safeDI_storage.frame }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                frame: Frame.SafeDIMockConfiguration
		            ) {
		                self.frame = frame
		            }

		            let frame: Frame.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Outbox {
		        func __safeDI_panel(safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.title) } else { Panel.mock(title: safeDIOverrides.title) }
		        }
		        func __safeDI_frame(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		            let panel: Panel = __safeDI_panel(safeDIOverrides: safeDIOverrides.panel)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(panel) } else { Frame(panel: panel) }
		        }
		        let frame: Frame = __safeDI_frame(safeDIOverrides: safeDIOverrides.frame)
		        return Outbox(frame: frame)
		    }
		}
		#endif
		"""#,
	]

	private static let declaredByExtensionFixture = #"""
	@Instantiable(generateMock: true)
	public final class Inbox: Instantiable {
	    public init(frame: Frame) { self.frame = frame }
	    @Instantiated let frame: Frame
	}

	@Instantiable(generateMock: true)
	public final class Outbox: Instantiable {
	    public init(frame: Frame) { self.frame = frame }
	    @Instantiated let frame: Frame
	}

	@Instantiable
	public final class Frame: Instantiable {
	    public init(panel: Panel) { self.panel = panel }
	    @Instantiated let panel: Panel
	}

	public final class Panel {
	    init(title: String) { self.title = title }
	    let title: String
	}

	@Instantiable
	extension Panel: Instantiable {
	    public static func instantiate(title: String = "panel") -> Panel {
	        Panel(title: title)
	    }
	}

	"""#

	private static let declaredByExtensionExpected: [String: String] = [
		"SafeDIMockConfiguration.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Panel {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            title: String = "panel",
		            _ safeDIBuilder: ((String) -> Panel)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                title: title,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var title: String { __safeDI_storage.title }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((String) -> Panel)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                title: String,
		                safeDIBuilder: ((String) -> Panel)?
		            ) {
		                self.title = title
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let title: String
		            let safeDIBuilder: ((String) -> Panel)?
		        }
		    }
		}

		extension Frame {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            panel: Panel.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Panel) -> Frame)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                panel: panel,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var panel: Panel.SafeDIMockConfiguration { __safeDI_storage.panel }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Panel) -> Frame)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                panel: Panel.SafeDIMockConfiguration,
		                safeDIBuilder: ((Panel) -> Frame)?
		            ) {
		                self.panel = panel
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let panel: Panel.SafeDIMockConfiguration
		            let safeDIBuilder: ((Panel) -> Frame)?
		        }
		    }
		}
		#endif

		"""#,
		"Types+SafeDIMock.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Inbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            frame: Frame.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                frame: frame
		            )
		        }

		        var frame: Frame.SafeDIMockConfiguration { __safeDI_storage.frame }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                frame: Frame.SafeDIMockConfiguration
		            ) {
		                self.frame = frame
		            }

		            let frame: Frame.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Inbox {
		        func __safeDI_panel(safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.title) } else { Panel.instantiate(title: safeDIOverrides.title) }
		        }
		        func __safeDI_frame(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		            let panel: Panel = __safeDI_panel(safeDIOverrides: safeDIOverrides.panel)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(panel) } else { Frame(panel: panel) }
		        }
		        let frame: Frame = __safeDI_frame(safeDIOverrides: safeDIOverrides.frame)
		        return Inbox(frame: frame)
		    }
		}
		#endif

		#if DEBUG
		extension Outbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            frame: Frame.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                frame: frame
		            )
		        }

		        var frame: Frame.SafeDIMockConfiguration { __safeDI_storage.frame }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                frame: Frame.SafeDIMockConfiguration
		            ) {
		                self.frame = frame
		            }

		            let frame: Frame.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Outbox {
		        func __safeDI_panel(safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.title) } else { Panel.instantiate(title: safeDIOverrides.title) }
		        }
		        func __safeDI_frame(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		            let panel: Panel = __safeDI_panel(safeDIOverrides: safeDIOverrides.panel)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(panel) } else { Frame(panel: panel) }
		        }
		        let frame: Frame = __safeDI_frame(safeDIOverrides: safeDIOverrides.frame)
		        return Outbox(frame: frame)
		    }
		}
		#endif
		"""#,
	]

	private static let erasedAndUnerasedFixture = #"""
	@Instantiable(generateMock: true)
	public final class Inbox: Instantiable {
	    public init(frame: Frame) { self.frame = frame }
	    @Instantiated let frame: Frame
	}

	@Instantiable(generateMock: true)
	public final class Outbox: Instantiable {
	    public init(frame: Frame) { self.frame = frame }
	    @Instantiated let frame: Frame
	}

	@Instantiable
	public final class Frame: Instantiable {
	    public init(panel: any Titled, plainPanel: Panel) {
	        self.panel = panel
	        self.plainPanel = plainPanel
	    }
	    @Instantiated(fulfilledByType: "Panel", erasedToConcreteExistential: false) let panel: any Titled
	    @Instantiated let plainPanel: Panel
	}

	public protocol Titled {}

	@Instantiable(fulfillingAdditionalTypes: [(any Titled).self], generateMock: true)
	public final class Panel: Instantiable, Titled {
	    public init(title: String = "panel") { self.title = title }
	    let title: String
	}

	"""#

	private static let erasedAndUnerasedExpected: [String: String] = [
		"SafeDIMockConfiguration.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Frame {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            panel: Panel.SafeDIMockConfiguration = .init(),
		            plainPanel: Panel.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((any Titled, Panel) -> Frame)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                panel: panel,
		                plainPanel: plainPanel,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var panel: Panel.SafeDIMockConfiguration { __safeDI_storage.panel }
		        var plainPanel: Panel.SafeDIMockConfiguration { __safeDI_storage.plainPanel }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((any Titled, Panel) -> Frame)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                panel: Panel.SafeDIMockConfiguration,
		                plainPanel: Panel.SafeDIMockConfiguration,
		                safeDIBuilder: ((any Titled, Panel) -> Frame)?
		            ) {
		                self.panel = panel
		                self.plainPanel = plainPanel
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let panel: Panel.SafeDIMockConfiguration
		            let plainPanel: Panel.SafeDIMockConfiguration
		            let safeDIBuilder: ((any Titled, Panel) -> Frame)?
		        }
		    }
		}
		#endif

		"""#,
		"Types+SafeDIMock.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Inbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            frame: Frame.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                frame: frame
		            )
		        }

		        var frame: Frame.SafeDIMockConfiguration { __safeDI_storage.frame }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                frame: Frame.SafeDIMockConfiguration
		            ) {
		                self.frame = frame
		            }

		            let frame: Frame.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Inbox {
		        func __safeDI_frame(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		            let panel: any Titled = Panel.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.panel)
		            let plainPanel: Panel = Panel.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.plainPanel)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(panel, plainPanel) } else { Frame(panel: panel, plainPanel: plainPanel) }
		        }
		        let frame: Frame = __safeDI_frame(safeDIOverrides: safeDIOverrides.frame)
		        return Inbox(frame: frame)
		    }
		}
		#endif

		#if DEBUG
		extension Outbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            frame: Frame.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                frame: frame
		            )
		        }

		        var frame: Frame.SafeDIMockConfiguration { __safeDI_storage.frame }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                frame: Frame.SafeDIMockConfiguration
		            ) {
		                self.frame = frame
		            }

		            let frame: Frame.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Outbox {
		        func __safeDI_frame(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		            let panel: any Titled = Panel.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.panel)
		            let plainPanel: Panel = Panel.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.plainPanel)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(panel, plainPanel) } else { Frame(panel: panel, plainPanel: plainPanel) }
		        }
		        let frame: Frame = __safeDI_frame(safeDIOverrides: safeDIOverrides.frame)
		        return Outbox(frame: frame)
		    }
		}
		#endif

		#if DEBUG
		extension Panel {
		    static func mock(
		        title: String = "panel"
		    ) -> Panel {
		        return Panel(title: title)
		    }
		}
		#endif

		#if DEBUG
		extension Panel {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            title: String = "panel",
		            _ safeDIBuilder: ((String) -> Panel)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                title: title,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var title: String { __safeDI_storage.title }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((String) -> Panel)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                title: String,
		                safeDIBuilder: ((String) -> Panel)?
		            ) {
		                self.title = title
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let title: String
		            let safeDIBuilder: ((String) -> Panel)?
		        }
		    }
		}
		#endif

		#if DEBUG
		extension Panel {
		    static func __safeDI_mockBuilder(safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
		        if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.title) } else { Panel(title: safeDIOverrides.title) }
		    }
		}
		#endif
		"""#,
	]

	private static let nothingToConfigureFixture = #"""
	@Instantiable(generateMock: true)
	public final class Inbox: Instantiable {
	    public init(frame: Frame) { self.frame = frame }
	    @Instantiated let frame: Frame
	}

	@Instantiable(generateMock: true)
	public final class Outbox: Instantiable {
	    public init(frame: Frame) { self.frame = frame }
	    @Instantiated let frame: Frame
	}

	@Instantiable
	public final class Frame: Instantiable {
	    public init(panel: Panel) { self.panel = panel }
	    @Instantiated let panel: Panel
	}

	@Instantiable
	public final class Panel: Instantiable {
	    public init() {}
	}

	"""#

	private static let nothingToConfigureExpected: [String: String] = [
		"SafeDIMockConfiguration.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Frame {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            panel: (() -> Panel)? = nil,
		            _ safeDIBuilder: ((Panel) -> Frame)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                panel: panel,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var panel: (() -> Panel)? { __safeDI_storage.panel }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Panel) -> Frame)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                panel: (() -> Panel)?,
		                safeDIBuilder: ((Panel) -> Frame)?
		            ) {
		                self.panel = panel
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let panel: (() -> Panel)?
		            let safeDIBuilder: ((Panel) -> Frame)?
		        }
		    }
		}
		#endif

		"""#,
		"Types+SafeDIMock.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Inbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            frame: Frame.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                frame: frame
		            )
		        }

		        var frame: Frame.SafeDIMockConfiguration { __safeDI_storage.frame }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                frame: Frame.SafeDIMockConfiguration
		            ) {
		                self.frame = frame
		            }

		            let frame: Frame.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Inbox {
		        func __safeDI_frame(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		            let panel = if let safeDIBuilder = safeDIOverrides.panel { safeDIBuilder() } else { Panel() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(panel) } else { Frame(panel: panel) }
		        }
		        let frame: Frame = __safeDI_frame(safeDIOverrides: safeDIOverrides.frame)
		        return Inbox(frame: frame)
		    }
		}
		#endif

		#if DEBUG
		extension Outbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            frame: Frame.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                frame: frame
		            )
		        }

		        var frame: Frame.SafeDIMockConfiguration { __safeDI_storage.frame }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                frame: Frame.SafeDIMockConfiguration
		            ) {
		                self.frame = frame
		            }

		            let frame: Frame.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Outbox {
		        func __safeDI_frame(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		            let panel = if let safeDIBuilder = safeDIOverrides.panel { safeDIBuilder() } else { Panel() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(panel) } else { Frame(panel: panel) }
		        }
		        let frame: Frame = __safeDI_frame(safeDIOverrides: safeDIOverrides.frame)
		        return Outbox(frame: frame)
		    }
		}
		#endif
		"""#,
	]

	private static let oneMockFixture = #"""
	@Instantiable(generateMock: true)
	public final class Inbox: Instantiable {
	    public init(frame: Frame) { self.frame = frame }
	    @Instantiated let frame: Frame
	}

	@Instantiable
	public final class Frame: Instantiable {
	    public init(panel: Panel) { self.panel = panel }
	    @Instantiated let panel: Panel
	}

	@Instantiable
	public final class Panel: Instantiable {
	    public init(title: String = "panel") { self.title = title }
	    let title: String
	}

	"""#

	private static let oneMockExpected: [String: String] = [
		"SafeDIMockConfiguration.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Panel {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            title: String = "panel",
		            _ safeDIBuilder: ((String) -> Panel)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                title: title,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var title: String { __safeDI_storage.title }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((String) -> Panel)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                title: String,
		                safeDIBuilder: ((String) -> Panel)?
		            ) {
		                self.title = title
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let title: String
		            let safeDIBuilder: ((String) -> Panel)?
		        }
		    }
		}

		extension Frame {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            panel: Panel.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Panel) -> Frame)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                panel: panel,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var panel: Panel.SafeDIMockConfiguration { __safeDI_storage.panel }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Panel) -> Frame)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                panel: Panel.SafeDIMockConfiguration,
		                safeDIBuilder: ((Panel) -> Frame)?
		            ) {
		                self.panel = panel
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let panel: Panel.SafeDIMockConfiguration
		            let safeDIBuilder: ((Panel) -> Frame)?
		        }
		    }
		}
		#endif

		"""#,
		"Types+SafeDIMock.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Inbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            frame: Frame.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                frame: frame
		            )
		        }

		        var frame: Frame.SafeDIMockConfiguration { __safeDI_storage.frame }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                frame: Frame.SafeDIMockConfiguration
		            ) {
		                self.frame = frame
		            }

		            let frame: Frame.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Inbox {
		        func __safeDI_panel(safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.title) } else { Panel(title: safeDIOverrides.title) }
		        }
		        func __safeDI_frame(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		            let panel: Panel = __safeDI_panel(safeDIOverrides: safeDIOverrides.panel)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(panel) } else { Frame(panel: panel) }
		        }
		        let frame: Frame = __safeDI_frame(safeDIOverrides: safeDIOverrides.frame)
		        return Inbox(frame: frame)
		    }
		}
		#endif
		"""#,
	]

	private static let rootsOwnChildBuiltAgainFixture = #"""
	@MainActor @Instantiable(generateMock: true)
	public final class Inbox: Instantiable {
	    public init(detail: Detail, frame: Frame) { self.detail = detail; self.frame = frame }
	    @Instantiated let detail: Detail
	    @Instantiated let frame: Frame
	}

	@MainActor @Instantiable
	public final class Frame: Instantiable {
	    public init(detail: Detail) { self.detail = detail }
	    @Instantiated let detail: Detail
	}

	@MainActor @Instantiable(generateMock: true)
	public final class Outbox: Instantiable {
	    public init(detail: Detail) { self.detail = detail }
	    @Instantiated let detail: Detail
	}

	@Instantiable
	public final class Detail: Instantiable {
	    public init(light: Light) { self.light = light }
	    @Instantiated let light: Light
	}

	@MainActor @Instantiable
	public final class Light: Instantiable {
	    public init(title: String = "light") { self.title = title }
	    let title: String
	}

	"""#

	private static let rootsOwnChildBuiltAgainExpected: [String: String] = [
		"SafeDIMockConfiguration.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Light {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            title: String = "light",
		            _ safeDIBuilder: ((String) -> Light)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                title: title,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var title: String { __safeDI_storage.title }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((String) -> Light)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                title: String,
		                safeDIBuilder: ((String) -> Light)?
		            ) {
		                self.title = title
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let title: String
		            let safeDIBuilder: ((String) -> Light)?
		        }
		    }
		}

		extension Detail {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            light: Light.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Light) -> Detail)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                light: light,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var light: Light.SafeDIMockConfiguration { __safeDI_storage.light }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Light) -> Detail)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                light: Light.SafeDIMockConfiguration,
		                safeDIBuilder: ((Light) -> Detail)?
		            ) {
		                self.light = light
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let light: Light.SafeDIMockConfiguration
		            let safeDIBuilder: ((Light) -> Detail)?
		        }
		    }
		}

		extension Frame {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            detail: Detail.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Detail) -> Frame)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                detail: detail,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var detail: Detail.SafeDIMockConfiguration { __safeDI_storage.detail }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Detail) -> Frame)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                detail: Detail.SafeDIMockConfiguration,
		                safeDIBuilder: ((Detail) -> Frame)?
		            ) {
		                self.detail = detail
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let detail: Detail.SafeDIMockConfiguration
		            let safeDIBuilder: ((Detail) -> Frame)?
		        }
		    }
		}
		#endif

		"""#,
		"Types+SafeDIMock.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Inbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            detail: Detail.SafeDIMockConfiguration = .init(),
		            frame: Frame.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                detail: detail,
		                frame: frame
		            )
		        }

		        var detail: Detail.SafeDIMockConfiguration { __safeDI_storage.detail }
		        var frame: Frame.SafeDIMockConfiguration { __safeDI_storage.frame }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                detail: Detail.SafeDIMockConfiguration,
		                frame: Frame.SafeDIMockConfiguration
		            ) {
		                self.detail = detail
		                self.frame = frame
		            }

		            let detail: Detail.SafeDIMockConfiguration
		            let frame: Frame.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Inbox {
		        func __safeDI_detail(safeDIOverrides: Detail.SafeDIMockConfiguration) -> Detail {
		            let light: Light = Light.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.light)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(light) } else { Detail(light: light) }
		        }
		        let detail: Detail = __safeDI_detail(safeDIOverrides: safeDIOverrides.detail)
		        func __safeDI_frame(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		            let detail: Detail = __safeDI_detail(safeDIOverrides: safeDIOverrides.detail)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(detail) } else { Frame(detail: detail) }
		        }
		        let frame: Frame = __safeDI_frame(safeDIOverrides: safeDIOverrides.frame)
		        return Inbox(detail: detail, frame: frame)
		    }
		}
		#endif

		#if DEBUG
		extension Light {
		    static func __safeDI_mockBuilder(safeDIOverrides: Light.SafeDIMockConfiguration) -> Light {
		        if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.title) } else { Light(title: safeDIOverrides.title) }
		    }
		}
		#endif

		#if DEBUG
		extension Outbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            detail: Detail.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                detail: detail
		            )
		        }

		        var detail: Detail.SafeDIMockConfiguration { __safeDI_storage.detail }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                detail: Detail.SafeDIMockConfiguration
		            ) {
		                self.detail = detail
		            }

		            let detail: Detail.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Outbox {
		        func __safeDI_detail(safeDIOverrides: Detail.SafeDIMockConfiguration) -> Detail {
		            let light: Light = Light.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.light)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(light) } else { Detail(light: light) }
		        }
		        let detail: Detail = __safeDI_detail(safeDIOverrides: safeDIOverrides.detail)
		        return Outbox(detail: detail)
		    }
		}
		#endif
		"""#,
	]

	private static let rootsOwnChildFixture = #"""
	@Instantiable(generateMock: true)
	public final class Inbox: Instantiable {
	    public init(panel: Panel) { self.panel = panel }
	    @Instantiated let panel: Panel
	}

	@Instantiable(generateMock: true)
	public final class Outbox: Instantiable {
	    public init(frame: Frame) { self.frame = frame }
	    @Instantiated let frame: Frame
	}

	@Instantiable(generateMock: true)
	public final class Sidebar: Instantiable {
	    public init(frame: Frame) { self.frame = frame }
	    @Instantiated let frame: Frame
	}

	@Instantiable
	public final class Frame: Instantiable {
	    public init(panel: Panel) { self.panel = panel }
	    @Instantiated let panel: Panel
	}

	@Instantiable
	public final class Panel: Instantiable {
	    public init(title: String = "panel") { self.title = title }
	    let title: String
	}

	"""#

	private static let rootsOwnChildExpected: [String: String] = [
		"SafeDIMockConfiguration.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Panel {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            title: String = "panel",
		            _ safeDIBuilder: ((String) -> Panel)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                title: title,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var title: String { __safeDI_storage.title }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((String) -> Panel)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                title: String,
		                safeDIBuilder: ((String) -> Panel)?
		            ) {
		                self.title = title
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let title: String
		            let safeDIBuilder: ((String) -> Panel)?
		        }
		    }
		}

		extension Frame {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            panel: Panel.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Panel) -> Frame)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                panel: panel,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var panel: Panel.SafeDIMockConfiguration { __safeDI_storage.panel }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Panel) -> Frame)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                panel: Panel.SafeDIMockConfiguration,
		                safeDIBuilder: ((Panel) -> Frame)?
		            ) {
		                self.panel = panel
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let panel: Panel.SafeDIMockConfiguration
		            let safeDIBuilder: ((Panel) -> Frame)?
		        }
		    }
		}
		#endif

		"""#,
		"Types+SafeDIMock.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Inbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            panel: Panel.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                panel: panel
		            )
		        }

		        var panel: Panel.SafeDIMockConfiguration { __safeDI_storage.panel }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                panel: Panel.SafeDIMockConfiguration
		            ) {
		                self.panel = panel
		            }

		            let panel: Panel.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Inbox {
		        func __safeDI_panel(safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.title) } else { Panel(title: safeDIOverrides.title) }
		        }
		        let panel: Panel = __safeDI_panel(safeDIOverrides: safeDIOverrides.panel)
		        return Inbox(panel: panel)
		    }
		}
		#endif

		#if DEBUG
		extension Outbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            frame: Frame.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                frame: frame
		            )
		        }

		        var frame: Frame.SafeDIMockConfiguration { __safeDI_storage.frame }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                frame: Frame.SafeDIMockConfiguration
		            ) {
		                self.frame = frame
		            }

		            let frame: Frame.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Outbox {
		        func __safeDI_frame(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		            let panel: Panel = Panel.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.panel)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(panel) } else { Frame(panel: panel) }
		        }
		        let frame: Frame = __safeDI_frame(safeDIOverrides: safeDIOverrides.frame)
		        return Outbox(frame: frame)
		    }
		}
		#endif

		#if DEBUG
		extension Panel {
		    static func __safeDI_mockBuilder(safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
		        if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.title) } else { Panel(title: safeDIOverrides.title) }
		    }
		}
		#endif

		#if DEBUG
		extension Sidebar {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            frame: Frame.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                frame: frame
		            )
		        }

		        var frame: Frame.SafeDIMockConfiguration { __safeDI_storage.frame }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                frame: Frame.SafeDIMockConfiguration
		            ) {
		                self.frame = frame
		            }

		            let frame: Frame.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Sidebar {
		        func __safeDI_frame(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		            let panel: Panel = Panel.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.panel)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(panel) } else { Frame(panel: panel) }
		        }
		        let frame: Frame = __safeDI_frame(safeDIOverrides: safeDIOverrides.frame)
		        return Sidebar(frame: frame)
		    }
		}
		#endif
		"""#,
	]

	private static let withoutMockLifelikeFixture = #"""
	@Instantiable(generateMock: true)
	public final class Inbox: Instantiable {
	    public init(panel: Panel) { self.panel = panel }
	    @Instantiated let panel: Panel
	}

	@Instantiable(generateMock: true)
	public final class Outbox: Instantiable {
	    public init(panel: Panel) { self.panel = panel }
	    @Instantiated let panel: Panel
	}

	@Instantiable
	public final class Panel: Instantiable {
	    public init(detail: Detail) { self.detail = detail }
	    @Instantiated let detail: Detail
	}

	@Instantiable
	public final class Detail: Instantiable {
	    public init(gauge: Gauge) { self.gauge = gauge }
	    @Instantiated let gauge: Gauge
	}

	@Instantiable
	public final class Gauge: Instantiable {
	    public init(level: Int = 3) { self.level = level }
	    let level: Int
	}

	"""#

	private static let withoutMockLifelikeExpected: [String: String] = [
		"SafeDIMockConfiguration.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Gauge {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            level: Int = 3,
		            _ safeDIBuilder: ((Int) -> Gauge)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                level: level,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var level: Int { __safeDI_storage.level }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Int) -> Gauge)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                level: Int,
		                safeDIBuilder: ((Int) -> Gauge)?
		            ) {
		                self.level = level
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let level: Int
		            let safeDIBuilder: ((Int) -> Gauge)?
		        }
		    }
		}

		extension Detail {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            gauge: Gauge.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Gauge) -> Detail)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                gauge: gauge,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var gauge: Gauge.SafeDIMockConfiguration { __safeDI_storage.gauge }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Gauge) -> Detail)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                gauge: Gauge.SafeDIMockConfiguration,
		                safeDIBuilder: ((Gauge) -> Detail)?
		            ) {
		                self.gauge = gauge
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let gauge: Gauge.SafeDIMockConfiguration
		            let safeDIBuilder: ((Gauge) -> Detail)?
		        }
		    }
		}

		extension Panel {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            detail: Detail.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Detail) -> Panel)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                detail: detail,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var detail: Detail.SafeDIMockConfiguration { __safeDI_storage.detail }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Detail) -> Panel)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                detail: Detail.SafeDIMockConfiguration,
		                safeDIBuilder: ((Detail) -> Panel)?
		            ) {
		                self.detail = detail
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let detail: Detail.SafeDIMockConfiguration
		            let safeDIBuilder: ((Detail) -> Panel)?
		        }
		    }
		}
		#endif

		"""#,
		"Types+SafeDIMock.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Inbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            panel: Panel.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                panel: panel
		            )
		        }

		        var panel: Panel.SafeDIMockConfiguration { __safeDI_storage.panel }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                panel: Panel.SafeDIMockConfiguration
		            ) {
		                self.panel = panel
		            }

		            let panel: Panel.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Inbox {
		        func __safeDI_panel(safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
		            let detail: Detail = Detail.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.detail)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(detail) } else { Panel(detail: detail) }
		        }
		        let panel: Panel = __safeDI_panel(safeDIOverrides: safeDIOverrides.panel)
		        return Inbox(panel: panel)
		    }
		}
		#endif

		#if DEBUG
		extension Detail {
		    static func __safeDI_mockBuilder(safeDIOverrides: Detail.SafeDIMockConfiguration) -> Detail {
		        let gauge: Gauge = Gauge.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.gauge)
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(gauge) } else { Detail(gauge: gauge) }
		    }
		}

		extension Gauge {
		    static func __safeDI_mockBuilder(safeDIOverrides: Gauge.SafeDIMockConfiguration) -> Gauge {
		        if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.level) } else { Gauge(level: safeDIOverrides.level) }
		    }
		}
		#endif

		#if DEBUG
		extension Outbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            panel: Panel.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                panel: panel
		            )
		        }

		        var panel: Panel.SafeDIMockConfiguration { __safeDI_storage.panel }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                panel: Panel.SafeDIMockConfiguration
		            ) {
		                self.panel = panel
		            }

		            let panel: Panel.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Outbox {
		        func __safeDI_panel(safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
		            let detail: Detail = Detail.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.detail)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(detail) } else { Panel(detail: detail) }
		        }
		        let panel: Panel = __safeDI_panel(safeDIOverrides: safeDIOverrides.panel)
		        return Outbox(panel: panel)
		    }
		}
		#endif
		"""#,
	]

	private static let markBuilderLoopNestedFixture = #"""
	@Instantiable(generateMock: true)
	public final class Inbox: Instantiable {
	    public init(shell: Shell) { self.shell = shell }
	    @Instantiated let shell: Shell
	}

	@Instantiable(generateMock: true)
	public final class Outbox: Instantiable {
	    public init(shell: Shell) { self.shell = shell }
	    @Instantiated let shell: Shell
	}

	@Instantiable
	public final class Shell: Instantiable {
	    public init(hall: Hall) { self.hall = hall }
	    @Instantiated let hall: Hall
	}

	@Instantiable
	public final class Hall: Instantiable {
	    public init(frame: Frame, title: String = "hall") {
	        self.frame = frame
	        self.title = title
	    }
	    @Instantiated let frame: Frame
	    let title: String
	}

	@Instantiable
	public final class Frame: Instantiable {
	    public init(detailBuilder: Instantiator<Detail>, rowBuilder: Instantiator<Row>) {
	        self.detailBuilder = detailBuilder
	        self.rowBuilder = rowBuilder
	    }
	    @Instantiated let detailBuilder: Instantiator<Detail>
	    @Instantiated let rowBuilder: Instantiator<Row>
	}

	@Instantiable
	public final class Detail: Instantiable {
	    public init(rowBuilder: Instantiator<Row>, gauge: Gauge) {
	        self.rowBuilder = rowBuilder
	        self.gauge = gauge
	    }
	    @Received let rowBuilder: Instantiator<Row>
	    @Instantiated let gauge: Gauge
	}

	@Instantiable
	public final class Row: Instantiable {
	    public init(text: String = "row") { self.text = text }
	    let text: String
	}

	@Instantiable
	public final class Gauge: Instantiable {
	    public init(level: Int = 3) { self.level = level }
	    let level: Int
	}

	"""#

	private static let markBuilderLoopNestedExpected: [String: String] = [
		"SafeDIMockConfiguration.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Row {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            text: String = "row",
		            _ safeDIBuilder: ((String) -> Row)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                text: text,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var text: String { __safeDI_storage.text }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((String) -> Row)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                text: String,
		                safeDIBuilder: ((String) -> Row)?
		            ) {
		                self.text = text
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let text: String
		            let safeDIBuilder: ((String) -> Row)?
		        }
		    }
		}

		extension Gauge {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            level: Int = 3,
		            _ safeDIBuilder: ((Int) -> Gauge)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                level: level,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var level: Int { __safeDI_storage.level }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Int) -> Gauge)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                level: Int,
		                safeDIBuilder: ((Int) -> Gauge)?
		            ) {
		                self.level = level
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let level: Int
		            let safeDIBuilder: ((Int) -> Gauge)?
		        }
		    }
		}

		extension Detail {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            gauge: Gauge.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Instantiator<Row>, Gauge) -> Detail)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                gauge: gauge,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var gauge: Gauge.SafeDIMockConfiguration { __safeDI_storage.gauge }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<Row>, Gauge) -> Detail)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                gauge: Gauge.SafeDIMockConfiguration,
		                safeDIBuilder: ((Instantiator<Row>, Gauge) -> Detail)?
		            ) {
		                self.gauge = gauge
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let gauge: Gauge.SafeDIMockConfiguration
		            let safeDIBuilder: ((Instantiator<Row>, Gauge) -> Detail)?
		        }
		    }
		}

		extension Frame {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            rowBuilder: Row.SafeDIMockConfiguration = .init(),
		            detailBuilder: Detail.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Instantiator<Detail>, Instantiator<Row>) -> Frame)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                rowBuilder: rowBuilder,
		                detailBuilder: detailBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var rowBuilder: Row.SafeDIMockConfiguration { __safeDI_storage.rowBuilder }
		        var detailBuilder: Detail.SafeDIMockConfiguration { __safeDI_storage.detailBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<Detail>, Instantiator<Row>) -> Frame)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                rowBuilder: Row.SafeDIMockConfiguration,
		                detailBuilder: Detail.SafeDIMockConfiguration,
		                safeDIBuilder: ((Instantiator<Detail>, Instantiator<Row>) -> Frame)?
		            ) {
		                self.rowBuilder = rowBuilder
		                self.detailBuilder = detailBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let rowBuilder: Row.SafeDIMockConfiguration
		            let detailBuilder: Detail.SafeDIMockConfiguration
		            let safeDIBuilder: ((Instantiator<Detail>, Instantiator<Row>) -> Frame)?
		        }
		    }
		}

		extension Hall {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            frame: Frame.SafeDIMockConfiguration = .init(),
		            title: String = "hall",
		            _ safeDIBuilder: ((Frame, String) -> Hall)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                frame: frame,
		                title: title,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var frame: Frame.SafeDIMockConfiguration { __safeDI_storage.frame }
		        var title: String { __safeDI_storage.title }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Frame, String) -> Hall)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                frame: Frame.SafeDIMockConfiguration,
		                title: String,
		                safeDIBuilder: ((Frame, String) -> Hall)?
		            ) {
		                self.frame = frame
		                self.title = title
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let frame: Frame.SafeDIMockConfiguration
		            let title: String
		            let safeDIBuilder: ((Frame, String) -> Hall)?
		        }
		    }
		}

		extension Shell {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            hall: Hall.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Hall) -> Shell)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                hall: hall,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var hall: Hall.SafeDIMockConfiguration { __safeDI_storage.hall }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Hall) -> Shell)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                hall: Hall.SafeDIMockConfiguration,
		                safeDIBuilder: ((Hall) -> Shell)?
		            ) {
		                self.hall = hall
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let hall: Hall.SafeDIMockConfiguration
		            let safeDIBuilder: ((Hall) -> Shell)?
		        }
		    }
		}
		#endif

		"""#,
		"Types+SafeDIMock.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Inbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shell: Shell.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shell: shell
		            )
		        }

		        var shell: Shell.SafeDIMockConfiguration { __safeDI_storage.shell }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shell: Shell.SafeDIMockConfiguration
		            ) {
		                self.shell = shell
		            }

		            let shell: Shell.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Inbox {
		        func __safeDI_hall(safeDIOverrides: Hall.SafeDIMockConfiguration) -> Hall {
		            let frame: Frame = __safeDI_frame(safeDIOverrides: safeDIOverrides.frame)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(frame, safeDIOverrides.title) } else { Hall(frame: frame, title: safeDIOverrides.title) }
		        }
		        func __safeDI_frame(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		            let rowBuilder = Instantiator<Row> {
		                Row.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.rowBuilder)
		            }
		            let detailBuilder = Instantiator<Detail> {
		                __safeDI_detailBuilder(rowBuilder: rowBuilder, safeDIOverrides: safeDIOverrides.detailBuilder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(detailBuilder, rowBuilder) } else { Frame(detailBuilder: detailBuilder, rowBuilder: rowBuilder) }
		        }
		        func __safeDI_detailBuilder(rowBuilder: Instantiator<Row>, safeDIOverrides: Detail.SafeDIMockConfiguration) -> Detail {
		            let gauge: Gauge = Gauge.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.gauge)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(rowBuilder, gauge) } else { Detail(rowBuilder: rowBuilder, gauge: gauge) }
		        }
		        func __safeDI_shell(safeDIOverrides: Shell.SafeDIMockConfiguration) -> Shell {
		            let hall: Hall = __safeDI_hall(safeDIOverrides: safeDIOverrides.hall)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(hall) } else { Shell(hall: hall) }
		        }
		        let shell: Shell = __safeDI_shell(safeDIOverrides: safeDIOverrides.shell)
		        return Inbox(shell: shell)
		    }
		}
		#endif

		#if DEBUG
		extension Gauge {
		    static func __safeDI_mockBuilder(safeDIOverrides: Gauge.SafeDIMockConfiguration) -> Gauge {
		        if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.level) } else { Gauge(level: safeDIOverrides.level) }
		    }
		}

		extension Row {
		    static func __safeDI_mockBuilder(safeDIOverrides: Row.SafeDIMockConfiguration) -> Row {
		        if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.text) } else { Row(text: safeDIOverrides.text) }
		    }
		}
		#endif

		#if DEBUG
		extension Outbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shell: Shell.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shell: shell
		            )
		        }

		        var shell: Shell.SafeDIMockConfiguration { __safeDI_storage.shell }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shell: Shell.SafeDIMockConfiguration
		            ) {
		                self.shell = shell
		            }

		            let shell: Shell.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Outbox {
		        func __safeDI_hall(safeDIOverrides: Hall.SafeDIMockConfiguration) -> Hall {
		            let frame: Frame = __safeDI_frame(safeDIOverrides: safeDIOverrides.frame)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(frame, safeDIOverrides.title) } else { Hall(frame: frame, title: safeDIOverrides.title) }
		        }
		        func __safeDI_frame(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		            let rowBuilder = Instantiator<Row> {
		                Row.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.rowBuilder)
		            }
		            let detailBuilder = Instantiator<Detail> {
		                __safeDI_detailBuilder(rowBuilder: rowBuilder, safeDIOverrides: safeDIOverrides.detailBuilder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(detailBuilder, rowBuilder) } else { Frame(detailBuilder: detailBuilder, rowBuilder: rowBuilder) }
		        }
		        func __safeDI_detailBuilder(rowBuilder: Instantiator<Row>, safeDIOverrides: Detail.SafeDIMockConfiguration) -> Detail {
		            let gauge: Gauge = Gauge.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.gauge)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(rowBuilder, gauge) } else { Detail(rowBuilder: rowBuilder, gauge: gauge) }
		        }
		        func __safeDI_shell(safeDIOverrides: Shell.SafeDIMockConfiguration) -> Shell {
		            let hall: Hall = __safeDI_hall(safeDIOverrides: safeDIOverrides.hall)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(hall) } else { Shell(hall: hall) }
		        }
		        let shell: Shell = __safeDI_shell(safeDIOverrides: safeDIOverrides.shell)
		        return Outbox(shell: shell)
		    }
		}
		#endif
		"""#,
	]

	private static let markBuilderLoopNestedReversedFixture = #"""
	@Instantiable(generateMock: true)
	public final class Inbox: Instantiable {
	    public init(shell: Shell) { self.shell = shell }
	    @Instantiated let shell: Shell
	}

	@Instantiable(generateMock: true)
	public final class Outbox: Instantiable {
	    public init(shell: Shell) { self.shell = shell }
	    @Instantiated let shell: Shell
	}

	@Instantiable
	public final class Shell: Instantiable {
	    public init(hall: Hall) { self.hall = hall }
	    @Instantiated let hall: Hall
	}

	@Instantiable
	public final class Hall: Instantiable {
	    public init(frame: Frame, title: String = "hall") {
	        self.frame = frame
	        self.title = title
	    }
	    let title: String
	    @Instantiated let frame: Frame
	}

	@Instantiable
	public final class Frame: Instantiable {
	    public init(detailBuilder: Instantiator<Detail>, rowBuilder: Instantiator<Row>) {
	        self.detailBuilder = detailBuilder
	        self.rowBuilder = rowBuilder
	    }
	    @Instantiated let rowBuilder: Instantiator<Row>
	    @Instantiated let detailBuilder: Instantiator<Detail>
	}

	@Instantiable
	public final class Detail: Instantiable {
	    public init(rowBuilder: Instantiator<Row>, gauge: Gauge) {
	        self.rowBuilder = rowBuilder
	        self.gauge = gauge
	    }
	    @Instantiated let gauge: Gauge
	    @Received let rowBuilder: Instantiator<Row>
	}

	@Instantiable
	public final class Row: Instantiable {
	    public init(text: String = "row") { self.text = text }
	    let text: String
	}

	@Instantiable
	public final class Gauge: Instantiable {
	    public init(level: Int = 3) { self.level = level }
	    let level: Int
	}

	"""#

	private static let markBuilderLoopNestedReversedExpected: [String: String] = [
		"SafeDIMockConfiguration.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Row {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            text: String = "row",
		            _ safeDIBuilder: ((String) -> Row)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                text: text,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var text: String { __safeDI_storage.text }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((String) -> Row)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                text: String,
		                safeDIBuilder: ((String) -> Row)?
		            ) {
		                self.text = text
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let text: String
		            let safeDIBuilder: ((String) -> Row)?
		        }
		    }
		}

		extension Gauge {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            level: Int = 3,
		            _ safeDIBuilder: ((Int) -> Gauge)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                level: level,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var level: Int { __safeDI_storage.level }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Int) -> Gauge)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                level: Int,
		                safeDIBuilder: ((Int) -> Gauge)?
		            ) {
		                self.level = level
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let level: Int
		            let safeDIBuilder: ((Int) -> Gauge)?
		        }
		    }
		}

		extension Detail {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            gauge: Gauge.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Instantiator<Row>, Gauge) -> Detail)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                gauge: gauge,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var gauge: Gauge.SafeDIMockConfiguration { __safeDI_storage.gauge }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<Row>, Gauge) -> Detail)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                gauge: Gauge.SafeDIMockConfiguration,
		                safeDIBuilder: ((Instantiator<Row>, Gauge) -> Detail)?
		            ) {
		                self.gauge = gauge
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let gauge: Gauge.SafeDIMockConfiguration
		            let safeDIBuilder: ((Instantiator<Row>, Gauge) -> Detail)?
		        }
		    }
		}

		extension Frame {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            rowBuilder: Row.SafeDIMockConfiguration = .init(),
		            detailBuilder: Detail.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Instantiator<Detail>, Instantiator<Row>) -> Frame)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                rowBuilder: rowBuilder,
		                detailBuilder: detailBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var rowBuilder: Row.SafeDIMockConfiguration { __safeDI_storage.rowBuilder }
		        var detailBuilder: Detail.SafeDIMockConfiguration { __safeDI_storage.detailBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<Detail>, Instantiator<Row>) -> Frame)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                rowBuilder: Row.SafeDIMockConfiguration,
		                detailBuilder: Detail.SafeDIMockConfiguration,
		                safeDIBuilder: ((Instantiator<Detail>, Instantiator<Row>) -> Frame)?
		            ) {
		                self.rowBuilder = rowBuilder
		                self.detailBuilder = detailBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let rowBuilder: Row.SafeDIMockConfiguration
		            let detailBuilder: Detail.SafeDIMockConfiguration
		            let safeDIBuilder: ((Instantiator<Detail>, Instantiator<Row>) -> Frame)?
		        }
		    }
		}

		extension Hall {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            frame: Frame.SafeDIMockConfiguration = .init(),
		            title: String = "hall",
		            _ safeDIBuilder: ((Frame, String) -> Hall)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                frame: frame,
		                title: title,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var frame: Frame.SafeDIMockConfiguration { __safeDI_storage.frame }
		        var title: String { __safeDI_storage.title }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Frame, String) -> Hall)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                frame: Frame.SafeDIMockConfiguration,
		                title: String,
		                safeDIBuilder: ((Frame, String) -> Hall)?
		            ) {
		                self.frame = frame
		                self.title = title
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let frame: Frame.SafeDIMockConfiguration
		            let title: String
		            let safeDIBuilder: ((Frame, String) -> Hall)?
		        }
		    }
		}

		extension Shell {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            hall: Hall.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Hall) -> Shell)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                hall: hall,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var hall: Hall.SafeDIMockConfiguration { __safeDI_storage.hall }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Hall) -> Shell)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                hall: Hall.SafeDIMockConfiguration,
		                safeDIBuilder: ((Hall) -> Shell)?
		            ) {
		                self.hall = hall
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let hall: Hall.SafeDIMockConfiguration
		            let safeDIBuilder: ((Hall) -> Shell)?
		        }
		    }
		}
		#endif

		"""#,
		"Types+SafeDIMock.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Inbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shell: Shell.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shell: shell
		            )
		        }

		        var shell: Shell.SafeDIMockConfiguration { __safeDI_storage.shell }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shell: Shell.SafeDIMockConfiguration
		            ) {
		                self.shell = shell
		            }

		            let shell: Shell.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Inbox {
		        func __safeDI_hall(safeDIOverrides: Hall.SafeDIMockConfiguration) -> Hall {
		            let frame: Frame = __safeDI_frame(safeDIOverrides: safeDIOverrides.frame)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(frame, safeDIOverrides.title) } else { Hall(frame: frame, title: safeDIOverrides.title) }
		        }
		        func __safeDI_frame(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		            let rowBuilder = Instantiator<Row> {
		                Row.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.rowBuilder)
		            }
		            let detailBuilder = Instantiator<Detail> {
		                __safeDI_detailBuilder(rowBuilder: rowBuilder, safeDIOverrides: safeDIOverrides.detailBuilder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(detailBuilder, rowBuilder) } else { Frame(detailBuilder: detailBuilder, rowBuilder: rowBuilder) }
		        }
		        func __safeDI_detailBuilder(rowBuilder: Instantiator<Row>, safeDIOverrides: Detail.SafeDIMockConfiguration) -> Detail {
		            let gauge: Gauge = Gauge.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.gauge)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(rowBuilder, gauge) } else { Detail(rowBuilder: rowBuilder, gauge: gauge) }
		        }
		        func __safeDI_shell(safeDIOverrides: Shell.SafeDIMockConfiguration) -> Shell {
		            let hall: Hall = __safeDI_hall(safeDIOverrides: safeDIOverrides.hall)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(hall) } else { Shell(hall: hall) }
		        }
		        let shell: Shell = __safeDI_shell(safeDIOverrides: safeDIOverrides.shell)
		        return Inbox(shell: shell)
		    }
		}
		#endif

		#if DEBUG
		extension Gauge {
		    static func __safeDI_mockBuilder(safeDIOverrides: Gauge.SafeDIMockConfiguration) -> Gauge {
		        if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.level) } else { Gauge(level: safeDIOverrides.level) }
		    }
		}

		extension Row {
		    static func __safeDI_mockBuilder(safeDIOverrides: Row.SafeDIMockConfiguration) -> Row {
		        if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.text) } else { Row(text: safeDIOverrides.text) }
		    }
		}
		#endif

		#if DEBUG
		extension Outbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shell: Shell.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shell: shell
		            )
		        }

		        var shell: Shell.SafeDIMockConfiguration { __safeDI_storage.shell }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shell: Shell.SafeDIMockConfiguration
		            ) {
		                self.shell = shell
		            }

		            let shell: Shell.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Outbox {
		        func __safeDI_hall(safeDIOverrides: Hall.SafeDIMockConfiguration) -> Hall {
		            let frame: Frame = __safeDI_frame(safeDIOverrides: safeDIOverrides.frame)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(frame, safeDIOverrides.title) } else { Hall(frame: frame, title: safeDIOverrides.title) }
		        }
		        func __safeDI_frame(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		            let rowBuilder = Instantiator<Row> {
		                Row.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.rowBuilder)
		            }
		            let detailBuilder = Instantiator<Detail> {
		                __safeDI_detailBuilder(rowBuilder: rowBuilder, safeDIOverrides: safeDIOverrides.detailBuilder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(detailBuilder, rowBuilder) } else { Frame(detailBuilder: detailBuilder, rowBuilder: rowBuilder) }
		        }
		        func __safeDI_detailBuilder(rowBuilder: Instantiator<Row>, safeDIOverrides: Detail.SafeDIMockConfiguration) -> Detail {
		            let gauge: Gauge = Gauge.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.gauge)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(rowBuilder, gauge) } else { Detail(rowBuilder: rowBuilder, gauge: gauge) }
		        }
		        func __safeDI_shell(safeDIOverrides: Shell.SafeDIMockConfiguration) -> Shell {
		            let hall: Hall = __safeDI_hall(safeDIOverrides: safeDIOverrides.hall)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(hall) } else { Shell(hall: hall) }
		        }
		        let shell: Shell = __safeDI_shell(safeDIOverrides: safeDIOverrides.shell)
		        return Outbox(shell: shell)
		    }
		}
		#endif
		"""#,
	]

	private static let markBuilderLoopSharedFixture = #"""
	@Instantiable(generateMock: true)
	public final class Inbox: Instantiable {
	    public init(shell: Shell) { self.shell = shell }
	    @Instantiated let shell: Shell
	}

	@Instantiable(generateMock: true)
	public final class Outbox: Instantiable {
	    public init(shell: Shell) { self.shell = shell }
	    @Instantiated let shell: Shell
	}

	@Instantiable
	public final class Shell: Instantiable {
	    public init(hall: Hall) { self.hall = hall }
	    @Instantiated let hall: Hall
	}

	@Instantiable
	public final class Hall: Instantiable {
	    public init(frame: Frame, title: String = "hall") {
	        self.frame = frame
	        self.title = title
	    }
	    @Instantiated let frame: Frame
	    let title: String
	}

	@Instantiable
	public final class Frame: Instantiable {
	    public init(detailBuilder: Instantiator<Detail>, rowBuilder: Instantiator<Row>) {
	        self.detailBuilder = detailBuilder
	        self.rowBuilder = rowBuilder
	    }
	    @Instantiated let detailBuilder: Instantiator<Detail>
	    @Instantiated let rowBuilder: Instantiator<Row>
	}

	@Instantiable
	public final class Detail: Instantiable {
	    public init(gauge: Gauge) {
	        self.gauge = gauge
	    }
	    @Instantiated let gauge: Gauge
	}

	@Instantiable
	public final class Row: Instantiable {
	    public init(text: String = "row") { self.text = text }
	    let text: String
	}

	@Instantiable
	public final class Gauge: Instantiable {
	    public init(level: Int = 3) { self.level = level }
	    let level: Int
	}

	"""#

	private static let markBuilderLoopSharedExpected: [String: String] = [
		"SafeDIMockConfiguration.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Gauge {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            level: Int = 3,
		            _ safeDIBuilder: ((Int) -> Gauge)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                level: level,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var level: Int { __safeDI_storage.level }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Int) -> Gauge)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                level: Int,
		                safeDIBuilder: ((Int) -> Gauge)?
		            ) {
		                self.level = level
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let level: Int
		            let safeDIBuilder: ((Int) -> Gauge)?
		        }
		    }
		}

		extension Detail {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            gauge: Gauge.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Gauge) -> Detail)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                gauge: gauge,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var gauge: Gauge.SafeDIMockConfiguration { __safeDI_storage.gauge }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Gauge) -> Detail)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                gauge: Gauge.SafeDIMockConfiguration,
		                safeDIBuilder: ((Gauge) -> Detail)?
		            ) {
		                self.gauge = gauge
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let gauge: Gauge.SafeDIMockConfiguration
		            let safeDIBuilder: ((Gauge) -> Detail)?
		        }
		    }
		}

		extension Row {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            text: String = "row",
		            _ safeDIBuilder: ((String) -> Row)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                text: text,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var text: String { __safeDI_storage.text }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((String) -> Row)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                text: String,
		                safeDIBuilder: ((String) -> Row)?
		            ) {
		                self.text = text
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let text: String
		            let safeDIBuilder: ((String) -> Row)?
		        }
		    }
		}

		extension Frame {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            detailBuilder: Detail.SafeDIMockConfiguration = .init(),
		            rowBuilder: Row.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Instantiator<Detail>, Instantiator<Row>) -> Frame)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                detailBuilder: detailBuilder,
		                rowBuilder: rowBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var detailBuilder: Detail.SafeDIMockConfiguration { __safeDI_storage.detailBuilder }
		        var rowBuilder: Row.SafeDIMockConfiguration { __safeDI_storage.rowBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<Detail>, Instantiator<Row>) -> Frame)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                detailBuilder: Detail.SafeDIMockConfiguration,
		                rowBuilder: Row.SafeDIMockConfiguration,
		                safeDIBuilder: ((Instantiator<Detail>, Instantiator<Row>) -> Frame)?
		            ) {
		                self.detailBuilder = detailBuilder
		                self.rowBuilder = rowBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let detailBuilder: Detail.SafeDIMockConfiguration
		            let rowBuilder: Row.SafeDIMockConfiguration
		            let safeDIBuilder: ((Instantiator<Detail>, Instantiator<Row>) -> Frame)?
		        }
		    }
		}

		extension Hall {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            frame: Frame.SafeDIMockConfiguration = .init(),
		            title: String = "hall",
		            _ safeDIBuilder: ((Frame, String) -> Hall)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                frame: frame,
		                title: title,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var frame: Frame.SafeDIMockConfiguration { __safeDI_storage.frame }
		        var title: String { __safeDI_storage.title }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Frame, String) -> Hall)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                frame: Frame.SafeDIMockConfiguration,
		                title: String,
		                safeDIBuilder: ((Frame, String) -> Hall)?
		            ) {
		                self.frame = frame
		                self.title = title
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let frame: Frame.SafeDIMockConfiguration
		            let title: String
		            let safeDIBuilder: ((Frame, String) -> Hall)?
		        }
		    }
		}

		extension Shell {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            hall: Hall.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Hall) -> Shell)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                hall: hall,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var hall: Hall.SafeDIMockConfiguration { __safeDI_storage.hall }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Hall) -> Shell)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                hall: Hall.SafeDIMockConfiguration,
		                safeDIBuilder: ((Hall) -> Shell)?
		            ) {
		                self.hall = hall
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let hall: Hall.SafeDIMockConfiguration
		            let safeDIBuilder: ((Hall) -> Shell)?
		        }
		    }
		}
		#endif

		"""#,
		"Types+SafeDIMock.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Inbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shell: Shell.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shell: shell
		            )
		        }

		        var shell: Shell.SafeDIMockConfiguration { __safeDI_storage.shell }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shell: Shell.SafeDIMockConfiguration
		            ) {
		                self.shell = shell
		            }

		            let shell: Shell.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Inbox {
		        func __safeDI_shell(safeDIOverrides: Shell.SafeDIMockConfiguration) -> Shell {
		            let hall: Hall = Hall.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.hall)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(hall) } else { Shell(hall: hall) }
		        }
		        let shell: Shell = __safeDI_shell(safeDIOverrides: safeDIOverrides.shell)
		        return Inbox(shell: shell)
		    }
		}
		#endif

		#if DEBUG
		extension Detail {
		    static func __safeDI_mockBuilder(safeDIOverrides: Detail.SafeDIMockConfiguration) -> Detail {
		        let gauge: Gauge = Gauge.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.gauge)
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(gauge) } else { Detail(gauge: gauge) }
		    }
		}

		extension Frame {
		    static func __safeDI_mockBuilder(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		        let detailBuilder = Instantiator<Detail> {
		            Detail.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.detailBuilder)
		        }
		        let rowBuilder = Instantiator<Row> {
		            Row.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.rowBuilder)
		        }
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(detailBuilder, rowBuilder) } else { Frame(detailBuilder: detailBuilder, rowBuilder: rowBuilder) }
		    }
		}

		extension Gauge {
		    static func __safeDI_mockBuilder(safeDIOverrides: Gauge.SafeDIMockConfiguration) -> Gauge {
		        if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.level) } else { Gauge(level: safeDIOverrides.level) }
		    }
		}

		extension Hall {
		    static func __safeDI_mockBuilder(safeDIOverrides: Hall.SafeDIMockConfiguration) -> Hall {
		        let frame: Frame = Frame.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.frame)
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(frame, safeDIOverrides.title) } else { Hall(frame: frame, title: safeDIOverrides.title) }
		    }
		}

		extension Row {
		    static func __safeDI_mockBuilder(safeDIOverrides: Row.SafeDIMockConfiguration) -> Row {
		        if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.text) } else { Row(text: safeDIOverrides.text) }
		    }
		}
		#endif

		#if DEBUG
		extension Outbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shell: Shell.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shell: shell
		            )
		        }

		        var shell: Shell.SafeDIMockConfiguration { __safeDI_storage.shell }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shell: Shell.SafeDIMockConfiguration
		            ) {
		                self.shell = shell
		            }

		            let shell: Shell.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Outbox {
		        func __safeDI_shell(safeDIOverrides: Shell.SafeDIMockConfiguration) -> Shell {
		            let hall: Hall = Hall.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.hall)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(hall) } else { Shell(hall: hall) }
		        }
		        let shell: Shell = __safeDI_shell(safeDIOverrides: safeDIOverrides.shell)
		        return Outbox(shell: shell)
		    }
		}
		#endif
		"""#,
	]

	private static let markBuilderLoopSharedReversedFixture = #"""
	@Instantiable(generateMock: true)
	public final class Inbox: Instantiable {
	    public init(shell: Shell) { self.shell = shell }
	    @Instantiated let shell: Shell
	}

	@Instantiable(generateMock: true)
	public final class Outbox: Instantiable {
	    public init(shell: Shell) { self.shell = shell }
	    @Instantiated let shell: Shell
	}

	@Instantiable
	public final class Shell: Instantiable {
	    public init(hall: Hall) { self.hall = hall }
	    @Instantiated let hall: Hall
	}

	@Instantiable
	public final class Hall: Instantiable {
	    public init(frame: Frame, title: String = "hall") {
	        self.frame = frame
	        self.title = title
	    }
	    let title: String
	    @Instantiated let frame: Frame
	}

	@Instantiable
	public final class Frame: Instantiable {
	    public init(detailBuilder: Instantiator<Detail>, rowBuilder: Instantiator<Row>) {
	        self.detailBuilder = detailBuilder
	        self.rowBuilder = rowBuilder
	    }
	    @Instantiated let rowBuilder: Instantiator<Row>
	    @Instantiated let detailBuilder: Instantiator<Detail>
	}

	@Instantiable
	public final class Detail: Instantiable {
	    public init(gauge: Gauge) {
	        self.gauge = gauge
	    }
	    @Instantiated let gauge: Gauge
	}

	@Instantiable
	public final class Row: Instantiable {
	    public init(text: String = "row") { self.text = text }
	    let text: String
	}

	@Instantiable
	public final class Gauge: Instantiable {
	    public init(level: Int = 3) { self.level = level }
	    let level: Int
	}

	"""#

	private static let markBuilderLoopSharedReversedExpected: [String: String] = [
		"SafeDIMockConfiguration.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Row {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            text: String = "row",
		            _ safeDIBuilder: ((String) -> Row)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                text: text,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var text: String { __safeDI_storage.text }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((String) -> Row)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                text: String,
		                safeDIBuilder: ((String) -> Row)?
		            ) {
		                self.text = text
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let text: String
		            let safeDIBuilder: ((String) -> Row)?
		        }
		    }
		}

		extension Gauge {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            level: Int = 3,
		            _ safeDIBuilder: ((Int) -> Gauge)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                level: level,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var level: Int { __safeDI_storage.level }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Int) -> Gauge)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                level: Int,
		                safeDIBuilder: ((Int) -> Gauge)?
		            ) {
		                self.level = level
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let level: Int
		            let safeDIBuilder: ((Int) -> Gauge)?
		        }
		    }
		}

		extension Detail {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            gauge: Gauge.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Gauge) -> Detail)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                gauge: gauge,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var gauge: Gauge.SafeDIMockConfiguration { __safeDI_storage.gauge }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Gauge) -> Detail)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                gauge: Gauge.SafeDIMockConfiguration,
		                safeDIBuilder: ((Gauge) -> Detail)?
		            ) {
		                self.gauge = gauge
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let gauge: Gauge.SafeDIMockConfiguration
		            let safeDIBuilder: ((Gauge) -> Detail)?
		        }
		    }
		}

		extension Frame {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            rowBuilder: Row.SafeDIMockConfiguration = .init(),
		            detailBuilder: Detail.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Instantiator<Detail>, Instantiator<Row>) -> Frame)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                rowBuilder: rowBuilder,
		                detailBuilder: detailBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var rowBuilder: Row.SafeDIMockConfiguration { __safeDI_storage.rowBuilder }
		        var detailBuilder: Detail.SafeDIMockConfiguration { __safeDI_storage.detailBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<Detail>, Instantiator<Row>) -> Frame)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                rowBuilder: Row.SafeDIMockConfiguration,
		                detailBuilder: Detail.SafeDIMockConfiguration,
		                safeDIBuilder: ((Instantiator<Detail>, Instantiator<Row>) -> Frame)?
		            ) {
		                self.rowBuilder = rowBuilder
		                self.detailBuilder = detailBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let rowBuilder: Row.SafeDIMockConfiguration
		            let detailBuilder: Detail.SafeDIMockConfiguration
		            let safeDIBuilder: ((Instantiator<Detail>, Instantiator<Row>) -> Frame)?
		        }
		    }
		}

		extension Hall {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            frame: Frame.SafeDIMockConfiguration = .init(),
		            title: String = "hall",
		            _ safeDIBuilder: ((Frame, String) -> Hall)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                frame: frame,
		                title: title,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var frame: Frame.SafeDIMockConfiguration { __safeDI_storage.frame }
		        var title: String { __safeDI_storage.title }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Frame, String) -> Hall)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                frame: Frame.SafeDIMockConfiguration,
		                title: String,
		                safeDIBuilder: ((Frame, String) -> Hall)?
		            ) {
		                self.frame = frame
		                self.title = title
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let frame: Frame.SafeDIMockConfiguration
		            let title: String
		            let safeDIBuilder: ((Frame, String) -> Hall)?
		        }
		    }
		}

		extension Shell {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            hall: Hall.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Hall) -> Shell)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                hall: hall,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var hall: Hall.SafeDIMockConfiguration { __safeDI_storage.hall }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Hall) -> Shell)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                hall: Hall.SafeDIMockConfiguration,
		                safeDIBuilder: ((Hall) -> Shell)?
		            ) {
		                self.hall = hall
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let hall: Hall.SafeDIMockConfiguration
		            let safeDIBuilder: ((Hall) -> Shell)?
		        }
		    }
		}
		#endif

		"""#,
		"Types+SafeDIMock.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Inbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shell: Shell.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shell: shell
		            )
		        }

		        var shell: Shell.SafeDIMockConfiguration { __safeDI_storage.shell }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shell: Shell.SafeDIMockConfiguration
		            ) {
		                self.shell = shell
		            }

		            let shell: Shell.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Inbox {
		        func __safeDI_shell(safeDIOverrides: Shell.SafeDIMockConfiguration) -> Shell {
		            let hall: Hall = Hall.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.hall)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(hall) } else { Shell(hall: hall) }
		        }
		        let shell: Shell = __safeDI_shell(safeDIOverrides: safeDIOverrides.shell)
		        return Inbox(shell: shell)
		    }
		}
		#endif

		#if DEBUG
		extension Detail {
		    static func __safeDI_mockBuilder(safeDIOverrides: Detail.SafeDIMockConfiguration) -> Detail {
		        let gauge: Gauge = Gauge.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.gauge)
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(gauge) } else { Detail(gauge: gauge) }
		    }
		}

		extension Frame {
		    static func __safeDI_mockBuilder(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		        let rowBuilder = Instantiator<Row> {
		            Row.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.rowBuilder)
		        }
		        let detailBuilder = Instantiator<Detail> {
		            Detail.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.detailBuilder)
		        }
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(detailBuilder, rowBuilder) } else { Frame(detailBuilder: detailBuilder, rowBuilder: rowBuilder) }
		    }
		}

		extension Gauge {
		    static func __safeDI_mockBuilder(safeDIOverrides: Gauge.SafeDIMockConfiguration) -> Gauge {
		        if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.level) } else { Gauge(level: safeDIOverrides.level) }
		    }
		}

		extension Hall {
		    static func __safeDI_mockBuilder(safeDIOverrides: Hall.SafeDIMockConfiguration) -> Hall {
		        let frame: Frame = Frame.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.frame)
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(frame, safeDIOverrides.title) } else { Hall(frame: frame, title: safeDIOverrides.title) }
		    }
		}

		extension Row {
		    static func __safeDI_mockBuilder(safeDIOverrides: Row.SafeDIMockConfiguration) -> Row {
		        if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.text) } else { Row(text: safeDIOverrides.text) }
		    }
		}
		#endif

		#if DEBUG
		extension Outbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shell: Shell.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shell: shell
		            )
		        }

		        var shell: Shell.SafeDIMockConfiguration { __safeDI_storage.shell }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shell: Shell.SafeDIMockConfiguration
		            ) {
		                self.shell = shell
		            }

		            let shell: Shell.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Outbox {
		        func __safeDI_shell(safeDIOverrides: Shell.SafeDIMockConfiguration) -> Shell {
		            let hall: Hall = Hall.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.hall)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(hall) } else { Shell(hall: hall) }
		        }
		        let shell: Shell = __safeDI_shell(safeDIOverrides: safeDIOverrides.shell)
		        return Outbox(shell: shell)
		    }
		}
		#endif
		"""#,
	]

	private static let markTwoFormsNestedFixture = #"""
	@Instantiable(generateMock: true)
	public final class Inbox: Instantiable {
	    public init(shell: Shell) { self.shell = shell }
	    @Instantiated let shell: Shell
	}

	@Instantiable(generateMock: true)
	public final class Outbox: Instantiable {
	    public init(shell: Shell) { self.shell = shell }
	    @Instantiated let shell: Shell
	}

	@Instantiable
	public final class Shell: Instantiable {
	    public init(hall: Hall) { self.hall = hall }
	    @Instantiated let hall: Hall
	}

	@Instantiable
	public final class Hall: Instantiable {
	    public init(frame: Frame, title: String = "hall") {
	        self.frame = frame
	        self.title = title
	    }
	    @Instantiated let frame: Frame
	    let title: String
	}

	@Instantiable
	public final class Frame: Instantiable {
	    public init(gauge: Gauge, detail: Detail) {
	        self.gauge = gauge
	        self.detail = detail
	    }
	    @Instantiated let gauge: Gauge
	    @Instantiated let detail: Detail
	}

	@Instantiable
	public final class Detail: Instantiable {
	    public init(gauge: LazilyInstantiated<Gauge>) {
	        self.gauge = gauge
	    }
	    @Instantiated let gauge: LazilyInstantiated<Gauge>
	}

	@Instantiable
	public final class Gauge: Instantiable {
	    public init(level: Int = 3) { self.level = level }
	    let level: Int
	}

	"""#

	private static let markTwoFormsNestedExpected: [String: String] = [
		"SafeDIMockConfiguration.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Gauge {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            level: Int = 3,
		            _ safeDIBuilder: ((Int) -> Gauge)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                level: level,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var level: Int { __safeDI_storage.level }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Int) -> Gauge)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                level: Int,
		                safeDIBuilder: ((Int) -> Gauge)?
		            ) {
		                self.level = level
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let level: Int
		            let safeDIBuilder: ((Int) -> Gauge)?
		        }
		    }
		}

		extension Detail {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            gauge: Gauge.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((LazilyInstantiated<Gauge>) -> Detail)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                gauge: gauge,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var gauge: Gauge.SafeDIMockConfiguration { __safeDI_storage.gauge }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((LazilyInstantiated<Gauge>) -> Detail)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                gauge: Gauge.SafeDIMockConfiguration,
		                safeDIBuilder: ((LazilyInstantiated<Gauge>) -> Detail)?
		            ) {
		                self.gauge = gauge
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let gauge: Gauge.SafeDIMockConfiguration
		            let safeDIBuilder: ((LazilyInstantiated<Gauge>) -> Detail)?
		        }
		    }
		}

		extension Frame {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            gauge: Gauge.SafeDIMockConfiguration = .init(),
		            detail: Detail.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Gauge, Detail) -> Frame)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                gauge: gauge,
		                detail: detail,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var gauge: Gauge.SafeDIMockConfiguration { __safeDI_storage.gauge }
		        var detail: Detail.SafeDIMockConfiguration { __safeDI_storage.detail }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Gauge, Detail) -> Frame)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                gauge: Gauge.SafeDIMockConfiguration,
		                detail: Detail.SafeDIMockConfiguration,
		                safeDIBuilder: ((Gauge, Detail) -> Frame)?
		            ) {
		                self.gauge = gauge
		                self.detail = detail
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let gauge: Gauge.SafeDIMockConfiguration
		            let detail: Detail.SafeDIMockConfiguration
		            let safeDIBuilder: ((Gauge, Detail) -> Frame)?
		        }
		    }
		}

		extension Hall {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            frame: Frame.SafeDIMockConfiguration = .init(),
		            title: String = "hall",
		            _ safeDIBuilder: ((Frame, String) -> Hall)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                frame: frame,
		                title: title,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var frame: Frame.SafeDIMockConfiguration { __safeDI_storage.frame }
		        var title: String { __safeDI_storage.title }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Frame, String) -> Hall)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                frame: Frame.SafeDIMockConfiguration,
		                title: String,
		                safeDIBuilder: ((Frame, String) -> Hall)?
		            ) {
		                self.frame = frame
		                self.title = title
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let frame: Frame.SafeDIMockConfiguration
		            let title: String
		            let safeDIBuilder: ((Frame, String) -> Hall)?
		        }
		    }
		}

		extension Shell {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            hall: Hall.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Hall) -> Shell)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                hall: hall,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var hall: Hall.SafeDIMockConfiguration { __safeDI_storage.hall }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Hall) -> Shell)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                hall: Hall.SafeDIMockConfiguration,
		                safeDIBuilder: ((Hall) -> Shell)?
		            ) {
		                self.hall = hall
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let hall: Hall.SafeDIMockConfiguration
		            let safeDIBuilder: ((Hall) -> Shell)?
		        }
		    }
		}
		#endif

		"""#,
		"Types+SafeDIMock.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Inbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shell: Shell.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shell: shell
		            )
		        }

		        var shell: Shell.SafeDIMockConfiguration { __safeDI_storage.shell }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shell: Shell.SafeDIMockConfiguration
		            ) {
		                self.shell = shell
		            }

		            let shell: Shell.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Inbox {
		        func __safeDI_hall(safeDIOverrides: Hall.SafeDIMockConfiguration) -> Hall {
		            let frame: Frame = __safeDI_frame(safeDIOverrides: safeDIOverrides.frame)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(frame, safeDIOverrides.title) } else { Hall(frame: frame, title: safeDIOverrides.title) }
		        }
		        func __safeDI_frame(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		            let gauge: Gauge = __safeDI_gauge(safeDIOverrides: safeDIOverrides.gauge)
		            let detail: Detail = __safeDI_detail(safeDIOverrides: safeDIOverrides.detail)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(gauge, detail) } else { Frame(gauge: gauge, detail: detail) }
		        }
		        func __safeDI_gauge(safeDIOverrides: Gauge.SafeDIMockConfiguration) -> Gauge {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.level) } else { Gauge(level: safeDIOverrides.level) }
		        }
		        func __safeDI_detail(safeDIOverrides: Detail.SafeDIMockConfiguration) -> Detail {
		            let gauge = LazilyInstantiated<Gauge> {
		                __safeDI_gauge(safeDIOverrides: safeDIOverrides.gauge)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(gauge) } else { Detail(gauge: gauge) }
		        }
		        func __safeDI_shell(safeDIOverrides: Shell.SafeDIMockConfiguration) -> Shell {
		            let hall: Hall = __safeDI_hall(safeDIOverrides: safeDIOverrides.hall)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(hall) } else { Shell(hall: hall) }
		        }
		        let shell: Shell = __safeDI_shell(safeDIOverrides: safeDIOverrides.shell)
		        return Inbox(shell: shell)
		    }
		}
		#endif

		#if DEBUG
		extension Outbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shell: Shell.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shell: shell
		            )
		        }

		        var shell: Shell.SafeDIMockConfiguration { __safeDI_storage.shell }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shell: Shell.SafeDIMockConfiguration
		            ) {
		                self.shell = shell
		            }

		            let shell: Shell.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Outbox {
		        func __safeDI_hall(safeDIOverrides: Hall.SafeDIMockConfiguration) -> Hall {
		            let frame: Frame = __safeDI_frame(safeDIOverrides: safeDIOverrides.frame)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(frame, safeDIOverrides.title) } else { Hall(frame: frame, title: safeDIOverrides.title) }
		        }
		        func __safeDI_frame(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		            let gauge: Gauge = __safeDI_gauge(safeDIOverrides: safeDIOverrides.gauge)
		            let detail: Detail = __safeDI_detail(safeDIOverrides: safeDIOverrides.detail)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(gauge, detail) } else { Frame(gauge: gauge, detail: detail) }
		        }
		        func __safeDI_gauge(safeDIOverrides: Gauge.SafeDIMockConfiguration) -> Gauge {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.level) } else { Gauge(level: safeDIOverrides.level) }
		        }
		        func __safeDI_detail(safeDIOverrides: Detail.SafeDIMockConfiguration) -> Detail {
		            let gauge = LazilyInstantiated<Gauge> {
		                __safeDI_gauge(safeDIOverrides: safeDIOverrides.gauge)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(gauge) } else { Detail(gauge: gauge) }
		        }
		        func __safeDI_shell(safeDIOverrides: Shell.SafeDIMockConfiguration) -> Shell {
		            let hall: Hall = __safeDI_hall(safeDIOverrides: safeDIOverrides.hall)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(hall) } else { Shell(hall: hall) }
		        }
		        let shell: Shell = __safeDI_shell(safeDIOverrides: safeDIOverrides.shell)
		        return Outbox(shell: shell)
		    }
		}
		#endif
		"""#,
	]

	private static let markTwoFormsNestedReversedFixture = #"""
	@Instantiable(generateMock: true)
	public final class Inbox: Instantiable {
	    public init(shell: Shell) { self.shell = shell }
	    @Instantiated let shell: Shell
	}

	@Instantiable(generateMock: true)
	public final class Outbox: Instantiable {
	    public init(shell: Shell) { self.shell = shell }
	    @Instantiated let shell: Shell
	}

	@Instantiable
	public final class Shell: Instantiable {
	    public init(hall: Hall) { self.hall = hall }
	    @Instantiated let hall: Hall
	}

	@Instantiable
	public final class Hall: Instantiable {
	    public init(frame: Frame, title: String = "hall") {
	        self.frame = frame
	        self.title = title
	    }
	    let title: String
	    @Instantiated let frame: Frame
	}

	@Instantiable
	public final class Frame: Instantiable {
	    public init(gauge: Gauge, detail: Detail) {
	        self.gauge = gauge
	        self.detail = detail
	    }
	    @Instantiated let detail: Detail
	    @Instantiated let gauge: Gauge
	}

	@Instantiable
	public final class Detail: Instantiable {
	    public init(gauge: LazilyInstantiated<Gauge>) {
	        self.gauge = gauge
	    }
	    @Instantiated let gauge: LazilyInstantiated<Gauge>
	}

	@Instantiable
	public final class Gauge: Instantiable {
	    public init(level: Int = 3) { self.level = level }
	    let level: Int
	}

	"""#

	private static let markTwoFormsNestedReversedExpected: [String: String] = [
		"SafeDIMockConfiguration.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Gauge {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            level: Int = 3,
		            _ safeDIBuilder: ((Int) -> Gauge)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                level: level,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var level: Int { __safeDI_storage.level }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Int) -> Gauge)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                level: Int,
		                safeDIBuilder: ((Int) -> Gauge)?
		            ) {
		                self.level = level
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let level: Int
		            let safeDIBuilder: ((Int) -> Gauge)?
		        }
		    }
		}

		extension Detail {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            gauge: Gauge.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((LazilyInstantiated<Gauge>) -> Detail)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                gauge: gauge,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var gauge: Gauge.SafeDIMockConfiguration { __safeDI_storage.gauge }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((LazilyInstantiated<Gauge>) -> Detail)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                gauge: Gauge.SafeDIMockConfiguration,
		                safeDIBuilder: ((LazilyInstantiated<Gauge>) -> Detail)?
		            ) {
		                self.gauge = gauge
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let gauge: Gauge.SafeDIMockConfiguration
		            let safeDIBuilder: ((LazilyInstantiated<Gauge>) -> Detail)?
		        }
		    }
		}

		extension Frame {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            detail: Detail.SafeDIMockConfiguration = .init(),
		            gauge: Gauge.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Gauge, Detail) -> Frame)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                detail: detail,
		                gauge: gauge,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var detail: Detail.SafeDIMockConfiguration { __safeDI_storage.detail }
		        var gauge: Gauge.SafeDIMockConfiguration { __safeDI_storage.gauge }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Gauge, Detail) -> Frame)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                detail: Detail.SafeDIMockConfiguration,
		                gauge: Gauge.SafeDIMockConfiguration,
		                safeDIBuilder: ((Gauge, Detail) -> Frame)?
		            ) {
		                self.detail = detail
		                self.gauge = gauge
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let detail: Detail.SafeDIMockConfiguration
		            let gauge: Gauge.SafeDIMockConfiguration
		            let safeDIBuilder: ((Gauge, Detail) -> Frame)?
		        }
		    }
		}

		extension Hall {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            frame: Frame.SafeDIMockConfiguration = .init(),
		            title: String = "hall",
		            _ safeDIBuilder: ((Frame, String) -> Hall)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                frame: frame,
		                title: title,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var frame: Frame.SafeDIMockConfiguration { __safeDI_storage.frame }
		        var title: String { __safeDI_storage.title }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Frame, String) -> Hall)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                frame: Frame.SafeDIMockConfiguration,
		                title: String,
		                safeDIBuilder: ((Frame, String) -> Hall)?
		            ) {
		                self.frame = frame
		                self.title = title
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let frame: Frame.SafeDIMockConfiguration
		            let title: String
		            let safeDIBuilder: ((Frame, String) -> Hall)?
		        }
		    }
		}

		extension Shell {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            hall: Hall.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Hall) -> Shell)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                hall: hall,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var hall: Hall.SafeDIMockConfiguration { __safeDI_storage.hall }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Hall) -> Shell)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                hall: Hall.SafeDIMockConfiguration,
		                safeDIBuilder: ((Hall) -> Shell)?
		            ) {
		                self.hall = hall
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let hall: Hall.SafeDIMockConfiguration
		            let safeDIBuilder: ((Hall) -> Shell)?
		        }
		    }
		}
		#endif

		"""#,
		"Types+SafeDIMock.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Inbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shell: Shell.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shell: shell
		            )
		        }

		        var shell: Shell.SafeDIMockConfiguration { __safeDI_storage.shell }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shell: Shell.SafeDIMockConfiguration
		            ) {
		                self.shell = shell
		            }

		            let shell: Shell.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Inbox {
		        func __safeDI_hall(safeDIOverrides: Hall.SafeDIMockConfiguration) -> Hall {
		            let frame: Frame = __safeDI_frame(safeDIOverrides: safeDIOverrides.frame)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(frame, safeDIOverrides.title) } else { Hall(frame: frame, title: safeDIOverrides.title) }
		        }
		        func __safeDI_frame(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		            let detail: Detail = __safeDI_detail(safeDIOverrides: safeDIOverrides.detail)
		            let gauge: Gauge = __safeDI_gauge(safeDIOverrides: safeDIOverrides.gauge)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(gauge, detail) } else { Frame(gauge: gauge, detail: detail) }
		        }
		        func __safeDI_detail(safeDIOverrides: Detail.SafeDIMockConfiguration) -> Detail {
		            let gauge = LazilyInstantiated<Gauge> {
		                __safeDI_gauge(safeDIOverrides: safeDIOverrides.gauge)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(gauge) } else { Detail(gauge: gauge) }
		        }
		        func __safeDI_gauge(safeDIOverrides: Gauge.SafeDIMockConfiguration) -> Gauge {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.level) } else { Gauge(level: safeDIOverrides.level) }
		        }
		        func __safeDI_shell(safeDIOverrides: Shell.SafeDIMockConfiguration) -> Shell {
		            let hall: Hall = __safeDI_hall(safeDIOverrides: safeDIOverrides.hall)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(hall) } else { Shell(hall: hall) }
		        }
		        let shell: Shell = __safeDI_shell(safeDIOverrides: safeDIOverrides.shell)
		        return Inbox(shell: shell)
		    }
		}
		#endif

		#if DEBUG
		extension Outbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shell: Shell.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shell: shell
		            )
		        }

		        var shell: Shell.SafeDIMockConfiguration { __safeDI_storage.shell }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shell: Shell.SafeDIMockConfiguration
		            ) {
		                self.shell = shell
		            }

		            let shell: Shell.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Outbox {
		        func __safeDI_hall(safeDIOverrides: Hall.SafeDIMockConfiguration) -> Hall {
		            let frame: Frame = __safeDI_frame(safeDIOverrides: safeDIOverrides.frame)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(frame, safeDIOverrides.title) } else { Hall(frame: frame, title: safeDIOverrides.title) }
		        }
		        func __safeDI_frame(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		            let detail: Detail = __safeDI_detail(safeDIOverrides: safeDIOverrides.detail)
		            let gauge: Gauge = __safeDI_gauge(safeDIOverrides: safeDIOverrides.gauge)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(gauge, detail) } else { Frame(gauge: gauge, detail: detail) }
		        }
		        func __safeDI_detail(safeDIOverrides: Detail.SafeDIMockConfiguration) -> Detail {
		            let gauge = LazilyInstantiated<Gauge> {
		                __safeDI_gauge(safeDIOverrides: safeDIOverrides.gauge)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(gauge) } else { Detail(gauge: gauge) }
		        }
		        func __safeDI_gauge(safeDIOverrides: Gauge.SafeDIMockConfiguration) -> Gauge {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.level) } else { Gauge(level: safeDIOverrides.level) }
		        }
		        func __safeDI_shell(safeDIOverrides: Shell.SafeDIMockConfiguration) -> Shell {
		            let hall: Hall = __safeDI_hall(safeDIOverrides: safeDIOverrides.hall)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(hall) } else { Shell(hall: hall) }
		        }
		        let shell: Shell = __safeDI_shell(safeDIOverrides: safeDIOverrides.shell)
		        return Outbox(shell: shell)
		    }
		}
		#endif
		"""#,
	]

	private static let markTwoFormsSharedFixture = #"""
	@Instantiable(generateMock: true)
	public final class Inbox: Instantiable {
	    public init(shell: Shell) { self.shell = shell }
	    @Instantiated let shell: Shell
	}

	@Instantiable(generateMock: true)
	public final class Outbox: Instantiable {
	    public init(shell: Shell) { self.shell = shell }
	    @Instantiated let shell: Shell
	}

	@Instantiable
	public final class Shell: Instantiable {
	    public init(hall: Hall) { self.hall = hall }
	    @Instantiated let hall: Hall
	}

	@Instantiable
	public final class Hall: Instantiable {
	    public init(frame: Frame, title: String = "hall") {
	        self.frame = frame
	        self.title = title
	    }
	    @Instantiated let frame: Frame
	    let title: String
	}

	@Instantiable
	public final class Frame: Instantiable {
	    public init(gauge: Gauge, detail: Detail) {
	        self.gauge = gauge
	        self.detail = detail
	    }
	    @Instantiated let gauge: Gauge
	    @Instantiated let detail: Detail
	}

	@Instantiable
	public final class Detail: Instantiable {
	    public init(lazyGauge: LazilyInstantiated<Gauge>) {
	        self.lazyGauge = lazyGauge
	    }
	    @Instantiated let lazyGauge: LazilyInstantiated<Gauge>
	}

	@Instantiable
	public final class Gauge: Instantiable {
	    public init(level: Int = 3) { self.level = level }
	    let level: Int
	}

	"""#

	private static let markTwoFormsSharedExpected: [String: String] = [
		"SafeDIMockConfiguration.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Gauge {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            level: Int = 3,
		            _ safeDIBuilder: ((Int) -> Gauge)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                level: level,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var level: Int { __safeDI_storage.level }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Int) -> Gauge)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                level: Int,
		                safeDIBuilder: ((Int) -> Gauge)?
		            ) {
		                self.level = level
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let level: Int
		            let safeDIBuilder: ((Int) -> Gauge)?
		        }
		    }
		}

		extension Detail {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            lazyGauge: Gauge.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((LazilyInstantiated<Gauge>) -> Detail)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                lazyGauge: lazyGauge,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var lazyGauge: Gauge.SafeDIMockConfiguration { __safeDI_storage.lazyGauge }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((LazilyInstantiated<Gauge>) -> Detail)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                lazyGauge: Gauge.SafeDIMockConfiguration,
		                safeDIBuilder: ((LazilyInstantiated<Gauge>) -> Detail)?
		            ) {
		                self.lazyGauge = lazyGauge
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let lazyGauge: Gauge.SafeDIMockConfiguration
		            let safeDIBuilder: ((LazilyInstantiated<Gauge>) -> Detail)?
		        }
		    }
		}

		extension Frame {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            gauge: Gauge.SafeDIMockConfiguration = .init(),
		            detail: Detail.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Gauge, Detail) -> Frame)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                gauge: gauge,
		                detail: detail,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var gauge: Gauge.SafeDIMockConfiguration { __safeDI_storage.gauge }
		        var detail: Detail.SafeDIMockConfiguration { __safeDI_storage.detail }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Gauge, Detail) -> Frame)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                gauge: Gauge.SafeDIMockConfiguration,
		                detail: Detail.SafeDIMockConfiguration,
		                safeDIBuilder: ((Gauge, Detail) -> Frame)?
		            ) {
		                self.gauge = gauge
		                self.detail = detail
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let gauge: Gauge.SafeDIMockConfiguration
		            let detail: Detail.SafeDIMockConfiguration
		            let safeDIBuilder: ((Gauge, Detail) -> Frame)?
		        }
		    }
		}

		extension Hall {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            frame: Frame.SafeDIMockConfiguration = .init(),
		            title: String = "hall",
		            _ safeDIBuilder: ((Frame, String) -> Hall)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                frame: frame,
		                title: title,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var frame: Frame.SafeDIMockConfiguration { __safeDI_storage.frame }
		        var title: String { __safeDI_storage.title }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Frame, String) -> Hall)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                frame: Frame.SafeDIMockConfiguration,
		                title: String,
		                safeDIBuilder: ((Frame, String) -> Hall)?
		            ) {
		                self.frame = frame
		                self.title = title
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let frame: Frame.SafeDIMockConfiguration
		            let title: String
		            let safeDIBuilder: ((Frame, String) -> Hall)?
		        }
		    }
		}

		extension Shell {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            hall: Hall.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Hall) -> Shell)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                hall: hall,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var hall: Hall.SafeDIMockConfiguration { __safeDI_storage.hall }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Hall) -> Shell)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                hall: Hall.SafeDIMockConfiguration,
		                safeDIBuilder: ((Hall) -> Shell)?
		            ) {
		                self.hall = hall
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let hall: Hall.SafeDIMockConfiguration
		            let safeDIBuilder: ((Hall) -> Shell)?
		        }
		    }
		}
		#endif

		"""#,
		"Types+SafeDIMock.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Inbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shell: Shell.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shell: shell
		            )
		        }

		        var shell: Shell.SafeDIMockConfiguration { __safeDI_storage.shell }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shell: Shell.SafeDIMockConfiguration
		            ) {
		                self.shell = shell
		            }

		            let shell: Shell.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Inbox {
		        func __safeDI_shell(safeDIOverrides: Shell.SafeDIMockConfiguration) -> Shell {
		            let hall: Hall = Hall.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.hall)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(hall) } else { Shell(hall: hall) }
		        }
		        let shell: Shell = __safeDI_shell(safeDIOverrides: safeDIOverrides.shell)
		        return Inbox(shell: shell)
		    }
		}
		#endif

		#if DEBUG
		extension Detail {
		    static func __safeDI_mockBuilder(safeDIOverrides: Detail.SafeDIMockConfiguration) -> Detail {
		        let lazyGauge = LazilyInstantiated<Gauge> {
		            Gauge.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.lazyGauge)
		        }
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(lazyGauge) } else { Detail(lazyGauge: lazyGauge) }
		    }
		}

		extension Frame {
		    static func __safeDI_mockBuilder(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		        let gauge: Gauge = Gauge.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.gauge)
		        let detail: Detail = Detail.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.detail)
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(gauge, detail) } else { Frame(gauge: gauge, detail: detail) }
		    }
		}

		extension Gauge {
		    static func __safeDI_mockBuilder(safeDIOverrides: Gauge.SafeDIMockConfiguration) -> Gauge {
		        if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.level) } else { Gauge(level: safeDIOverrides.level) }
		    }
		}

		extension Hall {
		    static func __safeDI_mockBuilder(safeDIOverrides: Hall.SafeDIMockConfiguration) -> Hall {
		        let frame: Frame = Frame.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.frame)
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(frame, safeDIOverrides.title) } else { Hall(frame: frame, title: safeDIOverrides.title) }
		    }
		}
		#endif

		#if DEBUG
		extension Outbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shell: Shell.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shell: shell
		            )
		        }

		        var shell: Shell.SafeDIMockConfiguration { __safeDI_storage.shell }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shell: Shell.SafeDIMockConfiguration
		            ) {
		                self.shell = shell
		            }

		            let shell: Shell.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Outbox {
		        func __safeDI_shell(safeDIOverrides: Shell.SafeDIMockConfiguration) -> Shell {
		            let hall: Hall = Hall.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.hall)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(hall) } else { Shell(hall: hall) }
		        }
		        let shell: Shell = __safeDI_shell(safeDIOverrides: safeDIOverrides.shell)
		        return Outbox(shell: shell)
		    }
		}
		#endif
		"""#,
	]

	private static let markTwoFormsSharedReversedFixture = #"""
	@Instantiable(generateMock: true)
	public final class Inbox: Instantiable {
	    public init(shell: Shell) { self.shell = shell }
	    @Instantiated let shell: Shell
	}

	@Instantiable(generateMock: true)
	public final class Outbox: Instantiable {
	    public init(shell: Shell) { self.shell = shell }
	    @Instantiated let shell: Shell
	}

	@Instantiable
	public final class Shell: Instantiable {
	    public init(hall: Hall) { self.hall = hall }
	    @Instantiated let hall: Hall
	}

	@Instantiable
	public final class Hall: Instantiable {
	    public init(frame: Frame, title: String = "hall") {
	        self.frame = frame
	        self.title = title
	    }
	    let title: String
	    @Instantiated let frame: Frame
	}

	@Instantiable
	public final class Frame: Instantiable {
	    public init(gauge: Gauge, detail: Detail) {
	        self.gauge = gauge
	        self.detail = detail
	    }
	    @Instantiated let detail: Detail
	    @Instantiated let gauge: Gauge
	}

	@Instantiable
	public final class Detail: Instantiable {
	    public init(lazyGauge: LazilyInstantiated<Gauge>) {
	        self.lazyGauge = lazyGauge
	    }
	    @Instantiated let lazyGauge: LazilyInstantiated<Gauge>
	}

	@Instantiable
	public final class Gauge: Instantiable {
	    public init(level: Int = 3) { self.level = level }
	    let level: Int
	}

	"""#

	private static let markTwoFormsSharedReversedExpected: [String: String] = [
		"SafeDIMockConfiguration.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Gauge {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            level: Int = 3,
		            _ safeDIBuilder: ((Int) -> Gauge)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                level: level,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var level: Int { __safeDI_storage.level }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Int) -> Gauge)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                level: Int,
		                safeDIBuilder: ((Int) -> Gauge)?
		            ) {
		                self.level = level
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let level: Int
		            let safeDIBuilder: ((Int) -> Gauge)?
		        }
		    }
		}

		extension Detail {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            lazyGauge: Gauge.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((LazilyInstantiated<Gauge>) -> Detail)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                lazyGauge: lazyGauge,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var lazyGauge: Gauge.SafeDIMockConfiguration { __safeDI_storage.lazyGauge }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((LazilyInstantiated<Gauge>) -> Detail)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                lazyGauge: Gauge.SafeDIMockConfiguration,
		                safeDIBuilder: ((LazilyInstantiated<Gauge>) -> Detail)?
		            ) {
		                self.lazyGauge = lazyGauge
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let lazyGauge: Gauge.SafeDIMockConfiguration
		            let safeDIBuilder: ((LazilyInstantiated<Gauge>) -> Detail)?
		        }
		    }
		}

		extension Frame {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            detail: Detail.SafeDIMockConfiguration = .init(),
		            gauge: Gauge.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Gauge, Detail) -> Frame)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                detail: detail,
		                gauge: gauge,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var detail: Detail.SafeDIMockConfiguration { __safeDI_storage.detail }
		        var gauge: Gauge.SafeDIMockConfiguration { __safeDI_storage.gauge }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Gauge, Detail) -> Frame)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                detail: Detail.SafeDIMockConfiguration,
		                gauge: Gauge.SafeDIMockConfiguration,
		                safeDIBuilder: ((Gauge, Detail) -> Frame)?
		            ) {
		                self.detail = detail
		                self.gauge = gauge
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let detail: Detail.SafeDIMockConfiguration
		            let gauge: Gauge.SafeDIMockConfiguration
		            let safeDIBuilder: ((Gauge, Detail) -> Frame)?
		        }
		    }
		}

		extension Hall {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            frame: Frame.SafeDIMockConfiguration = .init(),
		            title: String = "hall",
		            _ safeDIBuilder: ((Frame, String) -> Hall)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                frame: frame,
		                title: title,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var frame: Frame.SafeDIMockConfiguration { __safeDI_storage.frame }
		        var title: String { __safeDI_storage.title }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Frame, String) -> Hall)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                frame: Frame.SafeDIMockConfiguration,
		                title: String,
		                safeDIBuilder: ((Frame, String) -> Hall)?
		            ) {
		                self.frame = frame
		                self.title = title
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let frame: Frame.SafeDIMockConfiguration
		            let title: String
		            let safeDIBuilder: ((Frame, String) -> Hall)?
		        }
		    }
		}

		extension Shell {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            hall: Hall.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Hall) -> Shell)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                hall: hall,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var hall: Hall.SafeDIMockConfiguration { __safeDI_storage.hall }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Hall) -> Shell)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                hall: Hall.SafeDIMockConfiguration,
		                safeDIBuilder: ((Hall) -> Shell)?
		            ) {
		                self.hall = hall
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let hall: Hall.SafeDIMockConfiguration
		            let safeDIBuilder: ((Hall) -> Shell)?
		        }
		    }
		}
		#endif

		"""#,
		"Types+SafeDIMock.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Inbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shell: Shell.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shell: shell
		            )
		        }

		        var shell: Shell.SafeDIMockConfiguration { __safeDI_storage.shell }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shell: Shell.SafeDIMockConfiguration
		            ) {
		                self.shell = shell
		            }

		            let shell: Shell.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Inbox {
		        func __safeDI_shell(safeDIOverrides: Shell.SafeDIMockConfiguration) -> Shell {
		            let hall: Hall = Hall.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.hall)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(hall) } else { Shell(hall: hall) }
		        }
		        let shell: Shell = __safeDI_shell(safeDIOverrides: safeDIOverrides.shell)
		        return Inbox(shell: shell)
		    }
		}
		#endif

		#if DEBUG
		extension Detail {
		    static func __safeDI_mockBuilder(safeDIOverrides: Detail.SafeDIMockConfiguration) -> Detail {
		        let lazyGauge = LazilyInstantiated<Gauge> {
		            Gauge.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.lazyGauge)
		        }
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(lazyGauge) } else { Detail(lazyGauge: lazyGauge) }
		    }
		}

		extension Frame {
		    static func __safeDI_mockBuilder(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		        let detail: Detail = Detail.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.detail)
		        let gauge: Gauge = Gauge.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.gauge)
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(gauge, detail) } else { Frame(gauge: gauge, detail: detail) }
		    }
		}

		extension Gauge {
		    static func __safeDI_mockBuilder(safeDIOverrides: Gauge.SafeDIMockConfiguration) -> Gauge {
		        if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.level) } else { Gauge(level: safeDIOverrides.level) }
		    }
		}

		extension Hall {
		    static func __safeDI_mockBuilder(safeDIOverrides: Hall.SafeDIMockConfiguration) -> Hall {
		        let frame: Frame = Frame.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.frame)
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(frame, safeDIOverrides.title) } else { Hall(frame: frame, title: safeDIOverrides.title) }
		    }
		}
		#endif

		#if DEBUG
		extension Outbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shell: Shell.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shell: shell
		            )
		        }

		        var shell: Shell.SafeDIMockConfiguration { __safeDI_storage.shell }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shell: Shell.SafeDIMockConfiguration
		            ) {
		                self.shell = shell
		            }

		            let shell: Shell.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Outbox {
		        func __safeDI_shell(safeDIOverrides: Shell.SafeDIMockConfiguration) -> Shell {
		            let hall: Hall = Hall.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.hall)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(hall) } else { Shell(hall: hall) }
		        }
		        let shell: Shell = __safeDI_shell(safeDIOverrides: safeDIOverrides.shell)
		        return Outbox(shell: shell)
		    }
		}
		#endif
		"""#,
	]

	private static let markOnlyIfAvailableNestedFixture = #"""
	@Instantiable(generateMock: true)
	public final class Inbox: Instantiable {
	    public init(shell: Shell) { self.shell = shell }
	    @Instantiated let shell: Shell
	}

	@Instantiable(generateMock: true)
	public final class Outbox: Instantiable {
	    public init(shell: Shell) { self.shell = shell }
	    @Instantiated let shell: Shell
	}

	@Instantiable
	public final class Shell: Instantiable {
	    public init(hall: Hall) { self.hall = hall }
	    @Instantiated let hall: Hall
	}

	@Instantiable
	public final class Hall: Instantiable {
	    public init(frame: Frame, title: String = "hall") {
	        self.frame = frame
	        self.title = title
	    }
	    @Instantiated let frame: Frame
	    let title: String
	}

	@Instantiable
	public final class Frame: Instantiable {
	    public init(detail: Detail, token: Token) {
	        self.detail = detail
	        self.token = token
	    }
	    @Instantiated let detail: Detail
	    @Instantiated let token: Token
	}

	@Instantiable
	public final class Detail: Instantiable {
	    public init(token: Token?, gauge: Gauge) {
	        self.token = token
	        self.gauge = gauge
	    }
	    @Received(onlyIfAvailable: true) let token: Token?
	    @Instantiated let gauge: Gauge
	}

	@Instantiable
	public final class Badge: Instantiable {
	    public init(token: Token) { self.token = token }
	    @Received let token: Token
	}

	@Instantiable(generateMock: true)
	public final class Sidebar: Instantiable {
	    public init(token: Token, badge: Badge) {
	        self.token = token
	        self.badge = badge
	    }
	    @Instantiated let token: Token
	    @Instantiated let badge: Badge
	}

	@Instantiable
	public final class Token: Instantiable {
	    public init() {}
	}

	@Instantiable
	public final class Gauge: Instantiable {
	    public init(level: Int = 3) { self.level = level }
	    let level: Int
	}

	"""#

	private static let markOnlyIfAvailableNestedExpected: [String: String] = [
		"SafeDIMockConfiguration.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Gauge {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            level: Int = 3,
		            _ safeDIBuilder: ((Int) -> Gauge)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                level: level,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var level: Int { __safeDI_storage.level }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Int) -> Gauge)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                level: Int,
		                safeDIBuilder: ((Int) -> Gauge)?
		            ) {
		                self.level = level
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let level: Int
		            let safeDIBuilder: ((Int) -> Gauge)?
		        }
		    }
		}

		extension Detail {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            gauge: Gauge.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Token?, Gauge) -> Detail)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                gauge: gauge,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var gauge: Gauge.SafeDIMockConfiguration { __safeDI_storage.gauge }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Token?, Gauge) -> Detail)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                gauge: Gauge.SafeDIMockConfiguration,
		                safeDIBuilder: ((Token?, Gauge) -> Detail)?
		            ) {
		                self.gauge = gauge
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let gauge: Gauge.SafeDIMockConfiguration
		            let safeDIBuilder: ((Token?, Gauge) -> Detail)?
		        }
		    }
		}

		extension Frame {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            token: (() -> Token)? = nil,
		            detail: Detail.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Detail, Token) -> Frame)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                token: token,
		                detail: detail,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var token: (() -> Token)? { __safeDI_storage.token }
		        var detail: Detail.SafeDIMockConfiguration { __safeDI_storage.detail }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Detail, Token) -> Frame)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                token: (() -> Token)?,
		                detail: Detail.SafeDIMockConfiguration,
		                safeDIBuilder: ((Detail, Token) -> Frame)?
		            ) {
		                self.token = token
		                self.detail = detail
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let token: (() -> Token)?
		            let detail: Detail.SafeDIMockConfiguration
		            let safeDIBuilder: ((Detail, Token) -> Frame)?
		        }
		    }
		}

		extension Hall {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            frame: Frame.SafeDIMockConfiguration = .init(),
		            title: String = "hall",
		            _ safeDIBuilder: ((Frame, String) -> Hall)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                frame: frame,
		                title: title,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var frame: Frame.SafeDIMockConfiguration { __safeDI_storage.frame }
		        var title: String { __safeDI_storage.title }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Frame, String) -> Hall)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                frame: Frame.SafeDIMockConfiguration,
		                title: String,
		                safeDIBuilder: ((Frame, String) -> Hall)?
		            ) {
		                self.frame = frame
		                self.title = title
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let frame: Frame.SafeDIMockConfiguration
		            let title: String
		            let safeDIBuilder: ((Frame, String) -> Hall)?
		        }
		    }
		}

		extension Shell {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            hall: Hall.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Hall) -> Shell)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                hall: hall,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var hall: Hall.SafeDIMockConfiguration { __safeDI_storage.hall }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Hall) -> Shell)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                hall: Hall.SafeDIMockConfiguration,
		                safeDIBuilder: ((Hall) -> Shell)?
		            ) {
		                self.hall = hall
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let hall: Hall.SafeDIMockConfiguration
		            let safeDIBuilder: ((Hall) -> Shell)?
		        }
		    }
		}
		#endif

		"""#,
		"Types+SafeDIMock.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Inbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shell: Shell.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shell: shell
		            )
		        }

		        var shell: Shell.SafeDIMockConfiguration { __safeDI_storage.shell }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shell: Shell.SafeDIMockConfiguration
		            ) {
		                self.shell = shell
		            }

		            let shell: Shell.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Inbox {
		        func __safeDI_hall(safeDIOverrides: Hall.SafeDIMockConfiguration) -> Hall {
		            let frame: Frame = __safeDI_frame(safeDIOverrides: safeDIOverrides.frame)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(frame, safeDIOverrides.title) } else { Hall(frame: frame, title: safeDIOverrides.title) }
		        }
		        func __safeDI_frame(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		            let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Token() }
		            let detail: Detail = __safeDI_detail(token: token, safeDIOverrides: safeDIOverrides.detail)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(detail, token) } else { Frame(detail: detail, token: token) }
		        }
		        func __safeDI_detail(token: Token?, safeDIOverrides: Detail.SafeDIMockConfiguration) -> Detail {
		            let gauge: Gauge = Gauge.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.gauge)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, gauge) } else { Detail(token: token, gauge: gauge) }
		        }
		        func __safeDI_shell(safeDIOverrides: Shell.SafeDIMockConfiguration) -> Shell {
		            let hall: Hall = __safeDI_hall(safeDIOverrides: safeDIOverrides.hall)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(hall) } else { Shell(hall: hall) }
		        }
		        let shell: Shell = __safeDI_shell(safeDIOverrides: safeDIOverrides.shell)
		        return Inbox(shell: shell)
		    }
		}
		#endif

		#if DEBUG
		extension Gauge {
		    static func __safeDI_mockBuilder(safeDIOverrides: Gauge.SafeDIMockConfiguration) -> Gauge {
		        if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.level) } else { Gauge(level: safeDIOverrides.level) }
		    }
		}
		#endif

		#if DEBUG
		extension Outbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shell: Shell.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shell: shell
		            )
		        }

		        var shell: Shell.SafeDIMockConfiguration { __safeDI_storage.shell }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shell: Shell.SafeDIMockConfiguration
		            ) {
		                self.shell = shell
		            }

		            let shell: Shell.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Outbox {
		        func __safeDI_hall(safeDIOverrides: Hall.SafeDIMockConfiguration) -> Hall {
		            let frame: Frame = __safeDI_frame(safeDIOverrides: safeDIOverrides.frame)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(frame, safeDIOverrides.title) } else { Hall(frame: frame, title: safeDIOverrides.title) }
		        }
		        func __safeDI_frame(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		            let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Token() }
		            let detail: Detail = __safeDI_detail(token: token, safeDIOverrides: safeDIOverrides.detail)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(detail, token) } else { Frame(detail: detail, token: token) }
		        }
		        func __safeDI_detail(token: Token?, safeDIOverrides: Detail.SafeDIMockConfiguration) -> Detail {
		            let gauge: Gauge = Gauge.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.gauge)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, gauge) } else { Detail(token: token, gauge: gauge) }
		        }
		        func __safeDI_shell(safeDIOverrides: Shell.SafeDIMockConfiguration) -> Shell {
		            let hall: Hall = __safeDI_hall(safeDIOverrides: safeDIOverrides.hall)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(hall) } else { Shell(hall: hall) }
		        }
		        let shell: Shell = __safeDI_shell(safeDIOverrides: safeDIOverrides.shell)
		        return Outbox(shell: shell)
		    }
		}
		#endif

		#if DEBUG
		extension Sidebar {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            token: (() -> Token)? = nil,
		            badge: ((Token) -> Badge)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                token: token,
		                badge: badge
		            )
		        }

		        var token: (() -> Token)? { __safeDI_storage.token }
		        var badge: ((Token) -> Badge)? { __safeDI_storage.badge }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                token: (() -> Token)?,
		                badge: ((Token) -> Badge)?
		            ) {
		                self.token = token
		                self.badge = badge
		            }

		            let token: (() -> Token)?
		            let badge: ((Token) -> Badge)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Sidebar {
		        let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Token() }
		        let badge = if let safeDIBuilder = safeDIOverrides.badge { safeDIBuilder(token) } else { Badge(token: token) }
		        return Sidebar(token: token, badge: badge)
		    }
		}
		#endif
		"""#,
	]

	private static let markOnlyIfAvailableNestedReversedFixture = #"""
	@Instantiable(generateMock: true)
	public final class Inbox: Instantiable {
	    public init(shell: Shell) { self.shell = shell }
	    @Instantiated let shell: Shell
	}

	@Instantiable(generateMock: true)
	public final class Outbox: Instantiable {
	    public init(shell: Shell) { self.shell = shell }
	    @Instantiated let shell: Shell
	}

	@Instantiable
	public final class Shell: Instantiable {
	    public init(hall: Hall) { self.hall = hall }
	    @Instantiated let hall: Hall
	}

	@Instantiable
	public final class Hall: Instantiable {
	    public init(frame: Frame, title: String = "hall") {
	        self.frame = frame
	        self.title = title
	    }
	    let title: String
	    @Instantiated let frame: Frame
	}

	@Instantiable
	public final class Frame: Instantiable {
	    public init(detail: Detail, token: Token) {
	        self.detail = detail
	        self.token = token
	    }
	    @Instantiated let token: Token
	    @Instantiated let detail: Detail
	}

	@Instantiable
	public final class Detail: Instantiable {
	    public init(token: Token?, gauge: Gauge) {
	        self.token = token
	        self.gauge = gauge
	    }
	    @Instantiated let gauge: Gauge
	    @Received(onlyIfAvailable: true) let token: Token?
	}

	@Instantiable
	public final class Badge: Instantiable {
	    public init(token: Token) { self.token = token }
	    @Received let token: Token
	}

	@Instantiable(generateMock: true)
	public final class Sidebar: Instantiable {
	    public init(token: Token, badge: Badge) {
	        self.token = token
	        self.badge = badge
	    }
	    @Instantiated let badge: Badge
	    @Instantiated let token: Token
	}

	@Instantiable
	public final class Token: Instantiable {
	    public init() {}
	}

	@Instantiable
	public final class Gauge: Instantiable {
	    public init(level: Int = 3) { self.level = level }
	    let level: Int
	}

	"""#

	private static let markOnlyIfAvailableNestedReversedExpected: [String: String] = [
		"SafeDIMockConfiguration.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Gauge {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            level: Int = 3,
		            _ safeDIBuilder: ((Int) -> Gauge)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                level: level,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var level: Int { __safeDI_storage.level }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Int) -> Gauge)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                level: Int,
		                safeDIBuilder: ((Int) -> Gauge)?
		            ) {
		                self.level = level
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let level: Int
		            let safeDIBuilder: ((Int) -> Gauge)?
		        }
		    }
		}

		extension Detail {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            gauge: Gauge.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Token?, Gauge) -> Detail)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                gauge: gauge,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var gauge: Gauge.SafeDIMockConfiguration { __safeDI_storage.gauge }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Token?, Gauge) -> Detail)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                gauge: Gauge.SafeDIMockConfiguration,
		                safeDIBuilder: ((Token?, Gauge) -> Detail)?
		            ) {
		                self.gauge = gauge
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let gauge: Gauge.SafeDIMockConfiguration
		            let safeDIBuilder: ((Token?, Gauge) -> Detail)?
		        }
		    }
		}

		extension Frame {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            token: (() -> Token)? = nil,
		            detail: Detail.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Detail, Token) -> Frame)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                token: token,
		                detail: detail,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var token: (() -> Token)? { __safeDI_storage.token }
		        var detail: Detail.SafeDIMockConfiguration { __safeDI_storage.detail }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Detail, Token) -> Frame)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                token: (() -> Token)?,
		                detail: Detail.SafeDIMockConfiguration,
		                safeDIBuilder: ((Detail, Token) -> Frame)?
		            ) {
		                self.token = token
		                self.detail = detail
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let token: (() -> Token)?
		            let detail: Detail.SafeDIMockConfiguration
		            let safeDIBuilder: ((Detail, Token) -> Frame)?
		        }
		    }
		}

		extension Hall {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            frame: Frame.SafeDIMockConfiguration = .init(),
		            title: String = "hall",
		            _ safeDIBuilder: ((Frame, String) -> Hall)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                frame: frame,
		                title: title,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var frame: Frame.SafeDIMockConfiguration { __safeDI_storage.frame }
		        var title: String { __safeDI_storage.title }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Frame, String) -> Hall)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                frame: Frame.SafeDIMockConfiguration,
		                title: String,
		                safeDIBuilder: ((Frame, String) -> Hall)?
		            ) {
		                self.frame = frame
		                self.title = title
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let frame: Frame.SafeDIMockConfiguration
		            let title: String
		            let safeDIBuilder: ((Frame, String) -> Hall)?
		        }
		    }
		}

		extension Shell {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            hall: Hall.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Hall) -> Shell)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                hall: hall,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var hall: Hall.SafeDIMockConfiguration { __safeDI_storage.hall }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Hall) -> Shell)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                hall: Hall.SafeDIMockConfiguration,
		                safeDIBuilder: ((Hall) -> Shell)?
		            ) {
		                self.hall = hall
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let hall: Hall.SafeDIMockConfiguration
		            let safeDIBuilder: ((Hall) -> Shell)?
		        }
		    }
		}
		#endif

		"""#,
		"Types+SafeDIMock.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Inbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shell: Shell.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shell: shell
		            )
		        }

		        var shell: Shell.SafeDIMockConfiguration { __safeDI_storage.shell }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shell: Shell.SafeDIMockConfiguration
		            ) {
		                self.shell = shell
		            }

		            let shell: Shell.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Inbox {
		        func __safeDI_hall(safeDIOverrides: Hall.SafeDIMockConfiguration) -> Hall {
		            let frame: Frame = __safeDI_frame(safeDIOverrides: safeDIOverrides.frame)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(frame, safeDIOverrides.title) } else { Hall(frame: frame, title: safeDIOverrides.title) }
		        }
		        func __safeDI_frame(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		            let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Token() }
		            let detail: Detail = __safeDI_detail(token: token, safeDIOverrides: safeDIOverrides.detail)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(detail, token) } else { Frame(detail: detail, token: token) }
		        }
		        func __safeDI_detail(token: Token?, safeDIOverrides: Detail.SafeDIMockConfiguration) -> Detail {
		            let gauge: Gauge = Gauge.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.gauge)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, gauge) } else { Detail(token: token, gauge: gauge) }
		        }
		        func __safeDI_shell(safeDIOverrides: Shell.SafeDIMockConfiguration) -> Shell {
		            let hall: Hall = __safeDI_hall(safeDIOverrides: safeDIOverrides.hall)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(hall) } else { Shell(hall: hall) }
		        }
		        let shell: Shell = __safeDI_shell(safeDIOverrides: safeDIOverrides.shell)
		        return Inbox(shell: shell)
		    }
		}
		#endif

		#if DEBUG
		extension Gauge {
		    static func __safeDI_mockBuilder(safeDIOverrides: Gauge.SafeDIMockConfiguration) -> Gauge {
		        if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.level) } else { Gauge(level: safeDIOverrides.level) }
		    }
		}
		#endif

		#if DEBUG
		extension Outbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shell: Shell.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shell: shell
		            )
		        }

		        var shell: Shell.SafeDIMockConfiguration { __safeDI_storage.shell }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shell: Shell.SafeDIMockConfiguration
		            ) {
		                self.shell = shell
		            }

		            let shell: Shell.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Outbox {
		        func __safeDI_hall(safeDIOverrides: Hall.SafeDIMockConfiguration) -> Hall {
		            let frame: Frame = __safeDI_frame(safeDIOverrides: safeDIOverrides.frame)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(frame, safeDIOverrides.title) } else { Hall(frame: frame, title: safeDIOverrides.title) }
		        }
		        func __safeDI_frame(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		            let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Token() }
		            let detail: Detail = __safeDI_detail(token: token, safeDIOverrides: safeDIOverrides.detail)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(detail, token) } else { Frame(detail: detail, token: token) }
		        }
		        func __safeDI_detail(token: Token?, safeDIOverrides: Detail.SafeDIMockConfiguration) -> Detail {
		            let gauge: Gauge = Gauge.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.gauge)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, gauge) } else { Detail(token: token, gauge: gauge) }
		        }
		        func __safeDI_shell(safeDIOverrides: Shell.SafeDIMockConfiguration) -> Shell {
		            let hall: Hall = __safeDI_hall(safeDIOverrides: safeDIOverrides.hall)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(hall) } else { Shell(hall: hall) }
		        }
		        let shell: Shell = __safeDI_shell(safeDIOverrides: safeDIOverrides.shell)
		        return Outbox(shell: shell)
		    }
		}
		#endif

		#if DEBUG
		extension Sidebar {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            token: (() -> Token)? = nil,
		            badge: ((Token) -> Badge)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                token: token,
		                badge: badge
		            )
		        }

		        var token: (() -> Token)? { __safeDI_storage.token }
		        var badge: ((Token) -> Badge)? { __safeDI_storage.badge }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                token: (() -> Token)?,
		                badge: ((Token) -> Badge)?
		            ) {
		                self.token = token
		                self.badge = badge
		            }

		            let token: (() -> Token)?
		            let badge: ((Token) -> Badge)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Sidebar {
		        let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Token() }
		        let badge = if let safeDIBuilder = safeDIOverrides.badge { safeDIBuilder(token) } else { Badge(token: token) }
		        return Sidebar(token: token, badge: badge)
		    }
		}
		#endif
		"""#,
	]

	private static let markOnlyIfAvailableSharedFixture = #"""
	@Instantiable(generateMock: true)
	public final class Inbox: Instantiable {
	    public init(shell: Shell) { self.shell = shell }
	    @Instantiated let shell: Shell
	}

	@Instantiable(generateMock: true)
	public final class Outbox: Instantiable {
	    public init(shell: Shell) { self.shell = shell }
	    @Instantiated let shell: Shell
	}

	@Instantiable
	public final class Shell: Instantiable {
	    public init(hall: Hall) { self.hall = hall }
	    @Instantiated let hall: Hall
	}

	@Instantiable
	public final class Hall: Instantiable {
	    public init(frame: Frame, title: String = "hall") {
	        self.frame = frame
	        self.title = title
	    }
	    @Instantiated let frame: Frame
	    let title: String
	}

	@Instantiable
	public final class Frame: Instantiable {
	    public init(detail: Detail, token: Token) {
	        self.detail = detail
	        self.token = token
	    }
	    @Instantiated let detail: Detail
	    @Instantiated let token: Token
	}

	@Instantiable
	public final class Detail: Instantiable {
	    public init(token: Token?, gauge: Gauge) {
	        self.token = token
	        self.gauge = gauge
	    }
	    @Received(onlyIfAvailable: true) let token: Token?
	    @Instantiated let gauge: Gauge
	}

	@Instantiable
	public final class Badge: Instantiable {
	    public init(token: Token?) { self.token = token }
	    @Received(onlyIfAvailable: true) let token: Token?
	}

	@Instantiable(generateMock: true)
	public final class Sidebar: Instantiable {
	    public init(token: Token, badge: Badge) {
	        self.token = token
	        self.badge = badge
	    }
	    @Instantiated let token: Token
	    @Instantiated let badge: Badge
	}

	@Instantiable
	public final class Token: Instantiable {
	    public init() {}
	}

	@Instantiable
	public final class Gauge: Instantiable {
	    public init(level: Int = 3) { self.level = level }
	    let level: Int
	}

	"""#

	private static let markOnlyIfAvailableSharedExpected: [String: String] = [
		"SafeDIMockConfiguration.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Gauge {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            level: Int = 3,
		            _ safeDIBuilder: ((Int) -> Gauge)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                level: level,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var level: Int { __safeDI_storage.level }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Int) -> Gauge)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                level: Int,
		                safeDIBuilder: ((Int) -> Gauge)?
		            ) {
		                self.level = level
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let level: Int
		            let safeDIBuilder: ((Int) -> Gauge)?
		        }
		    }
		}

		extension Detail {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            gauge: Gauge.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Token?, Gauge) -> Detail)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                gauge: gauge,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var gauge: Gauge.SafeDIMockConfiguration { __safeDI_storage.gauge }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Token?, Gauge) -> Detail)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                gauge: Gauge.SafeDIMockConfiguration,
		                safeDIBuilder: ((Token?, Gauge) -> Detail)?
		            ) {
		                self.gauge = gauge
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let gauge: Gauge.SafeDIMockConfiguration
		            let safeDIBuilder: ((Token?, Gauge) -> Detail)?
		        }
		    }
		}

		extension Frame {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            token: (() -> Token)? = nil,
		            detail: Detail.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Detail, Token) -> Frame)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                token: token,
		                detail: detail,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var token: (() -> Token)? { __safeDI_storage.token }
		        var detail: Detail.SafeDIMockConfiguration { __safeDI_storage.detail }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Detail, Token) -> Frame)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                token: (() -> Token)?,
		                detail: Detail.SafeDIMockConfiguration,
		                safeDIBuilder: ((Detail, Token) -> Frame)?
		            ) {
		                self.token = token
		                self.detail = detail
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let token: (() -> Token)?
		            let detail: Detail.SafeDIMockConfiguration
		            let safeDIBuilder: ((Detail, Token) -> Frame)?
		        }
		    }
		}

		extension Hall {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            frame: Frame.SafeDIMockConfiguration = .init(),
		            title: String = "hall",
		            _ safeDIBuilder: ((Frame, String) -> Hall)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                frame: frame,
		                title: title,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var frame: Frame.SafeDIMockConfiguration { __safeDI_storage.frame }
		        var title: String { __safeDI_storage.title }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Frame, String) -> Hall)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                frame: Frame.SafeDIMockConfiguration,
		                title: String,
		                safeDIBuilder: ((Frame, String) -> Hall)?
		            ) {
		                self.frame = frame
		                self.title = title
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let frame: Frame.SafeDIMockConfiguration
		            let title: String
		            let safeDIBuilder: ((Frame, String) -> Hall)?
		        }
		    }
		}

		extension Shell {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            hall: Hall.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Hall) -> Shell)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                hall: hall,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var hall: Hall.SafeDIMockConfiguration { __safeDI_storage.hall }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Hall) -> Shell)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                hall: Hall.SafeDIMockConfiguration,
		                safeDIBuilder: ((Hall) -> Shell)?
		            ) {
		                self.hall = hall
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let hall: Hall.SafeDIMockConfiguration
		            let safeDIBuilder: ((Hall) -> Shell)?
		        }
		    }
		}
		#endif

		"""#,
		"Types+SafeDIMock.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Inbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shell: Shell.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shell: shell
		            )
		        }

		        var shell: Shell.SafeDIMockConfiguration { __safeDI_storage.shell }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shell: Shell.SafeDIMockConfiguration
		            ) {
		                self.shell = shell
		            }

		            let shell: Shell.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Inbox {
		        func __safeDI_shell(safeDIOverrides: Shell.SafeDIMockConfiguration) -> Shell {
		            let hall: Hall = Hall.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.hall)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(hall) } else { Shell(hall: hall) }
		        }
		        let shell: Shell = __safeDI_shell(safeDIOverrides: safeDIOverrides.shell)
		        return Inbox(shell: shell)
		    }
		}
		#endif

		#if DEBUG
		extension Detail {
		    static func __safeDI_mockBuilder(token: Token?, safeDIOverrides: Detail.SafeDIMockConfiguration) -> Detail {
		        let gauge: Gauge = Gauge.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.gauge)
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, gauge) } else { Detail(token: token, gauge: gauge) }
		    }
		}

		extension Frame {
		    static func __safeDI_mockBuilder(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		        let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Token() }
		        let detail: Detail = Detail.__safeDI_mockBuilder(token: token, safeDIOverrides: safeDIOverrides.detail)
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(detail, token) } else { Frame(detail: detail, token: token) }
		    }
		}

		extension Gauge {
		    static func __safeDI_mockBuilder(safeDIOverrides: Gauge.SafeDIMockConfiguration) -> Gauge {
		        if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.level) } else { Gauge(level: safeDIOverrides.level) }
		    }
		}

		extension Hall {
		    static func __safeDI_mockBuilder(safeDIOverrides: Hall.SafeDIMockConfiguration) -> Hall {
		        let frame: Frame = Frame.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.frame)
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(frame, safeDIOverrides.title) } else { Hall(frame: frame, title: safeDIOverrides.title) }
		    }
		}
		#endif

		#if DEBUG
		extension Outbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shell: Shell.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shell: shell
		            )
		        }

		        var shell: Shell.SafeDIMockConfiguration { __safeDI_storage.shell }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shell: Shell.SafeDIMockConfiguration
		            ) {
		                self.shell = shell
		            }

		            let shell: Shell.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Outbox {
		        func __safeDI_shell(safeDIOverrides: Shell.SafeDIMockConfiguration) -> Shell {
		            let hall: Hall = Hall.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.hall)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(hall) } else { Shell(hall: hall) }
		        }
		        let shell: Shell = __safeDI_shell(safeDIOverrides: safeDIOverrides.shell)
		        return Outbox(shell: shell)
		    }
		}
		#endif

		#if DEBUG
		extension Sidebar {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            token: (() -> Token)? = nil,
		            badge: ((Token?) -> Badge)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                token: token,
		                badge: badge
		            )
		        }

		        var token: (() -> Token)? { __safeDI_storage.token }
		        var badge: ((Token?) -> Badge)? { __safeDI_storage.badge }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                token: (() -> Token)?,
		                badge: ((Token?) -> Badge)?
		            ) {
		                self.token = token
		                self.badge = badge
		            }

		            let token: (() -> Token)?
		            let badge: ((Token?) -> Badge)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Sidebar {
		        let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Token() }
		        let badge = if let safeDIBuilder = safeDIOverrides.badge { safeDIBuilder(token) } else { Badge(token: token) }
		        return Sidebar(token: token, badge: badge)
		    }
		}
		#endif
		"""#,
	]

	private static let markOnlyIfAvailableSharedReversedFixture = #"""
	@Instantiable(generateMock: true)
	public final class Inbox: Instantiable {
	    public init(shell: Shell) { self.shell = shell }
	    @Instantiated let shell: Shell
	}

	@Instantiable(generateMock: true)
	public final class Outbox: Instantiable {
	    public init(shell: Shell) { self.shell = shell }
	    @Instantiated let shell: Shell
	}

	@Instantiable
	public final class Shell: Instantiable {
	    public init(hall: Hall) { self.hall = hall }
	    @Instantiated let hall: Hall
	}

	@Instantiable
	public final class Hall: Instantiable {
	    public init(frame: Frame, title: String = "hall") {
	        self.frame = frame
	        self.title = title
	    }
	    let title: String
	    @Instantiated let frame: Frame
	}

	@Instantiable
	public final class Frame: Instantiable {
	    public init(detail: Detail, token: Token) {
	        self.detail = detail
	        self.token = token
	    }
	    @Instantiated let token: Token
	    @Instantiated let detail: Detail
	}

	@Instantiable
	public final class Detail: Instantiable {
	    public init(token: Token?, gauge: Gauge) {
	        self.token = token
	        self.gauge = gauge
	    }
	    @Instantiated let gauge: Gauge
	    @Received(onlyIfAvailable: true) let token: Token?
	}

	@Instantiable
	public final class Badge: Instantiable {
	    public init(token: Token?) { self.token = token }
	    @Received(onlyIfAvailable: true) let token: Token?
	}

	@Instantiable(generateMock: true)
	public final class Sidebar: Instantiable {
	    public init(token: Token, badge: Badge) {
	        self.token = token
	        self.badge = badge
	    }
	    @Instantiated let badge: Badge
	    @Instantiated let token: Token
	}

	@Instantiable
	public final class Token: Instantiable {
	    public init() {}
	}

	@Instantiable
	public final class Gauge: Instantiable {
	    public init(level: Int = 3) { self.level = level }
	    let level: Int
	}

	"""#

	private static let markOnlyIfAvailableSharedReversedExpected: [String: String] = [
		"SafeDIMockConfiguration.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Gauge {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            level: Int = 3,
		            _ safeDIBuilder: ((Int) -> Gauge)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                level: level,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var level: Int { __safeDI_storage.level }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Int) -> Gauge)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                level: Int,
		                safeDIBuilder: ((Int) -> Gauge)?
		            ) {
		                self.level = level
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let level: Int
		            let safeDIBuilder: ((Int) -> Gauge)?
		        }
		    }
		}

		extension Detail {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            gauge: Gauge.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Token?, Gauge) -> Detail)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                gauge: gauge,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var gauge: Gauge.SafeDIMockConfiguration { __safeDI_storage.gauge }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Token?, Gauge) -> Detail)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                gauge: Gauge.SafeDIMockConfiguration,
		                safeDIBuilder: ((Token?, Gauge) -> Detail)?
		            ) {
		                self.gauge = gauge
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let gauge: Gauge.SafeDIMockConfiguration
		            let safeDIBuilder: ((Token?, Gauge) -> Detail)?
		        }
		    }
		}

		extension Frame {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            token: (() -> Token)? = nil,
		            detail: Detail.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Detail, Token) -> Frame)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                token: token,
		                detail: detail,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var token: (() -> Token)? { __safeDI_storage.token }
		        var detail: Detail.SafeDIMockConfiguration { __safeDI_storage.detail }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Detail, Token) -> Frame)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                token: (() -> Token)?,
		                detail: Detail.SafeDIMockConfiguration,
		                safeDIBuilder: ((Detail, Token) -> Frame)?
		            ) {
		                self.token = token
		                self.detail = detail
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let token: (() -> Token)?
		            let detail: Detail.SafeDIMockConfiguration
		            let safeDIBuilder: ((Detail, Token) -> Frame)?
		        }
		    }
		}

		extension Hall {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            frame: Frame.SafeDIMockConfiguration = .init(),
		            title: String = "hall",
		            _ safeDIBuilder: ((Frame, String) -> Hall)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                frame: frame,
		                title: title,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var frame: Frame.SafeDIMockConfiguration { __safeDI_storage.frame }
		        var title: String { __safeDI_storage.title }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Frame, String) -> Hall)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                frame: Frame.SafeDIMockConfiguration,
		                title: String,
		                safeDIBuilder: ((Frame, String) -> Hall)?
		            ) {
		                self.frame = frame
		                self.title = title
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let frame: Frame.SafeDIMockConfiguration
		            let title: String
		            let safeDIBuilder: ((Frame, String) -> Hall)?
		        }
		    }
		}

		extension Shell {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            hall: Hall.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Hall) -> Shell)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                hall: hall,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var hall: Hall.SafeDIMockConfiguration { __safeDI_storage.hall }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Hall) -> Shell)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                hall: Hall.SafeDIMockConfiguration,
		                safeDIBuilder: ((Hall) -> Shell)?
		            ) {
		                self.hall = hall
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let hall: Hall.SafeDIMockConfiguration
		            let safeDIBuilder: ((Hall) -> Shell)?
		        }
		    }
		}
		#endif

		"""#,
		"Types+SafeDIMock.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Inbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shell: Shell.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shell: shell
		            )
		        }

		        var shell: Shell.SafeDIMockConfiguration { __safeDI_storage.shell }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shell: Shell.SafeDIMockConfiguration
		            ) {
		                self.shell = shell
		            }

		            let shell: Shell.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Inbox {
		        func __safeDI_shell(safeDIOverrides: Shell.SafeDIMockConfiguration) -> Shell {
		            let hall: Hall = Hall.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.hall)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(hall) } else { Shell(hall: hall) }
		        }
		        let shell: Shell = __safeDI_shell(safeDIOverrides: safeDIOverrides.shell)
		        return Inbox(shell: shell)
		    }
		}
		#endif

		#if DEBUG
		extension Detail {
		    static func __safeDI_mockBuilder(token: Token?, safeDIOverrides: Detail.SafeDIMockConfiguration) -> Detail {
		        let gauge: Gauge = Gauge.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.gauge)
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, gauge) } else { Detail(token: token, gauge: gauge) }
		    }
		}

		extension Frame {
		    static func __safeDI_mockBuilder(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		        let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Token() }
		        let detail: Detail = Detail.__safeDI_mockBuilder(token: token, safeDIOverrides: safeDIOverrides.detail)
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(detail, token) } else { Frame(detail: detail, token: token) }
		    }
		}

		extension Gauge {
		    static func __safeDI_mockBuilder(safeDIOverrides: Gauge.SafeDIMockConfiguration) -> Gauge {
		        if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.level) } else { Gauge(level: safeDIOverrides.level) }
		    }
		}

		extension Hall {
		    static func __safeDI_mockBuilder(safeDIOverrides: Hall.SafeDIMockConfiguration) -> Hall {
		        let frame: Frame = Frame.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.frame)
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(frame, safeDIOverrides.title) } else { Hall(frame: frame, title: safeDIOverrides.title) }
		    }
		}
		#endif

		#if DEBUG
		extension Outbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shell: Shell.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shell: shell
		            )
		        }

		        var shell: Shell.SafeDIMockConfiguration { __safeDI_storage.shell }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shell: Shell.SafeDIMockConfiguration
		            ) {
		                self.shell = shell
		            }

		            let shell: Shell.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Outbox {
		        func __safeDI_shell(safeDIOverrides: Shell.SafeDIMockConfiguration) -> Shell {
		            let hall: Hall = Hall.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.hall)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(hall) } else { Shell(hall: hall) }
		        }
		        let shell: Shell = __safeDI_shell(safeDIOverrides: safeDIOverrides.shell)
		        return Outbox(shell: shell)
		    }
		}
		#endif

		#if DEBUG
		extension Sidebar {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            token: (() -> Token)? = nil,
		            badge: ((Token?) -> Badge)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                token: token,
		                badge: badge
		            )
		        }

		        var token: (() -> Token)? { __safeDI_storage.token }
		        var badge: ((Token?) -> Badge)? { __safeDI_storage.badge }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                token: (() -> Token)?,
		                badge: ((Token?) -> Badge)?
		            ) {
		                self.token = token
		                self.badge = badge
		            }

		            let token: (() -> Token)?
		            let badge: ((Token?) -> Badge)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Sidebar {
		        let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Token() }
		        let badge = if let safeDIBuilder = safeDIOverrides.badge { safeDIBuilder(token) } else { Badge(token: token) }
		        return Sidebar(token: token, badge: badge)
		    }
		}
		#endif
		"""#,
	]

	private static let markCycleNestedFixture = #"""
	@Instantiable(generateMock: true)
	public final class Inbox: Instantiable {
	    public init(shell: Shell) { self.shell = shell }
	    @Instantiated let shell: Shell
	}

	@Instantiable(generateMock: true)
	public final class Outbox: Instantiable {
	    public init(shell: Shell) { self.shell = shell }
	    @Instantiated let shell: Shell
	}

	@Instantiable
	public final class Shell: Instantiable {
	    public init(hall: Hall) { self.hall = hall }
	    @Instantiated let hall: Hall
	}

	@Instantiable
	public final class Hall: Instantiable {
	    public init(frame: Frame, title: String = "hall") {
	        self.frame = frame
	        self.title = title
	    }
	    @Instantiated let frame: Frame
	    let title: String
	}

	@Instantiable
	public final class Frame: Instantiable {
	    public init(detail: Detail) { self.detail = detail }
	    @Instantiated let detail: Detail
	}

	@Instantiable
	public final class Detail: Instantiable {
	    public init(frameBuilder: Instantiator<Frame>, gauge: Gauge) {
	        self.frameBuilder = frameBuilder
	        self.gauge = gauge
	    }
	    @Instantiated let frameBuilder: Instantiator<Frame>
	    @Instantiated let gauge: Gauge
	}

	@Instantiable
	public final class Gauge: Instantiable {
	    public init(level: Int = 3) { self.level = level }
	    let level: Int
	}

	"""#

	private static let markCycleNestedExpected: [String: String] = [
		"SafeDIMockConfiguration.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Frame {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            _ safeDIBuilder: ((Detail) -> Frame)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Detail) -> Frame)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                safeDIBuilder: ((Detail) -> Frame)?
		            ) {
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let safeDIBuilder: ((Detail) -> Frame)?
		        }
		    }
		}

		extension Gauge {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            level: Int = 3,
		            _ safeDIBuilder: ((Int) -> Gauge)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                level: level,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var level: Int { __safeDI_storage.level }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Int) -> Gauge)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                level: Int,
		                safeDIBuilder: ((Int) -> Gauge)?
		            ) {
		                self.level = level
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let level: Int
		            let safeDIBuilder: ((Int) -> Gauge)?
		        }
		    }
		}

		extension Detail {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            frameBuilder: Frame.SafeDIMockConfiguration = .init(),
		            gauge: Gauge.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Instantiator<Frame>, Gauge) -> Detail)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                frameBuilder: frameBuilder,
		                gauge: gauge,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var frameBuilder: Frame.SafeDIMockConfiguration { __safeDI_storage.frameBuilder }
		        var gauge: Gauge.SafeDIMockConfiguration { __safeDI_storage.gauge }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<Frame>, Gauge) -> Detail)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                frameBuilder: Frame.SafeDIMockConfiguration,
		                gauge: Gauge.SafeDIMockConfiguration,
		                safeDIBuilder: ((Instantiator<Frame>, Gauge) -> Detail)?
		            ) {
		                self.frameBuilder = frameBuilder
		                self.gauge = gauge
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let frameBuilder: Frame.SafeDIMockConfiguration
		            let gauge: Gauge.SafeDIMockConfiguration
		            let safeDIBuilder: ((Instantiator<Frame>, Gauge) -> Detail)?
		        }
		    }
		}

		extension Hall {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            frame: Frame.SafeDIMockConfiguration = .init(),
		            title: String = "hall",
		            _ safeDIBuilder: ((Frame, String) -> Hall)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                frame: frame,
		                title: title,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var frame: Frame.SafeDIMockConfiguration { __safeDI_storage.frame }
		        var title: String { __safeDI_storage.title }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Frame, String) -> Hall)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                frame: Frame.SafeDIMockConfiguration,
		                title: String,
		                safeDIBuilder: ((Frame, String) -> Hall)?
		            ) {
		                self.frame = frame
		                self.title = title
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let frame: Frame.SafeDIMockConfiguration
		            let title: String
		            let safeDIBuilder: ((Frame, String) -> Hall)?
		        }
		    }
		}

		extension Shell {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            hall: Hall.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Hall) -> Shell)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                hall: hall,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var hall: Hall.SafeDIMockConfiguration { __safeDI_storage.hall }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Hall) -> Shell)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                hall: Hall.SafeDIMockConfiguration,
		                safeDIBuilder: ((Hall) -> Shell)?
		            ) {
		                self.hall = hall
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let hall: Hall.SafeDIMockConfiguration
		            let safeDIBuilder: ((Hall) -> Shell)?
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
		    let isLeftOut: Bool
		    let entered0: UInt64
		    init(slot: Int?, isNearestOfType: Bool, configured: Any, isLeftOut: Bool, above: __safeDI_Place?) {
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
		nonisolated struct __safeDI_Entered<Configuration> {
		    init(configuration: @autoclosure @escaping () -> Configuration, top: __safeDI_Place? = nil, isLeftOut: Bool = false) {
		        self.init(made: __safeDI_Made(configuration), top: top, isLeftOut: isLeftOut)
		    }
		    init(made: __safeDI_Made<Configuration>, top: __safeDI_Place?, isLeftOut: Bool = false) {
		        self.made = made
		        self.top = top
		        self.isLeftOut = isLeftOut
		    }
		    let made: __safeDI_Made<Configuration>
		    var configuration: Configuration { made.configuration }
		    let top: __safeDI_Place?
		    let isLeftOut: Bool
		    var leavingOut: __safeDI_Entered<Configuration> { .init(made: made, top: top, isLeftOut: true) }
		    func nearest<Handed>(_: Handed.Type) -> __safeDI_Made<Handed>? {
		        let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		        var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		        if let candidate = place, candidate.configuredType != type {
		            place = candidate.nearestOfEachTypeAbove[type]
		        }
		        guard let place, let found = place.configured as? __safeDI_Configured<Handed>, !place.isLeftOut else { return nil }
		        return found.made
		    }
		    func entering<Handed>(_ slot: Int, _ handed: @autoclosure @escaping () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		        if var place = top, place.has(slot) {
		            while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                place = next
		            }
		            if let found = place.configured as? __safeDI_Configured<Handed> {
		                return .init(made: place.isLeftOut && isLeftOut ? __safeDI_Made(handed) : found.made, top: place, isLeftOut: place.isLeftOut)
		            }
		        }
		        if nearestOfType, let nearest = nearest(Handed.self) {
		            return .init(made: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(made: nearest), isLeftOut: false, above: top))
		        }
		        let made = __safeDI_Made(handed)
		        return .init(made: made, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(made: made), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
		    }
		    func enteringNearest<Handed>(_ handed: @autoclosure @escaping () -> Handed) -> __safeDI_Entered<Handed> {
		        let made = __safeDI_Made(handed)
		        return .init(made: made, top: __safeDI_Place(slot: nil, isNearestOfType: true, configured: __safeDI_Configured(made: made), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
		    }
		    func passing<Handed>(_ handed: @autoclosure @escaping () -> Handed) -> __safeDI_Entered<Handed> {
		        .init(made: __safeDI_Made(handed), top: top, isLeftOut: isLeftOut)
		    }
		}
		#endif

		"""#,
		"Types+SafeDIMock.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Inbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shell: Shell.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shell: shell
		            )
		        }

		        var shell: Shell.SafeDIMockConfiguration { __safeDI_storage.shell }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shell: Shell.SafeDIMockConfiguration
		            ) {
		                self.shell = shell
		            }

		            let shell: Shell.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Inbox {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_hall(safeDIOverrides: Hall.SafeDIMockConfiguration) -> Hall {
		            let frame: Frame = __safeDI_frame(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.frame))
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(frame, safeDIOverrides.title) } else { Hall(frame: frame, title: safeDIOverrides.title) }
		        }
		        func __safeDI_frame(__safeDI_entered: __safeDI_Entered<Frame.SafeDIMockConfiguration>) -> Frame {
		            let detail: Detail = __safeDI_detail(__safeDI_entered: __safeDI_entered.leavingOut.entering(0, Detail.SafeDIMockConfiguration()))
		            return if __safeDI_entered.isLeftOut { Frame(detail: detail) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(detail) } else { Frame(detail: detail) }
		        }
		        func __safeDI_detail(__safeDI_entered: __safeDI_Entered<Detail.SafeDIMockConfiguration>) -> Detail {
		            let frameBuilder = Instantiator<Frame> {
		                __safeDI_frame(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.frameBuilder, nearestOfType: true))
		            }
		            let gauge: Gauge = __safeDI_gauge(__safeDI_entered: __safeDI_entered.passing(__safeDI_entered.configuration.gauge))
		            return if __safeDI_entered.isLeftOut { Detail(frameBuilder: frameBuilder, gauge: gauge) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(frameBuilder, gauge) } else { Detail(frameBuilder: frameBuilder, gauge: gauge) }
		        }
		        func __safeDI_gauge(__safeDI_entered: __safeDI_Entered<Gauge.SafeDIMockConfiguration>) -> Gauge {
		            if __safeDI_entered.isLeftOut { Gauge() } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(__safeDI_entered.configuration.level) } else { Gauge(level: __safeDI_entered.configuration.level) }
		        }
		        func __safeDI_shell(safeDIOverrides: Shell.SafeDIMockConfiguration) -> Shell {
		            let hall: Hall = __safeDI_hall(safeDIOverrides: safeDIOverrides.hall)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(hall) } else { Shell(hall: hall) }
		        }
		        let shell: Shell = __safeDI_shell(safeDIOverrides: safeDIOverrides.shell)
		        return Inbox(shell: shell)
		    }
		}
		#endif

		#if DEBUG
		extension Outbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shell: Shell.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shell: shell
		            )
		        }

		        var shell: Shell.SafeDIMockConfiguration { __safeDI_storage.shell }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shell: Shell.SafeDIMockConfiguration
		            ) {
		                self.shell = shell
		            }

		            let shell: Shell.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Outbox {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_hall(safeDIOverrides: Hall.SafeDIMockConfiguration) -> Hall {
		            let frame: Frame = __safeDI_frame(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.frame))
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(frame, safeDIOverrides.title) } else { Hall(frame: frame, title: safeDIOverrides.title) }
		        }
		        func __safeDI_frame(__safeDI_entered: __safeDI_Entered<Frame.SafeDIMockConfiguration>) -> Frame {
		            let detail: Detail = __safeDI_detail(__safeDI_entered: __safeDI_entered.leavingOut.entering(0, Detail.SafeDIMockConfiguration()))
		            return if __safeDI_entered.isLeftOut { Frame(detail: detail) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(detail) } else { Frame(detail: detail) }
		        }
		        func __safeDI_detail(__safeDI_entered: __safeDI_Entered<Detail.SafeDIMockConfiguration>) -> Detail {
		            let frameBuilder = Instantiator<Frame> {
		                __safeDI_frame(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.frameBuilder, nearestOfType: true))
		            }
		            let gauge: Gauge = __safeDI_gauge(__safeDI_entered: __safeDI_entered.passing(__safeDI_entered.configuration.gauge))
		            return if __safeDI_entered.isLeftOut { Detail(frameBuilder: frameBuilder, gauge: gauge) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(frameBuilder, gauge) } else { Detail(frameBuilder: frameBuilder, gauge: gauge) }
		        }
		        func __safeDI_gauge(__safeDI_entered: __safeDI_Entered<Gauge.SafeDIMockConfiguration>) -> Gauge {
		            if __safeDI_entered.isLeftOut { Gauge() } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(__safeDI_entered.configuration.level) } else { Gauge(level: __safeDI_entered.configuration.level) }
		        }
		        func __safeDI_shell(safeDIOverrides: Shell.SafeDIMockConfiguration) -> Shell {
		            let hall: Hall = __safeDI_hall(safeDIOverrides: safeDIOverrides.hall)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(hall) } else { Shell(hall: hall) }
		        }
		        let shell: Shell = __safeDI_shell(safeDIOverrides: safeDIOverrides.shell)
		        return Outbox(shell: shell)
		    }
		}
		#endif
		"""#,
	]

	private static let markCycleNestedReversedFixture = #"""
	@Instantiable(generateMock: true)
	public final class Inbox: Instantiable {
	    public init(shell: Shell) { self.shell = shell }
	    @Instantiated let shell: Shell
	}

	@Instantiable(generateMock: true)
	public final class Outbox: Instantiable {
	    public init(shell: Shell) { self.shell = shell }
	    @Instantiated let shell: Shell
	}

	@Instantiable
	public final class Shell: Instantiable {
	    public init(hall: Hall) { self.hall = hall }
	    @Instantiated let hall: Hall
	}

	@Instantiable
	public final class Hall: Instantiable {
	    public init(frame: Frame, title: String = "hall") {
	        self.frame = frame
	        self.title = title
	    }
	    let title: String
	    @Instantiated let frame: Frame
	}

	@Instantiable
	public final class Frame: Instantiable {
	    public init(detail: Detail) { self.detail = detail }
	    @Instantiated let detail: Detail
	}

	@Instantiable
	public final class Detail: Instantiable {
	    public init(frameBuilder: Instantiator<Frame>, gauge: Gauge) {
	        self.frameBuilder = frameBuilder
	        self.gauge = gauge
	    }
	    @Instantiated let gauge: Gauge
	    @Instantiated let frameBuilder: Instantiator<Frame>
	}

	@Instantiable
	public final class Gauge: Instantiable {
	    public init(level: Int = 3) { self.level = level }
	    let level: Int
	}

	"""#

	private static let markCycleNestedReversedExpected: [String: String] = [
		"SafeDIMockConfiguration.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Gauge {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            level: Int = 3,
		            _ safeDIBuilder: ((Int) -> Gauge)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                level: level,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var level: Int { __safeDI_storage.level }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Int) -> Gauge)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                level: Int,
		                safeDIBuilder: ((Int) -> Gauge)?
		            ) {
		                self.level = level
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let level: Int
		            let safeDIBuilder: ((Int) -> Gauge)?
		        }
		    }
		}

		extension Frame {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            _ safeDIBuilder: ((Detail) -> Frame)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Detail) -> Frame)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                safeDIBuilder: ((Detail) -> Frame)?
		            ) {
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let safeDIBuilder: ((Detail) -> Frame)?
		        }
		    }
		}

		extension Detail {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            gauge: Gauge.SafeDIMockConfiguration = .init(),
		            frameBuilder: Frame.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Instantiator<Frame>, Gauge) -> Detail)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                gauge: gauge,
		                frameBuilder: frameBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var gauge: Gauge.SafeDIMockConfiguration { __safeDI_storage.gauge }
		        var frameBuilder: Frame.SafeDIMockConfiguration { __safeDI_storage.frameBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<Frame>, Gauge) -> Detail)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                gauge: Gauge.SafeDIMockConfiguration,
		                frameBuilder: Frame.SafeDIMockConfiguration,
		                safeDIBuilder: ((Instantiator<Frame>, Gauge) -> Detail)?
		            ) {
		                self.gauge = gauge
		                self.frameBuilder = frameBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let gauge: Gauge.SafeDIMockConfiguration
		            let frameBuilder: Frame.SafeDIMockConfiguration
		            let safeDIBuilder: ((Instantiator<Frame>, Gauge) -> Detail)?
		        }
		    }
		}

		extension Hall {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            frame: Frame.SafeDIMockConfiguration = .init(),
		            title: String = "hall",
		            _ safeDIBuilder: ((Frame, String) -> Hall)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                frame: frame,
		                title: title,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var frame: Frame.SafeDIMockConfiguration { __safeDI_storage.frame }
		        var title: String { __safeDI_storage.title }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Frame, String) -> Hall)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                frame: Frame.SafeDIMockConfiguration,
		                title: String,
		                safeDIBuilder: ((Frame, String) -> Hall)?
		            ) {
		                self.frame = frame
		                self.title = title
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let frame: Frame.SafeDIMockConfiguration
		            let title: String
		            let safeDIBuilder: ((Frame, String) -> Hall)?
		        }
		    }
		}

		extension Shell {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            hall: Hall.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Hall) -> Shell)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                hall: hall,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var hall: Hall.SafeDIMockConfiguration { __safeDI_storage.hall }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Hall) -> Shell)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                hall: Hall.SafeDIMockConfiguration,
		                safeDIBuilder: ((Hall) -> Shell)?
		            ) {
		                self.hall = hall
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let hall: Hall.SafeDIMockConfiguration
		            let safeDIBuilder: ((Hall) -> Shell)?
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
		    let isLeftOut: Bool
		    let entered0: UInt64
		    init(slot: Int?, isNearestOfType: Bool, configured: Any, isLeftOut: Bool, above: __safeDI_Place?) {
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
		nonisolated struct __safeDI_Entered<Configuration> {
		    init(configuration: @autoclosure @escaping () -> Configuration, top: __safeDI_Place? = nil, isLeftOut: Bool = false) {
		        self.init(made: __safeDI_Made(configuration), top: top, isLeftOut: isLeftOut)
		    }
		    init(made: __safeDI_Made<Configuration>, top: __safeDI_Place?, isLeftOut: Bool = false) {
		        self.made = made
		        self.top = top
		        self.isLeftOut = isLeftOut
		    }
		    let made: __safeDI_Made<Configuration>
		    var configuration: Configuration { made.configuration }
		    let top: __safeDI_Place?
		    let isLeftOut: Bool
		    var leavingOut: __safeDI_Entered<Configuration> { .init(made: made, top: top, isLeftOut: true) }
		    func nearest<Handed>(_: Handed.Type) -> __safeDI_Made<Handed>? {
		        let type = ObjectIdentifier(__safeDI_Configured<Handed>.self)
		        var place = top.flatMap { $0.isNearestOfType ? $0 : $0.nearestOfTypeAbove }
		        if let candidate = place, candidate.configuredType != type {
		            place = candidate.nearestOfEachTypeAbove[type]
		        }
		        guard let place, let found = place.configured as? __safeDI_Configured<Handed>, !place.isLeftOut else { return nil }
		        return found.made
		    }
		    func entering<Handed>(_ slot: Int, _ handed: @autoclosure @escaping () -> Handed, nearestOfType: Bool = false) -> __safeDI_Entered<Handed> {
		        if var place = top, place.has(slot) {
		            while place.slot != slot, let next = place.jump.flatMap({ $0.has(slot) ? $0 : nil }) ?? place.above {
		                place = next
		            }
		            if let found = place.configured as? __safeDI_Configured<Handed> {
		                return .init(made: place.isLeftOut && isLeftOut ? __safeDI_Made(handed) : found.made, top: place, isLeftOut: place.isLeftOut)
		            }
		        }
		        if nearestOfType, let nearest = nearest(Handed.self) {
		            return .init(made: nearest, top: __safeDI_Place(slot: slot, isNearestOfType: true, configured: __safeDI_Configured(made: nearest), isLeftOut: false, above: top))
		        }
		        let made = __safeDI_Made(handed)
		        return .init(made: made, top: __safeDI_Place(slot: slot, isNearestOfType: nearestOfType, configured: __safeDI_Configured(made: made), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
		    }
		    func enteringNearest<Handed>(_ handed: @autoclosure @escaping () -> Handed) -> __safeDI_Entered<Handed> {
		        let made = __safeDI_Made(handed)
		        return .init(made: made, top: __safeDI_Place(slot: nil, isNearestOfType: true, configured: __safeDI_Configured(made: made), isLeftOut: isLeftOut, above: top), isLeftOut: isLeftOut)
		    }
		    func passing<Handed>(_ handed: @autoclosure @escaping () -> Handed) -> __safeDI_Entered<Handed> {
		        .init(made: __safeDI_Made(handed), top: top, isLeftOut: isLeftOut)
		    }
		}
		#endif

		"""#,
		"Types+SafeDIMock.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Inbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shell: Shell.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shell: shell
		            )
		        }

		        var shell: Shell.SafeDIMockConfiguration { __safeDI_storage.shell }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shell: Shell.SafeDIMockConfiguration
		            ) {
		                self.shell = shell
		            }

		            let shell: Shell.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Inbox {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_hall(safeDIOverrides: Hall.SafeDIMockConfiguration) -> Hall {
		            let frame: Frame = __safeDI_frame(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.frame))
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(frame, safeDIOverrides.title) } else { Hall(frame: frame, title: safeDIOverrides.title) }
		        }
		        func __safeDI_frame(__safeDI_entered: __safeDI_Entered<Frame.SafeDIMockConfiguration>) -> Frame {
		            let detail: Detail = __safeDI_detail(__safeDI_entered: __safeDI_entered.leavingOut.entering(0, Detail.SafeDIMockConfiguration()))
		            return if __safeDI_entered.isLeftOut { Frame(detail: detail) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(detail) } else { Frame(detail: detail) }
		        }
		        func __safeDI_detail(__safeDI_entered: __safeDI_Entered<Detail.SafeDIMockConfiguration>) -> Detail {
		            let gauge: Gauge = __safeDI_gauge(__safeDI_entered: __safeDI_entered.passing(__safeDI_entered.configuration.gauge))
		            let frameBuilder = Instantiator<Frame> {
		                __safeDI_frame(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.frameBuilder, nearestOfType: true))
		            }
		            return if __safeDI_entered.isLeftOut { Detail(frameBuilder: frameBuilder, gauge: gauge) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(frameBuilder, gauge) } else { Detail(frameBuilder: frameBuilder, gauge: gauge) }
		        }
		        func __safeDI_gauge(__safeDI_entered: __safeDI_Entered<Gauge.SafeDIMockConfiguration>) -> Gauge {
		            if __safeDI_entered.isLeftOut { Gauge() } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(__safeDI_entered.configuration.level) } else { Gauge(level: __safeDI_entered.configuration.level) }
		        }
		        func __safeDI_shell(safeDIOverrides: Shell.SafeDIMockConfiguration) -> Shell {
		            let hall: Hall = __safeDI_hall(safeDIOverrides: safeDIOverrides.hall)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(hall) } else { Shell(hall: hall) }
		        }
		        let shell: Shell = __safeDI_shell(safeDIOverrides: safeDIOverrides.shell)
		        return Inbox(shell: shell)
		    }
		}
		#endif

		#if DEBUG
		extension Outbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shell: Shell.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shell: shell
		            )
		        }

		        var shell: Shell.SafeDIMockConfiguration { __safeDI_storage.shell }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shell: Shell.SafeDIMockConfiguration
		            ) {
		                self.shell = shell
		            }

		            let shell: Shell.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Outbox {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_hall(safeDIOverrides: Hall.SafeDIMockConfiguration) -> Hall {
		            let frame: Frame = __safeDI_frame(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.frame))
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(frame, safeDIOverrides.title) } else { Hall(frame: frame, title: safeDIOverrides.title) }
		        }
		        func __safeDI_frame(__safeDI_entered: __safeDI_Entered<Frame.SafeDIMockConfiguration>) -> Frame {
		            let detail: Detail = __safeDI_detail(__safeDI_entered: __safeDI_entered.leavingOut.entering(0, Detail.SafeDIMockConfiguration()))
		            return if __safeDI_entered.isLeftOut { Frame(detail: detail) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(detail) } else { Frame(detail: detail) }
		        }
		        func __safeDI_detail(__safeDI_entered: __safeDI_Entered<Detail.SafeDIMockConfiguration>) -> Detail {
		            let gauge: Gauge = __safeDI_gauge(__safeDI_entered: __safeDI_entered.passing(__safeDI_entered.configuration.gauge))
		            let frameBuilder = Instantiator<Frame> {
		                __safeDI_frame(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.frameBuilder, nearestOfType: true))
		            }
		            return if __safeDI_entered.isLeftOut { Detail(frameBuilder: frameBuilder, gauge: gauge) } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(frameBuilder, gauge) } else { Detail(frameBuilder: frameBuilder, gauge: gauge) }
		        }
		        func __safeDI_gauge(__safeDI_entered: __safeDI_Entered<Gauge.SafeDIMockConfiguration>) -> Gauge {
		            if __safeDI_entered.isLeftOut { Gauge() } else if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(__safeDI_entered.configuration.level) } else { Gauge(level: __safeDI_entered.configuration.level) }
		        }
		        func __safeDI_shell(safeDIOverrides: Shell.SafeDIMockConfiguration) -> Shell {
		            let hall: Hall = __safeDI_hall(safeDIOverrides: safeDIOverrides.hall)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(hall) } else { Shell(hall: hall) }
		        }
		        let shell: Shell = __safeDI_shell(safeDIOverrides: safeDIOverrides.shell)
		        return Outbox(shell: shell)
		    }
		}
		#endif
		"""#,
	]

	private static let markCycleSharedFixture = #"""
	@Instantiable(generateMock: true)
	public final class Inbox: Instantiable {
	    public init(shell: Shell) { self.shell = shell }
	    @Instantiated let shell: Shell
	}

	@Instantiable(generateMock: true)
	public final class Outbox: Instantiable {
	    public init(shell: Shell) { self.shell = shell }
	    @Instantiated let shell: Shell
	}

	@Instantiable
	public final class Shell: Instantiable {
	    public init(hall: Hall) { self.hall = hall }
	    @Instantiated let hall: Hall
	}

	@Instantiable
	public final class Hall: Instantiable {
	    public init(frame: Frame, title: String = "hall") {
	        self.frame = frame
	        self.title = title
	    }
	    @Instantiated let frame: Frame
	    let title: String
	}

	@Instantiable
	public final class Frame: Instantiable {
	    public init(detail: Detail) { self.detail = detail }
	    @Instantiated let detail: Detail
	}

	@Instantiable
	public final class Detail: Instantiable {
	    public init(gaugeBuilder: Instantiator<Gauge>, gauge: Gauge) {
	        self.gaugeBuilder = gaugeBuilder
	        self.gauge = gauge
	    }
	    @Instantiated let gaugeBuilder: Instantiator<Gauge>
	    @Instantiated let gauge: Gauge
	}

	@Instantiable
	public final class Gauge: Instantiable {
	    public init(level: Int = 3) { self.level = level }
	    let level: Int
	}

	"""#

	private static let markCycleSharedExpected: [String: String] = [
		"SafeDIMockConfiguration.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Gauge {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            level: Int = 3,
		            _ safeDIBuilder: ((Int) -> Gauge)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                level: level,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var level: Int { __safeDI_storage.level }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Int) -> Gauge)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                level: Int,
		                safeDIBuilder: ((Int) -> Gauge)?
		            ) {
		                self.level = level
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let level: Int
		            let safeDIBuilder: ((Int) -> Gauge)?
		        }
		    }
		}

		extension Detail {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            gaugeBuilder: Gauge.SafeDIMockConfiguration = .init(),
		            gauge: Gauge.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Instantiator<Gauge>, Gauge) -> Detail)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                gaugeBuilder: gaugeBuilder,
		                gauge: gauge,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var gaugeBuilder: Gauge.SafeDIMockConfiguration { __safeDI_storage.gaugeBuilder }
		        var gauge: Gauge.SafeDIMockConfiguration { __safeDI_storage.gauge }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<Gauge>, Gauge) -> Detail)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                gaugeBuilder: Gauge.SafeDIMockConfiguration,
		                gauge: Gauge.SafeDIMockConfiguration,
		                safeDIBuilder: ((Instantiator<Gauge>, Gauge) -> Detail)?
		            ) {
		                self.gaugeBuilder = gaugeBuilder
		                self.gauge = gauge
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let gaugeBuilder: Gauge.SafeDIMockConfiguration
		            let gauge: Gauge.SafeDIMockConfiguration
		            let safeDIBuilder: ((Instantiator<Gauge>, Gauge) -> Detail)?
		        }
		    }
		}

		extension Frame {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            detail: Detail.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Detail) -> Frame)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                detail: detail,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var detail: Detail.SafeDIMockConfiguration { __safeDI_storage.detail }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Detail) -> Frame)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                detail: Detail.SafeDIMockConfiguration,
		                safeDIBuilder: ((Detail) -> Frame)?
		            ) {
		                self.detail = detail
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let detail: Detail.SafeDIMockConfiguration
		            let safeDIBuilder: ((Detail) -> Frame)?
		        }
		    }
		}

		extension Hall {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            frame: Frame.SafeDIMockConfiguration = .init(),
		            title: String = "hall",
		            _ safeDIBuilder: ((Frame, String) -> Hall)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                frame: frame,
		                title: title,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var frame: Frame.SafeDIMockConfiguration { __safeDI_storage.frame }
		        var title: String { __safeDI_storage.title }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Frame, String) -> Hall)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                frame: Frame.SafeDIMockConfiguration,
		                title: String,
		                safeDIBuilder: ((Frame, String) -> Hall)?
		            ) {
		                self.frame = frame
		                self.title = title
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let frame: Frame.SafeDIMockConfiguration
		            let title: String
		            let safeDIBuilder: ((Frame, String) -> Hall)?
		        }
		    }
		}

		extension Shell {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            hall: Hall.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Hall) -> Shell)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                hall: hall,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var hall: Hall.SafeDIMockConfiguration { __safeDI_storage.hall }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Hall) -> Shell)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                hall: Hall.SafeDIMockConfiguration,
		                safeDIBuilder: ((Hall) -> Shell)?
		            ) {
		                self.hall = hall
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let hall: Hall.SafeDIMockConfiguration
		            let safeDIBuilder: ((Hall) -> Shell)?
		        }
		    }
		}
		#endif

		"""#,
		"Types+SafeDIMock.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Inbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shell: Shell.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shell: shell
		            )
		        }

		        var shell: Shell.SafeDIMockConfiguration { __safeDI_storage.shell }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shell: Shell.SafeDIMockConfiguration
		            ) {
		                self.shell = shell
		            }

		            let shell: Shell.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Inbox {
		        func __safeDI_shell(safeDIOverrides: Shell.SafeDIMockConfiguration) -> Shell {
		            let hall: Hall = Hall.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.hall)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(hall) } else { Shell(hall: hall) }
		        }
		        let shell: Shell = __safeDI_shell(safeDIOverrides: safeDIOverrides.shell)
		        return Inbox(shell: shell)
		    }
		}
		#endif

		#if DEBUG
		extension Detail {
		    static func __safeDI_mockBuilder(safeDIOverrides: Detail.SafeDIMockConfiguration) -> Detail {
		        let gaugeBuilder = Instantiator<Gauge> {
		            Gauge.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.gaugeBuilder)
		        }
		        let gauge: Gauge = Gauge.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.gauge)
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(gaugeBuilder, gauge) } else { Detail(gaugeBuilder: gaugeBuilder, gauge: gauge) }
		    }
		}

		extension Frame {
		    static func __safeDI_mockBuilder(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		        let detail: Detail = Detail.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.detail)
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(detail) } else { Frame(detail: detail) }
		    }
		}

		extension Gauge {
		    static func __safeDI_mockBuilder(safeDIOverrides: Gauge.SafeDIMockConfiguration) -> Gauge {
		        if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.level) } else { Gauge(level: safeDIOverrides.level) }
		    }
		}

		extension Hall {
		    static func __safeDI_mockBuilder(safeDIOverrides: Hall.SafeDIMockConfiguration) -> Hall {
		        let frame: Frame = Frame.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.frame)
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(frame, safeDIOverrides.title) } else { Hall(frame: frame, title: safeDIOverrides.title) }
		    }
		}
		#endif

		#if DEBUG
		extension Outbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shell: Shell.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shell: shell
		            )
		        }

		        var shell: Shell.SafeDIMockConfiguration { __safeDI_storage.shell }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shell: Shell.SafeDIMockConfiguration
		            ) {
		                self.shell = shell
		            }

		            let shell: Shell.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Outbox {
		        func __safeDI_shell(safeDIOverrides: Shell.SafeDIMockConfiguration) -> Shell {
		            let hall: Hall = Hall.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.hall)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(hall) } else { Shell(hall: hall) }
		        }
		        let shell: Shell = __safeDI_shell(safeDIOverrides: safeDIOverrides.shell)
		        return Outbox(shell: shell)
		    }
		}
		#endif
		"""#,
	]

	private static let markCycleSharedReversedFixture = #"""
	@Instantiable(generateMock: true)
	public final class Inbox: Instantiable {
	    public init(shell: Shell) { self.shell = shell }
	    @Instantiated let shell: Shell
	}

	@Instantiable(generateMock: true)
	public final class Outbox: Instantiable {
	    public init(shell: Shell) { self.shell = shell }
	    @Instantiated let shell: Shell
	}

	@Instantiable
	public final class Shell: Instantiable {
	    public init(hall: Hall) { self.hall = hall }
	    @Instantiated let hall: Hall
	}

	@Instantiable
	public final class Hall: Instantiable {
	    public init(frame: Frame, title: String = "hall") {
	        self.frame = frame
	        self.title = title
	    }
	    let title: String
	    @Instantiated let frame: Frame
	}

	@Instantiable
	public final class Frame: Instantiable {
	    public init(detail: Detail) { self.detail = detail }
	    @Instantiated let detail: Detail
	}

	@Instantiable
	public final class Detail: Instantiable {
	    public init(gaugeBuilder: Instantiator<Gauge>, gauge: Gauge) {
	        self.gaugeBuilder = gaugeBuilder
	        self.gauge = gauge
	    }
	    @Instantiated let gauge: Gauge
	    @Instantiated let gaugeBuilder: Instantiator<Gauge>
	}

	@Instantiable
	public final class Gauge: Instantiable {
	    public init(level: Int = 3) { self.level = level }
	    let level: Int
	}

	"""#

	private static let markCycleSharedReversedExpected: [String: String] = [
		"SafeDIMockConfiguration.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Gauge {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            level: Int = 3,
		            _ safeDIBuilder: ((Int) -> Gauge)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                level: level,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var level: Int { __safeDI_storage.level }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Int) -> Gauge)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                level: Int,
		                safeDIBuilder: ((Int) -> Gauge)?
		            ) {
		                self.level = level
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let level: Int
		            let safeDIBuilder: ((Int) -> Gauge)?
		        }
		    }
		}

		extension Detail {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            gauge: Gauge.SafeDIMockConfiguration = .init(),
		            gaugeBuilder: Gauge.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Instantiator<Gauge>, Gauge) -> Detail)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                gauge: gauge,
		                gaugeBuilder: gaugeBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var gauge: Gauge.SafeDIMockConfiguration { __safeDI_storage.gauge }
		        var gaugeBuilder: Gauge.SafeDIMockConfiguration { __safeDI_storage.gaugeBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<Gauge>, Gauge) -> Detail)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                gauge: Gauge.SafeDIMockConfiguration,
		                gaugeBuilder: Gauge.SafeDIMockConfiguration,
		                safeDIBuilder: ((Instantiator<Gauge>, Gauge) -> Detail)?
		            ) {
		                self.gauge = gauge
		                self.gaugeBuilder = gaugeBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let gauge: Gauge.SafeDIMockConfiguration
		            let gaugeBuilder: Gauge.SafeDIMockConfiguration
		            let safeDIBuilder: ((Instantiator<Gauge>, Gauge) -> Detail)?
		        }
		    }
		}

		extension Frame {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            detail: Detail.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Detail) -> Frame)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                detail: detail,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var detail: Detail.SafeDIMockConfiguration { __safeDI_storage.detail }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Detail) -> Frame)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                detail: Detail.SafeDIMockConfiguration,
		                safeDIBuilder: ((Detail) -> Frame)?
		            ) {
		                self.detail = detail
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let detail: Detail.SafeDIMockConfiguration
		            let safeDIBuilder: ((Detail) -> Frame)?
		        }
		    }
		}

		extension Hall {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            frame: Frame.SafeDIMockConfiguration = .init(),
		            title: String = "hall",
		            _ safeDIBuilder: ((Frame, String) -> Hall)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                frame: frame,
		                title: title,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var frame: Frame.SafeDIMockConfiguration { __safeDI_storage.frame }
		        var title: String { __safeDI_storage.title }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Frame, String) -> Hall)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                frame: Frame.SafeDIMockConfiguration,
		                title: String,
		                safeDIBuilder: ((Frame, String) -> Hall)?
		            ) {
		                self.frame = frame
		                self.title = title
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let frame: Frame.SafeDIMockConfiguration
		            let title: String
		            let safeDIBuilder: ((Frame, String) -> Hall)?
		        }
		    }
		}

		extension Shell {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            hall: Hall.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Hall) -> Shell)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                hall: hall,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var hall: Hall.SafeDIMockConfiguration { __safeDI_storage.hall }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Hall) -> Shell)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                hall: Hall.SafeDIMockConfiguration,
		                safeDIBuilder: ((Hall) -> Shell)?
		            ) {
		                self.hall = hall
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let hall: Hall.SafeDIMockConfiguration
		            let safeDIBuilder: ((Hall) -> Shell)?
		        }
		    }
		}
		#endif

		"""#,
		"Types+SafeDIMock.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Inbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shell: Shell.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shell: shell
		            )
		        }

		        var shell: Shell.SafeDIMockConfiguration { __safeDI_storage.shell }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shell: Shell.SafeDIMockConfiguration
		            ) {
		                self.shell = shell
		            }

		            let shell: Shell.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Inbox {
		        func __safeDI_shell(safeDIOverrides: Shell.SafeDIMockConfiguration) -> Shell {
		            let hall: Hall = Hall.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.hall)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(hall) } else { Shell(hall: hall) }
		        }
		        let shell: Shell = __safeDI_shell(safeDIOverrides: safeDIOverrides.shell)
		        return Inbox(shell: shell)
		    }
		}
		#endif

		#if DEBUG
		extension Detail {
		    static func __safeDI_mockBuilder(safeDIOverrides: Detail.SafeDIMockConfiguration) -> Detail {
		        let gauge: Gauge = Gauge.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.gauge)
		        let gaugeBuilder = Instantiator<Gauge> {
		            Gauge.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.gaugeBuilder)
		        }
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(gaugeBuilder, gauge) } else { Detail(gaugeBuilder: gaugeBuilder, gauge: gauge) }
		    }
		}

		extension Frame {
		    static func __safeDI_mockBuilder(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		        let detail: Detail = Detail.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.detail)
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(detail) } else { Frame(detail: detail) }
		    }
		}

		extension Gauge {
		    static func __safeDI_mockBuilder(safeDIOverrides: Gauge.SafeDIMockConfiguration) -> Gauge {
		        if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.level) } else { Gauge(level: safeDIOverrides.level) }
		    }
		}

		extension Hall {
		    static func __safeDI_mockBuilder(safeDIOverrides: Hall.SafeDIMockConfiguration) -> Hall {
		        let frame: Frame = Frame.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.frame)
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(frame, safeDIOverrides.title) } else { Hall(frame: frame, title: safeDIOverrides.title) }
		    }
		}
		#endif

		#if DEBUG
		extension Outbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shell: Shell.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shell: shell
		            )
		        }

		        var shell: Shell.SafeDIMockConfiguration { __safeDI_storage.shell }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shell: Shell.SafeDIMockConfiguration
		            ) {
		                self.shell = shell
		            }

		            let shell: Shell.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Outbox {
		        func __safeDI_shell(safeDIOverrides: Shell.SafeDIMockConfiguration) -> Shell {
		            let hall: Hall = Hall.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.hall)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(hall) } else { Shell(hall: hall) }
		        }
		        let shell: Shell = __safeDI_shell(safeDIOverrides: safeDIOverrides.shell)
		        return Outbox(shell: shell)
		    }
		}
		#endif
		"""#,
	]

	private static let sameNameOtherTypeFixture = #"""
	@Instantiable(generateMock: true)
	public final class Inbox: Instantiable {
	    public init(shell: Shell) { self.shell = shell }
	    @Instantiated let shell: Shell
	}

	@Instantiable(generateMock: true)
	public final class Outbox: Instantiable {
	    public init(shell: Shell) { self.shell = shell }
	    @Instantiated let shell: Shell
	}

	@Instantiable
	public final class Shell: Instantiable {
	    public init(hall: Hall) { self.hall = hall }
	    @Instantiated let hall: Hall
	}

	@Instantiable
	public final class Hall: Instantiable {
	    public init(frame: Frame, title: String = "hall") {
	        self.frame = frame
	        self.title = title
	    }
	    @Instantiated let frame: Frame
	    let title: String
	}

	@Instantiable
	public final class Frame: Instantiable {
	    public init(detail: Detail, token: Token) {
	        self.detail = detail
	        self.token = token
	    }
	    @Instantiated let detail: Detail
	    @Instantiated let token: Token
	}

	@Instantiable
	public final class Detail: Instantiable {
	    public init(token: Token?, gauge: Gauge) {
	        self.token = token
	        self.gauge = gauge
	    }
	    @Received(onlyIfAvailable: true) let token: Token?
	    @Instantiated let gauge: Gauge
	}

	@Instantiable
	public final class Badge: Instantiable {
	    public init(token: Ticket) { self.token = token }
	    @Received let token: Ticket
	}

	@Instantiable(generateMock: true)
	public final class Sidebar: Instantiable {
	    public init(token: Ticket, badge: Badge) {
	        self.token = token
	        self.badge = badge
	    }
	    @Instantiated let token: Ticket
	    @Instantiated let badge: Badge
	}

	@Instantiable
	public final class Token: Instantiable {
	    public init() {}
	}

	@Instantiable
	public final class Gauge: Instantiable {
	    public init(level: Int = 3) { self.level = level }
	    let level: Int
	}


	@Instantiable
	public final class Ticket: Instantiable {
	    public init() {}
	}

	"""#

	private static let sameNameOtherTypeExpected: [String: String] = [
		"SafeDIMockConfiguration.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Gauge {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            level: Int = 3,
		            _ safeDIBuilder: ((Int) -> Gauge)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                level: level,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var level: Int { __safeDI_storage.level }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Int) -> Gauge)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                level: Int,
		                safeDIBuilder: ((Int) -> Gauge)?
		            ) {
		                self.level = level
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let level: Int
		            let safeDIBuilder: ((Int) -> Gauge)?
		        }
		    }
		}

		extension Detail {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            gauge: Gauge.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Token?, Gauge) -> Detail)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                gauge: gauge,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var gauge: Gauge.SafeDIMockConfiguration { __safeDI_storage.gauge }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Token?, Gauge) -> Detail)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                gauge: Gauge.SafeDIMockConfiguration,
		                safeDIBuilder: ((Token?, Gauge) -> Detail)?
		            ) {
		                self.gauge = gauge
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let gauge: Gauge.SafeDIMockConfiguration
		            let safeDIBuilder: ((Token?, Gauge) -> Detail)?
		        }
		    }
		}

		extension Frame {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            token: (() -> Token)? = nil,
		            detail: Detail.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Detail, Token) -> Frame)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                token: token,
		                detail: detail,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var token: (() -> Token)? { __safeDI_storage.token }
		        var detail: Detail.SafeDIMockConfiguration { __safeDI_storage.detail }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Detail, Token) -> Frame)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                token: (() -> Token)?,
		                detail: Detail.SafeDIMockConfiguration,
		                safeDIBuilder: ((Detail, Token) -> Frame)?
		            ) {
		                self.token = token
		                self.detail = detail
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let token: (() -> Token)?
		            let detail: Detail.SafeDIMockConfiguration
		            let safeDIBuilder: ((Detail, Token) -> Frame)?
		        }
		    }
		}

		extension Hall {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            frame: Frame.SafeDIMockConfiguration = .init(),
		            title: String = "hall",
		            _ safeDIBuilder: ((Frame, String) -> Hall)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                frame: frame,
		                title: title,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var frame: Frame.SafeDIMockConfiguration { __safeDI_storage.frame }
		        var title: String { __safeDI_storage.title }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Frame, String) -> Hall)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                frame: Frame.SafeDIMockConfiguration,
		                title: String,
		                safeDIBuilder: ((Frame, String) -> Hall)?
		            ) {
		                self.frame = frame
		                self.title = title
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let frame: Frame.SafeDIMockConfiguration
		            let title: String
		            let safeDIBuilder: ((Frame, String) -> Hall)?
		        }
		    }
		}

		extension Shell {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            hall: Hall.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Hall) -> Shell)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                hall: hall,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var hall: Hall.SafeDIMockConfiguration { __safeDI_storage.hall }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Hall) -> Shell)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                hall: Hall.SafeDIMockConfiguration,
		                safeDIBuilder: ((Hall) -> Shell)?
		            ) {
		                self.hall = hall
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let hall: Hall.SafeDIMockConfiguration
		            let safeDIBuilder: ((Hall) -> Shell)?
		        }
		    }
		}
		#endif

		"""#,
		"Types+SafeDIMock.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Inbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shell: Shell.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shell: shell
		            )
		        }

		        var shell: Shell.SafeDIMockConfiguration { __safeDI_storage.shell }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shell: Shell.SafeDIMockConfiguration
		            ) {
		                self.shell = shell
		            }

		            let shell: Shell.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Inbox {
		        func __safeDI_hall(safeDIOverrides: Hall.SafeDIMockConfiguration) -> Hall {
		            let frame: Frame = __safeDI_frame(safeDIOverrides: safeDIOverrides.frame)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(frame, safeDIOverrides.title) } else { Hall(frame: frame, title: safeDIOverrides.title) }
		        }
		        func __safeDI_frame(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		            let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Token() }
		            let detail: Detail = __safeDI_detail(token: token, safeDIOverrides: safeDIOverrides.detail)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(detail, token) } else { Frame(detail: detail, token: token) }
		        }
		        func __safeDI_detail(token: Token?, safeDIOverrides: Detail.SafeDIMockConfiguration) -> Detail {
		            let gauge: Gauge = Gauge.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.gauge)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, gauge) } else { Detail(token: token, gauge: gauge) }
		        }
		        func __safeDI_shell(safeDIOverrides: Shell.SafeDIMockConfiguration) -> Shell {
		            let hall: Hall = __safeDI_hall(safeDIOverrides: safeDIOverrides.hall)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(hall) } else { Shell(hall: hall) }
		        }
		        let shell: Shell = __safeDI_shell(safeDIOverrides: safeDIOverrides.shell)
		        return Inbox(shell: shell)
		    }
		}
		#endif

		#if DEBUG
		extension Gauge {
		    static func __safeDI_mockBuilder(safeDIOverrides: Gauge.SafeDIMockConfiguration) -> Gauge {
		        if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.level) } else { Gauge(level: safeDIOverrides.level) }
		    }
		}
		#endif

		#if DEBUG
		extension Outbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shell: Shell.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shell: shell
		            )
		        }

		        var shell: Shell.SafeDIMockConfiguration { __safeDI_storage.shell }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shell: Shell.SafeDIMockConfiguration
		            ) {
		                self.shell = shell
		            }

		            let shell: Shell.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Outbox {
		        func __safeDI_hall(safeDIOverrides: Hall.SafeDIMockConfiguration) -> Hall {
		            let frame: Frame = __safeDI_frame(safeDIOverrides: safeDIOverrides.frame)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(frame, safeDIOverrides.title) } else { Hall(frame: frame, title: safeDIOverrides.title) }
		        }
		        func __safeDI_frame(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		            let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Token() }
		            let detail: Detail = __safeDI_detail(token: token, safeDIOverrides: safeDIOverrides.detail)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(detail, token) } else { Frame(detail: detail, token: token) }
		        }
		        func __safeDI_detail(token: Token?, safeDIOverrides: Detail.SafeDIMockConfiguration) -> Detail {
		            let gauge: Gauge = Gauge.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.gauge)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, gauge) } else { Detail(token: token, gauge: gauge) }
		        }
		        func __safeDI_shell(safeDIOverrides: Shell.SafeDIMockConfiguration) -> Shell {
		            let hall: Hall = __safeDI_hall(safeDIOverrides: safeDIOverrides.hall)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(hall) } else { Shell(hall: hall) }
		        }
		        let shell: Shell = __safeDI_shell(safeDIOverrides: safeDIOverrides.shell)
		        return Outbox(shell: shell)
		    }
		}
		#endif

		#if DEBUG
		extension Sidebar {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            token: (() -> Ticket)? = nil,
		            badge: ((Ticket) -> Badge)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                token: token,
		                badge: badge
		            )
		        }

		        var token: (() -> Ticket)? { __safeDI_storage.token }
		        var badge: ((Ticket) -> Badge)? { __safeDI_storage.badge }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                token: (() -> Ticket)?,
		                badge: ((Ticket) -> Badge)?
		            ) {
		                self.token = token
		                self.badge = badge
		            }

		            let token: (() -> Ticket)?
		            let badge: ((Ticket) -> Badge)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Sidebar {
		        let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Ticket() }
		        let badge = if let safeDIBuilder = safeDIOverrides.badge { safeDIBuilder(token) } else { Badge(token: token) }
		        return Sidebar(token: token, badge: badge)
		    }
		}
		#endif
		"""#,
	]

	private static let sameNameOtherTypeReversedFixture = #"""
	@Instantiable(generateMock: true)
	public final class Inbox: Instantiable {
	    public init(shell: Shell) { self.shell = shell }
	    @Instantiated let shell: Shell
	}

	@Instantiable(generateMock: true)
	public final class Outbox: Instantiable {
	    public init(shell: Shell) { self.shell = shell }
	    @Instantiated let shell: Shell
	}

	@Instantiable
	public final class Shell: Instantiable {
	    public init(hall: Hall) { self.hall = hall }
	    @Instantiated let hall: Hall
	}

	@Instantiable
	public final class Hall: Instantiable {
	    public init(frame: Frame, title: String = "hall") {
	        self.frame = frame
	        self.title = title
	    }
	    let title: String
	    @Instantiated let frame: Frame
	}

	@Instantiable
	public final class Frame: Instantiable {
	    public init(detail: Detail, token: Token) {
	        self.detail = detail
	        self.token = token
	    }
	    @Instantiated let token: Token
	    @Instantiated let detail: Detail
	}

	@Instantiable
	public final class Detail: Instantiable {
	    public init(token: Token?, gauge: Gauge) {
	        self.token = token
	        self.gauge = gauge
	    }
	    @Instantiated let gauge: Gauge
	    @Received(onlyIfAvailable: true) let token: Token?
	}

	@Instantiable
	public final class Badge: Instantiable {
	    public init(token: Ticket) { self.token = token }
	    @Received let token: Ticket
	}

	@Instantiable(generateMock: true)
	public final class Sidebar: Instantiable {
	    public init(token: Ticket, badge: Badge) {
	        self.token = token
	        self.badge = badge
	    }
	    @Instantiated let badge: Badge
	    @Instantiated let token: Ticket
	}

	@Instantiable
	public final class Token: Instantiable {
	    public init() {}
	}

	@Instantiable
	public final class Gauge: Instantiable {
	    public init(level: Int = 3) { self.level = level }
	    let level: Int
	}


	@Instantiable
	public final class Ticket: Instantiable {
	    public init() {}
	}

	"""#

	private static let sameNameOtherTypeReversedExpected: [String: String] = [
		"SafeDIMockConfiguration.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Gauge {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            level: Int = 3,
		            _ safeDIBuilder: ((Int) -> Gauge)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                level: level,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var level: Int { __safeDI_storage.level }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Int) -> Gauge)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                level: Int,
		                safeDIBuilder: ((Int) -> Gauge)?
		            ) {
		                self.level = level
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let level: Int
		            let safeDIBuilder: ((Int) -> Gauge)?
		        }
		    }
		}

		extension Detail {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            gauge: Gauge.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Token?, Gauge) -> Detail)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                gauge: gauge,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var gauge: Gauge.SafeDIMockConfiguration { __safeDI_storage.gauge }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Token?, Gauge) -> Detail)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                gauge: Gauge.SafeDIMockConfiguration,
		                safeDIBuilder: ((Token?, Gauge) -> Detail)?
		            ) {
		                self.gauge = gauge
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let gauge: Gauge.SafeDIMockConfiguration
		            let safeDIBuilder: ((Token?, Gauge) -> Detail)?
		        }
		    }
		}

		extension Frame {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            token: (() -> Token)? = nil,
		            detail: Detail.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Detail, Token) -> Frame)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                token: token,
		                detail: detail,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var token: (() -> Token)? { __safeDI_storage.token }
		        var detail: Detail.SafeDIMockConfiguration { __safeDI_storage.detail }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Detail, Token) -> Frame)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                token: (() -> Token)?,
		                detail: Detail.SafeDIMockConfiguration,
		                safeDIBuilder: ((Detail, Token) -> Frame)?
		            ) {
		                self.token = token
		                self.detail = detail
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let token: (() -> Token)?
		            let detail: Detail.SafeDIMockConfiguration
		            let safeDIBuilder: ((Detail, Token) -> Frame)?
		        }
		    }
		}

		extension Hall {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            frame: Frame.SafeDIMockConfiguration = .init(),
		            title: String = "hall",
		            _ safeDIBuilder: ((Frame, String) -> Hall)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                frame: frame,
		                title: title,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var frame: Frame.SafeDIMockConfiguration { __safeDI_storage.frame }
		        var title: String { __safeDI_storage.title }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Frame, String) -> Hall)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                frame: Frame.SafeDIMockConfiguration,
		                title: String,
		                safeDIBuilder: ((Frame, String) -> Hall)?
		            ) {
		                self.frame = frame
		                self.title = title
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let frame: Frame.SafeDIMockConfiguration
		            let title: String
		            let safeDIBuilder: ((Frame, String) -> Hall)?
		        }
		    }
		}

		extension Shell {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            hall: Hall.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Hall) -> Shell)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                hall: hall,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var hall: Hall.SafeDIMockConfiguration { __safeDI_storage.hall }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Hall) -> Shell)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                hall: Hall.SafeDIMockConfiguration,
		                safeDIBuilder: ((Hall) -> Shell)?
		            ) {
		                self.hall = hall
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let hall: Hall.SafeDIMockConfiguration
		            let safeDIBuilder: ((Hall) -> Shell)?
		        }
		    }
		}
		#endif

		"""#,
		"Types+SafeDIMock.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Inbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shell: Shell.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shell: shell
		            )
		        }

		        var shell: Shell.SafeDIMockConfiguration { __safeDI_storage.shell }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shell: Shell.SafeDIMockConfiguration
		            ) {
		                self.shell = shell
		            }

		            let shell: Shell.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Inbox {
		        func __safeDI_hall(safeDIOverrides: Hall.SafeDIMockConfiguration) -> Hall {
		            let frame: Frame = __safeDI_frame(safeDIOverrides: safeDIOverrides.frame)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(frame, safeDIOverrides.title) } else { Hall(frame: frame, title: safeDIOverrides.title) }
		        }
		        func __safeDI_frame(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		            let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Token() }
		            let detail: Detail = __safeDI_detail(token: token, safeDIOverrides: safeDIOverrides.detail)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(detail, token) } else { Frame(detail: detail, token: token) }
		        }
		        func __safeDI_detail(token: Token?, safeDIOverrides: Detail.SafeDIMockConfiguration) -> Detail {
		            let gauge: Gauge = Gauge.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.gauge)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, gauge) } else { Detail(token: token, gauge: gauge) }
		        }
		        func __safeDI_shell(safeDIOverrides: Shell.SafeDIMockConfiguration) -> Shell {
		            let hall: Hall = __safeDI_hall(safeDIOverrides: safeDIOverrides.hall)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(hall) } else { Shell(hall: hall) }
		        }
		        let shell: Shell = __safeDI_shell(safeDIOverrides: safeDIOverrides.shell)
		        return Inbox(shell: shell)
		    }
		}
		#endif

		#if DEBUG
		extension Gauge {
		    static func __safeDI_mockBuilder(safeDIOverrides: Gauge.SafeDIMockConfiguration) -> Gauge {
		        if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.level) } else { Gauge(level: safeDIOverrides.level) }
		    }
		}
		#endif

		#if DEBUG
		extension Outbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shell: Shell.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shell: shell
		            )
		        }

		        var shell: Shell.SafeDIMockConfiguration { __safeDI_storage.shell }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shell: Shell.SafeDIMockConfiguration
		            ) {
		                self.shell = shell
		            }

		            let shell: Shell.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Outbox {
		        func __safeDI_hall(safeDIOverrides: Hall.SafeDIMockConfiguration) -> Hall {
		            let frame: Frame = __safeDI_frame(safeDIOverrides: safeDIOverrides.frame)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(frame, safeDIOverrides.title) } else { Hall(frame: frame, title: safeDIOverrides.title) }
		        }
		        func __safeDI_frame(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		            let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Token() }
		            let detail: Detail = __safeDI_detail(token: token, safeDIOverrides: safeDIOverrides.detail)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(detail, token) } else { Frame(detail: detail, token: token) }
		        }
		        func __safeDI_detail(token: Token?, safeDIOverrides: Detail.SafeDIMockConfiguration) -> Detail {
		            let gauge: Gauge = Gauge.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.gauge)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, gauge) } else { Detail(token: token, gauge: gauge) }
		        }
		        func __safeDI_shell(safeDIOverrides: Shell.SafeDIMockConfiguration) -> Shell {
		            let hall: Hall = __safeDI_hall(safeDIOverrides: safeDIOverrides.hall)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(hall) } else { Shell(hall: hall) }
		        }
		        let shell: Shell = __safeDI_shell(safeDIOverrides: safeDIOverrides.shell)
		        return Outbox(shell: shell)
		    }
		}
		#endif

		#if DEBUG
		extension Sidebar {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            token: (() -> Ticket)? = nil,
		            badge: ((Ticket) -> Badge)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                token: token,
		                badge: badge
		            )
		        }

		        var token: (() -> Ticket)? { __safeDI_storage.token }
		        var badge: ((Ticket) -> Badge)? { __safeDI_storage.badge }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                token: (() -> Ticket)?,
		                badge: ((Ticket) -> Badge)?
		            ) {
		                self.token = token
		                self.badge = badge
		            }

		            let token: (() -> Ticket)?
		            let badge: ((Ticket) -> Badge)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Sidebar {
		        let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Ticket() }
		        let badge = if let safeDIBuilder = safeDIOverrides.badge { safeDIBuilder(token) } else { Badge(token: token) }
		        return Sidebar(token: token, badge: badge)
		    }
		}
		#endif
		"""#,
	]

	private static let renamedThroughoutFixture = #"""
	@Instantiable(generateMock: true)
	public final class Inbox: Instantiable {
	    public init(shell: Shell) { self.shell = shell }
	    @Instantiated let shell: Shell
	}

	@Instantiable(generateMock: true)
	public final class Outbox: Instantiable {
	    public init(shell: Shell) { self.shell = shell }
	    @Instantiated let shell: Shell
	}

	@Instantiable
	public final class Shell: Instantiable {
	    public init(hall: Hall) { self.hall = hall }
	    @Instantiated let hall: Hall
	}

	@Instantiable
	public final class Hall: Instantiable {
	    public init(frame: Frame, title: String = "hall") {
	        self.frame = frame
	        self.title = title
	    }
	    @Instantiated let frame: Frame
	    let title: String
	}

	@Instantiable
	public final class Frame: Instantiable {
	    public init(detail: Detail, pass: Pass) {
	        self.detail = detail
	        self.pass = pass
	    }
	    @Instantiated let detail: Detail
	    @Instantiated let pass: Pass
	}

	@Instantiable
	public final class Detail: Instantiable {
	    public init(pass: Pass?, gauge: Gauge) {
	        self.pass = pass
	        self.gauge = gauge
	    }
	    @Received(onlyIfAvailable: true) let pass: Pass?
	    @Instantiated let gauge: Gauge
	}

	@Instantiable
	public final class Badge: Instantiable {
	    public init(pass: Pass) { self.pass = pass }
	    @Received let pass: Pass
	}

	@Instantiable(generateMock: true)
	public final class Sidebar: Instantiable {
	    public init(pass: Pass, badge: Badge) {
	        self.pass = pass
	        self.badge = badge
	    }
	    @Instantiated let pass: Pass
	    @Instantiated let badge: Badge
	}

	@Instantiable
	public final class Pass: Instantiable {
	    public init() {}
	}

	@Instantiable
	public final class Gauge: Instantiable {
	    public init(level: Int = 3) { self.level = level }
	    let level: Int
	}

	"""#

	private static let renamedThroughoutExpected: [String: String] = [
		"SafeDIMockConfiguration.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Gauge {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            level: Int = 3,
		            _ safeDIBuilder: ((Int) -> Gauge)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                level: level,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var level: Int { __safeDI_storage.level }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Int) -> Gauge)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                level: Int,
		                safeDIBuilder: ((Int) -> Gauge)?
		            ) {
		                self.level = level
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let level: Int
		            let safeDIBuilder: ((Int) -> Gauge)?
		        }
		    }
		}

		extension Detail {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            gauge: Gauge.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Pass?, Gauge) -> Detail)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                gauge: gauge,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var gauge: Gauge.SafeDIMockConfiguration { __safeDI_storage.gauge }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Pass?, Gauge) -> Detail)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                gauge: Gauge.SafeDIMockConfiguration,
		                safeDIBuilder: ((Pass?, Gauge) -> Detail)?
		            ) {
		                self.gauge = gauge
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let gauge: Gauge.SafeDIMockConfiguration
		            let safeDIBuilder: ((Pass?, Gauge) -> Detail)?
		        }
		    }
		}

		extension Frame {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            pass: (() -> Pass)? = nil,
		            detail: Detail.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Detail, Pass) -> Frame)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                pass: pass,
		                detail: detail,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var pass: (() -> Pass)? { __safeDI_storage.pass }
		        var detail: Detail.SafeDIMockConfiguration { __safeDI_storage.detail }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Detail, Pass) -> Frame)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                pass: (() -> Pass)?,
		                detail: Detail.SafeDIMockConfiguration,
		                safeDIBuilder: ((Detail, Pass) -> Frame)?
		            ) {
		                self.pass = pass
		                self.detail = detail
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let pass: (() -> Pass)?
		            let detail: Detail.SafeDIMockConfiguration
		            let safeDIBuilder: ((Detail, Pass) -> Frame)?
		        }
		    }
		}

		extension Hall {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            frame: Frame.SafeDIMockConfiguration = .init(),
		            title: String = "hall",
		            _ safeDIBuilder: ((Frame, String) -> Hall)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                frame: frame,
		                title: title,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var frame: Frame.SafeDIMockConfiguration { __safeDI_storage.frame }
		        var title: String { __safeDI_storage.title }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Frame, String) -> Hall)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                frame: Frame.SafeDIMockConfiguration,
		                title: String,
		                safeDIBuilder: ((Frame, String) -> Hall)?
		            ) {
		                self.frame = frame
		                self.title = title
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let frame: Frame.SafeDIMockConfiguration
		            let title: String
		            let safeDIBuilder: ((Frame, String) -> Hall)?
		        }
		    }
		}

		extension Shell {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            hall: Hall.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Hall) -> Shell)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                hall: hall,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var hall: Hall.SafeDIMockConfiguration { __safeDI_storage.hall }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Hall) -> Shell)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                hall: Hall.SafeDIMockConfiguration,
		                safeDIBuilder: ((Hall) -> Shell)?
		            ) {
		                self.hall = hall
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let hall: Hall.SafeDIMockConfiguration
		            let safeDIBuilder: ((Hall) -> Shell)?
		        }
		    }
		}
		#endif

		"""#,
		"Types+SafeDIMock.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Inbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shell: Shell.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shell: shell
		            )
		        }

		        var shell: Shell.SafeDIMockConfiguration { __safeDI_storage.shell }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shell: Shell.SafeDIMockConfiguration
		            ) {
		                self.shell = shell
		            }

		            let shell: Shell.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Inbox {
		        func __safeDI_hall(safeDIOverrides: Hall.SafeDIMockConfiguration) -> Hall {
		            let frame: Frame = __safeDI_frame(safeDIOverrides: safeDIOverrides.frame)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(frame, safeDIOverrides.title) } else { Hall(frame: frame, title: safeDIOverrides.title) }
		        }
		        func __safeDI_frame(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		            let pass = if let safeDIBuilder = safeDIOverrides.pass { safeDIBuilder() } else { Pass() }
		            let detail: Detail = __safeDI_detail(pass: pass, safeDIOverrides: safeDIOverrides.detail)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(detail, pass) } else { Frame(detail: detail, pass: pass) }
		        }
		        func __safeDI_detail(pass: Pass?, safeDIOverrides: Detail.SafeDIMockConfiguration) -> Detail {
		            let gauge: Gauge = Gauge.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.gauge)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(pass, gauge) } else { Detail(pass: pass, gauge: gauge) }
		        }
		        func __safeDI_shell(safeDIOverrides: Shell.SafeDIMockConfiguration) -> Shell {
		            let hall: Hall = __safeDI_hall(safeDIOverrides: safeDIOverrides.hall)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(hall) } else { Shell(hall: hall) }
		        }
		        let shell: Shell = __safeDI_shell(safeDIOverrides: safeDIOverrides.shell)
		        return Inbox(shell: shell)
		    }
		}
		#endif

		#if DEBUG
		extension Gauge {
		    static func __safeDI_mockBuilder(safeDIOverrides: Gauge.SafeDIMockConfiguration) -> Gauge {
		        if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.level) } else { Gauge(level: safeDIOverrides.level) }
		    }
		}
		#endif

		#if DEBUG
		extension Outbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shell: Shell.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shell: shell
		            )
		        }

		        var shell: Shell.SafeDIMockConfiguration { __safeDI_storage.shell }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shell: Shell.SafeDIMockConfiguration
		            ) {
		                self.shell = shell
		            }

		            let shell: Shell.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Outbox {
		        func __safeDI_hall(safeDIOverrides: Hall.SafeDIMockConfiguration) -> Hall {
		            let frame: Frame = __safeDI_frame(safeDIOverrides: safeDIOverrides.frame)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(frame, safeDIOverrides.title) } else { Hall(frame: frame, title: safeDIOverrides.title) }
		        }
		        func __safeDI_frame(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		            let pass = if let safeDIBuilder = safeDIOverrides.pass { safeDIBuilder() } else { Pass() }
		            let detail: Detail = __safeDI_detail(pass: pass, safeDIOverrides: safeDIOverrides.detail)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(detail, pass) } else { Frame(detail: detail, pass: pass) }
		        }
		        func __safeDI_detail(pass: Pass?, safeDIOverrides: Detail.SafeDIMockConfiguration) -> Detail {
		            let gauge: Gauge = Gauge.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.gauge)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(pass, gauge) } else { Detail(pass: pass, gauge: gauge) }
		        }
		        func __safeDI_shell(safeDIOverrides: Shell.SafeDIMockConfiguration) -> Shell {
		            let hall: Hall = __safeDI_hall(safeDIOverrides: safeDIOverrides.hall)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(hall) } else { Shell(hall: hall) }
		        }
		        let shell: Shell = __safeDI_shell(safeDIOverrides: safeDIOverrides.shell)
		        return Outbox(shell: shell)
		    }
		}
		#endif

		#if DEBUG
		extension Sidebar {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            pass: (() -> Pass)? = nil,
		            badge: ((Pass) -> Badge)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                pass: pass,
		                badge: badge
		            )
		        }

		        var pass: (() -> Pass)? { __safeDI_storage.pass }
		        var badge: ((Pass) -> Badge)? { __safeDI_storage.badge }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                pass: (() -> Pass)?,
		                badge: ((Pass) -> Badge)?
		            ) {
		                self.pass = pass
		                self.badge = badge
		            }

		            let pass: (() -> Pass)?
		            let badge: ((Pass) -> Badge)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Sidebar {
		        let pass = if let safeDIBuilder = safeDIOverrides.pass { safeDIBuilder() } else { Pass() }
		        let badge = if let safeDIBuilder = safeDIOverrides.badge { safeDIBuilder(pass) } else { Badge(pass: pass) }
		        return Sidebar(pass: pass, badge: badge)
		    }
		}
		#endif
		"""#,
	]

	private static let renamedThroughoutReversedFixture = #"""
	@Instantiable(generateMock: true)
	public final class Inbox: Instantiable {
	    public init(shell: Shell) { self.shell = shell }
	    @Instantiated let shell: Shell
	}

	@Instantiable(generateMock: true)
	public final class Outbox: Instantiable {
	    public init(shell: Shell) { self.shell = shell }
	    @Instantiated let shell: Shell
	}

	@Instantiable
	public final class Shell: Instantiable {
	    public init(hall: Hall) { self.hall = hall }
	    @Instantiated let hall: Hall
	}

	@Instantiable
	public final class Hall: Instantiable {
	    public init(frame: Frame, title: String = "hall") {
	        self.frame = frame
	        self.title = title
	    }
	    let title: String
	    @Instantiated let frame: Frame
	}

	@Instantiable
	public final class Frame: Instantiable {
	    public init(detail: Detail, pass: Pass) {
	        self.detail = detail
	        self.pass = pass
	    }
	    @Instantiated let pass: Pass
	    @Instantiated let detail: Detail
	}

	@Instantiable
	public final class Detail: Instantiable {
	    public init(pass: Pass?, gauge: Gauge) {
	        self.pass = pass
	        self.gauge = gauge
	    }
	    @Instantiated let gauge: Gauge
	    @Received(onlyIfAvailable: true) let pass: Pass?
	}

	@Instantiable
	public final class Badge: Instantiable {
	    public init(pass: Pass) { self.pass = pass }
	    @Received let pass: Pass
	}

	@Instantiable(generateMock: true)
	public final class Sidebar: Instantiable {
	    public init(pass: Pass, badge: Badge) {
	        self.pass = pass
	        self.badge = badge
	    }
	    @Instantiated let badge: Badge
	    @Instantiated let pass: Pass
	}

	@Instantiable
	public final class Pass: Instantiable {
	    public init() {}
	}

	@Instantiable
	public final class Gauge: Instantiable {
	    public init(level: Int = 3) { self.level = level }
	    let level: Int
	}

	"""#

	private static let renamedThroughoutReversedExpected: [String: String] = [
		"SafeDIMockConfiguration.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Gauge {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            level: Int = 3,
		            _ safeDIBuilder: ((Int) -> Gauge)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                level: level,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var level: Int { __safeDI_storage.level }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Int) -> Gauge)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                level: Int,
		                safeDIBuilder: ((Int) -> Gauge)?
		            ) {
		                self.level = level
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let level: Int
		            let safeDIBuilder: ((Int) -> Gauge)?
		        }
		    }
		}

		extension Detail {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            gauge: Gauge.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Pass?, Gauge) -> Detail)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                gauge: gauge,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var gauge: Gauge.SafeDIMockConfiguration { __safeDI_storage.gauge }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Pass?, Gauge) -> Detail)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                gauge: Gauge.SafeDIMockConfiguration,
		                safeDIBuilder: ((Pass?, Gauge) -> Detail)?
		            ) {
		                self.gauge = gauge
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let gauge: Gauge.SafeDIMockConfiguration
		            let safeDIBuilder: ((Pass?, Gauge) -> Detail)?
		        }
		    }
		}

		extension Frame {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            pass: (() -> Pass)? = nil,
		            detail: Detail.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Detail, Pass) -> Frame)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                pass: pass,
		                detail: detail,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var pass: (() -> Pass)? { __safeDI_storage.pass }
		        var detail: Detail.SafeDIMockConfiguration { __safeDI_storage.detail }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Detail, Pass) -> Frame)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                pass: (() -> Pass)?,
		                detail: Detail.SafeDIMockConfiguration,
		                safeDIBuilder: ((Detail, Pass) -> Frame)?
		            ) {
		                self.pass = pass
		                self.detail = detail
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let pass: (() -> Pass)?
		            let detail: Detail.SafeDIMockConfiguration
		            let safeDIBuilder: ((Detail, Pass) -> Frame)?
		        }
		    }
		}

		extension Hall {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            frame: Frame.SafeDIMockConfiguration = .init(),
		            title: String = "hall",
		            _ safeDIBuilder: ((Frame, String) -> Hall)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                frame: frame,
		                title: title,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var frame: Frame.SafeDIMockConfiguration { __safeDI_storage.frame }
		        var title: String { __safeDI_storage.title }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Frame, String) -> Hall)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                frame: Frame.SafeDIMockConfiguration,
		                title: String,
		                safeDIBuilder: ((Frame, String) -> Hall)?
		            ) {
		                self.frame = frame
		                self.title = title
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let frame: Frame.SafeDIMockConfiguration
		            let title: String
		            let safeDIBuilder: ((Frame, String) -> Hall)?
		        }
		    }
		}

		extension Shell {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            hall: Hall.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Hall) -> Shell)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                hall: hall,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var hall: Hall.SafeDIMockConfiguration { __safeDI_storage.hall }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Hall) -> Shell)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                hall: Hall.SafeDIMockConfiguration,
		                safeDIBuilder: ((Hall) -> Shell)?
		            ) {
		                self.hall = hall
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let hall: Hall.SafeDIMockConfiguration
		            let safeDIBuilder: ((Hall) -> Shell)?
		        }
		    }
		}
		#endif

		"""#,
		"Types+SafeDIMock.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Inbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shell: Shell.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shell: shell
		            )
		        }

		        var shell: Shell.SafeDIMockConfiguration { __safeDI_storage.shell }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shell: Shell.SafeDIMockConfiguration
		            ) {
		                self.shell = shell
		            }

		            let shell: Shell.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Inbox {
		        func __safeDI_hall(safeDIOverrides: Hall.SafeDIMockConfiguration) -> Hall {
		            let frame: Frame = __safeDI_frame(safeDIOverrides: safeDIOverrides.frame)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(frame, safeDIOverrides.title) } else { Hall(frame: frame, title: safeDIOverrides.title) }
		        }
		        func __safeDI_frame(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		            let pass = if let safeDIBuilder = safeDIOverrides.pass { safeDIBuilder() } else { Pass() }
		            let detail: Detail = __safeDI_detail(pass: pass, safeDIOverrides: safeDIOverrides.detail)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(detail, pass) } else { Frame(detail: detail, pass: pass) }
		        }
		        func __safeDI_detail(pass: Pass?, safeDIOverrides: Detail.SafeDIMockConfiguration) -> Detail {
		            let gauge: Gauge = Gauge.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.gauge)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(pass, gauge) } else { Detail(pass: pass, gauge: gauge) }
		        }
		        func __safeDI_shell(safeDIOverrides: Shell.SafeDIMockConfiguration) -> Shell {
		            let hall: Hall = __safeDI_hall(safeDIOverrides: safeDIOverrides.hall)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(hall) } else { Shell(hall: hall) }
		        }
		        let shell: Shell = __safeDI_shell(safeDIOverrides: safeDIOverrides.shell)
		        return Inbox(shell: shell)
		    }
		}
		#endif

		#if DEBUG
		extension Gauge {
		    static func __safeDI_mockBuilder(safeDIOverrides: Gauge.SafeDIMockConfiguration) -> Gauge {
		        if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.level) } else { Gauge(level: safeDIOverrides.level) }
		    }
		}
		#endif

		#if DEBUG
		extension Outbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shell: Shell.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shell: shell
		            )
		        }

		        var shell: Shell.SafeDIMockConfiguration { __safeDI_storage.shell }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shell: Shell.SafeDIMockConfiguration
		            ) {
		                self.shell = shell
		            }

		            let shell: Shell.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Outbox {
		        func __safeDI_hall(safeDIOverrides: Hall.SafeDIMockConfiguration) -> Hall {
		            let frame: Frame = __safeDI_frame(safeDIOverrides: safeDIOverrides.frame)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(frame, safeDIOverrides.title) } else { Hall(frame: frame, title: safeDIOverrides.title) }
		        }
		        func __safeDI_frame(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		            let pass = if let safeDIBuilder = safeDIOverrides.pass { safeDIBuilder() } else { Pass() }
		            let detail: Detail = __safeDI_detail(pass: pass, safeDIOverrides: safeDIOverrides.detail)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(detail, pass) } else { Frame(detail: detail, pass: pass) }
		        }
		        func __safeDI_detail(pass: Pass?, safeDIOverrides: Detail.SafeDIMockConfiguration) -> Detail {
		            let gauge: Gauge = Gauge.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.gauge)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(pass, gauge) } else { Detail(pass: pass, gauge: gauge) }
		        }
		        func __safeDI_shell(safeDIOverrides: Shell.SafeDIMockConfiguration) -> Shell {
		            let hall: Hall = __safeDI_hall(safeDIOverrides: safeDIOverrides.hall)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(hall) } else { Shell(hall: hall) }
		        }
		        let shell: Shell = __safeDI_shell(safeDIOverrides: safeDIOverrides.shell)
		        return Outbox(shell: shell)
		    }
		}
		#endif

		#if DEBUG
		extension Sidebar {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            pass: (() -> Pass)? = nil,
		            badge: ((Pass) -> Badge)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                pass: pass,
		                badge: badge
		            )
		        }

		        var pass: (() -> Pass)? { __safeDI_storage.pass }
		        var badge: ((Pass) -> Badge)? { __safeDI_storage.badge }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                pass: (() -> Pass)?,
		                badge: ((Pass) -> Badge)?
		            ) {
		                self.pass = pass
		                self.badge = badge
		            }

		            let pass: (() -> Pass)?
		            let badge: ((Pass) -> Badge)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Sidebar {
		        let pass = if let safeDIBuilder = safeDIOverrides.pass { safeDIBuilder() } else { Pass() }
		        let badge = if let safeDIBuilder = safeDIOverrides.badge { safeDIBuilder(pass) } else { Badge(pass: pass) }
		        return Sidebar(pass: pass, badge: badge)
		    }
		}
		#endif
		"""#,
	]

	private static let noActorBuildsMainActorFixture = #"""
	@MainActor
	@Instantiable(generateMock: true)
	public final class Inbox: Instantiable {
	    public init(shell: Shell) { self.shell = shell }
	    @Instantiated let shell: Shell
	}

	@MainActor
	@Instantiable(generateMock: true)
	public final class Outbox: Instantiable {
	    public init(shell: Shell) { self.shell = shell }
	    @Instantiated let shell: Shell
	}

	@MainActor
	@Instantiable
	public final class Shell: Instantiable {
	    public init(hall: Hall) { self.hall = hall }
	    @Instantiated let hall: Hall
	}

	@MainActor
	@Instantiable
	public final class Hall: Instantiable {
	    public init(frame: Frame, title: String = "hall") {
	        self.frame = frame
	        self.title = title
	    }
	    @Instantiated let frame: Frame
	    let title: String
	}

	@MainActor
	@Instantiable
	public final class Frame: Instantiable {
	    public init(detail: Detail, token: Token) {
	        self.detail = detail
	        self.token = token
	    }
	    @Instantiated let detail: Detail
	    @Instantiated let token: Token
	}

	@Instantiable
	public final class Detail: Instantiable {
	    public init(token: Token?, gauge: Gauge, light: Light) {
	        self.token = token
	        self.gauge = gauge
	        self.light = light
	    }
	    @Received(onlyIfAvailable: true) let token: Token?
	    @Instantiated let gauge: Gauge
	    @Instantiated let light: Light
	}

	@Instantiable
	public final class Badge: Instantiable {
	    public init(token: Ticket) { self.token = token }
	    @Received let token: Ticket
	}

	@MainActor
	@Instantiable(generateMock: true)
	public final class Sidebar: Instantiable {
	    public init(token: Ticket, badge: Badge) {
	        self.token = token
	        self.badge = badge
	    }
	    @Instantiated let token: Ticket
	    @Instantiated let badge: Badge
	}

	@Instantiable
	public final class Token: Instantiable {
	    public init() {}
	}

	@Instantiable
	public final class Gauge: Instantiable {
	    public init(level: Int = 3) { self.level = level }
	    let level: Int
	}


	@Instantiable
	public final class Ticket: Instantiable {
	    public init() {}
	}

	// On the main actor, built by `Detail`, which is on no actor and has no mock.
	@MainActor
	@Instantiable
	public final class Light: Instantiable {
	    public init(color: String = "green") { self.color = color }
	    let color: String
	}

	"""#

	private static let noActorBuildsMainActorExpected: [String: String] = [
		"SafeDIMockConfiguration.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Gauge {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            level: Int = 3,
		            _ safeDIBuilder: ((Int) -> Gauge)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                level: level,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var level: Int { __safeDI_storage.level }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Int) -> Gauge)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                level: Int,
		                safeDIBuilder: ((Int) -> Gauge)?
		            ) {
		                self.level = level
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let level: Int
		            let safeDIBuilder: ((Int) -> Gauge)?
		        }
		    }
		}

		extension Light {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            color: String = "green",
		            _ safeDIBuilder: ((String) -> Light)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                color: color,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var color: String { __safeDI_storage.color }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((String) -> Light)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                color: String,
		                safeDIBuilder: ((String) -> Light)?
		            ) {
		                self.color = color
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let color: String
		            let safeDIBuilder: ((String) -> Light)?
		        }
		    }
		}

		extension Detail {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            gauge: Gauge.SafeDIMockConfiguration = .init(),
		            light: Light.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Token?, Gauge, Light) -> Detail)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                gauge: gauge,
		                light: light,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var gauge: Gauge.SafeDIMockConfiguration { __safeDI_storage.gauge }
		        var light: Light.SafeDIMockConfiguration { __safeDI_storage.light }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Token?, Gauge, Light) -> Detail)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                gauge: Gauge.SafeDIMockConfiguration,
		                light: Light.SafeDIMockConfiguration,
		                safeDIBuilder: ((Token?, Gauge, Light) -> Detail)?
		            ) {
		                self.gauge = gauge
		                self.light = light
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let gauge: Gauge.SafeDIMockConfiguration
		            let light: Light.SafeDIMockConfiguration
		            let safeDIBuilder: ((Token?, Gauge, Light) -> Detail)?
		        }
		    }
		}

		extension Frame {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            token: (() -> Token)? = nil,
		            detail: Detail.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Detail, Token) -> Frame)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                token: token,
		                detail: detail,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var token: (() -> Token)? { __safeDI_storage.token }
		        var detail: Detail.SafeDIMockConfiguration { __safeDI_storage.detail }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Detail, Token) -> Frame)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                token: (() -> Token)?,
		                detail: Detail.SafeDIMockConfiguration,
		                safeDIBuilder: ((Detail, Token) -> Frame)?
		            ) {
		                self.token = token
		                self.detail = detail
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let token: (() -> Token)?
		            let detail: Detail.SafeDIMockConfiguration
		            let safeDIBuilder: ((Detail, Token) -> Frame)?
		        }
		    }
		}

		extension Hall {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            frame: Frame.SafeDIMockConfiguration = .init(),
		            title: String = "hall",
		            _ safeDIBuilder: ((Frame, String) -> Hall)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                frame: frame,
		                title: title,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var frame: Frame.SafeDIMockConfiguration { __safeDI_storage.frame }
		        var title: String { __safeDI_storage.title }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Frame, String) -> Hall)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                frame: Frame.SafeDIMockConfiguration,
		                title: String,
		                safeDIBuilder: ((Frame, String) -> Hall)?
		            ) {
		                self.frame = frame
		                self.title = title
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let frame: Frame.SafeDIMockConfiguration
		            let title: String
		            let safeDIBuilder: ((Frame, String) -> Hall)?
		        }
		    }
		}

		extension Shell {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            hall: Hall.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Hall) -> Shell)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                hall: hall,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var hall: Hall.SafeDIMockConfiguration { __safeDI_storage.hall }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Hall) -> Shell)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                hall: Hall.SafeDIMockConfiguration,
		                safeDIBuilder: ((Hall) -> Shell)?
		            ) {
		                self.hall = hall
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let hall: Hall.SafeDIMockConfiguration
		            let safeDIBuilder: ((Hall) -> Shell)?
		        }
		    }
		}
		#endif

		"""#,
		"Types+SafeDIMock.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Inbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shell: Shell.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shell: shell
		            )
		        }

		        var shell: Shell.SafeDIMockConfiguration { __safeDI_storage.shell }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shell: Shell.SafeDIMockConfiguration
		            ) {
		                self.shell = shell
		            }

		            let shell: Shell.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Inbox {
		        func __safeDI_hall(safeDIOverrides: Hall.SafeDIMockConfiguration) -> Hall {
		            let frame: Frame = __safeDI_frame(safeDIOverrides: safeDIOverrides.frame)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(frame, safeDIOverrides.title) } else { Hall(frame: frame, title: safeDIOverrides.title) }
		        }
		        func __safeDI_frame(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		            let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Token() }
		            let detail: Detail = __safeDI_detail(token: token, safeDIOverrides: safeDIOverrides.detail)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(detail, token) } else { Frame(detail: detail, token: token) }
		        }
		        func __safeDI_detail(token: Token?, safeDIOverrides: Detail.SafeDIMockConfiguration) -> Detail {
		            let gauge: Gauge = Gauge.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.gauge)
		            let light: Light = Light.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.light)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, gauge, light) } else { Detail(token: token, gauge: gauge, light: light) }
		        }
		        func __safeDI_shell(safeDIOverrides: Shell.SafeDIMockConfiguration) -> Shell {
		            let hall: Hall = __safeDI_hall(safeDIOverrides: safeDIOverrides.hall)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(hall) } else { Shell(hall: hall) }
		        }
		        let shell: Shell = __safeDI_shell(safeDIOverrides: safeDIOverrides.shell)
		        return Inbox(shell: shell)
		    }
		}
		#endif

		#if DEBUG
		extension Gauge {
		    static func __safeDI_mockBuilder(safeDIOverrides: Gauge.SafeDIMockConfiguration) -> Gauge {
		        if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.level) } else { Gauge(level: safeDIOverrides.level) }
		    }
		}

		extension Light {
		    static func __safeDI_mockBuilder(safeDIOverrides: Light.SafeDIMockConfiguration) -> Light {
		        if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.color) } else { Light(color: safeDIOverrides.color) }
		    }
		}
		#endif

		#if DEBUG
		extension Outbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shell: Shell.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shell: shell
		            )
		        }

		        var shell: Shell.SafeDIMockConfiguration { __safeDI_storage.shell }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shell: Shell.SafeDIMockConfiguration
		            ) {
		                self.shell = shell
		            }

		            let shell: Shell.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Outbox {
		        func __safeDI_hall(safeDIOverrides: Hall.SafeDIMockConfiguration) -> Hall {
		            let frame: Frame = __safeDI_frame(safeDIOverrides: safeDIOverrides.frame)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(frame, safeDIOverrides.title) } else { Hall(frame: frame, title: safeDIOverrides.title) }
		        }
		        func __safeDI_frame(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		            let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Token() }
		            let detail: Detail = __safeDI_detail(token: token, safeDIOverrides: safeDIOverrides.detail)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(detail, token) } else { Frame(detail: detail, token: token) }
		        }
		        func __safeDI_detail(token: Token?, safeDIOverrides: Detail.SafeDIMockConfiguration) -> Detail {
		            let gauge: Gauge = Gauge.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.gauge)
		            let light: Light = Light.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.light)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, gauge, light) } else { Detail(token: token, gauge: gauge, light: light) }
		        }
		        func __safeDI_shell(safeDIOverrides: Shell.SafeDIMockConfiguration) -> Shell {
		            let hall: Hall = __safeDI_hall(safeDIOverrides: safeDIOverrides.hall)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(hall) } else { Shell(hall: hall) }
		        }
		        let shell: Shell = __safeDI_shell(safeDIOverrides: safeDIOverrides.shell)
		        return Outbox(shell: shell)
		    }
		}
		#endif

		#if DEBUG
		extension Sidebar {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            token: (() -> Ticket)? = nil,
		            badge: ((Ticket) -> Badge)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                token: token,
		                badge: badge
		            )
		        }

		        var token: (() -> Ticket)? { __safeDI_storage.token }
		        var badge: ((Ticket) -> Badge)? { __safeDI_storage.badge }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                token: (() -> Ticket)?,
		                badge: ((Ticket) -> Badge)?
		            ) {
		                self.token = token
		                self.badge = badge
		            }

		            let token: (() -> Ticket)?
		            let badge: ((Ticket) -> Badge)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Sidebar {
		        let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Ticket() }
		        let badge = if let safeDIBuilder = safeDIOverrides.badge { safeDIBuilder(token) } else { Badge(token: token) }
		        return Sidebar(token: token, badge: badge)
		    }
		}
		#endif
		"""#,
	]

	private static let noActorBuildsMainActorReversedFixture = #"""
	@MainActor
	@Instantiable(generateMock: true)
	public final class Inbox: Instantiable {
	    public init(shell: Shell) { self.shell = shell }
	    @Instantiated let shell: Shell
	}

	@MainActor
	@Instantiable(generateMock: true)
	public final class Outbox: Instantiable {
	    public init(shell: Shell) { self.shell = shell }
	    @Instantiated let shell: Shell
	}

	@MainActor
	@Instantiable
	public final class Shell: Instantiable {
	    public init(hall: Hall) { self.hall = hall }
	    @Instantiated let hall: Hall
	}

	@MainActor
	@Instantiable
	public final class Hall: Instantiable {
	    public init(frame: Frame, title: String = "hall") {
	        self.frame = frame
	        self.title = title
	    }
	    let title: String
	    @Instantiated let frame: Frame
	}

	@MainActor
	@Instantiable
	public final class Frame: Instantiable {
	    public init(detail: Detail, token: Token) {
	        self.detail = detail
	        self.token = token
	    }
	    @Instantiated let token: Token
	    @Instantiated let detail: Detail
	}

	@Instantiable
	public final class Detail: Instantiable {
	    public init(token: Token?, gauge: Gauge, light: Light) {
	        self.token = token
	        self.gauge = gauge
	        self.light = light
	    }
	    @Instantiated let light: Light
	    @Instantiated let gauge: Gauge
	    @Received(onlyIfAvailable: true) let token: Token?
	}

	@Instantiable
	public final class Badge: Instantiable {
	    public init(token: Ticket) { self.token = token }
	    @Received let token: Ticket
	}

	@MainActor
	@Instantiable(generateMock: true)
	public final class Sidebar: Instantiable {
	    public init(token: Ticket, badge: Badge) {
	        self.token = token
	        self.badge = badge
	    }
	    @Instantiated let badge: Badge
	    @Instantiated let token: Ticket
	}

	@Instantiable
	public final class Token: Instantiable {
	    public init() {}
	}

	@Instantiable
	public final class Gauge: Instantiable {
	    public init(level: Int = 3) { self.level = level }
	    let level: Int
	}


	@Instantiable
	public final class Ticket: Instantiable {
	    public init() {}
	}

	// On the main actor, built by `Detail`, which is on no actor and has no mock.
	@MainActor
	@Instantiable
	public final class Light: Instantiable {
	    public init(color: String = "green") { self.color = color }
	    let color: String
	}

	"""#

	private static let noActorBuildsMainActorReversedExpected: [String: String] = [
		"SafeDIMockConfiguration.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Light {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            color: String = "green",
		            _ safeDIBuilder: ((String) -> Light)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                color: color,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var color: String { __safeDI_storage.color }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((String) -> Light)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                color: String,
		                safeDIBuilder: ((String) -> Light)?
		            ) {
		                self.color = color
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let color: String
		            let safeDIBuilder: ((String) -> Light)?
		        }
		    }
		}

		extension Gauge {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            level: Int = 3,
		            _ safeDIBuilder: ((Int) -> Gauge)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                level: level,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var level: Int { __safeDI_storage.level }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Int) -> Gauge)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                level: Int,
		                safeDIBuilder: ((Int) -> Gauge)?
		            ) {
		                self.level = level
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let level: Int
		            let safeDIBuilder: ((Int) -> Gauge)?
		        }
		    }
		}

		extension Detail {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            light: Light.SafeDIMockConfiguration = .init(),
		            gauge: Gauge.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Token?, Gauge, Light) -> Detail)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                light: light,
		                gauge: gauge,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var light: Light.SafeDIMockConfiguration { __safeDI_storage.light }
		        var gauge: Gauge.SafeDIMockConfiguration { __safeDI_storage.gauge }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Token?, Gauge, Light) -> Detail)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                light: Light.SafeDIMockConfiguration,
		                gauge: Gauge.SafeDIMockConfiguration,
		                safeDIBuilder: ((Token?, Gauge, Light) -> Detail)?
		            ) {
		                self.light = light
		                self.gauge = gauge
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let light: Light.SafeDIMockConfiguration
		            let gauge: Gauge.SafeDIMockConfiguration
		            let safeDIBuilder: ((Token?, Gauge, Light) -> Detail)?
		        }
		    }
		}

		extension Frame {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            token: (() -> Token)? = nil,
		            detail: Detail.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Detail, Token) -> Frame)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                token: token,
		                detail: detail,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var token: (() -> Token)? { __safeDI_storage.token }
		        var detail: Detail.SafeDIMockConfiguration { __safeDI_storage.detail }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Detail, Token) -> Frame)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                token: (() -> Token)?,
		                detail: Detail.SafeDIMockConfiguration,
		                safeDIBuilder: ((Detail, Token) -> Frame)?
		            ) {
		                self.token = token
		                self.detail = detail
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let token: (() -> Token)?
		            let detail: Detail.SafeDIMockConfiguration
		            let safeDIBuilder: ((Detail, Token) -> Frame)?
		        }
		    }
		}

		extension Hall {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            frame: Frame.SafeDIMockConfiguration = .init(),
		            title: String = "hall",
		            _ safeDIBuilder: ((Frame, String) -> Hall)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                frame: frame,
		                title: title,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var frame: Frame.SafeDIMockConfiguration { __safeDI_storage.frame }
		        var title: String { __safeDI_storage.title }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Frame, String) -> Hall)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                frame: Frame.SafeDIMockConfiguration,
		                title: String,
		                safeDIBuilder: ((Frame, String) -> Hall)?
		            ) {
		                self.frame = frame
		                self.title = title
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let frame: Frame.SafeDIMockConfiguration
		            let title: String
		            let safeDIBuilder: ((Frame, String) -> Hall)?
		        }
		    }
		}

		extension Shell {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            hall: Hall.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Hall) -> Shell)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                hall: hall,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var hall: Hall.SafeDIMockConfiguration { __safeDI_storage.hall }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Hall) -> Shell)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                hall: Hall.SafeDIMockConfiguration,
		                safeDIBuilder: ((Hall) -> Shell)?
		            ) {
		                self.hall = hall
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let hall: Hall.SafeDIMockConfiguration
		            let safeDIBuilder: ((Hall) -> Shell)?
		        }
		    }
		}
		#endif

		"""#,
		"Types+SafeDIMock.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Inbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shell: Shell.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shell: shell
		            )
		        }

		        var shell: Shell.SafeDIMockConfiguration { __safeDI_storage.shell }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shell: Shell.SafeDIMockConfiguration
		            ) {
		                self.shell = shell
		            }

		            let shell: Shell.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Inbox {
		        func __safeDI_hall(safeDIOverrides: Hall.SafeDIMockConfiguration) -> Hall {
		            let frame: Frame = __safeDI_frame(safeDIOverrides: safeDIOverrides.frame)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(frame, safeDIOverrides.title) } else { Hall(frame: frame, title: safeDIOverrides.title) }
		        }
		        func __safeDI_frame(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		            let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Token() }
		            let detail: Detail = __safeDI_detail(token: token, safeDIOverrides: safeDIOverrides.detail)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(detail, token) } else { Frame(detail: detail, token: token) }
		        }
		        func __safeDI_detail(token: Token?, safeDIOverrides: Detail.SafeDIMockConfiguration) -> Detail {
		            let light: Light = Light.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.light)
		            let gauge: Gauge = Gauge.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.gauge)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, gauge, light) } else { Detail(token: token, gauge: gauge, light: light) }
		        }
		        func __safeDI_shell(safeDIOverrides: Shell.SafeDIMockConfiguration) -> Shell {
		            let hall: Hall = __safeDI_hall(safeDIOverrides: safeDIOverrides.hall)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(hall) } else { Shell(hall: hall) }
		        }
		        let shell: Shell = __safeDI_shell(safeDIOverrides: safeDIOverrides.shell)
		        return Inbox(shell: shell)
		    }
		}
		#endif

		#if DEBUG
		extension Gauge {
		    static func __safeDI_mockBuilder(safeDIOverrides: Gauge.SafeDIMockConfiguration) -> Gauge {
		        if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.level) } else { Gauge(level: safeDIOverrides.level) }
		    }
		}

		extension Light {
		    static func __safeDI_mockBuilder(safeDIOverrides: Light.SafeDIMockConfiguration) -> Light {
		        if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.color) } else { Light(color: safeDIOverrides.color) }
		    }
		}
		#endif

		#if DEBUG
		extension Outbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shell: Shell.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shell: shell
		            )
		        }

		        var shell: Shell.SafeDIMockConfiguration { __safeDI_storage.shell }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shell: Shell.SafeDIMockConfiguration
		            ) {
		                self.shell = shell
		            }

		            let shell: Shell.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Outbox {
		        func __safeDI_hall(safeDIOverrides: Hall.SafeDIMockConfiguration) -> Hall {
		            let frame: Frame = __safeDI_frame(safeDIOverrides: safeDIOverrides.frame)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(frame, safeDIOverrides.title) } else { Hall(frame: frame, title: safeDIOverrides.title) }
		        }
		        func __safeDI_frame(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		            let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Token() }
		            let detail: Detail = __safeDI_detail(token: token, safeDIOverrides: safeDIOverrides.detail)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(detail, token) } else { Frame(detail: detail, token: token) }
		        }
		        func __safeDI_detail(token: Token?, safeDIOverrides: Detail.SafeDIMockConfiguration) -> Detail {
		            let light: Light = Light.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.light)
		            let gauge: Gauge = Gauge.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.gauge)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, gauge, light) } else { Detail(token: token, gauge: gauge, light: light) }
		        }
		        func __safeDI_shell(safeDIOverrides: Shell.SafeDIMockConfiguration) -> Shell {
		            let hall: Hall = __safeDI_hall(safeDIOverrides: safeDIOverrides.hall)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(hall) } else { Shell(hall: hall) }
		        }
		        let shell: Shell = __safeDI_shell(safeDIOverrides: safeDIOverrides.shell)
		        return Outbox(shell: shell)
		    }
		}
		#endif

		#if DEBUG
		extension Sidebar {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            token: (() -> Ticket)? = nil,
		            badge: ((Ticket) -> Badge)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                token: token,
		                badge: badge
		            )
		        }

		        var token: (() -> Ticket)? { __safeDI_storage.token }
		        var badge: ((Ticket) -> Badge)? { __safeDI_storage.badge }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                token: (() -> Ticket)?,
		                badge: ((Ticket) -> Badge)?
		            ) {
		                self.token = token
		                self.badge = badge
		            }

		            let token: (() -> Ticket)?
		            let badge: ((Ticket) -> Badge)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Sidebar {
		        let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Ticket() }
		        let badge = if let safeDIBuilder = safeDIOverrides.badge { safeDIBuilder(token) } else { Badge(token: token) }
		        return Sidebar(token: token, badge: badge)
		    }
		}
		#endif
		"""#,
	]

	private static let propertyNothingFulfillsFixture = #"""
	@Instantiable(generateMock: true)
	public final class Inbox: Instantiable {
	    public init(shell: Shell) { self.shell = shell }
	    @Instantiated let shell: Shell
	}

	@Instantiable(generateMock: true)
	public final class Outbox: Instantiable {
	    public init(shell: Shell) { self.shell = shell }
	    @Instantiated let shell: Shell
	}

	@Instantiable
	public final class Shell: Instantiable {
	    public init(hall: Hall) { self.hall = hall }
	    @Instantiated let hall: Hall
	}

	@Instantiable
	public final class Hall: Instantiable {
	    public init(frame: Frame, title: String = "hall") {
	        self.frame = frame
	        self.title = title
	    }
	    @Instantiated let frame: Frame
	    let title: String
	}
	@Instantiable
	public final class Frame: Instantiable {
	    public init(detail: Detail, gauge: Gauge) {
	        self.detail = detail
	        self.gauge = gauge
	    }
	    @Instantiated let detail: Detail
	    @Instantiated let gauge: Gauge
	}

	// The leaf of the chain instantiates a property no `@Instantiable` type fulfills.
	@Instantiable
	public final class Detail: Instantiable {
	    public init(token: Token, title: String = "detail") {
	        self.token = token
	        self.title = title
	    }
	    @Instantiated let token: Token
	    let title: String
	}

	public final class Token {}

	@Instantiable(generateMock: true)
	public final class Gauge: Instantiable {
	    public init(level: Int = 3) { self.level = level }
	    let level: Int
	}

	"""#

	private static let propertyNothingFulfillsExpected: [String: String] = [
		"SafeDIMockConfiguration.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Detail {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            title: String = "detail",
		            _ safeDIBuilder: ((Token, String) -> Detail)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                title: title,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var title: String { __safeDI_storage.title }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Token, String) -> Detail)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                title: String,
		                safeDIBuilder: ((Token, String) -> Detail)?
		            ) {
		                self.title = title
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let title: String
		            let safeDIBuilder: ((Token, String) -> Detail)?
		        }
		    }
		}

		extension Frame {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            detail: Detail.SafeDIMockConfiguration = .init(),
		            gauge: Gauge.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Detail, Gauge) -> Frame)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                detail: detail,
		                gauge: gauge,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var detail: Detail.SafeDIMockConfiguration { __safeDI_storage.detail }
		        var gauge: Gauge.SafeDIMockConfiguration { __safeDI_storage.gauge }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Detail, Gauge) -> Frame)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                detail: Detail.SafeDIMockConfiguration,
		                gauge: Gauge.SafeDIMockConfiguration,
		                safeDIBuilder: ((Detail, Gauge) -> Frame)?
		            ) {
		                self.detail = detail
		                self.gauge = gauge
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let detail: Detail.SafeDIMockConfiguration
		            let gauge: Gauge.SafeDIMockConfiguration
		            let safeDIBuilder: ((Detail, Gauge) -> Frame)?
		        }
		    }
		}

		extension Hall {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            frame: Frame.SafeDIMockConfiguration = .init(),
		            title: String = "hall",
		            _ safeDIBuilder: ((Frame, String) -> Hall)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                frame: frame,
		                title: title,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var frame: Frame.SafeDIMockConfiguration { __safeDI_storage.frame }
		        var title: String { __safeDI_storage.title }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Frame, String) -> Hall)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                frame: Frame.SafeDIMockConfiguration,
		                title: String,
		                safeDIBuilder: ((Frame, String) -> Hall)?
		            ) {
		                self.frame = frame
		                self.title = title
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let frame: Frame.SafeDIMockConfiguration
		            let title: String
		            let safeDIBuilder: ((Frame, String) -> Hall)?
		        }
		    }
		}

		extension Shell {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            hall: Hall.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Hall) -> Shell)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                hall: hall,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var hall: Hall.SafeDIMockConfiguration { __safeDI_storage.hall }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Hall) -> Shell)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                hall: Hall.SafeDIMockConfiguration,
		                safeDIBuilder: ((Hall) -> Shell)?
		            ) {
		                self.hall = hall
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let hall: Hall.SafeDIMockConfiguration
		            let safeDIBuilder: ((Hall) -> Shell)?
		        }
		    }
		}
		#endif

		"""#,
		"Types+SafeDIMock.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Gauge {
		    static func mock(
		        level: Int = 3
		    ) -> Gauge {
		        return Gauge(level: level)
		    }
		}
		#endif

		#if DEBUG
		extension Gauge {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            level: Int = 3,
		            _ safeDIBuilder: ((Int) -> Gauge)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                level: level,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var level: Int { __safeDI_storage.level }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Int) -> Gauge)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                level: Int,
		                safeDIBuilder: ((Int) -> Gauge)?
		            ) {
		                self.level = level
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let level: Int
		            let safeDIBuilder: ((Int) -> Gauge)?
		        }
		    }
		}
		#endif

		#if DEBUG
		extension Gauge {
		    static func __safeDI_mockBuilder(safeDIOverrides: Gauge.SafeDIMockConfiguration) -> Gauge {
		        if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.level) } else { Gauge(level: safeDIOverrides.level) }
		    }
		}
		#endif

		#if DEBUG
		extension Inbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shell: Shell.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shell: shell
		            )
		        }

		        var shell: Shell.SafeDIMockConfiguration { __safeDI_storage.shell }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shell: Shell.SafeDIMockConfiguration
		            ) {
		                self.shell = shell
		            }

		            let shell: Shell.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        token: Token,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Inbox {
		        func __safeDI_hall(safeDIOverrides: Hall.SafeDIMockConfiguration) -> Hall {
		            let frame: Frame = __safeDI_frame(safeDIOverrides: safeDIOverrides.frame)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(frame, safeDIOverrides.title) } else { Hall(frame: frame, title: safeDIOverrides.title) }
		        }
		        func __safeDI_frame(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		            let detail: Detail = __safeDI_detail(safeDIOverrides: safeDIOverrides.detail)
		            let gauge: Gauge = Gauge.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.gauge)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(detail, gauge) } else { Frame(detail: detail, gauge: gauge) }
		        }
		        func __safeDI_detail(safeDIOverrides: Detail.SafeDIMockConfiguration) -> Detail {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, safeDIOverrides.title) } else { Detail(token: token, title: safeDIOverrides.title) }
		        }
		        func __safeDI_shell(safeDIOverrides: Shell.SafeDIMockConfiguration) -> Shell {
		            let hall: Hall = __safeDI_hall(safeDIOverrides: safeDIOverrides.hall)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(hall) } else { Shell(hall: hall) }
		        }
		        let shell: Shell = __safeDI_shell(safeDIOverrides: safeDIOverrides.shell)
		        return Inbox(shell: shell)
		    }
		}
		#endif

		#if DEBUG
		extension Outbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shell: Shell.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shell: shell
		            )
		        }

		        var shell: Shell.SafeDIMockConfiguration { __safeDI_storage.shell }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shell: Shell.SafeDIMockConfiguration
		            ) {
		                self.shell = shell
		            }

		            let shell: Shell.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        token: Token,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Outbox {
		        func __safeDI_hall(safeDIOverrides: Hall.SafeDIMockConfiguration) -> Hall {
		            let frame: Frame = __safeDI_frame(safeDIOverrides: safeDIOverrides.frame)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(frame, safeDIOverrides.title) } else { Hall(frame: frame, title: safeDIOverrides.title) }
		        }
		        func __safeDI_frame(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		            let detail: Detail = __safeDI_detail(safeDIOverrides: safeDIOverrides.detail)
		            let gauge: Gauge = Gauge.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.gauge)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(detail, gauge) } else { Frame(detail: detail, gauge: gauge) }
		        }
		        func __safeDI_detail(safeDIOverrides: Detail.SafeDIMockConfiguration) -> Detail {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, safeDIOverrides.title) } else { Detail(token: token, title: safeDIOverrides.title) }
		        }
		        func __safeDI_shell(safeDIOverrides: Shell.SafeDIMockConfiguration) -> Shell {
		            let hall: Hall = __safeDI_hall(safeDIOverrides: safeDIOverrides.hall)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(hall) } else { Shell(hall: hall) }
		        }
		        let shell: Shell = __safeDI_shell(safeDIOverrides: safeDIOverrides.shell)
		        return Outbox(shell: shell)
		    }
		}
		#endif
		"""#,
	]

	private static let callsRenameFixture = #"""
	@Instantiable(generateMock: true)
	public final class Inbox: Instantiable {
	    public init(shell: Shell) { self.shell = shell }
	    @Instantiated let shell: Shell
	}

	@Instantiable(generateMock: true)
	public final class Outbox: Instantiable {
	    public init(shell: Shell) { self.shell = shell }
	    @Instantiated let shell: Shell
	}

	@Instantiable
	public final class Shell: Instantiable {
	    public init(hall: Hall) { self.hall = hall }
	    @Instantiated let hall: Hall
	}

	@Instantiable
	public final class Hall: Instantiable {
	    public init(frame: Frame, title: String = "hall") {
	        self.frame = frame
	        self.title = title
	    }
	    @Instantiated let frame: Frame
	    let title: String
	}
	@Instantiable
	public final class Frame: Instantiable {
	    public init(detail: Detail, gauge: Gauge) {
	        self.detail = detail
	        self.gauge = gauge
	    }
	    @Instantiated let detail: Detail
	    @Instantiated let gauge: Gauge
	}

	// The leaf of the chain calls a rename: it receives `gauge` as `meter`.
	@Instantiable
	public final class Detail: Instantiable {
	    public init(meter: Gauge, title: String = "detail") {
	        self.meter = meter
	        self.title = title
	    }
	    @Received(fulfilledByDependencyNamed: "gauge", ofType: Gauge.self) let meter: Gauge
	    let title: String
	}

	@Instantiable(generateMock: true)
	public final class Gauge: Instantiable {
	    public init(level: Int = 3) { self.level = level }
	    let level: Int
	}

	"""#

	private static let callsRenameExpected: [String: String] = [
		"SafeDIMockConfiguration.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Detail {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            title: String = "detail",
		            _ safeDIBuilder: ((Gauge, String) -> Detail)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                title: title,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var title: String { __safeDI_storage.title }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Gauge, String) -> Detail)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                title: String,
		                safeDIBuilder: ((Gauge, String) -> Detail)?
		            ) {
		                self.title = title
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let title: String
		            let safeDIBuilder: ((Gauge, String) -> Detail)?
		        }
		    }
		}

		extension Frame {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            gauge: Gauge.SafeDIMockConfiguration = .init(),
		            detail: Detail.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Detail, Gauge) -> Frame)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                gauge: gauge,
		                detail: detail,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var gauge: Gauge.SafeDIMockConfiguration { __safeDI_storage.gauge }
		        var detail: Detail.SafeDIMockConfiguration { __safeDI_storage.detail }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Detail, Gauge) -> Frame)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                gauge: Gauge.SafeDIMockConfiguration,
		                detail: Detail.SafeDIMockConfiguration,
		                safeDIBuilder: ((Detail, Gauge) -> Frame)?
		            ) {
		                self.gauge = gauge
		                self.detail = detail
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let gauge: Gauge.SafeDIMockConfiguration
		            let detail: Detail.SafeDIMockConfiguration
		            let safeDIBuilder: ((Detail, Gauge) -> Frame)?
		        }
		    }
		}

		extension Hall {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            frame: Frame.SafeDIMockConfiguration = .init(),
		            title: String = "hall",
		            _ safeDIBuilder: ((Frame, String) -> Hall)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                frame: frame,
		                title: title,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var frame: Frame.SafeDIMockConfiguration { __safeDI_storage.frame }
		        var title: String { __safeDI_storage.title }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Frame, String) -> Hall)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                frame: Frame.SafeDIMockConfiguration,
		                title: String,
		                safeDIBuilder: ((Frame, String) -> Hall)?
		            ) {
		                self.frame = frame
		                self.title = title
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let frame: Frame.SafeDIMockConfiguration
		            let title: String
		            let safeDIBuilder: ((Frame, String) -> Hall)?
		        }
		    }
		}

		extension Shell {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            hall: Hall.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Hall) -> Shell)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                hall: hall,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var hall: Hall.SafeDIMockConfiguration { __safeDI_storage.hall }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Hall) -> Shell)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                hall: Hall.SafeDIMockConfiguration,
		                safeDIBuilder: ((Hall) -> Shell)?
		            ) {
		                self.hall = hall
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let hall: Hall.SafeDIMockConfiguration
		            let safeDIBuilder: ((Hall) -> Shell)?
		        }
		    }
		}
		#endif

		"""#,
		"Types+SafeDIMock.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Gauge {
		    static func mock(
		        level: Int = 3
		    ) -> Gauge {
		        return Gauge(level: level)
		    }
		}
		#endif

		#if DEBUG
		extension Gauge {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            level: Int = 3,
		            _ safeDIBuilder: ((Int) -> Gauge)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                level: level,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var level: Int { __safeDI_storage.level }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Int) -> Gauge)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                level: Int,
		                safeDIBuilder: ((Int) -> Gauge)?
		            ) {
		                self.level = level
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let level: Int
		            let safeDIBuilder: ((Int) -> Gauge)?
		        }
		    }
		}
		#endif

		#if DEBUG
		extension Gauge {
		    static func __safeDI_mockBuilder(safeDIOverrides: Gauge.SafeDIMockConfiguration) -> Gauge {
		        if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.level) } else { Gauge(level: safeDIOverrides.level) }
		    }
		}
		#endif

		#if DEBUG
		extension Inbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shell: Shell.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shell: shell
		            )
		        }

		        var shell: Shell.SafeDIMockConfiguration { __safeDI_storage.shell }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shell: Shell.SafeDIMockConfiguration
		            ) {
		                self.shell = shell
		            }

		            let shell: Shell.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Inbox {
		        func __safeDI_hall(safeDIOverrides: Hall.SafeDIMockConfiguration) -> Hall {
		            let frame: Frame = __safeDI_frame(safeDIOverrides: safeDIOverrides.frame)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(frame, safeDIOverrides.title) } else { Hall(frame: frame, title: safeDIOverrides.title) }
		        }
		        func __safeDI_frame(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		            let gauge: Gauge = Gauge.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.gauge)
		            let detail: Detail = __safeDI_detail(gauge: gauge, safeDIOverrides: safeDIOverrides.detail)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(detail, gauge) } else { Frame(detail: detail, gauge: gauge) }
		        }
		        func __safeDI_detail(gauge: Gauge, safeDIOverrides: Detail.SafeDIMockConfiguration) -> Detail {
		            let meter: Gauge = gauge // Declared as Detail.meter
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(meter, safeDIOverrides.title) } else { Detail(meter: meter, title: safeDIOverrides.title) }
		        }
		        func __safeDI_shell(safeDIOverrides: Shell.SafeDIMockConfiguration) -> Shell {
		            let hall: Hall = __safeDI_hall(safeDIOverrides: safeDIOverrides.hall)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(hall) } else { Shell(hall: hall) }
		        }
		        let shell: Shell = __safeDI_shell(safeDIOverrides: safeDIOverrides.shell)
		        return Inbox(shell: shell)
		    }
		}
		#endif

		#if DEBUG
		extension Outbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            shell: Shell.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                shell: shell
		            )
		        }

		        var shell: Shell.SafeDIMockConfiguration { __safeDI_storage.shell }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                shell: Shell.SafeDIMockConfiguration
		            ) {
		                self.shell = shell
		            }

		            let shell: Shell.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Outbox {
		        func __safeDI_hall(safeDIOverrides: Hall.SafeDIMockConfiguration) -> Hall {
		            let frame: Frame = __safeDI_frame(safeDIOverrides: safeDIOverrides.frame)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(frame, safeDIOverrides.title) } else { Hall(frame: frame, title: safeDIOverrides.title) }
		        }
		        func __safeDI_frame(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		            let gauge: Gauge = Gauge.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.gauge)
		            let detail: Detail = __safeDI_detail(gauge: gauge, safeDIOverrides: safeDIOverrides.detail)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(detail, gauge) } else { Frame(detail: detail, gauge: gauge) }
		        }
		        func __safeDI_detail(gauge: Gauge, safeDIOverrides: Detail.SafeDIMockConfiguration) -> Detail {
		            let meter: Gauge = gauge // Declared as Detail.meter
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(meter, safeDIOverrides.title) } else { Detail(meter: meter, title: safeDIOverrides.title) }
		        }
		        func __safeDI_shell(safeDIOverrides: Shell.SafeDIMockConfiguration) -> Shell {
		            let hall: Hall = __safeDI_hall(safeDIOverrides: safeDIOverrides.hall)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(hall) } else { Shell(hall: hall) }
		        }
		        let shell: Shell = __safeDI_shell(safeDIOverrides: safeDIOverrides.shell)
		        return Outbox(shell: shell)
		    }
		}
		#endif
		"""#,
	]

	private static let rowWithoutRecordFixture = #"""
	@Instantiable(generateMock: true)
	public struct AlphaRoot: Instantiable {
	    public init(token: Token, screen: Screen) {
	        self.token = token
	        self.screen = screen
	    }

	    @Instantiated let token: Token
	    @Instantiated let screen: Screen
	}

	@Instantiable(generateMock: true)
	public struct BetaRoot: Instantiable {
	    public init(token: Token, screen: Screen) {
	        self.token = token
	        self.screen = screen
	    }

	    @Instantiated let token: Token
	    @Instantiated let screen: Screen
	}

	@Instantiable
	public struct Screen: Instantiable {
	    public init(featureBuilder: Instantiator<Feature>) {
	        self.featureBuilder = featureBuilder
	    }

	    @Instantiated let featureBuilder: Instantiator<Feature>
	}

	@Instantiable(generateMock: true)
	public struct Feature: Instantiable {
	    public init(client: Client) {
	        self.client = client
	    }

	    @Instantiated let client: Client
	}

	@Instantiable
	extension Client: Instantiable {
	    public static func instantiate(retryCount: Int = 3, pollInterval: @autoclosure @escaping @Sendable () -> Int = 3) -> Client {
	        Client()
	    }
	}

	public struct Client {
	    public init() {}
	}

	@Instantiable
	public struct Token: Instantiable, Sendable {
	    public init() {}
	}

	"""#

	private static let rowWithoutRecordExpected: [String: String] = [
		"SafeDIMockConfiguration.swift": generatedFileHeader + #"""
		#if DEBUG
		extension Client {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            retryCount: Int = 3,
		            pollInterval: @autoclosure @escaping @Sendable () -> Int = 3,
		            _ safeDIBuilder: ((Int, Int) -> Client)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                retryCount: retryCount,
		                pollInterval: pollInterval,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var retryCount: Int { __safeDI_storage.retryCount }
		        var pollInterval: @Sendable () -> Int { __safeDI_storage.pollInterval }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Int, Int) -> Client)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                retryCount: Int,
		                pollInterval: @escaping @Sendable () -> Int,
		                safeDIBuilder: ((Int, Int) -> Client)?
		            ) {
		                self.retryCount = retryCount
		                self.pollInterval = pollInterval
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let retryCount: Int
		            let pollInterval: @Sendable () -> Int
		            let safeDIBuilder: ((Int, Int) -> Client)?
		        }
		    }
		}

		extension Screen {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            featureBuilder: Feature.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Instantiator<Feature>) -> Screen)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                featureBuilder: featureBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var featureBuilder: Feature.SafeDIMockConfiguration { __safeDI_storage.featureBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<Feature>) -> Screen)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                featureBuilder: Feature.SafeDIMockConfiguration,
		                safeDIBuilder: ((Instantiator<Feature>) -> Screen)?
		            ) {
		                self.featureBuilder = featureBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let featureBuilder: Feature.SafeDIMockConfiguration
		            let safeDIBuilder: ((Instantiator<Feature>) -> Screen)?
		        }
		    }
		}
		#endif

		"""#,
		"Types+SafeDIMock.swift": generatedFileHeader + #"""
		#if DEBUG
		extension AlphaRoot {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            token: (() -> Token)? = nil,
		            screen: Screen.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                token: token,
		                screen: screen
		            )
		        }

		        var token: (() -> Token)? { __safeDI_storage.token }
		        var screen: Screen.SafeDIMockConfiguration { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                token: (() -> Token)?,
		                screen: Screen.SafeDIMockConfiguration
		            ) {
		                self.token = token
		                self.screen = screen
		            }

		            let token: (() -> Token)?
		            let screen: Screen.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> AlphaRoot {
		        let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Token() }
		        func __safeDI_screen(safeDIOverrides: Screen.SafeDIMockConfiguration) -> Screen {
		            let featureBuilder = Instantiator<Feature> {
		                Feature.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.featureBuilder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(featureBuilder) } else { Screen(featureBuilder: featureBuilder) }
		        }
		        let screen: Screen = __safeDI_screen(safeDIOverrides: safeDIOverrides.screen)
		        return AlphaRoot(token: token, screen: screen)
		    }
		}
		#endif

		#if DEBUG
		extension BetaRoot {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            token: (() -> Token)? = nil,
		            screen: Screen.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                token: token,
		                screen: screen
		            )
		        }

		        var token: (() -> Token)? { __safeDI_storage.token }
		        var screen: Screen.SafeDIMockConfiguration { __safeDI_storage.screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                token: (() -> Token)?,
		                screen: Screen.SafeDIMockConfiguration
		            ) {
		                self.token = token
		                self.screen = screen
		            }

		            let token: (() -> Token)?
		            let screen: Screen.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> BetaRoot {
		        let token = if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Token() }
		        func __safeDI_screen(safeDIOverrides: Screen.SafeDIMockConfiguration) -> Screen {
		            let featureBuilder = Instantiator<Feature> {
		                Feature.__safeDI_mockBuilder(safeDIOverrides: safeDIOverrides.featureBuilder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(featureBuilder) } else { Screen(featureBuilder: featureBuilder) }
		        }
		        let screen: Screen = __safeDI_screen(safeDIOverrides: safeDIOverrides.screen)
		        return BetaRoot(token: token, screen: screen)
		    }
		}
		#endif

		#if DEBUG
		extension Feature {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            client: Client.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                client: client
		            )
		        }

		        var client: Client.SafeDIMockConfiguration { __safeDI_storage.client }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                client: Client.SafeDIMockConfiguration
		            ) {
		                self.client = client
		            }

		            let client: Client.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Feature {
		        func __safeDI_client(safeDIOverrides: Client.SafeDIMockConfiguration) -> Client {
		            let __safeDI_pollInterval__default = safeDIOverrides.pollInterval
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.retryCount, __safeDI_pollInterval__default()) } else { Client.instantiate(retryCount: safeDIOverrides.retryCount, pollInterval: __safeDI_pollInterval__default()) }
		        }
		        let client: Client = __safeDI_client(safeDIOverrides: safeDIOverrides.client)
		        return Feature(client: client)
		    }
		}
		#endif

		#if DEBUG
		extension Feature {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            client: Client.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Client) -> Feature)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                client: client,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var client: Client.SafeDIMockConfiguration { __safeDI_storage.client }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Client) -> Feature)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                client: Client.SafeDIMockConfiguration,
		                safeDIBuilder: ((Client) -> Feature)?
		            ) {
		                self.client = client
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let client: Client.SafeDIMockConfiguration
		            let safeDIBuilder: ((Client) -> Feature)?
		        }
		    }
		}
		#endif

		#if DEBUG
		extension Feature {
		    static func __safeDI_mockBuilder(safeDIOverrides: Feature.SafeDIMockConfiguration) -> Feature {
		        func __safeDI_client(safeDIOverrides: Client.SafeDIMockConfiguration) -> Client {
		            let __safeDI_pollInterval__default = safeDIOverrides.pollInterval
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.retryCount, __safeDI_pollInterval__default()) } else { Client.instantiate(retryCount: safeDIOverrides.retryCount, pollInterval: __safeDI_pollInterval__default()) }
		        }
		        let client: Client = __safeDI_client(safeDIOverrides: safeDIOverrides.client)
		        return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(client) } else { Feature(client: client) }
		    }
		}
		#endif
		"""#,
	]

	private static let mockWrittenElsewhereFeatureFixture = #"""
	@Instantiable(generateMock: true)
	public final class Panel: Instantiable {
	    public init(title: String = "panel") { self.title = title }
	    let title: String
	}
	"""#

	private static let mockWrittenElsewhereMidFixture = #"""
	import Feature

	@Instantiable(generateMock: true)
	public final class Inbox: Instantiable {
	    public init(frame: Frame) { self.frame = frame }
	    @Instantiated let frame: Frame
	}

	@Instantiable(generateMock: true)
	public final class Outbox: Instantiable {
	    public init(frame: Frame) { self.frame = frame }
	    @Instantiated let frame: Frame
	}

	@Instantiable
	public final class Frame: Instantiable {
	    public init(panel: Panel) { self.panel = panel }
	    @Instantiated let panel: Panel
	}
	"""#

	private static let mockWrittenElsewhereExpected: [String: String] = [
		"Mid.swift": generatedFileHeader + #"""
		#if canImport(Feature)
		import Feature
		#endif

		#if DEBUG
		extension Inbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            frame: Frame.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                frame: frame
		            )
		        }

		        var frame: Frame.SafeDIMockConfiguration { __safeDI_storage.frame }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                frame: Frame.SafeDIMockConfiguration
		            ) {
		                self.frame = frame
		            }

		            let frame: Frame.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Inbox {
		        func __safeDI_panel(safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.title) } else { Panel(title: safeDIOverrides.title) }
		        }
		        func __safeDI_frame(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		            let panel: Panel = __safeDI_panel(safeDIOverrides: safeDIOverrides.panel)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(panel) } else { Frame(panel: panel) }
		        }
		        let frame: Frame = __safeDI_frame(safeDIOverrides: safeDIOverrides.frame)
		        return Inbox(frame: frame)
		    }
		}
		#endif

		#if DEBUG
		extension Outbox {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            frame: Frame.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                frame: frame
		            )
		        }

		        var frame: Frame.SafeDIMockConfiguration { __safeDI_storage.frame }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                frame: Frame.SafeDIMockConfiguration
		            ) {
		                self.frame = frame
		            }

		            let frame: Frame.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Outbox {
		        func __safeDI_panel(safeDIOverrides: Panel.SafeDIMockConfiguration) -> Panel {
		            if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.title) } else { Panel(title: safeDIOverrides.title) }
		        }
		        func __safeDI_frame(safeDIOverrides: Frame.SafeDIMockConfiguration) -> Frame {
		            let panel: Panel = __safeDI_panel(safeDIOverrides: safeDIOverrides.panel)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(panel) } else { Frame(panel: panel) }
		        }
		        let frame: Frame = __safeDI_frame(safeDIOverrides: safeDIOverrides.frame)
		        return Outbox(frame: frame)
		    }
		}
		#endif

		#if DEBUG
		extension Panel {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            title: String = "panel",
		            _ safeDIBuilder: ((String) -> Panel)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                title: title,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var title: String { __safeDI_storage.title }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((String) -> Panel)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                title: String,
		                safeDIBuilder: ((String) -> Panel)?
		            ) {
		                self.title = title
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let title: String
		            let safeDIBuilder: ((String) -> Panel)?
		        }
		    }
		}

		extension Frame {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            panel: Panel.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Panel) -> Frame)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                panel: panel,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var panel: Panel.SafeDIMockConfiguration { __safeDI_storage.panel }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Panel) -> Frame)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                panel: Panel.SafeDIMockConfiguration,
		                safeDIBuilder: ((Panel) -> Frame)?
		            ) {
		                self.panel = panel
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let panel: Panel.SafeDIMockConfiguration
		            let safeDIBuilder: ((Panel) -> Frame)?
		        }
		    }
		}
		#endif

		"""#,
	]
}
