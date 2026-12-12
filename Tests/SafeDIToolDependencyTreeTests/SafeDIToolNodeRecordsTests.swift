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

/// A root's records made from its world's per-type facts, with no tree of places (`NodeRecords`): every test compares them
/// with the tree's records at every place (`NodeRecordsChecks`); these lay a root out from them.
struct SafeDIToolNodeRecordsTests: ~Copyable {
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
	func oracleTally_listsRootTakenWithoutExemption_whenNoComparisonWithWalkMetIt() {
		// `Exempt` and `Production` owe nothing; `Whole` was compared only with its world built whole, which compares
		// records with records; `Silent` was never compared, as a public mock laid out from records once was.
		let tally = NodeRecordsOracleTally(events: [
			.taken(root: "Exempt", path: .mockUnbuilt, exemption: .callsHomes),
			.taken(root: "Whole", path: .mockCleanWorld, exemption: nil),
			.compared(root: "Whole", against: .worldBuiltWhole),
			.taken(root: "Production", path: .productionNodeRecords, exemption: .checkedByValuesAndCompiles),
			.taken(root: "Silent", path: .productionNodeRecords, exemption: nil),
		])
		#expect(tally.rootsTakenAndNeverCompared == ["Silent", "Whole"])
		#expect(tally.pinLine == "taken mockWalk=0 mockUnbuilt=1 mockCleanWorld=1 productionNodeRecords=2 perTypePlan=0; compared worldBuiltWhole=1; exempt callsHomes=1 pastTreeLimit=0 statedDifferenceFromTree=0 checkedByValuesAndCompiles=1")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_keepsNoFinishedRootsTypeFactsWorld_whenNoTestObservesTheRun() async throws {
		// Twenty roots over one shared tree, each laid out from its node records. A run no test observes reads each root's
		// world only while that root's records are made, so the module's type facts keep none of them for the roots after
		// it: a kept world is alive until the last root is planned, and twenty roots would hold twenty at once.
		let rootDirectory = TestTemporaryDirectory.root.appendingPathComponent(UUID().uuidString)
		try FileManager.default.createDirectory(at: rootDirectory, withIntermediateDirectories: true)
		let rootFile = rootDirectory.appendingPathComponent("Roots.swift")
		try ((0..<20).map { index in
			"""
			@Instantiable(isRoot: true)
			public struct Root\(index): Instantiable {
			    public init(service: Service) {
			        self.service = service
			    }
			    @Instantiated let service: Service
			}
			"""
		} + [
			"""
			@Instantiable
			public struct Service: Instantiable {
			    public init(store: Store) {
			        self.store = store
			    }
			    @Instantiated let store: Store
			}
			""",
			"""
			@Instantiable
			public struct Store: Instantiable {
			    public init() {}
			}
			""",
		]).joined(separator: "\n").write(to: rootFile, atomically: true, encoding: .utf8)
		let swiftFileCSV = TestTemporaryDirectory.root.appendingPathComponent(UUID().uuidString)
		try rootFile.relativePath.write(to: swiftFileCSV, atomically: true, encoding: .utf8)
		let combinedOutput = TestTemporaryDirectory.root.appendingPathComponent(UUID().uuidString + ".swift")
		filesToDelete += [rootDirectory, swiftFileCSV, combinedOutput]
		let arguments = [swiftFileCSV.relativePath, "--combined-output", combinedOutput.relativePath, "--module-name", "Example"]

		// Detached, so the run inherits none of the observers a test sets, as a build's run has none.
		func heldWorldCounts(observingNodeRecords: Bool) async throws -> [Int] {
			let (stream, continuation) = AsyncStream.makeStream(of: Int.self)
			try await Task.detached {
				try await TypeFactsModuleSetObservation.$heldWorldsObserver.withValue(TaskLocalFunction { continuation.yield($0) }) {
					try await NodeRecordsObservation.$observer.withValue(observingNodeRecords ? TaskLocalFunction { _ in } : nil) {
						try await Generate.parse(arguments).run()
					}
				}
			}.value
			continuation.finish()
			var heldWorldCounts = [Int]()
			for await heldWorldCount in stream {
				heldWorldCounts.append(heldWorldCount)
			}
			return heldWorldCounts
		}
		// The observer is handed the count each time it changes, so a run that never holds a world hands it nothing. The same
		// run observed by a test holds each root's world until the set freezes, which shows the hook reaches this run.
		#expect(try await heldWorldCounts(observingNodeRecords: false) == [])
		#expect(try await heldWorldCounts(observingNodeRecords: true) == Array(1...20) + [0])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootAsTheTreeDoes_whenOneNodeIsBuiltAtTwoPlaces() async throws {
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: Self.sharedLoggerFixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		// The logger's node is built in line in `a`'s and `bBuilder`'s functions, each evaluating its default argument for
		// its own instance.
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public init() {
			        let shared = Shared()
			        func __safeDI_a() -> A {
			            let logger = Logger()
			            return A(shared: shared, logger: logger)
			        }
			        let a: A = __safeDI_a()
			        func __safeDI_bBuilder(id: Int) -> B {
			            let logger = Logger()
			            let c = C(id: id)
			            return B(id: id, logger: logger, c: c)
			        }
			        let bBuilder = Instantiator<B> {
			            __safeDI_bBuilder(id: $0)
			        }
			        self.init(shared: shared, a: a, bBuilder: bBuilder)
			    }
			}
			""",
		])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromNodeRecords_whenTheRootBuildsNothing() async throws {
		// A root whose tree's body holds nothing is compared at no place, so only a run that builds no tree for it reports it.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public struct Root: Instantiable {
				    public init() {}
				}
				""",
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.generatedFiles == ["Root+SafeDI.swift": generatedFileHeader])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromNodeRecords_whenTypeRenamesLazilyInstantiatedPropertyAboveItOnlyIfAvailable() async throws {
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    public init(analytics: LazilyInstantiated<Analytics>, child: Child) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Instantiated let analytics: LazilyInstantiated<Analytics>
				    @Instantiated let child: Child
				}
				""",
				"""
				@Instantiable
				public final class Child: Instantiable {
				    public init(tracker: LazilyInstantiated<Analytics>?) {
				        fatalError("SafeDI doesn't inspect the initializer body")
				    }

				    @Received(fulfilledByDependencyNamed: "analytics", ofType: LazilyInstantiated<Analytics>.self, onlyIfAvailable: true) let tracker: LazilyInstantiated<Analytics>?
				}
				""",
				"""
				@Instantiable
				public final class Analytics: Instantiable {
				    public init() {}
				}
				""",
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(try #require(output.generatedFiles?["Root+SafeDI.swift"]) == generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_analytics() -> Analytics {
		            Analytics()
		        }
		        let analytics = LazilyInstantiated<Analytics>(__safeDI_analytics)
		        func __safeDI_child() -> Child {
		            let tracker: LazilyInstantiated<Analytics>? = analytics // Declared as Child.tracker
		            return Child(tracker: tracker)
		        }
		        let child: Child = __safeDI_child()
		        self.init(analytics: analytics, child: child)
		    }
		}
		""")
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_refusesNodeForItsOtherKind_whenAKindClaimsIt() async {
		// No declaration fulfills `Analytics`, so `Root`'s property is a node that is always `nil` and that no initializer
		// builds: two kinds stage 1 does not make. A claim that discharges the first leaves the world refused for the second,
		// which the module reports as the kind that refused the root: a root whose records are refused is not generated.
		await assertThrowsError(
			diagnostics: { fixtures in
				"\(fixtures["Root.swift"]):1:1: error: SafeDI cannot yet generate code for `Root`: production root tree (kind noInitializer). Please file an issue with this graph."
			},
		) {
			try await NodeRecordsObservation.$claimsForTesting.withValue(["Analytics": ["unavailableOrInlineSeam"]]) {
				try await NodeRecordsObservation.$laysOutRoots.withValue(true) {
					try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { _ in }) {
						try await executeSafeDIToolTest(swiftFileContent: [
							"""
							@Instantiable(isRoot: true)
							public struct Root: Instantiable {
							    public init(analytics: Analytics?) {
							        self.analytics = analytics
							    }

							    @Instantiated(onlyIfAvailable: true) let analytics: Analytics?
							}
							""",
							"""
							public struct Analytics {}
							""",
						], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
					}
				}
			}
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromNodeRecords_whenTypeBelowTheRootOpensOneCycleInBothFamilies() async throws {
		// `Mid`'s plain and `@Sendable` builders each build `T3`, whose builder closes its cycle in both families. Today's
		// tree writes a function per family, each closing the cycle on itself; node records write `T3`'s one function of
		// the per-type plan, `@Sendable` since a `@Sendable` function calls it, which both builders call: other text, the
		// same values.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    @Instantiated let mid: Mid
				    public init(mid: Mid) { self.mid = mid }
				}
				""",
				"""
				@Instantiable
				public final class Mid: Instantiable {
				    @Instantiated let plainBuilder: Instantiator<T3>
				    @Instantiated let sendableBuilder: SendableInstantiator<T3>
				    public init(plainBuilder: Instantiator<T3>, sendableBuilder: SendableInstantiator<T3>) {
				        self.plainBuilder = plainBuilder
				        self.sendableBuilder = sendableBuilder
				    }
				}
				""",
				"""
				@Instantiable
				public final class T3: Instantiable {
				    @Instantiated let againBuilder: Instantiator<T3>
				    public init(againBuilder: Instantiator<T3>) { self.againBuilder = againBuilder }
				}
				""",
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.everyRefusal) == [[]])
		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		extension Root {
		    public convenience init() {
		        func __safeDI_plainBuilder() -> T3 {
		            let againBuilder = Instantiator<T3>(__safeDI_againBuilder)
		            return T3(againBuilder: againBuilder)
		        }
		        @Sendable nonisolated func __safeDI_againBuilder() -> T3 {
		            let againBuilder = Instantiator<T3>(__safeDI_againBuilder)
		            return T3(againBuilder: againBuilder)
		        }
		        func __safeDI_mid() -> Mid {
		            let plainBuilder = Instantiator<T3>(__safeDI_plainBuilder)
		            let sendableBuilder = SendableInstantiator<T3>(__safeDI_againBuilder)
		            return Mid(plainBuilder: plainBuilder, sendableBuilder: sendableBuilder)
		        }
		        let mid: Mid = __safeDI_mid()
		        self.init(mid: mid)
		    }
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromNodeRecords_whenCycleOpenedInBothFamiliesIsBesideLoopOfBuildersMadeAgain() async throws {
		// `Page`'s cycle is opened in both families, which the per-type plan lays out, and `Root` also builds `First` and
		// `Second`, a loop of builders each of which `Third` makes again. `Second` is outside the cycle, one function for its
		// places in `Root` and in `Third`: it takes `firstBuilder` as a parameter, and each body's `_received` function makes
		// its own `firstBuilder` again first, so `Third`'s `Second` reads `Third`'s mate, as today's tree hands it (base corpus
		// seeds 281 and 3880, whose query oracle found a supplier the code did not hand when the function read the mate of
		// `Root`'s body).
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    @Instantiated let plain: Plain
				    @Instantiated let holderBuilder: SendableInstantiator<Holder>
				    @Instantiated let firstBuilder: Instantiator<First>
				    @Instantiated let secondBuilder: Instantiator<Second>
				    public init(plain: Plain, holderBuilder: SendableInstantiator<Holder>, firstBuilder: Instantiator<First>, secondBuilder: Instantiator<Second>) {
				        self.plain = plain
				        self.holderBuilder = holderBuilder
				        self.firstBuilder = firstBuilder
				        self.secondBuilder = secondBuilder
				    }
				}
				""",
				"""
				@Instantiable
				public final class Plain: Instantiable {
				    @Instantiated let pageBuilder: Instantiator<Page>
				    public init(pageBuilder: Instantiator<Page>) { self.pageBuilder = pageBuilder }
				}
				""",
				"""
				@Instantiable
				public final class Holder: Instantiable {
				    @Instantiated let pageBuilder: Instantiator<Page>
				    public init(pageBuilder: Instantiator<Page>) { self.pageBuilder = pageBuilder }
				}
				""",
				"""
				@Instantiable
				public final class Page: Instantiable {
				    @Instantiated let pageBuilder: Instantiator<Page>
				    public init(pageBuilder: Instantiator<Page>) { self.pageBuilder = pageBuilder }
				}
				""",
				"""
				@Instantiable
				public final class First: Instantiable {
				    @Received let secondBuilder: Instantiator<Second>
				    @Instantiated let thirdBuilder: Instantiator<Third>
				    public init(secondBuilder: Instantiator<Second>, thirdBuilder: Instantiator<Third>) {
				        self.secondBuilder = secondBuilder
				        self.thirdBuilder = thirdBuilder
				    }
				}
				""",
				"""
				@Instantiable
				public final class Second: Instantiable {
				    @Received let firstBuilder: Instantiator<First>
				    public init(firstBuilder: Instantiator<First>) { self.firstBuilder = firstBuilder }
				}
				""",
				"""
				@Instantiable
				public final class Third: Instantiable {
				    @Instantiated let firstBuilder: Instantiator<First>
				    @Instantiated let secondBuilder: Instantiator<Second>
				    public init(firstBuilder: Instantiator<First>, secondBuilder: Instantiator<Second>) {
				        self.firstBuilder = firstBuilder
				        self.secondBuilder = secondBuilder
				    }
				}
				""",
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.everyRefusal) == [[]])
		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		extension Root {
		    public convenience init() {
		        @Sendable nonisolated func __safeDI_pageBuilder() -> Page {
		            let pageBuilder = Instantiator<Page>(__safeDI_pageBuilder)
		            return Page(pageBuilder: pageBuilder)
		        }
		        func __safeDI_plain() -> Plain {
		            let pageBuilder = Instantiator<Page>(__safeDI_pageBuilder)
		            return Plain(pageBuilder: pageBuilder)
		        }
		        let plain: Plain = __safeDI_plain()
		        @Sendable nonisolated func __safeDI_holderBuilder() -> Holder {
		            let pageBuilder = Instantiator<Page>(__safeDI_pageBuilder)
		            return Holder(pageBuilder: pageBuilder)
		        }
		        let holderBuilder = SendableInstantiator<Holder>(__safeDI_holderBuilder)
		        func __safeDI_firstBuilder_received() -> First {
		            let secondBuilder = Instantiator<Second>(__safeDI_secondBuilder_received)
		            return __safeDI_firstBuilder(secondBuilder: secondBuilder)
		        }
		        func __safeDI_firstBuilder(secondBuilder: Instantiator<Second>) -> First {
		            let thirdBuilder = Instantiator<Third>(__safeDI_thirdBuilder)
		            return First(secondBuilder: secondBuilder, thirdBuilder: thirdBuilder)
		        }
		        func __safeDI_thirdBuilder() -> Third {
		            let firstBuilder = Instantiator<First>(__safeDI_firstBuilder_received)
		            let secondBuilder = Instantiator<Second>(__safeDI_secondBuilder_received)
		            return Third(firstBuilder: firstBuilder, secondBuilder: secondBuilder)
		        }
		        func __safeDI_secondBuilder_received() -> Second {
		            let firstBuilder = Instantiator<First>(__safeDI_firstBuilder_received)
		            return __safeDI_secondBuilder(firstBuilder: firstBuilder)
		        }
		        func __safeDI_secondBuilder(firstBuilder: Instantiator<First>) -> Second {
		            Second(firstBuilder: firstBuilder)
		        }
		        let firstBuilder = Instantiator<First>(__safeDI_firstBuilder_received)
		        let secondBuilder = Instantiator<Second>(__safeDI_secondBuilder_received)
		        self.init(plain: plain, holderBuilder: holderBuilder, firstBuilder: firstBuilder, secondBuilder: secondBuilder)
		    }
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromNodeRecords_whenTypeBuiltByValueHoldsInstantiatorOfItself() async throws {
		// `Folder` is built by value and holds an instantiator of its own type, whose cycle closes on `__safeDI_folder`, the
		// function that builds it by value, as the release's code does: node records lay the root out.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    @Instantiated let folder: Folder
				    public init(folder: Folder) { self.folder = folder }
				}
				""",
				"""
				@Instantiable
				public final class Folder: Instantiable {
				    @Instantiated let subfolderBuilder: Instantiator<Folder>
				    public init(subfolderBuilder: Instantiator<Folder>) { self.subfolderBuilder = subfolderBuilder }
				}
				""",
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.everyRefusal) == [[]])
		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		extension Root {
		    public convenience init() {
		        func __safeDI_folder() -> Folder {
		            let subfolderBuilder = Instantiator<Folder>(__safeDI_folder)
		            return Folder(subfolderBuilder: subfolderBuilder)
		        }
		        let folder: Folder = __safeDI_folder()
		        self.init(folder: folder)
		    }
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromNodeRecords_whenTypeHoldingInstantiatorOfItselfSitsBesideLoopTheTypeKeyCannotLayOut() async throws {
		// `Folder` holds an instantiator of its own type, as above, but beside a loop of instantiators (`A` and `B` receive
		// each other's) the type key cannot lay the root out, so the tree would keep the path key's body, which writes a
		// function for the inner `subfolderBuilder`. Node records close the cycle on `__safeDI_folder` instead: one function
		// fewer, building the same values.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    @Instantiated let other: Other
				    @Instantiated let folder: Folder
				    @Instantiated let aBuilder: Instantiator<A>
				    @Instantiated let bBuilder: Instantiator<B>
				    public init(other: Other, folder: Folder, aBuilder: Instantiator<A>, bBuilder: Instantiator<B>) { self.other = other; self.folder = folder; self.aBuilder = aBuilder; self.bBuilder = bBuilder }
				}
				""",
				"""
				@Instantiable
				public final class Folder: Instantiable {
				    @Instantiated let subfolderBuilder: Instantiator<Folder>
				    public init(subfolderBuilder: Instantiator<Folder>) { self.subfolderBuilder = subfolderBuilder }
				}
				""",
				"""
				@Instantiable
				public final class A: Instantiable {
				    @Received let bBuilder: Instantiator<B>
				    public init(bBuilder: Instantiator<B>) { self.bBuilder = bBuilder }
				}
				""",
				"""
				@Instantiable
				public final class B: Instantiable {
				    @Received let aBuilder: Instantiator<A>
				    public init(aBuilder: Instantiator<A>) { self.aBuilder = aBuilder }
				}
				""",
				"""
				@Instantiable
				public final class Other: Instantiable {
				    public init() {}
				}
				""",
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.map(\.refusal) == [nil])
		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		extension Root {
		    public convenience init() {
		        let other = Other()
		        func __safeDI_folder() -> Folder {
		            let subfolderBuilder = Instantiator<Folder>(__safeDI_folder)
		            return Folder(subfolderBuilder: subfolderBuilder)
		        }
		        let folder: Folder = __safeDI_folder()
		        func __safeDI_aBuilder() -> A {
		            let bBuilder = Instantiator<B>(__safeDI_bBuilder)
		            return A(bBuilder: bBuilder)
		        }
		        let aBuilder = Instantiator<A>(__safeDI_aBuilder)
		        func __safeDI_bBuilder() -> B {
		            let aBuilder = Instantiator<A>(__safeDI_aBuilder)
		            return B(aBuilder: aBuilder)
		        }
		        let bBuilder = Instantiator<B>(__safeDI_bBuilder)
		        self.init(other: other, folder: folder, aBuilder: aBuilder, bBuilder: bBuilder)
		    }
		}
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutTheOrdinaryModuleFromNodeRecords_whenItHasFortyScreens() async throws {
		// The ordinary module's shape (designs/per-type-facts/ordinary.py): services the root builds, and layers of four
		// screens, each forwarding an ID to its view model, every third building an avatar, each opening screens of the
		// next layer. Every node is a constant or an `Instantiator` built by its initializer, so nothing refuses.
		let (output, _) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: Self.ordinaryModule(screenCount: 40), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.generatedFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        let network = Network()
		        let database = Database()
		        let imageCache = ImageCache()
		        func __safeDI_viewModel(id: Int) -> ViewModel0 {
		            let repository = Repository0(database: database, network: network)
		            return ViewModel0(id: id, repository: repository)
		        }
		        func __safeDI_avatar() -> Avatar {
		            let imageLoader = ImageLoader(imageCache: imageCache)
		            return Avatar(imageLoader: imageLoader)
		        }
		        func __safeDI_screen4Builder(id: Int) -> Screen4 {
		            let viewModel: ViewModel4 = __safeDI_viewModel_(id: id)
		            let screen8Builder = Instantiator<Screen8> {
		                __safeDI_screen8Builder(id: $0)
		            }
		            let screen9Builder = Instantiator<Screen9> {
		                __safeDI_screen9Builder(id: $0)
		            }
		            return Screen4(id: id, viewModel: viewModel, screen8Builder: screen8Builder, screen9Builder: screen9Builder)
		        }
		        func __safeDI_viewModel_(id: Int) -> ViewModel4 {
		            let repository = Repository4(database: database, network: network)
		            return ViewModel4(id: id, repository: repository)
		        }
		        func __safeDI_screen8Builder(id: Int) -> Screen8 {
		            let viewModel: ViewModel8 = __safeDI_viewModel__(id: id)
		            let screen12Builder = Instantiator<Screen12> {
		                __safeDI_screen12Builder(id: $0)
		            }
		            let screen13Builder = Instantiator<Screen13> {
		                __safeDI_screen13Builder(id: $0)
		            }
		            return Screen8(id: id, viewModel: viewModel, screen12Builder: screen12Builder, screen13Builder: screen13Builder)
		        }
		        func __safeDI_viewModel__(id: Int) -> ViewModel8 {
		            let repository = Repository8(database: database, network: network)
		            return ViewModel8(id: id, repository: repository)
		        }
		        func __safeDI_screen12Builder(id: Int) -> Screen12 {
		            let viewModel: ViewModel12 = __safeDI_viewModel___(id: id)
		            let avatar: Avatar = __safeDI_avatar()
		            let screen16Builder = Instantiator<Screen16> {
		                __safeDI_screen16Builder(id: $0)
		            }
		            let screen17Builder = Instantiator<Screen17> {
		                __safeDI_screen17Builder(id: $0)
		            }
		            return Screen12(id: id, viewModel: viewModel, avatar: avatar, screen16Builder: screen16Builder, screen17Builder: screen17Builder)
		        }
		        func __safeDI_viewModel___(id: Int) -> ViewModel12 {
		            let repository = Repository12(database: database, network: network)
		            return ViewModel12(id: id, repository: repository)
		        }
		        func __safeDI_screen16Builder(id: Int) -> Screen16 {
		            let viewModel: ViewModel16 = __safeDI_viewModel____(id: id)
		            let screen20Builder = Instantiator<Screen20> {
		                __safeDI_screen20Builder(id: $0)
		            }
		            let screen21Builder = Instantiator<Screen21> {
		                __safeDI_screen21Builder(id: $0)
		            }
		            return Screen16(id: id, viewModel: viewModel, screen20Builder: screen20Builder, screen21Builder: screen21Builder)
		        }
		        func __safeDI_viewModel____(id: Int) -> ViewModel16 {
		            let repository = Repository16(database: database, network: network)
		            return ViewModel16(id: id, repository: repository)
		        }
		        func __safeDI_screen20Builder(id: Int) -> Screen20 {
		            let viewModel: ViewModel20 = __safeDI_viewModel_____(id: id)
		            let screen24Builder = Instantiator<Screen24> {
		                __safeDI_screen24Builder(id: $0)
		            }
		            let screen25Builder = Instantiator<Screen25> {
		                __safeDI_screen25Builder(id: $0)
		            }
		            return Screen20(id: id, viewModel: viewModel, screen24Builder: screen24Builder, screen25Builder: screen25Builder)
		        }
		        func __safeDI_viewModel_____(id: Int) -> ViewModel20 {
		            let repository = Repository20(database: database, network: network)
		            return ViewModel20(id: id, repository: repository)
		        }
		        func __safeDI_screen24Builder(id: Int) -> Screen24 {
		            let viewModel: ViewModel24 = __safeDI_viewModel______(id: id)
		            let avatar: Avatar = __safeDI_avatar()
		            let screen28Builder = Instantiator<Screen28> {
		                __safeDI_screen28Builder(id: $0)
		            }
		            let screen29Builder = Instantiator<Screen29> {
		                __safeDI_screen29Builder(id: $0)
		            }
		            return Screen24(id: id, viewModel: viewModel, avatar: avatar, screen28Builder: screen28Builder, screen29Builder: screen29Builder)
		        }
		        func __safeDI_viewModel______(id: Int) -> ViewModel24 {
		            let repository = Repository24(database: database, network: network)
		            return ViewModel24(id: id, repository: repository)
		        }
		        func __safeDI_screen28Builder(id: Int) -> Screen28 {
		            let viewModel: ViewModel28 = __safeDI_viewModel_______(id: id)
		            let screen32Builder = Instantiator<Screen32> {
		                __safeDI_screen32Builder(id: $0)
		            }
		            let screen33Builder = Instantiator<Screen33> {
		                __safeDI_screen33Builder(id: $0)
		            }
		            return Screen28(id: id, viewModel: viewModel, screen32Builder: screen32Builder, screen33Builder: screen33Builder)
		        }
		        func __safeDI_viewModel_______(id: Int) -> ViewModel28 {
		            let repository = Repository28(database: database, network: network)
		            return ViewModel28(id: id, repository: repository)
		        }
		        func __safeDI_screen32Builder(id: Int) -> Screen32 {
		            let viewModel: ViewModel32 = __safeDI_viewModel________(id: id)
		            let screen36Builder = Instantiator<Screen36> {
		                __safeDI_screen36Builder(id: $0)
		            }
		            let screen37Builder = Instantiator<Screen37> {
		                __safeDI_screen37Builder(id: $0)
		            }
		            return Screen32(id: id, viewModel: viewModel, screen36Builder: screen36Builder, screen37Builder: screen37Builder)
		        }
		        func __safeDI_viewModel________(id: Int) -> ViewModel32 {
		            let repository = Repository32(database: database, network: network)
		            return ViewModel32(id: id, repository: repository)
		        }
		        func __safeDI_screen36Builder(id: Int) -> Screen36 {
		            let viewModel: ViewModel36 = __safeDI_viewModel_________(id: id)
		            let avatar: Avatar = __safeDI_avatar()
		            return Screen36(id: id, viewModel: viewModel, avatar: avatar)
		        }
		        func __safeDI_viewModel_________(id: Int) -> ViewModel36 {
		            let repository = Repository36(database: database, network: network)
		            return ViewModel36(id: id, repository: repository)
		        }
		        func __safeDI_screen37Builder(id: Int) -> Screen37 {
		            let viewModel: ViewModel37 = __safeDI_viewModel__________(id: id)
		            return Screen37(id: id, viewModel: viewModel)
		        }
		        func __safeDI_viewModel__________(id: Int) -> ViewModel37 {
		            let repository = Repository37(database: database, network: network)
		            return ViewModel37(id: id, repository: repository)
		        }
		        func __safeDI_screen33Builder(id: Int) -> Screen33 {
		            let viewModel: ViewModel33 = __safeDI_viewModel___________(id: id)
		            let avatar: Avatar = __safeDI_avatar()
		            let screen37Builder = Instantiator<Screen37> {
		                __safeDI_screen37Builder(id: $0)
		            }
		            let screen38Builder = Instantiator<Screen38> {
		                __safeDI_screen38Builder(id: $0)
		            }
		            let screen39Builder = Instantiator<Screen39> {
		                __safeDI_screen39Builder(id: $0)
		            }
		            return Screen33(id: id, viewModel: viewModel, avatar: avatar, screen37Builder: screen37Builder, screen38Builder: screen38Builder, screen39Builder: screen39Builder)
		        }
		        func __safeDI_viewModel___________(id: Int) -> ViewModel33 {
		            let repository = Repository33(database: database, network: network)
		            return ViewModel33(id: id, repository: repository)
		        }
		        func __safeDI_screen38Builder(id: Int) -> Screen38 {
		            let viewModel: ViewModel38 = __safeDI_viewModel____________(id: id)
		            return Screen38(id: id, viewModel: viewModel)
		        }
		        func __safeDI_viewModel____________(id: Int) -> ViewModel38 {
		            let repository = Repository38(database: database, network: network)
		            return ViewModel38(id: id, repository: repository)
		        }
		        func __safeDI_screen39Builder(id: Int) -> Screen39 {
		            let viewModel: ViewModel39 = __safeDI_viewModel_____________(id: id)
		            let avatar: Avatar = __safeDI_avatar()
		            return Screen39(id: id, viewModel: viewModel, avatar: avatar)
		        }
		        func __safeDI_viewModel_____________(id: Int) -> ViewModel39 {
		            let repository = Repository39(database: database, network: network)
		            return ViewModel39(id: id, repository: repository)
		        }
		        func __safeDI_screen29Builder(id: Int) -> Screen29 {
		            let viewModel: ViewModel29 = __safeDI_viewModel______________(id: id)
		            let screen33Builder = Instantiator<Screen33> {
		                __safeDI_screen33Builder(id: $0)
		            }
		            let screen34Builder = Instantiator<Screen34> {
		                __safeDI_screen34Builder(id: $0)
		            }
		            let screen35Builder = Instantiator<Screen35> {
		                __safeDI_screen35Builder(id: $0)
		            }
		            return Screen29(id: id, viewModel: viewModel, screen33Builder: screen33Builder, screen34Builder: screen34Builder, screen35Builder: screen35Builder)
		        }
		        func __safeDI_viewModel______________(id: Int) -> ViewModel29 {
		            let repository = Repository29(database: database, network: network)
		            return ViewModel29(id: id, repository: repository)
		        }
		        func __safeDI_screen34Builder(id: Int) -> Screen34 {
		            let viewModel: ViewModel34 = __safeDI_viewModel_______________(id: id)
		            let screen38Builder = Instantiator<Screen38> {
		                __safeDI_screen38Builder(id: $0)
		            }
		            let screen39Builder = Instantiator<Screen39> {
		                __safeDI_screen39Builder(id: $0)
		            }
		            return Screen34(id: id, viewModel: viewModel, screen38Builder: screen38Builder, screen39Builder: screen39Builder)
		        }
		        func __safeDI_viewModel_______________(id: Int) -> ViewModel34 {
		            let repository = Repository34(database: database, network: network)
		            return ViewModel34(id: id, repository: repository)
		        }
		        func __safeDI_screen35Builder(id: Int) -> Screen35 {
		            let viewModel: ViewModel35 = __safeDI_viewModel________________(id: id)
		            let screen36Builder = Instantiator<Screen36> {
		                __safeDI_screen36Builder(id: $0)
		            }
		            let screen37Builder = Instantiator<Screen37> {
		                __safeDI_screen37Builder(id: $0)
		            }
		            let screen39Builder = Instantiator<Screen39> {
		                __safeDI_screen39Builder(id: $0)
		            }
		            return Screen35(id: id, viewModel: viewModel, screen36Builder: screen36Builder, screen37Builder: screen37Builder, screen39Builder: screen39Builder)
		        }
		        func __safeDI_viewModel________________(id: Int) -> ViewModel35 {
		            let repository = Repository35(database: database, network: network)
		            return ViewModel35(id: id, repository: repository)
		        }
		        func __safeDI_screen25Builder(id: Int) -> Screen25 {
		            let viewModel: ViewModel25 = __safeDI_viewModel_________________(id: id)
		            let screen29Builder = Instantiator<Screen29> {
		                __safeDI_screen29Builder(id: $0)
		            }
		            let screen30Builder = Instantiator<Screen30> {
		                __safeDI_screen30Builder(id: $0)
		            }
		            let screen31Builder = Instantiator<Screen31> {
		                __safeDI_screen31Builder(id: $0)
		            }
		            return Screen25(id: id, viewModel: viewModel, screen29Builder: screen29Builder, screen30Builder: screen30Builder, screen31Builder: screen31Builder)
		        }
		        func __safeDI_viewModel_________________(id: Int) -> ViewModel25 {
		            let repository = Repository25(database: database, network: network)
		            return ViewModel25(id: id, repository: repository)
		        }
		        func __safeDI_screen30Builder(id: Int) -> Screen30 {
		            let viewModel: ViewModel30 = __safeDI_viewModel__________________(id: id)
		            let avatar: Avatar = __safeDI_avatar()
		            let screen34Builder = Instantiator<Screen34> {
		                __safeDI_screen34Builder(id: $0)
		            }
		            let screen35Builder = Instantiator<Screen35> {
		                __safeDI_screen35Builder(id: $0)
		            }
		            return Screen30(id: id, viewModel: viewModel, avatar: avatar, screen34Builder: screen34Builder, screen35Builder: screen35Builder)
		        }
		        func __safeDI_viewModel__________________(id: Int) -> ViewModel30 {
		            let repository = Repository30(database: database, network: network)
		            return ViewModel30(id: id, repository: repository)
		        }
		        func __safeDI_screen31Builder(id: Int) -> Screen31 {
		            let viewModel: ViewModel31 = __safeDI_viewModel___________________(id: id)
		            let screen32Builder = Instantiator<Screen32> {
		                __safeDI_screen32Builder(id: $0)
		            }
		            let screen33Builder = Instantiator<Screen33> {
		                __safeDI_screen33Builder(id: $0)
		            }
		            let screen35Builder = Instantiator<Screen35> {
		                __safeDI_screen35Builder(id: $0)
		            }
		            return Screen31(id: id, viewModel: viewModel, screen32Builder: screen32Builder, screen33Builder: screen33Builder, screen35Builder: screen35Builder)
		        }
		        func __safeDI_viewModel___________________(id: Int) -> ViewModel31 {
		            let repository = Repository31(database: database, network: network)
		            return ViewModel31(id: id, repository: repository)
		        }
		        func __safeDI_screen21Builder(id: Int) -> Screen21 {
		            let viewModel: ViewModel21 = __safeDI_viewModel____________________(id: id)
		            let avatar: Avatar = __safeDI_avatar()
		            let screen25Builder = Instantiator<Screen25> {
		                __safeDI_screen25Builder(id: $0)
		            }
		            let screen26Builder = Instantiator<Screen26> {
		                __safeDI_screen26Builder(id: $0)
		            }
		            let screen27Builder = Instantiator<Screen27> {
		                __safeDI_screen27Builder(id: $0)
		            }
		            return Screen21(id: id, viewModel: viewModel, avatar: avatar, screen25Builder: screen25Builder, screen26Builder: screen26Builder, screen27Builder: screen27Builder)
		        }
		        func __safeDI_viewModel____________________(id: Int) -> ViewModel21 {
		            let repository = Repository21(database: database, network: network)
		            return ViewModel21(id: id, repository: repository)
		        }
		        func __safeDI_screen26Builder(id: Int) -> Screen26 {
		            let viewModel: ViewModel26 = __safeDI_viewModel_____________________(id: id)
		            let screen30Builder = Instantiator<Screen30> {
		                __safeDI_screen30Builder(id: $0)
		            }
		            let screen31Builder = Instantiator<Screen31> {
		                __safeDI_screen31Builder(id: $0)
		            }
		            return Screen26(id: id, viewModel: viewModel, screen30Builder: screen30Builder, screen31Builder: screen31Builder)
		        }
		        func __safeDI_viewModel_____________________(id: Int) -> ViewModel26 {
		            let repository = Repository26(database: database, network: network)
		            return ViewModel26(id: id, repository: repository)
		        }
		        func __safeDI_screen27Builder(id: Int) -> Screen27 {
		            let viewModel: ViewModel27 = __safeDI_viewModel______________________(id: id)
		            let avatar: Avatar = __safeDI_avatar()
		            let screen28Builder = Instantiator<Screen28> {
		                __safeDI_screen28Builder(id: $0)
		            }
		            let screen29Builder = Instantiator<Screen29> {
		                __safeDI_screen29Builder(id: $0)
		            }
		            let screen31Builder = Instantiator<Screen31> {
		                __safeDI_screen31Builder(id: $0)
		            }
		            return Screen27(id: id, viewModel: viewModel, avatar: avatar, screen28Builder: screen28Builder, screen29Builder: screen29Builder, screen31Builder: screen31Builder)
		        }
		        func __safeDI_viewModel______________________(id: Int) -> ViewModel27 {
		            let repository = Repository27(database: database, network: network)
		            return ViewModel27(id: id, repository: repository)
		        }
		        func __safeDI_screen17Builder(id: Int) -> Screen17 {
		            let viewModel: ViewModel17 = __safeDI_viewModel_______________________(id: id)
		            let screen21Builder = Instantiator<Screen21> {
		                __safeDI_screen21Builder(id: $0)
		            }
		            let screen22Builder = Instantiator<Screen22> {
		                __safeDI_screen22Builder(id: $0)
		            }
		            let screen23Builder = Instantiator<Screen23> {
		                __safeDI_screen23Builder(id: $0)
		            }
		            return Screen17(id: id, viewModel: viewModel, screen21Builder: screen21Builder, screen22Builder: screen22Builder, screen23Builder: screen23Builder)
		        }
		        func __safeDI_viewModel_______________________(id: Int) -> ViewModel17 {
		            let repository = Repository17(database: database, network: network)
		            return ViewModel17(id: id, repository: repository)
		        }
		        func __safeDI_screen22Builder(id: Int) -> Screen22 {
		            let viewModel: ViewModel22 = __safeDI_viewModel________________________(id: id)
		            let screen26Builder = Instantiator<Screen26> {
		                __safeDI_screen26Builder(id: $0)
		            }
		            let screen27Builder = Instantiator<Screen27> {
		                __safeDI_screen27Builder(id: $0)
		            }
		            return Screen22(id: id, viewModel: viewModel, screen26Builder: screen26Builder, screen27Builder: screen27Builder)
		        }
		        func __safeDI_viewModel________________________(id: Int) -> ViewModel22 {
		            let repository = Repository22(database: database, network: network)
		            return ViewModel22(id: id, repository: repository)
		        }
		        func __safeDI_screen23Builder(id: Int) -> Screen23 {
		            let viewModel: ViewModel23 = __safeDI_viewModel_________________________(id: id)
		            let screen24Builder = Instantiator<Screen24> {
		                __safeDI_screen24Builder(id: $0)
		            }
		            let screen25Builder = Instantiator<Screen25> {
		                __safeDI_screen25Builder(id: $0)
		            }
		            let screen27Builder = Instantiator<Screen27> {
		                __safeDI_screen27Builder(id: $0)
		            }
		            return Screen23(id: id, viewModel: viewModel, screen24Builder: screen24Builder, screen25Builder: screen25Builder, screen27Builder: screen27Builder)
		        }
		        func __safeDI_viewModel_________________________(id: Int) -> ViewModel23 {
		            let repository = Repository23(database: database, network: network)
		            return ViewModel23(id: id, repository: repository)
		        }
		        func __safeDI_screen13Builder(id: Int) -> Screen13 {
		            let viewModel: ViewModel13 = __safeDI_viewModel__________________________(id: id)
		            let screen17Builder = Instantiator<Screen17> {
		                __safeDI_screen17Builder(id: $0)
		            }
		            let screen18Builder = Instantiator<Screen18> {
		                __safeDI_screen18Builder(id: $0)
		            }
		            let screen19Builder = Instantiator<Screen19> {
		                __safeDI_screen19Builder(id: $0)
		            }
		            return Screen13(id: id, viewModel: viewModel, screen17Builder: screen17Builder, screen18Builder: screen18Builder, screen19Builder: screen19Builder)
		        }
		        func __safeDI_viewModel__________________________(id: Int) -> ViewModel13 {
		            let repository = Repository13(database: database, network: network)
		            return ViewModel13(id: id, repository: repository)
		        }
		        func __safeDI_screen18Builder(id: Int) -> Screen18 {
		            let viewModel: ViewModel18 = __safeDI_viewModel___________________________(id: id)
		            let avatar: Avatar = __safeDI_avatar()
		            let screen22Builder = Instantiator<Screen22> {
		                __safeDI_screen22Builder(id: $0)
		            }
		            let screen23Builder = Instantiator<Screen23> {
		                __safeDI_screen23Builder(id: $0)
		            }
		            return Screen18(id: id, viewModel: viewModel, avatar: avatar, screen22Builder: screen22Builder, screen23Builder: screen23Builder)
		        }
		        func __safeDI_viewModel___________________________(id: Int) -> ViewModel18 {
		            let repository = Repository18(database: database, network: network)
		            return ViewModel18(id: id, repository: repository)
		        }
		        func __safeDI_screen19Builder(id: Int) -> Screen19 {
		            let viewModel: ViewModel19 = __safeDI_viewModel____________________________(id: id)
		            let screen20Builder = Instantiator<Screen20> {
		                __safeDI_screen20Builder(id: $0)
		            }
		            let screen21Builder = Instantiator<Screen21> {
		                __safeDI_screen21Builder(id: $0)
		            }
		            let screen23Builder = Instantiator<Screen23> {
		                __safeDI_screen23Builder(id: $0)
		            }
		            return Screen19(id: id, viewModel: viewModel, screen20Builder: screen20Builder, screen21Builder: screen21Builder, screen23Builder: screen23Builder)
		        }
		        func __safeDI_viewModel____________________________(id: Int) -> ViewModel19 {
		            let repository = Repository19(database: database, network: network)
		            return ViewModel19(id: id, repository: repository)
		        }
		        func __safeDI_screen9Builder(id: Int) -> Screen9 {
		            let viewModel: ViewModel9 = __safeDI_viewModel_____________________________(id: id)
		            let avatar: Avatar = __safeDI_avatar()
		            let screen13Builder = Instantiator<Screen13> {
		                __safeDI_screen13Builder(id: $0)
		            }
		            let screen14Builder = Instantiator<Screen14> {
		                __safeDI_screen14Builder(id: $0)
		            }
		            let screen15Builder = Instantiator<Screen15> {
		                __safeDI_screen15Builder(id: $0)
		            }
		            return Screen9(id: id, viewModel: viewModel, avatar: avatar, screen13Builder: screen13Builder, screen14Builder: screen14Builder, screen15Builder: screen15Builder)
		        }
		        func __safeDI_viewModel_____________________________(id: Int) -> ViewModel9 {
		            let repository = Repository9(database: database, network: network)
		            return ViewModel9(id: id, repository: repository)
		        }
		        func __safeDI_screen14Builder(id: Int) -> Screen14 {
		            let viewModel: ViewModel14 = __safeDI_viewModel______________________________(id: id)
		            let screen18Builder = Instantiator<Screen18> {
		                __safeDI_screen18Builder(id: $0)
		            }
		            let screen19Builder = Instantiator<Screen19> {
		                __safeDI_screen19Builder(id: $0)
		            }
		            return Screen14(id: id, viewModel: viewModel, screen18Builder: screen18Builder, screen19Builder: screen19Builder)
		        }
		        func __safeDI_viewModel______________________________(id: Int) -> ViewModel14 {
		            let repository = Repository14(database: database, network: network)
		            return ViewModel14(id: id, repository: repository)
		        }
		        func __safeDI_screen15Builder(id: Int) -> Screen15 {
		            let viewModel: ViewModel15 = __safeDI_viewModel_______________________________(id: id)
		            let avatar: Avatar = __safeDI_avatar()
		            let screen16Builder = Instantiator<Screen16> {
		                __safeDI_screen16Builder(id: $0)
		            }
		            let screen17Builder = Instantiator<Screen17> {
		                __safeDI_screen17Builder(id: $0)
		            }
		            let screen19Builder = Instantiator<Screen19> {
		                __safeDI_screen19Builder(id: $0)
		            }
		            return Screen15(id: id, viewModel: viewModel, avatar: avatar, screen16Builder: screen16Builder, screen17Builder: screen17Builder, screen19Builder: screen19Builder)
		        }
		        func __safeDI_viewModel_______________________________(id: Int) -> ViewModel15 {
		            let repository = Repository15(database: database, network: network)
		            return ViewModel15(id: id, repository: repository)
		        }
		        func __safeDI_screen5Builder(id: Int) -> Screen5 {
		            let viewModel: ViewModel5 = __safeDI_viewModel________________________________(id: id)
		            let screen9Builder = Instantiator<Screen9> {
		                __safeDI_screen9Builder(id: $0)
		            }
		            let screen10Builder = Instantiator<Screen10> {
		                __safeDI_screen10Builder(id: $0)
		            }
		            let screen11Builder = Instantiator<Screen11> {
		                __safeDI_screen11Builder(id: $0)
		            }
		            return Screen5(id: id, viewModel: viewModel, screen9Builder: screen9Builder, screen10Builder: screen10Builder, screen11Builder: screen11Builder)
		        }
		        func __safeDI_viewModel________________________________(id: Int) -> ViewModel5 {
		            let repository = Repository5(database: database, network: network)
		            return ViewModel5(id: id, repository: repository)
		        }
		        func __safeDI_screen10Builder(id: Int) -> Screen10 {
		            let viewModel: ViewModel10 = __safeDI_viewModel_________________________________(id: id)
		            let screen14Builder = Instantiator<Screen14> {
		                __safeDI_screen14Builder(id: $0)
		            }
		            let screen15Builder = Instantiator<Screen15> {
		                __safeDI_screen15Builder(id: $0)
		            }
		            return Screen10(id: id, viewModel: viewModel, screen14Builder: screen14Builder, screen15Builder: screen15Builder)
		        }
		        func __safeDI_viewModel_________________________________(id: Int) -> ViewModel10 {
		            let repository = Repository10(database: database, network: network)
		            return ViewModel10(id: id, repository: repository)
		        }
		        func __safeDI_screen11Builder(id: Int) -> Screen11 {
		            let viewModel: ViewModel11 = __safeDI_viewModel__________________________________(id: id)
		            let screen12Builder = Instantiator<Screen12> {
		                __safeDI_screen12Builder(id: $0)
		            }
		            let screen13Builder = Instantiator<Screen13> {
		                __safeDI_screen13Builder(id: $0)
		            }
		            let screen15Builder = Instantiator<Screen15> {
		                __safeDI_screen15Builder(id: $0)
		            }
		            return Screen11(id: id, viewModel: viewModel, screen12Builder: screen12Builder, screen13Builder: screen13Builder, screen15Builder: screen15Builder)
		        }
		        func __safeDI_viewModel__________________________________(id: Int) -> ViewModel11 {
		            let repository = Repository11(database: database, network: network)
		            return ViewModel11(id: id, repository: repository)
		        }
		        func __safeDI_screen0Builder(id: Int) -> Screen0 {
		            let viewModel: ViewModel0 = __safeDI_viewModel(id: id)
		            let avatar: Avatar = __safeDI_avatar()
		            let screen4Builder = Instantiator<Screen4> {
		                __safeDI_screen4Builder(id: $0)
		            }
		            let screen5Builder = Instantiator<Screen5> {
		                __safeDI_screen5Builder(id: $0)
		            }
		            return Screen0(id: id, viewModel: viewModel, avatar: avatar, screen4Builder: screen4Builder, screen5Builder: screen5Builder)
		        }
		        let screen0Builder = Instantiator<Screen0> {
		            __safeDI_screen0Builder(id: $0)
		        }
		        func __safeDI_viewModel___________________________________(id: Int) -> ViewModel1 {
		            let repository = Repository1(database: database, network: network)
		            return ViewModel1(id: id, repository: repository)
		        }
		        func __safeDI_screen6Builder(id: Int) -> Screen6 {
		            let viewModel: ViewModel6 = __safeDI_viewModel____________________________________(id: id)
		            let avatar: Avatar = __safeDI_avatar()
		            let screen10Builder = Instantiator<Screen10> {
		                __safeDI_screen10Builder(id: $0)
		            }
		            let screen11Builder = Instantiator<Screen11> {
		                __safeDI_screen11Builder(id: $0)
		            }
		            return Screen6(id: id, viewModel: viewModel, avatar: avatar, screen10Builder: screen10Builder, screen11Builder: screen11Builder)
		        }
		        func __safeDI_viewModel____________________________________(id: Int) -> ViewModel6 {
		            let repository = Repository6(database: database, network: network)
		            return ViewModel6(id: id, repository: repository)
		        }
		        func __safeDI_screen7Builder(id: Int) -> Screen7 {
		            let viewModel: ViewModel7 = __safeDI_viewModel_____________________________________(id: id)
		            let screen8Builder = Instantiator<Screen8> {
		                __safeDI_screen8Builder(id: $0)
		            }
		            let screen9Builder = Instantiator<Screen9> {
		                __safeDI_screen9Builder(id: $0)
		            }
		            let screen11Builder = Instantiator<Screen11> {
		                __safeDI_screen11Builder(id: $0)
		            }
		            return Screen7(id: id, viewModel: viewModel, screen8Builder: screen8Builder, screen9Builder: screen9Builder, screen11Builder: screen11Builder)
		        }
		        func __safeDI_viewModel_____________________________________(id: Int) -> ViewModel7 {
		            let repository = Repository7(database: database, network: network)
		            return ViewModel7(id: id, repository: repository)
		        }
		        func __safeDI_screen1Builder(id: Int) -> Screen1 {
		            let viewModel: ViewModel1 = __safeDI_viewModel___________________________________(id: id)
		            let screen5Builder = Instantiator<Screen5> {
		                __safeDI_screen5Builder(id: $0)
		            }
		            let screen6Builder = Instantiator<Screen6> {
		                __safeDI_screen6Builder(id: $0)
		            }
		            let screen7Builder = Instantiator<Screen7> {
		                __safeDI_screen7Builder(id: $0)
		            }
		            return Screen1(id: id, viewModel: viewModel, screen5Builder: screen5Builder, screen6Builder: screen6Builder, screen7Builder: screen7Builder)
		        }
		        let screen1Builder = Instantiator<Screen1> {
		            __safeDI_screen1Builder(id: $0)
		        }
		        func __safeDI_viewModel______________________________________(id: Int) -> ViewModel2 {
		            let repository = Repository2(database: database, network: network)
		            return ViewModel2(id: id, repository: repository)
		        }
		        func __safeDI_screen2Builder(id: Int) -> Screen2 {
		            let viewModel: ViewModel2 = __safeDI_viewModel______________________________________(id: id)
		            let screen6Builder = Instantiator<Screen6> {
		                __safeDI_screen6Builder(id: $0)
		            }
		            let screen7Builder = Instantiator<Screen7> {
		                __safeDI_screen7Builder(id: $0)
		            }
		            return Screen2(id: id, viewModel: viewModel, screen6Builder: screen6Builder, screen7Builder: screen7Builder)
		        }
		        let screen2Builder = Instantiator<Screen2> {
		            __safeDI_screen2Builder(id: $0)
		        }
		        func __safeDI_viewModel_______________________________________(id: Int) -> ViewModel3 {
		            let repository = Repository3(database: database, network: network)
		            return ViewModel3(id: id, repository: repository)
		        }
		        func __safeDI_screen3Builder(id: Int) -> Screen3 {
		            let viewModel: ViewModel3 = __safeDI_viewModel_______________________________________(id: id)
		            let avatar: Avatar = __safeDI_avatar()
		            let screen4Builder = Instantiator<Screen4> {
		                __safeDI_screen4Builder(id: $0)
		            }
		            let screen5Builder = Instantiator<Screen5> {
		                __safeDI_screen5Builder(id: $0)
		            }
		            let screen7Builder = Instantiator<Screen7> {
		                __safeDI_screen7Builder(id: $0)
		            }
		            return Screen3(id: id, viewModel: viewModel, avatar: avatar, screen4Builder: screen4Builder, screen5Builder: screen5Builder, screen7Builder: screen7Builder)
		        }
		        let screen3Builder = Instantiator<Screen3> {
		            __safeDI_screen3Builder(id: $0)
		        }
		        self.init(network: network, database: database, imageCache: imageCache, screen0Builder: screen0Builder, screen1Builder: screen1Builder, screen2Builder: screen2Builder, screen3Builder: screen3Builder)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesARecordPerNode_whenTheTreeReachesEachNodeOnExponentiallyManyPaths() async throws {
		// Soundness rule 5: each layer builds the next twice, so a tree would have a place per path (16 and 256), and node
		// records have one record per node.
		var counts = [Int]()
		for layerCount in [4, 8] {
			var types = [seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let session: Session", "@Instantiated let layer: Layer1"])]
			for layer in 1...layerCount {
				let declarations = layer == layerCount
					? ["@Received let session: Session"]
					: ["@Received let session: Session", "@Instantiated let first: Layer\(layer + 1)", "@Instantiated let second: Layer\(layer + 1)"]
				types.append(seamFixtureType(named: "Layer\(layer)", isFinalClass: true, declarations: declarations))
			}
			types.append(seamFixtureType(named: "Session", isFinalClass: true, declarations: []))
			let (_, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { [types] filesToDelete in
				try await executeSafeDIToolTest(swiftFileContent: types, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: true)
			}
			counts += reports.map(\.recordCount)
		}
		#expect(counts == [8, 16])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_declaresOneFunctionPerBuilderOfOneLabel_whenSharedPlacesInTwoScopesDeclareIt() async throws {
		// `Detail`'s `itemBuilder` is one node, reached from `first` and `second`, while `Root` declares an `itemBuilder` of
		// its own: the allocator meets the label from three scopes, two of them parents of one shared place, and declares one
		// function for the label, which `Detail`'s function and the root both call.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let itemBuilder: Instantiator<Item>", "@Instantiated let first: First", "@Instantiated let second: Second"]),
				seamFixtureType(named: "First", isFinalClass: true, declarations: ["@Instantiated let detail: Detail"]),
				seamFixtureType(named: "Second", isFinalClass: true, declarations: ["@Instantiated let detail: Detail"]),
				seamFixtureType(named: "Detail", isFinalClass: true, declarations: ["@Instantiated let itemBuilder: Instantiator<Item>"]),
				seamFixtureType(named: "Item", isFinalClass: true, declarations: []),
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_itemBuilder() -> Item {
			            Item()
			        }
			        let itemBuilder = Instantiator<Item>(__safeDI_itemBuilder)
			        func __safeDI_detail() -> Detail {
			            let itemBuilder = Instantiator<Item>(__safeDI_itemBuilder)
			            return Detail(itemBuilder: itemBuilder)
			        }
			        func __safeDI_first() -> First {
			            let detail: Detail = __safeDI_detail()
			            return First(detail: detail)
			        }
			        let first: First = __safeDI_first()
			        func __safeDI_second() -> Second {
			            let detail: Detail = __safeDI_detail()
			            return Second(detail: detail)
			        }
			        let second: Second = __safeDI_second()
			        self.init(itemBuilder: itemBuilder, first: first, second: second)
			    }
			}
			""",
		])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutASeamBuiltInlineAsTheTreeDoes_whenNoModuleGeneratesItsInitializer() async throws {
		// A seam in a directory a `#SafeDIConfiguration` adds is in no module's own files, so a tree that reaches it builds
		// it inline, ending its construction with the comment that says why: node records make it as a node built by its
		// initializer, with that comment.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					#SafeDIConfiguration(
					    additionalDirectoriesToInclude: ["$ADDITIONAL_DIRECTORY"]
					)
					""",
					"""
					@Instantiable(isRoot: true)
					public struct Root: Instantiable {
					    public init(session: Session, screen: Screen) {
					        self.session = session
					        self.screen = screen
					    }

					    @Instantiated let session: Session
					    @Instantiated let screen: Screen
					}
					""",
					"""
					@Instantiable
					public struct Session: Instantiable {
					    public init() {}
					}
					""",
				],
				additionalDirectorySwiftFileContent: [
					"""
					@Instantiable(generateDependencyTree: true)
					public struct Screen: Instantiable {
					    public init(detail: Detail) {
					        self.detail = detail
					    }

					    @Instantiated let detail: Detail
					}
					""",
					"""
					@Instantiable
					public struct Detail: Instantiable {
					    public init(session: Session) {
					        self.session = session
					    }

					    @Received let session: Session
					}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.dependencyTreeFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public init() {
			        let session = Session()
			        func __safeDI_screen() -> Screen {
			            let detail = Detail(session: session)
			            return Screen(detail: detail) // Built inline: SafeDI does not know which module declares `Screen`, so this tree cannot call the initializer SafeDI generates for it.
			        }
			        let screen: Screen = __safeDI_screen()
			        self.init(session: session, screen: screen)
			    }
			}
			""",
		])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutASeamCallAsTheTreeDoes_whenTheCallPassesNoBuilder() async throws {
		// `App`'s `Root` reaches `Feature`'s seam `Screen`, which it calls through the initializer SafeDI generates for it,
		// after the guard line: node records make the call's record, guard line included, and the root is laid out from them
		// as the tree writes it.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolMultiModuleTest(
				modules: [
					ModuleFixture(name: "Feature", packageName: "App", swiftFileContent: [
						"""
						@Instantiable
						public struct Session: Instantiable {
						    public init() {}
						}
						""",
						"""
						@Instantiable(generateDependencyTree: true)
						public struct Screen: Instantiable {
						    public init(detail: Detail) {
						        self.detail = detail
						    }

						    @Instantiated let detail: Detail
						}
						""",
						"""
						@Instantiable
						public struct Detail: Instantiable {
						    public init(session: Session) {
						        self.session = session
						    }

						    @Received let session: Session
						}
						""",
					], dependencies: []),
					ModuleFixture(name: "App", packageName: "App", swiftFileContent: [
						"""
						import Feature

						@Instantiable(isRoot: true)
						public struct Root: Instantiable {
						    public init(session: Session, screen: Screen) {
						        self.session = session
						        self.screen = screen
						    }

						    @Instantiated let session: Session
						    @Instantiated let screen: Screen
						}
						""",
					], dependencies: ["Feature"]),
				],
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        let session = Session()
		        func __safeDI_screen() -> Screen {
		            _ = Screen.__safeDI_Screen_1E2B55CC1D77755A.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Screen(__safeDI_session: session)
		        }
		        let screen: Screen = __safeDI_screen()
		        self.init(session: session, screen: screen)
		    }
		}
		"""])
		// `Screen`'s own tree reads its deferred parameter through its memo, which a record reads from its variant's key,
		// seeded from the seam's parameters, so both roots are laid out.
		#expect(reports.map(\.root) == ["Screen", "Root"])
		#expect(reports.map(\.refusal) == [nil, nil])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true, true])
		#expect(reports.map(\.recordCount) == [1, 2])
		#expect(reports.flatMap(\.differences) == [])
	}

	/// A seam call held in each form of SafeDI's wrappers: the declaration `Root` makes of it, and the lines the tree writes
	/// for it.
	struct WrappedSeamCall: Sendable, CustomTestStringConvertible {
		let declaration: String
		let lines: String

		var testDescription: String {
			declaration
		}

		static let all = [
			WrappedSeamCall(declaration: "@Instantiated let screen: Instantiator<Screen>", lines: """
			        func __safeDI_screen() -> Screen {
			            GUARD
			            return Screen(__safeDI_session: session)
			        }
			        let screen = Instantiator<Screen>(__safeDI_screen)
			"""),
			WrappedSeamCall(declaration: "@Instantiated let screen: SendableInstantiator<Screen>", lines: """
			        @Sendable nonisolated func __safeDI_screen() -> Screen {
			            GUARD
			            return Screen(__safeDI_session: session)
			        }
			        let screen = SendableInstantiator<Screen>(__safeDI_screen)
			"""),
			WrappedSeamCall(declaration: #"@Instantiated(fulfilledByType: "Screen", erasedToConcreteExistential: true) let screen: ErasedInstantiator<Void, AnyScreen>"#, lines: """
			        func __safeDI_screen() -> Screen {
			            GUARD
			            return Screen(__safeDI_session: session)
			        }
			        let screen = ErasedInstantiator<Void, AnyScreen> {
			            AnyScreen(__safeDI_screen())
			        }
			"""),
			WrappedSeamCall(declaration: #"@Instantiated(fulfilledByType: "Screen", erasedToConcreteExistential: true) let screen: SendableErasedInstantiator<Void, AnyScreen>"#, lines: """
			        @Sendable nonisolated func __safeDI_screen() -> Screen {
			            GUARD
			            return Screen(__safeDI_session: session)
			        }
			        let screen = SendableErasedInstantiator<Void, AnyScreen> {
			            AnyScreen(__safeDI_screen())
			        }
			"""),
			WrappedSeamCall(declaration: "@Instantiated let screen: LazilyInstantiated<Screen>", lines: """
			        func __safeDI_screen() -> Screen {
			            GUARD
			            return Screen(__safeDI_session: session)
			        }
			        let screen = LazilyInstantiated<Screen>(__safeDI_screen)
			"""),
			WrappedSeamCall(declaration: "@Instantiated let screen: SendableLazilyInstantiated<Screen>", lines: """
			        @Sendable nonisolated func __safeDI_screen() -> Screen {
			            GUARD
			            return Screen(__safeDI_session: session)
			        }
			        let screen = SendableLazilyInstantiated<Screen>(__safeDI_screen)
			"""),
		]
	}

	@Test(arguments: WrappedSeamCall.all)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutASeamCallAsTheTreeDoes_whenAWrapperHoldsTheCall(wrappedCall: WrappedSeamCall) async throws {
		// `Root` holds its call of `Feature`'s seam `Screen` in a wrapper: node records bind the wrapper of the call's
		// function, its guard line first, as the tree binds a built place of the wrapper's form.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolMultiModuleTest(
				modules: [
					ModuleFixture(name: "Feature", packageName: "App", swiftFileContent: [
						"""
						@Instantiable
						public struct Session: Instantiable, Sendable {
						    public init() {}
						}
						""",
						"""
						public protocol ScreenType: Sendable {}

						public struct AnyScreen: Sendable {
						    public init(_ screen: some ScreenType) {}
						}

						@Instantiable(generateDependencyTree: true)
						public struct Screen: Instantiable, ScreenType, Sendable {
						    public init(detail: Detail) {
						        self.detail = detail
						    }

						    @Instantiated let detail: Detail
						}
						""",
						"""
						@Instantiable
						public struct Detail: Instantiable, Sendable {
						    public init(session: Session) {
						        self.session = session
						    }

						    @Received let session: Session
						}
						""",
					], dependencies: []),
					ModuleFixture(name: "App", packageName: "App", swiftFileContent: [
						"""
						import Feature

						@Instantiable(isRoot: true)
						public struct Root: Instantiable {
						    public init(session: Session, screen: \(wrappedCall.declaration.components(separatedBy: ": ").last ?? "")) {
						        self.session = session
						        self.screen = screen
						    }

						    @Instantiated let session: Session
						    \(wrappedCall.declaration)
						}
						""",
					], dependencies: ["Feature"]),
				],
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        let session = Session()
		\(wrappedCall.lines.replacingOccurrences(of: "GUARD", with: "_ = Screen.__safeDI_Screen_1E2B55CC1D77755A.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes."))
		        self.init(session: session, screen: screen)
		    }
		}
		"""])
		// A seam's root's keys are seeded from its parameters, so `Screen`'s world, which reads its deferred parameter's
		// instance, is laid out from node records too.
		#expect(reports.map(\.root) == ["Screen", "Root"])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true, true])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_makesTheRecordOfASeamCallAsTheTreeDoes_whenTheCallPassesABuilderUp() async throws {
		// `Middle`'s seam `Home` calls `Feature`'s seam `Screen`, whose hole `api` nothing `Middle` declares fulfills: the call
		// passes up the member of `Home`'s own builder struct for its case, which node records read from `Home`'s signature,
		// as the tree records it beside its text.
		let (output, _) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolMultiModuleTest(
				modules: [
					ModuleFixture(name: "Feature", packageName: "App", swiftFileContent: [
						"""
						public protocol Api {}

						@Instantiable(generateDependencyTree: true)
						public struct Screen: Instantiable {
						    public init(api: any Api) {
						        self.api = api
						    }

						    @Instantiated let api: any Api
						}
						""",
					], dependencies: []),
					ModuleFixture(name: "Middle", packageName: "App", swiftFileContent: [
						"""
						import Feature

						@Instantiable(generateDependencyTree: true)
						public struct Home: Instantiable {
						    public init(screen: Screen) {
						        self.screen = screen
						    }

						    @Instantiated let screen: Screen
						}
						""",
					], dependencies: ["Feature"]),
				],
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.modules["Feature"]?.generatedFiles == ["Feature.swift": generatedFileHeader + """
		extension Screen {
		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
		        public let api: () -> __safeDI_Built

		        public init(api: @escaping () -> __safeDI_Built) {
		            self.api = api
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public init(__safeDI_apiBuilder: __safeDI_ApiCarrier<any Api>) {
		        let api: any Api = __safeDI_apiBuilder.api()
		        self.init(api: api)
		    }
		}

		extension Screen {
		    public enum __safeDI_Screen_AD974FF4533A0485 {}
		}
		"""])
		#expect(output.modules["Middle"]?.generatedFiles == ["Middle.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Home {
		    /// Only code SafeDI generates reads this type, and its shape can change in any release of SafeDI.
		    nonisolated public final class __safeDI_ApiCarrier<__safeDI_Built> {
		        public let screen: Screen.__safeDI_ApiCarrier<__safeDI_Built>

		        public init(screen: Screen.__safeDI_ApiCarrier<__safeDI_Built>) {
		            self.screen = screen
		        }
		    }

		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public init(__safeDI_apiBuilder: __safeDI_ApiCarrier<any Api>) {
		        @inline(never) func __safeDI_screen() -> Screen {
		            _ = Screen.__safeDI_Screen_AD974FF4533A0485.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Screen(__safeDI_apiBuilder: __safeDI_apiBuilder.screen)
		        }
		        let screen: Screen = __safeDI_screen()
		        self.init(screen: screen)
		    }
		}

		extension Home {
		    public enum __safeDI_Home_B4FCE6FD0A3D1EC5 {}
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutSeamCallOncePerPath_whenTwoPathsToOneNodePassUpTwoCases() async throws {
		// `Home` builds `Screen` beneath `Left` and beneath `Right`, one node with one variant, and each path passes up the
		// member of `Home`'s builder struct for its own case: the call is placed once for each path, with that path's read.
		let (_, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolMultiModuleTest(
				modules: [
					ModuleFixture(name: "Feature", packageName: "App", swiftFileContent: [
						"""
						public protocol Api {}

						@Instantiable(generateDependencyTree: true)
						public struct Screen: Instantiable {
						    public init(api: any Api) {
						        self.api = api
						    }

						    @Instantiated let api: any Api
						}
						""",
					], dependencies: []),
					ModuleFixture(name: "Middle", packageName: "App", swiftFileContent: [
						"""
						import Feature

						@Instantiable(generateDependencyTree: true)
						public struct Home: Instantiable {
						    public init(left: Left, right: Right) {
						        self.left = left
						        self.right = right
						    }

						    @Instantiated let left: Left
						    @Instantiated let right: Right
						}

						@Instantiable
						public struct Left: Instantiable {
						    public init(screen: Screen) {
						        self.screen = screen
						    }

						    @Instantiated let screen: Screen
						}

						@Instantiable
						public struct Right: Instantiable {
						    public init(screen: Screen) {
						        self.screen = screen
						    }

						    @Instantiated let screen: Screen
						}
						""",
					], dependencies: ["Feature"]),
				],
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(reports.map(\.root) == ["Screen", "Home"])
		#expect(reports.map(\.refusal) == [nil, nil])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutSeamCall_whenCallsCaseIsNestedInCaseOfTypeOnOnePathToIt() async throws {
		// `Home` builds `Screen` beneath `Left` alone: the call's case is nested in `Left`'s, whose payload `Left`'s record
		// binds before building `Screen`, and the call passes up the member that payload's struct returns.
		let (_, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolMultiModuleTest(
				modules: [
					ModuleFixture(name: "Feature", packageName: "App", swiftFileContent: [
						"""
						public protocol Api {}

						@Instantiable(generateDependencyTree: true)
						public struct Screen: Instantiable {
						    public init(api: any Api) {
						        self.api = api
						    }

						    @Instantiated let api: any Api
						}
						""",
					], dependencies: []),
					ModuleFixture(name: "Middle", packageName: "App", swiftFileContent: [
						"""
						import Feature

						@Instantiable(generateDependencyTree: true)
						public struct Home: Instantiable {
						    public init(left: Left) {
						        self.left = left
						    }

						    @Instantiated let left: Left
						}

						@Instantiable
						public struct Left: Instantiable {
						    public init(screen: Screen) {
						        self.screen = screen
						    }

						    @Instantiated let screen: Screen
						}
						""",
					], dependencies: ["Feature"]),
				],
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(reports.map(\.root) == ["Screen", "Home"])
		#expect(reports.map(\.refusal) == [nil, nil])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutSeamCallOncePerPath_whenCallsCaseIsNestedInCaseOfTypeTwoPathsReach() async throws {
		// `Home` builds `Mid` beneath `Left` and beneath `Right`, and `Mid` builds `Screen`: the call's case is nested in
		// `Mid`'s, whose payload each path binds from its own case of `Home`'s builder struct, so `Mid` and the call are
		// placed once for each path, each binding and reading that path's payload.
		let (_, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolMultiModuleTest(
				modules: [
					ModuleFixture(name: "Feature", packageName: "App", swiftFileContent: [
						"""
						public protocol Api {}

						@Instantiable(generateDependencyTree: true)
						public struct Screen: Instantiable {
						    public init(api: any Api) {
						        self.api = api
						    }

						    @Instantiated let api: any Api
						}
						""",
					], dependencies: []),
					ModuleFixture(name: "Middle", packageName: "App", swiftFileContent: [
						"""
						import Feature

						@Instantiable(generateDependencyTree: true)
						public struct Home: Instantiable {
						    public init(left: Left, right: Right) {
						        self.left = left
						        self.right = right
						    }

						    @Instantiated let left: Left
						    @Instantiated let right: Right
						}

						@Instantiable
						public struct Left: Instantiable {
						    public init(mid: Mid) {
						        self.mid = mid
						    }

						    @Instantiated let mid: Mid
						}

						@Instantiable
						public struct Right: Instantiable {
						    public init(mid: Mid) {
						        self.mid = mid
						    }

						    @Instantiated let mid: Mid
						}

						@Instantiable
						public struct Mid: Instantiable {
						    public init(screen: Screen) {
						        self.screen = screen
						    }

						    @Instantiated let screen: Screen
						}
						""",
					], dependencies: ["Feature"]),
				],
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(reports.map(\.root) == ["Screen", "Home"])
		#expect(reports.map(\.refusal) == [nil, nil])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutSeamCall_whenCallsCaseIsNestedInCaseOfTypeOnCycle() async throws {
		// `W` builds `Screen` and `P`, which builds `W` again: the call that closes the cycle calls `W`'s function, whose
		// call of `Screen` every level of the cycle shares, and the tree hands each level's call the same struct.
		let (_, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolMultiModuleTest(
				modules: [
					ModuleFixture(name: "Feature", packageName: "App", swiftFileContent: [
						"""
						public protocol Api {}

						@Instantiable(generateDependencyTree: true)
						public struct Screen: Instantiable {
						    public init(api: any Api) {
						        self.api = api
						    }

						    @Instantiated let api: any Api
						}
						""",
					], dependencies: []),
					ModuleFixture(name: "Middle", packageName: "App", swiftFileContent: [
						"""
						import Feature

						@Instantiable(generateDependencyTree: true)
						public struct Home: Instantiable {
						    public init(wBuilder: Instantiator<W>) {
						        self.wBuilder = wBuilder
						    }

						    @Instantiated let wBuilder: Instantiator<W>
						}

						@Instantiable
						public struct W: Instantiable {
						    public init(screen: Screen, pBuilder: Instantiator<P>) {
						        self.screen = screen
						        self.pBuilder = pBuilder
						    }

						    @Instantiated let screen: Screen
						    @Instantiated let pBuilder: Instantiator<P>
						}

						@Instantiable
						public struct P: Instantiable {
						    public init(wBuilder: Instantiator<W>) {
						        self.wBuilder = wBuilder
						    }

						    @Instantiated let wBuilder: Instantiator<W>
						}
						""",
					], dependencies: ["Feature"]),
				],
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(reports.map(\.root) == ["Screen", "Home"])
		#expect(reports.map(\.refusal) == [nil, nil])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutAnUnavailableDependencyAsTheTreeDoes_whenNoDeclarationFulfillsItsType() async throws {
		// Nothing fulfills `any Analytics`, so `Screen`'s property instantiated only if available is bound to `nil`, which node
		// records write as the tree does.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(isRoot: true) public final class Root: Instantiable {
					    @Instantiated let screen: Screen
					    public init(screen: Screen) { self.screen = screen }
					}
					""",
					"""
					@Instantiable public final class Screen: Instantiable {
					    @Instantiated(onlyIfAvailable: true) let analytics: (any Analytics)?
					    public init(analytics: (any Analytics)?) { self.analytics = analytics }
					}
					""",
					"""
					public protocol Analytics {}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.dependencyTreeFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_screen() -> Screen {
			            let analytics: (any Analytics)? = nil
			            return Screen(analytics: analytics)
			        }
			        let screen: Screen = __safeDI_screen()
			        self.init(screen: screen)
			    }
			}
			""",
		])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromNodeRecords_whenOneVariantsRenameReadsAValueUnderOneParentAndAWrapperUnderTheOther() async throws {
		// `Reader` renames `x`, which `ValueParent` declares as an `X` and `LazyParent` as a `LazilyInstantiated<X>`: one
		// rename keyed by the form that answers it, so it has a variant beneath each parent, and each variant's record binds
		// it as its own key says. Whichever parent the root builds first, the root is laid out from its records.
		var everyRefusal = [[String]]()
		for parents in [["lazyParent: LazyParent", "valueParent: ValueParent"], ["valueParent: ValueParent", "lazyParent: LazyParent"]] {
			let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
				try await executeSafeDIToolTest(swiftFileContent: Self.renameOfAValueAndAWrapper(parents: parents), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
			}
			// Each `Reader` reads `x` as its parent declares it: the wrapper's instance beneath `LazyParent`, the value beneath
			// `ValueParent`.
			let expectedCode = if parents.first == "lazyParent: LazyParent" {
				"""
				// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
				// Any modifications made to this file will be overwritten on subsequent builds.
				// Please refrain from editing this file directly.

				extension Root {
				    public convenience init() {
				        func __safeDI_x() -> X {
				            X()
				        }
				        func __safeDI_readerBuilder(x: LazilyInstantiated<X>) -> Reader {
				            let renamed: X = x.instance // Declared as Reader.renamed
				            return Reader(renamed: renamed)
				        }
				        func __safeDI_lazyParent() -> LazyParent {
				            let x = LazilyInstantiated<X>(__safeDI_x)
				            let readerBuilder = Instantiator<Reader> {
				                __safeDI_readerBuilder(x: x)
				            }
				            return LazyParent(readerBuilder: readerBuilder, x: x)
				        }
				        let lazyParent: LazyParent = __safeDI_lazyParent()
				        func __safeDI_holder(x: X) -> Holder {
				            let reader: Reader = __safeDI_reader(x: x)
				            return Holder(reader: reader)
				        }
				        func __safeDI_reader(x: X) -> Reader {
				            let renamed: X = x // Declared as Reader.renamed
				            return Reader(renamed: renamed)
				        }
				        func __safeDI_valueParent() -> ValueParent {
				            let x = X()
				            let holder: Holder = __safeDI_holder(x: x)
				            return ValueParent(x: x, holder: holder)
				        }
				        let valueParent: ValueParent = __safeDI_valueParent()
				        self.init(lazyParent: lazyParent, valueParent: valueParent)
				    }
				}
				"""
			} else {
				"""
				// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
				// Any modifications made to this file will be overwritten on subsequent builds.
				// Please refrain from editing this file directly.

				extension Root {
				    public convenience init() {
				        func __safeDI_holder(x: X) -> Holder {
				            let reader: Reader = __safeDI_reader(x: x)
				            return Holder(reader: reader)
				        }
				        func __safeDI_reader(x: X) -> Reader {
				            let renamed: X = x // Declared as Reader.renamed
				            return Reader(renamed: renamed)
				        }
				        func __safeDI_valueParent() -> ValueParent {
				            let x = X()
				            let holder: Holder = __safeDI_holder(x: x)
				            return ValueParent(x: x, holder: holder)
				        }
				        let valueParent: ValueParent = __safeDI_valueParent()
				        func __safeDI_x() -> X {
				            X()
				        }
				        func __safeDI_readerBuilder(x: LazilyInstantiated<X>) -> Reader {
				            let renamed: X = x.instance // Declared as Reader.renamed
				            return Reader(renamed: renamed)
				        }
				        func __safeDI_lazyParent() -> LazyParent {
				            let x = LazilyInstantiated<X>(__safeDI_x)
				            let readerBuilder = Instantiator<Reader> {
				                __safeDI_readerBuilder(x: x)
				            }
				            return LazyParent(readerBuilder: readerBuilder, x: x)
				        }
				        let lazyParent: LazyParent = __safeDI_lazyParent()
				        self.init(valueParent: valueParent, lazyParent: lazyParent)
				    }
				}
				"""
			}
			#expect(output.dependencyTreeFiles == ["Root+SafeDI.swift": expectedCode])
			#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
			#expect(reports.flatMap(\.differences) == [])
			everyRefusal += reports.map(\.everyRefusal)
		}
		#expect(everyRefusal == [[], []])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromNodeRecords_whenOneVariantsRenameReadsAValueDeclaredUnderEachOfTwoParents() async throws {
		// Both parents declare `x` as an `X`: two declarations answer the rename's read in one form, so its one record is
		// right under both.
		let (output, _) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: Self.renameOfAValueAndAWrapper(parents: ["lazyParent: LazyParent", "valueParent: ValueParent"], lazyParentsX: "X"),
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.generatedFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		extension Root {
		    public convenience init() {
		        func __safeDI_readerBuilder(x: X) -> Reader {
		            let renamed: X = x // Declared as Reader.renamed
		            return Reader(renamed: renamed)
		        }
		        func __safeDI_lazyParent() -> LazyParent {
		            let x = X()
		            let readerBuilder = Instantiator<Reader> {
		                __safeDI_readerBuilder(x: x)
		            }
		            return LazyParent(readerBuilder: readerBuilder, x: x)
		        }
		        let lazyParent: LazyParent = __safeDI_lazyParent()
		        func __safeDI_holder(x: X) -> Holder {
		            let reader: Reader = __safeDI_readerBuilder(x: x)
		            return Holder(reader: reader)
		        }
		        func __safeDI_valueParent() -> ValueParent {
		            let x = X()
		            let holder: Holder = __safeDI_holder(x: x)
		            return ValueParent(x: x, holder: holder)
		        }
		        let valueParent: ValueParent = __safeDI_valueParent()
		        self.init(lazyParent: lazyParent, valueParent: valueParent)
		    }
		}
		"""])
	}

	/// A root that builds `LazyParent` and `ValueParent` in the order `parents` names, each of which builds a `Reader` that
	/// renames `x`: `LazyParent` declares `x` as `lazyParentsX`, and `ValueParent` as an `X`.
	private static func renameOfAValueAndAWrapper(parents: [String], lazyParentsX: String = "LazilyInstantiated<X>") -> [String] {
		[
			"""
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(\(parents.joined(separator: ", "))) {
			\(parents.map { "        self.\($0.prefix(while: { $0 != ":" })) = \($0.prefix(while: { $0 != ":" }))" }.joined(separator: "\n"))
			    }
			\(parents.map { "    @Instantiated let \($0)" }.joined(separator: "\n"))
			}
			""",
			"""
			@Instantiable
			public final class LazyParent: Instantiable {
			    public init(readerBuilder: Instantiator<Reader>, x: \(lazyParentsX)) {
			        self.readerBuilder = readerBuilder
			        self.x = x
			    }
			    @Instantiated let readerBuilder: Instantiator<Reader>
			    @Instantiated let x: \(lazyParentsX)
			}
			""",
			"""
			@Instantiable
			public final class ValueParent: Instantiable {
			    public init(x: X, holder: Holder) {
			        self.x = x
			        self.holder = holder
			    }
			    @Instantiated let x: X
			    @Instantiated let holder: Holder
			}
			""",
			"""
			@Instantiable
			public final class Holder: Instantiable {
			    public init(reader: Reader) {
			        self.reader = reader
			    }
			    @Instantiated let reader: Reader
			}
			""",
			"""
			@Instantiable
			public final class Reader: Instantiable {
			    public init(renamed: X) {
			        self.renamed = renamed
			    }
			    @Received(fulfilledByDependencyNamed: "x", ofType: X.self) let renamed: X
			}
			""",
			"""
			@Instantiable
			public final class X: Instantiable {
			    public init() {}
			}
			""",
		]
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutLoopAsTheTreeDoes_whenThreeRootBuildersReceiveOneAnotherInARing() async throws {
		// Each member's function begins by making the next member again, and is declared right before its wrapper, as the
		// tree declares it, though each calls the next member's function.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let aBuilder: Instantiator<A>", "@Instantiated let bBuilder: Instantiator<B>", "@Instantiated let cBuilder: Instantiator<C>"]),
				seamFixtureType(named: "A", isFinalClass: true, declarations: ["@Received let bBuilder: Instantiator<B>"]),
				seamFixtureType(named: "B", isFinalClass: true, declarations: ["@Received let cBuilder: Instantiator<C>"]),
				seamFixtureType(named: "C", isFinalClass: true, declarations: ["@Received let aBuilder: Instantiator<A>"]),
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_aBuilder() -> A {
			            let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			            return A(bBuilder: bBuilder)
			        }
			        let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			        func __safeDI_bBuilder() -> B {
			            let cBuilder = Instantiator<C>(__safeDI_cBuilder)
			            return B(cBuilder: cBuilder)
			        }
			        let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			        func __safeDI_cBuilder() -> C {
			            let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			            return C(aBuilder: aBuilder)
			        }
			        let cBuilder = Instantiator<C>(__safeDI_cBuilder)
			        self.init(aBuilder: aBuilder, bBuilder: bBuilder, cBuilder: cBuilder)
			    }
			}
			""",
		])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRenameOfBuilder_whenNoLoopOfBuildersHoldsIt() async throws {
		// `renamedABuilder` renames an instantiator, but nothing `A` builds receives a builder, so no loop holds the rename.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let aBuilder: Instantiator<A>", "@Received(fulfilledByDependencyNamed: \"aBuilder\", ofType: Instantiator<A>.self) let renamedABuilder: Instantiator<A>", "@Instantiated let child: Child"]),
				seamFixtureType(named: "Child", isFinalClass: true, declarations: ["@Received let renamedABuilder: Instantiator<A>"]),
				seamFixtureType(named: "A", isFinalClass: true, declarations: []),
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_aBuilder() -> A {
			            A()
			        }
			        let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			        let renamedABuilder: Instantiator<A> = aBuilder // Declared as Root.renamedABuilder
			        let child = Child(renamedABuilder: renamedABuilder)
			        self.init(aBuilder: aBuilder, renamedABuilder: renamedABuilder, child: child)
			    }
			}
			""",
		])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutLoopOfBuildersAsTheTreeDoes_whenLoopOfBuildersHoldsRename() async throws {
		// `aBuilder`'s tree receives `renamedBBuilder`, the root's rename of `bBuilder`, whose tree receives `aBuilder`:
		// `aBuilder`'s function binds the rename, under its own label and type, to a wrapper of `bBuilder`'s function.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Received(fulfilledByDependencyNamed: \"bBuilder\", ofType: Instantiator<B>.self) let renamedBBuilder: Instantiator<B>", "@Instantiated let aBuilder: Instantiator<A>", "@Instantiated let bBuilder: Instantiator<B>"]),
				seamFixtureType(named: "A", isFinalClass: true, declarations: ["@Received let renamedBBuilder: Instantiator<B>"]),
				seamFixtureType(named: "B", isFinalClass: true, declarations: ["@Received let aBuilder: Instantiator<A>"]),
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_aBuilder() -> A {
			            let renamedBBuilder: Instantiator<B> = Instantiator<B>(__safeDI_bBuilder)
			            return A(renamedBBuilder: renamedBBuilder)
			        }
			        let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			        func __safeDI_bBuilder() -> B {
			            let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			            return B(aBuilder: aBuilder)
			        }
			        let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			        let renamedBBuilder: Instantiator<B> = bBuilder // Declared as Root.renamedBBuilder
			        self.init(renamedBBuilder: renamedBBuilder, aBuilder: aBuilder, bBuilder: bBuilder)
			    }
			}
			""",
		])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_annotatesEachRenameAsDeclared_whenLoopTypeIsBuiltBesideRequiredAndOnlyIfAvailableRenames() async throws {
		// `A` is built in two loops, one beside a required rename of `bBuilder` and one beside a rename only if available,
		// so its two bodies differ only in the rename they rebind. `A`'s node has a variant per loop, which differ only in
		// what they make again, and the records write a record per variant, so each body is laid out from its own record,
		// with its own rename's annotation, as the tree lays them out by type key.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let strict: Strict", "@Instantiated let lenient: Lenient"]),
				seamFixtureType(named: "Strict", isFinalClass: true, declarations: ["@Received(fulfilledByDependencyNamed: \"bBuilder\", ofType: Instantiator<B>.self) let renamedBBuilder: Instantiator<B>", "@Instantiated let aBuilder: Instantiator<A>", "@Instantiated let bBuilder: Instantiator<B>"]),
				seamFixtureType(named: "Lenient", isFinalClass: true, declarations: ["@Received(fulfilledByDependencyNamed: \"bBuilder\", ofType: Instantiator<B>.self, onlyIfAvailable: true) let renamedBBuilder: Instantiator<B>?", "@Instantiated let aBuilder: Instantiator<A>", "@Instantiated let bBuilder: Instantiator<B>"]),
				seamFixtureType(named: "A", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let renamedBBuilder: Instantiator<B>?"]),
				seamFixtureType(named: "B", isFinalClass: true, declarations: ["@Received let aBuilder: Instantiator<A>"]),
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_strict() -> Strict {
			            func __safeDI_aBuilder() -> A {
			                let renamedBBuilder: Instantiator<B> = Instantiator<B>(__safeDI_bBuilder)
			                return A(renamedBBuilder: renamedBBuilder)
			            }
			            let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			            func __safeDI_bBuilder() -> B {
			                let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			                return B(aBuilder: aBuilder)
			            }
			            let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			            let renamedBBuilder: Instantiator<B> = bBuilder // Declared as Strict.renamedBBuilder
			            return Strict(renamedBBuilder: renamedBBuilder, aBuilder: aBuilder, bBuilder: bBuilder)
			        }
			        let strict: Strict = __safeDI_strict()
			        func __safeDI_lenient() -> Lenient {
			            func __safeDI_aBuilder() -> A {
			                let renamedBBuilder: Instantiator<B>? = Instantiator<B>(__safeDI_bBuilder)
			                return A(renamedBBuilder: renamedBBuilder)
			            }
			            let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			            func __safeDI_bBuilder() -> B {
			                let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			                return B(aBuilder: aBuilder)
			            }
			            let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			            let renamedBBuilder: Instantiator<B>? = bBuilder // Declared as Lenient.renamedBBuilder
			            return Lenient(renamedBBuilder: renamedBBuilder, aBuilder: aBuilder, bBuilder: bBuilder)
			        }
			        let lenient: Lenient = __safeDI_lenient()
			        self.init(strict: strict, lenient: lenient)
			    }
			}
			""",
		])
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutLoopOfBuildersAsTheTreeDoes_whenLoopOfBuildersHoldsRenameOnlyIfAvailable() async throws {
		// The rebinding of a rename only if available is annotated with the rename's optional type.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Received(fulfilledByDependencyNamed: \"bBuilder\", ofType: Instantiator<B>.self, onlyIfAvailable: true) let renamedBBuilder: Instantiator<B>?", "@Instantiated let aBuilder: Instantiator<A>", "@Instantiated let bBuilder: Instantiator<B>"]),
				seamFixtureType(named: "A", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let renamedBBuilder: Instantiator<B>?"]),
				seamFixtureType(named: "B", isFinalClass: true, declarations: ["@Received let aBuilder: Instantiator<A>"]),
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_aBuilder() -> A {
			            let renamedBBuilder: Instantiator<B>? = Instantiator<B>(__safeDI_bBuilder)
			            return A(renamedBBuilder: renamedBBuilder)
			        }
			        let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			        func __safeDI_bBuilder() -> B {
			            let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			            return B(aBuilder: aBuilder)
			        }
			        let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			        let renamedBBuilder: Instantiator<B>? = bBuilder // Declared as Root.renamedBBuilder
			        self.init(renamedBBuilder: renamedBBuilder, aBuilder: aBuilder, bBuilder: bBuilder)
			    }
			}
			""",
		])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutLoopOfBuildersAsTheTreeDoes_whenLoopOfSendableBuildersHoldsRename() async throws {
		// The rename's rebinding wraps the fulfilling member's `@Sendable` function in the member's own wrapper kind.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Received(fulfilledByDependencyNamed: \"bBuilder\", ofType: SendableInstantiator<B>.self) let renamedBBuilder: SendableInstantiator<B>", "@Instantiated let aBuilder: SendableInstantiator<A>", "@Instantiated let bBuilder: SendableInstantiator<B>"]),
				seamFixtureType(named: "A", isFinalClass: true, declarations: ["@Received let renamedBBuilder: SendableInstantiator<B>"]),
				seamFixtureType(named: "B", isFinalClass: true, declarations: ["@Received let aBuilder: SendableInstantiator<A>"]),
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        @Sendable nonisolated func __safeDI_aBuilder() -> A {
			            let renamedBBuilder: SendableInstantiator<B> = SendableInstantiator<B>(__safeDI_bBuilder)
			            return A(renamedBBuilder: renamedBBuilder)
			        }
			        let aBuilder = SendableInstantiator<A>(__safeDI_aBuilder)
			        @Sendable nonisolated func __safeDI_bBuilder() -> B {
			            let aBuilder = SendableInstantiator<A>(__safeDI_aBuilder)
			            return B(aBuilder: aBuilder)
			        }
			        let bBuilder = SendableInstantiator<B>(__safeDI_bBuilder)
			        let renamedBBuilder: SendableInstantiator<B> = bBuilder // Declared as Root.renamedBBuilder
			        self.init(renamedBBuilder: renamedBBuilder, aBuilder: aBuilder, bBuilder: bBuilder)
			    }
			}
			""",
		])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutLoopOfBuildersAsTheTreeDoes_whenMemberIsRebuiltAsItselfAndAsRename() async throws {
		// `A` receives `bBuilder` and its rename `renamedBBuilder`, so `aBuilder`'s function makes `bBuilder` again under
		// each label: one member, made again twice, which the facts call as one variant.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Received(fulfilledByDependencyNamed: \"bBuilder\", ofType: Instantiator<B>.self) let renamedBBuilder: Instantiator<B>", "@Instantiated let aBuilder: Instantiator<A>", "@Instantiated let bBuilder: Instantiator<B>"]),
				seamFixtureType(named: "A", isFinalClass: true, declarations: ["@Received let renamedBBuilder: Instantiator<B>", "@Received let bBuilder: Instantiator<B>"]),
				seamFixtureType(named: "B", isFinalClass: true, declarations: ["@Received let aBuilder: Instantiator<A>"]),
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_aBuilder() -> A {
			            let renamedBBuilder: Instantiator<B> = Instantiator<B>(__safeDI_bBuilder)
			            let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			            return A(renamedBBuilder: renamedBBuilder, bBuilder: bBuilder)
			        }
			        let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			        func __safeDI_bBuilder() -> B {
			            let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			            return B(aBuilder: aBuilder)
			        }
			        let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			        let renamedBBuilder: Instantiator<B> = bBuilder // Declared as Root.renamedBBuilder
			        self.init(renamedBBuilder: renamedBBuilder, aBuilder: aBuilder, bBuilder: bBuilder)
			    }
			}
			""",
		])
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutEachVariantInItsParentsBody_whenTwoParentsLoopsMakeOneMemberAgainApart(laysOutRoots: Bool) async throws {
		// The root's `A` and `B` are a loop. `Other` builds `A` as the same property without `B`, so one node has a variant per
		// parent, which differ only in the set each makes again: each is a record of its own, built in its parent's body,
		// whose function keeps its label's name there, as the tree's does.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete, laysOutRoots: laysOutRoots) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let aBuilder: Instantiator<A>", "@Instantiated let bBuilder: Instantiator<B>", "@Instantiated let other: Other"]),
				seamFixtureType(named: "Other", isFinalClass: true, declarations: ["@Instantiated let aBuilder: Instantiator<A>"]),
				seamFixtureType(named: "A", isFinalClass: true, declarations: ["@Received let bBuilder: Instantiator<B>"]),
				seamFixtureType(named: "B", isFinalClass: true, declarations: ["@Received let aBuilder: Instantiator<A>"]),
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_aBuilder() -> A {
			            let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			            return A(bBuilder: bBuilder)
			        }
			        let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			        func __safeDI_bBuilder() -> B {
			            let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			            return B(aBuilder: aBuilder)
			        }
			        let bBuilder = Instantiator<B>(__safeDI_bBuilder)
			        func __safeDI_other() -> Other {
			            func __safeDI_aBuilder() -> A {
			                A(bBuilder: bBuilder)
			            }
			            let aBuilder = Instantiator<A>(__safeDI_aBuilder)
			            return Other(aBuilder: aBuilder)
			        }
			        let other: Other = __safeDI_other()
			        self.init(aBuilder: aBuilder, bBuilder: bBuilder, other: other)
			    }
			}
			""",
		])
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutEachVariantInItsParentsBody_whenOnlyOneParentsLoopMakesInstantiatorItBuildsAgainThroughRename(laysOutRoots: Bool) async throws {
		// Graph fuzzer seed 4724's production root: `Leaf` receives `leafBuilderAlias` only if available. The root's `Leaf` is
		// passed `nil`; `Child`'s rename of its `leafBuilder` closes a loop of one, whose function makes the rename again for
		// the `Leaf` it builds. The node `Leaf as leafBuilder` has a variant per parent, which differ only in that set.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete, laysOutRoots: laysOutRoots) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: Self.onlyOneParentsLoopMakingInstantiatorAgain(childIsDeclaredFirst: false), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_leafBuilder() -> Leaf {
			            Leaf(leafBuilderAlias: nil)
			        }
			        let leafBuilder = Instantiator<Leaf>(__safeDI_leafBuilder)
			        func __safeDI_child() -> Child {
			            func __safeDI_leafBuilder() -> Leaf {
			                let leafBuilderAlias: Instantiator<Leaf>? = Instantiator<Leaf>(__safeDI_leafBuilder)
			                return Leaf(leafBuilderAlias: leafBuilderAlias)
			            }
			            let leafBuilder = Instantiator<Leaf>(__safeDI_leafBuilder)
			            let leafBuilderAlias: Instantiator<Leaf>? = leafBuilder // Declared as Child.leafBuilderAlias
			            return Child(leafBuilder: leafBuilder, leafBuilderAlias: leafBuilderAlias)
			        }
			        let child: Child = __safeDI_child()
			        self.init(leafBuilder: leafBuilder, child: child)
			    }
			}
			""",
		])
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutEachVariantInItsParentsBody_whenParentWhoseLoopMakesItAgainIsDeclaredFirst(laysOutRoots: Bool) async throws {
		// The shape above with the root's `child` declared before its `leafBuilder`, so the walk meets `Child`'s variant of
		// `Leaf` first. Each body is the one above, word for word, in the other order: no variant is named by the order the
		// walk meets it in.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete, laysOutRoots: laysOutRoots) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: Self.onlyOneParentsLoopMakingInstantiatorAgain(childIsDeclaredFirst: true), buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.generatedFiles == [
			"Root+SafeDI.swift": generatedFileHeader + """
			extension Root {
			    public convenience init() {
			        func __safeDI_child() -> Child {
			            func __safeDI_leafBuilder() -> Leaf {
			                let leafBuilderAlias: Instantiator<Leaf>? = Instantiator<Leaf>(__safeDI_leafBuilder)
			                return Leaf(leafBuilderAlias: leafBuilderAlias)
			            }
			            let leafBuilder = Instantiator<Leaf>(__safeDI_leafBuilder)
			            let leafBuilderAlias: Instantiator<Leaf>? = leafBuilder // Declared as Child.leafBuilderAlias
			            return Child(leafBuilder: leafBuilder, leafBuilderAlias: leafBuilderAlias)
			        }
			        let child: Child = __safeDI_child()
			        func __safeDI_leafBuilder() -> Leaf {
			            Leaf(leafBuilderAlias: nil)
			        }
			        let leafBuilder = Instantiator<Leaf>(__safeDI_leafBuilder)
			        self.init(child: child, leafBuilder: leafBuilder)
			    }
			}
			""",
		])
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_answersWorldsReadsOneWay_whenADeclarationIsBuiltInsideAFillOfASeamsHole() async throws {
		// `App`'s root calls `Feature`'s seam `Screen` and fills its hole `api` with `LiveApi`: the fill channel answers
		// whether the hole's property is still being built inside its fill, so no fact of the fill is owed.
		let (output, _) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolMultiModuleTest(
				modules: [
					ModuleFixture(name: "Feature", packageName: "App", swiftFileContent: [
						"""
						public protocol Api {}

						@Instantiable(generateDependencyTree: true)
						public struct Screen: Instantiable {
						    public init(api: any Api) {
						        self.api = api
						    }

						    @Instantiated let api: any Api
						}
						""",
					], dependencies: []),
					ModuleFixture(name: "App", packageName: "App", swiftFileContent: [
						"""
						import Feature

						@Instantiable(fulfillingAdditionalTypes: [(any Api).self])
						public struct LiveApi: Api, Instantiable {
						    public init() {}
						}

						@Instantiable(isRoot: true)
						public struct Root: Instantiable {
						    public init(screen: Screen) {
						        self.screen = screen
						    }

						    @Instantiated let screen: Screen
						}
						""",
					], dependencies: ["Feature"]),
				],
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
		#expect(output.modules["App"]?.generatedFiles == ["App.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        func __safeDI_apiBuilder_Screen() -> Screen.__safeDI_ApiCarrier<any Api> {
		            .init(api: {
		                let api: any Api = LiveApi()
		                return api
		            })
		        }
		        func __safeDI_screen() -> Screen {
		            _ = Screen.__safeDI_Screen_AD974FF4533A0485.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            return Screen(__safeDI_apiBuilder: __safeDI_apiBuilder_Screen())
		        }
		        let screen: Screen = __safeDI_screen()
		        self.init(screen: screen)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_refusesFilledSeamCallAsFill_whenTestTurnsOffRecordsOfFilledCalls() async throws {
		// `App`'s root calls `Feature`'s seam `Screen` and fills its hole `api` with `LiveApi`. With records of filled calls
		// off, which only the tests of what the walk observes turn off (`generatingMocksByTheWalk(_:)`), node records refuse
		// the call as a `fill`, and generation reports that refusal of the seam world's root. The switch goes with the
		// walk's mocks.
		var messages = [String]()
		do {
			_ = try await NodeRecordsObservation.$recordsFilledCalls.withValue(false) {
				try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
					try await executeSafeDIToolMultiModuleTest(
						modules: [
							ModuleFixture(name: "Feature", packageName: "App", swiftFileContent: [
								"""
								public protocol Api {}

								@Instantiable(generateDependencyTree: true)
								public struct Screen: Instantiable {
								    public init(api: any Api) {
								        self.api = api
								    }

								    @Instantiated let api: any Api
								}
								""",
							], dependencies: []),
							ModuleFixture(name: "App", packageName: "App", swiftFileContent: [
								"""
								import Feature

								@Instantiable(fulfillingAdditionalTypes: [(any Api).self])
								public struct LiveApi: Api, Instantiable {
								    public init() {}
								}

								@Instantiable(isRoot: true)
								public struct Root: Instantiable {
								    public init(screen: Screen) {
								        self.screen = screen
								    }

								    @Instantiated let screen: Screen
								}
								""",
							], dependencies: ["Feature"]),
						],
						integration: .moduleInfo,
						filesToDelete: &filesToDelete,
					)
				}
			}
		} catch {
			messages = "\(error)".split(separator: "\n").map { line in
				line.components(separatedBy: ": error: ").last ?? String(line)
			}
		}
		#expect(messages == ["SafeDI cannot yet generate code for `Root`: seam-world root tree (kind fill). Please file an issue with this graph."])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_owesNoFactOfProductionFillOnCycle_whenTestRecordsFilledCalls() async throws {
		// `Root` builds `A` again through `P1`, and `A` calls `Feature`'s seam `Service`, whose hole `userService` `App` fills
		// with `DefaultUserService`, which builds `C` and so `A` again: the fill channel refuses that fill (`closer`) and owes
		// `fillBeingBuilt` beneath it. Under records of filled calls the filled call reads nothing of its caller's scope in its
		// fills, so the world is not refused as answered two ways.
		let feature = [
			"public protocol UserService {}",
			seamFixtureType(named: "C", declarations: ["@Instantiated let p1Builder: Instantiator<P1>"]),
			seamFixtureType(named: "P1", declarations: ["@Instantiated let a: A"]),
			seamFixtureType(named: "A", declarations: ["@Instantiated let c: C", "@Instantiated let service: Service"]),
			seamFixtureType(named: "Service", isSeam: true, declarations: ["@Instantiated let userService: any UserService"]),
		]
		let app = [
			"import Feature\n\n" + seamFixtureType(named: "DefaultUserService", declarations: ["@Instantiated let c: C"], conformances: ", UserService")
				.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(fulfillingAdditionalTypes: [UserService.self])\n"),
			"import Feature\n\n" + seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let p1Builder: Instantiator<P1>"]),
		]
		let (_, reports) = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
				try await executeSafeDIToolMultiModuleTest(
					modules: [
						ModuleFixture(name: "Feature", packageName: "App", swiftFileContent: feature, dependencies: []),
						ModuleFixture(name: "App", packageName: "App", swiftFileContent: app, dependencies: ["Feature"]),
					],
					integration: .moduleInfo,
					filesToDelete: &filesToDelete,
				)
			}
		}
		let rootRefusals = reports.filter { $0.root == "Root" }.map(\.everyRefusal)
		#expect(!rootRefusals.isEmpty)
		#expect(rootRefusals.allSatisfy { !$0.contains("readAnsweredTwoWays") })
	}

	@Test
	func nodeRecordsFiles_callNoScopeGeneratorAndReadNoText_whenReadAsSource() throws {
		// Soundness rule 2: a record is made from per-type facts, never from a tree's generator or text it spelled. Only
		// the static helpers of `ScopeGenerator` listed here are called, until they move: a new one is a decision. The
		// generator's hook (`DependencyTreeGenerator+NodeRecords.swift`) also calls `rootInitializer(of:)`, and plans the
		// tree where the records do not lay the root out. A mock world's records (`NodeRecords+MockConstruction.swift`) read two
		// more, both facts of one type: its default-valued parameters, and the name of the configuration it declares. A seam
		// call's fills (`NodeRecords+FillLevels.swift`) are keyed as the tree keys them (`fillKey(of:)`, `fillCaseKey(of:)`)
		// and its dispatchers made by `FillDispatcher`'s statics, as step 3's interface allows. A world with a cycle names a
		// body's functions apart as the tree does (`identifierSafeNames`), from the labels and types of the places the body holds. A
		// mock world with a cycle asks which edges its module's configurations leave out (`CycleEdge`), a fact of the module's
		// types together that the world is made with until an edge fact holds it. A mock world's configuration records
		// (`NodeRecords+MockConfigurations.swift`) read how a mock builds one type (`MockConstruction`), a fact of that type
		// alone, as the walk's records read it. The mock worlds' sharing (`MockWorldsSharing.swift`) hands the signature's
		// lowering the module's defaults for flat `mock()` parameters (`FlatParameterMockDefault`), a fact of the module's
		// types together, which it reads and does not make. The fill findings a world answers (`FillFindingsFromFacts.swift`)
		// declare the forms of a hole's fields and the properties its fill builds as the tree's fills do (`fieldForms`,
		// `propertiesBeingBuilt`), facts of the hole alone, and key a declaration as the tree's cycle walk does (`BuiltDeclaration`).
		// A mock world's candidacy (`MockWorldsCandidacy.swift`) reads whether its root's type takes default-valued `mock()`
		// parameters (`defaultValuedMockParameterArguments`), a fact of that type alone. A filled call's records spell what it
		// hands an optional builder that reaches no filled place as the tree does (`LevelsWithoutScope.passingNil`), from the
		// called seam's signature alone.
		let directory = URL(fileURLWithPath: #filePath)
			.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
			.appendingPathComponent("Sources/SafeDICore/Generators/NodeRecords")
		let staticHelpers: Set = ["functionName", "standardIndent", "provides", "referencingDeclaration", "aliasDeclaration", "isBuilder", "DefaultParameter", "mockConfigurationStructName", "fillKey", "fillCaseKey", "FillDispatcher", "FillFieldSelection", "identifierSafeNames", "CycleEdge", "MockConstruction", "irreconcilableFields", "FlatParameterMockDefault", "fieldForms", "propertiesBeingBuilt", "BuiltDeclaration", "defaultValuedMockParameterArguments", "LevelsWithoutScope"]
		let files = try FileManager.default.contentsOfDirectory(atPath: directory.path).filter { $0.hasSuffix(".swift") && $0 != "DependencyTreeGenerator+NodeRecords.swift" }.sorted()
		#expect(files.count >= 4)
		for file in files {
			let source = try String(contentsOf: directory.appendingPathComponent(file), encoding: .utf8)
			let code = source.split(separator: "\n").filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }.joined(separator: "\n")
			for match in code.matches(of: /ScopeGenerator\.(\w+)/) {
				#expect(staticHelpers.contains(String(match.1)), "\(file) calls ScopeGenerator.\(match.1)")
			}
			for name in ["scopeGenerator", "generatePlan", ".spelled()"] {
				#expect(!code.contains(name), "\(file) names \(name)")
			}
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutASeamsOwnRootAsTheTreeDoes_whenItsTreeReadsADeferredParameter() async throws {
		// `Screen`'s tree receives `user`, which `Root` holds lazily, in `Header`, built with `Screen`, and in `Detail`, built
		// behind an instantiator: the seam binds the deferred parameter's memo, and node records read its instance where the
		// tree does, so its root is laid out from them.
		let files = [
			seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let user: LazilyInstantiated<User>", "@Instantiated let screen: Screen"]),
			seamFixtureType(named: "Screen", isSeam: true, declarations: ["@Instantiated let detailBuilder: Instantiator<Detail>", "@Instantiated let header: Header"]),
			seamFixtureType(named: "Detail", declarations: ["@Received let user: User"]),
			seamFixtureType(named: "Header", declarations: ["@Received let user: User"]),
			"""
			@Instantiable
			public final class User: Instantiable, Sendable {
			    public init() {}
			}
			""",
		]
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.dependencyTreeFiles["Screen+SafeDI.swift"] == generatedFileHeader + """
		extension Screen {
		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public init(__safeDI_user: @autoclosure @escaping () -> User) {
		        let user = LazilyInstantiated<User>(__safeDI_user)
		        @inline(never) func __safeDI_detailBuilder() -> Detail {
		            Detail(user: user.instance)
		        }
		        let detailBuilder = Instantiator<Detail>(__safeDI_detailBuilder)
		        let header = Header(user: user.instance)
		        self.init(detailBuilder: detailBuilder, header: header)
		    }
		}

		extension Screen {
		    public enum __safeDI_Screen_08AA1A656B91D4BA {}
		}
		""")
		// A seam's root's keys are seeded from its parameters, the deferred one as its memo, so the world, which reads the
		// memo's instance, is laid out from node records.
		let screenReports = reports.filter { $0.root == "Screen" }
		#expect(screenReports.map(\.refusal) == [nil])
		#expect(screenReports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_writesASeamsOwnRootAlike_whenATestObservesTheRunAndWhenNoneDoes() async throws {
		// A seam's own root is laid out from its node records only in a run that names what they refuse: one a test
		// observes, or one that reports what forced each tree. A build keeps the tree the seam's signature pass built, until
		// signatures read facts. So here the observer chooses the path, where `test-design.md` says none may, and the two
		// paths must write the same text: the harness runs the module again with no observer, as a build does, and this
		// test reads both files.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete, laysOutRoots: false) { filesToDelete in
			try await executeSafeDIToolMultiModuleTest(
				modules: [
					ModuleFixture(name: "Feature", packageName: "App", swiftFileContent: [
						seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let user: LazilyInstantiated<User>", "@Instantiated let screen: Screen"]),
						seamFixtureType(named: "Screen", isSeam: true, declarations: ["@Instantiated let detailBuilder: Instantiator<Detail>", "@Instantiated let header: Header"]),
						seamFixtureType(named: "Detail", declarations: ["@Received let user: User"]),
						seamFixtureType(named: "Header", declarations: ["@Received let user: User"]),
						"""
						@Instantiable
						public final class User: Instantiable, Sendable {
						    public init() {}
						}
						""",
					]),
				],
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
		// The observed run lays the seam's own root out from its records.
		let screenReports = reports.filter { $0.root == "Screen" }
		#expect(screenReports.map(\.refusal) == [nil])
		#expect(screenReports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
		let observed = try #require(output.modules["Feature"]?.generatedFiles["Feature.swift"])
		let unobserved = try String(contentsOf: output.fixtureRoot.appendingPathComponent("OutputUnobserved").appendingPathComponent("Feature").appendingPathComponent("Feature.swift"), encoding: .utf8)
		#expect(unobserved == observed)
		#expect(observed == generatedFileHeader + """
		extension Root {
		    public init() {
		        func __safeDI_user() -> User {
		            User()
		        }
		        let user = LazilyInstantiated<User>(__safeDI_user)
		        func __safeDI_screen() -> Screen {
		            _ = Screen.__safeDI_Screen_08AA1A656B91D4BA.self
		            return Screen(__safeDI_user: user.instance)
		        }
		        let screen: Screen = __safeDI_screen()
		        self.init(user: user, screen: screen)
		    }
		}

		extension Screen {
		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public init(__safeDI_user: @autoclosure @escaping () -> User) {
		        let user = LazilyInstantiated<User>(__safeDI_user)
		        @inline(never) func __safeDI_detailBuilder() -> Detail {
		            Detail(user: user.instance)
		        }
		        let detailBuilder = Instantiator<Detail>(__safeDI_detailBuilder)
		        let header = Header(user: user.instance)
		        self.init(detailBuilder: detailBuilder, header: header)
		    }
		}

		extension Screen {
		    public enum __safeDI_Screen_08AA1A656B91D4BA {}
		}
		""")
	}

	@Test
	mutating func generate_laysOutSeamsOwnRootAsTheTreeDoes_whenCycleMemberMayBeBuiltTwoWaysAndTypeReceivesOnlyIfAvailable() async throws {
		// `First` is built beneath `Home` and again by the builders beneath `Second`, so a member of the cycle may be built two
		// ways, and each `Leaf` receives the `token` `Home` forwards only if available. Node records lay the seam's own root
		// out, the variants' functions taking the read as a parameter, and write the text the tree writes.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete, laysOutRoots: false) { filesToDelete in
			try await executeSafeDIToolMultiModuleTest(
				modules: [
					ModuleFixture(name: "Feature", packageName: "App", swiftFileContent: [
						"public struct Token {}",
						seamFixtureType(named: "Home", isSeam: true, isFinalClass: true, declarations: ["@Forwarded let token: Token", "@Instantiated let first: First", "@Instantiated let second: Second"]),
						seamFixtureType(named: "First", isFinalClass: true, declarations: ["@Instantiated let left: Left", "@Instantiated let right: Right"]),
						seamFixtureType(named: "Second", isFinalClass: true, declarations: ["@Instantiated let left: Left", "@Instantiated let right: Right"]),
						seamFixtureType(named: "Left", isFinalClass: true, declarations: ["@Instantiated let leaf: Leaf", "@Instantiated let firstBuilder: Instantiator<First>"]),
						seamFixtureType(named: "Right", isFinalClass: true, declarations: ["@Instantiated let leaf: Leaf", "@Instantiated let firstBuilder: Instantiator<First>"]),
						seamFixtureType(named: "Leaf", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let token: Token?"]),
					]),
				],
				integration: .moduleInfo,
				filesToDelete: &filesToDelete,
			)
		}
		let homeReports = reports.filter { $0.root == "Home" }
		#expect(homeReports.map(\.refusal) == [nil])
		#expect(homeReports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
		let observed = try #require(output.modules["Feature"]?.generatedFiles["Feature.swift"])
		let unobserved = try String(contentsOf: output.fixtureRoot.appendingPathComponent("OutputUnobserved").appendingPathComponent("Feature").appendingPathComponent("Feature.swift"), encoding: .utf8)
		#expect(unobserved == observed)
		#expect(observed == generatedFileHeader + """
		extension Home {
		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public convenience init(__safeDI_token token: Token) {
		        @inline(never) func __safeDI_first() -> First {
		            let left: Left = __safeDI_left()
		            let right: Right = __safeDI_right()
		            return First(left: left, right: right)
		        }
		        @inline(never) func __safeDI_left() -> Left {
		            let leaf = Leaf(token: token)
		            let firstBuilder = Instantiator<First>(__safeDI_first)
		            return Left(leaf: leaf, firstBuilder: firstBuilder)
		        }
		        @inline(never) func __safeDI_right() -> Right {
		            let leaf = Leaf(token: token)
		            let firstBuilder = Instantiator<First>(__safeDI_first)
		            return Right(leaf: leaf, firstBuilder: firstBuilder)
		        }
		        let first: First = __safeDI_first()
		        @inline(never) func __safeDI_second() -> Second {
		            let left: Left = __safeDI_left()
		            let right: Right = __safeDI_right()
		            return Second(left: left, right: right)
		        }
		        let second: Second = __safeDI_second()
		        self.init(token: token, first: first, second: second)
		    }
		}

		extension Home {
		    public enum __safeDI_Home_1EB503BFA23A82BA {}
		}
		""")
	}

	@Test
	mutating func generate_laysOutRenamesOfAWrappersInstanceAsTheTreeDoes_whenTheyRenameAMemoOrALazilyInstantiatedValue() async throws {
		// `Screen` renames its deferred parameter `user`, and so does `Header` beneath it; `Profile`, beneath `Root`, renames the
		// instance of `Root`'s own `LazilyInstantiated`. The tree binds each rename from the wrapper's instance, and so do the
		// node records, so both roots are laid out from them.
		let files = [
			seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let user: LazilyInstantiated<User>", "@Instantiated let screen: Screen", "@Instantiated let profile: Profile"]),
			seamFixtureType(named: "Screen", isSeam: true, declarations: ["@Received(fulfilledByDependencyNamed: \"user\", ofType: User.self) let account: User", "@Instantiated let header: Header"]),
			seamFixtureType(named: "Header", declarations: ["@Received(fulfilledByDependencyNamed: \"user\", ofType: User.self) let owner: User"]),
			seamFixtureType(named: "Profile", declarations: ["@Received(fulfilledByDependencyNamed: \"user\", ofType: User.self) let owner: User"]),
			"""
			@Instantiable
			public final class User: Instantiable, Sendable {
			    public init() {}
			}
			""",
		]
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.dependencyTreeFiles["Screen+SafeDI.swift"] == generatedFileHeader + """
		extension Screen {
		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public init(__safeDI_user: @autoclosure @escaping () -> User) {
		        let user = LazilyInstantiated<User>(__safeDI_user)
		        let account: User = user.instance // Declared as Screen.account
		        @inline(never) func __safeDI_header() -> Header {
		            let owner: User = user.instance // Declared as Header.owner
		            return Header(owner: owner)
		        }
		        let header: Header = __safeDI_header()
		        self.init(account: account, header: header)
		    }
		}

		extension Screen {
		    public enum __safeDI_Screen_08AA1A656B91D4BA {}
		}
		""")
		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public init() {
		        func __safeDI_user() -> User {
		            User()
		        }
		        let user = LazilyInstantiated<User>(__safeDI_user)
		        func __safeDI_screen() -> Screen {
		            _ = Screen.__safeDI_Screen_08AA1A656B91D4BA.self
		            return Screen(__safeDI_user: user.instance)
		        }
		        let screen: Screen = __safeDI_screen()
		        func __safeDI_profile() -> Profile {
		            let owner: User = user.instance // Declared as Profile.owner
		            return Profile(owner: owner)
		        }
		        let profile: Profile = __safeDI_profile()
		        self.init(user: user, screen: screen, profile: profile)
		    }
		}
		""")
		// A seam's root's keys are seeded from its parameters, the deferred `user` as its memo, so `Screen`'s renames key and
		// read the memo's instance, as `Root`'s rename reads its own wrapper's, and both roots are laid out.
		#expect(reports.first { $0.root == "Screen" }?.refusal == nil)
		#expect(reports.first { $0.root == "Root" }?.refusal == nil)
		#expect(reports.first { $0.root == "Screen" }?.isLaidOutFromNodeRecords == true)
		#expect(reports.first { $0.root == "Root" }?.isLaidOutFromNodeRecords == true)
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	mutating func generate_laysOutASeamsOwnRootAsTheTreeDoes_whenATypeInItsTreeReceivesADeferredPassThroughByValue() async throws {
		// `Header`, in `Screen`'s own tree, receives `user` by value, with no rename. `Screen` defers the pass-through and binds
		// its memo under the label, which its root's keys are seeded with, so `Header`'s record reads the memo's instance
		// where the tree does.
		let files = [
			seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let user: User", "@Instantiated let screen: Screen"]),
			seamFixtureType(named: "Screen", isSeam: true, declarations: ["@Instantiated let header: Header"]),
			seamFixtureType(named: "Header", declarations: ["@Received let user: User"]),
			seamFixtureType(named: "User", declarations: []),
		]
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.dependencyTreeFiles["Screen+SafeDI.swift"] == generatedFileHeader + """
		extension Screen {
		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public init(__safeDI_user: @autoclosure @escaping () -> User) {
		        let user = LazilyInstantiated<User>(__safeDI_user)
		        let header = Header(user: user.instance)
		        self.init(header: header)
		    }
		}

		extension Screen {
		    public enum __safeDI_Screen_08AA1A656B91D4BA {}
		}
		""")
		#expect(reports.first { $0.root == "Screen" }?.refusal == nil)
		#expect(reports.first { $0.root == "Screen" }?.isLaidOutFromNodeRecords == true)
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	mutating func generate_laysOutASeamsOwnRootAsTheTreeDoes_whenATypeInItsTreeReceivesADeferredPassThroughOnlyIfAvailable() async throws {
		// `Header` receives `user` only if available: `Screen` defers the optional pass-through and binds its memo, whose
		// instance the tree reads, and so does `Header`'s record, from its variant's key.
		let files = [
			seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let user: User", "@Instantiated let screen: Screen"]),
			seamFixtureType(named: "Screen", isSeam: true, declarations: ["@Instantiated let header: Header"]),
			seamFixtureType(named: "Header", declarations: ["@Received(onlyIfAvailable: true) let user: User?"]),
			seamFixtureType(named: "User", declarations: []),
		]
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.dependencyTreeFiles["Screen+SafeDI.swift"] == generatedFileHeader + """
		extension Screen {
		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public init(__safeDI_user: @autoclosure @escaping () -> User?) {
		        let user = LazilyInstantiated<User?>(__safeDI_user)
		        let header = Header(user: user.instance)
		        self.init(header: header)
		    }
		}

		extension Screen {
		    public enum __safeDI_Screen_B61C3DC8DD996187 {}
		}
		""")
		#expect(reports.first { $0.root == "Screen" }?.refusal == nil)
		#expect(reports.first { $0.root == "Screen" }?.isLaidOutFromNodeRecords == true)
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	mutating func generate_laysOutASeamsOwnRootAsTheTreeDoes_whenATypeInASendableFunctionOfItsTreeReceivesADeferredPassThrough() async throws {
		// `Panel`, built in a `SendableInstantiator`'s `@Sendable` function, receives `token`, so `Screen` defers the
		// pass-through `@Sendable` and binds its memo as a `SendableLazilyInstantiated`, which its root's keys are seeded
		// with: `Panel`'s record reads the memo's instance where the tree does.
		let files = [
			seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let token: Token", "@Instantiated let screen: Screen"]),
			seamFixtureType(named: "Screen", isSeam: true, declarations: ["@Instantiated let panelBuilder: SendableInstantiator<Panel>"]),
			seamFixtureType(named: "Panel", declarations: ["@Received let token: Token"], conformances: ", Sendable"),
			seamFixtureType(named: "Token", declarations: [], conformances: ", Sendable"),
		]
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.dependencyTreeFiles["Screen+SafeDI.swift"] == generatedFileHeader + """
		extension Screen {
		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public init(__safeDI_token: @autoclosure @escaping @Sendable () -> Token) {
		        let token = SendableLazilyInstantiated<Token>(__safeDI_token)
		        @inline(never) @Sendable nonisolated func __safeDI_panelBuilder() -> Panel {
		            Panel(token: token.instance)
		        }
		        let panelBuilder = SendableInstantiator<Panel>(__safeDI_panelBuilder)
		        self.init(panelBuilder: panelBuilder)
		    }
		}

		extension Screen {
		    public enum __safeDI_Screen_03EF6477B3A206A0 {}
		}
		""")
		#expect(reports.first { $0.root == "Screen" }?.refusal == nil)
		#expect(reports.first { $0.root == "Screen" }?.isLaidOutFromNodeRecords == true)
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	mutating func generate_laysOutASeamCallAsTheTreeDoes_whenTheSeamTakesAParameterOnlyIfAvailable() async throws {
		// `Screen`'s tree receives `token` only if available, so the call passes the caller's `token` where `Root` declares
		// one and `nil` where `Other` does not.
		let files = [
			seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let token: Token", "@Instantiated let screen: Screen"]),
			seamFixtureType(named: "Other", isRoot: true, declarations: ["@Instantiated let screen: Screen"]),
			seamFixtureType(named: "Screen", isSeam: true, declarations: ["@Instantiated let detail: Detail"]),
			seamFixtureType(named: "Detail", declarations: ["@Received(onlyIfAvailable: true) let token: Token?"]),
			seamFixtureType(named: "Token", declarations: []),
		]
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public init() {
		        let token = Token()
		        func __safeDI_screen() -> Screen {
		            _ = Screen.__safeDI_Screen_F046DCFB1718557F.self
		            return Screen(__safeDI_token: token)
		        }
		        let screen: Screen = __safeDI_screen()
		        self.init(token: token, screen: screen)
		    }
		}
		""")
		#expect(output.dependencyTreeFiles["Other+SafeDI.swift"] == generatedFileHeader + """
		extension Other {
		    public init() {
		        func __safeDI_screen() -> Screen {
		            _ = Screen.__safeDI_Screen_F046DCFB1718557F.self
		            return Screen(__safeDI_token: nil)
		        }
		        let screen: Screen = __safeDI_screen()
		        self.init(screen: screen)
		    }
		}
		""")
		let callerReports = reports.filter { $0.root == "Root" || $0.root == "Other" }
		#expect(callerReports.map(\.refusal) == [nil, nil])
		#expect(callerReports.map(\.isLaidOutFromNodeRecords) == [true, true])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	mutating func generate_laysOutASeamCallAsTheTreeDoes_whenAnInstantiatorOfTheSeamForwardsItAValue() async throws {
		// `Screen` forwards `token`, so `Root`'s `Instantiator<Screen>` hands the call the value it is forwarded, which the
		// call's function takes as a parameter.
		let files = [
			seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let screenBuilder: Instantiator<Screen>"]),
			seamFixtureType(named: "Screen", isSeam: true, declarations: ["@Forwarded let token: Token", "@Instantiated let detail: Detail"]),
			seamFixtureType(named: "Detail", declarations: ["@Received let token: Token"]),
			seamFixtureType(named: "Token", declarations: []),
		]
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public init() {
		        func __safeDI_screenBuilder(token: Token) -> Screen {
		            _ = Screen.__safeDI_Screen_1EB503BFA23A82BA.self
		            return Screen(__safeDI_token: token)
		        }
		        let screenBuilder = Instantiator<Screen> {
		            __safeDI_screenBuilder(token: $0)
		        }
		        self.init(screenBuilder: screenBuilder)
		    }
		}
		""")
		let rootReports = reports.filter { $0.root == "Root" }
		#expect(rootReports.map(\.refusal) == [nil])
		#expect(rootReports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutAHolderOfAForwardingSeamCallInOneFunction_whenTwoParentsRebindWhatTheCallReads() async throws {
		// `P0` and `P1` each instantiate `x1` again and hold a `Holder`, whose `Instantiator<S1>` calls `Feature`'s seam `S1`,
		// forwarding it a token, and reads both parents' `x1`: the holder's function, declared once in the root's body,
		// takes `x1` from each caller and captures only the root's `x0` (stated difference entry 22).
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolMultiModuleTest(modules: Self.holderOfForwardingSeamCallModules(isReversed: false), integration: .moduleInfo, filesToDelete: &filesToDelete)
		}
		#expect(output.modules["App"]?.generatedFiles["App.swift"] == generatedFileHeader + """
		#if canImport(Base)
		import Base
		#endif
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public init() {
		        let x0 = X0()
		        let x1 = X1()
		        func __safeDI_holder(x1: X1) -> Holder {
		            func __safeDI_s1Builder(token: Token) -> S1 {
		                _ = S1.__safeDI_S1_D5164CF5F6C535C2.self // If this line does not compile, compile the code SafeDI generates for module Feature into Feature: under Bazel, add Feature’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                return S1(__safeDI_token: token, __safeDI_x0: x0, __safeDI_x1: x1)
		            }
		            let s1Builder = Instantiator<S1> {
		                __safeDI_s1Builder(token: $0)
		            }
		            return Holder(s1Builder: s1Builder)
		        }
		        func __safeDI_p0() -> P0 {
		            let x1 = X1()
		            let holder: Holder = __safeDI_holder(x1: x1)
		            return P0(x1: x1, holder: holder)
		        }
		        let p0: P0 = __safeDI_p0()
		        func __safeDI_p1() -> P1 {
		            let x1 = X1()
		            let holder: Holder = __safeDI_holder(x1: x1)
		            return P1(x1: x1, holder: holder)
		        }
		        let p1: P1 = __safeDI_p1()
		        self.init(x0: x0, x1: x1, p0: p0, p1: p1)
		    }
		}
		""")
		let rootReports = reports.filter { $0.root == "Root" }
		#expect(rootReports.map(\.refusal) == [nil])
		#expect(rootReports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsTheValuesInlineBuilds_whenTwoParentsHoldAHolderOfAForwardingSeamCall(isReversed: Bool) async throws {
		let modules = Self.holderOfForwardingSeamCallModules(isReversed: isReversed)
		let output = try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .moduleInfo, filesToDelete: &filesToDelete)
		guard compileVerificationIsEnabled else { return }
		// The inline build declares every type in one module, where `S1` is built in place.
		let inlineModules = [ModuleFixture(
			name: "App",
			packageName: "App",
			swiftFileContent: inlineFixture(modules.flatMap(\.swiftFileContent)).map {
				$0.replacingOccurrences(of: "import Base\n", with: "").replacingOccurrences(of: "import Feature\n", with: "")
			},
		)]
		let inlineOutput = try await executeSafeDIToolMultiModuleTest(modules: inlineModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		try await expectDifferentialValuesAgree(
			feature: try DifferentialValuePath(output: output, modules: modules),
			knownRight: try DifferentialValuePath(output: inlineOutput, modules: inlineModules),
			probes: [DifferentialValueProbe("Root()"), DifferentialValueProbe("Root().p0.holder.s1Builder.instantiate(Token())"), DifferentialValueProbe("Root().p1.holder.s1Builder.instantiate(Token())")],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	mutating func generate_laysOutASeamsOwnRootAsTheTreeDoes_whenItsRenameKeepsADeferredParametersLabel() async throws {
		// `Screen` retypes its pass-through `token` under its own label, so the rename is the parameter's only reader, bound
		// from the parameter's autoclosure, with no memo beside it.
		let files = [
			seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let token: Secret", "@Instantiated let screen: Screen"]),
			"""
			@Instantiable(generateDependencyTree: true)
			public struct Screen: Instantiable {
			    public init(token: any Auth, detailBuilder: Instantiator<Detail>) {
			        self.token = token
			        self.detailBuilder = detailBuilder
			    }

			    @Received(fulfilledByDependencyNamed: "token", ofType: Secret.self) let token: any Auth
			    @Instantiated let detailBuilder: Instantiator<Detail>
			}
			""",
			seamFixtureType(named: "Detail", declarations: ["@Received let token: any Auth"]),
			"""
			public protocol Auth: Sendable {}

			@Instantiable
			public final class Secret: Instantiable, Auth {
			    public init() {}
			}
			""",
		]
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.dependencyTreeFiles["Screen+SafeDI.swift"] == generatedFileHeader + """
		extension Screen {
		    /// Only code SafeDI generates calls this initializer, and its shape can change in any release of SafeDI.
		    /// To call this type from code you write, set `generatePlainDependencyTreeInitializers: true` in this module’s `#SafeDIConfiguration`.
		    public init(__safeDI_token __safeDI_token_: @autoclosure @escaping () -> Secret) {
		        let token: any Auth = __safeDI_token_() // Declared as Screen.token
		        @inline(never) func __safeDI_detailBuilder() -> Detail {
		            Detail(token: token)
		        }
		        let detailBuilder = Instantiator<Detail>(__safeDI_detailBuilder)
		        self.init(token: token, detailBuilder: detailBuilder)
		    }
		}

		extension Screen {
		    public enum __safeDI_Screen_55AF83B7D12DE285 {}
		}
		""")
		let screenReports = reports.filter { $0.root == "Screen" }
		#expect(screenReports.map(\.refusal) == [nil])
		#expect(screenReports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	/// A wrapper `Root` builds `Reader` in, while `Reader` receives `token` only if available: the declaration `Root` makes
	/// of it, and the lines the tree writes for it.
	struct WrappedOnlyIfAvailableReader: Sendable, CustomTestStringConvertible {
		let declaration: String
		let lines: String

		var testDescription: String {
			declaration
		}

		static let all = [
			WrappedOnlyIfAvailableReader(declaration: "@Instantiated let reader: SendableInstantiator<Reader>", lines: """
			        @Sendable nonisolated func __safeDI_reader() -> Reader {
			            Reader(token: token)
			        }
			        let reader = SendableInstantiator<Reader>(__safeDI_reader)
			"""),
			WrappedOnlyIfAvailableReader(declaration: "@Instantiated let reader: LazilyInstantiated<Reader>", lines: """
			        func __safeDI_reader() -> Reader {
			            Reader(token: token)
			        }
			        let reader = LazilyInstantiated<Reader>(__safeDI_reader)
			"""),
			WrappedOnlyIfAvailableReader(declaration: #"@Instantiated(fulfilledByType: "Reader", erasedToConcreteExistential: true) let reader: ErasedInstantiator<Void, AnyReader>"#, lines: """
			        func __safeDI_reader() -> Reader {
			            Reader(token: token)
			        }
			        let reader = ErasedInstantiator<Void, AnyReader> {
			            AnyReader(__safeDI_reader())
			        }
			"""),
		]
	}

	@Test(arguments: WrappedOnlyIfAvailableReader.all)
	mutating func generate_laysOutRootAsTheTreeDoes_whenAWrapperBuildsATypeThatReceivesAValueOnlyIfAvailable(wrappedReader: WrappedOnlyIfAvailableReader) async throws {
		// `Reader` receives `token` only if available and is built in the function of the wrapper `reader`, which captures the
		// `token` `Root` declares beside it.
		let files = [
			seamFixtureType(named: "Root", isRoot: true, declarations: ["@Instantiated let token: Token", wrappedReader.declaration]),
			seamFixtureType(named: "Reader", declarations: ["@Received(onlyIfAvailable: true) let token: Token?"], conformances: ", ReaderType, Sendable"),
			seamFixtureType(named: "Token", declarations: [], conformances: ", Sendable"),
			"""
			public protocol ReaderType: Sendable {}

			public struct AnyReader: Sendable {
			    public init(_ reader: some ReaderType) {}
			}
			""",
		]
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == generatedFileHeader + """
		extension Root {
		    public init() {
		        let token = Token()
		\(wrappedReader.lines)
		        self.init(token: token, reader: reader)
		    }
		}
		""")
		let rootReports = reports.filter { $0.root == "Root" }
		#expect(rootReports.map(\.refusal) == [nil])
		#expect(rootReports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutAFilledSeamCallsDispatchersAsTheTreeDoes_whenTheCallIsTwoPlacesBelowTheRoot() async throws {
		// `App`'s `Root` builds `Outer`, which builds `Inner`, which calls `Feature`'s seam `Screen`, whose hole `api` is beneath
		// the level `detailBuilder` opens: the call's dispatchers sit in a place two places below the root, where the root's
		// functions are found only if every place on the way holds its children's code. Node records lay out the whole root
		// by type, where the tree nests each function where it is built.
		let modules = Self.modulesCallingAFilledSeamTwoPlacesBelowTheRoot
		let (output, reports) = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
				// Under the plugin, which runs no second pass over module info files that store their positions apart: that pass
				// runs unobserved, and a root that fills a place is laid out from node records only where a test observes them.
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .swiftPackagePlugin, filesToDelete: &filesToDelete)
			}
		}
		// The dispatchers are declared first in the root's body, and every function the root's records lay out is beside them.
		#expect(output.modules["App"]?.generatedFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_apiBuilder_Screen() -> Screen.__safeDI_ApiCarrier<any Api> {
		            .init(detailBuilder: __safeDI_apiBuilder_Screen_Detail_Scope())
		        }
		        func __safeDI_apiBuilder_Screen_Detail_Scope() -> Screen.__safeDI_ApiCarrier_Detail<any Api> {
		            .init(api: {
		                let api: any Api = LiveApi()
		                return api
		            })
		        }
		        func __safeDI_inner() -> Inner {
		            func __safeDI_screen() -> Screen {
		                _ = Screen.__safeDI_Screen_1715FFCF39BF335A.self // If this line does not compile, add the SafeDI plugin to the target that declares Screen.
		                return Screen(__safeDI_apiBuilder: __safeDI_apiBuilder_Screen())
		            }
		            let screen: Screen = __safeDI_screen()
		            return Inner(screen: screen)
		        }
		        func __safeDI_outer() -> Outer {
		            let inner: Inner = __safeDI_inner()
		            return Outer(inner: inner)
		        }
		        let outer: Outer = __safeDI_outer()
		        self.init(outer: outer)
		    }
		}
		"""])
		let rootReports = reports.filter { $0.root == "Root" }
		#expect(rootReports.map(\.refusal) == [nil])
		#expect(rootReports.map(\.isLaidOutFromNodeRecords) == [true])
		// The tree declares the call's functions at the root, as the type key does, so the two texts are equal and no entry
		// approves anything.
		let outcomes = rootReports.map { NodeRecordsChecks.outcome(of: $0) }
		#expect(outcomes.map(\.differences) == [[]])
		#expect(outcomes.map(\.approvedEntries) == [[]])
		#expect(reports.filter { $0.root != "Root" }.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutAFilledSeamCallFromNodeRecords_whenAnotherDeclarationOfTheWorldIsReachedOnTwoRoutes() async throws {
		// `Root` builds a `Box` and a `Holder` that builds another, so `Box`'s `logger` is reached on two routes, whose `Logger`
		// reads `Root`'s `token` by value on one and the instance of `Holder`'s lazily instantiated `token` on the other, so
		// the declaration has two variants (`__safeDI_box`, `__safeDI_box_`), while the call of `Screen` that fills its hole is
		// reached on one: the call's records are made, as in a world whose every declaration is reached once.
		let modules = [
			Self.modulesCallingAFilledSeamTwoPlacesBelowTheRoot[0],
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
				"import Feature\n\n" + seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let outer: Outer", "@Instantiated let token: Token", "@Instantiated let box: Box", "@Instantiated let holder: Holder"]),
				"import Feature\n\n" + seamFixtureType(named: "Holder", isFinalClass: true, declarations: ["@Instantiated let token: LazilyInstantiated<Token>", "@Instantiated let box: Box"]),
				"import Feature\n\n" + seamFixtureType(named: "Box", isFinalClass: true, declarations: ["@Instantiated let logger: Logger"]),
				"import Feature\n\n" + seamFixtureType(named: "Logger", isFinalClass: true, declarations: ["@Received let token: Token"]),
				"import Feature\n\n" + seamFixtureType(named: "Token", isFinalClass: true, declarations: []),
				"import Feature\n\n" + seamFixtureType(named: "Outer", isFinalClass: true, declarations: ["@Instantiated let inner: Inner"]),
				"import Feature\n\n" + seamFixtureType(named: "Inner", isFinalClass: true, declarations: ["@Instantiated let screen: Screen"]),
				"""
				import Feature

				@Instantiable(fulfillingAdditionalTypes: [Api.self])
				public final class LiveApi: Api, Instantiable {
				    public init() {}
				}
				""",
			], dependencies: ["Feature"]),
		]
		let (output, reports) = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
				// Under the plugin, as `generate_laysOutAFilledSeamCallsDispatchersAsTheTreeDoes_whenTheCallIsTwoPlacesBelowTheRoot`.
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .swiftPackagePlugin, filesToDelete: &filesToDelete)
			}
		}
		#expect(output.modules["App"]?.generatedFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_apiBuilder_Screen() -> Screen.__safeDI_ApiCarrier<any Api> {
		            .init(detailBuilder: __safeDI_apiBuilder_Screen_Detail_Scope())
		        }
		        func __safeDI_apiBuilder_Screen_Detail_Scope() -> Screen.__safeDI_ApiCarrier_Detail<any Api> {
		            .init(api: {
		                let api: any Api = LiveApi()
		                return api
		            })
		        }
		        func __safeDI_inner() -> Inner {
		            func __safeDI_screen() -> Screen {
		                _ = Screen.__safeDI_Screen_1715FFCF39BF335A.self // If this line does not compile, add the SafeDI plugin to the target that declares Screen.
		                return Screen(__safeDI_apiBuilder: __safeDI_apiBuilder_Screen())
		            }
		            let screen: Screen = __safeDI_screen()
		            return Inner(screen: screen)
		        }
		        func __safeDI_outer() -> Outer {
		            let inner: Inner = __safeDI_inner()
		            return Outer(inner: inner)
		        }
		        let outer: Outer = __safeDI_outer()
		        let token = Token()
		        func __safeDI_box() -> Box {
		            let logger = Logger(token: token)
		            return Box(logger: logger)
		        }
		        let box: Box = __safeDI_box()
		        func __safeDI_token() -> Token {
		            Token()
		        }
		        func __safeDI_box_(token: LazilyInstantiated<Token>) -> Box {
		            let logger = Logger(token: token.instance)
		            return Box(logger: logger)
		        }
		        func __safeDI_holder() -> Holder {
		            let token = LazilyInstantiated<Token>(__safeDI_token)
		            let box: Box = __safeDI_box_(token: token)
		            return Holder(token: token, box: box)
		        }
		        let holder: Holder = __safeDI_holder()
		        self.init(outer: outer, token: token, box: box, holder: holder)
		    }
		}
		"""])
		let rootReports = reports.filter { $0.root == "Root" }
		#expect(rootReports.map(\.refusal) == [nil])
		#expect(rootReports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutAFilledSeamCallFromNodeRecords_whenTheWorldHoldsACycleTheCallIsNotOn() async throws {
		// `Root` also builds `aBuilder`, whose `A` and `B` instantiate each other through instantiators, a cycle of the world
		// that the call of `Screen`, which fills its hole, is not on: the call's records are made.
		let modules = [
			Self.modulesCallingAFilledSeamTwoPlacesBelowTheRoot[0],
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
				"import Feature\n\n" + seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let outer: Outer", "@Instantiated let aBuilder: Instantiator<A>"]),
				"import Feature\n\n" + seamFixtureType(named: "A", isFinalClass: true, declarations: ["@Instantiated let bBuilder: Instantiator<B>"]),
				"import Feature\n\n" + seamFixtureType(named: "B", isFinalClass: true, declarations: ["@Instantiated let aBuilder: Instantiator<A>"]),
				"import Feature\n\n" + seamFixtureType(named: "Outer", isFinalClass: true, declarations: ["@Instantiated let inner: Inner"]),
				"import Feature\n\n" + seamFixtureType(named: "Inner", isFinalClass: true, declarations: ["@Instantiated let screen: Screen"]),
				"""
				import Feature

				@Instantiable(fulfillingAdditionalTypes: [Api.self])
				public final class LiveApi: Api, Instantiable {
				    public init() {}
				}
				""",
			], dependencies: ["Feature"]),
		]
		let (output, reports) = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
				// Under the plugin, as `generate_laysOutAFilledSeamCallsDispatchersAsTheTreeDoes_whenTheCallIsTwoPlacesBelowTheRoot`.
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .swiftPackagePlugin, filesToDelete: &filesToDelete)
			}
		}
		#expect(output.modules["App"]?.generatedFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_apiBuilder_Screen() -> Screen.__safeDI_ApiCarrier<any Api> {
		            .init(detailBuilder: __safeDI_apiBuilder_Screen_Detail_Scope())
		        }
		        func __safeDI_apiBuilder_Screen_Detail_Scope() -> Screen.__safeDI_ApiCarrier_Detail<any Api> {
		            .init(api: {
		                let api: any Api = LiveApi()
		                return api
		            })
		        }
		        func __safeDI_inner() -> Inner {
		            func __safeDI_screen() -> Screen {
		                _ = Screen.__safeDI_Screen_1715FFCF39BF335A.self // If this line does not compile, add the SafeDI plugin to the target that declares Screen.
		                return Screen(__safeDI_apiBuilder: __safeDI_apiBuilder_Screen())
		            }
		            let screen: Screen = __safeDI_screen()
		            return Inner(screen: screen)
		        }
		        func __safeDI_outer() -> Outer {
		            let inner: Inner = __safeDI_inner()
		            return Outer(inner: inner)
		        }
		        let outer: Outer = __safeDI_outer()
		        func __safeDI_aBuilder() -> A {
		            let bBuilder = Instantiator<B>(__safeDI_bBuilder)
		            return A(bBuilder: bBuilder)
		        }
		        func __safeDI_bBuilder() -> B {
		            let aBuilder = Instantiator<A>(__safeDI_aBuilder)
		            return B(aBuilder: aBuilder)
		        }
		        let aBuilder = Instantiator<A>(__safeDI_aBuilder)
		        self.init(outer: outer, aBuilder: aBuilder)
		    }
		}
		"""])
		let rootReports = reports.filter { $0.root == "Root" }
		#expect(rootReports.map(\.refusal) == [nil])
		#expect(rootReports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsWhatAFillRequiresOfTheCallerBeforeTheCall_whenTheCallerDeclaresItAfterTheCallsParent() async throws {
		// `LiveApi`, which fills `Screen`'s hole, receives `logger`, which only `Root` declares, after `outer`, whose tree makes the
		// call two places down: the root builds `logger` first, as the tree does, so the fill's function can capture it.
		let modules = [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol Api {}",
				seamFixtureType(named: "Screen", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let api: any Api"]),
				seamFixtureType(named: "Logger", isFinalClass: true, declarations: []),
			], dependencies: []),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
				"import Feature\n\n" + seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let outer: Outer", "@Instantiated let logger: Logger"]),
				"import Feature\n\n" + seamFixtureType(named: "Outer", isFinalClass: true, declarations: ["@Instantiated let inner: Inner"]),
				"import Feature\n\n" + seamFixtureType(named: "Inner", isFinalClass: true, declarations: ["@Instantiated let screen: Screen"]),
				"""
				import Feature

				@Instantiable(fulfillingAdditionalTypes: [Api.self])
				public final class LiveApi: Api, Instantiable {
				    public init(logger: Logger) {
				        self.logger = logger
				    }

				    @Received let logger: Logger
				}
				""",
			], dependencies: ["Feature"]),
		]
		let (output, reports) = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
				// Under the plugin, as `generate_laysOutAFilledSeamCallsDispatchersAsTheTreeDoes_whenTheCallIsTwoPlacesBelowTheRoot`.
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .swiftPackagePlugin, filesToDelete: &filesToDelete)
			}
		}
		#expect(output.modules["App"]?.generatedFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public convenience init() {
		        let logger = Logger()
		        func __safeDI_inner() -> Inner {
		            func __safeDI_screen() -> Screen {
		                _ = Screen.__safeDI_Screen_AD974FF4533A0485.self // If this line does not compile, add the SafeDI plugin to the target that declares Screen.
		                func __safeDI_apiBuilder_Screen() -> Screen.__safeDI_ApiCarrier<any Api> {
		                    .init(api: {
		                        let api: any Api = LiveApi(logger: logger)
		                        return api
		                    })
		                }
		                return Screen(__safeDI_apiBuilder: __safeDI_apiBuilder_Screen())
		            }
		            let screen: Screen = __safeDI_screen()
		            return Inner(screen: screen)
		        }
		        func __safeDI_outer() -> Outer {
		            let inner: Inner = __safeDI_inner()
		            return Outer(inner: inner)
		        }
		        let outer: Outer = __safeDI_outer()
		        self.init(outer: outer, logger: logger)
		    }
		}
		"""])
		let rootReports = reports.filter { $0.root == "Root" }
		#expect(rootReports.map(\.refusal) == [nil])
		#expect(rootReports.map(\.isLaidOutFromNodeRecords) == [true])
		// The tree declares the call's functions at the root, as the type key does, so the two texts are equal and no entry
		// approves anything.
		let outcomes = rootReports.map { NodeRecordsChecks.outcome(of: $0) }
		#expect(outcomes.map(\.differences) == [[]])
		#expect(outcomes.map(\.approvedEntries) == [[]])
		#expect(reports.filter { $0.root != "Root" }.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_handsAReceiveOnlyIfAvailableBeneathAFillWhatTheFillBinds_whenOnlyTheSeamsPlaceCarriesIt() async throws {
		// `LiveApi` fills `Screen`'s hole and binds `logger`, which the hole's place carries and no scope of `Root` declares.
		// `Badge`, which `LiveApi` builds, receives `logger` only if available: the fill's function declares what it binds
		// (`FilledCallRecords.Fill.outerDeclarations`), so the walk finds `logger` declared above `Badge` and it is handed
		// `logger`, as the tree hands it, not `nil`.
		let modules = [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol Api {}",
				seamFixtureType(named: "Logger", isFinalClass: true, declarations: []),
				seamFixtureType(named: "Screen", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let logger: Logger", "@Instantiated public let api: any Api"]),
			], dependencies: []),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
				"import Feature\n\n" + seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let outer: Outer"]),
				"import Feature\n\n" + seamFixtureType(named: "Outer", isFinalClass: true, declarations: ["@Instantiated let inner: Inner"]),
				"import Feature\n\n" + seamFixtureType(named: "Inner", isFinalClass: true, declarations: ["@Instantiated let screen: Screen"]),
				"""
				import Feature

				@Instantiable(fulfillingAdditionalTypes: [Api.self])
				public final class LiveApi: Api, Instantiable {
				    public init(logger: Logger, badge: Badge) {
				        self.logger = logger
				        self.badge = badge
				    }

				    @Received let logger: Logger
				    @Instantiated let badge: Badge
				}

				@Instantiable
				public final class Badge: Instantiable {
				    public init(logger: Logger?) {
				        self.logger = logger
				    }

				    @Received(onlyIfAvailable: true) let logger: Logger?
				}
				""",
			], dependencies: ["Feature"]),
		]
		let (output, reports) = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
				// Under the plugin, as `generate_laysOutAFilledSeamCallsDispatchersAsTheTreeDoes_whenTheCallIsTwoPlacesBelowTheRoot`.
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .swiftPackagePlugin, filesToDelete: &filesToDelete)
			}
		}
		#expect(output.modules["App"]?.generatedFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_apiBuilder_Screen_api(_ scope_logger: Logger) -> any Api {
		            let logger = scope_logger
		            func __safeDI_api() -> LiveApi {
		                let badge = Badge(logger: logger)
		                return LiveApi(logger: logger, badge: badge)
		            }
		            let api: any Api = __safeDI_api()
		            return api
		        }
		        func __safeDI_apiBuilder_Screen() -> Screen.__safeDI_ApiCarrier<any Api> {
		            .init(api: { scope_logger in __safeDI_apiBuilder_Screen_api(scope_logger) })
		        }
		        func __safeDI_inner() -> Inner {
		            func __safeDI_screen() -> Screen {
		                _ = Screen.__safeDI_Screen_35D4258E0AFCC0F4.self // If this line does not compile, add the SafeDI plugin to the target that declares Screen.
		                return Screen(__safeDI_apiBuilder: __safeDI_apiBuilder_Screen())
		            }
		            let screen: Screen = __safeDI_screen()
		            return Inner(screen: screen)
		        }
		        func __safeDI_outer() -> Outer {
		            let inner: Inner = __safeDI_inner()
		            return Outer(inner: inner)
		        }
		        let outer: Outer = __safeDI_outer()
		        self.init(outer: outer)
		    }
		}
		"""])
		let rootReports = reports.filter { $0.root == "Root" }
		#expect(rootReports.map(\.refusal) == [nil])
		#expect(rootReports.map(\.isLaidOutFromNodeRecords) == [true])
		// The tree declares the call's functions at the root, as the type key does, so the two texts are equal and no entry
		// approves anything.
		let outcomes = rootReports.map { NodeRecordsChecks.outcome(of: $0) }
		#expect(outcomes.map(\.differences) == [[]])
		#expect(outcomes.map(\.approvedEntries) == [[]])
		#expect(reports.filter { $0.root != "Root" }.flatMap(\.differences) == [])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_marksAFilledCallsDispatchersSendable_whenTheCallIsBuiltInItsOwnSendableFunction() async throws {
		// `Root` builds `Screen` through a `SendableInstantiator`, so the call is made inside a `@Sendable` function: the
		// call's dispatchers, which the root declares, are `@Sendable`, as the tree's are.
		let modules = [Self.modulesCallingAFilledSeamTwoPlacesBelowTheRoot[0], ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
			"import Feature\n\n" + seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let screenBuilder: SendableInstantiator<Screen>"]),
			"""
			import Feature

			@Instantiable(fulfillingAdditionalTypes: [Api.self])
			public final class LiveApi: Api, Instantiable {
			    public init() {}
			}
			""",
		], dependencies: ["Feature"])]
		let (output, _) = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .swiftPackagePlugin, filesToDelete: &filesToDelete)
			}
		}
		#expect(output.modules["App"]?.generatedFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public convenience init() {
		        @Sendable nonisolated func __safeDI_apiBuilder_Screen() -> Screen.__safeDI_ApiCarrier<any Api> {
		            .init(detailBuilder: __safeDI_apiBuilder_Screen_Detail_Scope())
		        }
		        @Sendable nonisolated func __safeDI_apiBuilder_Screen_Detail_Scope() -> Screen.__safeDI_ApiCarrier_Detail<any Api> {
		            .init(api: {
		                let api: any Api = LiveApi()
		                return api
		            })
		        }
		        @Sendable nonisolated func __safeDI_screenBuilder() -> Screen {
		            _ = Screen.__safeDI_Screen_1715FFCF39BF335A.self // If this line does not compile, add the SafeDI plugin to the target that declares Screen.
		            return Screen(__safeDI_apiBuilder: __safeDI_apiBuilder_Screen())
		        }
		        let screenBuilder = SendableInstantiator<Screen>(__safeDI_screenBuilder)
		        self.init(screenBuilder: screenBuilder)
		    }
		}
		"""])
	}

	@Test(arguments: ["", "@MainActor\n"])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutTheTreesText_whenACallsFunctionIsMarkedSendableAtTheRoot(rootAttribute: String) async throws {
		// `Root` builds `Outer` through a `SendableInstantiator`: the tree and the type key both declare `Inner`'s function at
		// the root, marked `@Sendable` as the function that calls it requires, whose code compiles under a root of either
		// isolation.
		let modules = [Self.modulesCallingAFilledSeamTwoPlacesBelowTheRoot[0], ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
			"import Feature\n\n" + rootAttribute + seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let outerBuilder: SendableInstantiator<Outer>"]),
			"import Feature\n\n" + seamFixtureType(named: "Outer", isFinalClass: true, declarations: ["@Instantiated let inner: Inner"]),
			"import Feature\n\n" + seamFixtureType(named: "Inner", isFinalClass: true, declarations: ["@Instantiated let screen: Screen"]),
			"""
			import Feature

			@Instantiable(fulfillingAdditionalTypes: [Api.self])
			public final class LiveApi: Api, Instantiable {
			    public init() {}
			}
			""",
		], dependencies: ["Feature"])]
		let (output, _) = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .swiftPackagePlugin, filesToDelete: &filesToDelete)
			}
		}
		#expect(output.modules["App"]?.generatedFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public convenience init() {
		        @Sendable nonisolated func __safeDI_apiBuilder_Screen() -> Screen.__safeDI_ApiCarrier<any Api> {
		            .init(detailBuilder: __safeDI_apiBuilder_Screen_Detail_Scope())
		        }
		        @Sendable nonisolated func __safeDI_apiBuilder_Screen_Detail_Scope() -> Screen.__safeDI_ApiCarrier_Detail<any Api> {
		            .init(api: {
		                let api: any Api = LiveApi()
		                return api
		            })
		        }
		        @Sendable nonisolated func __safeDI_inner() -> Inner {
		            func __safeDI_screen() -> Screen {
		                _ = Screen.__safeDI_Screen_1715FFCF39BF335A.self // If this line does not compile, add the SafeDI plugin to the target that declares Screen.
		                return Screen(__safeDI_apiBuilder: __safeDI_apiBuilder_Screen())
		            }
		            let screen: Screen = __safeDI_screen()
		            return Inner(screen: screen)
		        }
		        @Sendable nonisolated func __safeDI_outerBuilder() -> Outer {
		            let inner: Inner = __safeDI_inner()
		            return Outer(inner: inner)
		        }
		        let outerBuilder = SendableInstantiator<Outer>(__safeDI_outerBuilder)
		        self.init(outerBuilder: outerBuilder)
		    }
		}
		"""])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutAFillTheRootDeclaresOnce_whenTheFillReadsNothingOfTheCaller() async throws {
		// `LiveApi`, which fills `Screen`'s hole, builds `Job` through an `Instantiator` and reads nothing of `Root`: its fill is
		// a function of what it is handed alone, which the root declares once for every call, as the tree does.
		let (output, reports) = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
				try await executeSafeDIToolMultiModuleTest(modules: Self.modulesFillingWithJobBuilder(roots: ["@Instantiated let screen: Screen"], seams: ["Screen"]), integration: .swiftPackagePlugin, filesToDelete: &filesToDelete)
			}
		}
		#expect(output.modules["App"]?.generatedFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_apiBuilder_Screen_api() -> any Api {
		            func __safeDI_api() -> LiveApi {
		                func __safeDI_jobBuilder() -> Job {
		                    Job()
		                }
		                let jobBuilder = Instantiator<Job>(__safeDI_jobBuilder)
		                return LiveApi(jobBuilder: jobBuilder)
		            }
		            let api: any Api = __safeDI_api()
		            return api
		        }
		        func __safeDI_apiBuilder_Screen() -> Screen.__safeDI_ApiCarrier<any Api> {
		            .init(api: { __safeDI_apiBuilder_Screen_api() })
		        }
		        func __safeDI_screen() -> Screen {
		            _ = Screen.__safeDI_Screen_AD974FF4533A0485.self // If this line does not compile, add the SafeDI plugin to the target that declares Screen.
		            return Screen(__safeDI_apiBuilder: __safeDI_apiBuilder_Screen())
		        }
		        let screen: Screen = __safeDI_screen()
		        self.init(screen: screen)
		    }
		}
		"""])
		let rootReports = reports.filter { $0.root == "Root" }
		#expect(rootReports.map(\.refusal) == [nil])
		#expect(rootReports.map(\.isLaidOutFromNodeRecords) == [true])
		let outcomes = rootReports.map { NodeRecordsChecks.outcome(of: $0) }
		#expect(outcomes.map(\.differences) == [[]])
		#expect(outcomes.map(\.approvedEntries) == [[]])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromNodeRecords_whenTwoCallsFillsTheRootDeclaresOnceWriteOneBody() async throws {
		// `Root` calls `ScreenA` and `ScreenB`, and `LiveApi` fills each one's hole with one body, which the root declares once
		// more, named by its text in the path key's layout: the records spell each fill's call of it by the tree's own rule.
		let (output, reports) = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
				try await executeSafeDIToolMultiModuleTest(modules: Self.modulesFillingWithJobBuilder(roots: ["@Instantiated let screenA: ScreenA", "@Instantiated let screenB: ScreenB"], seams: ["ScreenA", "ScreenB"]), integration: .swiftPackagePlugin, filesToDelete: &filesToDelete)
			}
		}
		#expect(output.modules["App"]?.generatedFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_apiBuilder_ScreenA_api() -> any Api {
		            return __safeDI_fillBody_831851C0B831CC01()
		        }
		        func __safeDI_fillBody_831851C0B831CC01() -> any Api {
		            func __safeDI_jobBuilder() -> Job {
		                Job()
		            }
		            func __safeDI_api() -> LiveApi {
		                let jobBuilder = Instantiator<Job>(__safeDI_jobBuilder)
		                return LiveApi(jobBuilder: jobBuilder)
		            }
		            let api: any Api = __safeDI_api()
		            return api
		        }
		        func __safeDI_apiBuilder_ScreenA() -> ScreenA.__safeDI_ApiCarrier<any Api> {
		            .init(api: { __safeDI_apiBuilder_ScreenA_api() })
		        }
		        func __safeDI_apiBuilder_ScreenB_api() -> any Api {
		            return __safeDI_fillBody_831851C0B831CC01()
		        }
		        func __safeDI_apiBuilder_ScreenB() -> ScreenB.__safeDI_ApiCarrier<any Api> {
		            .init(api: { __safeDI_apiBuilder_ScreenB_api() })
		        }
		        func __safeDI_screenA() -> ScreenA {
		            _ = ScreenA.__safeDI_ScreenA_D088A409740E320E.self // If this line does not compile, add the SafeDI plugin to the target that declares ScreenA.
		            return ScreenA(__safeDI_apiBuilder: __safeDI_apiBuilder_ScreenA())
		        }
		        let screenA: ScreenA = __safeDI_screenA()
		        func __safeDI_screenB() -> ScreenB {
		            _ = ScreenB.__safeDI_ScreenB_C6124ABC96D5BF7D.self // If this line does not compile, add the SafeDI plugin to the target that declares ScreenB.
		            return ScreenB(__safeDI_apiBuilder: __safeDI_apiBuilder_ScreenB())
		        }
		        let screenB: ScreenB = __safeDI_screenB()
		        self.init(screenA: screenA, screenB: screenB)
		    }
		}
		"""])
		let rootReports = reports.filter { $0.root == "Root" }
		#expect(rootReports.map(\.refusal) == [nil])
		#expect(rootReports.map(\.isLaidOutFromNodeRecords) == [true])
		let outcomes = rootReports.map { NodeRecordsChecks.outcome(of: $0) }
		#expect(outcomes.map(\.differences) == [[]])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromNodeRecords_whenRootsCallFillsNoPlaceAndHandsPlaceOnlyIfAvailableNilLevels() async throws {
		// `Screen`'s only hole, `tracker`, is optional and nothing fills it, so the root's call fills no place and, having no
		// builder to pass up, hands the levels built from a builder that returns `nil`, which the records spell as the tree does.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolMultiModuleTest(modules: [
				ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
					"public protocol Tracker {}",
					seamFixtureType(named: "Screen", isSeam: true, isFinalClass: true, declarations: ["@Instantiated(onlyIfAvailable: true) public let tracker: (any Tracker)?"]),
				], dependencies: []),
				ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
					"import Feature\n\n" + seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let screen: Screen"]),
				], dependencies: ["Feature"]),
			], integration: .swiftPackagePlugin, filesToDelete: &filesToDelete)
		}
		#expect(output.modules["App"]?.generatedFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_screen() -> Screen {
		            _ = Screen.__safeDI_Screen_991040AB0ACD0127.self // If this line does not compile, add the SafeDI plugin to the target that declares Screen.
		            return Screen(__safeDI_trackerOptionalBuilder: {
		                @Sendable nonisolated func __safeDI_noScope_Screen_SafeDICarrierScope_TrackerOptional<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> Screen.__safeDI_TrackerOptionalCarrier<__safeDI_Built> {
		                    .init(tracker: { __safeDI_builder() })
		                }
		                return __safeDI_noScope_Screen_SafeDICarrierScope_TrackerOptional({ nil })
		            }())
		        }
		        let screen: Screen = __safeDI_screen()
		        self.init(screen: screen)
		    }
		}
		"""])
		let rootReports = reports.filter { $0.root == "Root" }
		#expect(rootReports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(rootReports.map(\.refusal) == [nil])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromNodeRecords_whenRootsCallFillsNoPlaceBesideCycleOpenedInBothFamilies() async throws {
		// `generate_laysOutRootFromNodeRecords_whenRootsCallFillsNoPlaceAndHandsPlaceOnlyIfAvailableNilLevels` with `Mid` beside
		// `screen`, whose cycle today's tree writes once per family: the records lay the root out, one `@Sendable` function of
		// `Step` serving both builders, and its call of `Screen` hands the levels built from a builder that returns `nil`.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolMultiModuleTest(modules: [
				ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
					"public protocol Tracker {}",
					seamFixtureType(named: "Screen", isSeam: true, isFinalClass: true, declarations: ["@Instantiated(onlyIfAvailable: true) public let tracker: (any Tracker)?"]),
				], dependencies: []),
				ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
					"import Feature\n\n" + seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let screen: Screen", "@Instantiated let mid: Mid"]),
				] + Self.typesOpeningOneCycleInBothFamilies, dependencies: ["Feature"]),
			], integration: .swiftPackagePlugin, filesToDelete: &filesToDelete)
		}
		#expect(output.modules["App"]?.generatedFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_screen() -> Screen {
		            _ = Screen.__safeDI_Screen_991040AB0ACD0127.self // If this line does not compile, add the SafeDI plugin to the target that declares Screen.
		            return Screen(__safeDI_trackerOptionalBuilder: {
		                @Sendable nonisolated func __safeDI_noScope_Screen_SafeDICarrierScope_TrackerOptional<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> Screen.__safeDI_TrackerOptionalCarrier<__safeDI_Built> {
		                    .init(tracker: { __safeDI_builder() })
		                }
		                return __safeDI_noScope_Screen_SafeDICarrierScope_TrackerOptional({ nil })
		            }())
		        }
		        let screen: Screen = __safeDI_screen()
		        @Sendable nonisolated func __safeDI_stepBuilder() -> Step {
		            let detailBuilder = Instantiator<Detail>(__safeDI_detailBuilder)
		            return Step(detailBuilder: detailBuilder)
		        }
		        @Sendable nonisolated func __safeDI_detailBuilder() -> Detail {
		            let stepBuilder = Instantiator<Step>(__safeDI_stepBuilder)
		            return Detail(stepBuilder: stepBuilder)
		        }
		        func __safeDI_mid() -> Mid {
		            let stepBuilder = Instantiator<Step>(__safeDI_stepBuilder)
		            let sendableStepBuilder = SendableInstantiator<Step>(__safeDI_stepBuilder)
		            return Mid(stepBuilder: stepBuilder, sendableStepBuilder: sendableStepBuilder)
		        }
		        let mid: Mid = __safeDI_mid()
		        self.init(screen: screen, mid: mid)
		    }
		}
		"""])
		let rootReports = reports.filter { $0.root == "Root" }
		#expect(rootReports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(rootReports.map(\.refusal) == [nil])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromNodeRecords_whenFilledCallPassesBuilderOfPlaceOnlyIfAvailableBesideCycleOpenedInBothFamilies() async throws {
		// `generate_laysOutRootFromNodeRecords_whenAFilledCallPassesABuilderOfAPlaceOnlyIfAvailableNoFillReaches` with `Mid`
		// beside `screen`, whose cycle today's tree writes once per family: the records lay the root out, one `@Sendable`
		// function of `Step` serving both builders, and hand the builder of `tracker` the levels built from a builder that
		// returns `nil`.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolMultiModuleTest(modules: Self.modulesFillingWithJobBuilder(roots: ["@Instantiated let screen: Screen", "@Instantiated let mid: Mid"], seams: ["Screen"], seamDeclarations: ["@Instantiated(onlyIfAvailable: true) public let tracker: (any Tracker)?"], appTypes: Self.typesOpeningOneCycleInBothFamilies), integration: .swiftPackagePlugin, filesToDelete: &filesToDelete)
		}
		#expect(output.modules["App"]?.generatedFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_apiBuilder_Screen_api() -> any Api {
		            func __safeDI_api() -> LiveApi {
		                func __safeDI_jobBuilder() -> Job {
		                    Job()
		                }
		                let jobBuilder = Instantiator<Job>(__safeDI_jobBuilder)
		                return LiveApi(jobBuilder: jobBuilder)
		            }
		            let api: any Api = __safeDI_api()
		            return api
		        }
		        func __safeDI_apiBuilder_Screen() -> Screen.__safeDI_ApiCarrier<any Api> {
		            .init(api: { __safeDI_apiBuilder_Screen_api() })
		        }
		        func __safeDI_screen() -> Screen {
		            _ = Screen.__safeDI_Screen_0EB18AC92DCC6400.self // If this line does not compile, add the SafeDI plugin to the target that declares Screen.
		            return Screen(__safeDI_apiBuilder: __safeDI_apiBuilder_Screen(), __safeDI_trackerOptionalBuilder: {
		                @Sendable nonisolated func __safeDI_noScope_Screen_SafeDICarrierScope_TrackerOptional<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> Screen.__safeDI_TrackerOptionalCarrier<__safeDI_Built> {
		                    .init(tracker: { _ in __safeDI_builder() })
		                }
		                return __safeDI_noScope_Screen_SafeDICarrierScope_TrackerOptional({ nil })
		            }())
		        }
		        let screen: Screen = __safeDI_screen()
		        @Sendable nonisolated func __safeDI_stepBuilder() -> Step {
		            let detailBuilder = Instantiator<Detail>(__safeDI_detailBuilder)
		            return Step(detailBuilder: detailBuilder)
		        }
		        @Sendable nonisolated func __safeDI_detailBuilder() -> Detail {
		            let stepBuilder = Instantiator<Step>(__safeDI_stepBuilder)
		            return Detail(stepBuilder: stepBuilder)
		        }
		        func __safeDI_mid() -> Mid {
		            let stepBuilder = Instantiator<Step>(__safeDI_stepBuilder)
		            let sendableStepBuilder = SendableInstantiator<Step>(__safeDI_stepBuilder)
		            return Mid(stepBuilder: stepBuilder, sendableStepBuilder: sendableStepBuilder)
		        }
		        let mid: Mid = __safeDI_mid()
		        self.init(screen: screen, mid: mid)
		    }
		}
		"""])
		let rootReports = reports.filter { $0.root == "Root" }
		#expect(rootReports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(rootReports.map(\.refusal) == [nil])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromNodeRecords_whenAFilledCallPassesABuilderOfAPlaceOnlyIfAvailableNoFillReaches() async throws {
		// `Screen`'s hole `tracker` is optional and nothing fills it, so the call hands its builder the levels built from a
		// builder that returns `nil`, which the records spell as the tree does (`LevelsWithoutScope.passingNil`).
		let (output, reports) = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
				try await executeSafeDIToolMultiModuleTest(modules: Self.modulesFillingWithJobBuilder(roots: ["@Instantiated let screen: Screen"], seams: ["Screen"], seamDeclarations: ["@Instantiated(onlyIfAvailable: true) public let tracker: (any Tracker)?"]), integration: .swiftPackagePlugin, filesToDelete: &filesToDelete)
			}
		}
		#expect(output.modules["App"]?.generatedFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_apiBuilder_Screen_api() -> any Api {
		            func __safeDI_api() -> LiveApi {
		                func __safeDI_jobBuilder() -> Job {
		                    Job()
		                }
		                let jobBuilder = Instantiator<Job>(__safeDI_jobBuilder)
		                return LiveApi(jobBuilder: jobBuilder)
		            }
		            let api: any Api = __safeDI_api()
		            return api
		        }
		        func __safeDI_apiBuilder_Screen() -> Screen.__safeDI_ApiCarrier<any Api> {
		            .init(api: { __safeDI_apiBuilder_Screen_api() })
		        }
		        func __safeDI_screen() -> Screen {
		            _ = Screen.__safeDI_Screen_0EB18AC92DCC6400.self // If this line does not compile, add the SafeDI plugin to the target that declares Screen.
		            return Screen(__safeDI_apiBuilder: __safeDI_apiBuilder_Screen(), __safeDI_trackerOptionalBuilder: {
		                @Sendable nonisolated func __safeDI_noScope_Screen_SafeDICarrierScope_TrackerOptional<__safeDI_Built>(_ __safeDI_builder: @escaping () -> __safeDI_Built) -> Screen.__safeDI_TrackerOptionalCarrier<__safeDI_Built> {
		                    .init(tracker: { _ in __safeDI_builder() })
		                }
		                return __safeDI_noScope_Screen_SafeDICarrierScope_TrackerOptional({ nil })
		            }())
		        }
		        let screen: Screen = __safeDI_screen()
		        self.init(screen: screen)
		    }
		}
		"""])
		let rootReports = reports.filter { $0.root == "Root" }
		#expect(rootReports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(rootReports.map(\.refusal) == [nil])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutAFillAsTheSeamCallItIs_whenTheFillsNodeCallsASeamPassingItNoBuilder() async throws {
		// `LiveApi`, which fills `Screen`'s hole, is `Impl`'s seam: the fill's node is a call of it, with its guard line, as
		// the tree writes it.
		let (output, reports) = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
				try await executeSafeDIToolMultiModuleTest(modules: Self.modulesFillingWithASeam(seamDeclarations: []), integration: .swiftPackagePlugin, filesToDelete: &filesToDelete)
			}
		}
		#expect(output.modules["App"]?.generatedFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif
		#if canImport(Impl)
		import Impl
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_apiBuilder_Screen_api() -> any Api {
		            func __safeDI_api() -> LiveApi {
		                _ = LiveApi.__safeDI_LiveApi_CBF29CE484222325.self // If this line does not compile, add the SafeDI plugin to the target that declares LiveApi.
		                return LiveApi()
		            }
		            let api: any Api = __safeDI_api()
		            return api
		        }
		        func __safeDI_apiBuilder_Screen() -> Screen.__safeDI_ApiCarrier<any Api> {
		            .init(api: { __safeDI_apiBuilder_Screen_api() })
		        }
		        func __safeDI_screen() -> Screen {
		            _ = Screen.__safeDI_Screen_AD974FF4533A0485.self // If this line does not compile, add the SafeDI plugin to the target that declares Screen.
		            return Screen(__safeDI_apiBuilder: __safeDI_apiBuilder_Screen())
		        }
		        let screen: Screen = __safeDI_screen()
		        self.init(screen: screen)
		    }
		}
		"""])
		let rootReports = reports.filter { $0.root == "Root" }
		#expect(rootReports.map(\.refusal) == [nil])
		#expect(rootReports.map(\.isLaidOutFromNodeRecords) == [true])
		let outcomes = rootReports.map { NodeRecordsChecks.outcome(of: $0) }
		#expect(outcomes.map(\.differences) == [[]])
		#expect(outcomes.map(\.approvedEntries) == [[]])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutACallInsideAFill_whenAChildOfTheInnerFillReceivesItsPlaceOnlyIfAvailable() async throws {
		// As `…whenItReachesNoLevelOfAnEnclosingCall`, and `LiveTracker`, which fills `Panel`'s hole inside `Screen`'s fill,
		// builds `TrackerProbe`, which receives `tracker` only if available: the fill of `Screen` reads no `tracker` of its
		// caller's, so records declare both calls' functions at the root's top as the tree does.
		let (output, reports) = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
				try await executeSafeDIToolMultiModuleTest(modules: Self.modulesFillingWithACallInsideTheFill(panelCallsScreen: false, trackerProbeReadsTracker: true), integration: .swiftPackagePlugin, filesToDelete: &filesToDelete)
			}
		}
		#expect(output.modules["App"]?.generatedFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_apiBuilder_Screen_api() -> any Api {
		            func __safeDI_api() -> LiveApi {
		                func __safeDI_panel() -> Panel {
		                    _ = Panel.__safeDI_Panel_394BE542AE6E8D29.self // If this line does not compile, add the SafeDI plugin to the target that declares Panel.
		                    return Panel(__safeDI_trackerBuilder: __safeDI_trackerBuilder_Panel())
		                }
		                let panel: Panel = __safeDI_panel()
		                return LiveApi(panel: panel)
		            }
		            let api: any Api = __safeDI_api()
		            return api
		        }
		        func __safeDI_trackerBuilder_Panel_tracker() -> any Tracker {
		            func __safeDI_tracker() -> LiveTracker {
		                let probe = TrackerProbe(tracker: nil)
		                return LiveTracker(probe: probe)
		            }
		            let tracker: any Tracker = __safeDI_tracker()
		            return tracker
		        }
		        func __safeDI_trackerBuilder_Panel() -> Panel.__safeDI_TrackerCarrier<any Tracker> {
		            .init(tracker: { __safeDI_trackerBuilder_Panel_tracker() })
		        }
		        func __safeDI_apiBuilder_Screen() -> Screen.__safeDI_ApiCarrier<any Api> {
		            .init(api: { __safeDI_apiBuilder_Screen_api() })
		        }
		        func __safeDI_screen() -> Screen {
		            _ = Screen.__safeDI_Screen_AD974FF4533A0485.self // If this line does not compile, add the SafeDI plugin to the target that declares Screen.
		            return Screen(__safeDI_apiBuilder: __safeDI_apiBuilder_Screen())
		        }
		        let screen: Screen = __safeDI_screen()
		        self.init(screen: screen)
		    }
		}
		"""])
		#expect(reports.filter { $0.root == "Root" }.map(\.refusal) == [nil])
		#expect(reports.filter { $0.root == "Root" }.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(reports.filter { $0.root == "Root" }.map(\.differences) == [[]])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutACallInsideAFill_whenItReachesNoLevelOfAnEnclosingCall() async throws {
		// `LiveApi`, which fills `Screen`'s hole, builds `Panel`, a seam whose hole `tracker` `LiveTracker` fills: the call of
		// `Panel` inside the fill reaches no level of `Screen`, so records lay out both calls as the tree writes them.
		let (output, reports) = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
				try await executeSafeDIToolMultiModuleTest(modules: Self.modulesFillingWithACallInsideTheFill(panelCallsScreen: false), integration: .swiftPackagePlugin, filesToDelete: &filesToDelete)
			}
		}
		#expect(output.modules["App"]?.generatedFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_apiBuilder_Screen_api() -> any Api {
		            func __safeDI_api() -> LiveApi {
		                func __safeDI_panel() -> Panel {
		                    _ = Panel.__safeDI_Panel_394BE542AE6E8D29.self // If this line does not compile, add the SafeDI plugin to the target that declares Panel.
		                    return Panel(__safeDI_trackerBuilder: __safeDI_trackerBuilder_Panel())
		                }
		                let panel: Panel = __safeDI_panel()
		                return LiveApi(panel: panel)
		            }
		            let api: any Api = __safeDI_api()
		            return api
		        }
		        func __safeDI_trackerBuilder_Panel() -> Panel.__safeDI_TrackerCarrier<any Tracker> {
		            .init(tracker: {
		                let tracker: any Tracker = LiveTracker()
		                return tracker
		            })
		        }
		        func __safeDI_apiBuilder_Screen() -> Screen.__safeDI_ApiCarrier<any Api> {
		            .init(api: { __safeDI_apiBuilder_Screen_api() })
		        }
		        func __safeDI_screen() -> Screen {
		            _ = Screen.__safeDI_Screen_AD974FF4533A0485.self // If this line does not compile, add the SafeDI plugin to the target that declares Screen.
		            return Screen(__safeDI_apiBuilder: __safeDI_apiBuilder_Screen())
		        }
		        let screen: Screen = __safeDI_screen()
		        self.init(screen: screen)
		    }
		}
		"""])
		let rootReports = reports.filter { $0.root == "Root" }
		#expect(rootReports.map(\.refusal) == [nil])
		#expect(rootReports.map(\.isLaidOutFromNodeRecords) == [true])
		let outcomes = rootReports.map { NodeRecordsChecks.outcome(of: $0) }
		#expect(outcomes.map(\.differences) == [[]])
		#expect(outcomes.map(\.approvedEntries) == [[]])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromNodeRecords_whenACallInsideAFillReachesALevelOfTheEnclosingCall() async throws {
		// `Panel`, which `LiveApi`'s fill of `Screen`'s hole builds, builds `Screen` again through an instantiator: the call of
		// `Screen` inside the fill reaches `Screen`'s own level, so it passes the enclosing call's dispatcher of that level by
		// name, as the tree does, and builds the fill no second time.
		let (output, reports) = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
				try await executeSafeDIToolMultiModuleTest(modules: Self.modulesFillingWithACallInsideTheFill(panelCallsScreen: true), integration: .swiftPackagePlugin, filesToDelete: &filesToDelete)
			}
		}
		#expect(output.modules["App"]?.generatedFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_apiBuilder_Screen_api() -> any Api {
		            func __safeDI_api() -> LiveApi {
		                func __safeDI_panel() -> Panel {
		                    _ = Panel.__safeDI_Panel_37AEE1E7F79FA07D.self // If this line does not compile, add the SafeDI plugin to the target that declares Panel.
		                    return Panel(__safeDI_apiBuilder: __safeDI_apiBuilder_Panel(), __safeDI_trackerBuilder: __safeDI_trackerBuilder_Panel())
		                }
		                let panel: Panel = __safeDI_panel()
		                return LiveApi(panel: panel)
		            }
		            let api: any Api = __safeDI_api()
		            return api
		        }
		        func __safeDI_apiBuilder_Panel() -> Panel.__safeDI_ApiCarrier<any Api> {
		            .init(screenBuilder: __safeDI_apiBuilder_Screen())
		        }
		        func __safeDI_trackerBuilder_Panel() -> Panel.__safeDI_TrackerCarrier<any Tracker> {
		            .init(tracker: { scope_screenBuilder in
		                let tracker: any Tracker = LiveTracker()
		                return tracker
		            })
		        }
		        func __safeDI_apiBuilder_Screen() -> Screen.__safeDI_ApiCarrier<any Api> {
		            .init(api: { __safeDI_apiBuilder_Screen_api() })
		        }
		        func __safeDI_screen() -> Screen {
		            _ = Screen.__safeDI_Screen_AD974FF4533A0485.self // If this line does not compile, add the SafeDI plugin to the target that declares Screen.
		            return Screen(__safeDI_apiBuilder: __safeDI_apiBuilder_Screen())
		        }
		        let screen: Screen = __safeDI_screen()
		        self.init(screen: screen)
		    }
		}
		"""])
		let rootReports = reports.filter { $0.root == "Root" }
		#expect(rootReports.map(\.refusal) == [nil])
		#expect(rootReports.map(\.isLaidOutFromNodeRecords) == [true])
		let outcomes = rootReports.map { NodeRecordsChecks.outcome(of: $0) }
		#expect(outcomes.map(\.differences) == [[]])
		#expect(outcomes.map(\.approvedEntries) == [[]])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromNodeRecords_whenACallInsideAFillTheRootWouldDeclareAtItsTopNamesAFunctionTheEnclosingCallDeclaresInItsBody() async throws {
		// `LiveLogger`, `Screen`'s other fill, reads the root's `token`, so the call of `Screen` declares that fill and its
		// dispatcher in its body, which the fill of `api`, a function of what it is handed alone, could not reach from the
		// root's top: the call of `Panel` inside that fill names them, so the call of `Screen` declares the fill of `api` in
		// its body too.
		let (output, reports) = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
				try await executeSafeDIToolMultiModuleTest(modules: Self.modulesFillingWithACallInsideTheFill(panelCallsScreen: true, screenLoggerReadsToken: true), integration: .swiftPackagePlugin, filesToDelete: &filesToDelete)
			}
		}
		#expect(output.modules["App"]?.generatedFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_trackerBuilder_Panel() -> Panel.__safeDI_TrackerCarrier<any Tracker> {
		            .init(tracker: { scope_screenBuilder in
		                let tracker: any Tracker = LiveTracker()
		                return tracker
		            })
		        }
		        let token = Token()
		        func __safeDI_screen() -> Screen {
		            _ = Screen.__safeDI_Screen_F19515253E70660A.self // If this line does not compile, add the SafeDI plugin to the target that declares Screen.
		            func __safeDI_apiBuilder_Screen_api() -> any Api {
		                func __safeDI_api() -> LiveApi {
		                    func __safeDI_panel() -> Panel {
		                        _ = Panel.__safeDI_Panel_8F843FD8B2C8B3C0.self // If this line does not compile, add the SafeDI plugin to the target that declares Panel.
		                        func __safeDI_apiBuilder_Panel() -> Panel.__safeDI_ApiCarrier<any Api> {
		                            .init(screenBuilder: __safeDI_apiBuilder_Screen())
		                        }
		                        func __safeDI_loggerBuilder_Panel() -> Panel.__safeDI_LoggerCarrier<any Logger> {
		                            .init(screenBuilder: __safeDI_loggerBuilder_Screen())
		                        }
		                        return Panel(__safeDI_apiBuilder: __safeDI_apiBuilder_Panel(), __safeDI_loggerBuilder: __safeDI_loggerBuilder_Panel(), __safeDI_trackerBuilder: __safeDI_trackerBuilder_Panel())
		                    }
		                    let panel: Panel = __safeDI_panel()
		                    return LiveApi(panel: panel)
		                }
		                let api: any Api = __safeDI_api()
		                return api
		            }
		            func __safeDI_apiBuilder_Screen() -> Screen.__safeDI_ApiCarrier<any Api> {
		                .init(api: { __safeDI_apiBuilder_Screen_api() })
		            }
		            func __safeDI_loggerBuilder_Screen() -> Screen.__safeDI_LoggerCarrier<any Logger> {
		                .init(logger: { scope_api in
		                    let logger: any Logger = LiveLogger(token: token)
		                    return logger
		                })
		            }
		            return Screen(__safeDI_apiBuilder: __safeDI_apiBuilder_Screen(), __safeDI_loggerBuilder: __safeDI_loggerBuilder_Screen())
		        }
		        let screen: Screen = __safeDI_screen()
		        self.init(token: token, screen: screen)
		    }
		}
		"""])
		let rootReports = reports.filter { $0.root == "Root" }
		#expect(rootReports.map(\.refusal) == [nil])
		#expect(rootReports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromNodeRecords_whenACallInsideAFillNamesAFunctionTheEnclosingCallDeclaresInItsBody() async throws {
		// `LiveApi` reads the root's `token` too, so the call of `Screen` declares the fill of `api` in its body beside its
		// other fill and their dispatchers, and the call of `Screen` inside the fill of `api` reaches them: the call's
		// dispatcher that leads to them is declared where the call is.
		let (output, reports) = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
				try await executeSafeDIToolMultiModuleTest(modules: Self.modulesFillingWithACallInsideTheFill(panelCallsScreen: true, screenLoggerReadsToken: true, apiReadsToken: true), integration: .swiftPackagePlugin, filesToDelete: &filesToDelete)
			}
		}
		#expect(output.modules["App"]?.generatedFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_trackerBuilder_Panel() -> Panel.__safeDI_TrackerCarrier<any Tracker> {
		            .init(tracker: { scope_screenBuilder in
		                let tracker: any Tracker = LiveTracker()
		                return tracker
		            })
		        }
		        let token = Token()
		        func __safeDI_screen() -> Screen {
		            _ = Screen.__safeDI_Screen_F19515253E70660A.self // If this line does not compile, add the SafeDI plugin to the target that declares Screen.
		            func __safeDI_apiBuilder_Screen_api() -> any Api {
		                func __safeDI_api() -> LiveApi {
		                    func __safeDI_panel() -> Panel {
		                        _ = Panel.__safeDI_Panel_8F843FD8B2C8B3C0.self // If this line does not compile, add the SafeDI plugin to the target that declares Panel.
		                        func __safeDI_apiBuilder_Panel() -> Panel.__safeDI_ApiCarrier<any Api> {
		                            .init(screenBuilder: __safeDI_apiBuilder_Screen())
		                        }
		                        func __safeDI_loggerBuilder_Panel() -> Panel.__safeDI_LoggerCarrier<any Logger> {
		                            .init(screenBuilder: __safeDI_loggerBuilder_Screen())
		                        }
		                        return Panel(__safeDI_apiBuilder: __safeDI_apiBuilder_Panel(), __safeDI_loggerBuilder: __safeDI_loggerBuilder_Panel(), __safeDI_trackerBuilder: __safeDI_trackerBuilder_Panel())
		                    }
		                    let panel: Panel = __safeDI_panel()
		                    return LiveApi(panel: panel, token: token)
		                }
		                let api: any Api = __safeDI_api()
		                return api
		            }
		            func __safeDI_apiBuilder_Screen() -> Screen.__safeDI_ApiCarrier<any Api> {
		                .init(api: { __safeDI_apiBuilder_Screen_api() })
		            }
		            func __safeDI_loggerBuilder_Screen() -> Screen.__safeDI_LoggerCarrier<any Logger> {
		                .init(logger: { scope_api in
		                    let logger: any Logger = LiveLogger(token: token)
		                    return logger
		                })
		            }
		            return Screen(__safeDI_apiBuilder: __safeDI_apiBuilder_Screen(), __safeDI_loggerBuilder: __safeDI_loggerBuilder_Screen())
		        }
		        let screen: Screen = __safeDI_screen()
		        self.init(token: token, screen: screen)
		    }
		}
		"""])
		let rootReports = reports.filter { $0.root == "Root" }
		#expect(rootReports.map(\.refusal) == [nil])
		#expect(rootReports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_buildsTheValuesInlineBuilds_whenACallInsideAFillReachesALevelOfTheEnclosingCall() async throws {
		let modules = Self.modulesFillingWithACallInsideTheFill(panelCallsScreen: true)
		let (output, reports) = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
				try await executeSafeDIToolMultiModuleTest(modules: modules, integration: .swiftPackagePlugin, filesToDelete: &filesToDelete)
			}
		}
		#expect(reports.filter { $0.root == "Root" }.map(\.isLaidOutFromNodeRecords) == [true])
		guard compileVerificationIsEnabled else { return }
		// The inline build declares every type in one module, where `Screen` and `Panel` are built in place.
		let inlineModules = [ModuleFixture(
			name: "App",
			packageName: "App",
			swiftFileContent: inlineFixture(modules.flatMap(\.swiftFileContent)).map {
				$0.replacingOccurrences(of: "import Feature\n", with: "")
			},
		)]
		let inlineOutput = try await executeSafeDIToolMultiModuleTest(modules: inlineModules, integration: .moduleInfo, compileVerification: .skipped, filesToDelete: &filesToDelete)
		let panel = "(Root().screen.api as! LiveApi).panel"
		try await expectDifferentialValuesAgree(
			feature: try DifferentialValuePath(output: output, modules: modules),
			knownRight: try DifferentialValuePath(output: inlineOutput, modules: inlineModules),
			probes: [
				DifferentialValueProbe("Root()"),
				DifferentialValueProbe("\(panel).screenBuilder.instantiate()"),
				DifferentialValueProbe("(\(panel).screenBuilder.instantiate().api as! LiveApi).panel.screenBuilder.instantiate()"),
			],
			filesToDelete: &filesToDelete,
		)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromNodeRecords_whenTheFillsNodeCallsASeamItPassesABuilder() async throws {
		// `LiveApi`, `Impl`'s seam, which fills `Screen`'s hole, has a hole of its own, `Tracker`, whose builder its call is
		// passed: the fill's node is claimed as that call, whose own fill the root declares at its top, so the root is laid
		// out from its records, as the tree writes it.
		let (output, reports) = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
				try await executeSafeDIToolMultiModuleTest(modules: Self.modulesFillingWithASeam(seamDeclarations: ["@Instantiated public let tracker: any Tracker"]), integration: .swiftPackagePlugin, filesToDelete: &filesToDelete)
			}
		}
		#expect(output.modules["App"]?.generatedFiles == ["Root+SafeDI.swift": generatedFileHeader + """
		#if canImport(Feature)
		import Feature
		#endif
		#if canImport(Impl)
		import Impl
		#endif

		extension Root {
		    public convenience init() {
		        func __safeDI_apiBuilder_Screen_api() -> any Api {
		            func __safeDI_api() -> LiveApi {
		                _ = LiveApi.__safeDI_LiveApi_F8892B3F3A47ACF2.self // If this line does not compile, add the SafeDI plugin to the target that declares LiveApi.
		                return LiveApi(__safeDI_trackerBuilder: __safeDI_trackerBuilder_LiveApi())
		            }
		            let api: any Api = __safeDI_api()
		            return api
		        }
		        func __safeDI_trackerBuilder_LiveApi() -> LiveApi.__safeDI_TrackerCarrier<any Tracker> {
		            .init(tracker: { scope_job in
		                let tracker: any Tracker = LiveTracker()
		                return tracker
		            })
		        }
		        func __safeDI_apiBuilder_Screen() -> Screen.__safeDI_ApiCarrier<any Api> {
		            .init(api: { __safeDI_apiBuilder_Screen_api() })
		        }
		        func __safeDI_screen() -> Screen {
		            _ = Screen.__safeDI_Screen_AD974FF4533A0485.self // If this line does not compile, add the SafeDI plugin to the target that declares Screen.
		            return Screen(__safeDI_apiBuilder: __safeDI_apiBuilder_Screen())
		        }
		        let screen: Screen = __safeDI_screen()
		        self.init(screen: screen)
		    }
		}
		"""])
		let rootReports = reports.filter { $0.root == "Root" }
		#expect(rootReports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(rootReports.map(\.refusal) == [nil])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromNodeRecords_whenTwoRootFunctionsOfOneNameStayWithTheirCalls() async throws {
		// `Home`'s dispatcher of its `Detail` level and the fill builder of the seam `Home_Detail_Scope`, which `Holder` calls,
		// share a name and differ, so the root declares neither once and each stays with its call: the records write each
		// where its call is, as the tree does, and the root is laid out from them.
		let (output, reports) = try await NodeRecordsObservation.$recordsFilledCalls.withValue(true) {
			try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
				try await executeSafeDIToolMultiModuleTest(modules: Self.modulesWithDispatchersOfTwoSeamsSharingAName, integration: .moduleInfo, filesToDelete: &filesToDelete)
			}
		}
		#expect(output.modules["App"]?.generatedFiles["App.swift"] == generatedFileHeader + """
		#if canImport(SafeDI)
		import SafeDI
		#endif
		#if canImport(Seam)
		import Seam
		#endif

		extension Root {
		    public init() {
		        func __safeDI_home() -> Home {
		            _ = Home.__safeDI_Home_4F2020B42ED8EAF2.self // If this line does not compile, compile the code SafeDI generates for module Seam into Seam: under Bazel, add Seam’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		            func __safeDI_apiBuilder_Home() -> Home.__safeDI_ApiCarrier<any Api> {
		                .init(screenBuilder: __safeDI_apiBuilder_Home_Screen_Scope())
		            }
		            func __safeDI_apiBuilder_Home_Screen_Scope() -> Home.__safeDI_ApiCarrier_Screen<any Api> {
		                .init(
		                    api: { scope_id, scope_model in
		                        let id = scope_id
		                        let model = scope_model
		                        let api: any Api = Impl(id: id, model: model)
		                        return api
		                    },
		                    detailBuilder: { values_id, values_model, values_api in __safeDI_apiBuilder_Home_Detail_Scope(id: values_id, model: values_model) }
		                )
		            }
		            @Sendable nonisolated func __safeDI_apiBuilder_Home_Detail_Scope(id: Int, model: Model) -> Home.__safeDI_ApiCarrier_Detail<any Api> {
		                .init(api: {
		                    let api: any Api = Impl(id: id, model: model)
		                    return api
		                })
		            }
		            @Sendable nonisolated func __safeDI_apiSendableBuilder_Home() -> Home.__safeDI_ApiSendableCarrier<any Api> {
		                .init(workBuilder: { __safeDI_apiBuilder_Home_Work_Scope() })
		            }
		            @Sendable nonisolated func __safeDI_apiBuilder_Home_Work_Scope() -> Home.__safeDI_ApiCarrier_Work<any Api> {
		                .init(detailBuilder: { values_id, values_model in __safeDI_apiBuilder_Home_Detail_Scope(id: values_id, model: values_model) })
		            }
		            return Home(__safeDI_apiBuilder: __safeDI_apiBuilder_Home(), __safeDI_apiSendableBuilder: __safeDI_apiSendableBuilder_Home())
		        }
		        let home: Home = __safeDI_home()
		        func __safeDI_holderBuilder(id: Int) -> Holder {
		            let model = Model(id: id)
		            func __safeDI_other() -> Home_Detail_Scope {
		                _ = Home_Detail_Scope.__safeDI_Home_Detail_Scope_A27E9650D62B9DBD.self // If this line does not compile, compile the code SafeDI generates for module Seam into Seam: under Bazel, add Seam’s safedi_compile rule to the srcs of its swift_library; under Tuist, add SafeDI.generatedSource to the sources of its target; in a custom build, compile the file its SafeDITool generate run writes.
		                func __safeDI_apiBuilder_Home_Detail_Scope() -> Home_Detail_Scope.__safeDI_ApiCarrier<any Api> {
		                    .init(api: { scope_id, scope_model in
		                        let id = scope_id
		                        let model = scope_model
		                        let api: any Api = Impl(id: id, model: model)
		                        return api
		                    })
		                }
		                return Home_Detail_Scope(__safeDI_id: id, __safeDI_model: model, __safeDI_apiBuilder: __safeDI_apiBuilder_Home_Detail_Scope())
		            }
		            let other: Home_Detail_Scope = __safeDI_other()
		            return Holder(id: id, model: model, other: other)
		        }
		        let holderBuilder = Instantiator<Holder> {
		            __safeDI_holderBuilder(id: $0)
		        }
		        self.init(home: home, holderBuilder: holderBuilder)
		    }
		}
		""")
		let rootReports = reports.filter { $0.root == "Root" }
		#expect(rootReports.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(rootReports.map(\.refusal) == [nil])
	}

	/// `Seam`'s seam `Home` fills `Api` beneath the levels of its `Screen` and its `Sendable` `Work`, each of which builds
	/// `Detail`, and its seam `Home_Detail_Scope` holds `Api` too; `App`'s `Root` builds `Home` and, through `Holder`,
	/// `Home_Detail_Scope`, and `Impl` fills `Api` from the level's `id` and `Model`.
	private static let modulesWithDispatchersOfTwoSeamsSharingAName = [
		ModuleFixture(name: "Seam", packageName: "pkg", swiftFileContentByFilePath: ["Types.swift": """
		import SafeDI

		nonisolated public protocol Api {}

		@Instantiable
		public final class Model: Instantiable {
		    public init(id: Int) { self.id = id }
		    @Received let id: Int
		}

		@Instantiable
		public final class Detail: Instantiable {
		    public init(api: any Api) { self.api = api }
		    @Instantiated let api: any Api
		}

		@Instantiable
		public final class Screen: Instantiable {
		    public init(id: Int, model: Model, api: any Api, detailBuilder: Instantiator<Detail>) {
		        self.id = id; self.model = model; self.api = api; self.detailBuilder = detailBuilder
		    }
		    @Forwarded let id: Int
		    @Instantiated let model: Model
		    @Instantiated let api: any Api
		    @Instantiated let detailBuilder: Instantiator<Detail>
		}

		@Instantiable
		public final class Work: Instantiable {
		    public init(id: Int, model: Model, detailBuilder: Instantiator<Detail>) {
		        self.id = id; self.model = model; self.detailBuilder = detailBuilder
		    }
		    @Forwarded let id: Int
		    @Instantiated let model: Model
		    @Instantiated let detailBuilder: Instantiator<Detail>
		}

		@Instantiable(generateDependencyTree: true)
		public final class Home: Instantiable {
		    public init(screenBuilder: Instantiator<Screen>, workBuilder: SendableInstantiator<Work>) {
		        self.screenBuilder = screenBuilder; self.workBuilder = workBuilder
		    }
		    @Instantiated let screenBuilder: Instantiator<Screen>
		    @Instantiated let workBuilder: SendableInstantiator<Work>
		}

		@Instantiable(generateDependencyTree: true)
		public final class Home_Detail_Scope: Instantiable {
		    public init(id: Int, model: Model, api: any Api) { self.id = id; self.model = model; self.api = api }
		    @Received let id: Int
		    @Received let model: Model
		    @Instantiated let api: any Api
		}
		"""]),
		ModuleFixture(name: "App", packageName: "pkg", swiftFileContentByFilePath: ["Root.swift": """
		import Seam
		import SafeDI

		@Instantiable(fulfillingAdditionalTypes: [(any Api).self])
		public final class Impl: Api, Instantiable {
		    public init(id: Int, model: Model) { self.id = id; self.model = model }
		    @Received let id: Int
		    @Received let model: Model
		}

		@Instantiable
		public struct Holder: Instantiable {
		    public init(id: Int, model: Model, other: Home_Detail_Scope) { self.id = id; self.model = model; self.other = other }
		    @Forwarded let id: Int
		    @Instantiated let model: Model
		    @Instantiated let other: Home_Detail_Scope
		}

		@Instantiable(isRoot: true)
		public struct Root: Instantiable {
		    public init(home: Home, holderBuilder: Instantiator<Holder>) { self.home = home; self.holderBuilder = holderBuilder }
		    @Instantiated let home: Home
		    @Instantiated let holderBuilder: Instantiator<Holder>
		}
		"""], dependencies: ["Seam"]),
	]

	/// `Feature`'s seams `seams` each hold the hole `api`, beside `seamDeclarations`, and `App`'s `Root` declares `roots`,
	/// which builds them; `App`'s `LiveApi` fills each hole, building `Job` through an `Instantiator`.
	private static func modulesFillingWithJobBuilder(roots: [String], seams: [String], seamDeclarations: [String] = [], appTypes: [String] = []) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol Api {}",
				"public protocol Tracker {}",
			] + seams.map { seam in
				seamFixtureType(named: seam, isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let api: any Api"] + seamDeclarations)
			}, dependencies: []),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
				"import Feature\n\n" + seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: roots),
				"import Feature\n\n" + seamFixtureType(named: "Job", isFinalClass: true, declarations: []),
				"""
				import Feature

				@Instantiable(fulfillingAdditionalTypes: [Api.self])
				public final class LiveApi: Api, Instantiable {
				    public init(jobBuilder: Instantiator<Job>) {
				        self.jobBuilder = jobBuilder
				    }

				    @Instantiated let jobBuilder: Instantiator<Job>
				}
				""",
			] + appTypes, dependencies: ["Feature"]),
		]
	}

	/// `Mid`, which builds `Step` through an `Instantiator` and through a `SendableInstantiator`, and `Step`'s `Detail`, which
	/// closes the cycle on the nearest builder of `Step` above it: today's tree writes the cycle once per family, and node
	/// records lay it out as one `@Sendable` function of `Step` that both builders call.
	private static let typesOpeningOneCycleInBothFamilies = [
		"""
		@Instantiable
		public final class Mid: Instantiable {
		    @Instantiated let stepBuilder: Instantiator<Step>
		    @Instantiated let sendableStepBuilder: SendableInstantiator<Step>
		    public init(stepBuilder: Instantiator<Step>, sendableStepBuilder: SendableInstantiator<Step>) {
		        self.stepBuilder = stepBuilder
		        self.sendableStepBuilder = sendableStepBuilder
		    }
		}
		""",
		"""
		@Instantiable
		public final class Step: Instantiable, @unchecked Sendable {
		    @Instantiated let detailBuilder: Instantiator<Detail>
		    public init(detailBuilder: Instantiator<Detail>) { self.detailBuilder = detailBuilder }
		}
		""",
		"""
		@Instantiable
		public final class Detail: Instantiable, @unchecked Sendable {
		    @Instantiated let stepBuilder: Instantiator<Step>
		    public init(stepBuilder: Instantiator<Step>) { self.stepBuilder = stepBuilder }
		}
		""",
	]

	@Test
	func rowAndHomeFiles_readNoFactJoinedOverEveryWorld_whenReadAsSource() throws {
		// The mock worlds' shared graph adds worlds in rounds and makes the facts joined over the final set of worlds once,
		// after the last round (`MockWorldsSharedGraph.finishJoinedFacts()`): whether a variant is called once, its
		// `@Sendable` mark, and its twin group. A row, a record or a home decided while the set still grows must read none of
		// them, or a later world would change it after it was made. A row's sources forward the two a report reads
		// (`MockWorldsRows`), each in the body of the requirement of its own name, which reads nothing itself.
		let generators = URL(fileURLWithPath: #filePath)
			.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
			.appendingPathComponent("Sources/SafeDICore/Generators")
		var files = [URL]()
		for directory in ["NodeRecords", "Emission"] {
			let url = generators.appendingPathComponent(directory)
			files += try FileManager.default.contentsOfDirectory(atPath: url.path).filter { $0.hasSuffix(".swift") }.map(url.appendingPathComponent)
		}
		files += try FileManager.default.contentsOfDirectory(atPath: generators.path).filter { $0.hasPrefix("MockHome") && $0.hasSuffix(".swift") }.map(generators.appendingPathComponent)
		#expect(files.contains { $0.lastPathComponent == "MockWorldsRows.swift" })
		#expect(files.contains { $0.lastPathComponent == "MockHome.swift" })
		for file in files.sorted(by: { $0.path < $1.path }) {
			let lines = try String(contentsOf: file, encoding: .utf8).split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
			for (index, line) in lines.enumerated() where !line.trimmingCharacters(in: .whitespaces).hasPrefix("//") {
				for name in ["oneFunctionGroups", "variantBuildsInSendableFunction", "initiallyMarked"] {
					#expect(!line.contains(name), "\(file.lastPathComponent):\(index + 1) reads \(name)")
				}
				for match in line.matches(of: /(\w+)\.(isCalledOnce|buildsInSendableFunction)\b/) where match.1 != "Self" && match.1 != "NodeRecords" {
					let forwardsRequirement = index > 0 && lines[index - 1].contains("func \(match.2)(_ variant: VariantID)")
					#expect(forwardsRequirement, "\(file.lastPathComponent):\(index + 1) reads \(match.1).\(match.2)")
				}
			}
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromNodeRecords_whenSendableLazyWrapperInsideSendableFunctionClosesOnPlaceAboveIt() async throws {
		// `T2`’s `SendableLazilyInstantiated<T3>` closes on the root’s `v1`, above it, from inside `t2Builder`’s `@Sendable`
		// function, which the layout decorates with every function it refers to. The closer marks nothing `@Sendable` itself:
		// marking the root’s `v1` would make its function one with `v1Builder`’s, which `T3` reads otherwise.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public final class T0: Instantiable, @unchecked Sendable {
				    public init(v1: T3, v2Builder: Instantiator<T1>) {
				        self.v1 = v1
				        self.v2Builder = v2Builder
				    }

				    @Instantiated public let v1: T3
				    @Instantiated public let v2Builder: Instantiator<T1>
				}
				""",
				"""
				@Instantiable
				public actor T1: Instantiable {
				    public init(v1: T3?, t2Builder: SendableInstantiator<T2>) {
				        self.v1 = v1
				        self.t2Builder = t2Builder
				    }

				    @Received(onlyIfAvailable: true) public let v1: T3?
				    @Instantiated public let t2Builder: SendableInstantiator<T2>
				}
				""",
				"""
				@Instantiable
				public final class T2: Instantiable, @unchecked Sendable {
				    public init(v1: SendableLazilyInstantiated<T3>, v1Builder: SendableInstantiator<T3>) {
				        self.v1 = v1
				        self.v1Builder = v1Builder
				    }

				    @Instantiated public let v1: SendableLazilyInstantiated<T3>
				    @Instantiated public let v1Builder: SendableInstantiator<T3>
				}
				""",
				"""
				@Instantiable
				public final class T3: Instantiable, @unchecked Sendable {
				    public init(v2Builder: Instantiator<T1>) {
				        self.v2Builder = v2Builder
				    }

				    @Instantiated public let v2Builder: Instantiator<T1>
				}
				""",
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(try #require(output.generatedFiles?["T0+SafeDI.swift"]) == generatedFileHeader + """
		extension T0 {
		    public convenience init() {
		        @Sendable nonisolated func __safeDI_v1() -> T3 {
		            let v2Builder = Instantiator<T1> {
		                __safeDI_v2Builder(v1: nil)
		            }
		            return T3(v2Builder: v2Builder)
		        }
		        @Sendable nonisolated func __safeDI_v2Builder(v1: T3?) -> T1 {
		            let t2Builder = SendableInstantiator<T2>(__safeDI_t2Builder)
		            return T1(v1: v1, t2Builder: t2Builder)
		        }
		        @Sendable nonisolated func __safeDI_t2Builder() -> T2 {
		            let v1 = SendableLazilyInstantiated<T3>(__safeDI_v1)
		            let v1Builder = SendableInstantiator<T3> {
		                __safeDI_v1Builder(v1: v1)
		            }
		            return T2(v1: v1, v1Builder: v1Builder)
		        }
		        @Sendable nonisolated func __safeDI_v1Builder(v1: SendableLazilyInstantiated<T3>) -> T3 {
		            let v2Builder = Instantiator<T1> {
		                __safeDI_v2Builder(v1: v1.instance)
		            }
		            return T3(v2Builder: v2Builder)
		        }
		        let v1: T3 = __safeDI_v1()
		        let v2Builder = Instantiator<T1> {
		            __safeDI_v2Builder(v1: v1)
		        }
		        self.init(v1: v1, v2Builder: v2Builder)
		    }
		}
		""")
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromNodeRecords_whenSendableLazyWrapperClosesThroughPlainFunctionsOnPlaceWhoseTypeIsBuiltInSendableFunction() async throws {
		// `T2`’s `SendableLazilyInstantiated<T3>` closes on the root’s `v1`, above it, through plain functions only, while
		// `v1Builder` builds `T3` in a `@Sendable` function, so `T3`’s one function is `@Sendable` already. The closer marks
		// nothing itself: marking the root’s `v1` would put it in a class apart from `v1Builder`’s `T3`, which reads `v1`
		// otherwise, and refuse the root, which 2.4.5 generates.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public final class T0: Instantiable, @unchecked Sendable {
				    public init(v1: T3, v2Builder: Instantiator<T1>) {
				        self.v1 = v1
				        self.v2Builder = v2Builder
				    }

				    @Instantiated public let v1: T3
				    @Instantiated public let v2Builder: Instantiator<T1>
				}
				""",
				"""
				@Instantiable
				public final class T1: Instantiable, @unchecked Sendable {
				    public init(v1: T3?, t2Builder: Instantiator<T2>) {
				        self.v1 = v1
				        self.t2Builder = t2Builder
				    }

				    @Received(onlyIfAvailable: true) public let v1: T3?
				    @Instantiated public let t2Builder: Instantiator<T2>
				}
				""",
				"""
				@Instantiable
				public final class T2: Instantiable, @unchecked Sendable {
				    public init(v1: SendableLazilyInstantiated<T3>, v1Builder: SendableInstantiator<T3>) {
				        self.v1 = v1
				        self.v1Builder = v1Builder
				    }

				    @Instantiated public let v1: SendableLazilyInstantiated<T3>
				    @Instantiated public let v1Builder: SendableInstantiator<T3>
				}
				""",
				"""
				@Instantiable
				public final class T3: Instantiable, @unchecked Sendable {
				    public init(v2Builder: Instantiator<T1>) {
				        self.v2Builder = v2Builder
				    }

				    @Instantiated public let v2Builder: Instantiator<T1>
				}
				""",
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(try #require(output.generatedFiles?["T0+SafeDI.swift"]) == generatedFileHeader + """
		extension T0 {
		    public convenience init() {
		        @Sendable nonisolated func __safeDI_v1() -> T3 {
		            let v2Builder = Instantiator<T1> {
		                __safeDI_v2Builder(v1: nil)
		            }
		            return T3(v2Builder: v2Builder)
		        }
		        @Sendable nonisolated func __safeDI_v2Builder(v1: T3?) -> T1 {
		            let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
		            return T1(v1: v1, t2Builder: t2Builder)
		        }
		        @Sendable nonisolated func __safeDI_t2Builder() -> T2 {
		            let v1 = SendableLazilyInstantiated<T3>(__safeDI_v1)
		            let v1Builder = SendableInstantiator<T3> {
		                __safeDI_v1Builder(v1: v1)
		            }
		            return T2(v1: v1, v1Builder: v1Builder)
		        }
		        @Sendable nonisolated func __safeDI_v1Builder(v1: SendableLazilyInstantiated<T3>) -> T3 {
		            let v2Builder = Instantiator<T1> {
		                __safeDI_v2Builder(v1: v1.instance)
		            }
		            return T3(v2Builder: v2Builder)
		        }
		        let v1: T3 = __safeDI_v1()
		        let v2Builder = Instantiator<T1> {
		            __safeDI_v2Builder(v1: v1)
		        }
		        self.init(v1: v1, v2Builder: v2Builder)
		    }
		}
		""")
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	mutating func generate_laysOutRootFromNodeRecords_whenSendableLazyWrapperClosesThroughPlainFunctionsOnPlaceWhoseTypeIsBuiltBeneathSendableFunction() async throws {
		// As above, but `K`’s `@Sendable` function builds `T3`’s second place by value in a plain function of its own, beneath
		// it: `T3`’s one function is `@Sendable` already there too, so the closer marks nothing, and the root generates as in
		// 2.4.5.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public final class T0: Instantiable, @unchecked Sendable {
				    public init(v1: T3, v2Builder: Instantiator<T1>) {
				        self.v1 = v1
				        self.v2Builder = v2Builder
				    }

				    @Instantiated public let v1: T3
				    @Instantiated public let v2Builder: Instantiator<T1>
				}
				""",
				"""
				@Instantiable
				public final class T1: Instantiable, @unchecked Sendable {
				    public init(v1: T3?, t2Builder: Instantiator<T2>) {
				        self.v1 = v1
				        self.t2Builder = t2Builder
				    }

				    @Received(onlyIfAvailable: true) public let v1: T3?
				    @Instantiated public let t2Builder: Instantiator<T2>
				}
				""",
				"""
				@Instantiable
				public final class T2: Instantiable, @unchecked Sendable {
				    public init(v1: SendableLazilyInstantiated<T3>, k: SendableInstantiator<K>) {
				        self.v1 = v1
				        self.k = k
				    }

				    @Instantiated public let v1: SendableLazilyInstantiated<T3>
				    @Instantiated public let k: SendableInstantiator<K>
				}
				""",
				"""
				@Instantiable
				public final class K: Instantiable, @unchecked Sendable {
				    public init(x: T3) {
				        self.x = x
				    }

				    @Instantiated public let x: T3
				}
				""",
				"""
				@Instantiable
				public final class T3: Instantiable, @unchecked Sendable {
				    public init(v2Builder: Instantiator<T1>) {
				        self.v2Builder = v2Builder
				    }

				    @Instantiated public let v2Builder: Instantiator<T1>
				}
				""",
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(try #require(output.generatedFiles?["T0+SafeDI.swift"]) == generatedFileHeader + """
		extension T0 {
		    public convenience init() {
		        @Sendable nonisolated func __safeDI_v1() -> T3 {
		            let v2Builder = Instantiator<T1> {
		                __safeDI_v2Builder(v1: nil)
		            }
		            return T3(v2Builder: v2Builder)
		        }
		        @Sendable nonisolated func __safeDI_v2Builder(v1: T3?) -> T1 {
		            let t2Builder = Instantiator<T2>(__safeDI_t2Builder)
		            return T1(v1: v1, t2Builder: t2Builder)
		        }
		        @Sendable nonisolated func __safeDI_t2Builder() -> T2 {
		            let v1 = SendableLazilyInstantiated<T3>(__safeDI_v1)
		            let k = SendableInstantiator<K> {
		                __safeDI_k(v1: v1)
		            }
		            return T2(v1: v1, k: k)
		        }
		        @Sendable nonisolated func __safeDI_k(v1: SendableLazilyInstantiated<T3>) -> K {
		            let x: T3 = __safeDI_x(v1: v1)
		            return K(x: x)
		        }
		        @Sendable nonisolated func __safeDI_x(v1: SendableLazilyInstantiated<T3>) -> T3 {
		            let v2Builder = Instantiator<T1> {
		                __safeDI_v2Builder(v1: v1.instance)
		            }
		            return T3(v2Builder: v2Builder)
		        }
		        let v1: T3 = __safeDI_v1()
		        let v2Builder = Instantiator<T1> {
		            __safeDI_v2Builder(v1: v1)
		        }
		        self.init(v1: v1, v2Builder: v2Builder)
		    }
		}
		""")
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	mutating func generate_makesFunctionSendable_whenSendableLazyWrapperOfTypeInItsOwnLoopClosesOnFunctionNotAboveIt() async throws {
		// `T1`’s `SendableLazilyInstantiated<T2>` closes on the root’s `v1`, whose function `T1`’s does not call from above it:
		// the two are built alike, so share one function, which the closer refers to from a `@Sendable` closure. That function
		// is `@Sendable` too, as 2.4.5 makes it; a plain one does not compile (draw A seed 102725).
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public final class T0: Instantiable, @unchecked Sendable {
				    public init(v1: T2, v2Builder: Instantiator<T1>) {
				        self.v1 = v1
				        self.v2Builder = v2Builder
				    }

				    @Instantiated public let v1: T2
				    @Instantiated public let v2Builder: Instantiator<T1>
				}
				""",
				"""
				@Instantiable
				public final class T1: Instantiable, @unchecked Sendable {
				    public init(v1: SendableLazilyInstantiated<T2>) {
				        self.v1 = v1
				    }

				    @Instantiated public let v1: SendableLazilyInstantiated<T2>
				}
				""",
				"""
				@Instantiable
				public final class T2: Instantiable, @unchecked Sendable {
				    public init(v2Builder: Instantiator<T1>) {
				        self.v2Builder = v2Builder
				    }

				    @Instantiated public let v2Builder: Instantiator<T1>
				}
				""",
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(try #require(output.generatedFiles?["T0+SafeDI.swift"]) == generatedFileHeader + """
		extension T0 {
		    public convenience init() {
		        @Sendable nonisolated func __safeDI_v1() -> T2 {
		            let v2Builder = Instantiator<T1>(__safeDI_v2Builder)
		            return T2(v2Builder: v2Builder)
		        }
		        @Sendable nonisolated func __safeDI_v2Builder() -> T1 {
		            let v1 = SendableLazilyInstantiated<T2>(__safeDI_v1)
		            return T1(v1: v1)
		        }
		        let v1: T2 = __safeDI_v1()
		        let v2Builder = Instantiator<T1>(__safeDI_v2Builder)
		        self.init(v1: v1, v2Builder: v2Builder)
		    }
		}
		""")
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	@Test
	mutating func generate_makesFunctionSendable_whenSendableLazyWrapperBeneathPlainLazyWrapperClosesOnIt() async throws {
		// `T2`’s `SendableLazilyInstantiated<T1>` closes on the root’s plain lazy `v1` from a `@Sendable` closure, and both
		// build `S` lazily, once `Sendable`, once not: one `@Sendable` function each, as 2.4.5 writes them; a layout that
		// leaves `v1`’s function plain writes a second function for `S` and does not compile (draw A seed 100202).
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public final class T0: Instantiable, @unchecked Sendable {
				    public init(v1: LazilyInstantiated<T1>, v2Builder: Instantiator<T2>) {
				        self.v1 = v1
				        self.v2Builder = v2Builder
				    }

				    @Instantiated public let v1: LazilyInstantiated<T1>
				    @Instantiated public let v2Builder: Instantiator<T2>
				}
				""",
				"""
				@Instantiable
				public final class T1: Instantiable, @unchecked Sendable {
				    public init(s: LazilyInstantiated<S>, v2Builder: Instantiator<T2>) {
				        self.s = s
				        self.v2Builder = v2Builder
				    }

				    @Instantiated public let s: LazilyInstantiated<S>
				    @Instantiated public let v2Builder: Instantiator<T2>
				}
				""",
				"""
				@Instantiable
				public final class T2: Instantiable, @unchecked Sendable {
				    public init(s: SendableLazilyInstantiated<S>, v1: SendableLazilyInstantiated<T1>) {
				        self.s = s
				        self.v1 = v1
				    }

				    @Instantiated public let s: SendableLazilyInstantiated<S>
				    @Instantiated public let v1: SendableLazilyInstantiated<T1>
				}
				""",
				"""
				@Instantiable
				public final class S: Instantiable, @unchecked Sendable {
				    public init() {}
				}
				""",
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(try #require(output.generatedFiles?["T0+SafeDI.swift"]) == generatedFileHeader + """
		extension T0 {
		    public convenience init() {
		        @Sendable nonisolated func __safeDI_v1() -> T1 {
		            let s = LazilyInstantiated<S>(__safeDI_s)
		            let v2Builder = Instantiator<T2>(__safeDI_v2Builder)
		            return T1(s: s, v2Builder: v2Builder)
		        }
		        @Sendable nonisolated func __safeDI_v2Builder() -> T2 {
		            let s = SendableLazilyInstantiated<S>(__safeDI_s)
		            let v1 = SendableLazilyInstantiated<T1>(__safeDI_v1)
		            return T2(s: s, v1: v1)
		        }
		        @Sendable nonisolated func __safeDI_s() -> S {
		            S()
		        }
		        let v1 = LazilyInstantiated<T1>(__safeDI_v1)
		        let v2Builder = Instantiator<T2>(__safeDI_v2Builder)
		        self.init(v1: v1, v2Builder: v2Builder)
		    }
		}
		""")
		#expect(reports.map(\.isLaidOutFromNodeRecords) == [true])
	}

	// MARK: Private

	/// `App`'s `Root` calls `Feature`'s seam `Screen` and fills its hole `api` with `LiveApi`, `Impl`'s seam, which builds
	/// `Job` and declares `seamDeclarations`, and, where one is a hole `tracker`, has it filled with `App`'s `LiveTracker`.
	private static func modulesFillingWithASeam(seamDeclarations: [String]) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol Api {}",
				"public protocol Tracker {}",
				seamFixtureType(named: "Screen", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let api: any Api"]),
			], dependencies: []),
			ModuleFixture(name: "Impl", packageName: "Shop", swiftFileContent: [
				"import Feature\n\n" + seamFixtureType(named: "LiveApi", isSeam: true, isFinalClass: true, declarations: ["@Instantiated let job: Job"] + seamDeclarations, conformances: ", Api")
					.replacingOccurrences(of: "@Instantiable(generateDependencyTree: true)", with: "@Instantiable(generateDependencyTree: true, fulfillingAdditionalTypes: [Api.self])"),
				seamFixtureType(named: "Job", isFinalClass: true, declarations: []),
			], dependencies: ["Feature"]),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
				"import Feature\nimport Impl\n\n" + seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let screen: Screen"]),
				"""
				import Feature

				@Instantiable(fulfillingAdditionalTypes: [Tracker.self])
				public final class LiveTracker: Tracker, Instantiable {
				    public init() {}
				}
				""",
			], dependencies: ["Feature", "Impl"]),
		]
	}

	/// `Feature`'s seam `Screen` has the hole `api`, which `App`'s `LiveApi` fills; `LiveApi` builds `Feature`'s seam `Panel`,
	/// whose hole `tracker` `App`'s `LiveTracker` fills. Where `panelCallsScreen`, `Panel` also builds `Screen` again through an
	/// instantiator.
	private static func modulesFillingWithACallInsideTheFill(panelCallsScreen: Bool, trackerProbeReadsTracker: Bool = false, screenLoggerReadsToken: Bool = false, apiReadsToken: Bool = false) -> [ModuleFixture] {
		[
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
				"public protocol Api {}",
				"public protocol Tracker {}",
			] + (screenLoggerReadsToken ? ["public protocol Logger {}"] : []) + [
				seamFixtureType(named: "Screen", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let api: any Api"] + (screenLoggerReadsToken ? ["@Instantiated public let logger: any Logger"] : [])),
				seamFixtureType(named: "Panel", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let tracker: any Tracker"] + (panelCallsScreen ? ["@Instantiated public let screenBuilder: Instantiator<Screen>"] : [])),
			], dependencies: []),
			ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
				"import Feature\n\n" + seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: (screenLoggerReadsToken ? ["@Instantiated let token: Token"] : []) + ["@Instantiated let screen: Screen"]),
				"""
				import Feature

				@Instantiable(fulfillingAdditionalTypes: [Api.self])
				public final class LiveApi: Api, Instantiable {
				    public init(panel: Panel\(apiReadsToken ? ", token: Token" : "")) {
				        self.panel = panel\(apiReadsToken ? "\n        self.token = token" : "")
				    }

				    @Instantiated let panel: Panel\(apiReadsToken ? "\n    @Received let token: Token" : "")
				}
				""",
				"""
				import Feature

				@Instantiable(fulfillingAdditionalTypes: [Tracker.self])
				public final class LiveTracker: Tracker, Instantiable {
				    public init(\(trackerProbeReadsTracker ? "probe: TrackerProbe" : "")) {\(trackerProbeReadsTracker ? "\n        self.probe = probe\n    " : "")}\(trackerProbeReadsTracker ? "\n\n    @Instantiated let probe: TrackerProbe" : "")
				}
				""",
			] + (trackerProbeReadsTracker ? [
				"import Feature\n\n" + seamFixtureType(named: "TrackerProbe", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let tracker: (any Tracker)?"]),
			] : []) + (screenLoggerReadsToken ? [
				seamFixtureType(named: "Token", isFinalClass: true, declarations: []),
				"""
				import Feature

				@Instantiable(fulfillingAdditionalTypes: [Logger.self])
				public final class LiveLogger: Logger, Instantiable {
				    public init(token: Token) {
				        self.token = token
				    }

				    @Received let token: Token
				}
				""",
			] : []), dependencies: ["Feature"]),
		]
	}

	/// `App`'s `Root` builds `Outer`, which builds `Inner`, which calls `Feature`'s seam `Screen` and fills its hole `api`.
	private static let modulesCallingAFilledSeamTwoPlacesBelowTheRoot = [
		ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContent: [
			"public protocol Api {}",
			seamFixtureType(named: "Screen", isSeam: true, isFinalClass: true, declarations: ["@Instantiated public let detailBuilder: Instantiator<Detail>"]),
			seamFixtureType(named: "Detail", isFinalClass: true, declarations: ["@Instantiated public let api: any Api"]),
		], dependencies: []),
		ModuleFixture(name: "App", packageName: "Other", swiftFileContent: [
			"import Feature\n\n" + seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let outer: Outer"]),
			"import Feature\n\n" + seamFixtureType(named: "Outer", isFinalClass: true, declarations: ["@Instantiated let inner: Inner"]),
			"import Feature\n\n" + seamFixtureType(named: "Inner", isFinalClass: true, declarations: ["@Instantiated let screen: Screen"]),
			"""
			import Feature

			@Instantiable(fulfillingAdditionalTypes: [Api.self])
			public final class LiveApi: Api, Instantiable {
			    public init() {}
			}
			""",
		], dependencies: ["Feature"]),
	]

	private var filesToDelete: [URL]

	/// A root whose `Logger` is built where `A` and `B` each instantiate it, and whose `B` forwards what its child receives.
	private static let sharedLoggerFixture = [
		"""
		@Instantiable(isRoot: true)
		public struct Root: Instantiable {
		    public init(shared: Shared, a: A, bBuilder: Instantiator<B>) {
		        self.shared = shared
		        self.a = a
		        self.bBuilder = bBuilder
		    }

		    @Instantiated let shared: Shared
		    @Instantiated let a: A
		    @Instantiated let bBuilder: Instantiator<B>
		}
		""",
		"""
		@Instantiable
		public struct Shared: Instantiable {
		    public init() {}
		}
		""",
		"""
		@Instantiable
		public struct Logger: Instantiable {
		    public init(level: Int = 1) {
		        self.level = level
		    }

		    let level: Int
		}
		""",
		"""
		@Instantiable
		public struct A: Instantiable {
		    public init(shared: Shared, logger: Logger) {
		        self.shared = shared
		        self.logger = logger
		    }

		    @Received let shared: Shared
		    @Instantiated let logger: Logger
		}
		""",
		"""
		@Instantiable
		public struct B: Instantiable {
		    public init(id: Int, logger: Logger, c: C) {
		        self.id = id
		        self.logger = logger
		        self.c = c
		    }

		    @Forwarded let id: Int
		    @Instantiated let logger: Logger
		    @Instantiated let c: C
		}
		""",
		"""
		@Instantiable
		public struct C: Instantiable {
		    public init(id: Int) {
		        self.id = id
		    }

		    @Received let id: Int
		}
		""",
	]

	/// The ordinary module (designs/per-type-facts/ordinary.py) at `screenCount` screens, with each screen opening the
	/// next layer's screens in turn, two or three of them, in place of the script's seeded sample.
	private static func ordinaryModule(screenCount: Int) -> [String] {
		func type(_ name: String, _ properties: [(attribute: String, label: String, type: String)], attribute: String = "@Instantiable") -> String {
			let parameters = properties.map { "\($0.label): \($0.type)" }.joined(separator: ", ")
			let assignments = properties.map { "        self.\($0.label) = \($0.label)\n" }.joined()
			let declarations = properties.map { "    \($0.attribute) let \($0.label): \($0.type)\n" }.joined()
			return "\(attribute)\npublic final class \(name): Instantiable {\n    public init(\(parameters)) {\n\(assignments)    }\n\n\(declarations)}\n"
		}
		var types = ["Network", "Database", "ImageCache"].map { type($0, []) }
		types.append(type("ImageLoader", [("@Received", "imageCache", "ImageCache")]))
		types.append(type("Avatar", [("@Instantiated", "imageLoader", "ImageLoader")]))
		let layers = stride(from: 0, to: screenCount, by: 4).map { Array($0..<min($0 + 4, screenCount)) }
		types.append(type("Root", [("@Instantiated", "network", "Network"), ("@Instantiated", "database", "Database"), ("@Instantiated", "imageCache", "ImageCache")] + layers[0].map { ("@Instantiated", "screen\($0)Builder", "Instantiator<Screen\($0)>") }, attribute: "@Instantiable(isRoot: true)"))
		for (layerIndex, layer) in layers.enumerated() {
			for screen in layer {
				types.append(type("Repository\(screen)", [("@Received", "database", "Database"), ("@Received", "network", "Network")]))
				types.append(type("ViewModel\(screen)", [("@Received", "id", "Int"), ("@Instantiated", "repository", "Repository\(screen)")]))
				var properties = [("@Forwarded", "id", "Int"), ("@Instantiated", "viewModel", "ViewModel\(screen)")]
				if screen % 3 == 0 {
					properties.append(("@Instantiated", "avatar", "Avatar"))
				}
				if layerIndex + 1 < layers.count {
					let next = layers[layerIndex + 1]
					let openedCount = min(next.count, 2 + screen % 2)
					let opened = (0..<openedCount).map { next[(screen + $0) % next.count] }.sorted()
					properties += opened.map { ("@Instantiated", "screen\($0)Builder", "Instantiator<Screen\($0)>") }
				}
				types.append(type("Screen\(screen)", properties))
			}
		}
		return types
	}

	/// `Feature`'s seam `S1`, which is forwarded a token and whose child `C0` receives it, `x0` and `x1`, and `App`'s root, whose two parents, `P0`
	/// and `P1`, each instantiate `x1` again and hold a `Holder` of an `Instantiator<S1>`, in holderp0s1's shape (the seam
	/// world switch attack's draw); `isReversed` declares every property list the other way.
	private static func holderOfForwardingSeamCallModules(isReversed: Bool) -> [ModuleFixture] {
		func ordered(_ declarations: [String]) -> [String] {
			isReversed ? declarations.reversed() : declarations
		}
		return [
			ModuleFixture(name: "Base", packageName: "App", swiftFileContent: [
				seamFixtureType(named: "Token", isFinalClass: true, declarations: []),
				seamFixtureType(named: "X0", isFinalClass: true, declarations: []),
				seamFixtureType(named: "X1", isFinalClass: true, declarations: []),
			]),
			ModuleFixture(name: "Feature", packageName: "App", swiftFileContent: [
				seamFixtureType(named: "S1", isSeam: true, isFinalClass: true, declarations: ordered(["@Forwarded let token: Token", "@Instantiated let c0: C0"])),
				seamFixtureType(named: "C0", isFinalClass: true, declarations: ordered(["@Received let token: Token", "@Received let x0: X0", "@Received let x1: X1"])),
			].map { "import Base\n\n" + $0 }, dependencies: ["Base"]),
			ModuleFixture(name: "App", packageName: "App", swiftFileContent: [
				seamFixtureType(named: "Root", isRoot: true, declarations: ordered(["@Instantiated let x0: X0", "@Instantiated let x1: X1", "@Instantiated let p0: P0", "@Instantiated let p1: P1"])),
				seamFixtureType(named: "P0", isFinalClass: true, declarations: ordered(["@Instantiated let x1: X1", "@Instantiated let holder: Holder"])),
				seamFixtureType(named: "P1", isFinalClass: true, declarations: ordered(["@Instantiated let x1: X1", "@Instantiated let holder: Holder"])),
				seamFixtureType(named: "Holder", isFinalClass: true, declarations: ["@Instantiated let s1Builder: Instantiator<S1>"]),
			].map { "import Base\nimport Feature\n\n" + $0 }, dependencies: ["Base", "Feature"]),
		]
	}

	/// What `body` returns with every root node records accept laid out from them, and the report of each root of the run.
	/// A root that builds `leafBuilder` beside `Child`, whose rename of its own `leafBuilder` is a loop of one that makes
	/// the rename again for the `Leaf` it builds, which receives it only if available.
	private static func onlyOneParentsLoopMakingInstantiatorAgain(childIsDeclaredFirst: Bool) -> [String] {
		let leafBuilder = ["@Instantiated let leafBuilder: Instantiator<Leaf>"]
		let child = ["@Instantiated let child: Child"]
		return [
			seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: childIsDeclaredFirst ? child + leafBuilder : leafBuilder + child),
			seamFixtureType(named: "Child", isFinalClass: true, declarations: ["@Instantiated let leafBuilder: Instantiator<Leaf>", "@Received(fulfilledByDependencyNamed: \"leafBuilder\", ofType: Instantiator<Leaf>.self, onlyIfAvailable: true) let leafBuilderAlias: Instantiator<Leaf>?"]),
			seamFixtureType(named: "Leaf", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let leafBuilderAlias: Instantiator<Leaf>?"]),
		]
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromNodeRecords_whenBackEdgeInsideLazyVariantsFunctionWouldCloseOnItsTwin() async throws {
		// `Root` opens `Screen` through a `Sendable` builder and lazily, and `Screen` opens itself again (base corpus seed
		// 780). Today's tree closes the lazy place's cycle on its own function; node records write `Screen`'s one function of
		// the per-type plan, `@Sendable`, which both places call: other text, the same values.
		let (output, reports) = try await Self.layingOutRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [
				"""
				@Instantiable(isRoot: true)
				public final class Root: Instantiable {
				    @Instantiated let screenBuilder: SendableInstantiator<Screen>
				    @Instantiated let lazyScreen: LazilyInstantiated<Screen>
				    public init(screenBuilder: SendableInstantiator<Screen>, lazyScreen: LazilyInstantiated<Screen>) { self.screenBuilder = screenBuilder; self.lazyScreen = lazyScreen }
				}
				""",
				"""
				@Instantiable
				public final class Screen: Instantiable, @unchecked Sendable {
				    @Instantiated let screenBuilder: Instantiator<Screen>
				    public init(screenBuilder: Instantiator<Screen>) { self.screenBuilder = screenBuilder }
				}
				""",
			], buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.map(\.refusal) == [nil])
		#expect(reports.map(\.everyRefusal) == [[]])
		#expect(output.dependencyTreeFiles["Root+SafeDI.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		extension Root {
		    public convenience init() {
		        @Sendable nonisolated func __safeDI_screenBuilder() -> Screen {
		            let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
		            return Screen(screenBuilder: screenBuilder)
		        }
		        let screenBuilder = SendableInstantiator<Screen>(__safeDI_screenBuilder)
		        func __safeDI_lazyScreen() -> Screen {
		            let screenBuilder = Instantiator<Screen>(__safeDI_screenBuilder)
		            return Screen(screenBuilder: screenBuilder)
		        }
		        let lazyScreen = LazilyInstantiated<Screen>(__safeDI_lazyScreen)
		        self.init(screenBuilder: screenBuilder, lazyScreen: lazyScreen)
		    }
		}
		""")
	}

	private static func layingOutRoots<Output>(
		filesToDelete: inout [URL],
		laysOutRoots: Bool = true,
		_ body: (inout [URL]) async throws -> Output,
	) async throws -> (Output, [NodeRecordsReport]) {
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		let output = try await NodeRecordsObservation.$laysOutRoots.withValue(laysOutRoots) {
			try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
				try await body(&filesMade)
			}
		}
		continuation.finish()
		var reports = [NodeRecordsReport]()
		// A seam's own root also reports how its place graph's drafts differ from its places, which compares no records.
		for await report in stream where report.placesDraftDifferences == nil {
			reports.append(report)
		}
		return (output, reports)
	}
}
