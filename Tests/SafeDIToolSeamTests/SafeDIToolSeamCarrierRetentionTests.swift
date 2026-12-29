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

/// Rule 3 of the seam contract on carriers: a builder the seam's carriers hand a place keeps alive only what that
/// place's fill reads, as the inline build's builder does. Each cell builds a graph across two modules with a seam and
/// again with every type built inline, and the comparator holds each SafeDI wrapper the root's value holds, with what
/// one call of it builds, releases the root, and counts the instances each build keeps alive.
struct SafeDIToolSeamCarrierRetentionTests: ~Copyable {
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

	@Test(arguments: PlaceWrapper.allCases, PlacePosition.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func retention_placeWrapperKeepsOnlyItsFillsReads_whenSiblingPlaceReadsAnotherValue(wrapper: PlaceWrapper, position: PlacePosition) async throws {
		let modules = CarrierCells.modules(
			seam: Self.siblingSeam(wrapper: wrapper, position: position),
			app: [Self.apiImpl(reading: "first: First"), Self.loggerImpl(reading: "second: Second"), CarrierCellRoot.structRoot.declaration(building: "home: Home")],
		)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)

		try await CarrierCells.expectValuesAndRetentionEqualInlineBuild(output, modules: modules, samples: Self.screenSamples, filesToDelete: &filesToDelete)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func retention_siblingPlacesKeepOnlyTheirOwnReads_whenSiblingsReadUnequalSets() async throws {
		let modules = CarrierCells.modules(
			seam: [
				"public protocol Api {}",
				"public protocol Logger {}",
				seamFixtureType(named: "First", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Second", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Third", isFinalClass: true, declarations: []),
				seamFixtureType(named: "ScreenA", isFinalClass: true, declarations: ["@Instantiated let api: any Api"]),
				seamFixtureType(named: "ScreenB", isFinalClass: true, declarations: ["@Instantiated let logger: any Logger"]),
				seamFixtureType(named: "Screen", isFinalClass: true, declarations: [
					"@Forwarded let id: Int",
					"@Instantiated let first: First",
					"@Instantiated let second: Second",
					"@Instantiated let third: Third",
					"@Instantiated let screenABuilder: Instantiator<ScreenA>",
					"@Instantiated let screenBBuilder: Instantiator<ScreenB>",
				]),
				seamFixtureType(named: "Home", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let screenBuilder: Instantiator<Screen>"]),
			],
			app: [Self.apiImpl(reading: "first: First", "second: Second"), Self.loggerImpl(reading: "second: Second", "third: Third"), CarrierCellRoot.structRoot.declaration(building: "home: Home")],
		)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)

		try await CarrierCells.expectValuesAndRetentionEqualInlineBuild(output, modules: modules, samples: Self.screenSamples, filesToDelete: &filesToDelete)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func retention_childBuilderKeepsOnlyItsSubset_whenChildReadsStrictSubsetOfParentsValues() async throws {
		let modules = CarrierCells.modules(
			seam: [
				"public protocol Api {}",
				"public protocol Logger {}",
				seamFixtureType(named: "First", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Second", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Detail", isFinalClass: true, declarations: ["@Instantiated let api: any Api"]),
				seamFixtureType(named: "Screen", isFinalClass: true, declarations: [
					"@Forwarded let id: Int",
					"@Instantiated let first: First",
					"@Instantiated let second: Second",
					"@Instantiated let logger: any Logger",
					"@Instantiated let detailBuilder: Instantiator<Detail>",
				]),
				seamFixtureType(named: "Home", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let screenBuilder: Instantiator<Screen>"]),
			],
			app: [Self.apiImpl(reading: "first: First"), Self.loggerImpl(reading: "first: First", "second: Second"), CarrierCellRoot.structRoot.declaration(building: "home: Home")],
		)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)

		try await CarrierCells.expectValuesAndRetentionEqualInlineBuild(output, modules: modules, samples: Self.screenSamples, filesToDelete: &filesToDelete)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func retention_noRetainCycle_whenLoopScreensReadSeamValue() async throws {
		let modules = CarrierCells.modules(
			seam: [
				"public protocol Api {}",
				seamFixtureType(named: "Session", isFinalClass: true, declarations: []),
				seamFixtureType(named: "ScreenA", isFinalClass: true, declarations: ["@Forwarded let id: Int", "@Instantiated let api: any Api", "@Received let screenBBuilder: Instantiator<ScreenB>"]),
				seamFixtureType(named: "ScreenB", isFinalClass: true, declarations: ["@Forwarded let id: Int", "@Instantiated let api: any Api", "@Received let screenABuilder: Instantiator<ScreenA>"]),
				seamFixtureType(named: "Home", isSeam: true, isFinalClass: true, declarations: [
					"@Instantiated let session: Session",
					"@Instantiated let screenABuilder: Instantiator<ScreenA>",
					"@Instantiated let screenBBuilder: Instantiator<ScreenB>",
				]),
			],
			app: [Self.apiImpl(reading: "id: Int", "session: Session"), CarrierCellRoot.structRoot.declaration(building: "home: Home")],
		)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)

		try await CarrierCells.expectValuesAndRetentionEqualInlineBuild(
			output,
			modules: modules,
			samples: ["ScreenA", "ScreenB"].map { DifferentialValueSample(type: "\($0).ForwardedProperties", expression: "7") },
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func retention_passUpKeepsOnlyItsPlacesReads_whenPassedUpPlacesSitAtTwoDepths() async throws {
		let modules = CarrierCells.modules(
			seam: [
				"public protocol Api {}",
				seamFixtureType(named: "First", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Second", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Detail", isFinalClass: true, declarations: ["@Forwarded let id: Int", "@Instantiated let second: Second", "@Instantiated let api: any Api"]),
				seamFixtureType(named: "Inner", isSeam: true, isFinalClass: true, declarations: [
					"@Instantiated let first: First",
					"@Instantiated let api: any Api",
					"@Instantiated let detailBuilder: Instantiator<Detail>",
				]),
				seamFixtureType(named: "Home", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let innerBuilder: Instantiator<Inner>"]),
			],
			app: [Self.apiImpl(reading: "first: First"), CarrierCellRoot.structRoot.declaration(building: "home: Home")],
		)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)

		try await CarrierCells.expectValuesAndRetentionEqualInlineBuild(
			output,
			modules: modules,
			samples: [DifferentialValueSample(type: "Detail.ForwardedProperties", expression: "7")],
			filesToDelete: &filesToDelete,
		)
	}

	// MARK: Cases

	/// The wrapper the first place of `Api` is held in. A `Sendable` wrapper puts the place in the `@Sendable` family, whose
	/// levels carry no values, so its fill cannot read the level’s value and has no retention to judge here.
	enum PlaceWrapper: CaseIterable, CustomTestStringConvertible, Sendable {
		case erasedInstantiator
		case lazilyInstantiated

		var declaration: String {
			switch self {
			case .erasedInstantiator: "@Instantiated(fulfilledByType: \"ApiImpl\") let apiBuilder: ErasedInstantiator<(), any Api>"
			case .lazilyInstantiated: "@Instantiated let api: LazilyInstantiated<any Api>"
			}
		}

		var testDescription: String {
			switch self {
			case .erasedInstantiator: "an ErasedInstantiator"
			case .lazilyInstantiated: "a LazilyInstantiated"
			}
		}
	}

	/// Where the wrapped place sits: on the level that binds both values, or on a child built beneath it.
	enum PlacePosition: CaseIterable, CustomTestStringConvertible, Sendable {
		case sibling
		case child

		var testDescription: String {
			switch self {
			case .sibling: "beside the sibling place"
			case .child: "on a child beneath the level"
			}
		}
	}

	@Test(arguments: BuilderBesidePlace.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func retention_builderKeepsNothingOfItsSiblingPlace_whenBuiltTypeForwardsTheValueItself(holder: BuilderBesidePlace, reversed: Bool) async throws {
		let modules = holder.modules(reversed: reversed)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)

		try await CarrierCells.expectValuesAndRetentionEqualInlineBuild(
			output,
			modules: modules,
			samples: [DifferentialValueSample(type: "Row.ForwardedProperties", expression: "Token()")],
			filesToDelete: &filesToDelete,
		)
	}

	/// What holds a builder of `Row`, which forwards a `token` of its own, beside a place whose fill reads the caller’s.
	enum BuilderBesidePlace: CaseIterable {
		case libraryType
		/// The library type holds the builder as a `SendableInstantiator`.
		case libraryTypeSendably
		case typeBeneathLibraryType
		/// A type that fills a place of a library type in another module, so that its level is a struct of builders.
		case fillWithPlace

		func modules(reversed: Bool) -> [ModuleFixture] {
			func type(_ name: String, isSeam: Bool = false, conformances: String = "", _ declarations: String...) -> String {
				seamFixtureType(named: name, isSeam: isSeam, isFinalClass: true, declarations: reversed ? declarations.reversed() : declarations, conformances: conformances)
			}
			let row = type("Row", "@Forwarded public let token: Token", "@Instantiated public let gadget: any Gadget")
			let rowBuilder = "@Instantiated public let rowBuilder: Instantiator<Row>"
			let gadget = "@Instantiated public let gadget: any Gadget"
			let token = "@Instantiated public let token: Token"
			let app = [CarrierCells.fulfillingImpl(named: "LiveGadget", fulfilling: "Gadget", reading: ["@Received public let token: Token"])]
			switch self {
			case .libraryType:
				return CarrierCells.modules(
					seam: ["public protocol Gadget {}", type("Token"), row, type("Home", isSeam: true, rowBuilder, gadget)],
					app: app + [seamFixtureType(named: "Root", isRoot: true, declarations: [token, "@Instantiated public let home: Home"])],
				)
			case .libraryTypeSendably:
				let sendable = ", Sendable"
				return CarrierCells.modules(
					seam: [
						"public protocol Gadget: Sendable {}",
						type("Token", conformances: sendable),
						type("Row", conformances: sendable, "@Forwarded public let token: Token", gadget),
						type("Home", isSeam: true, "@Instantiated public let rowBuilder: SendableInstantiator<Row>", gadget),
					],
					app: app + [seamFixtureType(named: "Root", isRoot: true, declarations: [token, "@Instantiated public let home: Home"])],
				)
			case .typeBeneathLibraryType:
				return CarrierCells.modules(
					seam: ["public protocol Gadget {}", type("Token"), row, type("Pane", rowBuilder, gadget), type("Screen", token, "@Instantiated public let pane: Pane"), type("Home", isSeam: true, "@Instantiated public let screen: Screen")],
					app: app + [CarrierCellRoot.structRoot.declaration(building: "home: Home")],
				)
			case .fillWithPlace:
				return [
					ModuleFixture(name: "Core", packageName: "pkg", swiftFileContent: ["public protocol Widget {}", type("Token"), type("Inner", isSeam: true, token, #"@Instantiated(fulfilledByType: "DefaultWidget") public let widget: any Widget"#)]),
					ModuleFixture(name: "Seam", packageName: "pkg", swiftFileContent: ["public protocol Gadget {}", row, type("DefaultWidget", conformances: ", Widget", rowBuilder, gadget), type("Home", isSeam: true, "@Instantiated public let inner: Inner")].map { "import Core\n\n\($0)" }, dependencies: ["Core"]),
					ModuleFixture(name: "App", packageName: "pkg", swiftFileContent: (app + [CarrierCellRoot.structRoot.declaration(building: "home: Home")]).map { "import Core\nimport Seam\n\n\($0)" }, dependencies: ["Core", "Seam"]),
				]
			}
		}
	}

	/// Each user keeps the builder that its page opens the next one with. That builder is handed the level of the next page as a
	/// function of the next user, a member of the level around it, whose other member holds the user of the page itself.
	@Test(arguments: PageOpeningItself.all, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_releasesTheUserOfEachPage_whenItKeepsTheBuilderOfTheNextPage(page: PageOpeningItself, reversed: Bool) async throws {
		for swiftLanguageMode in ["5", "6"] {
			var app = page.app
			app.swiftLanguageMode = swiftLanguageMode
			try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(name: app.name, modules: app.modules(reversed: reversed), oneModule: app.oneModule(reversed: reversed), probe: app.probe, filesToDelete: &filesToDelete)
		}
	}

	/// The builder of the next page is handed what calls the member `next` of the page’s level, which is bound before the builder,
	/// so that the builder doesn’t hold the level, whose other member holds the user of the page itself.
	@Test
	mutating func generate_bindsTheMemberThatTheBuilderOfTheNextPageCalls_whenPageOpensItself() async throws {
		let app = PageOpeningItself(next: "Instantiator<Page>", place: "SendableErasedInstantiator<(), any Badge>").app
		let output = try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: false), integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["Pages"]?.generatedFiles == ["Pages.swift": generatedFileHeader + """
		extension Page {
		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_Pin_BadgeSendableCarrier<__safeDI_Built>: Sendable {
		        public let badge: @Sendable () -> SendableErasedInstantiator<(), __safeDI_Built>.Builder
		        public let next_Sendable: @Sendable (User) -> __safeDI_Pages_Page.__safeDI_Pin_BadgeSendableCarrier<__safeDI_Built>

		        public init(badge: @escaping @Sendable () -> SendableErasedInstantiator<(), __safeDI_Built>.Builder, next_Sendable: @escaping @Sendable (User) -> __safeDI_Pages_Page.__safeDI_Pin_BadgeSendableCarrier<__safeDI_Built>) {
		            self.badge = badge
		            self.next_Sendable = next_Sendable
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_user user: User, __safeDI_pin_BadgeSendableBuilder: __safeDI_Pin_BadgeSendableCarrier<any Badge>) {
		        @inline(never) func __safeDI_next(user: User, up: @escaping @Sendable (User) -> __safeDI_Pin_BadgeSendableCarrier<any Badge>) -> Page {
		            _ = Page.__safeDI_Page_4E0793C1EB824278.self
		            return Page(__safeDI_user: user, __safeDI_pin_BadgeSendableBuilder: up(user))
		        }
		        let __safeDI_pin_BadgeSendableBuilder_next_Sendable = __safeDI_pin_BadgeSendableBuilder.next_Sendable
		        let next = Instantiator<Page> {
		            __safeDI_next(user: $0, up: __safeDI_pin_BadgeSendableBuilder_next_Sendable)
		        }
		        let badge = SendableErasedInstantiator<(), any Badge>(__safeDI_pin_BadgeSendableBuilder.badge())
		        self.init(user: user, badge: badge, next: next)
		    }
		}

		public typealias __safeDI_Pages_Page = Page

		extension Page {
		    public enum __safeDI_Page_4E0793C1EB824278 {}
		}

		extension Sheet {
		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_Pin_BadgeCarrier<__safeDI_Built> {
		        public let badge: () -> __safeDI_Built

		        public init(badge: @escaping () -> __safeDI_Built) {
		            self.badge = badge
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_pin_BadgeBuilder: __safeDI_Pin_BadgeCarrier<any Badge>) {
		        let badge: any Badge = __safeDI_pin_BadgeBuilder.badge()
		        self.init(badge: badge)
		    }
		}

		public typealias __safeDI_Pages_Sheet = Sheet

		extension Sheet {
		    public enum __safeDI_Sheet_8A8F93C3F36AA1BC {}
		}
		"""])
	}

	/// As above, where a place takes the page’s values in a struct: the function that the builder of the next page hands on makes
	/// that struct of what the page is forwarded, and calls the member that is bound before the builder.
	@Test
	mutating func generate_bindsTheMemberThatTakesTheNextPagesValuesInStruct_whenFillOfNestedPlaceIsBuiltByPageToo() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: [
				ModuleFixture(name: "Core", packageName: "Min", swiftFileContent: ["""
				import SafeDI

				public protocol Content: Sendable {}

				public final class User {
					public init() {}
				}

				@Instantiable(generateDependencyTree: true)
				public final class Frame: Instantiable {
					public init(content: ErasedInstantiator<(), any Content>) { self.content = content }
					@Instantiated(fulfilledByType: "Sheet") public let content: ErasedInstantiator<(), any Content>
				}
				"""]),
				ModuleFixture(name: "Home", packageName: "Min", swiftFileContent: ["""
				import Core
				import SafeDI

				public protocol Badge: Sendable {}

				@Instantiable(generateDependencyTree: true)
				public struct Page: Instantiable {
					public init(sheet: Instantiator<Sheet>, next: SendableInstantiator<Page>, user: User, frame: Frame) { self.sheet = sheet; self.next = next; self.user = user; self.frame = frame }
					@Instantiated public let sheet: Instantiator<Sheet>
					@Instantiated public let next: SendableInstantiator<Page>
					@Forwarded public let user: User
					@Instantiated public let frame: Frame
				}

				@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [(any Content).self])
				public actor Sheet: Instantiable, Content {
					public init(badge: any Badge) { self.badge = badge }
					@Instantiated(fulfilledByType: "Pin") public let badge: any Badge
				}
				"""], dependencies: ["Core"]),
				ModuleFixture(name: "App", packageName: "Min", swiftFileContent: ["""
				import Core
				import Home
				import SafeDI

				@Instantiable(fulfillingAdditionalTypes: [(any Badge).self])
				public final class Pin: Instantiable, Badge {
					public init() {}
				}

				@Instantiable(isRoot: true)
				public final class Main: Instantiable {
					public init(page: SendableInstantiator<Page>) { self.page = page }
					@Instantiated public let page: SendableInstantiator<Page>
				}
				"""], dependencies: ["Core", "Home"]),
			],
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)
		#expect(output.modules["Home"]?.generatedFiles == ["Home.swift": generatedFileHeader + """
		#if canImport(Core)
		import Core
		#endif
		#if canImport(SafeDI)
		import SafeDI
		#endif

		extension Page {
		    // SafeDI counts `User` as `public`: no module it reads declares it narrower. If `User` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
		    nonisolated public enum SafeDIScope_Pin_Badge {
		        nonisolated public struct sheet_Values {
		            public let user: User
		        }

		        nonisolated public struct frame_sheet_ContentBuilder_Values {
		            public let user: User
		            public let sheet: Instantiator<Sheet>
		            public let next: SendableInstantiator<Page>
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		            public let sheet: (sheet_Values) -> sending __safeDI_Home_Sheet.__safeDI_Pin_BadgeCarrier<__safeDI_Built>
		            public let frame_sheet_ContentBuilder: (frame_sheet_ContentBuilder_Values) -> __safeDI_Core_Frame.__safeDI_Sheet_ContentCarrier<__safeDI_Home_Sheet.__safeDI_Pin_BadgeCarrier<__safeDI_Built>>

		            public init(sheet: @escaping (sheet_Values) -> sending __safeDI_Home_Sheet.__safeDI_Pin_BadgeCarrier<__safeDI_Built>, frame_sheet_ContentBuilder: @escaping (frame_sheet_ContentBuilder_Values) -> __safeDI_Core_Frame.__safeDI_Sheet_ContentCarrier<__safeDI_Home_Sheet.__safeDI_Pin_BadgeCarrier<__safeDI_Built>>) {
		                self.sheet = sheet
		                self.frame_sheet_ContentBuilder = frame_sheet_ContentBuilder
		            }
		        }
		    }

		    nonisolated public enum SafeDISendableScope_Pin_Badge {
		        nonisolated public struct next_Values: Sendable {}

		        nonisolated public struct next_Sendable_Values {
		            public let user: User
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built>: Sendable {
		            public let next: @Sendable (next_Values) -> __safeDI_Home_Page.SafeDIScope_Pin_Badge.__safeDI_Builder<__safeDI_Built>
		            public let next_Sendable: @Sendable (next_Sendable_Values) -> __safeDI_Home_Page.SafeDISendableScope_Pin_Badge.__safeDI_Builder<__safeDI_Built>

		            public init(next: @escaping @Sendable (next_Values) -> __safeDI_Home_Page.SafeDIScope_Pin_Badge.__safeDI_Builder<__safeDI_Built>, next_Sendable: @escaping @Sendable (next_Sendable_Values) -> __safeDI_Home_Page.SafeDISendableScope_Pin_Badge.__safeDI_Builder<__safeDI_Built>) {
		                self.next = next
		                self.next_Sendable = next_Sendable
		            }
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public init(__safeDI_user user: User, __safeDI_pin_BadgeBuilder: SafeDIScope_Pin_Badge.__safeDI_Builder<any Badge>, __safeDI_pin_BadgeSendableBuilder: SafeDISendableScope_Pin_Badge.__safeDI_Builder<any Badge>) {
		        @inline(never) @Sendable nonisolated func __safeDI_shared<Level>(_ make: () -> Level) -> sending Level { make() }
		        @inline(never) func __safeDI_sheet(up: @escaping () -> sending __safeDI_Home_Sheet.__safeDI_Pin_BadgeCarrier<any Badge>) -> Sheet {
		            _ = Sheet.__safeDI_Sheet_8A8F93C3F36AA1BC.self
		            return Sheet(__safeDI_pin_BadgeBuilder: up())
		        }
		        let __safeDI_pin_BadgeBuilder_sheet = __safeDI_pin_BadgeBuilder.sheet(SafeDIScope_Pin_Badge.sheet_Values(user: user))
		        let sheet = Instantiator<Sheet> {
		            __safeDI_sheet(up: { __safeDI_shared { __safeDI_pin_BadgeBuilder_sheet } })
		        }
		        @inline(never) @Sendable nonisolated func __safeDI_next(user: User, up: SafeDIScope_Pin_Badge.__safeDI_Builder<any Badge>, up_above: @escaping @Sendable (User) -> SafeDISendableScope_Pin_Badge.__safeDI_Builder<any Badge>) -> Page {
		            _ = Page.__safeDI_Page_B7DDE9637BE59CD6.self
		            return Page(__safeDI_user: user, __safeDI_pin_BadgeBuilder: up, __safeDI_pin_BadgeSendableBuilder: up_above(user))
		        }
		        let __safeDI_pin_BadgeSendableBuilder_next = __safeDI_pin_BadgeSendableBuilder.next
		        let __safeDI_pin_BadgeSendableBuilder_next_Sendable = __safeDI_pin_BadgeSendableBuilder.next_Sendable
		        let next = SendableInstantiator<Page> {
		            __safeDI_next(user: $0, up: __safeDI_pin_BadgeSendableBuilder_next(SafeDISendableScope_Pin_Badge.next_Values()), up_above: { __safeDI_pin_BadgeSendableBuilder_next_Sendable(SafeDISendableScope_Pin_Badge.next_Sendable_Values(user: $0)) })
		        }
		        @inline(never) func __safeDI_sheet_ContentBuilder(up: __safeDI_Core_Frame.__safeDI_Sheet_ContentCarrier<__safeDI_Home_Sheet.__safeDI_Pin_BadgeCarrier<any Badge>>) -> __safeDI_Core_Frame.__safeDI_Sheet_ContentCarrier<any Content> {
		            .init(content: { { [up_builder = up.content()] _ in __safeDI_sheet(up: { up_builder(()) }) } })
		        }
		        @inline(never) func __safeDI_frame(up: __safeDI_Core_Frame.__safeDI_Sheet_ContentCarrier<__safeDI_Home_Sheet.__safeDI_Pin_BadgeCarrier<any Badge>>) -> Frame {
		            _ = Frame.__safeDI_Frame_D8F509B78210FB04.self // If this line does not compile, compile the code SafeDI generates for module Core into Core: under Bazel, add Core’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Frame(__safeDI_sheet_ContentBuilder: __safeDI_sheet_ContentBuilder(up: up))
		        }
		        let frame: Frame = __safeDI_frame(up: __safeDI_pin_BadgeBuilder.frame_sheet_ContentBuilder(SafeDIScope_Pin_Badge.frame_sheet_ContentBuilder_Values(user: user, sheet: sheet, next: next)))
		        self.init(sheet: sheet, next: next, user: user, frame: frame)
		    }
		}

		public typealias __safeDI_Home_Page = Page

		extension Page {
		    public enum __safeDI_Page_B7DDE9637BE59CD6 {}
		}

		extension Sheet {
		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_Pin_BadgeCarrier<__safeDI_Built> {
		        public let badge: () -> __safeDI_Built

		        public init(badge: @escaping () -> __safeDI_Built) {
		            self.badge = badge
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public init(__safeDI_pin_BadgeBuilder: __safeDI_Pin_BadgeCarrier<any Badge>) {
		        let badge: any Badge = __safeDI_pin_BadgeBuilder.badge()
		        self.init(badge: badge)
		    }
		}

		public typealias __safeDI_Home_Sheet = Sheet

		extension Sheet {
		    public enum __safeDI_Sheet_8A8F93C3F36AA1BC {}
		}
		"""])
	}

	/// How a library’s page, which is forwarded a user, opens the next one, and what it holds beside that builder.
	struct PageOpeningItself: CustomTestStringConvertible {
		/// The builder of the next page.
		let next: String
		/// The property whose place is filled by a `Pin` that reads the user.
		let place: String
		/// Whether the page declares a second place, held in no wrapper, which puts a level that isn’t `Sendable` beside the other.
		var hasPlainPlace = false
		/// Whether a second page stands between a page and the next of its kind.
		var isInTurnWithAnotherPage = false
		/// Whether each page is an `actor`. A library in the Swift 6 language mode reads the level that it gives one before the builder.
		var isActor = false

		var testDescription: String {
			"\(isActor ? "actor, " : "")\(next) beside \(place)\(hasPlainPlace ? " and a plain place" : "")\(isInTurnWithAnotherPage ? ", in turn with another page" : "")"
		}

		static let all = [
			PageOpeningItself(next: "Instantiator<Page>", place: "SendableErasedInstantiator<(), any Badge>"),
			PageOpeningItself(next: "SendableInstantiator<Page>", place: "SendableErasedInstantiator<(), any Badge>"),
			PageOpeningItself(next: "Instantiator<Page>", place: "SendableLazilyInstantiated<any Badge>"),
			PageOpeningItself(next: "Instantiator<Page>", place: "SendableInstantiator<Sheet>"),
			PageOpeningItself(next: "Instantiator<Page>", place: "SendableErasedInstantiator<(), any Badge>", hasPlainPlace: true),
			PageOpeningItself(next: "Instantiator<Detail>", place: "SendableErasedInstantiator<(), any Badge>", isInTurnWithAnotherPage: true),
			PageOpeningItself(next: "Instantiator<Page>", place: "Instantiator<Sheet>"),
			PageOpeningItself(next: "SendableInstantiator<Page>", place: "SendableErasedInstantiator<(), any Badge>", isActor: true),
			PageOpeningItself(next: "SendableInstantiator<Page>", place: "SendableErasedInstantiator<(), any Badge>", hasPlainPlace: true, isActor: true),
			PageOpeningItself(next: "SendableInstantiator<Detail>", place: "SendableErasedInstantiator<(), any Badge>", hasPlainPlace: true, isInTurnWithAnotherPage: true, isActor: true),
		]

		var app: LibraryOwnTreeApp {
			let holdsBadge = place.contains("Badge")
			let access = isActor ? "nonisolated public" : "public"
			func page(named name: String, opening next: String) -> String {
				"""
				@Instantiable(generateDependencyTree: true)
				\(isActor ? "public actor \(name): Instantiable" : "public final class \(name): Instantiable, @unchecked Sendable") {
					public init(user: User, badge: \(place), \(hasPlainPlace ? "plainBadge: any Badge, " : "")next: \(next)) {
						self.user = user
						self.badge = badge
						\(hasPlainPlace ? "self.plainBadge = plainBadge" : "")
						self.next = next
						user.kept = { next.instantiate(User()) }
					}
					@Forwarded \(access) let user: User
					@Instantiated\(holdsBadge ? "(fulfilledByType: \"Pin\")" : "") \(access) let badge: \(place)
					\(hasPlainPlace ? "@Instantiated(fulfilledByType: \"Pin\") \(access) let plainBadge: any Badge" : "")
					@Instantiated \(access) let next: \(next)
				}
				"""
			}
			return LibraryOwnTreeApp(
				name: "page-opens-itself",
				text: """
				// module: Pages package: Shop
				public protocol Badge: Sendable {}
				public final class User: @unchecked Sendable {
					public init() {}
					public var kept: (() -> Any)?
				}
				@Instantiable(generateDependencyTree: true)
				public final class Sheet: Instantiable {
					public init(badge: any Badge) { self.badge = badge }
					@Instantiated(fulfilledByType: "Pin") public let badge: any Badge
				}
				\(page(named: "Page", opening: next))
				\(isInTurnWithAnotherPage ? page(named: "Detail", opening: isActor ? "SendableInstantiator<Page>" : "Instantiator<Page>") : "")
				// module: App package: Shop
				import Pages
				@Instantiable(fulfillingAdditionalTypes: [(any Badge).self])
				public final class Pin: Instantiable, Badge {
					public init(user: User) { self.user = user }
					@Received public let user: User
				}
				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
					public init(pageBuilder: Instantiator<Page>) { self.pageBuilder = pageBuilder }
					@Instantiated public let pageBuilder: Instantiator<Page>
				}
				""",
				openAsWrittenUntil: nil,
				openReversedUntil: nil,
				rejection: nil,
				reversedRejection: nil,
				openedValues: """
				{
					let pageBuilder = Root().pageBuilder
					return (0..<3).map { _ in
						weak var userOfPage: User?
						weak var userOfNextPage: User?
						let readsItsOwnUser = {
							let page = pageBuilder.instantiate(User())
							let user = User()
							let next = page.next.instantiate(user)
							userOfPage = page.user
							userOfNextPage = user
							return \(Self.badge(of: "next", place: place)).user === user
						}()
						return [readsItsOwnUser, userOfPage == nil, userOfNextPage == nil]
					}
				}()
				""",
			)
		}

		/// The `Pin` in the place of `page`.
		private static func badge(of page: String, place: String) -> String {
			let opened = place.contains("Lazily") ? "\(page).badge.instance" : "\(page).badge.instantiate()"
			return "(\(place.contains("Sheet") ? "\(opened).badge" : opened) as! Pin)"
		}
	}

	// MARK: Fixtures

	private static let screenSamples = [DifferentialValueSample(type: "Screen.ForwardedProperties", expression: "7")]

	/// `Screen`, built by `Home` through an instantiator, binds `First` and `Second`, then a place of `Logger` whose
	/// fill reads `Second`, and a place of `Api`, held in `wrapper`, whose fill reads `First`.
	private static func siblingSeam(wrapper: PlaceWrapper, position: PlacePosition) -> [String] {
		var types = [
			"public protocol Api {}",
			"public protocol Logger {}",
			seamFixtureType(named: "First", isFinalClass: true, declarations: []),
			seamFixtureType(named: "Second", isFinalClass: true, declarations: []),
		]
		let wrapperHolder: String
		switch position {
		case .sibling:
			wrapperHolder = wrapper.declaration
		case .child:
			types.append(seamFixtureType(named: "Panel", isFinalClass: true, declarations: [wrapper.declaration]))
			wrapperHolder = "@Instantiated let panel: Panel"
		}
		types.append(seamFixtureType(named: "Screen", isFinalClass: true, declarations: [
			"@Forwarded let id: Int",
			"@Instantiated let first: First",
			"@Instantiated let second: Second",
			"@Instantiated let logger: any Logger",
			wrapperHolder,
		]))
		types.append(seamFixtureType(named: "Home", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let screenBuilder: Instantiator<Screen>"]))
		return types
	}

	private static func apiImpl(reading declarations: String...) -> String {
		CarrierCells.fulfillingImpl(named: "ApiImpl", fulfilling: "Api", reading: declarations.map { "@Received let \($0)" })
	}

	private static func loggerImpl(reading declarations: String...) -> String {
		CarrierCells.fulfillingImpl(named: "LoggerImpl", fulfilling: "Logger", reading: declarations.map { "@Received let \($0)" })
	}

	private var filesToDelete: [URL]
}

// MARK: - CarrierCells

/// What the carrier cells of `SafeDIToolSeamCarrier…Tests` share.
enum CarrierCells {
	/// A seam module, `Seam`, holding `seam`'s declarations, and a calling module, `App`, of the same package, whose files
	/// import it.
	static func modules(seam: [String], app: [String], seamConfiguration: [String: String] = [:]) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Seam", packageName: "pkg", swiftFileContent: seam, swiftFileContentByFilePath: seamConfiguration),
			ModuleFixture(name: "App", packageName: "pkg", swiftFileContent: app.map { "import Seam\n\n" + $0 }, dependencies: ["Seam"]),
		]
	}

	/// `name`, a type of the calling module that fulfills `protocolName` with `declarations`.
	static func fulfillingImpl(named name: String, fulfilling protocolName: String, reading declarations: [String]) -> String {
		seamFixtureType(named: name, isFinalClass: true, declarations: declarations, conformances: ", \(protocolName)")
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [(any \(protocolName)).self])\n")
	}

	/// `modules` with no type declared a seam, so every tree is built inline.
	static func inlineModules(_ modules: [ModuleFixture]) -> [ModuleFixture] {
		modules.map { module in
			ModuleFixture(
				name: module.name,
				packageName: module.packageName,
				swiftFileContent: inlineFixture(module.swiftFileContent),
				swiftFileContentByFilePath: module.swiftFileContentByFilePath.mapValues { inlineFixture([$0])[0] },
				dependencies: module.dependencies,
			)
		}
	}

	/// Expects `output`, the run of `modules`, to build the values the same graph built inline builds for `Root()`, and
	/// to keep alive no more of them than the inline build keeps once the root is released, holding each wrapper the
	/// root's value holds and what one call of it builds, calling an instantiator that forwards a value with the sample of
	/// its type `samples` holds.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func expectValuesAndRetentionEqualInlineBuild(
		_ output: MultiModuleTestOutput,
		modules: [ModuleFixture],
		samples: [DifferentialValueSample] = [],
		filesToDelete: inout [URL],
		sourceLocation: SourceLocation = #_sourceLocation,
	) async throws {
		guard compileVerificationIsEnabled else { return }
		let inlineModules = inlineModules(modules)
		let inlineOutput = try await executeSafeDIToolMultiModuleTest(modules: inlineModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		let graph = try DifferentialValueGraph(
			name: "carrier cell",
			feature: DifferentialValuePath(output: output, modules: modules),
			knownRight: DifferentialValuePath(output: inlineOutput, modules: inlineModules),
			probes: [DifferentialValueProbe("Root()")],
			samples: samples,
			judgesRetention: true,
		)
		let comparison = try #require(try await DifferentialValueOracle.compare(graphs: [graph], filesToDelete: &filesToDelete)?.first?.result.get(), sourceLocation: sourceLocation)
		#expect(comparison.differences == [], sourceLocation: sourceLocation)
		#expect(comparison.retentionDifferences == [], sourceLocation: sourceLocation)
		#expect(comparison.retentionJudgedProbes == ["Root()"], sourceLocation: sourceLocation)
	}

	/// Expects `generatedFiles` to equal `expected`, recording the files generated when they do not, so a failure shows
	/// the output in full.
	static func expectGeneratedFiles(_ generatedFiles: [String: String]?, _ expected: [String: String], sourceLocation: SourceLocation = #_sourceLocation) {
		#expect(generatedFiles == expected, sourceLocation: sourceLocation)
		if let generatedFiles, generatedFiles != expected {
			Issue.record(Comment(rawValue: generatedFiles.sorted { $0.key < $1.key }.map { "=== \($0.key)\n\($0.value)" }.joined(separator: "\n")), sourceLocation: sourceLocation)
		}
	}
}

/// The isolation each of the two modules' declarations default to: the main actor, or none.
struct CarrierCellIsolation: CustomTestStringConvertible, Sendable {
	static let allCases = [
		CarrierCellIsolation(seamModuleIsMainActorByDefault: true, callingModuleIsMainActorByDefault: true),
		CarrierCellIsolation(seamModuleIsMainActorByDefault: true, callingModuleIsMainActorByDefault: false),
		CarrierCellIsolation(seamModuleIsMainActorByDefault: false, callingModuleIsMainActorByDefault: true),
		CarrierCellIsolation(seamModuleIsMainActorByDefault: false, callingModuleIsMainActorByDefault: false),
	]

	let seamModuleIsMainActorByDefault: Bool
	let callingModuleIsMainActorByDefault: Bool

	var seamModuleSettings: VerificationCompilerSettings {
		VerificationCompilerSettings(defaultIsolation: seamModuleIsMainActorByDefault ? "MainActor" : nil, prependsSafeDIImport: false)
	}

	var callingModuleSettings: VerificationCompilerSettings {
		VerificationCompilerSettings(defaultIsolation: callingModuleIsMainActorByDefault ? "MainActor" : nil, prependsSafeDIImport: false)
	}

	var testDescription: String {
		"Seam \(seamModuleIsMainActorByDefault ? "on the main actor" : "nonisolated") by default, App \(callingModuleIsMainActorByDefault ? "on the main actor" : "nonisolated") by default"
	}
}

/// The root that builds the seam: a struct, a class on the main actor, or a `nonisolated` class whose generated
/// initializer `generatedAttributes` puts on the main actor.
enum CarrierCellRoot: CaseIterable, CustomTestStringConvertible, Sendable {
	case structRoot
	case mainActorClassRoot
	case attributedNonisolatedRoot

	/// The root's declaration, which instantiates `property` (`home: Home`).
	func declaration(building property: String) -> String {
		let label = String(property.prefix { $0 != ":" })
		let type = property.drop { $0 != ":" }.dropFirst().trimmingCharacters(in: .whitespaces)
		switch self {
		case .structRoot:
			return """
			@Instantiable(isRoot: true)
			public struct Root: Instantiable {
			    public init(\(label): \(type)) { self.\(label) = \(label) }
			    @Instantiated let \(label): \(type)
			}
			"""
		case .mainActorClassRoot:
			return """
			@MainActor
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(\(label): \(type)) { self.\(label) = \(label) }
			    @Instantiated let \(label): \(type)
			}
			"""
		case .attributedNonisolatedRoot:
			return """
			@Instantiable(isRoot: true, generatedAttributes: "@MainActor")
			nonisolated public final class Root: Instantiable {
			    @MainActor public init(\(label): \(type)) { self.\(label) = \(label) }
			    @Instantiated let \(label): \(type)
			}
			"""
		}
	}

	/// The declaration of the initializer SafeDI generates for the root, which its kind decides.
	var generatedInitializerDeclaration: String {
		switch self {
		case .structRoot: "public init()"
		case .mainActorClassRoot: "public convenience init()"
		case .attributedNonisolatedRoot: "@MainActor public convenience init()"
		}
	}

	var testDescription: String {
		switch self {
		case .structRoot: "a struct root"
		case .mainActorClassRoot: "a @MainActor class root"
		case .attributedNonisolatedRoot: "a nonisolated class root whose generated initializer is on the main actor"
		}
	}
}
