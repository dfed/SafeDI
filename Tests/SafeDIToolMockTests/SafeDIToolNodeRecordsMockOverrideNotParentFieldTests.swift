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
	mutating func mock_readsEveryOverride_whenEveryPlaceOfTreeNamedApartIsOverridden() async throws {
		let (output, _) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: Self.fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		let overridden = """
		Root.mock(safeDIOverrides: .init(\
		thing_Thing: { marked(Thing(), "thing_Thing") }, \
		thing_Instantiator__Thing: { marked(Thing(), "thing_Instantiator__Thing") }, \
		leaf: .init(first: { marked(First(thing: $0), "leaf.first") }, second: { marked(Second(thing: $0), "leaf.second") }, { marked(Leaf(first: $0, second: $1), "leaf") }), \
		secondBuilder: { marked(Second(thing: $0), "secondBuilder") }))
		"""
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: Self.fixture, generatedFiles: #require(output.generatedFiles)),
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
		// Nothing is described where compile verification is off.
		guard let description else { return }
		// Every override was read: each marks a value its closure built.
		for marker in ["thing_Thing", "thing_Instantiator__Thing", "leaf.first", "leaf.second", "leaf", "secondBuilder"] {
			#expect(description.contains("\"\(marker)\""), "No value is marked \(marker):\n\(description)")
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
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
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
	mutating func mock_readsEveryOverride_whenTypeReceivesLabelNamedApartOnlyIfAvailable(place: ReceivePlace) async throws {
		let fixture = switch place {
		case .readsName: Self.fixtureOfReceiveOnlyIfAvailable
		case .pinnedBesideNoDeclaration: Self.fixtureOfReceivePinnedWhereverBuilt
		case .pinnedBesidePromotedChild: Self.fixtureOfReceiveOnlyIfAvailable.merging(Self.fixtureOfReceivePinnedWhereverBuilt.filter { $0.key == "Third.swift" }) { $1 }
		}
		let (output, _) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		let overridden = """
		Root.mock(safeDIOverrides: .init(\
		thing_Thing: { marked(Thing(), "thing_Thing") }, \
		thing_Instantiator__Thing: { marked(Thing(), "thing_Instantiator__Thing") }))
		"""
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			probes: [
				DifferentialValueProbe("Root.mock()"),
				DifferentialValueProbe(name: "overridden root", expression: overridden),
				DifferentialValueProbe(name: "overridden value of the constant’s instantiator", expression: "\(overridden).leaf.second.thing.instantiate()"),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		// Every override was read: each marks a value its closure built.
		for marker in ["thing_Thing", "thing_Instantiator__Thing"] {
			#expect(description.contains("\"\(marker)\""), "No value is marked \(marker):\n\(description)")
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
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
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
	mutating func mock_passesNilFromCallerBesideNoDeclaration_whenPinnedReceiveIsBuiltBesidePromotedChildAndBesideNoDeclaration() async throws {
		// The root builds `Third` after the child it promotes for the form `Third` reads, and `Holder` builds it beside no
		// declaration of the label: the one is handed the name and the other `nil`. One function serves both, which takes
		// the name as a parameter, and `Holder`'s function binds the name to `nil` before it calls it, where the walk writes
		// two functions. `Recorder` logs each node as its override builds it, so the probe compares creation order too.
		let fixture = Self.fixtureOfReceivePinnedWhereverBuilt.merging([
			"Recorder.swift": """
			public final class Recorder {
			    public init() {}
			    public private(set) var log = [String]()
			    public func record(_ entry: String) { log.append(entry) }
			}
			""",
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
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}

		#expect(reports.filter(\.isMockRoot).map(\.everyRefusal) == [[]])
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: [
				DifferentialValueProbe("{ let root = Root.mock(); return root.holder.third.thing == nil && root.third.thing != nil }()"),
				DifferentialValueProbe("Root.mock()"),
				DifferentialValueProbe("Root.mock(safeDIOverrides: .init(thing_Instantiator__Thing: { marked(Thing(), \"overridden\") }))"),
				DifferentialValueProbe(#"""
				{
				    let recorder = Recorder()
				    _ = Root.mock(safeDIOverrides: .init(
				        thing_Thing: { recorder.record("thing_Thing"); return Thing() },
				        thing_Instantiator__Thing: { recorder.record("thing_Instantiator__Thing"); return Thing() },
				        leaf: .init(first: { recorder.record("leaf.first"); return First(thing: $0) }, second: { recorder.record("leaf.second"); return Second(thing: $0) }) { recorder.record("leaf"); return Leaf(first: $0, second: $1) },
				        third: .init(first: { recorder.record("third.first"); return First(thing: $0) }) { recorder.record("third, thing \($0 == nil ? "nil" : "built")"); return Third(thing: $0, first: $1) },
				        holder: .init(third: .init(first: { recorder.record("holder.third.first"); return First(thing: $0) }) { recorder.record("holder.third, thing \($0 == nil ? "nil" : "built")"); return Third(thing: $0, first: $1) }) { recorder.record("holder"); return Holder(third: $0) },
				    ))
				    return recorder.log
				}()
				"""#),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutFromNodeRecords_whenChildNamedApartAtRootIsAlsoBuiltByCyclesFunction() async throws {
		// `Feature` names `t1Builder` apart (`t1Builder_Instantiator__T1`, `t1Builder_T1`), and the lazy cycle through `T3`
		// and `T0` builds the same declaration in `T0`'s body. The records bind the child under its label wherever it is
		// built, so the root's call of `T3`'s function passes it under its label too, and the values are the walk's.
		let fixture = [
			"Recorder.swift": """
			public final class Recorder {
			    public init() {}
			    public private(set) var log = [String]()
			    public func record(_ entry: String) { log.append(entry) }
			}
			""",
			"Root.swift": seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let t1Builder: Instantiator<T1>", "@Instantiated let t3Builder: Instantiator<T3>"])
				.replacingOccurrences(of: "@Instantiable(isRoot: true)", with: "@Instantiable(isRoot: true, generateMock: true)"),
			"Feature.swift": seamFixtureType(named: "Feature", isFinalClass: true, declarations: ["@Received let t3Builder: Instantiator<T3>", "@Received let t1Builder: T1"])
				.replacingOccurrences(of: "@Instantiable", with: "@Instantiable(generateMock: true)"),
			"T3.swift": seamFixtureType(named: "T3", isFinalClass: true, declarations: ["@Instantiated let t0Builder: Instantiator<T0>", "@Received let t1Builder: Instantiator<T1>"]),
			"T0.swift": seamFixtureType(named: "T0", isFinalClass: true, declarations: ["@Instantiated let t1Builder: Instantiator<T1>", "@Instantiated let t3Builder: Instantiator<T3>"]),
			"T1.swift": seamFixtureType(named: "T1", isFinalClass: true, declarations: []),
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}

		let feature = reports.filter { $0.isMockRoot && $0.root == "Feature" }
		#expect(feature.map(\.everyRefusal) == [[]])
		#expect(feature.map(\.isLaidOutFromNodeRecords) == [true])
		let comparison = try await DifferentialValueOracle.compare(
			feature: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			knownRight: DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(walkOutput.generatedFiles)),
			probes: [
				DifferentialValueProbe("Feature.mock()"),
				DifferentialValueProbe("Feature.mock().t3Builder.instantiate().t0Builder.instantiate().t3Builder.instantiate().t1Builder.instantiate()"),
				DifferentialValueProbe(#"""
				{
				    let recorder = Recorder()
				    let feature = Feature.mock(safeDIOverrides: .init(
				        t1Builder_Instantiator__T1: { recorder.record("t1Builder_Instantiator__T1"); return T1() },
				        t3Builder: .init(t0Builder: .init(t1Builder: { recorder.record("t3Builder.t0Builder.t1Builder"); return T1() })),
				        t1Builder_T1: { recorder.record("t1Builder_T1"); return T1() },
				    ))
				    let t3 = feature.t3Builder.instantiate()
				    _ = t3.t1Builder.instantiate()
				    let t0 = t3.t0Builder.instantiate()
				    _ = t0.t1Builder.instantiate()
				    _ = t0.t3Builder.instantiate().t1Builder.instantiate()
				    return recorder.log
				}()
				"""#),
			],
			filesToDelete: &filesToDelete,
		)
		// Nothing is compared where compile verification is off.
		guard let comparison else { return }
		#expect(comparison.differences.isEmpty, "\(comparison.report)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutFromNodeRecords_whenRootChildNamedApartThatAnotherParentBuildsInLineIsOnCycle() async throws {
		// `Screen` instantiates `stepBuilder: Instantiator<Step>`, and its mock promotes `Link`'s `stepBuilder:
		// Instantiator<Screen>`, so the root names both apart, and `Link`'s `Screen` builds the same `stepBuilder` in line.
		// `Step` builds itself again, so its function takes the places entered above it: the root hands it its override
		// under the name apart as the place entered, which the walk hands it too.
		let fixture = [
			"Screen.swift": seamFixtureType(named: "Screen", isFinalClass: true, declarations: ["@Instantiated let stepBuilder: Instantiator<Step>", "@Received let linkBuilder: Instantiator<Link>"])
				.replacingOccurrences(of: "@Instantiable", with: "@Instantiable(generateMock: true)"),
			"Step.swift": seamFixtureType(named: "Step", isFinalClass: true, declarations: ["@Instantiated let nextStepBuilder: Instantiator<Step>"]),
			"Link.swift": seamFixtureType(named: "Link", isFinalClass: true, declarations: ["@Received let stepBuilder: Instantiator<Screen>"]),
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}

		let screen = reports.filter { $0.isMockRoot && $0.root == "Screen" }
		#expect(screen.map(\.everyRefusal) == [[]])
		#expect(screen.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == walkOutput.mockFiles["Screen+SafeDIMock.swift"])
		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            stepBuilder_Step: Step.SafeDIMockConfiguration = .init(),
		            linkBuilder: ((Instantiator<Screen>) -> Link)? = nil,
		            stepBuilder_Screen: Screen.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                stepBuilder_Step: stepBuilder_Step,
		                linkBuilder: linkBuilder,
		                stepBuilder_Screen: stepBuilder_Screen
		            )
		        }

		        var stepBuilder_Step: Step.SafeDIMockConfiguration { __safeDI_storage.stepBuilder_Step }
		        var linkBuilder: ((Instantiator<Screen>) -> Link)? { __safeDI_storage.linkBuilder }
		        var stepBuilder_Screen: Screen.SafeDIMockConfiguration { __safeDI_storage.stepBuilder_Screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                stepBuilder_Step: Step.SafeDIMockConfiguration,
		                linkBuilder: ((Instantiator<Screen>) -> Link)?,
		                stepBuilder_Screen: Screen.SafeDIMockConfiguration
		            ) {
		                self.stepBuilder_Step = stepBuilder_Step
		                self.linkBuilder = linkBuilder
		                self.stepBuilder_Screen = stepBuilder_Screen
		            }

		            let stepBuilder_Step: Step.SafeDIMockConfiguration
		            let linkBuilder: ((Instantiator<Screen>) -> Link)?
		            let stepBuilder_Screen: Screen.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_stepBuilder(__safeDI_entered: __safeDI_Entered<Step.SafeDIMockConfiguration>) -> Step {
		            let nextStepBuilder = Instantiator<Step> { __safeDI_stepBuilder(__safeDI_entered: __safeDI_entered.entering(0, Step.SafeDIMockConfiguration(), nearestOfType: true)) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(nextStepBuilder) } else { Step(nextStepBuilder: nextStepBuilder) }
		        }
		        let stepBuilder = Instantiator<Step> { __safeDI_stepBuilder(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.stepBuilder_Step)) }
		        func __safeDI_linkBuilder(__safeDI_Screen_loopConfiguration: SafeDIOverrides) -> Link {
		            let stepBuilder_Screen = Instantiator<Screen> {
		                __safeDI_stepBuilder_Screen(safeDIOverrides: __safeDI_Screen_loopConfiguration.stepBuilder_Screen, __safeDI_Screen_loopConfiguration: __safeDI_Screen_loopConfiguration)
		            }
		            let stepBuilder: Instantiator<Screen> = stepBuilder_Screen
		            return if let safeDIBuilder = safeDIOverrides.linkBuilder { safeDIBuilder(stepBuilder) } else { Link(stepBuilder: stepBuilder) }
		        }
		        func __safeDI_stepBuilder_Screen(safeDIOverrides: Screen.SafeDIMockConfiguration, __safeDI_Screen_loopConfiguration: SafeDIOverrides) -> Screen {
		            let linkBuilder = Instantiator<Link> {
		                __safeDI_linkBuilder(__safeDI_Screen_loopConfiguration: __safeDI_Screen_loopConfiguration)
		            }
		            let stepBuilder = Instantiator<Step> { __safeDI_stepBuilder(__safeDI_entered: __safeDI_entered.enteringNearest(safeDIOverrides.stepBuilder)) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(stepBuilder, linkBuilder) } else { Screen(stepBuilder: stepBuilder, linkBuilder: linkBuilder) }
		        }
		        let linkBuilder = Instantiator<Link> {
		            __safeDI_linkBuilder(__safeDI_Screen_loopConfiguration: safeDIOverrides)
		        }
		        return Screen(stepBuilder: stepBuilder, linkBuilder: linkBuilder)
		    }
		}
		#endif

		#if DEBUG
		extension Screen {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            stepBuilder: Step.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Instantiator<Step>, Instantiator<Link>) -> Screen)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                stepBuilder: stepBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var stepBuilder: Step.SafeDIMockConfiguration { __safeDI_storage.stepBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<Step>, Instantiator<Link>) -> Screen)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                stepBuilder: Step.SafeDIMockConfiguration,
		                safeDIBuilder: ((Instantiator<Step>, Instantiator<Link>) -> Screen)?
		            ) {
		                self.stepBuilder = stepBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let stepBuilder: Step.SafeDIMockConfiguration
		            let safeDIBuilder: ((Instantiator<Step>, Instantiator<Link>) -> Screen)?
		        }
		    }
		}
		#endif
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutFromNodeRecords_whenRootChildNamedApartIsAlsoBuiltInLineByTypeTheCycleBuildsAgain() async throws {
		// `Screen` instantiates `stepBuilder: Instantiator<Step>`, and its mock promotes `Link`'s `stepBuilder:
		// Instantiator<Screen>`, so the root names both apart. `Link` builds `Screen` again in line, and that `Screen` builds
		// the same `stepBuilder` declaration the root does: one record serves both builds, so the node binds its label
		// wherever it is built, and only the root reads its override under the name apart.
		let fixture = [
			"Screen.swift": seamFixtureType(named: "Screen", isFinalClass: true, declarations: ["@Instantiated let stepBuilder: Instantiator<Step>"])
				.replacingOccurrences(of: "@Instantiable", with: "@Instantiable(generateMock: true)"),
			"Step.swift": seamFixtureType(named: "Step", isFinalClass: true, declarations: ["@Instantiated let pageBuilder: Instantiator<Page>"]),
			"Page.swift": seamFixtureType(named: "Page", isFinalClass: true, declarations: ["@Received let linkBuilder: Instantiator<Link>"]),
			"Link.swift": seamFixtureType(named: "Link", isFinalClass: true, declarations: ["@Instantiated let screenBuilder: Instantiator<Screen>", "@Received let stepBuilder: Instantiator<Screen>"]),
		]
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}

		let screen = reports.filter { $0.isMockRoot && $0.root == "Screen" }
		#expect(screen.map(\.everyRefusal) == [[]])
		#expect(screen.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            linkBuilder: Link.SafeDIMockConfiguration = .init(),
		            stepBuilder_Screen: Screen.SafeDIMockConfiguration = .init(),
		            stepBuilder_Step: Step.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                linkBuilder: linkBuilder,
		                stepBuilder_Screen: stepBuilder_Screen,
		                stepBuilder_Step: stepBuilder_Step
		            )
		        }

		        var linkBuilder: Link.SafeDIMockConfiguration { __safeDI_storage.linkBuilder }
		        var stepBuilder_Screen: Screen.SafeDIMockConfiguration { __safeDI_storage.stepBuilder_Screen }
		        var stepBuilder_Step: Step.SafeDIMockConfiguration { __safeDI_storage.stepBuilder_Step }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                linkBuilder: Link.SafeDIMockConfiguration,
		                stepBuilder_Screen: Screen.SafeDIMockConfiguration,
		                stepBuilder_Step: Step.SafeDIMockConfiguration
		            ) {
		                self.linkBuilder = linkBuilder
		                self.stepBuilder_Screen = stepBuilder_Screen
		                self.stepBuilder_Step = stepBuilder_Step
		            }

		            let linkBuilder: Link.SafeDIMockConfiguration
		            let stepBuilder_Screen: Screen.SafeDIMockConfiguration
		            let stepBuilder_Step: Step.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        func __safeDI_linkBuilder(safeDIOverrides: Link.SafeDIMockConfiguration, __safeDI_Screen_loopConfiguration: SafeDIOverrides) -> Link {
		            let stepBuilder_Screen = Instantiator<Screen> {
		                __safeDI_stepBuilder_Screen(safeDIOverrides: __safeDI_Screen_loopConfiguration.stepBuilder_Screen, __safeDI_Screen_loopConfiguration: __safeDI_Screen_loopConfiguration)
		            }
		            let stepBuilder: Instantiator<Screen> = stepBuilder_Screen
		            let linkBuilder = Instantiator<Link> {
		                __safeDI_linkBuilder(safeDIOverrides: __safeDI_Screen_loopConfiguration.linkBuilder, __safeDI_Screen_loopConfiguration: __safeDI_Screen_loopConfiguration)
		            }
		            let screenBuilder = Instantiator<Screen> {
		                __safeDI_screenBuilder(linkBuilder: linkBuilder, safeDIOverrides: safeDIOverrides.screenBuilder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(screenBuilder, stepBuilder) } else { Link(screenBuilder: screenBuilder, stepBuilder: stepBuilder) }
		        }
		        func __safeDI_stepBuilder_Screen(safeDIOverrides: Screen.SafeDIMockConfiguration, __safeDI_Screen_loopConfiguration: SafeDIOverrides) -> Screen {
		            let linkBuilder = Instantiator<Link> {
		                __safeDI_linkBuilder(safeDIOverrides: __safeDI_Screen_loopConfiguration.linkBuilder, __safeDI_Screen_loopConfiguration: __safeDI_Screen_loopConfiguration)
		            }
		            let stepBuilder = Instantiator<Step> {
		                __safeDI_stepBuilder(linkBuilder: linkBuilder, safeDIOverrides: safeDIOverrides.stepBuilder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(stepBuilder) } else { Screen(stepBuilder: stepBuilder) }
		        }
		        func __safeDI_screenBuilder(linkBuilder: Instantiator<Link>, safeDIOverrides: Screen.SafeDIMockConfiguration) -> Screen {
		            let stepBuilder = Instantiator<Step> {
		                __safeDI_stepBuilder(linkBuilder: linkBuilder, safeDIOverrides: safeDIOverrides.stepBuilder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(stepBuilder) } else { Screen(stepBuilder: stepBuilder) }
		        }
		        func __safeDI_stepBuilder(linkBuilder: Instantiator<Link>, safeDIOverrides: Step.SafeDIMockConfiguration) -> Step {
		            let pageBuilder = Instantiator<Page> {
		                __safeDI_pageBuilder(linkBuilder: linkBuilder, safeDIOverrides: safeDIOverrides.pageBuilder)
		            }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(pageBuilder) } else { Step(pageBuilder: pageBuilder) }
		        }
		        func __safeDI_pageBuilder(linkBuilder: Instantiator<Link>, safeDIOverrides: ((Instantiator<Link>) -> Page)?) -> Page {
		            if let safeDIBuilder = safeDIOverrides { safeDIBuilder(linkBuilder) } else { Page(linkBuilder: linkBuilder) }
		        }
		        let linkBuilder = Instantiator<Link> {
		            __safeDI_linkBuilder(safeDIOverrides: safeDIOverrides.linkBuilder, __safeDI_Screen_loopConfiguration: safeDIOverrides)
		        }
		        let stepBuilder = Instantiator<Step> {
		            __safeDI_stepBuilder(linkBuilder: linkBuilder, safeDIOverrides: safeDIOverrides.stepBuilder_Step)
		        }
		        return Screen(stepBuilder: stepBuilder)
		    }
		}
		#endif

		#if DEBUG
		extension Screen {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            stepBuilder: Step.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Instantiator<Step>) -> Screen)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                stepBuilder: stepBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var stepBuilder: Step.SafeDIMockConfiguration { __safeDI_storage.stepBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<Step>) -> Screen)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                stepBuilder: Step.SafeDIMockConfiguration,
		                safeDIBuilder: ((Instantiator<Step>) -> Screen)?
		            ) {
		                self.stepBuilder = stepBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let stepBuilder: Step.SafeDIMockConfiguration
		            let safeDIBuilder: ((Instantiator<Step>) -> Screen)?
		        }
		    }
		}
		#endif
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_laysOutFromNodeRecords_whenCycleThroughAnotherTypeClosesOnRootChildNamedApartThatAnotherParentBuildsInLine() async throws {
		// As `mock_laysOutFromNodeRecords_whenRootChildNamedApartThatAnotherParentBuildsInLineIsOnCycle`, but `Step`'s cycle
		// closes through `Page`, whose `stepBuilder` closes on the root's child named apart. That child's one record names
		// its function by its label, since `Link`'s `Screen` builds it in line too, so the closing call refers to it by that
		// name (`CycleFunctionNames`).
		let fixture = [
			"Screen.swift": seamFixtureType(named: "Screen", isFinalClass: true, declarations: ["@Instantiated let stepBuilder: Instantiator<Step>", "@Received let linkBuilder: Instantiator<Link>"])
				.replacingOccurrences(of: "@Instantiable", with: "@Instantiable(generateMock: true)"),
			"Step.swift": seamFixtureType(named: "Step", isFinalClass: true, declarations: ["@Instantiated let pageBuilder: Instantiator<Page>"]),
			"Page.swift": seamFixtureType(named: "Page", isFinalClass: true, declarations: ["@Instantiated let stepBuilder: Instantiator<Step>"]),
			"Link.swift": seamFixtureType(named: "Link", isFinalClass: true, declarations: ["@Received let stepBuilder: Instantiator<Screen>"]),
		]
		let walkOutput = try await generatingMocksByTheWalk { try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete) }
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}

		let screen = reports.filter { $0.isMockRoot && $0.root == "Screen" }
		#expect(screen.map(\.everyRefusal) == [[]])
		#expect(screen.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == walkOutput.mockFiles["Screen+SafeDIMock.swift"])
		#expect(output.mockFiles["Screen+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Screen {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            stepBuilder_Step: Step.SafeDIMockConfiguration = .init(),
		            linkBuilder: ((Instantiator<Screen>) -> Link)? = nil,
		            stepBuilder_Screen: Screen.SafeDIMockConfiguration = .init()
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                stepBuilder_Step: stepBuilder_Step,
		                linkBuilder: linkBuilder,
		                stepBuilder_Screen: stepBuilder_Screen
		            )
		        }

		        var stepBuilder_Step: Step.SafeDIMockConfiguration { __safeDI_storage.stepBuilder_Step }
		        var linkBuilder: ((Instantiator<Screen>) -> Link)? { __safeDI_storage.linkBuilder }
		        var stepBuilder_Screen: Screen.SafeDIMockConfiguration { __safeDI_storage.stepBuilder_Screen }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                stepBuilder_Step: Step.SafeDIMockConfiguration,
		                linkBuilder: ((Instantiator<Screen>) -> Link)?,
		                stepBuilder_Screen: Screen.SafeDIMockConfiguration
		            ) {
		                self.stepBuilder_Step = stepBuilder_Step
		                self.linkBuilder = linkBuilder
		                self.stepBuilder_Screen = stepBuilder_Screen
		            }

		            let stepBuilder_Step: Step.SafeDIMockConfiguration
		            let linkBuilder: ((Instantiator<Screen>) -> Link)?
		            let stepBuilder_Screen: Screen.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Screen {
		        let __safeDI_entered = __safeDI_Entered(configuration: ())
		        func __safeDI_stepBuilder(__safeDI_entered: __safeDI_Entered<Step.SafeDIMockConfiguration>) -> Step {
		            let pageBuilder = Instantiator<Page> { __safeDI_pageBuilder(__safeDI_entered: __safeDI_entered.entering(1, Page.SafeDIMockConfiguration())) }
		            return if let safeDIBuilder = __safeDI_entered.configuration.safeDIBuilder { safeDIBuilder(pageBuilder) } else { Step(pageBuilder: pageBuilder) }
		        }
		        func __safeDI_pageBuilder(__safeDI_entered: __safeDI_Entered<Page.SafeDIMockConfiguration>) -> Page {
		            let stepBuilder = Instantiator<Step> { __safeDI_stepBuilder(__safeDI_entered: __safeDI_entered.entering(0, __safeDI_entered.configuration.stepBuilder)) }
		            return Page(stepBuilder: stepBuilder)
		        }
		        let stepBuilder = Instantiator<Step> { __safeDI_stepBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.stepBuilder_Step)) }
		        func __safeDI_linkBuilder(__safeDI_Screen_loopConfiguration: SafeDIOverrides) -> Link {
		            let stepBuilder_Screen = Instantiator<Screen> {
		                __safeDI_stepBuilder_Screen(safeDIOverrides: __safeDI_Screen_loopConfiguration.stepBuilder_Screen, __safeDI_Screen_loopConfiguration: __safeDI_Screen_loopConfiguration)
		            }
		            let stepBuilder: Instantiator<Screen> = stepBuilder_Screen
		            return if let safeDIBuilder = safeDIOverrides.linkBuilder { safeDIBuilder(stepBuilder) } else { Link(stepBuilder: stepBuilder) }
		        }
		        func __safeDI_stepBuilder_Screen(safeDIOverrides: Screen.SafeDIMockConfiguration, __safeDI_Screen_loopConfiguration: SafeDIOverrides) -> Screen {
		            let linkBuilder = Instantiator<Link> {
		                __safeDI_linkBuilder(__safeDI_Screen_loopConfiguration: __safeDI_Screen_loopConfiguration)
		            }
		            let stepBuilder = Instantiator<Step> { __safeDI_stepBuilder(__safeDI_entered: __safeDI_entered.entering(0, safeDIOverrides.stepBuilder)) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(stepBuilder, linkBuilder) } else { Screen(stepBuilder: stepBuilder, linkBuilder: linkBuilder) }
		        }
		        let linkBuilder = Instantiator<Link> {
		            __safeDI_linkBuilder(__safeDI_Screen_loopConfiguration: safeDIOverrides)
		        }
		        return Screen(stepBuilder: stepBuilder, linkBuilder: linkBuilder)
		    }
		}
		#endif

		#if DEBUG
		extension Screen {
		    /// Configuration for how this type is constructed within a mock tree.
		    struct SafeDIMockConfiguration {
		        init(
		            stepBuilder: Step.SafeDIMockConfiguration = .init(),
		            _ safeDIBuilder: ((Instantiator<Step>, Instantiator<Link>) -> Screen)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                stepBuilder: stepBuilder,
		                safeDIBuilder: safeDIBuilder
		            )
		        }

		        var stepBuilder: Step.SafeDIMockConfiguration { __safeDI_storage.stepBuilder }
		        /// Overrides how this type is constructed. Parameters match the type’s initializer or custom mock method. When `nil`, the default generated construction function is used.
		        var safeDIBuilder: ((Instantiator<Step>, Instantiator<Link>) -> Screen)? { __safeDI_storage.safeDIBuilder }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                stepBuilder: Step.SafeDIMockConfiguration,
		                safeDIBuilder: ((Instantiator<Step>, Instantiator<Link>) -> Screen)?
		            ) {
		                self.stepBuilder = stepBuilder
		                self.safeDIBuilder = safeDIBuilder
		            }

		            let stepBuilder: Step.SafeDIMockConfiguration
		            let safeDIBuilder: ((Instantiator<Step>, Instantiator<Link>) -> Screen)?
		        }
		    }
		}
		#endif
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsRootChildApart_whenForwardedParameterHoldsItsLabelAndAnotherParentBuildsItInLine() async throws {
		// `Root` forwards `x: X?` and promotes `A`'s `x: X`, which it names `x_X` beside the parameter. `B` builds the same
		// `x: X` declaration in line, so the node's record binds its label in `B`'s body, but the root's place keeps the name
		// apart: binding `x` there would hide the forwarded parameter `Root` is passed.
		let fixture = [
			"X.swift": "@Instantiable public final class X: Instantiable { public init() {} }",
			"A.swift": "@Instantiable public final class A: Instantiable { public init(x: X) { self.x = x }; @Received let x: X }",
			"B.swift": "@Instantiable public final class B: Instantiable { public init(x: X) { self.x = x }; @Instantiated let x: X }",
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(x: X?, a: A, b: B) { self.x = x; self.a = a; self.b = b }
			    @Forwarded let x: X?
			    @Received let a: A
			    @Instantiated let b: B
			}
			""",
		]
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}

		let root = reports.filter { $0.isMockRoot && $0.root == "Root" }
		#expect(root.map(\.everyRefusal) == [[]])
		#expect(root.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            b: B.SafeDIMockConfiguration = .init(),
		            x_X: (() -> X)? = nil,
		            a: ((X) -> A)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                b: b,
		                x_X: x_X,
		                a: a
		            )
		        }

		        var b: B.SafeDIMockConfiguration { __safeDI_storage.b }
		        var x_X: (() -> X)? { __safeDI_storage.x_X }
		        var a: ((X) -> A)? { __safeDI_storage.a }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                b: B.SafeDIMockConfiguration,
		                x_X: (() -> X)?,
		                a: ((X) -> A)?
		            ) {
		                self.b = b
		                self.x_X = x_X
		                self.a = a
		            }

		            let b: B.SafeDIMockConfiguration
		            let x_X: (() -> X)?
		            let a: ((X) -> A)?
		        }
		    }

		    static func mock(
		        x: X?,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_b(safeDIOverrides: B.SafeDIMockConfiguration) -> B {
		            let x = if let safeDIBuilder = safeDIOverrides.x { safeDIBuilder() } else { X() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(x) } else { B(x: x) }
		        }
		        let b: B = __safeDI_b(safeDIOverrides: safeDIOverrides.b)
		        let x_X = if let safeDIBuilder = safeDIOverrides.x_X { safeDIBuilder() } else { X() }
		        func __safeDI_a() -> A {
		            let x: X = x_X
		            return if let safeDIBuilder = safeDIOverrides.a { safeDIBuilder(x) } else { A(x: x) }
		        }
		        let a: A = __safeDI_a()
		        return Root(x: x, a: a, b: b)
		    }
		}
		#endif
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsRootChildApartWhereItCallsItsFunction_whenForwardedParameterHoldsItsLabelAndAnotherParentBuildsItInLine() async throws {
		// As `mock_bindsRootChildApart_whenForwardedParameterHoldsItsLabelAndAnotherParentBuildsItInLine`, with `X` built in a
		// function of its own, which reads its configuration: both places call the one function, and only the root's binds
		// the name apart.
		let fixture = [
			"X.swift": "@Instantiable public final class X: Instantiable { public init(stamp: Int = 0) {} }",
			"A.swift": "@Instantiable public final class A: Instantiable { public init(x: X) { self.x = x }; @Received let x: X }",
			"B.swift": "@Instantiable public final class B: Instantiable { public init(x: X) { self.x = x }; @Instantiated let x: X }",
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(x: X?, a: A, b: B) { self.x = x; self.a = a; self.b = b }
			    @Forwarded let x: X?
			    @Received let a: A
			    @Instantiated let b: B
			}
			""",
		]
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}

		let root = reports.filter { $0.isMockRoot && $0.root == "Root" }
		#expect(root.map(\.everyRefusal) == [[]])
		#expect(root.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            b: B.SafeDIMockConfiguration = .init(),
		            x_X: X.SafeDIMockConfiguration = .init(),
		            a: ((X) -> A)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                b: b,
		                x_X: x_X,
		                a: a
		            )
		        }

		        var b: B.SafeDIMockConfiguration { __safeDI_storage.b }
		        var x_X: X.SafeDIMockConfiguration { __safeDI_storage.x_X }
		        var a: ((X) -> A)? { __safeDI_storage.a }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                b: B.SafeDIMockConfiguration,
		                x_X: X.SafeDIMockConfiguration,
		                a: ((X) -> A)?
		            ) {
		                self.b = b
		                self.x_X = x_X
		                self.a = a
		            }

		            let b: B.SafeDIMockConfiguration
		            let x_X: X.SafeDIMockConfiguration
		            let a: ((X) -> A)?
		        }
		    }

		    static func mock(
		        x: X?,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_x(safeDIOverrides: X.SafeDIMockConfiguration) -> X {
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.stamp) } else { X(stamp: safeDIOverrides.stamp) }
		        }
		        func __safeDI_b(safeDIOverrides: B.SafeDIMockConfiguration) -> B {
		            let x: X = __safeDI_x(safeDIOverrides: safeDIOverrides.x)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(x) } else { B(x: x) }
		        }
		        let b: B = __safeDI_b(safeDIOverrides: safeDIOverrides.b)
		        let x_X: X = __safeDI_x(safeDIOverrides: safeDIOverrides.x_X)
		        func __safeDI_a() -> A {
		            let x: X = x_X
		            return if let safeDIBuilder = safeDIOverrides.a { safeDIBuilder(x) } else { A(x: x) }
		        }
		        let a: A = __safeDI_a()
		        return Root(x: x, a: a, b: b)
		    }
		}
		#endif
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsRootChildApart_whenDefaultValuedParameterHoldsItsLabelAndAnotherParentBuildsItInLine() async throws {
		// `mock()` takes `Root`'s default-valued `x: Int` under its label, so the root names `A`'s promoted `x: X` `x_X`.
		// `B` builds the same `x: X` declaration in line, and the root's place keeps the name apart: binding `x` there would
		// hide the parameter `Root` is passed.
		let fixture = [
			"X.swift": "@Instantiable public final class X: Instantiable { public init() {} }",
			"A.swift": "@Instantiable public final class A: Instantiable { public init(x: X) { self.x = x }; @Received let x: X }",
			"B.swift": "@Instantiable public final class B: Instantiable { public init(x: X) { self.x = x }; @Instantiated let x: X }",
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(a: A, b: B, x: Int = 0) { self.a = a; self.b = b; self.x = x }
			    @Received let a: A
			    @Instantiated let b: B
			    let x: Int
			}
			""",
		]
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}

		let root = reports.filter { $0.isMockRoot && $0.root == "Root" }
		#expect(root.map(\.everyRefusal) == [[]])
		#expect(root.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            b: B.SafeDIMockConfiguration = .init(),
		            x_X: (() -> X)? = nil,
		            a: ((X) -> A)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                b: b,
		                x_X: x_X,
		                a: a
		            )
		        }

		        var b: B.SafeDIMockConfiguration { __safeDI_storage.b }
		        var x_X: (() -> X)? { __safeDI_storage.x_X }
		        var a: ((X) -> A)? { __safeDI_storage.a }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                b: B.SafeDIMockConfiguration,
		                x_X: (() -> X)?,
		                a: ((X) -> A)?
		            ) {
		                self.b = b
		                self.x_X = x_X
		                self.a = a
		            }

		            let b: B.SafeDIMockConfiguration
		            let x_X: (() -> X)?
		            let a: ((X) -> A)?
		        }
		    }

		    static func mock(
		        x: Int = 0,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_b(safeDIOverrides: B.SafeDIMockConfiguration) -> B {
		            let x = if let safeDIBuilder = safeDIOverrides.x { safeDIBuilder() } else { X() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(x) } else { B(x: x) }
		        }
		        let b: B = __safeDI_b(safeDIOverrides: safeDIOverrides.b)
		        let x_X = if let safeDIBuilder = safeDIOverrides.x_X { safeDIBuilder() } else { X() }
		        func __safeDI_a() -> A {
		            let x: X = x_X
		            return if let safeDIBuilder = safeDIOverrides.a { safeDIBuilder(x) } else { A(x: x) }
		        }
		        let a: A = __safeDI_a()
		        return Root(a: a, b: b, x: x)
		    }
		}
		#endif
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsBothRootChildrenApart_whenEachIsAlsoBuiltInLineByAnotherParent() async throws {
		// `Root` builds `v: V?` only if available and promotes `A`'s `v: V`, so it names them `v_V_Optional` and `v_V`. `C`
		// builds the first declaration in line and `B` the second, so each node's record binds the label in that parent's
		// body, but the root's places keep their names apart: binding `v` for both would declare it twice.
		let fixture = [
			"V.swift": "@Instantiable public final class V: Instantiable { public init() {} }",
			"A.swift": "@Instantiable public final class A: Instantiable { public init(v: V) { self.v = v }; @Received let v: V }",
			"B.swift": "@Instantiable public final class B: Instantiable { public init(v: V) { self.v = v }; @Instantiated let v: V }",
			"C.swift": "@Instantiable public final class C: Instantiable { public init(v: V?) { self.v = v }; @Instantiated(onlyIfAvailable: true) let v: V? }",
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(v: V?, a: A, b: B, c: C) { self.v = v; self.a = a; self.b = b; self.c = c }
			    @Instantiated(onlyIfAvailable: true) let v: V?
			    @Received let a: A
			    @Instantiated let b: B
			    @Instantiated let c: C
			}
			""",
		]
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}

		let root = reports.filter { $0.isMockRoot && $0.root == "Root" }
		#expect(root.map(\.everyRefusal) == [[]])
		#expect(root.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            v_V_Optional: (() -> V)? = nil,
		            b: B.SafeDIMockConfiguration = .init(),
		            c: C.SafeDIMockConfiguration = .init(),
		            v_V: (() -> V)? = nil,
		            a: ((V) -> A)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                v_V_Optional: v_V_Optional,
		                b: b,
		                c: c,
		                v_V: v_V,
		                a: a
		            )
		        }

		        var v_V_Optional: (() -> V)? { __safeDI_storage.v_V_Optional }
		        var b: B.SafeDIMockConfiguration { __safeDI_storage.b }
		        var c: C.SafeDIMockConfiguration { __safeDI_storage.c }
		        var v_V: (() -> V)? { __safeDI_storage.v_V }
		        var a: ((V) -> A)? { __safeDI_storage.a }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                v_V_Optional: (() -> V)?,
		                b: B.SafeDIMockConfiguration,
		                c: C.SafeDIMockConfiguration,
		                v_V: (() -> V)?,
		                a: ((V) -> A)?
		            ) {
		                self.v_V_Optional = v_V_Optional
		                self.b = b
		                self.c = c
		                self.v_V = v_V
		                self.a = a
		            }

		            let v_V_Optional: (() -> V)?
		            let b: B.SafeDIMockConfiguration
		            let c: C.SafeDIMockConfiguration
		            let v_V: (() -> V)?
		            let a: ((V) -> A)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let v_V_Optional = if let safeDIBuilder = safeDIOverrides.v_V_Optional { safeDIBuilder() } else { V() }
		        func __safeDI_b(safeDIOverrides: B.SafeDIMockConfiguration) -> B {
		            let v = if let safeDIBuilder = safeDIOverrides.v { safeDIBuilder() } else { V() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(v) } else { B(v: v) }
		        }
		        let b: B = __safeDI_b(safeDIOverrides: safeDIOverrides.b)
		        func __safeDI_c(safeDIOverrides: C.SafeDIMockConfiguration) -> C {
		            let v = if let safeDIBuilder = safeDIOverrides.v { safeDIBuilder() } else { V() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(v) } else { C(v: v) }
		        }
		        let c: C = __safeDI_c(safeDIOverrides: safeDIOverrides.c)
		        let v_V = if let safeDIBuilder = safeDIOverrides.v_V { safeDIBuilder() } else { V() }
		        func __safeDI_a() -> A {
		            let v: V = v_V
		            return if let safeDIBuilder = safeDIOverrides.a { safeDIBuilder(v) } else { A(v: v) }
		        }
		        let a: A = __safeDI_a()
		        return Root(v: v_V_Optional, a: a, b: b, c: c)
		    }
		}
		#endif
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsBothRootChildrenApartInFunctions_whenEachIsAlsoBuiltInLineByAnotherParentAndTakesDefaultValuedArgument() async throws {
		// As `mock_bindsBothRootChildrenApart_whenEachIsAlsoBuiltInLineByAnotherParent`, but `V` takes a default-valued
		// argument, so each place of `v` is built by a function that takes its configuration. The four functions are one,
		// declared once at the root under the first name apart, and each place binds its own value: the root's under its
		// names apart, `B`'s and `C`'s under the label.
		let fixture = [
			"V.swift": "@Instantiable public final class V: Instantiable { public init(stamp: Int = 0) {} }",
			"A.swift": "@Instantiable public final class A: Instantiable { public init(v: V) { self.v = v }; @Received let v: V }",
			"B.swift": "@Instantiable public final class B: Instantiable { public init(v: V) { self.v = v }; @Instantiated let v: V }",
			"C.swift": "@Instantiable public final class C: Instantiable { public init(v: V?) { self.v = v }; @Instantiated(onlyIfAvailable: true) let v: V? }",
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(v: V?, a: A, b: B, c: C) { self.v = v; self.a = a; self.b = b; self.c = c }
			    @Instantiated(onlyIfAvailable: true) let v: V?
			    @Received let a: A
			    @Instantiated let b: B
			    @Instantiated let c: C
			}
			""",
		]
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}

		let root = reports.filter { $0.isMockRoot && $0.root == "Root" }
		#expect(root.map(\.everyRefusal) == [[]])
		#expect(root.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            v_V_Optional: V.SafeDIMockConfiguration = .init(),
		            b: B.SafeDIMockConfiguration = .init(),
		            c: C.SafeDIMockConfiguration = .init(),
		            v_V: V.SafeDIMockConfiguration = .init(),
		            a: ((V) -> A)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                v_V_Optional: v_V_Optional,
		                b: b,
		                c: c,
		                v_V: v_V,
		                a: a
		            )
		        }

		        var v_V_Optional: V.SafeDIMockConfiguration { __safeDI_storage.v_V_Optional }
		        var b: B.SafeDIMockConfiguration { __safeDI_storage.b }
		        var c: C.SafeDIMockConfiguration { __safeDI_storage.c }
		        var v_V: V.SafeDIMockConfiguration { __safeDI_storage.v_V }
		        var a: ((V) -> A)? { __safeDI_storage.a }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                v_V_Optional: V.SafeDIMockConfiguration,
		                b: B.SafeDIMockConfiguration,
		                c: C.SafeDIMockConfiguration,
		                v_V: V.SafeDIMockConfiguration,
		                a: ((V) -> A)?
		            ) {
		                self.v_V_Optional = v_V_Optional
		                self.b = b
		                self.c = c
		                self.v_V = v_V
		                self.a = a
		            }

		            let v_V_Optional: V.SafeDIMockConfiguration
		            let b: B.SafeDIMockConfiguration
		            let c: C.SafeDIMockConfiguration
		            let v_V: V.SafeDIMockConfiguration
		            let a: ((V) -> A)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        func __safeDI_v_V_Optional(safeDIOverrides: V.SafeDIMockConfiguration) -> V {
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(safeDIOverrides.stamp) } else { V(stamp: safeDIOverrides.stamp) }
		        }
		        let v_V_Optional: V = __safeDI_v_V_Optional(safeDIOverrides: safeDIOverrides.v_V_Optional)
		        func __safeDI_b(safeDIOverrides: B.SafeDIMockConfiguration) -> B {
		            let v: V = __safeDI_v_V_Optional(safeDIOverrides: safeDIOverrides.v)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(v) } else { B(v: v) }
		        }
		        let b: B = __safeDI_b(safeDIOverrides: safeDIOverrides.b)
		        func __safeDI_c(safeDIOverrides: C.SafeDIMockConfiguration) -> C {
		            let v: V = __safeDI_v_V_Optional(safeDIOverrides: safeDIOverrides.v)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(v) } else { C(v: v) }
		        }
		        let c: C = __safeDI_c(safeDIOverrides: safeDIOverrides.c)
		        let v_V: V = __safeDI_v_V_Optional(safeDIOverrides: safeDIOverrides.v_V)
		        func __safeDI_a() -> A {
		            let v: V = v_V
		            return if let safeDIBuilder = safeDIOverrides.a { safeDIBuilder(v) } else { A(v: v) }
		        }
		        let a: A = __safeDI_a()
		        return Root(v: v_V_Optional, a: a, b: b, c: c)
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
	mutating func mock_readsEveryOverride_whenRequiredReceiveAbovePlacePinsLabelNamedApart(place: PinnedPlace) async throws {
		let fixture = switch place {
		case .everyPlace: Self.fixtureOfReceivePinnedFromAbove
		case .onePlaceOfTwo: Self.fixtureOfReceivePinnedFromAboveInOnePlace
		case .onePlaceOfTwoBuiltInPlace: Self.fixtureOfReceivePinnedFromAboveInOnePlace.merging(Self.fixtureOfReceivePinnedFromAbove.filter { $0.key == "Lower.swift" }) { $1 }
		}
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}
		#expect(reports.filter(\.isMockRoot).map(\.isLaidOutFromNodeRecords) == [true])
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
		let description = try await DifferentialValueOracle.describe(
			DifferentialValuePath(fixtureFiles: fixture, generatedFiles: #require(output.generatedFiles)),
			probes: probes,
			filesToDelete: &filesToDelete,
		)
		// Nothing is described where compile verification is off.
		guard let description else { return }
		// Every override was read: each marks a value its closure built.
		for marker in ["thing_Thing", "thing_Instantiator__Thing"] {
			#expect(description.contains("\"\(marker)\""), "No value is marked \(marker):\n\(description)")
		}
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
	mutating func mock_bindsRenameOnlyIfAvailableFromRootChildBoundUnderLabel_whenAnotherParentBuildsItInLine() async throws {
		// `Root` renames `value: Value` only if available, and promotes it for `Reader` beside `value: Holder`, which `Keeper`
		// receives, so it names the two apart. `Holder` builds `value: Value` in line too, so the root binds it under its label,
		// and the rename reads that binding, not the name apart, which nothing declares: the mocked type is handed the value.
		let fixture = [
			"Value.swift": "@Instantiable public final class Value: Instantiable { public init() {} }",
			"Holder.swift": "@Instantiable public final class Holder: Instantiable { public init(value: Value) { self.value = value }; @Instantiated let value: Value }",
			"Keeper.swift": "@Instantiable public final class Keeper: Instantiable { public init(value: Holder) { self.value = value }; @Received let value: Holder }",
			"Reader.swift": "@Instantiable public final class Reader: Instantiable { public init(value: Value, keeper: Keeper) { self.value = value; self.keeper = keeper }; @Received let value: Value; @Received let keeper: Keeper }",
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(renamed: Value?, reader: Reader) { self.renamed = renamed; self.reader = reader }
			    @Received(fulfilledByDependencyNamed: "value", ofType: Value.self, onlyIfAvailable: true) let renamed: Value?
			    @Instantiated let reader: Reader
			}
			""",
		]
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}

		let root = reports.filter { $0.isMockRoot && $0.root == "Root" }
		#expect(root.map(\.everyRefusal) == [[]])
		#expect(root.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            value_Value: (() -> Value)? = nil,
		            value_Holder: Holder.SafeDIMockConfiguration = .init(),
		            keeper: ((Holder) -> Keeper)? = nil,
		            reader: ((Value, Keeper) -> Reader)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                value_Value: value_Value,
		                value_Holder: value_Holder,
		                keeper: keeper,
		                reader: reader
		            )
		        }

		        var value_Value: (() -> Value)? { __safeDI_storage.value_Value }
		        var value_Holder: Holder.SafeDIMockConfiguration { __safeDI_storage.value_Holder }
		        var keeper: ((Holder) -> Keeper)? { __safeDI_storage.keeper }
		        var reader: ((Value, Keeper) -> Reader)? { __safeDI_storage.reader }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                value_Value: (() -> Value)?,
		                value_Holder: Holder.SafeDIMockConfiguration,
		                keeper: ((Holder) -> Keeper)?,
		                reader: ((Value, Keeper) -> Reader)?
		            ) {
		                self.value_Value = value_Value
		                self.value_Holder = value_Holder
		                self.keeper = keeper
		                self.reader = reader
		            }

		            let value_Value: (() -> Value)?
		            let value_Holder: Holder.SafeDIMockConfiguration
		            let keeper: ((Holder) -> Keeper)?
		            let reader: ((Value, Keeper) -> Reader)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let value = if let safeDIBuilder = safeDIOverrides.value_Value { safeDIBuilder() } else { Value() }
		        let renamed: Value? = value // Declared as Root.renamed
		        func __safeDI_value_Holder(safeDIOverrides: Holder.SafeDIMockConfiguration) -> Holder {
		            let value = if let safeDIBuilder = safeDIOverrides.value { safeDIBuilder() } else { Value() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(value) } else { Holder(value: value) }
		        }
		        let value_Holder: Holder = __safeDI_value_Holder(safeDIOverrides: safeDIOverrides.value_Holder)
		        func __safeDI_keeper() -> Keeper {
		            let value: Holder = value_Holder
		            return if let safeDIBuilder = safeDIOverrides.keeper { safeDIBuilder(value) } else { Keeper(value: value) }
		        }
		        let keeper: Keeper = __safeDI_keeper()
		        let reader = if let safeDIBuilder = safeDIOverrides.reader { safeDIBuilder(value, keeper) } else { Reader(value: value, keeper: keeper) }
		        return Root(renamed: renamed, reader: reader)
		    }
		}
		#endif
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsRequiredRenameFromRootChildBoundUnderLabel_whenAnotherParentBuildsItInLine() async throws {
		// The test before, with a required rename: it reads the root's binding under the label, so the mock is laid out.
		let fixture = [
			"Value.swift": "@Instantiable public final class Value: Instantiable { public init() {} }",
			"Holder.swift": "@Instantiable public final class Holder: Instantiable { public init(value: Value) { self.value = value }; @Instantiated let value: Value }",
			"Keeper.swift": "@Instantiable public final class Keeper: Instantiable { public init(value: Holder) { self.value = value }; @Received let value: Holder }",
			"Reader.swift": "@Instantiable public final class Reader: Instantiable { public init(value: Value, keeper: Keeper) { self.value = value; self.keeper = keeper }; @Received let value: Value; @Received let keeper: Keeper }",
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(renamed: Value, reader: Reader) { self.renamed = renamed; self.reader = reader }
			    @Received(fulfilledByDependencyNamed: "value", ofType: Value.self) let renamed: Value
			    @Instantiated let reader: Reader
			}
			""",
		]
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}

		let root = reports.filter { $0.isMockRoot && $0.root == "Root" }
		#expect(root.map(\.everyRefusal) == [[]])
		#expect(root.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            value_Value: (() -> Value)? = nil,
		            value_Holder: Holder.SafeDIMockConfiguration = .init(),
		            keeper: ((Holder) -> Keeper)? = nil,
		            reader: ((Value, Keeper) -> Reader)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                value_Value: value_Value,
		                value_Holder: value_Holder,
		                keeper: keeper,
		                reader: reader
		            )
		        }

		        var value_Value: (() -> Value)? { __safeDI_storage.value_Value }
		        var value_Holder: Holder.SafeDIMockConfiguration { __safeDI_storage.value_Holder }
		        var keeper: ((Holder) -> Keeper)? { __safeDI_storage.keeper }
		        var reader: ((Value, Keeper) -> Reader)? { __safeDI_storage.reader }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                value_Value: (() -> Value)?,
		                value_Holder: Holder.SafeDIMockConfiguration,
		                keeper: ((Holder) -> Keeper)?,
		                reader: ((Value, Keeper) -> Reader)?
		            ) {
		                self.value_Value = value_Value
		                self.value_Holder = value_Holder
		                self.keeper = keeper
		                self.reader = reader
		            }

		            let value_Value: (() -> Value)?
		            let value_Holder: Holder.SafeDIMockConfiguration
		            let keeper: ((Holder) -> Keeper)?
		            let reader: ((Value, Keeper) -> Reader)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let value = if let safeDIBuilder = safeDIOverrides.value_Value { safeDIBuilder() } else { Value() }
		        let renamed: Value = value // Declared as Root.renamed
		        func __safeDI_value_Holder(safeDIOverrides: Holder.SafeDIMockConfiguration) -> Holder {
		            let value = if let safeDIBuilder = safeDIOverrides.value { safeDIBuilder() } else { Value() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(value) } else { Holder(value: value) }
		        }
		        let value_Holder: Holder = __safeDI_value_Holder(safeDIOverrides: safeDIOverrides.value_Holder)
		        func __safeDI_keeper() -> Keeper {
		            let value: Holder = value_Holder
		            return if let safeDIBuilder = safeDIOverrides.keeper { safeDIBuilder(value) } else { Keeper(value: value) }
		        }
		        let keeper: Keeper = __safeDI_keeper()
		        let reader = if let safeDIBuilder = safeDIOverrides.reader { safeDIBuilder(value, keeper) } else { Reader(value: value, keeper: keeper) }
		        return Root(renamed: renamed, reader: reader)
		    }
		}
		#endif
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsRenameOnlyIfAvailableFromRootChildBoundUnderLabel_whenRenameIsDeclaredAfterChildThatReceivesIt() async throws {
		// The first test of the two before, with the rename declared after `reader`: the rename still reads the root's
		// binding under the label.
		let fixture = [
			"Value.swift": "@Instantiable public final class Value: Instantiable { public init() {} }",
			"Holder.swift": "@Instantiable public final class Holder: Instantiable { public init(value: Value) { self.value = value }; @Instantiated let value: Value }",
			"Keeper.swift": "@Instantiable public final class Keeper: Instantiable { public init(value: Holder) { self.value = value }; @Received let value: Holder }",
			"Reader.swift": "@Instantiable public final class Reader: Instantiable { public init(value: Value, keeper: Keeper) { self.value = value; self.keeper = keeper }; @Received let value: Value; @Received let keeper: Keeper }",
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(renamed: Value?, reader: Reader) { self.renamed = renamed; self.reader = reader }
			    @Instantiated let reader: Reader
			    @Received(fulfilledByDependencyNamed: "value", ofType: Value.self, onlyIfAvailable: true) let renamed: Value?
			}
			""",
		]
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}

		let root = reports.filter { $0.isMockRoot && $0.root == "Root" }
		#expect(root.map(\.everyRefusal) == [[]])
		#expect(root.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            value_Value: (() -> Value)? = nil,
		            value_Holder: Holder.SafeDIMockConfiguration = .init(),
		            keeper: ((Holder) -> Keeper)? = nil,
		            reader: ((Value, Keeper) -> Reader)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                value_Value: value_Value,
		                value_Holder: value_Holder,
		                keeper: keeper,
		                reader: reader
		            )
		        }

		        var value_Value: (() -> Value)? { __safeDI_storage.value_Value }
		        var value_Holder: Holder.SafeDIMockConfiguration { __safeDI_storage.value_Holder }
		        var keeper: ((Holder) -> Keeper)? { __safeDI_storage.keeper }
		        var reader: ((Value, Keeper) -> Reader)? { __safeDI_storage.reader }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                value_Value: (() -> Value)?,
		                value_Holder: Holder.SafeDIMockConfiguration,
		                keeper: ((Holder) -> Keeper)?,
		                reader: ((Value, Keeper) -> Reader)?
		            ) {
		                self.value_Value = value_Value
		                self.value_Holder = value_Holder
		                self.keeper = keeper
		                self.reader = reader
		            }

		            let value_Value: (() -> Value)?
		            let value_Holder: Holder.SafeDIMockConfiguration
		            let keeper: ((Holder) -> Keeper)?
		            let reader: ((Value, Keeper) -> Reader)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let value = if let safeDIBuilder = safeDIOverrides.value_Value { safeDIBuilder() } else { Value() }
		        func __safeDI_value_Holder(safeDIOverrides: Holder.SafeDIMockConfiguration) -> Holder {
		            let value = if let safeDIBuilder = safeDIOverrides.value { safeDIBuilder() } else { Value() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(value) } else { Holder(value: value) }
		        }
		        let value_Holder: Holder = __safeDI_value_Holder(safeDIOverrides: safeDIOverrides.value_Holder)
		        func __safeDI_keeper() -> Keeper {
		            let value: Holder = value_Holder
		            return if let safeDIBuilder = safeDIOverrides.keeper { safeDIBuilder(value) } else { Keeper(value: value) }
		        }
		        let keeper: Keeper = __safeDI_keeper()
		        let reader = if let safeDIBuilder = safeDIOverrides.reader { safeDIBuilder(value, keeper) } else { Reader(value: value, keeper: keeper) }
		        let renamed: Value? = value // Declared as Root.renamed
		        return Root(renamed: renamed, reader: reader)
		    }
		}
		#endif
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsRenameOnlyIfAvailableFromRootChildBoundUnderLabel_whenTypeBeneathRootRenamesIt() async throws {
		// A type `Root` builds renames `value: Value` only if available, which the root binds under its label since `Holder`
		// builds it in line too: the rename reads that binding.
		let fixture = [
			"Value.swift": "@Instantiable public final class Value: Instantiable { public init() {} }",
			"Holder.swift": "@Instantiable public final class Holder: Instantiable { public init(value: Value) { self.value = value }; @Instantiated let value: Value }",
			"Keeper.swift": "@Instantiable public final class Keeper: Instantiable { public init(value: Holder) { self.value = value }; @Received let value: Holder }",
			"Reader.swift": "@Instantiable public final class Reader: Instantiable { public init(value: Value, keeper: Keeper) { self.value = value; self.keeper = keeper }; @Received let value: Value; @Received let keeper: Keeper }",
			"Middle.swift": "@Instantiable public final class Middle: Instantiable { public init(renamed: Value?) { self.renamed = renamed }; @Received(fulfilledByDependencyNamed: \"value\", ofType: Value.self, onlyIfAvailable: true) let renamed: Value? }",
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(reader: Reader, middle: Middle) { self.reader = reader; self.middle = middle }
			    @Instantiated let reader: Reader
			    @Instantiated let middle: Middle
			}
			""",
		]
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}

		let root = reports.filter { $0.isMockRoot && $0.root == "Root" }
		#expect(root.map(\.everyRefusal) == [[]])
		#expect(root.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            value_Value: (() -> Value)? = nil,
		            value_Holder: Holder.SafeDIMockConfiguration = .init(),
		            keeper: ((Holder) -> Keeper)? = nil,
		            reader: ((Value, Keeper) -> Reader)? = nil,
		            middle: ((Value?) -> Middle)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                value_Value: value_Value,
		                value_Holder: value_Holder,
		                keeper: keeper,
		                reader: reader,
		                middle: middle
		            )
		        }

		        var value_Value: (() -> Value)? { __safeDI_storage.value_Value }
		        var value_Holder: Holder.SafeDIMockConfiguration { __safeDI_storage.value_Holder }
		        var keeper: ((Holder) -> Keeper)? { __safeDI_storage.keeper }
		        var reader: ((Value, Keeper) -> Reader)? { __safeDI_storage.reader }
		        var middle: ((Value?) -> Middle)? { __safeDI_storage.middle }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                value_Value: (() -> Value)?,
		                value_Holder: Holder.SafeDIMockConfiguration,
		                keeper: ((Holder) -> Keeper)?,
		                reader: ((Value, Keeper) -> Reader)?,
		                middle: ((Value?) -> Middle)?
		            ) {
		                self.value_Value = value_Value
		                self.value_Holder = value_Holder
		                self.keeper = keeper
		                self.reader = reader
		                self.middle = middle
		            }

		            let value_Value: (() -> Value)?
		            let value_Holder: Holder.SafeDIMockConfiguration
		            let keeper: ((Holder) -> Keeper)?
		            let reader: ((Value, Keeper) -> Reader)?
		            let middle: ((Value?) -> Middle)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let value = if let safeDIBuilder = safeDIOverrides.value_Value { safeDIBuilder() } else { Value() }
		        func __safeDI_value_Holder(safeDIOverrides: Holder.SafeDIMockConfiguration) -> Holder {
		            let value = if let safeDIBuilder = safeDIOverrides.value { safeDIBuilder() } else { Value() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(value) } else { Holder(value: value) }
		        }
		        let value_Holder: Holder = __safeDI_value_Holder(safeDIOverrides: safeDIOverrides.value_Holder)
		        func __safeDI_keeper() -> Keeper {
		            let value: Holder = value_Holder
		            return if let safeDIBuilder = safeDIOverrides.keeper { safeDIBuilder(value) } else { Keeper(value: value) }
		        }
		        let keeper: Keeper = __safeDI_keeper()
		        let reader = if let safeDIBuilder = safeDIOverrides.reader { safeDIBuilder(value, keeper) } else { Reader(value: value, keeper: keeper) }
		        func __safeDI_middle() -> Middle {
		            let renamed: Value? = value // Declared as Middle.renamed
		            return if let safeDIBuilder = safeDIOverrides.middle { safeDIBuilder(renamed) } else { Middle(renamed: renamed) }
		        }
		        let middle: Middle = __safeDI_middle()
		        return Root(reader: reader, middle: middle)
		    }
		}
		#endif
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_bindsRenameOnlyIfAvailableFromNameApart_whenDefaultValuedParameterHoldsLabelAndAnotherParentBuildsItInLine() async throws {
		// A default-valued argument of `Root`'s initializer keeps the label `value` in `mock()`, so the root's place of
		// `value: Value` keeps its name apart (`rootPlaceKeepsNameApart(_:in:)`), and the rename reads that name.
		let fixture = [
			"Value.swift": "@Instantiable public final class Value: Instantiable { public init() {} }",
			"Holder.swift": "@Instantiable public final class Holder: Instantiable { public init(value: Value) { self.value = value }; @Instantiated let value: Value }",
			"Keeper.swift": "@Instantiable public final class Keeper: Instantiable { public init(value: Holder) { self.value = value }; @Received let value: Holder }",
			"Reader.swift": "@Instantiable public final class Reader: Instantiable { public init(value: Value, keeper: Keeper) { self.value = value; self.keeper = keeper }; @Received let value: Value; @Received let keeper: Keeper }",
			"Root.swift": """
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(renamed: Value?, reader: Reader, value: Int = 0) { self.renamed = renamed; self.reader = reader }
			    @Received(fulfilledByDependencyNamed: "value", ofType: Value.self, onlyIfAvailable: true) let renamed: Value?
			    @Instantiated let reader: Reader
			}
			""",
		]
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}

		let root = reports.filter { $0.isMockRoot && $0.root == "Root" }
		#expect(root.map(\.everyRefusal) == [[]])
		#expect(root.map(\.isLaidOutFromNodeRecords) == [true])
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            value_Value: (() -> Value)? = nil,
		            value_Holder: Holder.SafeDIMockConfiguration = .init(),
		            keeper: ((Holder) -> Keeper)? = nil,
		            reader: ((Value, Keeper) -> Reader)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                value_Value: value_Value,
		                value_Holder: value_Holder,
		                keeper: keeper,
		                reader: reader
		            )
		        }

		        var value_Value: (() -> Value)? { __safeDI_storage.value_Value }
		        var value_Holder: Holder.SafeDIMockConfiguration { __safeDI_storage.value_Holder }
		        var keeper: ((Holder) -> Keeper)? { __safeDI_storage.keeper }
		        var reader: ((Value, Keeper) -> Reader)? { __safeDI_storage.reader }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                value_Value: (() -> Value)?,
		                value_Holder: Holder.SafeDIMockConfiguration,
		                keeper: ((Holder) -> Keeper)?,
		                reader: ((Value, Keeper) -> Reader)?
		            ) {
		                self.value_Value = value_Value
		                self.value_Holder = value_Holder
		                self.keeper = keeper
		                self.reader = reader
		            }

		            let value_Value: (() -> Value)?
		            let value_Holder: Holder.SafeDIMockConfiguration
		            let keeper: ((Holder) -> Keeper)?
		            let reader: ((Value, Keeper) -> Reader)?
		        }
		    }

		    static func mock(
		        value: Int = 0,
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let value_Value = if let safeDIBuilder = safeDIOverrides.value_Value { safeDIBuilder() } else { Value() }
		        let renamed: Value? = value_Value // Declared as Root.renamed
		        func __safeDI_value_Holder(safeDIOverrides: Holder.SafeDIMockConfiguration) -> Holder {
		            let value = if let safeDIBuilder = safeDIOverrides.value { safeDIBuilder() } else { Value() }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(value) } else { Holder(value: value) }
		        }
		        let value_Holder: Holder = __safeDI_value_Holder(safeDIOverrides: safeDIOverrides.value_Holder)
		        func __safeDI_keeper() -> Keeper {
		            let value: Holder = value_Holder
		            return if let safeDIBuilder = safeDIOverrides.keeper { safeDIBuilder(value) } else { Keeper(value: value) }
		        }
		        let keeper: Keeper = __safeDI_keeper()
		        func __safeDI_reader() -> Reader {
		            let value: Value = value_Value
		            return if let safeDIBuilder = safeDIOverrides.reader { safeDIBuilder(value, keeper) } else { Reader(value: value, keeper: keeper) }
		        }
		        let reader: Reader = __safeDI_reader()
		        return Root(renamed: renamed, reader: reader, value: value)
		    }
		}
		#endif
		""")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mock_passesNilToOwnChildsReceiveOnlyIfAvailable_whenMockedTypesOwnRequiredReceivePinsLabelAsAnotherType() async throws {
		// A deliberate difference from 2.4.5, by the rule on the mocked type’s own required receives in
		// `.claude/rules/mock-root-promotion.md`: `Root` receives `value` as a `Holder` (its rename `renamed`), so for
		// anything `Root` builds the nearest declaration of `value` is a `Holder`, and `Reader`'s `value: Token?` has
		// nothing to read: the mocked type's own required receive of the label as another type pins it, and the mock
		// passes `nil` in either declaration order. 2.4.5 passes `value_Token` where the rename is declared first and
		// `nil` where `reader` is, an answer that depends on declaration order. Production refuses this graph:
		// `Keeper`, in the tree of the `Holder` declared as `value`, receives `value` as a `Token`. `mock()` and
		// `SafeDIOverrides` are 2.4.5's in both orders, and the `value_Token` override still reaches `Keeper`.
		let leaves = [
			"Token.swift": "@Instantiable public final class Token: Instantiable { public init() {} }",
			"Keeper.swift": "@Instantiable public final class Keeper: Instantiable { public init(value: Token) { self.value = value }; @Received let value: Token }",
			"Holder.swift": "@Instantiable public final class Holder: Instantiable { public init(keeper: Keeper) { self.keeper = keeper }; @Instantiated let keeper: Keeper }",
			"Reader.swift": "@Instantiable public final class Reader: Instantiable { public init(value: Token?) { self.value = value }; @Received(onlyIfAvailable: true) let value: Token? }",
		]
		let renameDeclaration = #"@Received(fulfilledByDependencyNamed: "value", ofType: Holder.self) let renamed: Holder"#
		let readerDeclaration = "@Instantiated let reader: Reader"
		func root(declaring declarations: [String]) -> String {
			"""
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(renamed: Holder, reader: Reader) { self.renamed = renamed; self.reader = reader }
			    \(declarations.joined(separator: "\n    "))
			}
			"""
		}
		var outputs = [String?]()
		for declarations in [[renameDeclaration, readerDeclaration], [readerDeclaration, renameDeclaration]] {
			let fixture = leaves.merging(["Root.swift": root(declaring: declarations)]) { leaf, _ in leaf }
			let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
				try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
			}
			let root = reports.filter { $0.isMockRoot && $0.root == "Root" }
			#expect(root.map(\.everyRefusal) == [[]])
			#expect(root.map(\.isLaidOutFromNodeRecords) == [true])
			outputs.append(output.mockFiles["Root+SafeDIMock.swift"])
		}

		#expect(outputs == [
			generatedFileHeader + """
			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            value_Token: (() -> Token)? = nil,
			            value_Holder: Holder.SafeDIMockConfiguration = .init(),
			            reader: ((Token?) -> Reader)? = nil
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                value_Token: value_Token,
			                value_Holder: value_Holder,
			                reader: reader
			            )
			        }

			        var value_Token: (() -> Token)? { __safeDI_storage.value_Token }
			        var value_Holder: Holder.SafeDIMockConfiguration { __safeDI_storage.value_Holder }
			        var reader: ((Token?) -> Reader)? { __safeDI_storage.reader }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                value_Token: (() -> Token)?,
			                value_Holder: Holder.SafeDIMockConfiguration,
			                reader: ((Token?) -> Reader)?
			            ) {
			                self.value_Token = value_Token
			                self.value_Holder = value_Holder
			                self.reader = reader
			            }

			            let value_Token: (() -> Token)?
			            let value_Holder: Holder.SafeDIMockConfiguration
			            let reader: ((Token?) -> Reader)?
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        let value_Token = if let safeDIBuilder = safeDIOverrides.value_Token { safeDIBuilder() } else { Token() }
			        func __safeDI_keeper(safeDIOverrides: ((Token) -> Keeper)?) -> Keeper {
			            let value: Token = value_Token
			            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(value) } else { Keeper(value: value) }
			        }
			        func __safeDI_value_Holder(safeDIOverrides: Holder.SafeDIMockConfiguration) -> Holder {
			            let keeper: Keeper = __safeDI_keeper(safeDIOverrides: safeDIOverrides.keeper)
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(keeper) } else { Holder(keeper: keeper) }
			        }
			        let value_Holder: Holder = __safeDI_value_Holder(safeDIOverrides: safeDIOverrides.value_Holder)
			        let renamed: Holder = value_Holder // Declared as Root.renamed
			        let reader = if let safeDIBuilder = safeDIOverrides.reader { safeDIBuilder(nil) } else { Reader(value: nil) }
			        return Root(renamed: renamed, reader: reader)
			    }
			}
			#endif
			""",
			generatedFileHeader + """
			#if DEBUG
			extension Root {
			    /// Overrides for the mock dependency tree.
			    struct SafeDIOverrides {
			        init(
			            reader: ((Token?) -> Reader)? = nil,
			            value_Token: (() -> Token)? = nil,
			            value_Holder: Holder.SafeDIMockConfiguration = .init()
			        ) {
			            __safeDI_storage = __safeDI_Storage(
			                reader: reader,
			                value_Token: value_Token,
			                value_Holder: value_Holder
			            )
			        }

			        var reader: ((Token?) -> Reader)? { __safeDI_storage.reader }
			        var value_Token: (() -> Token)? { __safeDI_storage.value_Token }
			        var value_Holder: Holder.SafeDIMockConfiguration { __safeDI_storage.value_Holder }

			        private let __safeDI_storage: __safeDI_Storage

			        private final class __safeDI_Storage {
			            init(
			                reader: ((Token?) -> Reader)?,
			                value_Token: (() -> Token)?,
			                value_Holder: Holder.SafeDIMockConfiguration
			            ) {
			                self.reader = reader
			                self.value_Token = value_Token
			                self.value_Holder = value_Holder
			            }

			            let reader: ((Token?) -> Reader)?
			            let value_Token: (() -> Token)?
			            let value_Holder: Holder.SafeDIMockConfiguration
			        }
			    }

			    static func mock(
			        safeDIOverrides: SafeDIOverrides = .init()
			    ) -> Root {
			        let reader = if let safeDIBuilder = safeDIOverrides.reader { safeDIBuilder(nil) } else { Reader(value: nil) }
			        let value_Token = if let safeDIBuilder = safeDIOverrides.value_Token { safeDIBuilder() } else { Token() }
			        func __safeDI_keeper(safeDIOverrides: ((Token) -> Keeper)?) -> Keeper {
			            let value: Token = value_Token
			            return if let safeDIBuilder = safeDIOverrides { safeDIBuilder(value) } else { Keeper(value: value) }
			        }
			        func __safeDI_value_Holder(safeDIOverrides: Holder.SafeDIMockConfiguration) -> Holder {
			            let keeper: Keeper = __safeDI_keeper(safeDIOverrides: safeDIOverrides.keeper)
			            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(keeper) } else { Holder(keeper: keeper) }
			        }
			        let value_Holder: Holder = __safeDI_value_Holder(safeDIOverrides: safeDIOverrides.value_Holder)
			        let renamed: Holder = value_Holder // Declared as Root.renamed
			        return Root(renamed: renamed, reader: reader)
			    }
			}
			#endif
			""",
		])
	}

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
		return (output, reports.sorted { $0.root < $1.root })
	}
}
