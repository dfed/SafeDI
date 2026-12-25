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

/// One graph for each way a graph can be deep, each generated whole on a thread whose stack is half a megabyte
/// (`withStack(kilobytes:_:)`; one megabyte in a debug build, as `depth` says), the stack `generate` runs on in an Xcode build. Linux gives a thread eight megabytes,
/// so a walk that recurses once per level passes every other Linux test at a depth that crashes the tool on a Mac.
/// Generating whole graphs reaches recursions nobody listed: a new walk needs no test of its own here, and a new way
/// for a graph to be deep joins this list and `Scripts/deep-graph-check.py`, which gives the same graphs to the tool
/// built for a release, whose frames differ from this build's.
///
/// An overflow ends the test process with a signal, so a failure here is a crash of the run, not a failed expectation;
/// `Scripts/unfinished-tests.py` names the test that did not finish.
struct SafeDIToolDeepGraphTests: ~Copyable {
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

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_buildsEveryLink_whenChainOfCallersBeneathScreenACycleBuildsAgainIsDeeperThanSmallStackRecursesFor() async throws {
		let generated = try await generatedOnSmallStack(Self.chainOfCallers(depth: Self.depth))

		// The mock is tens of thousands of lines, so the levels it builds stand in for its text.
		#expect(Self.levels(named: "Link", builtIn: generated["Screen0+SafeDIMock.swift"]) == Self.everyLevel)
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_buildsEverySiblingAndScreen_whenChainsOfReceivesAreDeeperThanSmallStackRecursesFor() async throws {
		let generated = try await generatedOnSmallStack(Self.receivedChain(depth: Self.depth))

		// Each file is thousands of lines, so the levels it builds stand in for its text.
		#expect(Self.levels(named: "Sibling", builtIn: generated["Root+SafeDI.swift"]) == Self.everyLevel)
		#expect(Self.levels(named: "Screen", builtIn: generated["Root+SafeDI.swift"]) == Self.everyLevel)
		#expect(Self.levels(named: "Sibling", builtIn: generated["Root+SafeDIMock.swift"]) == Self.everyLevel)
		#expect(Self.levels(named: "Screen", builtIn: generated["Root+SafeDIMock.swift"]) == Self.everyLevel)
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_buildsEveryFeature_whenBuilderFunctionsNestDeeperThanSmallStackRecursesFor() async throws {
		let generated = try await generatedOnSmallStack(Self.nestedBuilders(depth: Self.depth))

		// Each file is thousands of lines, so the levels it builds stand in for its text.
		#expect(Self.levels(named: "Feature", builtIn: generated["Root+SafeDI.swift"]) == Self.everyLevel)
		#expect(Self.levels(named: "Feature", builtIn: generated["Root+SafeDIMock.swift"]) == Self.everyLevel)
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_buildsEveryPageAndCache_whenLoopsThatHoldActorsNestDeeperThanSmallStackRecursesFor() async throws {
		let generated = try await generatedOnSmallStack(Self.nestedLoopsWithActors(depth: Self.depth))

		// The file is thousands of lines, so the levels it builds stand in for its text. The first page holds no actor.
		#expect(Self.levels(named: "Page", builtIn: generated["Root+SafeDI.swift"]) == Self.everyLevel)
		#expect(Self.levels(named: "Cache", builtIn: generated["Root+SafeDI.swift"]) == Self.everyLevel.subtracting([0]))
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_buildsEveryScreenAndFeature_whenCyclesAreLongerThanSmallStackRecursesFor() async throws {
		let generated = try await generatedOnSmallStack(Self.longCycle(depth: Self.depth))

		// Each file is thousands of lines, so the levels it builds stand in for its text.
		#expect(Self.levels(named: "Screen", builtIn: generated["Root+SafeDI.swift"]) == Self.everyLevel)
		#expect(Self.levels(named: "Feature", builtIn: generated["Root+SafeDI.swift"]) == Self.everyLevel)
		#expect(Self.levels(named: "Screen", builtIn: generated["Root+SafeDIMock.swift"]) == Self.everyLevel)
		#expect(Self.levels(named: "Feature", builtIn: generated["Root+SafeDIMock.swift"]) == Self.everyLevel)
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_writesEverySeam_whenSeamsAreBeneathSeamsDeeperThanSmallStackRecursesFor() async throws {
		let generated = try await generatedOnSmallStack(Self.seamUnderSeam(depth: Self.depth))

		// A file per seam, so the seams written stand in for their text.
		#expect(Set(generated.keys) == Set((0..<Self.depth).map { "Seam\($0)+SafeDI.swift" } + ["Root+SafeDI.swift"]))
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_buildsEveryFeatureOfSeam_whenPlaceIsBeneathChainDeeperThanSmallStackReleasesNestedFor() async throws {
		let generated = try await generatedOnSmallStack(Self.placeBeneathChain(depth: Self.releasedDepth), moduleMembershipArguments: ["--module-name", "App", "--package-name", "Shop"])

		// The seam's file is thousands of lines, so the levels it builds stand in for its text.
		#expect(Set(generated.keys) == ["Hub+SafeDI.swift"])
		#expect(Self.levels(named: "Feature", builtIn: generated["Hub+SafeDI.swift"]) == Set(0..<Self.releasedDepth))
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_buildsEveryFeatureBeneathFirstMock_whenMockedTypesAreBeneathMockedTypesDeeperThanSmallStackRecursesFor() async throws {
		let generated = try await generatedOnSmallStack(Self.mockOfMock(depth: Self.depth))

		// A mock per feature, hundreds of files, so the mocks written, and that each builds the feature beneath its own,
		// stand in for their text.
		#expect(Set(generated.keys) == Set((0..<Self.depth).map { "Feature\($0)+SafeDIMock.swift" } + ["SafeDIMockConfiguration.swift"]))
		let mocksNotBuildingNextFeature = (0..<Self.depth - 1).filter { feature in
			!Self.levels(named: "Feature", builtIn: generated["Feature\(feature)+SafeDIMock.swift"]).contains(feature + 1)
		}
		#expect(mocksNotBuildingNextFeature == [])
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_buildsEveryFeature_whenChainBeneathSendableBuilderOfMockIsDeeperThanSmallStackRecursesFor() async throws {
		let generated = try await generatedOnSmallStack(Self.chainBeneathSendableBuilder(depth: Self.depth))

		// The mock spells each feature's override as a path as deep as the feature, so it is hundreds of thousands of
		// characters, and the levels it builds stand in for its text.
		#expect(Set(generated.keys) == ["Root+SafeDIMock.swift", "SafeDIMockConfiguration.swift"])
		#expect(Self.levels(named: "Feature", builtIn: generated["Root+SafeDIMock.swift"]) == Self.everyLevel)
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_spellsEveryEnclosingType_whenTypesNestAsDeeplyAsSafeDIReads() async throws {
		let generated = try await generatedOnSmallStack(Self.nestedTypes(depth: Self.nestingDepth))

		// The enclosing types are the one value the depth decides.
		let enclosingTypes = Self.enclosingLevels(Self.nestingDepth)
		#expect(Set(generated.keys) == ["Feature+SafeDIMock.swift", "SafeDIMockConfiguration.swift"])
		#expect(generated["Feature+SafeDIMock.swift"] == """
		// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.
		// Any modifications made to this file will be overwritten on subsequent builds.
		// Please refrain from editing this file directly.

		#if DEBUG
		extension \(enclosingTypes).Feature {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            service: (() -> \(enclosingTypes).Service)? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                service: service
		            )
		        }

		        var service: (() -> \(enclosingTypes).Service)? { __safeDI_storage.service }

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                service: (() -> \(enclosingTypes).Service)?
		            ) {
		                self.service = service
		            }

		            let service: (() -> \(enclosingTypes).Service)?
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> \(enclosingTypes).Feature {
		        let service = if let safeDIBuilder = safeDIOverrides.service { safeDIBuilder() } else { \(enclosingTypes).Service() }
		        return \(enclosingTypes).Feature(service: service)
		    }
		}
		#endif
		""")
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_writesSeamAndRoot_whenCyclesNestedInSeamAreDeeperThanSmallStackRecursesFor() async throws {
		let generated = try await generatedOnSmallStack(Self.cyclesNestedInSeam(depth: Self.depth))

		// The seam's file is thousands of lines, so the levels it builds stand in for its text.
		#expect(Set(generated.keys) == ["Hub+SafeDI.swift", "Root+SafeDI.swift"])
		#expect(Self.levels(named: "B", builtIn: generated["Hub+SafeDI.swift"]) == Set(1...Self.depth))
	}

	@Test
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	mutating func generate_writesSeam_whenLoopItEntersAtTwoTypesIsLongerThanSmallStackRecursesFor() async throws {
		let generated = try await generatedOnSmallStack(
			Self.loopEnteredAtTwoTypes(depth: Self.loopEnteredAtTwoTypesDepth),
			// The library type takes a builder for the engine only where SafeDI knows which module declares it.
			moduleMembershipArguments: ["--module-name", "Feature"],
		)

		// The seam's file is thousands of lines, so the levels it builds stand in for its text.
		#expect(Set(generated.keys) == ["Library+SafeDI.swift"])
		#expect(Self.levels(named: "Step", builtIn: generated["Library+SafeDI.swift"]) == Set(0..<Self.loopEnteredAtTwoTypesDepth))
	}

	// MARK: Private

	private var filesToDelete: [URL]

	// The levels of each graph and the stack it is generated on. The walk this suite was written after overflowed half a
	// megabyte in a release build between two and four hundred levels, so an optimized build of the tests, which is what
	// CI runs, generates five hundred on half a megabyte. A debug build's frames are several times wider: lowering one
	// mock root there fills half a megabyte with some thirty frames and no recursion, and that walk's recursion took
	// about ten kilobytes a level, overflowing one megabyte before a hundred levels. So a debug build generates a
	// hundred levels on one megabyte, which the graphs' other work fits in and a recursion per level does not.
	#if DEBUG
		private static let depth = 100
		private static let stackKilobytes = 1_024
	#else
		private static let depth = 500
		private static let stackKilobytes = 512
	#endif

	private static let everyLevel = Set(0..<depth)

	/// The steps of `loopEnteredAtTwoTypes(depth:)`. The walk that made a level per step took fewer than ten kilobytes a step in
	/// a debug build, which a hundred steps fit in, so a debug build generates two hundred.
	private static let loopEnteredAtTwoTypesDepth = max(depth, 200)

	/// The levels of `placeBeneathChain(depth:)`. Each level of a tree that releases the next from within its own release
	/// takes some four hundred bytes of an optimized build's stack, so it takes more levels to overflow it than a walk does.
	private static let releasedDepth = 3_000

	/// The enums of `nestedTypes(depth:)`: the types declared in the innermost nest one deeper, as deep as a type nests
	/// in a scan's cache or a `.safedi` file (`BinaryReader.maximumNestingDepth`), which `scan` writes no cache for and
	/// `generate` writes no file for. Spelling such a type recurses at about four kilobytes a level in a debug build.
	private static let nestingDepth = 31

	/// The files `generate` writes for `types`, by name, generated on a thread whose stack is half a megabyte, or one
	/// megabyte in a debug build (`stackKilobytes`).
	@available(macOS 15.0, iOS 18.0, tvOS 18.0, watchOS 11.0, *)
	private mutating func generatedOnSmallStack(_ types: [String], moduleMembershipArguments: [String] = []) async throws -> [String: String] {
		let output = try await withStack(kilobytes: Self.stackKilobytes) {
			try await executeSafeDIToolTest(
				swiftFileContent: types,
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
				// The time the compiler takes for nested builder functions grows exponentially with their depth, and this suite's
				// subject is that the graph generates.
				skipCompileVerification: true,
				moduleMembershipArguments: moduleMembershipArguments,
			)
		}
		return try #require(output.generatedFiles)
	}

	/// The numbers of the types named `stem` and a number that `generated` names.
	private static func levels(named stem: String, builtIn generated: String?) -> Set<Int> {
		guard let generated else { return [] }
		var levels = Set<Int>()
		var rest = generated[...]
		while let match = rest.range(of: stem) {
			let digits = rest[match.upperBound...].prefix(while: \.isNumber)
			// A name that only ends in the stem, such as a property of the type, is not the type.
			let follows = match.lowerBound == rest.startIndex || !(rest[rest.index(before: match.lowerBound)].isLetter || rest[rest.index(before: match.lowerBound)].isNumber)
			if follows, let level = Int(digits) {
				levels.insert(level)
			}
			rest = rest[match.upperBound...]
		}
		return levels
	}

	/// One `@Instantiable` class whose initializer takes and stores `properties`.
	private static func type(
		_ name: String,
		attribute: String = "@Instantiable",
		conformances: String = "Instantiable",
		_ properties: [(macro: String, label: String, type: String)],
	) -> String {
		"""
		\(attribute)
		public final class \(name): \(conformances) {
		    public init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(properties.map { "        self.\($0.label) = \($0.label)" }.joined(separator: "\n"))
		    }

		\(properties.map { "    \($0.macro) let \($0.label): \($0.type)" }.joined(separator: "\n"))
		}
		"""
	}

	/// A mock of `Screen0`, which declares `mark` and which a cycle builds again, above a chain of `depth` links between
	/// `Screen3` and `Screen6`: each link's tree reads `mark`, which the function of the link above it takes, so what a
	/// link's function takes is asked of the link that calls it, up the whole chain.
	private static func chainOfCallers(depth: Int) -> [String] {
		let sendable = "Instantiable, Sendable"
		let uncheckedSendable = "Instantiable, @unchecked Sendable"
		var types = [
			type("Screen0", attribute: "@Instantiable(generateMock: true)", conformances: sendable, [
				("@Instantiated", "screen5", "Screen5"),
				("@Instantiated", "screen7", "Screen7"),
				("@Instantiated", "mark", "Mark"),
				("@Instantiated", "rootReader", "MarkReader"),
			]),
			type("Screen2", conformances: sendable, [("@Instantiated", "screen6Builder", "SendableInstantiator<Screen6>"), ("@Instantiated", "mark", "Mark")]),
			type("Screen3", conformances: sendable, [("@Instantiated", "link0", "Link0")]),
			type("Screen4", conformances: sendable, [("@Instantiated", "screen2", "Screen2"), ("@Instantiated", "screen7", "Screen7")]),
			type("Screen5", conformances: sendable, [("@Instantiated", "context", "Context"), ("@Instantiated", "screen3", "Screen3")]),
			type("Screen6", conformances: sendable, [("@Received", "context", "Context"), ("@Instantiated", "screen4", "Screen4"), ("@Instantiated", "markReader", "MarkReader")]),
			type("Screen7", conformances: sendable, [("@Instantiated", "screen0Builder", "SendableInstantiator<Screen0>"), ("@Instantiated", "screen4Builder", "SendableInstantiator<Screen4>")]),
			type("Context", conformances: sendable, []),
			type("Mark", conformances: uncheckedSendable, []),
			type("MarkReader", conformances: uncheckedSendable, [("@Received", "mark", "Mark")]),
		]
		for link in 0..<depth {
			let following = link + 1 < depth ? ("@Instantiated", "link\(link + 1)", "Link\(link + 1)") : ("@Instantiated", "screen6", "Screen6")
			types.append(type("Link\(link)", conformances: sendable, [following]))
		}
		return types
	}

	/// A root, with a mock, that instantiates `depth` siblings, each receiving the next, above a chain of `depth` screens
	/// built by value, each receiving the root's first sibling.
	private static func receivedChain(depth: Int) -> [String] {
		var types = [String]()
		for sibling in 0..<depth {
			types.append(type("Sibling\(sibling)", sibling + 1 < depth ? [("@Received", "sibling\(sibling + 1)", "Sibling\(sibling + 1)")] : []))
		}
		for screen in 0..<depth {
			let following = screen + 1 < depth ? [("@Instantiated", "screen\(screen + 1)", "Screen\(screen + 1)")] : []
			types.append(type("Screen\(screen)", [("@Received", "sibling0", "Sibling0")] + following))
		}
		types.append(type(
			"Root",
			attribute: "@Instantiable(isRoot: true, generateMock: true)",
			(0..<depth).map { ("@Instantiated", "sibling\($0)", "Sibling\($0)") } + [("@Instantiated", "screen0", "Screen0")],
		))
		return types
	}

	/// A root, with a mock, above a chain of `depth` features, each building the next through an `Instantiator`, so each
	/// feature's builder function is declared inside the one before it.
	private static func nestedBuilders(depth: Int) -> [String] {
		var types = [
			type("Service", []),
			type("Root", attribute: "@Instantiable(isRoot: true, generateMock: true)", [("@Instantiated", "service", "Service"), ("@Instantiated", "feature0", "Instantiator<Feature0>")]),
		]
		for feature in 0..<depth {
			let following = feature + 1 < depth ? [("@Instantiated", "feature\(feature + 1)", "Instantiator<Feature\(feature + 1)>")] : []
			types.append(type("Feature\(feature)", [("@Received", "service", "Service")] + following))
		}
		return types
	}

	/// A root above `depth` pages, each declaring a loop of its own and opened from the loop of the page before it, with an
	/// `actor` that takes that loop's builder, so each page's functions are declared inside the function of the one before it.
	private static func nestedLoopsWithActors(depth: Int) -> [String] {
		func instantiator(_ name: String, macro: String = "@Instantiated") -> (String, String, String) {
			(macro, "\(name.prefix(1).lowercased())\(name.dropFirst())Builder", "Instantiator<\(name)>")
		}
		var types = [type("Root", attribute: "@Instantiable(isRoot: true)", [instantiator("Page0")])]
		for page in 0..<depth {
			let cache = page > 0 ? [("@Instantiated", "cache\(page)", "Cache\(page)")] : []
			let following = page + 1 < depth ? [instantiator("Page\(page + 1)")] : []
			types.append(type("Page\(page)", [instantiator("Screen\(page)")] + cache))
			types.append(type("Screen\(page)", following + [instantiator("Screen\(page)", macro: "@Received")]))
			if page > 0 {
				types.append(type("Cache\(page)", [instantiator("Screen\(page - 1)", macro: "@Received")]).replacingOccurrences(of: "final class", with: "actor"))
			}
		}
		return types
	}

	/// A root, with a mock, that holds an `Instantiator` of the first of `depth` screens on one cycle of `Instantiator`s,
	/// and of the first of `depth` features built by value, the last of which declares the root's `mark` again and holds
	/// an `Instantiator` of the first, which closes a lazy cycle through every feature.
	private static func longCycle(depth: Int) -> [String] {
		let lazyCycle = [("@Instantiated", "mark", "Mark"), ("@Instantiated", "feature0Builder", "Instantiator<Feature0>")]
		var types = [type("Service", []), type("Mark", [])]
		for screen in 0..<depth {
			let next = (screen + 1) % depth
			types.append(type("Screen\(screen)", [("@Received", "service", "Service"), ("@Instantiated", "screen\(next)Builder", "Instantiator<Screen\(next)>")]))
		}
		types.append(type("Feature0", [("@Received", "mark", "Mark"), ("@Instantiated", "feature1", "Feature1")]))
		for feature in 1..<(depth - 1) {
			types.append(type("Feature\(feature)", [("@Instantiated", "feature\(feature + 1)", "Feature\(feature + 1)")]))
		}
		types.append(type("Feature\(depth - 1)", lazyCycle))
		types.append(type(
			"Root",
			attribute: "@Instantiable(isRoot: true, generateMock: true)",
			[("@Instantiated", "service", "Service"), ("@Instantiated", "screen0Builder", "Instantiator<Screen0>")] + lazyCycle,
		))
		return types
	}

	/// A root above a chain of `depth` seams, each instantiating the next and receiving the root's `service`, which every
	/// seam above it passes through.
	private static func seamUnderSeam(depth: Int) -> [String] {
		var types = [type("Service", [])]
		for seam in 0..<depth {
			let following = seam + 1 < depth ? [("@Instantiated", "seam\(seam + 1)", "Seam\(seam + 1)")] : []
			types.append(type("Seam\(seam)", attribute: "@Instantiable(generateDependencyTree: true)", [("@Received", "service", "Service")] + following))
		}
		types.append(type("Root", attribute: "@Instantiable(isRoot: true)", [("@Instantiated", "service", "Service"), ("@Instantiated", "seam0", "Seam0")]))
		return types
	}

	/// A seam above a chain of `depth` features built by value, the last of which holds a place no declaration fills.
	private static func placeBeneathChain(depth: Int) -> [String] {
		var types = ["public protocol Place {}", type("Hub", attribute: "@Instantiable(generateDependencyTree: true)", [("@Instantiated", "feature0", "Feature0")])]
		for feature in 0..<depth {
			let property = feature + 1 < depth ? ("@Instantiated", "feature\(feature + 1)", "Feature\(feature + 1)") : ("@Instantiated", "place", "any Place")
			types.append(type("Feature\(feature)", [property]))
		}
		return types
	}

	/// A chain of `depth` features that each have a generated mock and instantiate the next, so each mock's tree is the
	/// mocked types beneath it.
	private static func mockOfMock(depth: Int) -> [String] {
		(0..<depth).map { feature in
			type("Feature\(feature)", attribute: "@Instantiable(generateMock: true)", feature + 1 < depth ? [("@Instantiated", "feature\(feature + 1)", "Feature\(feature + 1)")] : [])
		}
	}

	/// A root, with a mock, that holds a `SendableInstantiator` of the first of `depth` `Sendable` features, each building
	/// the next by value. Each feature is built in a `@Sendable` function, which reads its override as its field of its
	/// parent's, so the path to a feature's override is as deep as the feature, which the walk that makes the path
	/// (`NodeRecords.mockOverridesOfChildren(of:in:slots:)`), and the comparison, hashing and spelling of `ValuePath`,
	/// must each take in a loop.
	private static func chainBeneathSendableBuilder(depth: Int) -> [String] {
		var types = [type("Root", attribute: "@Instantiable(generateMock: true)", [("@Instantiated", "feature0Builder", "SendableInstantiator<Feature0>")])]
		for feature in 0..<depth {
			let following = feature + 1 < depth ? [("@Instantiated", "feature\(feature + 1)", "Feature\(feature + 1)")] : []
			types.append(type("Feature\(feature)", conformances: "Instantiable, Sendable", following))
		}
		return types
	}

	/// A feature, with a mock, and the service it instantiates, both declared in the innermost of `depth` enums, each
	/// declared in an extension of the one before it, so each spelling of either type, the type of the service's override
	/// among them (`NodeRecords.mockOverrideType(of:usesHandWrittenMock:isConfigured:isSendable:instantiable:)`), names
	/// every enum, and `TypeDescription.asSource` recurses once for each.
	private static func nestedTypes(depth: Int) -> [String] {
		var types = ["public enum Level0 {}"]
		for level in 1..<depth {
			types.append("""
			extension \(enclosingLevels(level)) {
			    public enum Level\(level) {}
			}
			""")
		}
		let enclosingTypes = enclosingLevels(depth)
		let feature = type("Feature", attribute: "@Instantiable(generateMock: true)", [("@Instantiated", "service", "Service")])
		let service = type("Service", [])
		for declaration in [feature, service] {
			types.append("""
			extension \(enclosingTypes) {
			\(declaration)
			}
			""")
		}
		return types
	}

	/// The first `count` enums of `nestedTypes(depth:)`, each qualified by the one before it.
	private static func enclosingLevels(_ count: Int) -> String {
		(0..<count).map { "Level\($0)" }.joined(separator: ".")
	}

	/// A root that instantiates a seam, which builds `A`, which builds `X`, which forwards `count` and builds the first of
	/// `depth` types: each builds the next and builds the one before it again, the first builds `A` again, and each reads
	/// `count` only if available, so `count` is a parameter of `depth` cycles nested one inside the next. The last builds
	/// `D`, which forwards `count` and builds the last again.
	private static func cyclesNestedInSeam(depth: Int) -> [String] {
		func instantiator(_ name: String) -> (macro: String, label: String, type: String) {
			("@Instantiated", "\(name.prefix(1).lowercased())\(name.dropFirst())Builder", "Instantiator<\(name)>")
		}
		let count = (macro: "@Received(onlyIfAvailable: true)", label: "count", type: "Int?")
		var types = [
			type("A", [instantiator("X")]),
			type("X", [("@Forwarded", "count", "Int"), instantiator("B1")]),
		]
		for level in 1...depth {
			let following = level < depth ? instantiator("B\(level + 1)") : instantiator("D")
			let again = level == 1 ? instantiator("A") : instantiator("B\(level - 1)")
			types.append(type("B\(level)", [count, following, again]))
		}
		types.append(type("D", [("@Forwarded", "count", "Int"), instantiator("B\(depth)")]))
		types.append(type("Hub", attribute: "@Instantiable(generateDependencyTree: true)", [instantiator("A")]))
		types.append(type("Root", attribute: "@Instantiable(isRoot: true)", [("@Instantiated", "hub", "Hub")]))
		return types
	}

	/// A seam above a loop of `depth` steps that each hold an `Instantiator` of the next. The seam's `Shelf` enters the loop at
	/// the first step and at the last, and the step before the last builds that one lazily and holds an engine only the seam's
	/// caller can build. So `Shelf` hands the last step a level it makes itself, with a level in it for each step on the way.
	private static func loopEnteredAtTwoTypes(depth: Int) -> [String] {
		let last = depth - 1
		var types = ["public protocol Engine {}"]
		for step in 0..<depth {
			let next = (step + 1) % depth
			types.append(type("Step\(step)", step == last - 1
					? [("@Instantiated", "step\(next)", "LazilyInstantiated<Step\(next)>"), ("@Instantiated", "engine", "any Engine")]
					: [("@Instantiated", "step\(next)Builder", "Instantiator<Step\(next)>")]))
		}
		types.append(type("Shelf", [("@Instantiated", "step0Builder", "Instantiator<Step0>"), ("@Instantiated", "step\(last)Builder", "Instantiator<Step\(last)>")]))
		types.append(type("Library", attribute: "@Instantiable(generateDependencyTree: true)", [("@Instantiated", "shelf", "LazilyInstantiated<Shelf>")]))
		return types
	}
}
