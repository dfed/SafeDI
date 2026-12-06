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

/// A hole's place made from a seam's world (`NodeRecords+SeamHole.swift`), with no tree of places: each test pins the seam's
/// whole generated file, or shows a seam world node records still refuse.
struct SafeDIToolSeamHoleNodeRecordsTests: ~Copyable {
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
	mutating func generate_makesHolesPlacesAsTheSeamsTreeWritesThem_whenEachHoleIsReachedAlongOnePath() async throws {
		let (_, generatedFiles) = try await reportsOfOffice(officeDeclarations: ["@Instantiated let panel: Panel", "@Instantiated let panelBuilder: Instantiator<Other>"])
		#expect(generatedFiles == ["Feature.swift": generatedFileHeader + """
		extension Office {
		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
		        public let panel: __safeDI_ApiCarrier_Panel<__safeDI_Built>
		        public let panelBuilder: (Panel) -> __safeDI_ApiCarrier_Other<__safeDI_Built>

		        public init(panel: __safeDI_ApiCarrier_Panel<__safeDI_Built>, panelBuilder: @escaping (Panel) -> __safeDI_ApiCarrier_Other<__safeDI_Built>) {
		            self.panel = panel
		            self.panelBuilder = panelBuilder
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_ApiCarrier_Panel<__safeDI_Built> {
		        public let api: () -> __safeDI_Built

		        public init(api: @escaping () -> __safeDI_Built) {
		            self.api = api
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_ApiCarrier_Other<__safeDI_Built> {
		        public let api: () -> __safeDI_Built

		        public init(api: @escaping () -> __safeDI_Built) {
		            self.api = api
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public init(__safeDI_apiBuilder: __safeDI_ApiCarrier<any Api>) {
		        let __safeDI_apiBuilder_panel = __safeDI_apiBuilder.panel
		        @inline(never) func __safeDI_panel() -> Panel {
		            let api: any Api = __safeDI_apiBuilder_panel.api()
		            return Panel(api: api)
		        }
		        let panel: Panel = __safeDI_panel()
		        let __safeDI_apiBuilder_panelBuilder = __safeDI_apiBuilder.panelBuilder(panel)
		        @inline(never) func __safeDI_panelBuilder() -> Other {
		            let api: any Api = __safeDI_apiBuilder_panelBuilder.api()
		            return Other(api: api)
		        }
		        let panelBuilder = Instantiator<Other>(__safeDI_panelBuilder)
		        self.init(panel: panel, panelBuilder: panelBuilder)
		    }
		}

		extension Office {
		    public enum __safeDI_Office_AFB1E5989EE44507 {}
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesAPlaceOfTheHoleForEachPath_whenItIsReachedAlongTwoPaths() async throws {
		// `Panel`'s node is built beneath `first` and `second`, and its hole's site reads the level each route binds: a place
		// of `Panel` and of its hole for each path, as the seam's tree builds them.
		let (reports, _) = try await reportsOfOffice(officeDeclarations: ["@Instantiated let first: First", "@Instantiated let second: Second"])
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.differences) == [[]])
		// `first`, `second`, `panel` and its hole on each path, and the payload the tree binds before each of the four.
		#expect(reports.map(\.treePlaceCount) == [10])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesAPlaceOfTheHoleForEachPath_whenPathsJoinTwiceAboveItAndItsTypeBuildsAValueOffTheRoutes() async throws {
		// `first` and `second` each build `Middle`, whose `left` and `right` each build `Window`: four paths to `Window`'s
		// hole, and `Window`'s `service`, off every route, is the one place every path shares.
		let (reports, _) = try await reportsOfOffice(officeDeclarations: ["@Instantiated let first: Outer", "@Instantiated let second: OtherOuter"])
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.differences) == [[]])
		// `first` and `second`, `middle` on each of their paths, `left` and `right` on each of those, and `window`, its
		// `service` and its hole on each of the four paths: 20 places, and the payload the tree binds before each of the 12
		// on a route.
		#expect(reports.map(\.treePlaceCount) == [32])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesAPlaceOfTheHoleForEachPath_whenItIsReachedAlongTwoPathsBesideACycle() async throws {
		// `cycling`'s tree closes a cycle through `Child` and `Grand`, which no route to `Panel`'s hole meets.
		let (reports, _) = try await reportsOfOffice(officeDeclarations: ["@Instantiated let first: First", "@Instantiated let second: Second", "@Instantiated let cycling: Cycling"])
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.differences) == [[]])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesAPlaceOfTheHoleForEachPath_whenARouteToItMeetsACycle() async throws {
		// `head` builds `Panel`, and so does the `CycleHead` that `CycleTail` builds again inside the cycle's function
		// before its call closes the cycle on `tailBuilder`: two places of the hole `api`, one of them in that function.
		let (reports, _) = try await reportsOfOffice(officeDeclarations: ["@Instantiated let head: CycleHead"])
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.differences) == [[]])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesTheCyclesFunctionForEachPath_whenTwoPathsEnterTheCycleAboveAHole() async throws {
		// `EntryA` and `EntryB` each build `LoopStep`, on the cycle through `LoopBack`, whose `Panel` holds the hole `api`:
		// each declares the cycle's function, holding a place of the hole.
		let (reports, _) = try await reportsOfOffice(officeDeclarations: ["@Instantiated let entryA: EntryA", "@Instantiated let entryB: EntryB"])
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.differences) == [[]])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesOnePlaceOfAHole_whenItsOtherPathIsACallThatClosesACycle() async throws {
		// `PanelTail`, on the cycle through `TailHead`, builds `Panel`; the `TailHead` built again inside the cycle's
		// function calls `PanelTail`'s function again, whose one place of the hole `api` every level shares.
		let (reports, _) = try await reportsOfOffice(officeDeclarations: ["@Instantiated let head: TailHead"])
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.differences) == [[]])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesOnePlaceOfAHole_whenTheOnlyOtherVariantBuildingItIsInsideACallThatClosesACycle() async throws {
		// `Head` receives `note`, so the `Head` that `Tail` builds with its own `note` is another variant of it, whose
		// `Reader` and hole `service` nothing places: that `Head` is a call that closes the cycle on the function of the
		// first.
		let (reports, _) = try await reports(ofRoot: "Office", in: SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				"public protocol Service: Sendable {}",
				seamFixtureType(named: "Note", declarations: [], conformances: ", Sendable"),
				seamFixtureType(named: "Reader", declarations: ["@Instantiated let service: any Service"], conformances: ", Sendable"),
				seamFixtureType(named: "Head", declarations: ["@Received let note: Note", "@Instantiated let reader: Reader", "@Instantiated let tailBuilder: SendableInstantiator<Tail>"], conformances: ", Sendable"),
				seamFixtureType(named: "Tail", declarations: ["@Instantiated let note: Note", "@Instantiated let head: Head"], conformances: ", Sendable"),
				seamFixtureType(named: "Office", isSeam: true, declarations: ["@Instantiated let head: Head"], conformances: ", Sendable"),
			],
			app: [
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultService", fulfilling: "Service", declarations: []),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let note: Note", "@Instantiated let office: Office"]),
			],
		))
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.differences) == [[]])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesAPlaceOfTheHoleForEachPath_whenOnlyTheSecondPathToItIsThroughALazyWrapper() async throws {
		// `Panel`'s node is built plainly beneath `first`, and beneath `second`'s `LazilyInstantiated`, whose place on that
		// path binds the wrapper's payloads.
		let (reports, _) = try await reportsOfOffice(officeDeclarations: ["@Instantiated let first: First", "@Instantiated let second: LazySecond"])
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.differences) == [[]])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesAPlaceOfAHoleNoSiteHoldsForEachPath_whenARootThatIsNoSeamReachesItAlongTwoPaths() async throws {
		// `analytics`, which no type fulfills, is a hole of `Root`'s world in a module that generates a seam, and no seam's
		// signature holds a site of it: `Home` and `Search` each build `Detail`, which instantiates it only if available.
		let (reports, _) = try await reports(ofRoot: "Root", in: [ModuleFixture(name: "App", packageName: "Example", swiftFileContent: [
			"public protocol Analytics {}",
			seamFixtureType(named: "Detail", declarations: ["@Instantiated(onlyIfAvailable: true) let analytics: (any Analytics)?"]),
			seamFixtureType(named: "Home", declarations: ["@Instantiated let detailBuilder: Instantiator<Detail>"]),
			seamFixtureType(named: "Search", declarations: ["@Instantiated let detailBuilder: Instantiator<Detail>"]),
			seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let home: Home", "@Instantiated let search: Search"]),
			seamFixtureType(named: "Gauge", declarations: []),
			seamFixtureType(named: "Panel", isSeam: true, declarations: ["@Instantiated let gauge: Gauge"]),
		])])
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.differences) == [[]])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesAPlaceOfTheHoleForEachPath_whenOnlyTheSecondPathToItIsThroughAnErasedInstantiator() async throws {
		let (reports, _) = try await reportsOfOffice(officeDeclarations: ["@Instantiated let plain: PlainPanelHolder", "@Instantiated let erased: ErasedPanelHolder"])
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.differences) == [[]])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesHolesPlace_whenAHoleIsDeclaredBesideASiblingOnACycle() async throws {
		// `api` is declared before `childBuilder`, whose node is on the cycle through `Grand`: the hole's place is its own
		// node's, which no cycle-closing scope beneath the sibling refers to.
		let (reports, _) = try await reportsOfOffice(officeDeclarations: ["@Instantiated let looping: Looping"])
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.differences) == [[]])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesHolesPlace_whenAHoleIsDeclaredBesideACallOnACycleTheWorldEntersAtOneMember() async throws {
		// `RingChild` declares `api` beside `grandBuilder`, a call on the cycle through `RingGrand`, which the seam enters
		// at `RingChild` alone: the tree writes the cycle's function once, as the records do.
		let (reports, _) = try await reportsOfOffice(officeDeclarations: ["@Instantiated let ring: RingChild"])
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.differences) == [[]])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesHolesPlaces_whenAHoleIsDeclaredBesideACallOnACycleTheWorldEntersAtTwoMembers() async throws {
		// The seam enters the cycle through `RingGrand` too: the records write the cycle's function once, and each call of
		// it binds the members its edge reaches and passes them, where the tree writes the function for each member it is
		// entered at, each binding the builders of its own opening. The test's compile of the records' layout checks it.
		let (reports, _) = try await reportsOfOffice(officeDeclarations: ["@Instantiated let childBuilder: Instantiator<RingChild>", "@Instantiated let grandBuilder: Instantiator<RingGrand>"])
		#expect(reports.map(\.refusal) == [nil])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesHolesPlacesAsTheSeamsTreeWritesThem_whenAHoleIsReachedThroughALazyWrapper() async throws {
		// `panel`'s builder function binds what its hole's site reads, the places of the route's nodes.
		let (_, generatedFiles) = try await reportsOfOffice(officeDeclarations: ["@Instantiated let panel: LazilyInstantiated<Panel>"])
		#expect(generatedFiles == ["Feature.swift": generatedFileHeader + """
		extension Office {
		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
		        public let panel: __safeDI_ApiCarrier_Panel<__safeDI_Built>

		        public init(panel: __safeDI_ApiCarrier_Panel<__safeDI_Built>) {
		            self.panel = panel
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_ApiCarrier_Panel<__safeDI_Built> {
		        public let api: () -> __safeDI_Built

		        public init(api: @escaping () -> __safeDI_Built) {
		            self.api = api
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public init(__safeDI_apiBuilder: __safeDI_ApiCarrier<any Api>) {
		        let __safeDI_apiBuilder_panel = __safeDI_apiBuilder.panel
		        @inline(never) func __safeDI_panel() -> Panel {
		            let api: any Api = __safeDI_apiBuilder_panel.api()
		            return Panel(api: api)
		        }
		        let panel = LazilyInstantiated<Panel>(__safeDI_panel)
		        self.init(panel: panel)
		    }
		}

		extension Office {
		    public enum __safeDI_Office_F1F8206144BBCF37 {}
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesHolesPlacesAsTheSeamsTreeWritesThem_whenAHoleIsReachedThroughASendableInstantiator() async throws {
		let (_, generatedFiles) = try await reportsOfOffice(officeDeclarations: ["@Instantiated let panelBuilder: SendableInstantiator<Panel>"])
		#expect(generatedFiles == ["Feature.swift": generatedFileHeader + """
		extension Office {
		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_ApiCarrier_Panel<__safeDI_Built> {
		        public let api: () -> __safeDI_Built

		        public init(api: @escaping () -> __safeDI_Built) {
		            self.api = api
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_ApiSendableCarrier<__safeDI_Built>: Sendable {
		        public let panelBuilder: @Sendable () -> __safeDI_ApiCarrier_Panel<__safeDI_Built>

		        public init(panelBuilder: @escaping @Sendable () -> __safeDI_ApiCarrier_Panel<__safeDI_Built>) {
		            self.panelBuilder = panelBuilder
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public init(__safeDI_apiSendableBuilder: __safeDI_ApiSendableCarrier<any Api>) {
		        @inline(never) @Sendable nonisolated func __safeDI_panelBuilder() -> Panel {
		            let __safeDI_apiSendableBuilder_panelBuilder = __safeDI_apiSendableBuilder.panelBuilder()
		            let api: any Api = __safeDI_apiSendableBuilder_panelBuilder.api()
		            return Panel(api: api)
		        }
		        let panelBuilder = SendableInstantiator<Panel>(__safeDI_panelBuilder)
		        self.init(panelBuilder: panelBuilder)
		    }
		}

		extension Office {
		    public enum __safeDI_Office_5E2615FF7227915E {}
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesHolesPlacesAsTheSeamsTreeWritesThem_whenAHoleIsReachedThroughASendableLazyWrapper() async throws {
		// `holder`'s `@Sendable` builder function first calls the member of the builder struct that leads to `api`'s place,
		// through the holder's `SendableInstantiator<Panel>` (a `SendableLazilyInstantiated` holds a `Sendable` type).
		let (_, generatedFiles) = try await reportsOfOffice(officeDeclarations: ["@Instantiated let holder: SendableLazilyInstantiated<SendableHolder>"])
		#expect(generatedFiles == ["Feature.swift": generatedFileHeader + """
		extension Office {
		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_ApiCarrier_Panel<__safeDI_Built> {
		        public let api: () -> __safeDI_Built

		        public init(api: @escaping () -> __safeDI_Built) {
		            self.api = api
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_ApiSendableCarrier<__safeDI_Built>: Sendable {
		        public let holder_Sendable: __safeDI_ApiSendableCarrier_SendableHolder<__safeDI_Built>

		        public init(holder_Sendable: __safeDI_ApiSendableCarrier_SendableHolder<__safeDI_Built>) {
		            self.holder_Sendable = holder_Sendable
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_ApiSendableCarrier_SendableHolder<__safeDI_Built>: Sendable {
		        public let panelBuilder: @Sendable () -> __safeDI_ApiCarrier_Panel<__safeDI_Built>

		        public init(panelBuilder: @escaping @Sendable () -> __safeDI_ApiCarrier_Panel<__safeDI_Built>) {
		            self.panelBuilder = panelBuilder
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public init(__safeDI_apiSendableBuilder: __safeDI_ApiSendableCarrier<any Api>) {
		        @inline(never) @Sendable nonisolated func __safeDI_panelBuilder(__safeDI_apiSendableBuilder_holder_Sendable: __safeDI_ApiSendableCarrier_SendableHolder<any Api>) -> Panel {
		            let __safeDI_apiSendableBuilder_panelBuilder = __safeDI_apiSendableBuilder_holder_Sendable.panelBuilder()
		            let api: any Api = __safeDI_apiSendableBuilder_panelBuilder.api()
		            return Panel(api: api)
		        }
		        @inline(never) @Sendable nonisolated func __safeDI_holder() -> SendableHolder {
		            let __safeDI_apiSendableBuilder_holder_Sendable = __safeDI_apiSendableBuilder.holder_Sendable
		            let panelBuilder = SendableInstantiator<Panel> {
		                __safeDI_panelBuilder(__safeDI_apiSendableBuilder_holder_Sendable: __safeDI_apiSendableBuilder_holder_Sendable)
		            }
		            return SendableHolder(panelBuilder: panelBuilder)
		        }
		        let holder = SendableLazilyInstantiated<SendableHolder>(__safeDI_holder)
		        self.init(holder: holder)
		    }
		}

		extension Office {
		    public enum __safeDI_Office_3C6CF7140BBFDF98 {}
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesHolesPlacesAsTheSeamsTreeWritesThem_whenAHoleIsHeldInALazyWrapper() async throws {
		// `LazyPanel` holds its hole as `LazilyInstantiated<any Api>`, whose function the hole's site declares.
		let (_, generatedFiles) = try await reportsOfOffice(officeDeclarations: ["@Instantiated let lazyPanel: LazyPanel"])
		#expect(generatedFiles == ["Feature.swift": generatedFileHeader + """
		extension Office {
		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
		        public let lazyPanel: __safeDI_ApiCarrier_LazyPanel<__safeDI_Built>

		        public init(lazyPanel: __safeDI_ApiCarrier_LazyPanel<__safeDI_Built>) {
		            self.lazyPanel = lazyPanel
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_ApiCarrier_LazyPanel<__safeDI_Built> {
		        public let api: () -> __safeDI_Built

		        public init(api: @escaping () -> __safeDI_Built) {
		            self.api = api
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public init(__safeDI_apiBuilder: __safeDI_ApiCarrier<any Api>) {
		        let __safeDI_apiBuilder_lazyPanel = __safeDI_apiBuilder.lazyPanel
		        @inline(never) func __safeDI_lazyPanel() -> LazyPanel {
		            @inline(never) func __safeDI_api() -> any Api {
		                __safeDI_apiBuilder_lazyPanel.api()
		            }
		            let api = LazilyInstantiated<any Api>(__safeDI_api)
		            return LazyPanel(api: api)
		        }
		        let lazyPanel: LazyPanel = __safeDI_lazyPanel()
		        self.init(lazyPanel: lazyPanel)
		    }
		}

		extension Office {
		    public enum __safeDI_Office_5AAB40B9C8F56EB1 {}
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesHolesPlacesAsTheSeamsTreeWritesThem_whenATypeReceivingOnlyIfAvailableDeclaresAHole() async throws {
		// `Watcher` receives `panel` only if available, which `Office` instantiates before it, and declares the hole `api`.
		let (_, generatedFiles) = try await reportsOfOffice(officeDeclarations: ["@Instantiated let panel: Panel", "@Instantiated let watcher: Watcher"])
		#expect(generatedFiles == ["Feature.swift": generatedFileHeader + """
		extension Office {
		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
		        public let panel: __safeDI_ApiCarrier_Panel<__safeDI_Built>
		        public let watcher: (Panel) -> __safeDI_ApiCarrier_Watcher<__safeDI_Built>

		        public init(panel: __safeDI_ApiCarrier_Panel<__safeDI_Built>, watcher: @escaping (Panel) -> __safeDI_ApiCarrier_Watcher<__safeDI_Built>) {
		            self.panel = panel
		            self.watcher = watcher
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_ApiCarrier_Panel<__safeDI_Built> {
		        public let api: () -> __safeDI_Built

		        public init(api: @escaping () -> __safeDI_Built) {
		            self.api = api
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_ApiCarrier_Watcher<__safeDI_Built> {
		        public let api: () -> __safeDI_Built

		        public init(api: @escaping () -> __safeDI_Built) {
		            self.api = api
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public init(__safeDI_apiBuilder: __safeDI_ApiCarrier<any Api>) {
		        let __safeDI_apiBuilder_panel = __safeDI_apiBuilder.panel
		        @inline(never) func __safeDI_panel() -> Panel {
		            let api: any Api = __safeDI_apiBuilder_panel.api()
		            return Panel(api: api)
		        }
		        let panel: Panel = __safeDI_panel()
		        let __safeDI_apiBuilder_watcher = __safeDI_apiBuilder.watcher(panel)
		        @inline(never) func __safeDI_watcher() -> Watcher {
		            let api: any Api = __safeDI_apiBuilder_watcher.api()
		            return Watcher(panel: panel, api: api)
		        }
		        let watcher: Watcher = __safeDI_watcher()
		        self.init(panel: panel, watcher: watcher)
		    }
		}

		extension Office {
		    public enum __safeDI_Office_9DAEE3A982CBDF59 {}
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesHolesPlacesAsTheSeamsTreeWritesThem_whenATypeDeclaringARenameDeclaresAHole() async throws {
		// `Renamer` receives `panel` as `renamedPanel`, and declares the hole `api`.
		let (_, generatedFiles) = try await reportsOfOffice(officeDeclarations: ["@Instantiated let panel: Panel", "@Instantiated let renamer: Renamer"])
		#expect(generatedFiles == ["Feature.swift": generatedFileHeader + """
		extension Office {
		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
		        public let panel: __safeDI_ApiCarrier_Panel<__safeDI_Built>
		        public let renamer: (Panel) -> __safeDI_ApiCarrier_Renamer<__safeDI_Built>

		        public init(panel: __safeDI_ApiCarrier_Panel<__safeDI_Built>, renamer: @escaping (Panel) -> __safeDI_ApiCarrier_Renamer<__safeDI_Built>) {
		            self.panel = panel
		            self.renamer = renamer
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_ApiCarrier_Panel<__safeDI_Built> {
		        public let api: () -> __safeDI_Built

		        public init(api: @escaping () -> __safeDI_Built) {
		            self.api = api
		        }
		    }

		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_ApiCarrier_Renamer<__safeDI_Built> {
		        public let api: (Panel) -> __safeDI_Built

		        public init(api: @escaping (Panel) -> __safeDI_Built) {
		            self.api = api
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public init(__safeDI_apiBuilder: __safeDI_ApiCarrier<any Api>) {
		        let __safeDI_apiBuilder_panel = __safeDI_apiBuilder.panel
		        @inline(never) func __safeDI_panel() -> Panel {
		            let api: any Api = __safeDI_apiBuilder_panel.api()
		            return Panel(api: api)
		        }
		        let panel: Panel = __safeDI_panel()
		        let __safeDI_apiBuilder_renamer = __safeDI_apiBuilder.renamer(panel)
		        @inline(never) func __safeDI_renamer() -> Renamer {
		            let renamedPanel: Panel = panel // Declared as Renamer.renamedPanel
		            let api: any Api = __safeDI_apiBuilder_renamer.api(renamedPanel)
		            return Renamer(renamedPanel: renamedPanel, api: api)
		        }
		        let renamer: Renamer = __safeDI_renamer()
		        self.init(panel: panel, renamer: renamer)
		    }
		}

		extension Office {
		    public enum __safeDI_Office_B101590DE8EACC6A {}
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesAPlaceForEachOfTheTreesSitesOfAHole_whenEachLayerBuildsThreeOfTheNext() async throws {
		for layerCount in [3, 4, 5] {
			let (reports, workByStep) = try await reportsAndWorkOfLayers(layerCount: layerCount)
			#expect(reports.map(\.refusal) == [nil])
			#expect(reports.map(\.differences) == [[]])
			// Each layer's every node declares the hole `api`, and the tree has a site of it for each of the
			// (3^layers - 1) / 2 nodes: one place for each but `layer0`'s, which one path reaches, so that its node's one
			// place holds it, and one for each node, on a route to the holes beneath it, as the tree builds each.
			let siteCount = (Int(pow(3, Double(layerCount))) - 1) / 2
			#expect(workByStep[.placingHolesOnSeveralPaths] == siteCount - 1, "\(layerCount) layers")
			#expect(workByStep[.placingRoutesToHolesOnSeveralPaths] == siteCount, "\(layerCount) layers")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_findsEachCallsEdgeBindingsOncePerVariant_whenSeamEntersTanglesOfTwoAtBothMembersBesideAHole() async throws {
		// The seam builds both members of each tangle of two, and each member declares the hole `api` beside its call of the
		// other, so every member is built two ways and each call binds its own edge's members. Doubling the tangles doubles
		// the work of finding those bindings, never more.
		var work = [Int: Int]()
		for tangleCount in [8, 16] {
			var files = ["public protocol Api {}"]
			var hubDeclarations = [String]()
			for tangle in 0..<tangleCount {
				files.append(seamFixtureType(named: "T\(tangle)", isFinalClass: true, declarations: ["@Instantiated let api: any Api", "@Instantiated let c\(tangle)Builder: Instantiator<C\(tangle)>"]))
				files.append(seamFixtureType(named: "C\(tangle)", isFinalClass: true, declarations: ["@Instantiated let api: any Api", "@Instantiated let t\(tangle)Builder: Instantiator<T\(tangle)>"]))
				hubDeclarations += ["@Instantiated let t\(tangle)Builder: Instantiator<T\(tangle)>", "@Instantiated let c\(tangle)Builder: Instantiator<C\(tangle)>"]
			}
			files.append(seamFixtureType(named: "Hub", isSeam: true, isFinalClass: true, declarations: hubDeclarations))
			let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
			let (workStream, workContinuation) = AsyncStream.makeStream(of: GenerationWork.self)
			_ = try await GenerationWork.$observer.withValue(TaskLocalFunction { workContinuation.yield($0) }) {
				try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
					try await executeSafeDIToolTest(
						swiftFileContent: files,
						buildSwiftOutputDirectory: true,
						filesToDelete: &filesToDelete,
						moduleMembershipArguments: ["--module-name", "Feature"],
					)
				}
			}
			continuation.finish()
			workContinuation.finish()
			var refusals = [String?]()
			for await report in stream where report.root == "Hub" && report.placesDraftDifferences == nil {
				refusals.append(report.refusal)
			}
			#expect(refusals == [nil], "\(tangleCount) tangles")
			for await recorded in workStream where recorded.step == .foldingEdgeBindingParameters {
				work[tangleCount, default: 0] += recorded.elementCount
			}
		}
		#expect(work[8, default: 0] > 0)
		#expect(Double(work[16, default: 0]) <= 2.25 * Double(work[8, default: 0]), "\(work)")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// The node records reports of `Office`, a seam whose module cannot fill `Api`, which builds `layer0`, and the work of the
	/// run by step: `Layer0` to the last of `layerCount` layers each declare the hole `api`, and each but the last builds
	/// three of the next layer.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func reportsAndWorkOfLayers(layerCount: Int) async throws -> (reports: [NodeRecordsReport], workByStep: [GenerationWork.Step: Int]) {
		let layers = (0..<layerCount).map { layer in
			seamFixtureType(
				named: "Layer\(layer)",
				declarations: ["@Instantiated let api: any Api"] + (layer < layerCount - 1 ? ["first", "second", "third"].map { "@Instantiated let \($0): Layer\(layer + 1)" } : []),
			)
		}
		let modules = SafeDIToolSeamBuilderParameterTests.modules(
			feature: ["public protocol Api {}"] + layers + [seamFixtureType(named: "Office", isSeam: true, declarations: ["@Instantiated let layer0: Layer0"])],
			app: [
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultApi", fulfilling: "Api", declarations: []),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let office: Office"]),
			],
		)
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		let (workStream, workContinuation) = AsyncStream.makeStream(of: GenerationWork.self)
		_ = try await GenerationWork.$observer.withValue(TaskLocalFunction { workContinuation.yield($0) }) {
			try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
			}
		}
		continuation.finish()
		workContinuation.finish()
		var reports = [NodeRecordsReport]()
		for await report in stream where report.root == "Office" && report.placesDraftDifferences == nil {
			reports.append(report)
		}
		var workByStep = [GenerationWork.Step: Int]()
		for await work in workStream {
			workByStep[work.step, default: 0] += work.elementCount
		}
		return (reports, workByStep)
	}

	/// The node records reports of `Office`, a seam whose module cannot fill `Api`, which declares `officeDeclarations`, and
	/// the files its module generates.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func reportsOfOffice(officeDeclarations: [String]) async throws -> (reports: [NodeRecordsReport], generatedFiles: [String: String]) {
		let modules = SafeDIToolSeamBuilderParameterTests.modules(
			feature: [
				"public protocol Api {}",
				seamFixtureType(named: "Panel", declarations: ["@Instantiated let api: any Api"]),
				seamFixtureType(named: "Other", declarations: ["@Instantiated let api: any Api"]),
				seamFixtureType(named: "First", declarations: ["@Instantiated let panel: Panel"]),
				seamFixtureType(named: "Second", declarations: ["@Instantiated let panel: Panel"]),
				seamFixtureType(named: "LazySecond", declarations: ["@Instantiated let panel: LazilyInstantiated<Panel>"]),
				"public protocol PanelScreen {}",
				seamFixtureType(named: "ScreenPanel", declarations: ["@Instantiated let api: any Api"], conformances: ", PanelScreen"),
				seamFixtureType(named: "PlainPanelHolder", declarations: ["@Instantiated let panel: ScreenPanel"]),
				seamFixtureType(named: "ErasedPanelHolder", declarations: [#"@Instantiated(fulfilledByType: "ScreenPanel") let panelBuilder: ErasedInstantiator<(), any PanelScreen>"#]),
				seamFixtureType(named: "Service", declarations: []),
				seamFixtureType(named: "Window", declarations: ["@Instantiated let service: Service", "@Instantiated let api: any Api"]),
				seamFixtureType(named: "Middle", declarations: ["@Instantiated let left: Left", "@Instantiated let right: Right"]),
				seamFixtureType(named: "Left", declarations: ["@Instantiated let window: Window"]),
				seamFixtureType(named: "Right", declarations: ["@Instantiated let window: Window"]),
				seamFixtureType(named: "Outer", declarations: ["@Instantiated let middle: Middle"]),
				seamFixtureType(named: "OtherOuter", declarations: ["@Instantiated let middle: Middle"]),
				seamFixtureType(named: "Cycling", declarations: ["@Instantiated let childBuilder: Instantiator<Child>"]),
				seamFixtureType(named: "Looping", declarations: ["@Instantiated let api: any Api", "@Instantiated let childBuilder: Instantiator<Child>"]),
				seamFixtureType(named: "Child", declarations: ["@Instantiated let grandBuilder: Instantiator<Grand>"]),
				seamFixtureType(named: "CycleHead", declarations: ["@Instantiated let panel: Panel", "@Instantiated let tailBuilder: Instantiator<CycleTail>"]),
				seamFixtureType(named: "CycleTail", declarations: ["@Instantiated let headBuilder: Instantiator<CycleHead>"]),
				seamFixtureType(named: "TailHead", declarations: ["@Instantiated let tailBuilder: Instantiator<PanelTail>"]),
				seamFixtureType(named: "EntryA", declarations: ["@Instantiated let stepBuilder: Instantiator<LoopStep>"]),
				seamFixtureType(named: "EntryB", declarations: ["@Instantiated let stepBuilder: Instantiator<LoopStep>"]),
				seamFixtureType(named: "LoopStep", declarations: ["@Instantiated let panel: Panel", "@Instantiated let backBuilder: Instantiator<LoopBack>"]),
				seamFixtureType(named: "LoopBack", declarations: ["@Instantiated let stepBuilder: Instantiator<LoopStep>"]),
				seamFixtureType(named: "PanelTail", declarations: ["@Instantiated let panel: Panel", "@Instantiated let headBuilder: Instantiator<TailHead>"]),
				seamFixtureType(named: "Grand", declarations: ["@Instantiated let childBuilder: Instantiator<Child>"]),
				seamFixtureType(named: "RingChild", declarations: ["@Instantiated let api: any Api", "@Instantiated let grandBuilder: Instantiator<RingGrand>"]),
				seamFixtureType(named: "RingGrand", declarations: ["@Instantiated let childBuilder: Instantiator<RingChild>"]),
				seamFixtureType(named: "SendableHolder", declarations: ["@Instantiated let panelBuilder: SendableInstantiator<Panel>"], conformances: ", Sendable"),
				seamFixtureType(named: "LazyPanel", declarations: ["@Instantiated let api: LazilyInstantiated<any Api>"]),
				seamFixtureType(named: "Watcher", declarations: ["@Received(onlyIfAvailable: true) let panel: Panel?", "@Instantiated let api: any Api"]),
				seamFixtureType(named: "Renamer", declarations: ["@Received(fulfilledByDependencyNamed: \"panel\", ofType: Panel.self) let renamedPanel: Panel", "@Instantiated let api: any Api"]),
				seamFixtureType(named: "Office", isSeam: true, declarations: officeDeclarations),
			],
			app: [
				SafeDIToolSeamBuilderParameterTests.fulfillingType(named: "DefaultApi", fulfilling: "Api", declarations: []),
				seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let office: Office"]),
			],
		)
		return try await reports(ofRoot: "Office", in: modules)
	}

	/// The node records reports of the root named `root` in `modules`, and the files `Feature` generates.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func reports(ofRoot root: String, in modules: [ModuleFixture]) async throws -> (reports: [NodeRecordsReport], generatedFiles: [String: String]) {
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		let output = try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
			try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
		continuation.finish()
		var reports = [NodeRecordsReport]()
		// A seam's own root also reports how its place graph's drafts differ from its places, which compares no records.
		for await report in stream where report.root == root && report.placesDraftDifferences == nil {
			reports.append(report)
		}
		return (reports, output.modules["Feature"]?.generatedFiles ?? [:])
	}
}
