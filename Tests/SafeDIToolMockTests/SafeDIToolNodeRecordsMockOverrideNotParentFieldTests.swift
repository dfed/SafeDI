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

/// An internal mock root whose children receive one label as two types, laid out from the node records of its world
/// (`NodeRecords+MockOverrideNotParentField.swift`). `mock()` binds each value under a name that carries its type, and
/// the function of each node that receives the label binds it again under the label, from the name of its type.
struct SafeDIToolNodeRecordsMockOverrideNotParentFieldTests: ~Copyable {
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
	mutating func mock_bindsLabelAgainInEachReceiversFunction_whenRootNamesTwoTypesOfOneLabelApart() async throws {
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: Self.fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}

		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		// Each value named apart is bound by `mock()` under its name, and read by that name in the first line of the
		// function of each node that receives its label: in a function handed its configuration, and in the one an
		// `Instantiator` of the root calls.
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            thing_Thing: (() -> Thing)? = nil,
		            thing_Instantiator__Thing: (() -> Thing)? = nil,
		            leaf: Leaf.SafeDIMockConfiguration = .init(),
		            secondBuilder: ((Instantiator<Thing>) -> Second)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                thing_Thing: thing_Thing,
		                thing_Instantiator__Thing: thing_Instantiator__Thing,
		                leaf: leaf,
		                secondBuilder: secondBuilder
		            )
		        }

		        var thing_Thing: (() -> Thing)? { __safeDI_storage.thing_Thing }
		        var thing_Instantiator__Thing: (() -> Thing)? { __safeDI_storage.thing_Instantiator__Thing }
		        var leaf: Leaf.SafeDIMockConfiguration { __safeDI_storage.leaf }
		        var secondBuilder: ((Instantiator<Thing>) -> Second)? { __safeDI_storage.secondBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                thing_Thing: (() -> Thing)?,
		                thing_Instantiator__Thing: (() -> Thing)?,
		                leaf: Leaf.SafeDIMockConfiguration,
		                secondBuilder: ((Instantiator<Thing>) -> Second)?
		            ) {
		                self.thing_Thing = thing_Thing
		                self.thing_Instantiator__Thing = thing_Instantiator__Thing
		                self.leaf = leaf
		                self.secondBuilder = secondBuilder
		            }

		            let thing_Thing: (() -> Thing)?
		            let thing_Instantiator__Thing: (() -> Thing)?
		            let leaf: Leaf.SafeDIMockConfiguration
		            let secondBuilder: ((Instantiator<Thing>) -> Second)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let thing_Thing = if let safeDIBuilder = safeDIOverrides.thing_Thing { safeDIBuilder() } else { Thing() }
		        func __safeDI_thing_Instantiator__Thing() -> Thing {
		            if let safeDIBuilder = safeDIOverrides.thing_Instantiator__Thing { safeDIBuilder() } else { Thing() }
		        }
		        let thing_Instantiator__Thing = Instantiator<Thing>(__safeDI_thing_Instantiator__Thing)
		        func __safeDI_first(safeDIOverrides: ((Thing) -> First)?) -> First {
		            let thing: Thing = thing_Thing
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(thing) } else { First(thing: thing) }
		        }
		        func __safeDI_second(safeDIOverrides: ((Instantiator<Thing>) -> Second)?) -> Second {
		            let thing: Instantiator<Thing> = thing_Instantiator__Thing
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(thing) } else { Second(thing: thing) }
		        }
		        func __safeDI_leaf(safeDIOverrides: Leaf.SafeDIMockConfiguration) -> Leaf {
		            let first: First = __safeDI_first(safeDIOverrides: safeDIOverrides.first)
		            let second: Second = __safeDI_second(safeDIOverrides: safeDIOverrides.second)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(first, second) } else { Leaf(first: first, second: second) }
		        }
		        let leaf: Leaf = __safeDI_leaf(safeDIOverrides: safeDIOverrides.leaf)
		        func __safeDI_secondBuilder() -> Second {
		            let thing: Instantiator<Thing> = thing_Instantiator__Thing
		            return if let safeDIBuilder = safeDIOverrides.secondBuilder { safeDIBuilder(thing) } else { Second(thing: thing) }
		        }
		        let secondBuilder = Instantiator<Second>(__safeDI_secondBuilder)
		        return Root(leaf: leaf, secondBuilder: secondBuilder)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Root+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenEveryPlaceOfTreeNamedApartIsOverridden() async throws {
		let walkOutput = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: Self.fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let (output, _) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: Self.fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		// The two write other text, so the comparison is of two programs.
		#expect(output.mockFiles["Root+SafeDIMock.swift"] != walkOutput.mockFiles["Root+SafeDIMock.swift"])
		let overridden = """
		Root.mock(safeDIOverrides: .init(\
		thing_Thing: { marked(Thing(), "thing_Thing") }, \
		thing_Instantiator__Thing: { marked(Thing(), "thing_Instantiator__Thing") }, \
		leaf: .init(first: { marked(First(thing: $0), "leaf.first") }, second: { marked(Second(thing: $0), "leaf.second") }, { marked(Leaf(first: $0, second: $1), "leaf") }), \
		secondBuilder: { marked(Second(thing: $0), "secondBuilder") }))
		"""
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: Self.fixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: Self.fixture, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: [
				DifferentialValueProbe("Root.mock()"),
				DifferentialValueProbe("Root.mock().leaf.second.thing.instantiate()"),
				DifferentialValueProbe("Root.mock().secondBuilder.instantiate().thing.instantiate()"),
				DifferentialValueProbe(name: "overridden root", expression: overridden),
				DifferentialValueProbe(name: "overridden value of the constant’s instantiator", expression: "\(overridden).leaf.second.thing.instantiate()"),
				DifferentialValueProbe(name: "overridden instantiator", expression: "\(overridden).secondBuilder.instantiate()"),
				DifferentialValueProbe(name: "overridden value of the instantiator’s instantiator", expression: "\(overridden).secondBuilder.instantiate().thing.instantiate()"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
		// Every override was read: each marks a value its closure built.
		for marker in ["thing_Thing", "thing_Instantiator__Thing", "leaf.first", "leaf.second", "leaf", "secondBuilder"] {
			#expect(comparison.featureDescription.contains("\"\(marker)\""), "No value is marked \(marker):\n\(comparison.featureDescription)")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutNodesBesideDeclarationOfTheLabel_whenNodeBelowRootBuildsLabelNamedApart() async throws {
		// `Inner` builds a third `thing` of its own, which its child receives: that declaration hides the names the root
		// binds apart from `User`, which reads `Inner`'s `thing`, as the walk hands it.
		let fixture = Self.fixture.merging(Self.fixtureOfLabelBuiltBelowRoot) { $1 }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}

		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            thing_Thing: (() -> Thing)? = nil,
		            thing_Instantiator__Thing: (() -> Thing)? = nil,
		            leaf: Leaf.SafeDIMockConfiguration = .init(),
		            inner: Inner.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                thing_Thing: thing_Thing,
		                thing_Instantiator__Thing: thing_Instantiator__Thing,
		                leaf: leaf,
		                inner: inner
		            )
		        }

		        var thing_Thing: (() -> Thing)? { __safeDI_storage.thing_Thing }
		        var thing_Instantiator__Thing: (() -> Thing)? { __safeDI_storage.thing_Instantiator__Thing }
		        var leaf: Leaf.SafeDIMockConfiguration { __safeDI_storage.leaf }
		        var inner: Inner.SafeDIMockConfiguration { __safeDI_storage.inner }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                thing_Thing: (() -> Thing)?,
		                thing_Instantiator__Thing: (() -> Thing)?,
		                leaf: Leaf.SafeDIMockConfiguration,
		                inner: Inner.SafeDIMockConfiguration
		            ) {
		                self.thing_Thing = thing_Thing
		                self.thing_Instantiator__Thing = thing_Instantiator__Thing
		                self.leaf = leaf
		                self.inner = inner
		            }

		            let thing_Thing: (() -> Thing)?
		            let thing_Instantiator__Thing: (() -> Thing)?
		            let leaf: Leaf.SafeDIMockConfiguration
		            let inner: Inner.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let thing_Thing = if let safeDIBuilder = safeDIOverrides.thing_Thing { safeDIBuilder() } else { Thing() }
		        func __safeDI_thing_Instantiator__Thing() -> Thing {
		            if let safeDIBuilder = safeDIOverrides.thing_Instantiator__Thing { safeDIBuilder() } else { Thing() }
		        }
		        let thing_Instantiator__Thing = Instantiator<Thing>(__safeDI_thing_Instantiator__Thing)
		        func __safeDI_first(safeDIOverrides: ((Thing) -> First)?) -> First {
		            let thing: Thing = thing_Thing
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(thing) } else { First(thing: thing) }
		        }
		        func __safeDI_second(safeDIOverrides: ((Instantiator<Thing>) -> Second)?) -> Second {
		            let thing: Instantiator<Thing> = thing_Instantiator__Thing
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(thing) } else { Second(thing: thing) }
		        }
		        func __safeDI_leaf(safeDIOverrides: Leaf.SafeDIMockConfiguration) -> Leaf {
		            let first: First = __safeDI_first(safeDIOverrides: safeDIOverrides.first)
		            let second: Second = __safeDI_second(safeDIOverrides: safeDIOverrides.second)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(first, second) } else { Leaf(first: first, second: second) }
		        }
		        let leaf: Leaf = __safeDI_leaf(safeDIOverrides: safeDIOverrides.leaf)
		        func __safeDI_inner(safeDIOverrides: Inner.SafeDIMockConfiguration) -> Inner {
		            let thing = if let safeDIBuilder = safeDIOverrides.thing { safeDIBuilder() } else { Other() }
		            let user = if let safeDIBuilder = safeDIOverrides.user { safeDIBuilder(thing) } else { User(thing: thing) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(thing, user) } else { Inner(thing: thing, user: user) }
		        }
		        let inner: Inner = __safeDI_inner(safeDIOverrides: safeDIOverrides.inner)
		        return Root(leaf: leaf, inner: inner)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Root+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsNamesInTheWalksOrderOnEveryRun_whenRootNamesTwentyValuesApart() async throws {
		// Ten labels, each received as a value and as an `Instantiator`: twenty children the root names apart, whose
		// names the records look up by label and type and never list.
		let labels = (0..<10).map { "value\($0)" }
		let fixture = [
			"""
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(leaf: Leaf) {
			        self.leaf = leaf
			    }

			    @Instantiated let leaf: Leaf
			}

			@Instantiable
			public final class Leaf: Instantiable {
			    public init(first: First, second: Second) {
			        self.first = first
			        self.second = second
			    }

			    @Instantiated let first: First
			    @Instantiated let second: Second
			}

			@Instantiable
			public final class First: Instantiable {
			    public init(\(labels.indices.map { "\(labels[$0]): Thing\($0)" }.joined(separator: ", "))) {
			\(labels.map { "        self.\($0) = \($0)" }.joined(separator: "\n"))
			    }

			\(labels.indices.map { "    @Received let \(labels[$0]): Thing\($0)" }.joined(separator: "\n"))
			}

			@Instantiable
			public final class Second: Instantiable {
			    public init(\(labels.indices.map { "\(labels[$0]): Instantiator<Thing\($0)>" }.joined(separator: ", "))) {
			\(labels.map { "        self.\($0) = \($0)" }.joined(separator: "\n"))
			    }

			\(labels.indices.map { "    @Received let \(labels[$0]): Instantiator<Thing\($0)>" }.joined(separator: "\n"))
			}

			\(labels.indices.map { "@Instantiable\npublic final class Thing\($0): Instantiable {\n    public init() {}\n}" }.joined(separator: "\n\n"))
			""",
		]
		let walkOutput = try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		var runs = [String]()
		for _ in 0..<2 {
			let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
				try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
			}
			#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
			try runs.append(#require(output.mockFiles["Root+SafeDIMock.swift"]))
		}
		#expect(runs[0] == runs[1])
		// The values `mock()`'s body binds, in order: each line of its own indentation that binds a name.
		func namesBound(in mock: String) -> [String] {
			mock.split(separator: "\n").compactMap { line in
				line.hasPrefix("        let ") ? line.dropFirst("        let ".count).prefix { $0 != " " && $0 != ":" }.description : nil
			}
		}
		let expectedNames = labels.indices.map { "\(labels[$0])_Thing\($0)" } + labels.indices.map { "\(labels[$0])_Instantiator__Thing\($0)" } + ["leaf"]
		#expect(namesBound(in: runs[0]) == expectedNames)
		#expect(try namesBound(in: #require(walkOutput.mockFiles["Root+SafeDIMock.swift"])) == expectedNames)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsRenameFromNameApart_whenTypeRenamesLabelRootNamesApart() async throws {
		// `Third` renames `thing`, which the root names apart as `thing_Thing` beside `thing_Instantiator__Thing`, so its
		// rename reads `thing_Thing`, the name of the form it renames, as the walk reads it (`mockNamesReadApart(in:)`).
		let fixture = Self.fixture.merging([
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable, Marked {
			    public init(leaf: Leaf, third: Third) {
			        self.leaf = leaf
			        self.third = third
			    }

			    @Instantiated let leaf: Leaf
			    @Instantiated let third: Third
			    public var marker = "built"
			}
			""",
			"Third.swift": """
			@Instantiable
			public final class Third: Instantiable, Marked {
			    public init(renamed: Thing) {
			        self.renamed = renamed
			    }

			    @Received(fulfilledByDependencyNamed: "thing", ofType: Thing.self) let renamed: Thing
			    public var marker = "built"
			}
			""",
		]) { $1 }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}

		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            thing_Thing: (() -> Thing)? = nil,
		            thing_Instantiator__Thing: (() -> Thing)? = nil,
		            leaf: Leaf.SafeDIMockConfiguration = .init(),
		            third: ((Thing) -> Third)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                thing_Thing: thing_Thing,
		                thing_Instantiator__Thing: thing_Instantiator__Thing,
		                leaf: leaf,
		                third: third
		            )
		        }

		        var thing_Thing: (() -> Thing)? { __safeDI_storage.thing_Thing }
		        var thing_Instantiator__Thing: (() -> Thing)? { __safeDI_storage.thing_Instantiator__Thing }
		        var leaf: Leaf.SafeDIMockConfiguration { __safeDI_storage.leaf }
		        var third: ((Thing) -> Third)? { __safeDI_storage.third }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                thing_Thing: (() -> Thing)?,
		                thing_Instantiator__Thing: (() -> Thing)?,
		                leaf: Leaf.SafeDIMockConfiguration,
		                third: ((Thing) -> Third)?
		            ) {
		                self.thing_Thing = thing_Thing
		                self.thing_Instantiator__Thing = thing_Instantiator__Thing
		                self.leaf = leaf
		                self.third = third
		            }

		            let thing_Thing: (() -> Thing)?
		            let thing_Instantiator__Thing: (() -> Thing)?
		            let leaf: Leaf.SafeDIMockConfiguration
		            let third: ((Thing) -> Third)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let thing_Thing = if let safeDIBuilder = safeDIOverrides.thing_Thing { safeDIBuilder() } else { Thing() }
		        func __safeDI_thing_Instantiator__Thing() -> Thing {
		            if let safeDIBuilder = safeDIOverrides.thing_Instantiator__Thing { safeDIBuilder() } else { Thing() }
		        }
		        let thing_Instantiator__Thing = Instantiator<Thing>(__safeDI_thing_Instantiator__Thing)
		        func __safeDI_first(safeDIOverrides: ((Thing) -> First)?) -> First {
		            let thing: Thing = thing_Thing
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(thing) } else { First(thing: thing) }
		        }
		        func __safeDI_second(safeDIOverrides: ((Instantiator<Thing>) -> Second)?) -> Second {
		            let thing: Instantiator<Thing> = thing_Instantiator__Thing
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(thing) } else { Second(thing: thing) }
		        }
		        func __safeDI_leaf(safeDIOverrides: Leaf.SafeDIMockConfiguration) -> Leaf {
		            let first: First = __safeDI_first(safeDIOverrides: safeDIOverrides.first)
		            let second: Second = __safeDI_second(safeDIOverrides: safeDIOverrides.second)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(first, second) } else { Leaf(first: first, second: second) }
		        }
		        let leaf: Leaf = __safeDI_leaf(safeDIOverrides: safeDIOverrides.leaf)
		        func __safeDI_third() -> Third {
		            let renamed: Thing = thing_Thing // Declared as Third.renamed
		            return if let safeDIBuilder = safeDIOverrides.third { safeDIBuilder(renamed) } else { Third(renamed: renamed) }
		        }
		        let third: Third = __safeDI_third()
		        return Root(leaf: leaf, third: third)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Root+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsRenameUnderLabelRootNamesApart_whenTypeRenamesAnotherLabelToIt() async throws {
		// `Third` renames `source` to `thing`, which the root names apart, so `First` beneath `Third` reads `Third`’s rename,
		// the nearest declaration of `thing`, and not the root’s name apart.
		let fixture = Self.fixture.merging([
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable, Marked {
			    public init(leaf: Leaf, third: Third) {
			        self.leaf = leaf
			        self.third = third
			    }

			    @Instantiated let leaf: Leaf
			    @Instantiated let third: Third
			    public var marker = "built"
			}
			""",
			"Third.swift": """
			@Instantiable
			public final class Third: Instantiable, Marked {
			    public init(thing: Thing, first: First) {
			        self.thing = thing
			        self.first = first
			    }

			    @Received(fulfilledByDependencyNamed: "source", ofType: Thing.self) let thing: Thing
			    @Instantiated let first: First
			    public var marker = "built"
			}
			""",
		]) { $1 }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}

		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            thing_Thing: (() -> Thing)? = nil,
		            thing_Instantiator__Thing: (() -> Thing)? = nil,
		            leaf: Leaf.SafeDIMockConfiguration = .init(),
		            source: (() -> Thing)? = nil,
		            third: Third.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                thing_Thing: thing_Thing,
		                thing_Instantiator__Thing: thing_Instantiator__Thing,
		                leaf: leaf,
		                source: source,
		                third: third
		            )
		        }

		        var thing_Thing: (() -> Thing)? { __safeDI_storage.thing_Thing }
		        var thing_Instantiator__Thing: (() -> Thing)? { __safeDI_storage.thing_Instantiator__Thing }
		        var leaf: Leaf.SafeDIMockConfiguration { __safeDI_storage.leaf }
		        var source: (() -> Thing)? { __safeDI_storage.source }
		        var third: Third.SafeDIMockConfiguration { __safeDI_storage.third }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                thing_Thing: (() -> Thing)?,
		                thing_Instantiator__Thing: (() -> Thing)?,
		                leaf: Leaf.SafeDIMockConfiguration,
		                source: (() -> Thing)?,
		                third: Third.SafeDIMockConfiguration
		            ) {
		                self.thing_Thing = thing_Thing
		                self.thing_Instantiator__Thing = thing_Instantiator__Thing
		                self.leaf = leaf
		                self.source = source
		                self.third = third
		            }

		            let thing_Thing: (() -> Thing)?
		            let thing_Instantiator__Thing: (() -> Thing)?
		            let leaf: Leaf.SafeDIMockConfiguration
		            let source: (() -> Thing)?
		            let third: Third.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let thing_Thing = if let safeDIBuilder = safeDIOverrides.thing_Thing { safeDIBuilder() } else { Thing() }
		        func __safeDI_thing_Instantiator__Thing() -> Thing {
		            if let safeDIBuilder = safeDIOverrides.thing_Instantiator__Thing { safeDIBuilder() } else { Thing() }
		        }
		        let thing_Instantiator__Thing = Instantiator<Thing>(__safeDI_thing_Instantiator__Thing)
		        func __safeDI_first(safeDIOverrides: ((Thing) -> First)?) -> First {
		            let thing: Thing = thing_Thing
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(thing) } else { First(thing: thing) }
		        }
		        func __safeDI_second(safeDIOverrides: ((Instantiator<Thing>) -> Second)?) -> Second {
		            let thing: Instantiator<Thing> = thing_Instantiator__Thing
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(thing) } else { Second(thing: thing) }
		        }
		        func __safeDI_leaf(safeDIOverrides: Leaf.SafeDIMockConfiguration) -> Leaf {
		            let first: First = __safeDI_first(safeDIOverrides: safeDIOverrides.first)
		            let second: Second = __safeDI_second(safeDIOverrides: safeDIOverrides.second)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(first, second) } else { Leaf(first: first, second: second) }
		        }
		        let leaf: Leaf = __safeDI_leaf(safeDIOverrides: safeDIOverrides.leaf)
		        let source = if let safeDIBuilder = safeDIOverrides.source { safeDIBuilder() } else { Thing() }
		        func __safeDI_third(safeDIOverrides: Third.SafeDIMockConfiguration) -> Third {
		            let thing: Thing = source // Declared as Third.thing
		            let first = if let safeDIBuilder = safeDIOverrides.first { safeDIBuilder(thing) } else { First(thing: thing) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(thing, first) } else { Third(thing: thing, first: first) }
		        }
		        let third: Third = __safeDI_third(safeDIOverrides: safeDIOverrides.third)
		        return Root(leaf: leaf, third: third)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Root+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsNameAgainInReceiversFunction_whenTypeReceivesLabelNamedApartOnlyIfAvailable() async throws {
		// `Third` receives `thing` only if available as the type `mock()` names `thing_Thing`, and nothing above any place
		// of it pins the label, so every place reads that name: its function binds the label again from it.
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: Self.fixtureOfReceiveOnlyIfAvailable, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}

		#expect(reports.filter(\.isMockRoot).map(\.everyRefusal) == [[]])
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            thing_Thing: (() -> Thing)? = nil,
		            thing_Instantiator__Thing: (() -> Thing)? = nil,
		            leaf: Leaf.SafeDIMockConfiguration = .init(),
		            third: Third.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                thing_Thing: thing_Thing,
		                thing_Instantiator__Thing: thing_Instantiator__Thing,
		                leaf: leaf,
		                third: third
		            )
		        }

		        var thing_Thing: (() -> Thing)? { __safeDI_storage.thing_Thing }
		        var thing_Instantiator__Thing: (() -> Thing)? { __safeDI_storage.thing_Instantiator__Thing }
		        var leaf: Leaf.SafeDIMockConfiguration { __safeDI_storage.leaf }
		        var third: Third.SafeDIMockConfiguration { __safeDI_storage.third }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                thing_Thing: (() -> Thing)?,
		                thing_Instantiator__Thing: (() -> Thing)?,
		                leaf: Leaf.SafeDIMockConfiguration,
		                third: Third.SafeDIMockConfiguration
		            ) {
		                self.thing_Thing = thing_Thing
		                self.thing_Instantiator__Thing = thing_Instantiator__Thing
		                self.leaf = leaf
		                self.third = third
		            }

		            let thing_Thing: (() -> Thing)?
		            let thing_Instantiator__Thing: (() -> Thing)?
		            let leaf: Leaf.SafeDIMockConfiguration
		            let third: Third.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let thing_Thing = if let safeDIBuilder = safeDIOverrides.thing_Thing { safeDIBuilder() } else { Thing() }
		        func __safeDI_thing_Instantiator__Thing() -> Thing {
		            if let safeDIBuilder = safeDIOverrides.thing_Instantiator__Thing { safeDIBuilder() } else { Thing() }
		        }
		        let thing_Instantiator__Thing = Instantiator<Thing>(__safeDI_thing_Instantiator__Thing)
		        func __safeDI_first(safeDIOverrides: ((Thing) -> First)?) -> First {
		            let thing: Thing = thing_Thing
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(thing) } else { First(thing: thing) }
		        }
		        func __safeDI_second(safeDIOverrides: ((Instantiator<Thing>) -> Second)?) -> Second {
		            let thing: Instantiator<Thing> = thing_Instantiator__Thing
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(thing) } else { Second(thing: thing) }
		        }
		        func __safeDI_leaf(safeDIOverrides: Leaf.SafeDIMockConfiguration) -> Leaf {
		            let first: First = __safeDI_first(safeDIOverrides: safeDIOverrides.first)
		            let second: Second = __safeDI_second(safeDIOverrides: safeDIOverrides.second)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(first, second) } else { Leaf(first: first, second: second) }
		        }
		        let leaf: Leaf = __safeDI_leaf(safeDIOverrides: safeDIOverrides.leaf)
		        func __safeDI_third(safeDIOverrides: Third.SafeDIMockConfiguration) -> Third {
		            let thing: Thing? = thing_Thing
		            let first: First = __safeDI_first(safeDIOverrides: safeDIOverrides.first)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(thing, first) } else { Third(thing: thing, first: first) }
		        }
		        let third: Third = __safeDI_third(safeDIOverrides: safeDIOverrides.third)
		        return Root(leaf: leaf, third: third)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Root+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesNilInReceiversFunction_whenRequiredReceiveBeneathTypePinsLabelItReceivesOnlyIfAvailable() async throws {
		// `Third` receives `thing` only if available as an `Instantiator`, and `First`, which it builds, requires the
		// value: wherever `Third` is built, the label is pinned to the value. `Holder` builds it beside no declaration of
		// the label, so its function is passed `nil` and binds no name again.
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: Self.fixtureOfReceivePinnedWhereverBuilt, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}

		#expect(reports.filter(\.isMockRoot).map(\.everyRefusal) == [[]])
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            thing_Thing: (() -> Thing)? = nil,
		            thing_Instantiator__Thing: (() -> Thing)? = nil,
		            leaf: Leaf.SafeDIMockConfiguration = .init(),
		            holder: Holder.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                thing_Thing: thing_Thing,
		                thing_Instantiator__Thing: thing_Instantiator__Thing,
		                leaf: leaf,
		                holder: holder
		            )
		        }

		        var thing_Thing: (() -> Thing)? { __safeDI_storage.thing_Thing }
		        var thing_Instantiator__Thing: (() -> Thing)? { __safeDI_storage.thing_Instantiator__Thing }
		        var leaf: Leaf.SafeDIMockConfiguration { __safeDI_storage.leaf }
		        var holder: Holder.SafeDIMockConfiguration { __safeDI_storage.holder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                thing_Thing: (() -> Thing)?,
		                thing_Instantiator__Thing: (() -> Thing)?,
		                leaf: Leaf.SafeDIMockConfiguration,
		                holder: Holder.SafeDIMockConfiguration
		            ) {
		                self.thing_Thing = thing_Thing
		                self.thing_Instantiator__Thing = thing_Instantiator__Thing
		                self.leaf = leaf
		                self.holder = holder
		            }

		            let thing_Thing: (() -> Thing)?
		            let thing_Instantiator__Thing: (() -> Thing)?
		            let leaf: Leaf.SafeDIMockConfiguration
		            let holder: Holder.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let thing_Thing = if let safeDIBuilder = safeDIOverrides.thing_Thing { safeDIBuilder() } else { Thing() }
		        func __safeDI_thing_Instantiator__Thing() -> Thing {
		            if let safeDIBuilder = safeDIOverrides.thing_Instantiator__Thing { safeDIBuilder() } else { Thing() }
		        }
		        let thing_Instantiator__Thing = Instantiator<Thing>(__safeDI_thing_Instantiator__Thing)
		        func __safeDI_first(safeDIOverrides: ((Thing) -> First)?) -> First {
		            let thing: Thing = thing_Thing
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(thing) } else { First(thing: thing) }
		        }
		        func __safeDI_second(safeDIOverrides: ((Instantiator<Thing>) -> Second)?) -> Second {
		            let thing: Instantiator<Thing> = thing_Instantiator__Thing
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(thing) } else { Second(thing: thing) }
		        }
		        func __safeDI_leaf(safeDIOverrides: Leaf.SafeDIMockConfiguration) -> Leaf {
		            let first: First = __safeDI_first(safeDIOverrides: safeDIOverrides.first)
		            let second: Second = __safeDI_second(safeDIOverrides: safeDIOverrides.second)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(first, second) } else { Leaf(first: first, second: second) }
		        }
		        let leaf: Leaf = __safeDI_leaf(safeDIOverrides: safeDIOverrides.leaf)
		        func __safeDI_third(safeDIOverrides: Third.SafeDIMockConfiguration) -> Third {
		            let first: First = __safeDI_first(safeDIOverrides: safeDIOverrides.first)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(nil, first) } else { Third(thing: nil, first: first) }
		        }
		        func __safeDI_holder(safeDIOverrides: Holder.SafeDIMockConfiguration) -> Holder {
		            let third: Third = __safeDI_third(safeDIOverrides: safeDIOverrides.third)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(third) } else { Holder(third: third) }
		        }
		        let holder: Holder = __safeDI_holder(safeDIOverrides: safeDIOverrides.holder)
		        return Root(leaf: leaf, holder: holder)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Root+SafeDIMock.swift"] ?? "")")
	}

	/// Where a type that receives a label named apart only if available is built.
	enum ReceivePlace: CaseIterable {
		/// It reads the form `mock()` names apart, and nothing pins the label.
		case readsName
		/// A required receive beneath it pins the label, and it is built beside no declaration of the label: `nil`.
		case pinnedBesideNoDeclaration
		/// A required receive beneath it pins the label, and the root builds it after the child it promotes for the form
		/// it reads, which it is handed, as the walk hands it a sibling built before it.
		case pinnedBesidePromotedChild
	}

	@Test(arguments: ReceivePlace.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenTypeReceivesLabelNamedApartOnlyIfAvailable(place: ReceivePlace) async throws {
		let fixture = switch place {
		case .readsName: Self.fixtureOfReceiveOnlyIfAvailable
		case .pinnedBesideNoDeclaration: Self.fixtureOfReceivePinnedWhereverBuilt
		case .pinnedBesidePromotedChild: Self.fixtureOfReceiveOnlyIfAvailable.merging(Self.fixtureOfReceivePinnedWhereverBuilt.filter { $0.key == "Third.swift" }) { $1 }
		}
		let walkOutput = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let (output, _) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		// The two write other text, so the comparison is of two programs.
		#expect(output.mockFiles["Root+SafeDIMock.swift"] != walkOutput.mockFiles["Root+SafeDIMock.swift"])
		let overridden = """
		Root.mock(safeDIOverrides: .init(\
		thing_Thing: { marked(Thing(), "thing_Thing") }, \
		thing_Instantiator__Thing: { marked(Thing(), "thing_Instantiator__Thing") }))
		"""
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: [
				DifferentialValueProbe("Root.mock()"),
				DifferentialValueProbe(name: "overridden root", expression: overridden),
				DifferentialValueProbe(name: "overridden value of the constant’s instantiator", expression: "\(overridden).leaf.second.thing.instantiate()"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
		// Every override was read: each marks a value its closure built.
		for marker in ["thing_Thing", "thing_Instantiator__Thing"] {
			#expect(comparison.featureDescription.contains("\"\(marker)\""), "No value is marked \(marker):\n\(comparison.featureDescription)")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutTheWalksStatements_whenOnlyOneCallOfLeafSeesFormRootPromotes() async throws {
		// `Holder`’s required `token: Instantiator<Token>` pins the `Leaf` beneath it, which reads no `Token`, so the walk
		// builds `holder` before the `token_Token` the root promotes for `Source`’s `Reader`. The `Leaf` beneath `Holder`
		// sees only the `Instantiator`, and the one beneath `Source` sees `token_Token` too, a form of the label the root
		// binds after `holder` and before `source`. Both read `token_Token`, which `Holder`’s function binds to `nil`, so
		// the records lay the mock out, with approved differences 1+2 and 25, and its values are compared with the walk’s.
		let fixture = [
			"Screen.swift": """
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(holder: Holder, source: Source) {
			        self.holder = holder
			        self.source = source
			    }

			    @Instantiated let holder: Holder
			    @Received let source: Source
			}
			""",
			"Holder.swift": """
			@Instantiable
			public final class Holder: Instantiable {
			    public init(token: Instantiator<Token>, leaf: Leaf) {
			        self.token = token
			        self.leaf = leaf
			    }

			    @Received let token: Instantiator<Token>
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
		]
		let walkOutput = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}

		#expect(reports.filter(\.isMockRoot).map(\.refusal) == [nil])
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            token_Instantiator__Token: (() -> Token)? = nil,
		            holder: Holder.SafeDIMockConfiguration = .init(),
		            token_Token: (() -> Token)? = nil,
		            source: Source.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                token_Instantiator__Token: token_Instantiator__Token,
		                holder: holder,
		                token_Token: token_Token,
		                source: source
		            )
		        }

		        var token_Instantiator__Token: (() -> Token)? { __safeDI_storage.token_Instantiator__Token }
		        var holder: Holder.SafeDIMockConfiguration { __safeDI_storage.holder }
		        var token_Token: (() -> Token)? { __safeDI_storage.token_Token }
		        var source: Source.SafeDIMockConfiguration { __safeDI_storage.source }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                token_Instantiator__Token: (() -> Token)?,
		                holder: Holder.SafeDIMockConfiguration,
		                token_Token: (() -> Token)?,
		                source: Source.SafeDIMockConfiguration
		            ) {
		                self.token_Instantiator__Token = token_Instantiator__Token
		                self.holder = holder
		                self.token_Token = token_Token
		                self.source = source
		            }

		            let token_Instantiator__Token: (() -> Token)?
		            let holder: Holder.SafeDIMockConfiguration
		            let token_Token: (() -> Token)?
		            let source: Source.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        func __safeDI_token_Instantiator__Token() -> Token {
		            if let safeDIBuilder = safeDIOverrides.token_Instantiator__Token { safeDIBuilder() } else { Token() }
		        }
		        let token_Instantiator__Token = Instantiator<Token>(__safeDI_token_Instantiator__Token)
		        func __safeDI_holder(safeDIOverrides: Holder.SafeDIMockConfiguration) -> Holder {
		            let token_Token: Token? = nil
		            let token: Instantiator<Token> = token_Instantiator__Token
		            let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder(token_Token) } else { Leaf(token: token_Token) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, leaf) } else { Holder(token: token, leaf: leaf) }
		        }
		        let holder: Holder = __safeDI_holder(safeDIOverrides: safeDIOverrides.holder)
		        let token_Token = if let safeDIBuilder = safeDIOverrides.token_Token { safeDIBuilder() } else { Token() }
		        func __safeDI_reader(safeDIOverrides: ((Token) -> Reader)?) -> Reader {
		            let token: Token = token_Token
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(token) } else { Reader(token: token) }
		        }
		        func __safeDI_source(safeDIOverrides: Source.SafeDIMockConfiguration) -> Source {
		            let reader: Reader = __safeDI_reader(safeDIOverrides: safeDIOverrides.reader)
		            let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder(token_Token) } else { Leaf(token: token_Token) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(reader, leaf) } else { Source(reader: reader, leaf: leaf) }
		        }
		        let source: Source = __safeDI_source(safeDIOverrides: safeDIOverrides.source)
		        return Screen(holder: holder, source: source)
		    }
		}
		#endif
		""")
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: [
				DifferentialValueProbe("{ let screen = Screen.mock(); return screen.holder.leaf.token == nil }()"),
				DifferentialValueProbe("{ let screen = Screen.mock(); return screen.source.leaf.token === screen.source.reader.token }()"),
				DifferentialValueProbe("{ let token = Token(); let screen = Screen.mock(safeDIOverrides: .init(token_Token: { token })); return screen.source.leaf.token === token && screen.source.reader.token === token && screen.holder.leaf.token == nil }()"),
				DifferentialValueProbe("{ let token = Token(); let screen = Screen.mock(safeDIOverrides: .init(holder: .init(leaf: { Leaf(token: $0 ?? token) }))); return screen.holder.leaf.token === token }()"),
				DifferentialValueProbe("{ let token = Token(); let screen = Screen.mock(safeDIOverrides: .init(source: .init(leaf: { _ in Leaf(token: token) }))); return screen.source.leaf.token === token && screen.holder.leaf.token == nil }()"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_keepsTheWalksStatements_whenPinnedReceiveIsBuiltBesidePromotedChildAndBesideNoDeclaration() async throws {
		// The root builds `Third` after the child it promotes for the form `Third` reads, and `Holder` builds it beside no
		// declaration of the label: the one is handed the name and the other `nil`. One function serves both, so the
		// world is refused, and the walk writes it.
		let fixture = Self.fixtureOfReceivePinnedWhereverBuilt.merging([
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable, Marked {
			    public init(leaf: Leaf, third: Third, holder: Holder) {
			        self.leaf = leaf
			        self.third = third
			        self.holder = holder
			    }

			    @Instantiated let leaf: Leaf
			    @Instantiated let third: Third
			    @Instantiated let holder: Holder
			    public var marker = "built"
			}
			""",
		]) { $1 }
		let walkOutput = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}

		#expect(reports.filter(\.isMockRoot).map(\.refusal) == ["onlyIfAvailableAnsweredApart"])
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [false])
		#expect(output.generatedFiles == walkOutput.generatedFiles)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsChildUnderItsLabelInCyclesFunction_whenChildNamedApartAtRootIsAlsoBuiltByCyclesFunction() async throws {
		// `Feature` names `t1Builder` apart (`t1Builder_Instantiator__T1`, `t1Builder_T1`), and the lazy cycle through `T3`
		// and `T0` builds the same declaration in `T0`'s body, whose configuration holds the bare label. The record binds the
		// child under the name apart in the root's own body and under its label in `T0`'s, as the walk does.
		let fixture = [
			"Root.swift": seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let t1Builder: Instantiator<T1>", "@Instantiated let t3Builder: Instantiator<T3>"])
				.replacingOccurrences(of: "@Instantiable(isRoot: true)", with: "@Instantiable(isRoot: true, generateMock: true)"),
			"Feature.swift": seamFixtureType(named: "Feature", isFinalClass: true, declarations: ["@Received let t3Builder: Instantiator<T3>", "@Received let t1Builder: T1"])
				.replacingOccurrences(of: "@Instantiable", with: "@Instantiable(generateMock: true)"),
			"T3.swift": seamFixtureType(named: "T3", isFinalClass: true, declarations: ["@Instantiated let t0Builder: Instantiator<T0>", "@Received let t1Builder: Instantiator<T1>"]),
			"T0.swift": seamFixtureType(named: "T0", isFinalClass: true, declarations: ["@Instantiated let t1Builder: Instantiator<T1>", "@Instantiated let t3Builder: Instantiator<T3>"]),
			"T1.swift": seamFixtureType(named: "T1", isFinalClass: true, declarations: []),
		]
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}

		let feature = reports.filter { $0.isMockRoot && $0.root == "Feature" }
		#expect(feature.map(\.refusal) == [nil])
		#expect(feature.map(\.differences) == [[]])
		#expect(feature.map(\.everyRefusal) == [[]])
		#expect(feature.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Feature+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Feature {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            t1Builder_Instantiator__T1: (() -> T1)? = nil,
		            t3Builder: T3.SafeDIMockConfiguration = .init(),
		            t1Builder_T1: (() -> T1)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                t1Builder_Instantiator__T1: t1Builder_Instantiator__T1,
		                t3Builder: t3Builder,
		                t1Builder_T1: t1Builder_T1
		            )
		        }

		        var t1Builder_Instantiator__T1: (() -> T1)? { __safeDI_storage.t1Builder_Instantiator__T1 }
		        var t3Builder: T3.SafeDIMockConfiguration { __safeDI_storage.t3Builder }
		        var t1Builder_T1: (() -> T1)? { __safeDI_storage.t1Builder_T1 }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                t1Builder_Instantiator__T1: (() -> T1)?,
		                t3Builder: T3.SafeDIMockConfiguration,
		                t1Builder_T1: (() -> T1)?
		            ) {
		                self.t1Builder_Instantiator__T1 = t1Builder_Instantiator__T1
		                self.t3Builder = t3Builder
		                self.t1Builder_T1 = t1Builder_T1
		            }

		            let t1Builder_Instantiator__T1: (() -> T1)?
		            let t3Builder: T3.SafeDIMockConfiguration
		            let t1Builder_T1: (() -> T1)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Feature {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_t1Builder_Instantiator__T1(safeDIOverrides: (() -> T1)?) -> T1 {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder() } else { T1() }
		        }
		        let t1Builder_Instantiator__T1 = Instantiator<T1> {
		            __safeDI_t1Builder_Instantiator__T1(safeDIOverrides: safeDIOverrides.t1Builder_Instantiator__T1)
		        }
		        func __safeDI_t3Builder(t1Builder: Instantiator<T1>, __safeDI_entered: __safeDI_Entered<T3.SafeDIMockConfiguration>) -> T3 {
		            let t0Builder = Instantiator<T0> { __safeDI_t0Builder(__safeDI_entered: __safeDI_entered.entering(1, __safeDI_entered.configuration.t0Builder)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t0Builder, t1Builder) } else { T3(t0Builder: t0Builder, t1Builder: t1Builder) }
		        }
		        func __safeDI_t0Builder(__safeDI_entered: __safeDI_Entered<T0.SafeDIMockConfiguration>) -> T0 {
		            let t1Builder = Instantiator<T1> {
		                __safeDI_t1Builder_Instantiator__T1(safeDIOverrides: __safeDI_entered.configuration.t1Builder)
		            }
		            let t3Builder = Instantiator<T3> {
		                __safeDI_t3Builder(t1Builder: t1Builder, __safeDI_entered: __safeDI_entered.entering(0, T3.SafeDIMockConfiguration()))
		            }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(t1Builder, t3Builder) } else { T0(t1Builder: t1Builder, t3Builder: t3Builder) }
		        }
		        let t3Builder = Instantiator<T3> {
		            __safeDI_t3Builder(t1Builder: t1Builder_Instantiator__T1, __safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.t3Builder))
		        }
		        let t1Builder_T1 = if let safeDIBuilder = safeDIOverrides.t1Builder_T1 { safeDIBuilder() } else { T1() }
		        return Feature(t3Builder: t3Builder, t1Builder: t1Builder_T1)
		    }
		}
		#endif
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesNilInPlace_whenRequiredReceiveAboveEveryPlacePinsLabelNamedApart() async throws {
		// `Lower` receives `thing` only if available as an `Instantiator`, and `Upper`, which builds it, requires the
		// value: the label is pinned at that place, not for the type, and it is `Lower`’s only place, so it is passed `nil`.
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: Self.fixtureOfReceivePinnedFromAbove, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}

		#expect(reports.filter(\.isMockRoot).map(\.everyRefusal) == [[]])
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            thing_Thing: (() -> Thing)? = nil,
		            thing_Instantiator__Thing: (() -> Thing)? = nil,
		            leaf: Leaf.SafeDIMockConfiguration = .init(),
		            upper: Upper.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                thing_Thing: thing_Thing,
		                thing_Instantiator__Thing: thing_Instantiator__Thing,
		                leaf: leaf,
		                upper: upper
		            )
		        }

		        var thing_Thing: (() -> Thing)? { __safeDI_storage.thing_Thing }
		        var thing_Instantiator__Thing: (() -> Thing)? { __safeDI_storage.thing_Instantiator__Thing }
		        var leaf: Leaf.SafeDIMockConfiguration { __safeDI_storage.leaf }
		        var upper: Upper.SafeDIMockConfiguration { __safeDI_storage.upper }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                thing_Thing: (() -> Thing)?,
		                thing_Instantiator__Thing: (() -> Thing)?,
		                leaf: Leaf.SafeDIMockConfiguration,
		                upper: Upper.SafeDIMockConfiguration
		            ) {
		                self.thing_Thing = thing_Thing
		                self.thing_Instantiator__Thing = thing_Instantiator__Thing
		                self.leaf = leaf
		                self.upper = upper
		            }

		            let thing_Thing: (() -> Thing)?
		            let thing_Instantiator__Thing: (() -> Thing)?
		            let leaf: Leaf.SafeDIMockConfiguration
		            let upper: Upper.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let thing_Thing = if let safeDIBuilder = safeDIOverrides.thing_Thing { safeDIBuilder() } else { Thing() }
		        func __safeDI_thing_Instantiator__Thing() -> Thing {
		            if let safeDIBuilder = safeDIOverrides.thing_Instantiator__Thing { safeDIBuilder() } else { Thing() }
		        }
		        let thing_Instantiator__Thing = Instantiator<Thing>(__safeDI_thing_Instantiator__Thing)
		        func __safeDI_first(safeDIOverrides: ((Thing) -> First)?) -> First {
		            let thing: Thing = thing_Thing
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(thing) } else { First(thing: thing) }
		        }
		        func __safeDI_second(safeDIOverrides: ((Instantiator<Thing>) -> Second)?) -> Second {
		            let thing: Instantiator<Thing> = thing_Instantiator__Thing
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(thing) } else { Second(thing: thing) }
		        }
		        func __safeDI_leaf(safeDIOverrides: Leaf.SafeDIMockConfiguration) -> Leaf {
		            let first: First = __safeDI_first(safeDIOverrides: safeDIOverrides.first)
		            let second: Second = __safeDI_second(safeDIOverrides: safeDIOverrides.second)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(first, second) } else { Leaf(first: first, second: second) }
		        }
		        let leaf: Leaf = __safeDI_leaf(safeDIOverrides: safeDIOverrides.leaf)
		        func __safeDI_upper(safeDIOverrides: Upper.SafeDIMockConfiguration) -> Upper {
		            let thing: Thing = thing_Thing
		            let lower = if let safeDIBuilder = safeDIOverrides.lower { safeDIBuilder(nil) } else { Lower(thing: nil) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(thing, lower) } else { Upper(thing: thing, lower: lower) }
		        }
		        let upper: Upper = __safeDI_upper(safeDIOverrides: safeDIOverrides.upper)
		        return Root(leaf: leaf, upper: upper)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Root+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_takesNameApartAsParameter_whenRequiredReceiveAbovePinsOnePlaceOfTwo() async throws {
		// The root builds `Lower` too, where nothing pins the label. One function builds both places, so it takes the
		// name apart as an optional parameter: `Upper`’s function binds the name to `nil` for what it builds, and the
		// root’s call passes the value `mock()` binds under it.
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: Self.fixtureOfReceivePinnedFromAboveInOnePlace, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}

		#expect(reports.filter(\.isMockRoot).map(\.everyRefusal) == [[]])
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		// The expected text is one function: a difference a parameter can carry is never a variant, so the pin context keys no variant.
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            thing_Thing: (() -> Thing)? = nil,
		            thing_Instantiator__Thing: (() -> Thing)? = nil,
		            leaf: Leaf.SafeDIMockConfiguration = .init(),
		            upper: Upper.SafeDIMockConfiguration = .init(),
		            lower: Lower.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                thing_Thing: thing_Thing,
		                thing_Instantiator__Thing: thing_Instantiator__Thing,
		                leaf: leaf,
		                upper: upper,
		                lower: lower
		            )
		        }

		        var thing_Thing: (() -> Thing)? { __safeDI_storage.thing_Thing }
		        var thing_Instantiator__Thing: (() -> Thing)? { __safeDI_storage.thing_Instantiator__Thing }
		        var leaf: Leaf.SafeDIMockConfiguration { __safeDI_storage.leaf }
		        var upper: Upper.SafeDIMockConfiguration { __safeDI_storage.upper }
		        var lower: Lower.SafeDIMockConfiguration { __safeDI_storage.lower }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                thing_Thing: (() -> Thing)?,
		                thing_Instantiator__Thing: (() -> Thing)?,
		                leaf: Leaf.SafeDIMockConfiguration,
		                upper: Upper.SafeDIMockConfiguration,
		                lower: Lower.SafeDIMockConfiguration
		            ) {
		                self.thing_Thing = thing_Thing
		                self.thing_Instantiator__Thing = thing_Instantiator__Thing
		                self.leaf = leaf
		                self.upper = upper
		                self.lower = lower
		            }

		            let thing_Thing: (() -> Thing)?
		            let thing_Instantiator__Thing: (() -> Thing)?
		            let leaf: Leaf.SafeDIMockConfiguration
		            let upper: Upper.SafeDIMockConfiguration
		            let lower: Lower.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let thing_Thing = if let safeDIBuilder = safeDIOverrides.thing_Thing { safeDIBuilder() } else { Thing() }
		        func __safeDI_thing_Instantiator__Thing() -> Thing {
		            if let safeDIBuilder = safeDIOverrides.thing_Instantiator__Thing { safeDIBuilder() } else { Thing() }
		        }
		        let thing_Instantiator__Thing = Instantiator<Thing>(__safeDI_thing_Instantiator__Thing)
		        func __safeDI_first(safeDIOverrides: ((Thing) -> First)?) -> First {
		            let thing: Thing = thing_Thing
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(thing) } else { First(thing: thing) }
		        }
		        func __safeDI_second(safeDIOverrides: ((Instantiator<Thing>) -> Second)?) -> Second {
		            let thing: Instantiator<Thing> = thing_Instantiator__Thing
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(thing) } else { Second(thing: thing) }
		        }
		        func __safeDI_leaf(safeDIOverrides: Leaf.SafeDIMockConfiguration) -> Leaf {
		            let first: First = __safeDI_first(safeDIOverrides: safeDIOverrides.first)
		            let second: Second = __safeDI_second(safeDIOverrides: safeDIOverrides.second)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(first, second) } else { Leaf(first: first, second: second) }
		        }
		        let leaf: Leaf = __safeDI_leaf(safeDIOverrides: safeDIOverrides.leaf)
		        func __safeDI_lower(thing_Instantiator__Thing: Instantiator<Thing>?, safeDIOverrides: Lower.SafeDIMockConfiguration) -> Lower {
		            let tail = if let safeDIBuilder = safeDIOverrides.tail { safeDIBuilder() } else { Tail() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(thing_Instantiator__Thing, tail) } else { Lower(thing: thing_Instantiator__Thing, tail: tail) }
		        }
		        func __safeDI_upper(safeDIOverrides: Upper.SafeDIMockConfiguration) -> Upper {
		            let thing_Instantiator__Thing: Instantiator<Thing>? = nil
		            let thing: Thing = thing_Thing
		            let lower: Lower = __safeDI_lower(thing_Instantiator__Thing: thing_Instantiator__Thing, safeDIOverrides: safeDIOverrides.lower)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(thing, lower) } else { Upper(thing: thing, lower: lower) }
		        }
		        let upper: Upper = __safeDI_upper(safeDIOverrides: safeDIOverrides.upper)
		        let lower: Lower = __safeDI_lower(thing_Instantiator__Thing: thing_Instantiator__Thing, safeDIOverrides: safeDIOverrides.lower)
		        return Root(leaf: leaf, upper: upper, lower: lower)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Root+SafeDIMock.swift"] ?? "")")
	}

	/// Which places of a type that receives a label named apart only if available a required receive above pins.
	enum PinnedPlace: CaseIterable {
		/// Its only place.
		case everyPlace
		/// One of its two places, which one function builds.
		case onePlaceOfTwo
		/// One of its two places, each built where it is read, by no function of its own.
		case onePlaceOfTwoBuiltInPlace
	}

	@Test(arguments: PinnedPlace.allCases)
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_buildsTheWalksValues_whenRequiredReceiveAbovePlacePinsLabelNamedApart(place: PinnedPlace) async throws {
		let fixture = switch place {
		case .everyPlace: Self.fixtureOfReceivePinnedFromAbove
		case .onePlaceOfTwo: Self.fixtureOfReceivePinnedFromAboveInOnePlace
		case .onePlaceOfTwoBuiltInPlace: Self.fixtureOfReceivePinnedFromAboveInOnePlace.merging(Self.fixtureOfReceivePinnedFromAbove.filter { $0.key == "Lower.swift" }) { $1 }
		}
		let walkOutput = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		// The two write other text, so the comparison is of two programs.
		#expect(output.mockFiles["Root+SafeDIMock.swift"] != walkOutput.mockFiles["Root+SafeDIMock.swift"])
		let overridden = """
		Root.mock(safeDIOverrides: .init(\
		thing_Thing: { marked(Thing(), "thing_Thing") }, \
		thing_Instantiator__Thing: { marked(Thing(), "thing_Instantiator__Thing") }))
		"""
		var probes = [
			DifferentialValueProbe("Root.mock()"),
			DifferentialValueProbe(name: "overridden root", expression: overridden),
			DifferentialValueProbe(name: "overridden value of the constant’s instantiator", expression: "\(overridden).leaf.second.thing.instantiate()"),
			DifferentialValueProbe(name: "what the pinned place holds", expression: "\(overridden).upper.lower.thing as Any"),
		]
		switch place {
		case .everyPlace:
			break
		case .onePlaceOfTwo, .onePlaceOfTwoBuiltInPlace:
			probes.append(DifferentialValueProbe(name: "what the other place’s instantiator builds", expression: "\(overridden).lower.thing?.instantiate() as Any"))
		}
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: probes,
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
		// Every override was read: each marks a value its closure built.
		for marker in ["thing_Thing", "thing_Instantiator__Thing"] {
			#expect(comparison.featureDescription.contains("\"\(marker)\""), "No value is marked \(marker):\n\(comparison.featureDescription)")
		}
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutWalksStatements_whenRootNamesOptionalChildApart() async throws {
		// The root binds its only-if-available rename `leafProtocol: LeafProtocol?` apart from the parameter its promoted
		// dependency requires, and declares the binding’s optional type, as the walk does.
		let fixture = [
			"""
			protocol LeafProtocol {}

			@Instantiable(generateMock: true)
			final class Screen: Instantiable {
			    init(leaf: Leaf, leafProtocol: LeafProtocol?, promoted: Promoted) {
			        self.leaf = leaf
			        self.leafProtocol = leafProtocol
			        self.promoted = promoted
			    }

			    @Instantiated let leaf: Leaf
			    @Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self, onlyIfAvailable: true) let leafProtocol: LeafProtocol?
			    @Received let promoted: Promoted
			}
			""",
			"""
			@Instantiable
			final class Promoted: Instantiable {
			    init(leafProtocol: LeafProtocol) {
			        self.leafProtocol = leafProtocol
			    }

			    @Received let leafProtocol: LeafProtocol
			}
			""",
			"""
			@Instantiable
			final class Leaf: Instantiable, LeafProtocol {
			    init() {}
			}
			""",
		]
		let walkOutput = try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}

		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles == walkOutput.mockFiles)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsRenameToNil_whenTypeAboveRenameBindsLabelRootNamesApartAgainAsAnotherType() async throws {
		// `Promoted` binds `leaf: Unbuildable` again from the name the root binds it apart under, which hides the root’s
		// `leaf: Leaf` from `Child`’s rename only if available, so the rename is bound to `nil`, as the walk binds it.
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(
				swiftFileContent: [
					"""
					@Instantiable(generateMock: true)
					public final class Screen: Instantiable {
					    public init(leaf: Leaf, promoted: Promoted) { self.leaf = leaf; self.promoted = promoted }
					    @Instantiated let leaf: Leaf
					    @Received let promoted: Promoted
					}
					""",
					"""
					@Instantiable
					public final class Promoted: Instantiable {
					    public init(leaf: Unbuildable, child: Child) { self.leaf = leaf; self.child = child }
					    @Received let leaf: Unbuildable
					    @Instantiated let child: Child
					}
					""",
					"""
					@Instantiable
					public final class Child: Instantiable {
					    public init(renamedLeaf: Leaf?) { self.renamedLeaf = renamedLeaf }
					    @Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self, onlyIfAvailable: true) let renamedLeaf: Leaf?
					}
					""",
					"""
					@Instantiable
					public final class Leaf: Instantiable {
					    public init() {}
					}

					public final class Unbuildable {}
					""",
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}

		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            leaf: (() -> Leaf)? = nil,
		            promoted: Promoted.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                leaf: leaf,
		                promoted: promoted
		            )
		        }

		        var leaf: (() -> Leaf)? { __safeDI_storage.leaf }
		        var promoted: Promoted.SafeDIMockConfiguration { __safeDI_storage.promoted }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                leaf: (() -> Leaf)?,
		                promoted: Promoted.SafeDIMockConfiguration
		            ) {
		                self.leaf = leaf
		                self.promoted = promoted
		            }

		            let leaf: (() -> Leaf)?
		            let promoted: Promoted.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        leaf_Unbuildable: Unbuildable,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		        func __safeDI_child(safeDIOverrides: ((Leaf?) -> Child)?) -> Child {
		            let renamedLeaf: Leaf? = nil // Declared as Child.renamedLeaf
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(renamedLeaf) } else { Child(renamedLeaf: renamedLeaf) }
		        }
		        func __safeDI_promoted(safeDIOverrides: Promoted.SafeDIMockConfiguration) -> Promoted {
		            let leaf: Unbuildable = leaf_Unbuildable
		            let child: Child = __safeDI_child(safeDIOverrides: safeDIOverrides.child)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(leaf, child) } else { Promoted(leaf: leaf, child: child) }
		        }
		        let promoted: Promoted = __safeDI_promoted(safeDIOverrides: safeDIOverrides.promoted)
		        return Screen(leaf: leaf, promoted: promoted)
		    }
		}
		#endif
		""")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// `fixture` with a root that builds `Upper` in the second child’s place: `Upper` requires `thing` as the value and
	/// builds `Lower`, which receives `thing` only if available as an `Instantiator`.
	private static let fixtureOfReceivePinnedFromAbove: [String: String] = fixture.merging([
		"Root.swift": """
		@Instantiable(generateMock: true)
		public final class Root: Instantiable, Marked {
		    public init(leaf: Leaf, upper: Upper) {
		        self.leaf = leaf
		        self.upper = upper
		    }

		    @Instantiated let leaf: Leaf
		    @Instantiated let upper: Upper
		    public var marker = "built"
		}
		""",
		"Upper.swift": """
		@Instantiable
		public final class Upper: Instantiable, Marked {
		    public init(thing: Thing, lower: Lower) {
		        self.thing = thing
		        self.lower = lower
		    }

		    @Received let thing: Thing
		    @Instantiated let lower: Lower
		    public var marker = "built"
		}
		""",
		"Lower.swift": """
		@Instantiable
		public final class Lower: Instantiable, Marked {
		    public init(thing: Instantiator<Thing>?) {
		        self.thing = thing
		    }

		    @Received(onlyIfAvailable: true) let thing: Instantiator<Thing>?
		    public var marker = "built"
		}
		""",
	]) { $1 }

	/// `fixtureOfReceivePinnedFromAbove` with a root that builds `Lower` itself too, beneath no required receive of the
	/// label, and a `Lower` that builds a child, so that one function builds it in both places.
	private static let fixtureOfReceivePinnedFromAboveInOnePlace: [String: String] = fixtureOfReceivePinnedFromAbove.merging([
		"Root.swift": """
		@Instantiable(generateMock: true)
		public final class Root: Instantiable, Marked {
		    public init(leaf: Leaf, upper: Upper, lower: Lower) {
		        self.leaf = leaf
		        self.upper = upper
		        self.lower = lower
		    }

		    @Instantiated let leaf: Leaf
		    @Instantiated let upper: Upper
		    @Instantiated let lower: Lower
		    public var marker = "built"
		}
		""",
		"Lower.swift": """
		@Instantiable
		public final class Lower: Instantiable, Marked {
		    public init(thing: Instantiator<Thing>?, tail: Tail) {
		        self.thing = thing
		        self.tail = tail
		    }

		    @Received(onlyIfAvailable: true) let thing: Instantiator<Thing>?
		    @Instantiated let tail: Tail
		    public var marker = "built"
		}
		""",
		"Tail.swift": """
		@Instantiable
		public final class Tail: Instantiable, Marked {
		    public init() {}

		    public var marker = "built"
		}
		""",
	]) { $1 }

	/// `fixture` with a root that builds `Third` in the second child’s place: `Third` receives `thing` only if available
	/// as the value and builds `First`, which requires the value.
	private static let fixtureOfReceiveOnlyIfAvailable: [String: String] = fixture.merging([
		"Root.swift": """
		@Instantiable(generateMock: true)
		public final class Root: Instantiable, Marked {
		    public init(leaf: Leaf, third: Third) {
		        self.leaf = leaf
		        self.third = third
		    }

		    @Instantiated let leaf: Leaf
		    @Instantiated let third: Third
		    public var marker = "built"
		}
		""",
		"Third.swift": """
		@Instantiable
		public final class Third: Instantiable, Marked {
		    public init(thing: Thing?, first: First) {
		        self.thing = thing
		        self.first = first
		    }

		    @Received(onlyIfAvailable: true) let thing: Thing?
		    @Instantiated let first: First
		    public var marker = "built"
		}
		""",
	]) { $1 }

	/// `fixtureOfReceiveOnlyIfAvailable` with a `Third` that receives `thing` only if available as an `Instantiator`,
	/// which `First`’s required receive of the value beneath it pins, built by `Holder`, which the root builds.
	private static let fixtureOfReceivePinnedWhereverBuilt: [String: String] = fixtureOfReceiveOnlyIfAvailable.merging([
		"Root.swift": """
		@Instantiable(generateMock: true)
		public final class Root: Instantiable, Marked {
		    public init(leaf: Leaf, holder: Holder) {
		        self.leaf = leaf
		        self.holder = holder
		    }

		    @Instantiated let leaf: Leaf
		    @Instantiated let holder: Holder
		    public var marker = "built"
		}
		""",
		"Holder.swift": """
		@Instantiable
		public final class Holder: Instantiable, Marked {
		    public init(third: Third) {
		        self.third = third
		    }

		    @Instantiated let third: Third
		    public var marker = "built"
		}
		""",
		"Third.swift": """
		@Instantiable
		public final class Third: Instantiable, Marked {
		    public init(thing: Instantiator<Thing>?, first: First) {
		        self.thing = thing
		        self.first = first
		    }

		    @Received(onlyIfAvailable: true) let thing: Instantiator<Thing>?
		    @Instantiated let first: First
		    public var marker = "built"
		}
		""",
	]) { $1 }

	/// A root whose leaf builds two children that each receive `thing`, one as a value and one as an `Instantiator`, so
	/// `mock()` names the two apart. The root also builds the second child through an `Instantiator`. Each class carries
	/// a marker an override’s closure sets.
	private static let fixture: [String: String] = [
		"Marked.swift": """
		public protocol Marked: AnyObject {
		    var marker: String { get set }
		}

		public func marked<Value: Marked>(_ value: Value, _ marker: String) -> Value {
		    value.marker = marker
		    return value
		}
		""",
		"Root.swift": """
		@Instantiable(generateMock: true)
		public final class Root: Instantiable, Marked {
		    public init(leaf: Leaf, secondBuilder: Instantiator<Second>) {
		        self.leaf = leaf
		        self.secondBuilder = secondBuilder
		    }

		    @Instantiated let leaf: Leaf
		    @Instantiated let secondBuilder: Instantiator<Second>
		    public var marker = "built"
		}
		""",
		"Leaf.swift": """
		@Instantiable
		public final class Leaf: Instantiable, Marked {
		    public init(first: First, second: Second) {
		        self.first = first
		        self.second = second
		    }

		    @Instantiated let first: First
		    @Instantiated let second: Second
		    public var marker = "built"
		}
		""",
		"First.swift": """
		@Instantiable
		public final class First: Instantiable, Marked {
		    public init(thing: Thing) {
		        self.thing = thing
		    }

		    @Received let thing: Thing
		    public var marker = "built"
		}
		""",
		"Second.swift": """
		@Instantiable
		public final class Second: Instantiable, Marked {
		    public init(thing: Instantiator<Thing>) {
		        self.thing = thing
		    }

		    @Received let thing: Instantiator<Thing>
		    public var marker = "built"
		}
		""",
		"Thing.swift": """
		@Instantiable
		public final class Thing: Instantiable, Marked {
		    public init() {}

		    public var marker = "built"
		}
		""",
	]

	/// The files that make `fixture` a root that also builds `Inner`, which builds a `thing` of a third type for its child.
	private static let fixtureOfLabelBuiltBelowRoot: [String: String] = [
		"Root.swift": """
		@Instantiable(generateMock: true)
		public final class Root: Instantiable, Marked {
		    public init(leaf: Leaf, inner: Inner) {
		        self.leaf = leaf
		        self.inner = inner
		    }

		    @Instantiated let leaf: Leaf
		    @Instantiated let inner: Inner
		    public var marker = "built"
		}
		""",
		"Inner.swift": """
		@Instantiable
		public final class Inner: Instantiable, Marked {
		    public init(thing: Other, user: User) {
		        self.thing = thing
		        self.user = user
		    }

		    @Instantiated let thing: Other
		    @Instantiated let user: User
		    public var marker = "built"
		}
		""",
		"Other.swift": """
		@Instantiable
		public final class Other: Instantiable, Marked {
		    public init() {}

		    public var marker = "built"
		}
		""",
		"User.swift": """
		@Instantiable
		public final class User: Instantiable, Marked {
		    public init(thing: Other) {
		        self.thing = thing
		    }

		    @Received let thing: Other
		    public var marker = "built"
		}
		""",
	]

	/// What `body` returns with every internal mock root node records accept laid out from them, and the report of each
	/// mock root of the run, in the order of the roots' names.
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsNameAgainInReceiversFunction_whenRootInstantiatesLabelAsTypeNothingBuilds() async throws {
		// The root instantiates `thing` as a type nothing builds, so `mock()` takes it as a parameter, and `Lower`, which the
		// builder the root receives builds, receives `thing` only if available as another type, whose override `mock()`
		// binds apart. The parameter hides no other value `mock()` binds of the label: `Lower` reads the name, as the walk
		// writes it.
		let fixture = [
			"""
			public final class Part: Instantiable {
			    public init() {}
			}
			""",
			"""
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(thing: Part, lowerBuilder: Instantiator<Lower>) {
			        self.thing = thing
			        self.lowerBuilder = lowerBuilder
			    }

			    @Instantiated let thing: Part
			    @Received let lowerBuilder: Instantiator<Lower>
			}
			""",
			"""
			@Instantiable
			public final class Lower: Instantiable {
			    public init(thing: Thing?) {
			        self.thing = thing
			    }

			    @Received(onlyIfAvailable: true) let thing: Thing?
			}
			""",
			"""
			public final class Thing: Instantiable {
			    public init() {}
			}
			""",
		]
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}

		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            lowerBuilder: ((Thing?) -> Lower)? = nil,
		            thing_Thing: Thing? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                lowerBuilder: lowerBuilder
		            )
		            self.thing_Thing = thing_Thing
		        }

		        var lowerBuilder: ((Thing?) -> Lower)? { __safeDI_storage.lowerBuilder }
		        let thing_Thing: Thing?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                lowerBuilder: ((Thing?) -> Lower)?
		            ) {
		                self.lowerBuilder = lowerBuilder
		            }

		            let lowerBuilder: ((Thing?) -> Lower)?
		        }
		    }

		    static func mock(
		        thing: Part,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let thing_Thing: Thing? = safeDIOverrides.thing_Thing
		        func __safeDI_lowerBuilder() -> Lower {
		            let thing: Thing? = thing_Thing
		            return if let safeDIBuilder = safeDIOverrides.lowerBuilder { safeDIBuilder(thing) } else { Lower(thing: thing) }
		        }
		        let lowerBuilder = Instantiator<Lower>(__safeDI_lowerBuilder)
		        return Root(thing: thing, lowerBuilder: lowerBuilder)
		    }
		}
		#endif
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsRenameToNil_whenTypeRenamesLabelOnlyIfAvailableItReceivesAsAnotherType() async throws {
		// `Promoted` requires `leaf: Unbuildable`, which pins its rename of `leaf` as a `Leaf` to `nil` wherever it is built,
		// though the root binds a `leaf: Leaf`: the receive is bound again from its name apart, and the rename is `nil`.
		let fixture = [
			"""
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(leaf: Leaf, promoted: Promoted) { self.leaf = leaf; self.promoted = promoted }
			    @Instantiated let leaf: Leaf
			    @Received let promoted: Promoted
			}
			""",
			"""
			@Instantiable
			public final class Promoted: Instantiable {
			    public init(leaf: Unbuildable, renamedLeaf: Leaf?) { self.leaf = leaf; self.renamedLeaf = renamedLeaf }
			    @Received let leaf: Unbuildable
			    @Received(fulfilledByDependencyNamed: "leaf", ofType: Leaf.self, onlyIfAvailable: true) let renamedLeaf: Leaf?
			}
			""",
			"""
			@Instantiable
			public final class Leaf: Instantiable {
			    public init() {}
			}

			public final class Unbuildable {}
			""",
		]
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}

		#expect(reports.filter(\.isMockRoot).map(\.everyRefusal) == [[]])
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            leaf: (() -> Leaf)? = nil,
		            promoted: ((Unbuildable, Leaf?) -> Promoted)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                leaf: leaf,
		                promoted: promoted
		            )
		        }

		        var leaf: (() -> Leaf)? { __safeDI_storage.leaf }
		        var promoted: ((Unbuildable, Leaf?) -> Promoted)? { __safeDI_storage.promoted }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                leaf: (() -> Leaf)?,
		                promoted: ((Unbuildable, Leaf?) -> Promoted)?
		            ) {
		                self.leaf = leaf
		                self.promoted = promoted
		            }

		            let leaf: (() -> Leaf)?
		            let promoted: ((Unbuildable, Leaf?) -> Promoted)?
		        }
		    }

		    static func mock(
		        leaf_Unbuildable: Unbuildable,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder() } else { Leaf() }
		        func __safeDI_promoted() -> Promoted {
		            let leaf: Unbuildable = leaf_Unbuildable
		            let renamedLeaf: Leaf? = nil // Declared as Promoted.renamedLeaf
		            return if let safeDIBuilder = safeDIOverrides.promoted { safeDIBuilder(leaf, renamedLeaf) } else { Promoted(leaf: leaf, renamedLeaf: renamedLeaf) }
		        }
		        let promoted: Promoted = __safeDI_promoted()
		        return Screen(leaf: leaf, promoted: promoted)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesReceiveByName_whenTypeRenamesLabelOnlyIfAvailableItReceivesOnlyIfAvailableAsAnotherType() async throws {
		// `Middle` renames `user`, as the `User` the root binds, and receives `user: Draft?`, which the root names apart: the
		// construction is passed the name apart, never bound again under the label, which would hide the `User` the rename reads.
		let fixture = [
			"""
			@Instantiable(generateMock: true)
			public final class Screen: Instantiable {
			    public init(user: User, promoted: Promoted) { self.user = user; self.promoted = promoted }
			    @Received let user: User
			    @Received let promoted: Promoted
			}
			""",
			"""
			@Instantiable
			public final class Promoted: Instantiable {
			    public init(middle: Middle) { self.middle = middle }
			    @Instantiated let middle: Middle
			}
			""",
			"""
			@Instantiable
			public final class Middle: Instantiable {
			    public init(currentUser: User?, user: Draft?) { self.currentUser = currentUser; self.user = user }
			    @Received(fulfilledByDependencyNamed: "user", ofType: User.self, onlyIfAvailable: true) let currentUser: User?
			    @Received(onlyIfAvailable: true) let user: Draft?
			}
			""",
			"""
			@Instantiable
			public final class User: Instantiable {
			    public init() {}
			}

			public final class Draft {}
			""",
		]
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}

		#expect(reports.filter(\.isMockRoot).map(\.everyRefusal) == [[]])
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            user: (() -> User)? = nil,
		            promoted: Promoted.SafeDIMockConfiguration = .init(),
		            user_Draft: Draft? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                user: user,
		                promoted: promoted
		            )
		            self.user_Draft = user_Draft
		        }

		        var user: (() -> User)? { __safeDI_storage.user }
		        var promoted: Promoted.SafeDIMockConfiguration { __safeDI_storage.promoted }
		        let user_Draft: Draft?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                user: (() -> User)?,
		                promoted: Promoted.SafeDIMockConfiguration
		            ) {
		                self.user = user
		                self.promoted = promoted
		            }

		            let user: (() -> User)?
		            let promoted: Promoted.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let user_Draft: Draft? = safeDIOverrides.user_Draft
		        let user = if let safeDIBuilder = safeDIOverrides.user { safeDIBuilder() } else { User() }
		        func __safeDI_middle(safeDIOverrides: ((User?, Draft?) -> Middle)?) -> Middle {
		            let currentUser: User? = user // Declared as Middle.currentUser
		            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(currentUser, user_Draft) } else { Middle(currentUser: currentUser, user: user_Draft) }
		        }
		        func __safeDI_promoted(safeDIOverrides: Promoted.SafeDIMockConfiguration) -> Promoted {
		            let middle: Middle = __safeDI_middle(safeDIOverrides: safeDIOverrides.middle)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(middle) } else { Promoted(middle: middle) }
		        }
		        let promoted: Promoted = __safeDI_promoted(safeDIOverrides: safeDIOverrides.promoted)
		        return Screen(user: user, promoted: promoted)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Screen+SafeDIMock.swift"] ?? "")")
	}

	private static func layingOutMockRoots<Output>(
		filesToDelete: inout [URL],
		_ body: (inout [URL]) async throws -> Output,
	) async throws -> (Output, [NodeRecordsReport]) {
		let (stream, continuation) = AsyncStream.makeStream(of: NodeRecordsReport.self)
		var filesMade = [URL]()
		defer { filesToDelete += filesMade }
		let output = try await NodeRecordsObservation.$laysOutMockRoots.withValue(true) {
			try await NodeRecordsObservation.$observer.withValue(TaskLocalFunction { continuation.yield($0) }) {
				try await body(&filesMade)
			}
		}
		continuation.finish()
		var reports = [NodeRecordsReport]()
		for await report in stream {
			reports.append(report)
		}
		return (output, reports.sorted { $0.root < $1.root })
	}
}
