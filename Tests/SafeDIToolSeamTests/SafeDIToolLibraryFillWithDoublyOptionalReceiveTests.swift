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
@testable import SafeDIToolTestSupport

/// What an app gives to a receive of `Db??` in or beneath the library type `Hall`.
///
/// `App` fills the `badge` of the library type `Hall` with a `LiveBadge`, which receives `db: Db??` only if available. `Root` declares
/// `db: Db`, which the fill gets, as it would for a receive of `Db?`, and which `Root` builds first.
struct SafeDIToolLibraryFillWithDoublyOptionalReceiveTests: ~Copyable {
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
	mutating func generate_handsAppsValueToFill_whenFillReceivesItDoublyOptional() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: [
				ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
					"public protocol Badge {}",
					seamFixtureType(named: "Db", isFinalClass: true, declarations: []),
					seamFixtureType(named: "Hall", isSeam: true, declarations: ["@Instantiated let badge: any Badge"]),
				]),
				ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
					"""
					import Feature

					@Instantiable(fulfillingAdditionalTypes: [(any Badge).self])
					public struct LiveBadge: Instantiable, Badge {
					    public init(db: Db??) {
					        self.db = db
					    }

					    @Received(onlyIfAvailable: true) let db: Db??
					}
					""",
					"import Feature\n\n" + seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let hall: Hall", "@Instantiated let db: Db"]),
				], dependencies: ["Feature"]),
			],
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        let db = Db()
		        func __safeDI_badgeBuilder() -> __safeDI_Feature_Hall.__safeDI_BadgeCarrier<any Badge> {
		            .init(badge: { LiveBadge(db: db) })
		        }
		        func __safeDI_hall() -> Hall {
		            _ = Hall.__safeDI_Hall_47A377101D7EDA48.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Hall(__safeDI_badgeBuilder: __safeDI_badgeBuilder())
		        }
		        let hall: Hall = __safeDI_hall()
		        self.init(hall: hall, db: db)
		    }
		}
		"""])
	}

	/// `Hall` opens itself again, and its `Reader` receives `db: Db?`. So the library hands the fill a `Db?`, and where `App` declares no
	/// `db`, the fill’s `Db??` is `nil`, as the value isn’t available, and not `.some(nil)`, as if it were and were empty.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsFillNil_whenLibraryLoopReadsSameValueAndNothingDeclaresIt() async throws {
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: [
				ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
					"public protocol Badge {}",
					seamFixtureType(named: "Db", isFinalClass: true, declarations: []),
					seamFixtureType(named: "Reader", declarations: ["@Received(onlyIfAvailable: true) let db: Db?"]),
					seamFixtureType(named: "Hall", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let reader: Reader", "@Instantiated let badge: any Badge", "@Instantiated let next: Instantiator<Hall>"]),
				]),
				ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
					"""
					import Feature

					@Instantiable(fulfillingAdditionalTypes: [(any Badge).self])
					public struct LiveBadge: Instantiable, Badge {
					    public init(db: Db??) {
					        self.db = db
					    }

					    @Received(onlyIfAvailable: true) let db: Db??
					}
					""",
					"import Feature\n\n" + seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let hall: Hall"]),
				], dependencies: ["Feature"]),
			],
			integration: .moduleInfo,
			filesToDelete: &filesToDelete,
		)
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        func __safeDI_badgeBuilder() -> __safeDI_Feature_Hall.__safeDI_BadgeCarrier<any Badge> {
		            .init(badge: { values_db, values_reader, values_next in LiveBadge(db: values_db.instance.map { $0 }) }, next: { __safeDI_badgeBuilder() })
		        }
		        func __safeDI_hall() -> Hall {
		            _ = Hall.__safeDI_Hall_3DC831CF65B37AAA.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Hall(__safeDI_db: nil, __safeDI_badgeBuilder: __safeDI_badgeBuilder())
		        }
		        let hall: Hall = __safeDI_hall()
		        self.init(hall: hall)
		    }
		}
		"""])
		#expect(output.modules["Feature"]?.generatedFiles == ["Feature.swift": generatedFileHeader + """
		extension Hall {
		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_BadgeCarrier<__safeDI_Built> {
		        public let badge: (LazilyInstantiated<Db?>, Reader, Instantiator<Hall>) -> __safeDI_Built
		        public let next: () -> __safeDI_Feature_Hall.__safeDI_BadgeCarrier<__safeDI_Built>

		        public init(badge: @escaping (LazilyInstantiated<Db?>, Reader, Instantiator<Hall>) -> __safeDI_Built, next: @escaping () -> __safeDI_Feature_Hall.__safeDI_BadgeCarrier<__safeDI_Built>) {
		            self.badge = badge
		            self.next = next
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_db: @autoclosure @escaping () -> Db?, __safeDI_badgeBuilder: __safeDI_BadgeCarrier<any Badge>) {
		        let db = LazilyInstantiated<Db?>(__safeDI_db)
		        let reader = Reader(db: db.instance)
		        @inline(never) func __safeDI_next(up: __safeDI_BadgeCarrier<any Badge>) -> Hall {
		            _ = Hall.__safeDI_Hall_3DC831CF65B37AAA.self
		            return Hall(__safeDI_db: db.instance, __safeDI_badgeBuilder: up)
		        }
		        let __safeDI_badgeBuilder_next = __safeDI_badgeBuilder.next
		        let next = Instantiator<Hall> {
		            __safeDI_next(up: __safeDI_badgeBuilder_next())
		        }
		        let badge: any Badge = __safeDI_badgeBuilder.badge(db, reader, next)
		        self.init(reader: reader, badge: badge, next: next)
		    }
		}

		public typealias __safeDI_Feature_Hall = Hall

		extension Hall {
		    public enum __safeDI_Hall_3DC831CF65B37AAA {}
		}
		"""])
	}

	/// `Page` forwards `db: Db?`, and the library’s `Hall` asks for `db: Db?`, for its `Reader` and for the `Panel` two types beneath it.
	@Test(arguments: MultiModuleIntegration.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsAppsValueThroughLibrary_whenTypesOfLibraryReceiveItDoublyOptional(integration: MultiModuleIntegration) async throws {
		let output = try await executeSafeDIToolMultiModuleTest(
			modules: [
				ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
					seamFixtureType(named: "Db", isFinalClass: true, declarations: []),
					seamFixtureType(named: "Panel", declarations: ["@Received(onlyIfAvailable: true) let db: Db??"]),
					seamFixtureType(named: "Reader", declarations: ["@Received(onlyIfAvailable: true) let db: Db??"]),
					seamFixtureType(named: "Room", declarations: ["@Instantiated let panel: Panel"]),
					seamFixtureType(named: "Porch", declarations: ["@Instantiated let room: Room"]),
					seamFixtureType(named: "Hall", isSeam: true, declarations: ["@Instantiated let porch: Porch", "@Instantiated let roomBuilder: Instantiator<Room>", "@Instantiated let reader: Reader"]),
				]),
				ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
					"import Feature\n\n" + seamFixtureType(named: "Page", declarations: ["@Forwarded let db: Db?", "@Instantiated let hall: Hall"]),
					"import Feature\n\n" + seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let pageBuilder: Instantiator<Page>"]),
				], dependencies: ["Feature"]),
			],
			integration: integration,
			filesToDelete: &filesToDelete,
		)
		let (appFileName, featureFileName, remedy) = switch integration {
		case .moduleInfo:
			("App.swift", "Feature.swift", "compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.")
		case .swiftPackagePlugin:
			("Root+SafeDI.swift", "Hall+SafeDI.swift", "add the SafeDI plugin to the target that declares Hall.")
		}
		#expect(output.modules["App"]?.generatedFiles == [appFileName: generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		import class Feature.Db
		#endif

		extension Root {
		    public init() {
		        func __safeDI_hall(db: Db?) -> Hall {
		            _ = Hall.__safeDI_Hall_F2BAA4A14D6E713D.self // If this line does not compile, \(remedy)
		            return Hall(__safeDI_db: db)
		        }
		        func __safeDI_pageBuilder(db: Db?) -> Page {
		            let hall: Hall = __safeDI_hall(db: db)
		            return Page(db: db, hall: hall)
		        }
		        let pageBuilder = Instantiator<Page> {
		            __safeDI_pageBuilder(db: $0)
		        }
		        self.init(pageBuilder: pageBuilder)
		    }
		}
		"""])
		#expect(output.modules["Feature"]?.generatedFiles == [featureFileName: generatedFileHeader + """
		extension Hall {
		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public init(__safeDI_db: @autoclosure @escaping () -> Db?) {
		        let db = LazilyInstantiated<Db?>(__safeDI_db)
		        @inline(never) func __safeDI_room() -> Room {
		            let panel = Panel(db: db.instance.map { $0 })
		            return Room(panel: panel)
		        }
		        @inline(never) func __safeDI_porch() -> Porch {
		            let room: Room = __safeDI_room()
		            return Porch(room: room)
		        }
		        let porch: Porch = __safeDI_porch()
		        let roomBuilder = Instantiator<Room>(__safeDI_room)
		        let reader = Reader(db: db.instance.map { $0 })
		        self.init(porch: porch, roomBuilder: roomBuilder, reader: reader)
		    }
		}

		extension Hall {
		    public enum __safeDI_Hall_F2BAA4A14D6E713D {}
		}
		"""])
	}

	/// `Hall` asks its caller for a `Db?`, and `Page` forwards a `Db??`, which Swift doesn’t turn into one. So `App` is told,
	/// and `Panel` never gets `nil` without a word.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_throwsValueOutOfReach_whenAppForwardsDoublyOptionalIntoLibrary() async {
		await assertThrowsMultiModuleError(inModule: "App", diagnostics: { fixtures in
			"""
			\(fixtures["Feature"]!["Panel.swift"]):7:5: error: SafeDI cannot hand `Panel` the `db: Db??` that `Page`, the nearest type above it that makes one, makes: on some way to `Panel` through a library type of another module, it would get `nil` instead.
			"""
		}) {
			try await executeSafeDIToolMultiModuleTest(
				modules: [
					ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
						seamFixtureType(named: "Db", isFinalClass: true, declarations: []),
						seamFixtureType(named: "Panel", declarations: ["@Received(onlyIfAvailable: true) let db: Db??"]),
						seamFixtureType(named: "Hall", isSeam: true, declarations: ["@Instantiated let panel: Panel"]),
					]),
					ModuleFixture(name: "App", packageName: "Shop", swiftFileContent: [
						"import Feature\n\n" + seamFixtureType(named: "Page", declarations: ["@Forwarded let db: Db??", "@Instantiated let hall: Hall"]),
						"import Feature\n\n" + seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let pageBuilder: Instantiator<Page>"]),
					], dependencies: ["Feature"]),
				],
				integration: .moduleInfo,
				compileVerification: .skipped,
				filesToDelete: &filesToDelete,
			)
		}
	}

	// MARK: Private

	private var filesToDelete: [URL]
}
