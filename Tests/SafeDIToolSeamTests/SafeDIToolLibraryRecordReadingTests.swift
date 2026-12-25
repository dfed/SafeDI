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
@testable import SafeDICore
@testable import SafeDIToolLibrary
@testable import SafeDIToolTestSupport

/// What a module reads from the file of a library it calls (`LevelsRecord`) says of the values its places are handed.
struct SafeDIToolLibraryRecordReadingTests: ~Copyable {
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

	/// `Screen`’s levels hand its parameter `token` on above its call of `Panel`, whose place carries nothing of it. `Shell`
	/// makes that token, so the app’s fill can’t have it.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsDeclarationBoundAfterSite_whenLibraryBetweenHandsItsParameterToTheCallOfThePlacesLibrary() async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["LiveDetail.swift"]):9:5: error: `LiveDetail` receives `token: Token?`, which `Shell` builds where it calls `Panel`, but `Shell` passes the builder for `Panel`’s `detail: any Detail` (`detail` of `detailBuilder`) on from its own caller, which cannot hand it `Shell`’s values. Declare `@Received(onlyIfAvailable: true) let token: Token?` on `Panel`, so SafeDI hands it to the builder, or declare an @Instantiable type that fulfills `Detail` in module `Middle` or a module it lists among its SafeDI dependencies, so `Shell` fills the builder itself.
			\(fixtures["Middle"]!["Shell.swift"]):10:5: note: `Shell` declares `token: Token` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: [
					ModuleFixture(name: "Library", packageName: "Shop", swiftFileContent: [
						"public protocol Detail: AnyObject {}",
						seamFixtureType(named: "Token", isFinalClass: true, declarations: []),
						seamFixtureType(named: "Panel", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let detail: any Detail"]),
						seamFixtureType(named: "Card", isFinalClass: true, declarations: ["@Instantiated let panel: Panel"]),
						seamFixtureType(named: "Screen", isSeam: true, isFinalClass: true, declarations: ["@Received let token: Token", "@Instantiated let card: Card"]),
					]),
					ModuleFixture(name: "Middle", packageName: "Shop", swiftFileContent: [
						"import Library\n\n" + seamFixtureType(named: "Shell", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let token: Token", "@Instantiated let screen: Screen"]),
					], dependencies: ["Library"]),
					ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
						"import Library\n\n" + seamFixtureType(named: "LiveDetail", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let token: Token?"], conformances: ", Detail")
							.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Detail.self])\n"),
						"import Middle\n\n" + seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let shell: Shell"]),
					], dependencies: ["Library", "Middle"]),
				],
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesNoLabelOfTheLibrariesBeneath_whenEachLibraryFillsThePlaceOfTheNext() async throws {
		var labelsOfLast = [[String]]()
		for length in [2, 4, 8] {
			let output = try await executeSafeDIToolMultiModuleTest(modules: Self.librariesEachFillingThePlaceOfTheNext(length), integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
			let record = try #require(output.modules["Library\(length - 1)"]?.moduleInfoFile?.seamSignatures.decoded.first?.signature?.levelsRecord)
			labelsOfLast.append(record.levels.flatMap { level in
				level.labelsWithheld + level.members.flatMap { member in
					if case let .place(place?) = member.kind {
						place.labelsWithheld + place.labelsReplaced
					} else {
						[String]()
					}
				}
			}.map { $0.replacingOccurrences(of: "\(length - 1)", with: "Last").replacingOccurrences(of: "\(length - 2)", with: "Next") })
		}
		#expect(labelsOfLast == Array(repeating: ["libraryTypeNext"], count: 3))
	}

	/// `Panel` of `Left`, which the app reads, and the `package` `Panel` of `Right`, which only `Shell` can see, are two types:
	/// `Shell`’s file names `Right`’s, and the app reads that one for `Shell` and `Left`’s for its own `Sidebar`.
	@Test(arguments: ["Left", "Sidecar"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_readsTheLibraryTheCallerMeans_whenAModuleTheAppReadsDeclaresALibraryOfTheSameName(moduleOfOtherPanel: String) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: [
				ModuleFixture(name: "Library", packageName: "Shop", swiftFileContent: [
					"""
					public protocol Gadget: AnyObject, Sendable {}
					""",
					"""
					public protocol Icon: AnyObject, Sendable {}
					""",
					"""
					public protocol Part: AnyObject, Sendable {}
					""",
					"""
					@Instantiable
					public final class Token: Instantiable, @unchecked Sendable {
					    public init() {}
					}
					""",
				]),
				ModuleFixture(name: "Right", packageName: "Shop", swiftFileContent: [
					"""
					import Library

					@Instantiable
					public final class GadgetHolder: Instantiable, @unchecked Sendable {
					    public init(gadget: any Gadget) {
					        self.gadget = gadget
					    }
					    @Instantiated public let gadget: any Gadget
					}
					""",
					"""
					import Library

					@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [Part.self])
					package final class Panel: Instantiable, Part, @unchecked Sendable {
					    package init(token: Token, holderBuilder: SendableInstantiator<GadgetHolder>) {
					        self.token = token
					        self.holderBuilder = holderBuilder
					    }
					    @Instantiated package let token: Token
					    @Instantiated package let holderBuilder: SendableInstantiator<GadgetHolder>
					}
					""",
				], dependencies: ["Library"]),
				ModuleFixture(name: "Middle", packageName: "Shop", swiftFileContent: [
					"""
					import Library

					@Instantiable
					public final class IconHolder: Instantiable, @unchecked Sendable {
					    public init(icon: any Icon) {
					        self.icon = icon
					    }
					    @Instantiated public let icon: any Icon
					}
					""",
					"""
					import Library

					@Instantiable(fulfillingAdditionalTypes: [Gadget.self])
					public final class LiveGadget: Instantiable, Gadget, @unchecked Sendable {
					    public init(iconHolderBuilder: SendableInstantiator<IconHolder>) {
					        self.iconHolderBuilder = iconHolderBuilder
					    }
					    @Instantiated public let iconHolderBuilder: SendableInstantiator<IconHolder>
					}
					""",
					"""
					import Library
					import Right

					@Instantiable(generateDependencyTree: true)
					public final class Shell: Instantiable, @unchecked Sendable {
					    public init(panel: any Part) {
					        self.panel = panel
					    }
					    @Instantiated(fulfilledByType: "Panel") public let panel: any Part
					}
					""",
				], dependencies: ["Library", "Right"]),
				ModuleFixture(name: moduleOfOtherPanel, packageName: "App", swiftFileContent: [
					"""
					@Instantiable(generateDependencyTree: true)
					public final class Panel: Instantiable, @unchecked Sendable {
					    public init() {}
					}
					""",
					"""
					@Instantiable
					public final class Sidebar: Instantiable, @unchecked Sendable {
					    public init(panel: Panel) {
					        self.panel = panel
					    }
					    @Instantiated public let panel: Panel
					}
					""",
				]),
				ModuleFixture(name: "App", packageName: "App", swiftFileContent: [
					"""
					import Library

					@Instantiable(fulfillingAdditionalTypes: [Icon.self])
					public final class LiveIcon: Instantiable, Icon, @unchecked Sendable {
					    public init(token: Token) {
					        self.token = token
					    }
					    @Received public let token: Token
					}
					""",
					"""
					import Library
					import \(moduleOfOtherPanel)
					import Middle

					@Instantiable(generateDependencyTree: true)
					public final class Home: Instantiable, @unchecked Sendable {
					    public init(token: Token, sidebar: Sidebar, shell: Shell) {
					        self.token = token
					        self.sidebar = sidebar
					        self.shell = shell
					    }
					    @Instantiated public let token: Token
					    @Instantiated public let sidebar: Sidebar
					    @Instantiated public let shell: Shell
					}
					""",
				], dependencies: ["Library", "Middle", moduleOfOtherPanel]),
			],
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)
		let imports = ["Library", "Middle", "Right", moduleOfOtherPanel].sorted().map { "#if canImport(\($0))\nimport \($0)\n#endif" }.joined(separator: "\n")
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": """
		\(generatedFileHeader)\(imports)

		extension Home {
		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_IconSendableCarrier<__safeDI_Built>: Sendable {
		        public let shell_Sendable: Shell.SafeDISendableScope_Icon.__safeDI_Builder<__safeDI_Built>

		        public init(shell_Sendable: Shell.SafeDISendableScope_Icon.__safeDI_Builder<__safeDI_Built>) {
		            self.shell_Sendable = shell_Sendable
		        }
		    }

		    // SafeDI counts `Icon` as `public`: no module it reads declares it narrower. If `Icon` is `package` in a first-party module, run SafeDI on that module and list it among this module’s SafeDI dependencies.
		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_iconSendableBuilder: __safeDI_IconSendableCarrier<any Icon>) {
		        let token = Token()
		        @inline(never) func __safeDI_sidebar() -> Sidebar {
		            let panel = Panel()
		            return Sidebar(panel: panel)
		        }
		        let sidebar: Sidebar = __safeDI_sidebar()
		        @inline(never) func __safeDI_shell(up: Shell.SafeDISendableScope_Icon.__safeDI_Builder<any Icon>) -> Shell {
		            _ = Shell.__safeDI_Shell_748AD0222C299A75.self // If this line does not compile, compile the code SafeDI generates for module Middle into Middle: under Bazel, add Middle’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Shell(__safeDI_iconSendableBuilder: up)
		        }
		        let shell: Shell = __safeDI_shell(up: __safeDI_iconSendableBuilder.shell_Sendable)
		        self.init(token: token, sidebar: sidebar, shell: shell)
		    }
		}

		extension Home {
		    public enum __safeDI_Home_9450B6CF250B9C31 {}
		}
		"""])
	}

	/// `Left` and `Right` each say in their files that `Panel`’s one place can’t have a value of theirs, and `Middle`’s names
	/// both.
	@Test(arguments: ["Left", "Right"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_refusesEachLibrarysValue_whenTwoLibrariesHideValuesOfTheirOwnFromOnePlace(side: String) async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["LiveGadget.swift"]):10:5: error: `LiveGadget` receives `token\(side): \(side)Token`, which `\(side)LiveOpening` declares between the builder for `\(side)Frame`’s `openingBuilder: ErasedInstantiator<(), any \(side)Opening>` (`openingBuilder` of `\(side.lowercased())LiveOpening_\(side)OpeningBuilder`) and the call by which `\(side)LiveOpening` instantiates `\(side)Frame` again (`frameBuilder`), but that call passes the builder on as module `\(side)` fills it, which cannot hand it `\(side)LiveOpening`’s values. Declare `@Received let token\(side): \(side)Token` on `\(side)Frame`, with `token\(side)` declared above every `\(side)Frame`, so SafeDI hands it to the builder; receive it only if available on `\(side)Frame` and `LiveGadget`, with `@Received(onlyIfAvailable: true) let token\(side): \(side)Token?`; or declare an @Instantiable type that fulfills `\(side)Content` in module `Library` or a module it lists among its SafeDI dependencies.
			\(fixtures[side]!["\(side)LiveOpening.swift"]):10:5: note: `\(side)LiveOpening` declares `token\(side): \(side)Token` here.
			"""
		}) {
			let hidingLibraries = ["Left", "Right"].map { name in
				ModuleFixture(name: name, packageName: "Shop", swiftFileContent: [
					seamFixtureType(named: "\(name)Token", isFinalClass: true, declarations: []),
					"import Library\n\n" + Self.fulfilling("\(name)Opening", seamFixtureType(named: "\(name)LiveOpening", isFinalClass: true, declarations: ["@Instantiated let token\(name): \(name)Token", "@Instantiated let frameBuilder: Instantiator<\(name)Frame>"], conformances: ", \(name)Opening")),
					"import Library\n\n" + Self.fulfilling("\(name)Content", seamFixtureType(named: "\(name)LiveContent", isFinalClass: true, declarations: ["@Instantiated let panel: Panel"], conformances: ", \(name)Content")),
					"import Library\n\n" + seamFixtureType(named: "\(name)Screen", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let frame: \(name)Frame"]),
				], dependencies: ["Library"])
			}
			_ = try await executeSafeDIToolMultiModuleTest(
				modules: [
					ModuleFixture(name: "Library", packageName: "Shop", swiftFileContent: [
						"public protocol Gadget: AnyObject {}",
						seamFixtureType(named: "Panel", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let gadget: any Gadget"]),
					] + ["Left", "Right"].flatMap { name in
						[
							"public protocol \(name)Opening: AnyObject {}",
							"public protocol \(name)Content: AnyObject {}",
							seamFixtureType(named: "\(name)Frame", isSeam: true, isFinalClass: true, declarations: ["@Instantiated(fulfilledByType: \"\(name)LiveOpening\") let openingBuilder: ErasedInstantiator<(), any \(name)Opening>", "@Instantiated let content: any \(name)Content"]),
						]
					}),
				] + hidingLibraries + [
					ModuleFixture(name: "Middle", packageName: "Shop", swiftFileContent: [
						"import Left\nimport Right\n\n" + seamFixtureType(named: "Shell", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let leftScreen: LeftScreen", "@Instantiated let rightScreen: RightScreen"]),
					], dependencies: ["Library", "Left", "Right"]),
					ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
						"import Library\nimport \(side)\n\n" + Self.fulfilling("Gadget", seamFixtureType(named: "LiveGadget", isFinalClass: true, declarations: ["@Received let token\(side): \(side)Token"], conformances: ", Gadget")),
						"import Left\nimport Middle\nimport Right\n\n" + seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let tokenLeft: LeftToken", "@Instantiated let tokenRight: RightToken", "@Instantiated let shell: Shell"]),
					], dependencies: ["Library", "Left", "Right", "Middle"]),
				],
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	/// `Shell` fills the place of `Screen`, which stands beneath `Screen`’s own fill of `Frame`’s place, and both fills lead on
	/// through a `Sendable` builder, so `Shell`’s file holds no level of `Screen`.
	@Test(arguments: ["Frame", "LiveContent"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_refusesValueTheCallCannotHandOn_whenItIsDeclaredAboveTheCallBeneathTwoFillsWithSendableBuilders(declaringType: String) async {
		let isDeclaredByFrame = declaringType == "Frame"
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["App"]!["LiveGadget.swift"]):9:5: error: `LiveGadget` receives `token: Token`, which `\(declaringType)` builds above `Shell`’s call of `Panel`, but `Shell` passes the builder for `Panel`’s `gadget: any Gadget` (`gadget` of `gadgetBuilder`) on from its own caller, which cannot hand it that value. Declare `@Received let token: Token` on `Panel`, so SafeDI hands it to the builder, or declare an @Instantiable type that fulfills `Gadget` in module `Outer` or a module it lists among its SafeDI dependencies, so `Shell` fills the builder itself.
			\(fixtures[isDeclaredByFrame ? "Library" : "Middle"]!["\(declaringType).swift"]):\(isDeclaredByFrame ? 8 : 10):5: note: `\(declaringType)` declares `token: Token` here.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: [
					ModuleFixture(name: "Library", packageName: "Shop", swiftFileContent: [
						"public protocol Content: AnyObject {}",
						"public protocol Detail: AnyObject {}",
						"public protocol Gadget: AnyObject {}",
						seamFixtureType(named: "Token", isFinalClass: true, declarations: []),
						seamFixtureType(named: "Panel", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let gadget: any Gadget"]),
						seamFixtureType(named: "Frame", isSeam: true, isFinalClass: true, declarations: (isDeclaredByFrame ? ["@Instantiated let token: Token"] : []) + ["@Instantiated let content: any Content"]),
					]),
					ModuleFixture(name: "Middle", packageName: "Shop", swiftFileContent: [
						"import Library\n\n" + seamFixtureType(named: "Holder", isFinalClass: true, declarations: ["@Instantiated let detail: any Detail"]),
						"import Library\n\n" + Self.fulfilling("Content", seamFixtureType(named: "LiveContent", isFinalClass: true, declarations: (isDeclaredByFrame ? [] : ["@Instantiated let token: Token"]) + ["@Instantiated let holderBuilder: SendableInstantiator<Holder>"], conformances: ", Content")),
						"import Library\n\n" + seamFixtureType(named: "Screen", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let frame: Frame"]),
					], dependencies: ["Library"]),
					ModuleFixture(name: "Outer", packageName: "Shop", swiftFileContent: [
						"import Library\n\n" + Self.fulfilling("Detail", seamFixtureType(named: "LiveDetail", isFinalClass: true, declarations: ["@Instantiated let panelBuilder: SendableInstantiator<Panel>"], conformances: ", Detail")),
						"import Middle\n\n" + seamFixtureType(named: "Shell", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let screen: Screen"]),
					], dependencies: ["Library", "Middle"]),
					ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
						"import Library\n\n" + Self.fulfilling("Gadget", seamFixtureType(named: "LiveGadget", isFinalClass: true, declarations: ["@Received let token: Token"], conformances: ", Gadget")),
						"import Library\nimport Outer\n\n" + seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let token: Token", "@Instantiated let shell: Shell"]),
					], dependencies: ["Library", "Middle", "Outer"]),
				],
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
	}

	/// `Left` builds its 21 values from its place, so none can reach a fill there. `Right` builds twenty values of the same
	/// labels from its own place and `Holder`, above it, makes `value0`, which the fill there reads.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillTheValueOfTheTypeAbove_whenAnotherPlaceOfTheLibraryHidesThatLabelToo() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: [
				ModuleFixture(name: "Library", packageName: "Shop", swiftFileContent: [
					"public protocol First: AnyObject {}",
					"public protocol Second: AnyObject {}",
					seamFixtureType(named: "Value", isFinalClass: true, declarations: []),
					seamFixtureType(named: "FirstReader", isFinalClass: true, declarations: ["@Received let first: any First"]),
					seamFixtureType(named: "SecondReader", isFinalClass: true, declarations: ["@Received let second: any Second"]),
					seamFixtureType(named: "Left", isFinalClass: true, declarations: ["@Instantiated let first: any First"] + (0...20).map { "@Instantiated let value\($0): FirstReader" }),
					seamFixtureType(named: "Right", isFinalClass: true, declarations: ["@Instantiated let second: any Second"] + (1...20).map { "@Instantiated let value\($0): SecondReader" }),
					seamFixtureType(named: "Holder", isFinalClass: true, declarations: ["@Instantiated let value0: Value", "@Instantiated let right: Right"]),
					seamFixtureType(named: "Panel", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let left: Left", "@Instantiated let holder: Holder"]),
				]),
				ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
					"import Library\n\n" + Self.fulfilling("First", seamFixtureType(named: "LiveFirst", isFinalClass: true, declarations: [], conformances: ", First")),
					"import Library\n\n" + Self.fulfilling("Second", seamFixtureType(named: "LiveSecond", isFinalClass: true, declarations: ["@Received let value0: Value"], conformances: ", Second")),
					"import Library\n\n" + seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let panel: Panel"]),
				], dependencies: ["Library"]),
			],
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)

		#expect(output.modules["App"]?.generatedFiles == ["App.swift": """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if canImport(Library)
		import Library
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_firstBuilder() -> Panel.__safeDI_FirstCarrier<any First> {
		            .init(left: __safeDI_left())
		        }
		        func __safeDI_left() -> Panel.__safeDI_FirstCarrier_Left<any First> {
		            .init(first: { LiveFirst() })
		        }
		        func __safeDI_secondBuilder() -> Panel.__safeDI_SecondCarrier<any Second> {
		            .init(holder: { values_left in __safeDI_holder() })
		        }
		        func __safeDI_holder() -> Panel.__safeDI_SecondCarrier_Holder<any Second> {
		            .init(right: { values_value0 in __safeDI_right(value0: values_value0) })
		        }
		        func __safeDI_right(value0: Value) -> Panel.__safeDI_SecondCarrier_Right<any Second> {
		            .init(second: { LiveSecond(value0: value0) })
		        }
		        func __safeDI_panel() -> Panel {
		            _ = Panel.__safeDI_Panel_A6051E13A87EEB98.self // If this line does not compile, compile the code SafeDI generates for module Library into Library: under Bazel, add Library’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Panel(__safeDI_firstBuilder: __safeDI_firstBuilder(), __safeDI_secondBuilder: __safeDI_secondBuilder())
		        }
		        let panel: Panel = __safeDI_panel()
		        self.init(panel: panel)
		    }
		}
		"""])
	}

	/// Each library fills the place of the one before it, as `librariesEachFillingThePlaceOfTheNext(_:)` writes them in
	/// source, whose modules would take minutes to generate at this depth. The record holds the levels the last one’s file
	/// holds: its own two, then those of the libraries beneath, whose places are filled on every way.
	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	func placesHandedToCallers_findsPlaceOfLastLibrary_whenMoreLibrariesFillEachOtherThanSmallStackRecursesFor() async throws {
		let libraryCount = 400
		let record = Self.recordOfLibrariesEachFillingThePlaceOfTheNext(libraryCount)

		let (holes, scopeEnums) = await withStack(kilobytes: 256) {
			record.placesHandedToCallers(librariesBeneath: LibrariesBeneath())
		}

		let hole = try #require(holes.first)
		#expect(holes.count == 1)
		#expect(hole.site.seamType == .simple(name: "LibraryType\(libraryCount - 1)"))
		#expect(hole.site.path.map(\.label) == (1..<libraryCount).reversed().map { "libraryType\($0 - 1)" } + (0..<libraryCount).map { "place\($0)" })
		#expect(scopeEnums.map(\.key) == record.levels.map(\.key))
	}

	// MARK: Private

	/// `fixture`, a type that fulfills `protocolName` too.
	private static func fulfilling(_ protocolName: String, _ fixture: String) -> String {
		fixture.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [\(protocolName).self])\n")
	}

	private var filesToDelete: [URL]

	/// `length` library types in as many modules, each with a value of its own. Each builds the one beneath it and fills that
	/// one’s place with a type that has a place of its own.
	private static func librariesEachFillingThePlaceOfTheNext(_ length: Int) -> [ModuleFixture] {
		(0..<length).map { index in
			let imports = (0..<index).map { "import Library\($0)\n" }.joined() + "\n"
			let place = "@Instantiated let place\(index): any Place\(index)"
			let value = seamFixtureType(named: "Value\(index)", isFinalClass: true, declarations: [])
			let libraryType = seamFixtureType(
				named: "LibraryType\(index)",
				isSeam: true,
				isFinalClass: true,
				declarations: ["@Instantiated let value\(index): Value\(index)"] + (index == 0 ? [place] : ["@Instantiated let libraryType\(index - 1): LibraryType\(index - 1)"]),
			)
			let fill = seamFixtureType(named: "Fill\(index)", isFinalClass: true, declarations: [place], conformances: ", Place\(index - 1)")
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [Place\(index - 1).self])\n")
			return ModuleFixture(
				name: "Library\(index)",
				packageName: "Shop",
				swiftFileContent: ["public protocol Place\(index): AnyObject {}", value, imports + libraryType] + (index == 0 ? [] : [imports + fill]),
				dependencies: (0..<index).map { "Library\($0)" },
			)
		}
	}

	/// What the file of the last of `count` libraries holds of its levels, where each builds the one beneath it and fills that
	/// one’s place with a type that has a place of its own.
	private static func recordOfLibrariesEachFillingThePlaceOfTheNext(_ count: Int) -> LevelsRecord {
		func rootKey(_ index: Int) -> SeamSignature.ScopeEnum.Key {
			.init(seamType: .simple(name: "LibraryType\(index)"), holeType: .init(instantiatedType: .simple(name: "Place\(index)"), builtType: .simple(name: "Place\(index)")), isSendable: false)
		}
		func fillKey(_ index: Int) -> SeamSignature.ScopeEnum.Key {
			.init(seamType: rootKey(index).seamType, holeType: rootKey(index).holeType, isSendable: false, describedType: .simple(name: "Fill\(index)"))
		}
		func placeMember(_ index: Int, ownerTypeName: String) -> LevelsRecord.Member {
			let property = Property(label: "place\(index)", typeDescription: .any(.simple(name: "Place\(index)")))
			// Only the last library’s place is open: the libraries above fill the others on every way.
			let place = index == count - 1 ? LevelsRecord.Place(
				ownerType: .simple(name: ownerTypeName),
				property: property,
				instantiatedType: .simple(name: "Place\(index)"),
				declarationLocation: nil,
				erasedToConcreteExistential: false,
				declaringModuleNames: ["Library\(index)"],
				libraryModule: ModuleIdentity(moduleName: "Library\(index)", packageName: "Shop"),
				tierAccess: .public,
				accessCause: nil,
				labelsWithheld: [],
				labelsReplaced: [],
				wrappersHiddenByFields: [],
			) : nil
			return LevelsRecord.Member(name: property.label, property: property, kind: .place(place), values: nil, memberValuesTypeName: nil)
		}
		func level(_ key: SeamSignature.ScopeEnum.Key, ofLibraryAt index: Int, named typeName: String, rootTypeName: String?, member: LevelsRecord.Member) -> LevelsRecord.Level {
			LevelsRecord.Level(key: key, moduleName: "Library\(index)", typeName: typeName, rootTypeName: rootTypeName, builderLabel: "placeBuilder", takesValuesPositionally: false, labelsWithheld: [], members: [member])
		}
		let levels = (0..<count).reversed().flatMap { index in
			let typeName = "SafeDIScope_Place\(index)"
			if index == 0 {
				return [level(rootKey(0), ofLibraryAt: 0, named: typeName, rootTypeName: nil, member: placeMember(0, ownerTypeName: "LibraryType0"))]
			} else {
				let library = Property(label: "libraryType\(index - 1)", typeDescription: rootKey(index - 1).seamType)
				let fill = LevelsRecord.Member(
					name: "\(library.label)_placeBuilder",
					property: library,
					kind: .fill(
						innerLevel: rootKey(index - 1),
						innerLevelType: .nested(name: "SafeDIScope_Place\(index - 1)", parentType: rootKey(index - 1).seamType, generics: []),
						level: fillKey(index),
						levelType: .nested(name: "Fill\(index)_Scope", parentType: .simple(name: typeName), generics: []),
						isIndirect: false,
					),
					values: nil,
					memberValuesTypeName: nil,
				)
				return [
					level(rootKey(index), ofLibraryAt: index, named: typeName, rootTypeName: nil, member: fill),
					level(fillKey(index), ofLibraryAt: index, named: "Fill\(index)_Scope", rootTypeName: typeName, member: placeMember(index, ownerTypeName: "Fill\(index)")),
				]
			}
		}
		let builder = SeamSignature.Builder(
			enumKey: rootKey(count - 1),
			label: "placeBuilder",
			internalName: "__safeDI_placeBuilder",
			parameterType: .simple(name: "PlaceBuilder"),
			readableParameterType: .simple(name: "PlaceBuilder"),
			takesBuilderStruct: true,
			tierAccess: .public,
			accessCause: nil,
			narrowingInnerSeam: nil,
		)
		return LevelsRecord(builders: [builder], levels: levels, librariesCalled: [], librariesBeneath: [])
	}
}
