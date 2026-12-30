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

/// The order a seam’s types build their children in, where one of the children leads back into a loop and another holds
/// an open place.
struct SafeDIToolSeamBuildOrderTests: ~Copyable {
	// MARK: Initialization

	init() throws {
		filesToDelete = [URL]()
	}

	deinit {
		for fileToDelete in filesToDelete {
			try? FileManager.default.removeItem(at: fileToDelete)
		}
	}

	// MARK: Tests

	@Test(arguments: WaysIntoLoop.allCases, [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsOpenPlaceTheSiblingThatClosesLoop_howeverTheLoopIsEntered(ways: WaysIntoLoop, reversesProperties: Bool) async throws {
		// `C` builds `a`, which leads back into the loop, before its open place `leaf`: the type that fills `leaf` holds the
		// `a` of the `C` it is built for.
		guard compileVerificationIsEnabled else { return }
		for leafReceives in ["@Received(onlyIfAvailable: true) public let a: A?", "@Received public let a: A"] {
			let modules = modulesOfScreen(ways: ways, leafReceives: leafReceives, reversesProperties: reversesProperties)
			let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
			let probe = DifferentialValueProbe(
				name: "whether each leaf holds the a its C holds",
				expression: """
				{ () -> [String] in
				    let screen = Root().screen
				    func c(beneath a: A) -> C { a.anyBBuilder.instantiate().value.anyCBuilder.instantiate().value }
				    let first = c(beneath: screen.\(ways.firstOfLoop))
				    let next = c(beneath: first.a)
				    return [first, next].map { "\\(($0.leaf as! LeafFill).a === $0.a)" }
				}()
				""",
			)
			let description = try await DifferentialValueOracle.describe(SafeDIToolSeamBuilderParameterTests.differentialValuePath(of: output, modules: modules), probes: [probe], filesToDelete: &filesToDelete)
			#expect(description == """
			probe whether each leaf holds the a its C holds
			Array<String>
			  0: String "true"
			  1: String "true"

			""", "\(leafReceives)")
		}
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsOpenPlaceTheSiblingThatClosesLoop_whenLazyValueOfLoopHoldsPlaceOfItsOwn(reversesProperties: Bool) async throws {
		// `Screen` builds `a` as a lazy value and `B` builds it as an instance: `B`’s closes the loop either way, so it holds
		// no open place, although `A` has the place `twig`, and `B` builds it before its own place `leaf`.
		guard compileVerificationIsEnabled else { return }
		func type(named name: String, isSeam: Bool = false, _ declarations: [String]) -> String {
			seamFixtureType(named: name, isSeam: isSeam, isFinalClass: true, declarations: reversesProperties ? declarations.reversed() : declarations)
		}
		let modules = [
			ModuleFixture(
				name: "Feature",
				packageName: "Shop",
				swiftFileContent: [
					"public protocol Leaf: AnyObject {}\n\npublic protocol Twig: AnyObject {}",
					type(named: "A", ["@Instantiated public let bBuilder: Instantiator<B>", "@Instantiated public let twig: any Twig"]),
					type(named: "B", ["@Instantiated public let leaf: any Leaf", "@Instantiated public let a: A"]),
					type(named: "Screen", isSeam: true, ["@Instantiated public let a: LazilyInstantiated<A>"]),
				],
			),
			ModuleFixture(
				name: "App",
				packageName: "Shop",
				swiftFileContent: [
					seamFixtureType(named: "LeafFill", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) public let a: A?"], conformances: ", Leaf")
						.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [(any Leaf).self])\n"),
					seamFixtureType(named: "TwigFill", isFinalClass: true, declarations: [], conformances: ", Twig")
						.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [(any Twig).self])\n"),
					seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated public let screen: Screen"]),
				].map { "import Feature\n\n" + $0 },
				dependencies: ["Feature"],
			),
		]
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		let probe = DifferentialValueProbe(
			name: "whether the leaf holds the a its B holds",
			expression: """
			{ () -> Bool in
			    let b = Root().screen.a.instance.bBuilder.instantiate()
			    return (b.leaf as! LeafFill).a === b.a
			}()
			""",
		)
		let description = try await DifferentialValueOracle.describe(SafeDIToolSeamBuilderParameterTests.differentialValuePath(of: output, modules: modules), probes: [probe], filesToDelete: &filesToDelete)
		#expect(description == """
		probe whether the leaf holds the a its B holds
		Bool true

		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsTheValueThatLeadsBackIntoTheLoopThroughAFillBeforeThePlace_whenThePlaceIsDeclaredFirst() async throws {
		let modules = Self.placeBesideValueBackIntoLoop(["@Instantiated public let badge: any Badge", "@Instantiated public let screen: Screen"])
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["Feature"]?.generatedFiles["Feature.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if canImport(Lower)
		import Lower
		#endif

		extension Shelf {
		    nonisolated public enum SafeDIScope_Badge {
		        nonisolated public struct contentBuilder_Values {}

		        nonisolated public enum Page_Scope {
		            nonisolated public struct badge_Values {
		                public let screen: Screen
		            }

		            nonisolated public struct screen_page_ContentBuilder_Values {}

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let badge: (badge_Values) -> __safeDI_Built
		                public let screen_page_ContentBuilder: (screen_page_ContentBuilder_Values) -> __safeDI_Lower_Screen.__safeDI_Page_ContentCarrier<SafeDIScope_Badge.Page_Scope.__safeDI_Builder<__safeDI_Built>>

		                public init(badge: @escaping (badge_Values) -> __safeDI_Built, screen_page_ContentBuilder: @escaping (screen_page_ContentBuilder_Values) -> __safeDI_Lower_Screen.__safeDI_Page_ContentCarrier<SafeDIScope_Badge.Page_Scope.__safeDI_Builder<__safeDI_Built>>) {
		                    self.badge = badge
		                    self.screen_page_ContentBuilder = screen_page_ContentBuilder
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		            public let contentBuilder: (contentBuilder_Values) -> SafeDIScope_Badge.Page_Scope.__safeDI_Builder<__safeDI_Built>

		            public init(contentBuilder: @escaping (contentBuilder_Values) -> SafeDIScope_Badge.Page_Scope.__safeDI_Builder<__safeDI_Built>) {
		                self.contentBuilder = contentBuilder
		            }
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_badgeBuilder: SafeDIScope_Badge.__safeDI_Builder<any Badge>) {
		        @inline(never) func __safeDI_contentBuilder(up: SafeDIScope_Badge.Page_Scope.__safeDI_Builder<any Badge>) -> Page {
		            let screen: Screen = __safeDI_screen(up: up.screen_page_ContentBuilder(SafeDIScope_Badge.Page_Scope.screen_page_ContentBuilder_Values()))
		            let badge: any Badge = up.badge(SafeDIScope_Badge.Page_Scope.badge_Values(screen: screen))
		            return Page(badge: badge, screen: screen)
		        }
		        @inline(never) func __safeDI_screen(up: __safeDI_Lower_Screen.__safeDI_Page_ContentCarrier<SafeDIScope_Badge.Page_Scope.__safeDI_Builder<any Badge>>) -> Screen {
		            _ = Screen.__safeDI_Screen_22211BD9AD796371.self // If this line does not compile, compile the code SafeDI generates for module Lower into Lower: under Bazel, add Lower’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Screen(__safeDI_page_ContentBuilder: __safeDI_page_ContentBuilder(up: up))
		        }
		        @inline(never) func __safeDI_page_ContentBuilder(up: __safeDI_Lower_Screen.__safeDI_Page_ContentCarrier<SafeDIScope_Badge.Page_Scope.__safeDI_Builder<any Badge>>) -> __safeDI_Lower_Screen.__safeDI_Page_ContentCarrier<any Content> {
		            .init(contentBuilder: { { [up_builder = up.contentBuilder()] _ in __safeDI_contentBuilder(up: up_builder(())) } })
		        }
		        let contentBuilder = ErasedInstantiator<(), any Content> {
		            __safeDI_contentBuilder(up: __safeDI_badgeBuilder.contentBuilder(SafeDIScope_Badge.contentBuilder_Values()))
		        }
		        self.init(contentBuilder: contentBuilder)
		    }
		}

		public typealias __safeDI_Feature_Shelf = Shelf

		extension Shelf {
		    public enum __safeDI_Shelf_42765EE6E5DCD8FC {}
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsTheValueThatLeadsBackIntoTheLoopThroughAFillBeforeThePlace_whenTheValueIsDeclaredFirst() async throws {
		let modules = Self.placeBesideValueBackIntoLoop(["@Instantiated public let screen: Screen", "@Instantiated public let badge: any Badge"])
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		#expect(output.modules["Feature"]?.generatedFiles["Feature.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if canImport(Lower)
		import Lower
		#endif

		extension Shelf {
		    nonisolated public enum SafeDIScope_Badge {
		        nonisolated public struct contentBuilder_Values {}

		        nonisolated public enum Page_Scope {
		            nonisolated public struct screen_page_ContentBuilder_Values {}

		            nonisolated public struct badge_Values {
		                public let screen: Screen
		            }

		            /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		            nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		                public let screen_page_ContentBuilder: (screen_page_ContentBuilder_Values) -> __safeDI_Lower_Screen.__safeDI_Page_ContentCarrier<SafeDIScope_Badge.Page_Scope.__safeDI_Builder<__safeDI_Built>>
		                public let badge: (badge_Values) -> __safeDI_Built

		                public init(screen_page_ContentBuilder: @escaping (screen_page_ContentBuilder_Values) -> __safeDI_Lower_Screen.__safeDI_Page_ContentCarrier<SafeDIScope_Badge.Page_Scope.__safeDI_Builder<__safeDI_Built>>, badge: @escaping (badge_Values) -> __safeDI_Built) {
		                    self.screen_page_ContentBuilder = screen_page_ContentBuilder
		                    self.badge = badge
		                }
		            }
		        }

		        /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		        nonisolated public struct __safeDI_Builder<__safeDI_Built> {
		            public let contentBuilder: (contentBuilder_Values) -> SafeDIScope_Badge.Page_Scope.__safeDI_Builder<__safeDI_Built>

		            public init(contentBuilder: @escaping (contentBuilder_Values) -> SafeDIScope_Badge.Page_Scope.__safeDI_Builder<__safeDI_Built>) {
		                self.contentBuilder = contentBuilder
		            }
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_badgeBuilder: SafeDIScope_Badge.__safeDI_Builder<any Badge>) {
		        @inline(never) func __safeDI_contentBuilder(up: SafeDIScope_Badge.Page_Scope.__safeDI_Builder<any Badge>) -> Page {
		            let screen: Screen = __safeDI_screen(up: up.screen_page_ContentBuilder(SafeDIScope_Badge.Page_Scope.screen_page_ContentBuilder_Values()))
		            let badge: any Badge = up.badge(SafeDIScope_Badge.Page_Scope.badge_Values(screen: screen))
		            return Page(screen: screen, badge: badge)
		        }
		        @inline(never) func __safeDI_screen(up: __safeDI_Lower_Screen.__safeDI_Page_ContentCarrier<SafeDIScope_Badge.Page_Scope.__safeDI_Builder<any Badge>>) -> Screen {
		            _ = Screen.__safeDI_Screen_22211BD9AD796371.self // If this line does not compile, compile the code SafeDI generates for module Lower into Lower: under Bazel, add Lower’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Screen(__safeDI_page_ContentBuilder: __safeDI_page_ContentBuilder(up: up))
		        }
		        @inline(never) func __safeDI_page_ContentBuilder(up: __safeDI_Lower_Screen.__safeDI_Page_ContentCarrier<SafeDIScope_Badge.Page_Scope.__safeDI_Builder<any Badge>>) -> __safeDI_Lower_Screen.__safeDI_Page_ContentCarrier<any Content> {
		            .init(contentBuilder: { { [up_builder = up.contentBuilder()] _ in __safeDI_contentBuilder(up: up_builder(())) } })
		        }
		        let contentBuilder = ErasedInstantiator<(), any Content> {
		            __safeDI_contentBuilder(up: __safeDI_badgeBuilder.contentBuilder(SafeDIScope_Badge.contentBuilder_Values()))
		        }
		        self.init(contentBuilder: contentBuilder)
		    }
		}

		public typealias __safeDI_Feature_Shelf = Shelf

		extension Shelf {
		    public enum __safeDI_Shelf_1615CCD7A31CE054 {}
		}
		""")
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsValueAFillReadsBeforeTheSeam_whenOnlyOnePlaceOfTheFilledCaseDeclaresIt(secondIsDeclaredFirst: Bool) async throws {
		// `Panel`’s `api` is one case of `Office`’s level, reached through `Second`, which declares `token`, and through
		// `First`, which does not. `DefaultApi` fills the case and receives `token`, which on `First`’s route it reads from
		// `Root`, so `Root` builds `token` before `office` whichever route holds the case’s first place.
		let officeProperties = ["@Instantiated public let second: Second", "@Instantiated public let first: First"]
		let modules = [
			ModuleFixture(
				name: "Feature",
				packageName: "Shop",
				swiftFileContent: [
					"public protocol Api {}",
					seamFixtureType(named: "Token", declarations: []),
					seamFixtureType(named: "Panel", declarations: ["@Instantiated public let api: any Api"]),
					seamFixtureType(named: "First", declarations: ["@Instantiated public let panel: Panel"]),
					seamFixtureType(named: "Second", declarations: ["@Instantiated public let panel: Panel", "@Instantiated public let token: Token"]),
					seamFixtureType(named: "Office", isSeam: true, declarations: secondIsDeclaredFirst ? officeProperties : officeProperties.reversed()),
				],
			),
			ModuleFixture(
				name: "App",
				packageName: "Other",
				swiftFileContent: [
					seamFixtureType(named: "DefaultApi", declarations: ["@Received public let token: Token"], conformances: ", Api")
						.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Api.self])\n"),
					seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated public let office: Office", "@Instantiated public let token: Token"]),
				].map { "import Feature\n\n" + $0 },
				dependencies: ["Feature"],
			),
		]
		var files = [URL]()
		defer { filesToDelete.append(contentsOf: files) }
		let orders = try await TypeFactsBuildOrderObservation.orders {
			_ = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &files)
		}
		#expect(orders["Root"] == [["token", "office"]])
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsSeamAndItsSiblingInDeclaredOrder_whenFillReadsOnlyIfAvailableTheLabelOfThePlaceItFills(reversesProperties: Bool) async throws {
		// `RealEngine` fills `Car`’s place `engine` and reads `engine` only if available. The value being built for the place
		// answers that read with `nil`, not `Root`’s own `engine`, so `Root` builds its properties as it declares them.
		let rootProperties = ["@Instantiated public let car: Car", "@Instantiated public let engine: any Engine"]
		let modules = [
			ModuleFixture(
				name: "Feature",
				packageName: "Shop",
				swiftFileContent: [
					"public protocol Engine: AnyObject {}",
					seamFixtureType(named: "Car", isSeam: true, declarations: ["@Instantiated public let engine: any Engine"]),
				],
			),
			ModuleFixture(
				name: "App",
				packageName: "Other",
				swiftFileContent: [
					seamFixtureType(named: "RealEngine", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) public let engine: (any Engine)?"], conformances: ", Engine")
						.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Engine.self])\n"),
					seamFixtureType(named: "Root", isRoot: true, declarations: reversesProperties ? rootProperties.reversed() : rootProperties),
				].map { "import Feature\n\n" + $0 },
				dependencies: ["Feature"],
			),
		]
		var files = [URL]()
		defer { filesToDelete.append(contentsOf: files) }
		let orders = try await TypeFactsBuildOrderObservation.orders {
			_ = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &files)
		}
		#expect(orders["Root"] == [reversesProperties ? ["engine", "car"] : ["car", "engine"]])
	}

	/// `House`’s loop builds a `Room` at several places. Only at some of them do the facts of its `shelf`, which leads back to a
	/// `Hall`, show that it reads the `title`, and still the `Room` makes the `title` first at each.
	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsValueFirstAtEveryPlaceOfItsType_whenOnlySomePlacesShowWhichSiblingReadsIt(reversed: Bool) async throws {
		let type = SafeDIToolLibraryLoopInsideLoopTests.Loops.self
		let app = LibraryOwnTreeApp(
			name: "loop-whose-later-places-show-less",
			text: """
			// module: Library package: town
			public protocol Row: Sendable {}
			public protocol Mark: Sendable {}
			\(type.type("Title", []))
			\(type.type("Shelf", isLibraryType: true, ["@Instantiated(fulfilledByType: \"Page\") let row: any Row"]))
			\(type.type("Hall", ["@Instantiated let roomBuilder: SendableInstantiator<Room>", "@Received let title: Title", "@Instantiated(fulfilledByType: \"RealMark\") let mark: any Mark"]))
			\(type.type("Room", ["@Instantiated let shelf: Shelf", "@Instantiated let stairBuilder: SendableInstantiator<Stair>", "@Instantiated let title: Title"]))
			\(type.type("Stair", ["@Instantiated let room: Room", "@Instantiated let hallBuilder: Instantiator<Hall>", "@Received let title: Title"]))
			\(type.type("Page", conformance: "Row", fulfilling: "Row", ["@Instantiated let hall: Hall", "@Received let title: Title"]))
			\(type.type("House", isLibraryType: true, ["@Instantiated let title: Title", "@Instantiated let hall: Hall"]))
			// module: App package: town
			import Library
			\(type.type("RealMark", conformance: "Mark", fulfilling: "Mark", ["@Received(onlyIfAvailable: true) let title: Title?"]))
			\(type.type("Root", isRoot: true, ["@Instantiated let house: House"]))
			""",
			openAsWrittenUntil: nil,
			openReversedUntil: nil,
			rejection: nil,
			reversedRejection: nil,
		)
		var files = [URL]()
		defer { filesToDelete.append(contentsOf: files) }
		let orders = try await TypeFactsBuildOrderObservation.orders {
			_ = try await executeSafeDIToolMultiModuleTest(modules: app.modules(reversed: reversed), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &files)
		}
		#expect(orders["Room"].map { Set($0.map(\.first)) } == ["title"])
		try await SafeDIToolLibraryOwnTreeAgainstOneModuleTests.compareWithOneModule(
			name: app.name,
			modules: app.modules(reversed: reversed),
			oneModule: app.oneModule(reversed: reversed),
			probe: app.probe,
			limits: SafeDIToolLibraryOwnTreeAgainstOneModuleTests.limitsOfManyLoops,
			filesToDelete: &files,
		)
	}

	// MARK: WaysIntoLoop

	/// How a seam builds the first type of the loop.
	enum WaysIntoLoop: CaseIterable {
		case lazyValue
		case builder
		case lazyValueAndBuilder
		case twoBuilders

		var declarations: [String] {
			switch self {
			case .lazyValue:
				["@Instantiated public let a: SendableLazilyInstantiated<A>"]
			case .builder:
				["@Instantiated public let otherBuilder: Instantiator<A>"]
			case .lazyValueAndBuilder:
				["@Instantiated public let a: SendableLazilyInstantiated<A>", "@Instantiated public let otherBuilder: Instantiator<A>"]
			case .twoBuilders:
				["@Instantiated public let aBuilder: Instantiator<A>", "@Instantiated public let otherBuilder: Instantiator<A>"]
			}
		}

		/// The first type of the loop, read from the seam.
		var firstOfLoop: String {
			switch self {
			case .lazyValue, .lazyValueAndBuilder:
				"a.instance"
			case .builder, .twoBuilders:
				"otherBuilder.instantiate()"
			}
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `Page`, with the properties `declarations`, fills a place of the lower module’s `Screen` and builds a `Screen` by value
	/// beside its own place `badge`. The type at `badge` receives that `Screen`.
	private static func placeBesideValueBackIntoLoop(_ declarations: [String]) -> [ModuleFixture] {
		let content = "@Instantiated(fulfilledByType: \"Page\") public let contentBuilder: ErasedInstantiator<(), any Content>"
		return [
			ModuleFixture(
				name: "Lower",
				packageName: "Shop",
				swiftFileContent: [
					"public protocol Content: AnyObject {}",
					seamFixtureType(named: "Screen", isSeam: true, isFinalClass: true, declarations: [content]),
				],
			),
			ModuleFixture(
				name: "Feature",
				packageName: "Shop",
				swiftFileContent: [
					"public protocol Badge: AnyObject {}",
					seamFixtureType(named: "Page", isFinalClass: true, declarations: declarations, conformances: ", Content"),
					seamFixtureType(named: "Shelf", isSeam: true, isFinalClass: true, declarations: [content]),
				].map { "import Lower\n\n" + $0 },
				dependencies: ["Lower"],
			),
			ModuleFixture(
				name: "App",
				packageName: "Shop",
				swiftFileContent: [
					seamFixtureType(named: "LiveBadge", isFinalClass: true, declarations: ["@Received public let screen: Screen"], conformances: ", Badge")
						.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [(any Badge).self])\n"),
					seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated public let shelf: Shelf"]),
				].map { "import Feature\nimport Lower\n\n" + $0 },
				dependencies: ["Feature", "Lower"],
			),
		]
	}

	/// A module with the seam `Screen`, which builds the first type of the loop as `ways` says, and one that builds `Screen`
	/// and fills its place, `leaf` on `C`, with a type that declares `leafReceives`.
	private func modulesOfScreen(ways: WaysIntoLoop, leafReceives: String, reversesProperties: Bool) -> [ModuleFixture] {
		func type(_ name: String, attribute: String = "", conformances: String = "", _ declarations: [String]) -> String {
			let declarations = reversesProperties ? declarations.reversed() : declarations
			let properties = declarations.map { declaration -> (label: Substring, type: Substring) in
				let parts = declaration[declaration.range(of: " let ")!.upperBound...].split(separator: ":", maxSplits: 1)
				return (parts[0], parts[1].dropFirst())
			}
			return """
			@Instantiable\(attribute)
			public final class \(name): Instantiable, \(conformances)@unchecked Sendable {
			    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(properties.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
			    }

			\(declarations.map { "    \($0)" }.joined(separator: "\n"))
			}
			"""
		}
		func erased(_ name: String) -> String {
			"""
			public final class Any\(name): Sendable {
			    public init(_ value: \(name)) {
			        self.value = value
			    }

			    public let value: \(name)
			}
			"""
		}
		func builder(of name: String) -> String {
			"@Instantiated(fulfilledByType: \"\(name)\", erasedToConcreteExistential: true) public let any\(name)Builder: ErasedInstantiator<(), Any\(name)>"
		}
		return [
			ModuleFixture(
				name: "Feature",
				packageName: "Shop",
				swiftFileContent: [
					"public protocol Leaf: AnyObject, Sendable {}\n\n\(erased("B"))\n\n\(erased("C"))",
					type("A", [builder(of: "B")]),
					type("B", [builder(of: "C"), "@Instantiated public let a: A"]),
					type("C", ["@Instantiated public let leaf: any Leaf", "@Instantiated public let a: A"]),
					type("Screen", attribute: "(generateDependencyTree: true)", ways.declarations),
				],
			),
			ModuleFixture(
				name: "App",
				packageName: "Shop",
				swiftFileContent: [
					"import Feature\n\n" + type("LeafFill", attribute: "(fulfillingAdditionalTypes: [(any Leaf).self])", conformances: "Leaf, ", [leafReceives]),
					"import Feature\n\n" + type("Root", attribute: "(isRoot: true)", ["@Instantiated public let screen: Screen"]),
				],
				dependencies: ["Feature"],
			),
		]
	}
}
