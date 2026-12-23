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

/// Numbered difference 24, on a cycle of more than one member (base corpus seed 3134): a cycle a root opens both from a
/// `@Sendable` builder and from a plain one. The tree writes the `@Sendable` family's functions and a plain copy of every
/// member (`__safeDI_…_`), each closing on the plain copy; node records write the plain family's first member, which calls
/// the `@Sendable` function of the next member, so the cycle closes on the `@Sendable` functions. Entry 69's proof
/// approves the root, since a plain caller may call a `@Sendable` function, which runs on its caller's executor
/// (`ConstructionBisimulation.contextsAlike(records:tree:)`). Each test compares the values, identities and creation order
/// the records' code builds with those 2.4.5's text builds.
struct SafeDIToolNodeRecordsSharedCycleFamiliesTests: ~Copyable {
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

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromRecordsBuildingTheTreesValues_whenTwoMembersCycleIsOpenedByBothFamilies(reversingFileOrder: Bool) async throws {
		try await expectRecordsBuildTheTreesValues(
			of: Self.twoMembers,
			reversingFileOrder: reversingFileOrder,
			probes: [
				DifferentialValueProbe(name: "plain family", expression: "{ let root = Root(); return root.otherBuilder.instantiate().first.secondBuilder.instantiate().firstBuilder.instantiate().secondBuilder.instantiate().firstBuilder.instantiate() }()"),
				DifferentialValueProbe(name: "sendable family", expression: "{ let root = Root(); return root.holderBuilder.instantiate().first.secondBuilder.instantiate().firstBuilder.instantiate().secondBuilder.instantiate().firstBuilder.instantiate() }()"),
			],
		)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromRecordsBuildingTheTreesValues_whenThreeMembersCycleIsOpenedByBothFamilies(reversingFileOrder: Bool) async throws {
		try await expectRecordsBuildTheTreesValues(
			of: Self.threeMembers,
			reversingFileOrder: reversingFileOrder,
			probes: [
				DifferentialValueProbe(name: "plain family", expression: "{ let root = Root(); return root.otherBuilder.instantiate().first.secondBuilder.instantiate().thirdBuilder.instantiate().firstBuilder.instantiate().secondBuilder.instantiate().thirdBuilder.instantiate().firstBuilder.instantiate() }()"),
				DifferentialValueProbe(name: "sendable family", expression: "{ let root = Root(); return root.holderBuilder.instantiate().first.secondBuilder.instantiate().thirdBuilder.instantiate().firstBuilder.instantiate().secondBuilder.instantiate().thirdBuilder.instantiate().firstBuilder.instantiate() }()"),
			],
		)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromRecordsBuildingTheTreesValues_whenThreeMembersOfMainActorRootCycleIsOpenedByBothFamilies(reversingFileOrder: Bool) async throws {
		try await expectRecordsBuildTheTreesValues(
			of: Self.threeMembersOfMainActorRoot,
			reversingFileOrder: reversingFileOrder,
			probes: [
				DifferentialValueProbe(name: "plain family", expression: "{ let root = MainActor.assumeIsolated { Root() }; return root.otherBuilder.instantiate().first.secondBuilder.instantiate().thirdBuilder.instantiate().firstBuilder.instantiate().secondBuilder.instantiate().thirdBuilder.instantiate().firstBuilder.instantiate() }()"),
				DifferentialValueProbe(name: "sendable family", expression: "{ let root = MainActor.assumeIsolated { Root() }; return root.holderBuilder.instantiate().first.secondBuilder.instantiate().thirdBuilder.instantiate().firstBuilder.instantiate().secondBuilder.instantiate().thirdBuilder.instantiate().firstBuilder.instantiate() }()"),
			],
		)
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func generate_laysOutRootFromRecordsBuildingTheTreesValues_whenOneMemberCycleIsOpenedByBothFamilies(reversingFileOrder: Bool) async throws {
		try await expectRecordsBuildTheTreesValues(
			of: Self.oneMember,
			reversingFileOrder: reversingFileOrder,
			probes: [
				DifferentialValueProbe(name: "plain family", expression: "{ let root = Root(); return root.first.anyFirstBuilder.instantiate().value.anyFirstBuilder.instantiate() }()"),
				DifferentialValueProbe(name: "sendable family", expression: "{ let root = Root(); return root.firstBuilder.instantiate().anyFirstBuilder.instantiate().value.anyFirstBuilder.instantiate() }()"),
			],
		)
	}

	// MARK: Private

	private var filesToDelete: [URL]

	private struct Cell {
		let fixtureFiles: [(name: String, content: String)]
		let recordsText: String
		let treeText: String
	}

	/// Generates `cell`'s files in the order given, or reversed, expects the records' text, and compares what `probes`
	/// build from it with what 2.4.5's text builds.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func expectRecordsBuildTheTreesValues(
		of cell: Cell,
		reversingFileOrder: Bool,
		probes: [DifferentialValueProbe],
		sourceLocation: SourceLocation = #_sourceLocation,
	) async throws {
		let ordered = reversingFileOrder ? Array(cell.fixtureFiles.reversed()) : cell.fixtureFiles
		var fixtureFiles = [String: String]()
		for (index, file) in ordered.enumerated() {
			fixtureFiles["F\(index)_\(file.name).swift"] = file.content
		}
		// The observer compares the records with the tree, whose text is 2.4.5's, and approves the root under entry 69.
		let output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixtureFiles, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let generatedFiles = try #require(output.generatedFiles, sourceLocation: sourceLocation)
		let rootFile = "F\(ordered.firstIndex { $0.name == "Root" }!)_Root+SafeDI.swift"
		#expect(generatedFiles[rootFile] == generatedFileHeader + cell.recordsText, sourceLocation: sourceLocation)
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles),
			knownRight: DifferentialValuePath(fixtureFiles: fixtureFiles, generatedFiles: generatedFiles.merging([rootFile: generatedFileHeader + cell.treeText]) { $1 }),
			probes: probes,
			samples: [],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		for difference in comparison.differences {
			Issue.record("The records' code builds other values than 2.4.5's for \(difference)\n\(comparison.report)", sourceLocation: sourceLocation)
		}
	}

	private static let twoMembers = Cell(
		fixtureFiles: [
			("Root", """
			@Instantiable(isRoot: true)
			public final class Root: Instantiable, @unchecked Sendable {
			    public init(holderBuilder: SendableInstantiator<Holder>, lazySecond: SendableLazilyInstantiated<Second>, otherBuilder: Instantiator<Other>) {
			        self.holderBuilder = holderBuilder
			        self.lazySecond = lazySecond
			        self.otherBuilder = otherBuilder
			    }

			    @Instantiated let holderBuilder: SendableInstantiator<Holder>
			    @Instantiated let lazySecond: SendableLazilyInstantiated<Second>
			    @Instantiated let otherBuilder: Instantiator<Other>
			    let differentialValueCreationStamp = Stamps.next()
			}

			\(DifferentialValueCreationStamp.counterDeclaration(named: "Stamps"))
			"""),
			("Holder", """
			@Instantiable
			public final class Holder: Instantiable, @unchecked Sendable {
			    public init(first: First) {
			        self.first = first
			    }

			    @Instantiated let first: First
			    let differentialValueCreationStamp = Stamps.next()
			}
			"""),
			("Other", """
			@Instantiable
			public final class Other: Instantiable, @unchecked Sendable {
			    public init(first: First) {
			        self.first = first
			    }

			    @Instantiated let first: First
			    let differentialValueCreationStamp = Stamps.next()
			}
			"""),
			("First", """
			@Instantiable
			public final class First: Instantiable, @unchecked Sendable {
			    public init(secondBuilder: Instantiator<Second>) {
			        self.secondBuilder = secondBuilder
			    }

			    @Instantiated let secondBuilder: Instantiator<Second>
			    let differentialValueCreationStamp = Stamps.next()
			}
			"""),
			("Second", """
			@Instantiable
			public final class Second: Instantiable, @unchecked Sendable {
			    public init(firstBuilder: Instantiator<First>) {
			        self.firstBuilder = firstBuilder
			    }

			    @Instantiated let firstBuilder: Instantiator<First>
			    let differentialValueCreationStamp = Stamps.next()
			}
			"""),
		],
		recordsText: """
		extension Root {
		    public convenience init() {
		        @Sendable nonisolated func __safeDI_first() -> First {
		            let secondBuilder = Instantiator<Second>(__safeDI_secondBuilder)
		            return First(secondBuilder: secondBuilder)
		        }
		        @Sendable nonisolated func __safeDI_secondBuilder() -> Second {
		            let firstBuilder = Instantiator<First>(__safeDI_first)
		            return Second(firstBuilder: firstBuilder)
		        }
		        @Sendable nonisolated func __safeDI_holderBuilder() -> Holder {
		            let first: First = __safeDI_first()
		            return Holder(first: first)
		        }
		        let holderBuilder = SendableInstantiator<Holder>(__safeDI_holderBuilder)
		        let lazySecond = SendableLazilyInstantiated<Second>(__safeDI_secondBuilder)
		        func __safeDI_first_() -> First {
		            let secondBuilder = Instantiator<Second>(__safeDI_secondBuilder_)
		            return First(secondBuilder: secondBuilder)
		        }
		        func __safeDI_secondBuilder_() -> Second {
		            let firstBuilder = Instantiator<First>(__safeDI_first_)
		            return Second(firstBuilder: firstBuilder)
		        }
		        func __safeDI_otherBuilder() -> Other {
		            let first: First = __safeDI_first_()
		            return Other(first: first)
		        }
		        let otherBuilder = Instantiator<Other>(__safeDI_otherBuilder)
		        self.init(holderBuilder: holderBuilder, lazySecond: lazySecond, otherBuilder: otherBuilder)
		    }
		}
		""",
		treeText: """
		extension Root {
		    public convenience init() {
		        @Sendable nonisolated func __safeDI_first() -> First {
		            let secondBuilder = Instantiator<Second>(__safeDI_secondBuilder)
		            return First(secondBuilder: secondBuilder)
		        }
		        @Sendable nonisolated func __safeDI_secondBuilder() -> Second {
		            let firstBuilder = Instantiator<First>(__safeDI_first)
		            return Second(firstBuilder: firstBuilder)
		        }
		        @Sendable nonisolated func __safeDI_holderBuilder() -> Holder {
		            let first: First = __safeDI_first()
		            return Holder(first: first)
		        }
		        let holderBuilder = SendableInstantiator<Holder>(__safeDI_holderBuilder)
		        let lazySecond = SendableLazilyInstantiated<Second>(__safeDI_secondBuilder)
		        func __safeDI_first_() -> First {
		            let secondBuilder = Instantiator<Second>(__safeDI_secondBuilder_)
		            return First(secondBuilder: secondBuilder)
		        }
		        func __safeDI_secondBuilder_() -> Second {
		            let firstBuilder = Instantiator<First>(__safeDI_first_)
		            return Second(firstBuilder: firstBuilder)
		        }
		        func __safeDI_otherBuilder() -> Other {
		            let first: First = __safeDI_first_()
		            return Other(first: first)
		        }
		        let otherBuilder = Instantiator<Other>(__safeDI_otherBuilder)
		        self.init(holderBuilder: holderBuilder, lazySecond: lazySecond, otherBuilder: otherBuilder)
		    }
		}
		""",
	)

	private static let threeMembers = Cell(
		fixtureFiles: [
			("Root", """
			@Instantiable(isRoot: true)
			public final class Root: Instantiable, @unchecked Sendable {
			    public init(holderBuilder: SendableInstantiator<Holder>, lazySecond: SendableLazilyInstantiated<Second>, otherBuilder: Instantiator<Other>) {
			        self.holderBuilder = holderBuilder
			        self.lazySecond = lazySecond
			        self.otherBuilder = otherBuilder
			    }

			    @Instantiated let holderBuilder: SendableInstantiator<Holder>
			    @Instantiated let lazySecond: SendableLazilyInstantiated<Second>
			    @Instantiated let otherBuilder: Instantiator<Other>
			    let differentialValueCreationStamp = Stamps.next()
			}

			\(DifferentialValueCreationStamp.counterDeclaration(named: "Stamps"))
			"""),
			("Holder", """
			@Instantiable
			public final class Holder: Instantiable, @unchecked Sendable {
			    public init(first: First) {
			        self.first = first
			    }

			    @Instantiated let first: First
			    let differentialValueCreationStamp = Stamps.next()
			}
			"""),
			("Other", """
			@Instantiable
			public final class Other: Instantiable, @unchecked Sendable {
			    public init(first: First) {
			        self.first = first
			    }

			    @Instantiated let first: First
			    let differentialValueCreationStamp = Stamps.next()
			}
			"""),
			("First", """
			@Instantiable
			public final class First: Instantiable, @unchecked Sendable {
			    public init(secondBuilder: Instantiator<Second>) {
			        self.secondBuilder = secondBuilder
			    }

			    @Instantiated let secondBuilder: Instantiator<Second>
			    let differentialValueCreationStamp = Stamps.next()
			}
			"""),
			("Second", """
			@Instantiable
			public final class Second: Instantiable, @unchecked Sendable {
			    public init(thirdBuilder: Instantiator<Third>) {
			        self.thirdBuilder = thirdBuilder
			    }

			    @Instantiated let thirdBuilder: Instantiator<Third>
			    let differentialValueCreationStamp = Stamps.next()
			}
			"""),
			("Third", """
			@Instantiable
			public final class Third: Instantiable, @unchecked Sendable {
			    public init(firstBuilder: Instantiator<First>) {
			        self.firstBuilder = firstBuilder
			    }

			    @Instantiated let firstBuilder: Instantiator<First>
			    let differentialValueCreationStamp = Stamps.next()
			}
			"""),
		],
		recordsText: """
		extension Root {
		    public convenience init() {
		        @Sendable nonisolated func __safeDI_first() -> First {
		            let secondBuilder = Instantiator<Second>(__safeDI_secondBuilder)
		            return First(secondBuilder: secondBuilder)
		        }
		        @Sendable nonisolated func __safeDI_secondBuilder() -> Second {
		            let thirdBuilder = Instantiator<Third>(__safeDI_thirdBuilder)
		            return Second(thirdBuilder: thirdBuilder)
		        }
		        @Sendable nonisolated func __safeDI_thirdBuilder() -> Third {
		            let firstBuilder = Instantiator<First>(__safeDI_first)
		            return Third(firstBuilder: firstBuilder)
		        }
		        @Sendable nonisolated func __safeDI_holderBuilder() -> Holder {
		            let first: First = __safeDI_first()
		            return Holder(first: first)
		        }
		        let holderBuilder = SendableInstantiator<Holder>(__safeDI_holderBuilder)
		        let lazySecond = SendableLazilyInstantiated<Second>(__safeDI_secondBuilder)
		        func __safeDI_first_() -> First {
		            let secondBuilder = Instantiator<Second>(__safeDI_secondBuilder_)
		            return First(secondBuilder: secondBuilder)
		        }
		        func __safeDI_secondBuilder_() -> Second {
		            let thirdBuilder = Instantiator<Third>(__safeDI_thirdBuilder_)
		            return Second(thirdBuilder: thirdBuilder)
		        }
		        func __safeDI_thirdBuilder_() -> Third {
		            let firstBuilder = Instantiator<First>(__safeDI_first_)
		            return Third(firstBuilder: firstBuilder)
		        }
		        func __safeDI_otherBuilder() -> Other {
		            let first: First = __safeDI_first_()
		            return Other(first: first)
		        }
		        let otherBuilder = Instantiator<Other>(__safeDI_otherBuilder)
		        self.init(holderBuilder: holderBuilder, lazySecond: lazySecond, otherBuilder: otherBuilder)
		    }
		}
		""",
		treeText: """
		extension Root {
		    public convenience init() {
		        @Sendable nonisolated func __safeDI_first() -> First {
		            let secondBuilder = Instantiator<Second>(__safeDI_secondBuilder)
		            return First(secondBuilder: secondBuilder)
		        }
		        @Sendable nonisolated func __safeDI_secondBuilder() -> Second {
		            let thirdBuilder = Instantiator<Third>(__safeDI_thirdBuilder)
		            return Second(thirdBuilder: thirdBuilder)
		        }
		        @Sendable nonisolated func __safeDI_thirdBuilder() -> Third {
		            let firstBuilder = Instantiator<First>(__safeDI_first)
		            return Third(firstBuilder: firstBuilder)
		        }
		        @Sendable nonisolated func __safeDI_holderBuilder() -> Holder {
		            let first: First = __safeDI_first()
		            return Holder(first: first)
		        }
		        let holderBuilder = SendableInstantiator<Holder>(__safeDI_holderBuilder)
		        let lazySecond = SendableLazilyInstantiated<Second>(__safeDI_secondBuilder)
		        func __safeDI_first_() -> First {
		            let secondBuilder = Instantiator<Second>(__safeDI_secondBuilder_)
		            return First(secondBuilder: secondBuilder)
		        }
		        func __safeDI_secondBuilder_() -> Second {
		            let thirdBuilder = Instantiator<Third>(__safeDI_thirdBuilder_)
		            return Second(thirdBuilder: thirdBuilder)
		        }
		        func __safeDI_thirdBuilder_() -> Third {
		            let firstBuilder = Instantiator<First>(__safeDI_first_)
		            return Third(firstBuilder: firstBuilder)
		        }
		        func __safeDI_otherBuilder() -> Other {
		            let first: First = __safeDI_first_()
		            return Other(first: first)
		        }
		        let otherBuilder = Instantiator<Other>(__safeDI_otherBuilder)
		        self.init(holderBuilder: holderBuilder, lazySecond: lazySecond, otherBuilder: otherBuilder)
		    }
		}
		""",
	)

	private static let threeMembersOfMainActorRoot = Cell(
		fixtureFiles: [
			("Root", """
			@MainActor @Instantiable(isRoot: true)
			public final class Root: Instantiable, @unchecked Sendable {
			    public init(holderBuilder: SendableInstantiator<Holder>, lazySecond: SendableLazilyInstantiated<Second>, otherBuilder: Instantiator<Other>) {
			        self.holderBuilder = holderBuilder
			        self.lazySecond = lazySecond
			        self.otherBuilder = otherBuilder
			    }

			    @Instantiated let holderBuilder: SendableInstantiator<Holder>
			    @Instantiated let lazySecond: SendableLazilyInstantiated<Second>
			    @Instantiated let otherBuilder: Instantiator<Other>
			    let differentialValueCreationStamp = Stamps.next()
			}

			\(DifferentialValueCreationStamp.counterDeclaration(named: "Stamps"))
			"""),
			("Holder", """
			@Instantiable
			public final class Holder: Instantiable, @unchecked Sendable {
			    public init(first: First) {
			        self.first = first
			    }

			    @Instantiated let first: First
			    let differentialValueCreationStamp = Stamps.next()
			}
			"""),
			("Other", """
			@Instantiable
			public final class Other: Instantiable, @unchecked Sendable {
			    public init(first: First) {
			        self.first = first
			    }

			    @Instantiated let first: First
			    let differentialValueCreationStamp = Stamps.next()
			}
			"""),
			("First", """
			@Instantiable
			public final class First: Instantiable, @unchecked Sendable {
			    public init(secondBuilder: Instantiator<Second>) {
			        self.secondBuilder = secondBuilder
			    }

			    @Instantiated let secondBuilder: Instantiator<Second>
			    let differentialValueCreationStamp = Stamps.next()
			}
			"""),
			("Second", """
			@Instantiable
			public final class Second: Instantiable, @unchecked Sendable {
			    public init(thirdBuilder: Instantiator<Third>) {
			        self.thirdBuilder = thirdBuilder
			    }

			    @Instantiated let thirdBuilder: Instantiator<Third>
			    let differentialValueCreationStamp = Stamps.next()
			}
			"""),
			("Third", """
			@Instantiable
			public final class Third: Instantiable, @unchecked Sendable {
			    public init(firstBuilder: Instantiator<First>) {
			        self.firstBuilder = firstBuilder
			    }

			    @Instantiated let firstBuilder: Instantiator<First>
			    let differentialValueCreationStamp = Stamps.next()
			}
			"""),
		],
		recordsText: """
		extension Root {
		    public convenience init() {
		        @Sendable nonisolated func __safeDI_first() -> First {
		            let secondBuilder = Instantiator<Second>(__safeDI_secondBuilder)
		            return First(secondBuilder: secondBuilder)
		        }
		        @Sendable nonisolated func __safeDI_secondBuilder() -> Second {
		            let thirdBuilder = Instantiator<Third>(__safeDI_thirdBuilder)
		            return Second(thirdBuilder: thirdBuilder)
		        }
		        @Sendable nonisolated func __safeDI_thirdBuilder() -> Third {
		            let firstBuilder = Instantiator<First>(__safeDI_first)
		            return Third(firstBuilder: firstBuilder)
		        }
		        @Sendable nonisolated func __safeDI_holderBuilder() -> Holder {
		            let first: First = __safeDI_first()
		            return Holder(first: first)
		        }
		        let holderBuilder = SendableInstantiator<Holder>(__safeDI_holderBuilder)
		        let lazySecond = SendableLazilyInstantiated<Second>(__safeDI_secondBuilder)
		        func __safeDI_first_() -> First {
		            let secondBuilder = Instantiator<Second>(__safeDI_secondBuilder_)
		            return First(secondBuilder: secondBuilder)
		        }
		        func __safeDI_secondBuilder_() -> Second {
		            let thirdBuilder = Instantiator<Third>(__safeDI_thirdBuilder_)
		            return Second(thirdBuilder: thirdBuilder)
		        }
		        func __safeDI_thirdBuilder_() -> Third {
		            let firstBuilder = Instantiator<First>(__safeDI_first_)
		            return Third(firstBuilder: firstBuilder)
		        }
		        func __safeDI_otherBuilder() -> Other {
		            let first: First = __safeDI_first_()
		            return Other(first: first)
		        }
		        let otherBuilder = Instantiator<Other>(__safeDI_otherBuilder)
		        self.init(holderBuilder: holderBuilder, lazySecond: lazySecond, otherBuilder: otherBuilder)
		    }
		}
		""",
		treeText: """
		extension Root {
		    public convenience init() {
		        @Sendable nonisolated func __safeDI_first() -> First {
		            let secondBuilder = Instantiator<Second>(__safeDI_secondBuilder)
		            return First(secondBuilder: secondBuilder)
		        }
		        @Sendable nonisolated func __safeDI_secondBuilder() -> Second {
		            let thirdBuilder = Instantiator<Third>(__safeDI_thirdBuilder)
		            return Second(thirdBuilder: thirdBuilder)
		        }
		        @Sendable nonisolated func __safeDI_thirdBuilder() -> Third {
		            let firstBuilder = Instantiator<First>(__safeDI_first)
		            return Third(firstBuilder: firstBuilder)
		        }
		        @Sendable nonisolated func __safeDI_holderBuilder() -> Holder {
		            let first: First = __safeDI_first()
		            return Holder(first: first)
		        }
		        let holderBuilder = SendableInstantiator<Holder>(__safeDI_holderBuilder)
		        let lazySecond = SendableLazilyInstantiated<Second>(__safeDI_secondBuilder)
		        func __safeDI_first_() -> First {
		            let secondBuilder = Instantiator<Second>(__safeDI_secondBuilder_)
		            return First(secondBuilder: secondBuilder)
		        }
		        func __safeDI_secondBuilder_() -> Second {
		            let thirdBuilder = Instantiator<Third>(__safeDI_thirdBuilder_)
		            return Second(thirdBuilder: thirdBuilder)
		        }
		        func __safeDI_thirdBuilder_() -> Third {
		            let firstBuilder = Instantiator<First>(__safeDI_first_)
		            return Third(firstBuilder: firstBuilder)
		        }
		        func __safeDI_otherBuilder() -> Other {
		            let first: First = __safeDI_first_()
		            return Other(first: first)
		        }
		        let otherBuilder = Instantiator<Other>(__safeDI_otherBuilder)
		        self.init(holderBuilder: holderBuilder, lazySecond: lazySecond, otherBuilder: otherBuilder)
		    }
		}
		""",
	)

	/// A cycle of one member, closed by an erased `Sendable` builder of its own type, that the root opens by value and
	/// from a `Sendable` builder: both families close on the one `@Sendable` function, so the records share it.
	private static let oneMember = Cell(
		fixtureFiles: [
			("Root", """
			@Instantiable(isRoot: true)
			public final class Root: Instantiable {
			    public init(first: First, firstBuilder: SendableInstantiator<First>) {
			        self.first = first
			        self.firstBuilder = firstBuilder
			    }

			    @Instantiated let first: First
			    @Instantiated let firstBuilder: SendableInstantiator<First>
			    let differentialValueCreationStamp = Stamps.next()
			}

			\(DifferentialValueCreationStamp.counterDeclaration(named: "Stamps"))
			"""),
			("First", """
			@Instantiable
			public final class First: Instantiable, @unchecked Sendable {
			    public init(anyFirstBuilder: SendableErasedInstantiator<(), AnyFirst>) {
			        self.anyFirstBuilder = anyFirstBuilder
			    }

			    @Instantiated(fulfilledByType: "First", erasedToConcreteExistential: true) let anyFirstBuilder: SendableErasedInstantiator<(), AnyFirst>
			    let differentialValueCreationStamp = Stamps.next()
			}

			public final class AnyFirst: Sendable {
			    public init(_ value: First) {
			        self.value = value
			    }

			    public let value: First
			}
			"""),
		],
		recordsText: """
		extension Root {
		    public convenience init() {
		        @Sendable nonisolated func __safeDI_anyFirstBuilder() -> First {
		            let anyFirstBuilder = SendableErasedInstantiator<(), AnyFirst> {
		                AnyFirst(__safeDI_anyFirstBuilder())
		            }
		            return First(anyFirstBuilder: anyFirstBuilder)
		        }
		        func __safeDI_first() -> First {
		            let anyFirstBuilder = SendableErasedInstantiator<(), AnyFirst> {
		                AnyFirst(__safeDI_anyFirstBuilder())
		            }
		            return First(anyFirstBuilder: anyFirstBuilder)
		        }
		        let first: First = __safeDI_first()
		        let firstBuilder = SendableInstantiator<First>(__safeDI_anyFirstBuilder)
		        self.init(first: first, firstBuilder: firstBuilder)
		    }
		}
		""",
		treeText: """
		extension Root {
		    public convenience init() {
		        @Sendable nonisolated func __safeDI_anyFirstBuilder() -> First {
		            let anyFirstBuilder = SendableErasedInstantiator<(), AnyFirst> {
		                AnyFirst(__safeDI_anyFirstBuilder())
		            }
		            return First(anyFirstBuilder: anyFirstBuilder)
		        }
		        func __safeDI_first() -> First {
		            let anyFirstBuilder = SendableErasedInstantiator<(), AnyFirst> {
		                AnyFirst(__safeDI_anyFirstBuilder())
		            }
		            return First(anyFirstBuilder: anyFirstBuilder)
		        }
		        let first: First = __safeDI_first()
		        let firstBuilder = SendableInstantiator<First>(__safeDI_anyFirstBuilder)
		        self.init(first: first, firstBuilder: firstBuilder)
		    }
		}
		""",
	)
}
