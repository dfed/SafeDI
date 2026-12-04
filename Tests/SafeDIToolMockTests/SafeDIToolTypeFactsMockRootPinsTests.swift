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

/// The mock root's pins as the per-type facts make them from the graph (`TypeFactsMockRootPins`): each variant of a mock's
/// world passes `nil` to the receives only if available a required receive of their label pins, and every place of the
/// tree passes `nil` to exactly its variant's (check 40).
struct SafeDIToolTypeFactsMockRootPinsTests: ~Copyable {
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
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mockRootPins_pinReceiveWhereverItsTypeIsBuilt_whenRequiredReceiveBeneathItsTypePinsIt() async throws {
		// `Child`'s required `token: Instantiator<Token>` pins the declaration `Leaf` reads to a form `Leaf`'s `token: Token?`
		// cannot read, wherever `Leaf` is built.
		let report = try await mockReport(of: [
			"""
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(leaf: Leaf) {
			        self.leaf = leaf
			    }

			    @Instantiated let leaf: Leaf
			}
			""",
			"""
			@Instantiable
			public final class Leaf: Instantiable {
			    public init(token: Token?, child: Child) {
			        self.token = token
			        self.child = child
			    }

			    @Received(onlyIfAvailable: true) let token: Token?
			    @Instantiated let child: Child
			}
			""",
			"""
			@Instantiable
			public final class Child: Instantiable {
			    public init(token: Instantiator<Token>) {
			        self.token = token
			    }

			    @Received let token: Instantiator<Token>
			}
			""",
			"""
			@Instantiable
			public final class Token: Instantiable {
			    public init() {}
			}
			""",
		])

		#expect(passedNilByPlace(in: report) == ["Leaf as leaf: Leaf": ["token: Token?"]], "\(report.world)")
		expectPlacesPassNilAsTheirPathsPin(in: report)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mockRootPins_pinReceiveBeneathRequiredReceive_whenMockedTypeRequiresLabelInAnotherForm() async throws {
		// `Root`'s own required `token: Instantiator<Token>` pins the places beneath it, and only those.
		let report = try await mockReport(of: [
			"""
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(token: Instantiator<Token>, leaf: Leaf) {
			        self.token = token
			        self.leaf = leaf
			    }

			    @Received let token: Instantiator<Token>
			    @Instantiated let leaf: Leaf
			}
			""",
			"""
			@Instantiable
			public final class Leaf: Instantiable {
			    public init(token: Token?) {
			        self.token = token
			    }

			    @Received(onlyIfAvailable: true) let token: Token?
			}
			""",
			"""
			@Instantiable
			public final class Token: Instantiable {
			    public init() {}
			}
			""",
		])

		#expect(passedNilByPlace(in: report) == ["Leaf as leaf: Leaf": ["token: Token?"]], "\(report.world)")
		expectPlacesPassNilAsTheirPathsPin(in: report)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mockRootPins_pinOnlyThePlaceBeneathMockedTypesRequiredReceive_whenPromotedDependencyIsAlsoBuiltBeneathMockedType() async throws {
		// `source: Source` is promoted, so production builds it above `Root`, where `Root`'s required
		// `token: Instantiator<Token>` pins nothing; `Holder` builds it again beneath `Root`, where it pins the `Leaf` there.
		// One node, two variants, as the walk tells the two places apart.
		let report = try await mockReport(of: [
			"""
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(token: Instantiator<Token>, source: Source, holder: Holder) {
			        self.token = token
			        self.source = source
			        self.holder = holder
			    }

			    @Received let token: Instantiator<Token>
			    @Received let source: Source
			    @Instantiated let holder: Holder
			}
			""",
			"""
			@Instantiable
			public final class Holder: Instantiable {
			    public init(source: Source) {
			        self.source = source
			    }

			    @Instantiated let source: Source
			}
			""",
			"""
			@Instantiable
			public final class Source: Instantiable {
			    public init(leaf: Leaf) {
			        self.leaf = leaf
			    }

			    @Instantiated let leaf: Leaf
			}
			""",
			"""
			@Instantiable
			public final class Leaf: Instantiable {
			    public init(token: Token?) {
			        self.token = token
			    }

			    @Received(onlyIfAvailable: true) let token: Token?
			}
			""",
			"""
			@Instantiable
			public final class Token: Instantiable {
			    public init() {}
			}
			""",
		])

		let leafPlaces = report.places.indices.filter { report.places[$0].declaration == "Leaf as leaf: Leaf" }
		#expect(leafPlaces.map { report.places[$0].receivesPassedNil }.sorted { $0.count < $1.count } == [[], ["token: Token?"]], "\(report.world)")
		let leafNode = try #require(leafPlaces.first.flatMap { report.places[$0].node })
		#expect(report.variantNodes.filter { $0 == leafNode }.count == 1, "\(report.world)")
		#expect(leafPlaces.map { report.places[$0].pinsPassNil }.sorted { $0.count < $1.count } == [[], ["token: Token?"]], "\(report.world)")
		expectPlacesPassNilAsTheirPathsPin(in: report)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func outcomes_takePinnedReadAsParameter_whenOnlyOneCallerOfSharedVariantIsBeneathMockedTypesRequiredReceive() async throws {
		// `Source` is built twice: promoted above `Root`, where its `Leaf` reads the mock's `token: Token?`, and beneath
		// `Root`'s `Holder`, where `Root`'s required `token: Instantiator<Token>` pins it to `nil`. One variant, as the pin
		// keys none: the root's call of `Holder` is pinned, so `Holder`'s read is `nil`, and `Source`'s two calls pass `nil`
		// and the mock's value, which one parameter carries.
		let report = try await mockReport(of: [
			"""
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(token: Instantiator<Token>, source: Source, holder: Holder) {
			        self.token = token
			        self.source = source
			        self.holder = holder
			    }

			    @Received let token: Instantiator<Token>
			    @Received let source: Source
			    @Instantiated let holder: Holder
			}
			""",
			"""
			@Instantiable
			public final class Holder: Instantiable {
			    public init(source: Source) {
			        self.source = source
			    }

			    @Instantiated let source: Source
			}
			""",
			"""
			@Instantiable
			public final class Source: Instantiable {
			    public init(leaf: Leaf) {
			        self.leaf = leaf
			    }

			    @Instantiated let leaf: Leaf
			}
			""",
			"""
			@Instantiable
			public final class Leaf: Instantiable {
			    public init(token: Token?) {
			        self.token = token
			    }

			    @Received(onlyIfAvailable: true) let token: Token?
			}
			""",
			"""
			@Instantiable
			public final class Token: Instantiable {
			    public init() {}
			}
			""",
		])

		#expect(pinsByDeclaration(in: report, of: ["Holder as holder: Holder", "Source as source: Source", "Leaf as leaf: Leaf"]) == [
			"Holder as holder: Holder": [#"["parameter", "none answered nil", "none answered nil", "keysVariant"]"#],
			"Source as source: Source": [#"["parameter", "none answered mock root+nil", "none answered mock root+nil", "keysVariant"]"#],
			"Leaf as leaf: Leaf": [#"["parameter", "none answered mock root+nil", "none answered mock root+nil", "keysVariant"]"#],
		], "\(report.world)")
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mockRootPins_matchTheWalk_whenRequiredReceiveOnLazyCycleIsAboveTheReceiveOnlyOnTheSecondLap() async throws {
		// `B`'s required `token: Instantiator<Token>` is above `Leaf` only on the lap the closing `aBuilder` opens, where no
		// place is built: the tree builds the first lap's `Leaf`, which nothing pins.
		let report = try await mockReport(of: [
			"""
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(aBuilder: Instantiator<A>) {
			        self.aBuilder = aBuilder
			    }

			    @Instantiated let aBuilder: Instantiator<A>
			}
			""",
			"""
			@Instantiable
			public final class A: Instantiable {
			    public init(leaf: Leaf, b: B) {
			        self.leaf = leaf
			        self.b = b
			    }

			    @Instantiated let leaf: Leaf
			    @Instantiated let b: B
			}
			""",
			"""
			@Instantiable
			public final class B: Instantiable {
			    public init(token: Instantiator<Token>, aBuilder: Instantiator<A>) {
			        self.token = token
			        self.aBuilder = aBuilder
			    }

			    @Received let token: Instantiator<Token>
			    @Instantiated let aBuilder: Instantiator<A>
			}
			""",
			"""
			@Instantiable
			public final class Leaf: Instantiable {
			    public init(token: Token?) {
			        self.token = token
			    }

			    @Received(onlyIfAvailable: true) let token: Token?
			}
			""",
			"""
			@Instantiable
			public final class Token: Instantiable {
			    public init() {}
			}
			""",
		])

		#expect(report.places.filter { $0.declaration == "Leaf as leaf: Leaf" }.map(\.receivesPassedNil) == [[]], "\(report.world)")
		expectPlacesPassNilAsTheirPathsPin(in: report)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mockRootPins_layOutTheRingFromNodeRecords_whenRequiredReceiveOnLazyCycleIsAboveTheReceiveOnlyOnTheSecondLap() async throws {
		// The ring's `token: Token?` override is named apart from `B`'s `token: Instantiator<Token>` (`token_Token`). The pin
		// keys no variant, so the ring's laps share the reader's variant. `B`'s call of `A` closes the ring on the member
		// the root enters it at, whose one function every lap calls, so `B`'s required receive pins nothing beneath it:
		// lap two's `Leaf` reads lap one's override, as the walk and production read the one declaration above both, and
		// the node records lay the mock out. `SafeDIToolNodeRecordsMockOnlyIfAvailableApartTests` compares lap two's values.
		let fixture = Self.secondLapRingFixture
		let (_, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}

		#expect(reports.filter(\.isMockRoot).map(\.refusal) == [nil])
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mockRootPins_layOutFromNodeRecords_whenRequiredReceiveBelowMockRootPinsReadOfFunctionAnotherCallAnswers() async throws {
		// `Holder`, built beneath `Root`, requires `token: Instantiator<Token>`, which pins `Leaf`'s `token: Token?` beneath
		// it to `nil`; `Source`, promoted above `Root`, builds `Leaf` reading the mock's `token`. The pin is at `Holder`'s
		// call of `Source`, below the root, so that call passes `nil` and the root's passes the override.
		let fixture = Self.pinBelowRootFixture
		let (output, reports) = try await Self.layingOutMockRoots(filesToDelete: &filesToDelete) { filesToDelete in
			try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: fixture, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete)
		}

		#expect(reports.filter(\.isMockRoot).map(\.refusal) == [nil], "\(reports.map(\.everyRefusal))")
		#expect(output.mockFiles["Root+SafeDIMock.swift"] == generatedFileHeader + """
		#if DEBUG
		extension Root {
		    /// Overrides for the mock dependency tree.
		    struct SafeDIOverrides {
		        init(
		            token: (() -> Token)? = nil,
		            holder: Holder.SafeDIMockConfiguration = .init(),
		            source: Source.SafeDIMockConfiguration = .init(),
		            token_Token: Token? = nil
		        ) {
		            __safeDI_storage = __safeDI_Storage(
		                token: token,
		                holder: holder,
		                source: source
		            )
		            self.token_Token = token_Token
		        }

		        var token: (() -> Token)? { __safeDI_storage.token }
		        var holder: Holder.SafeDIMockConfiguration { __safeDI_storage.holder }
		        var source: Source.SafeDIMockConfiguration { __safeDI_storage.source }
		        let token_Token: Token?

		        private let __safeDI_storage: __safeDI_Storage

		        private final class __safeDI_Storage {
		            init(
		                token: (() -> Token)?,
		                holder: Holder.SafeDIMockConfiguration,
		                source: Source.SafeDIMockConfiguration
		            ) {
		                self.token = token
		                self.holder = holder
		                self.source = source
		            }

		            let token: (() -> Token)?
		            let holder: Holder.SafeDIMockConfiguration
		            let source: Source.SafeDIMockConfiguration
		        }
		    }

		    static func mock(
		        safeDIOverrides: SafeDIOverrides = .init()
		    ) -> Root {
		        let token_Token: Token? = safeDIOverrides.token_Token
		        func __safeDI_token() -> Token {
		            if let safeDIBuilder = safeDIOverrides.token { safeDIBuilder() } else { Token() }
		        }
		        let token = Instantiator<Token>(__safeDI_token)
		        func __safeDI_source(token_Token: Token?, safeDIOverrides: Source.SafeDIMockConfiguration) -> Source {
		            let leaf = if let safeDIBuilder = safeDIOverrides.leaf { safeDIBuilder(token_Token) } else { Leaf(token: token_Token) }
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(leaf) } else { Source(leaf: leaf) }
		        }
		        func __safeDI_holder(safeDIOverrides: Holder.SafeDIMockConfiguration) -> Holder {
		            let token_Token: Token? = nil
		            let source: Source = __safeDI_source(token_Token: token_Token, safeDIOverrides: safeDIOverrides.source)
		            return if let safeDIBuilder = safeDIOverrides.safeDIBuilder { safeDIBuilder(token, source) } else { Holder(token: token, source: source) }
		        }
		        let holder: Holder = __safeDI_holder(safeDIOverrides: safeDIOverrides.holder)
		        let source: Source = __safeDI_source(token_Token: token_Token, safeDIOverrides: safeDIOverrides.source)
		        return Root(source: source, holder: holder)
		    }
		}
		#endif
		""", "Unexpected output \(output.mockFiles["Root+SafeDIMock.swift"] ?? "")")
	}

	@Test(arguments: [false, true])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mockRootPins_pinEveryLabel_whenTwentyRequiredReceivesPinTwentyLabels(reversed: Bool) async throws {
		// Twenty labels, each pinned by the mocked type's own required receive, declared in one order and its reverse: the
		// pins are a set, whichever order the labels are interned in.
		let labels = (0..<20).map { "token\($0)" }
		let declaredLabels = reversed ? labels.reversed() : labels
		let root = """
		@Instantiable(generateMock: true)
		public final class Root: Instantiable {
		    public init(\(declaredLabels.map { "\($0): Instantiator<Token>" }.joined(separator: ", ")), leaf: Leaf) {
		\(declaredLabels.map { "        self.\($0) = \($0)" }.joined(separator: "\n"))
		        self.leaf = leaf
		    }

		\(declaredLabels.map { "    @Received let \($0): Instantiator<Token>" }.joined(separator: "\n"))
		    @Instantiated let leaf: Leaf
		}
		"""
		let leaf = """
		@Instantiable
		public final class Leaf: Instantiable {
		    public init(\(declaredLabels.map { "\($0): Token?" }.joined(separator: ", "))) {
		\(declaredLabels.map { "        self.\($0) = \($0)" }.joined(separator: "\n"))
		    }

		\(declaredLabels.map { "    @Received(onlyIfAvailable: true) let \($0): Token?" }.joined(separator: "\n"))
		}
		"""
		let token = """
		@Instantiable
		public final class Token: Instantiable {
		    public init() {}
		}
		"""
		let report = try await mockReport(of: [root, leaf, token], skipCompileVerification: true)

		#expect(passedNilByPlace(in: report) == ["Leaf as leaf: Leaf": labels.map { "\($0): Token?" }.sorted()], "\(report.world)")
		expectPlacesPassNilAsTheirPathsPin(in: report)
	}

	@Test(arguments: [2, 4, 8])
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func mockRootPins_keepOneVariantOfTheReader_whenEachOfKLayersPinsItsLabelOnOneSide(layerCount: Int) async throws {
		// The growth row of the pins: layer i's left parent requires `token<i>` by value, which pins the reader's
		// `token<i>: Instantiator<Token<i>>?` beneath it to `nil`, and its right parent pins nothing, so the reader is
		// reached under every subset of pinned labels. A pinned read and an unpinned one are `nil` and the value in the one
		// optional form, which a parameter carries, so the reader keeps one variant (the lead's ruling of 2026-11-28):
		// variants that followed the subsets would grow as 2^k.
		var types = [seamFixtureType(named: "Root", isFinalClass: true, declarations: ["@Instantiated let leaf: Leaf", "@Instantiated let left0: Left0", "@Instantiated let right0: Right0"])
			.replacingOccurrences(of: "@Instantiable\n", with: "@Instantiable(generateMock: true)\n")]
		// The leaf's two children make the mock promote both forms of every label.
		types.append(seamFixtureType(named: "Leaf", isFinalClass: true, declarations: ["@Instantiated let first: First", "@Instantiated let second: Second"]))
		types.append(seamFixtureType(named: "First", isFinalClass: true, declarations: (0..<layerCount).map { "@Received let token\($0): Token\($0)" }))
		types.append(seamFixtureType(named: "Second", isFinalClass: true, declarations: (0..<layerCount).map { "@Received let token\($0): Instantiator<Token\($0)>" }))
		types.append(seamFixtureType(named: "Reader", isFinalClass: true, declarations: (0..<layerCount).map { "@Received(onlyIfAvailable: true) let token\($0): Instantiator<Token\($0)>?" }))
		for layer in 0..<layerCount {
			let next = layer == layerCount - 1
				? ["@Instantiated let reader: Reader"]
				: ["@Instantiated let left\(layer + 1): Left\(layer + 1)", "@Instantiated let right\(layer + 1): Right\(layer + 1)"]
			types.append(seamFixtureType(named: "Token\(layer)", isFinalClass: true, declarations: []))
			types.append(seamFixtureType(named: "Left\(layer)", isFinalClass: true, declarations: ["@Received let token\(layer): Token\(layer)"] + next))
			types.append(seamFixtureType(named: "Right\(layer)", isFinalClass: true, declarations: next))
		}
		let report = try await mockReport(of: types, skipCompileVerification: true)

		let readerNodes = report.nodes.indices.filter { report.nodes[$0].description.hasPrefix("Reader") }
		let readerVariantCounts = readerNodes.map { report.variantCountsByNode[$0] }
		let readerPlaces = report.places.count { $0.declaration == "Reader as reader: Reader" }
		#expect(readerPlaces == 1 << layerCount, "\(layerCount) layers")
		#expect(readerVariantCounts == [1], "\(layerCount) layers: reader variants \(readerVariantCounts), all variants \(report.variantNodes.count), places \(report.places.count)")
		#expect(report.formDebts.isEmpty, "\(report.world)")
		expectPlacesPassNilAsTheirPathsPin(in: report)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func formDebts_countOneWorldSplitOnWrapperKind_whenReaderIsHandedValueUnderOneParentAndLazyWrapperUnderTheOther() async throws {
		// The form debt no parameter carries: `Reader` reads `token` only if available, and is handed the value under `First`
		// and the instance of a lazy wrapper under `Second`, which one optional parameter cannot be, so its variants split
		// on the wrapper kind. Of the module's worlds, the root's holds that debt, and none holds a debt of type.
		let (stream, continuation) = AsyncStream.makeStream(of: TypeFactsReport.self)
		_ = try await ConstructionMemoOracle.$observer.withValue(TaskLocalFunction { _, _, report in continuation.yield(report) }) {
			try await executeSafeDIToolTest(
				swiftFileContent: [
					seamFixtureType(named: "Root", isRoot: true, isFinalClass: true, declarations: ["@Instantiated let first: First", "@Instantiated let second: Second"]),
					seamFixtureType(named: "First", isFinalClass: true, declarations: ["@Instantiated let token: Token", "@Instantiated let reader: Reader"]),
					seamFixtureType(named: "Second", isFinalClass: true, declarations: ["@Instantiated let token: LazilyInstantiated<Token>", "@Instantiated let reader: Reader"]),
					seamFixtureType(named: "Reader", isFinalClass: true, declarations: ["@Received(onlyIfAvailable: true) let token: Token?"]),
					seamFixtureType(named: "Token", isFinalClass: true, declarations: []),
				],
				buildSwiftOutputDirectory: true,
				filesToDelete: &filesToDelete,
			)
		}
		continuation.finish()
		// A root laid out from its node records is reported from its records, and again from a tree built beside them
		// where one is: each world counts once.
		var reportByWorld = [String: TypeFactsReport]()
		for await report in stream {
			reportByWorld["\(report.root) \(report.forMockGeneration)"] = report
		}
		var worldsByDebt = [String: Int]()
		for report in reportByWorld.values {
			for debt in report.formDebts {
				worldsByDebt[debt, default: 0] += 1
			}
		}
		#expect(!reportByWorld.isEmpty)
		#expect(worldsByDebt == ["wrapperKind": 1], "\(reportByWorld.count) worlds")
	}

	// MARK: Private

	private var filesToDelete: [URL]

	/// Runs `body` with mock roots laid out from their worlds' node records, and returns what it returns with the report of
	/// each root.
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

	private static let pinBelowRootFixture: [String: String] = [
		"Root.swift": """
		@Instantiable(generateMock: true)
		public final class Root: Instantiable {
		    public init(source: Source, holder: Holder) {
		        self.source = source
		        self.holder = holder
		    }

		    @Received let source: Source
		    @Instantiated let holder: Holder
		}
		""",
		"Holder.swift": """
		@Instantiable
		public final class Holder: Instantiable {
		    public init(token: Instantiator<Token>, source: Source) {
		        self.token = token
		        self.source = source
		    }

		    @Received let token: Instantiator<Token>
		    @Instantiated let source: Source
		}
		""",
		"Source.swift": """
		@Instantiable
		public final class Source: Instantiable {
		    public init(leaf: Leaf) {
		        self.leaf = leaf
		    }

		    @Instantiated let leaf: Leaf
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

	private static let secondLapRingFixture: [String: String] = [
		"Root.swift": """
		@Instantiable(generateMock: true)
		public final class Root: Instantiable {
		    public init(aBuilder: Instantiator<A>) {
		        self.aBuilder = aBuilder
		    }

		    @Instantiated let aBuilder: Instantiator<A>
		}
		""",
		"A.swift": """
		@Instantiable
		public final class A: Instantiable {
		    public init(leaf: Leaf, b: B) {
		        self.leaf = leaf
		        self.b = b
		    }

		    @Instantiated let leaf: Leaf
		    @Instantiated let b: B
		}
		""",
		"B.swift": """
		@Instantiable
		public final class B: Instantiable {
		    public init(token: Instantiator<Token>, aBuilder: Instantiator<A>) {
		        self.token = token
		        self.aBuilder = aBuilder
		    }

		    @Received let token: Instantiator<Token>
		    @Instantiated let aBuilder: Instantiator<A>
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

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	mutating func callAnswer_handsNil_whenCallSeesLabelOnlyHiddenByChildBeingBuilt() async throws {
		// `Second`'s `Holder` builds `Badge`, whose `holder` read sees only the `Holder` being built, so its call hands `nil`;
		// `First`'s `Holder`, built through a builder, hands `Badge` the mock's `holder`.
		let report = try await mockReport(of: [
			"""
			@Instantiable(generateMock: true)
			public final class Root: Instantiable {
			    public init(first: First, second: Second) {
			        self.first = first
			        self.second = second
			    }

			    @Instantiated let first: First
			    @Instantiated let second: Second
			}
			""",
			"""
			@Instantiable
			public final class First: Instantiable {
			    public init(holderBuilder: Instantiator<Holder>) {
			        self.holderBuilder = holderBuilder
			    }

			    @Instantiated let holderBuilder: Instantiator<Holder>
			}
			""",
			"""
			@Instantiable
			public final class Second: Instantiable {
			    public init(holder: Holder) {
			        self.holder = holder
			    }

			    @Instantiated let holder: Holder
			}
			""",
			"""
			@Instantiable
			public final class Holder: Instantiable {
			    public init(badgeBuilder: Instantiator<Badge>) {
			        self.badgeBuilder = badgeBuilder
			    }

			    @Instantiated let badgeBuilder: Instantiator<Badge>
			}
			""",
			"""
			@Instantiable
			public final class Badge: Instantiable {
			    public init(holder: Holder?) {
			        self.holder = holder
			    }

			    @Received(onlyIfAvailable: true) let holder: Holder?
			}
			""",
		])
		#expect(pinsByDeclaration(in: report, of: ["Holder as holder: Holder", "Badge as badgeBuilder: Instantiator<Badge>"]) == [
			"Holder as holder: Holder": [#"["none answered nil", "none answered nil", "keysVariant", "parameter"]"#],
			"Badge as badgeBuilder: Instantiator<Badge>": [#"["parameter", "none answered mock root+nil", "none answered mock root+nil", "keysVariant"]"#],
		], "\(report.world)")
	}

	/// The report of the last mock tree of `Root`.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private mutating func mockReport(of types: [String], skipCompileVerification: Bool = false) async throws -> TypeFactsReport {
		let (stream, continuation) = AsyncStream.makeStream(of: TypeFactsReport.self)
		_ = try await ConstructionMemoOracle.$observer.withValue(TaskLocalFunction { _, _, report in continuation.yield(report) }) {
			try await executeSafeDIToolTest(swiftFileContent: types, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: skipCompileVerification)
		}
		continuation.finish()
		var reports = [TypeFactsReport]()
		for await report in stream where report.root == "Root" && report.forMockGeneration {
			reports.append(report)
		}
		return try #require(reports.last)
	}

	/// The outcomes of each variant of each of `declarations`' nodes, with what the pins make of each read, as the world's
	/// projection spells them.
	private func pinsByDeclaration(in report: TypeFactsReport, of declarations: [String]) -> [String: [String]] {
		var pins = [String: [String]]()
		for declaration in declarations {
			guard let node = report.places.first(where: { $0.declaration == declaration })?.node else { continue }
			pins[declaration] = report.variantNodes.indices.filter { report.variantNodes[$0] == node }.map { variant in
				let line = report.world.split(separator: "\n").first { $0.hasPrefix("v\(variant) ") } ?? ""
				let outcomes = line.range(of: " outcomes ").map { line[$0.upperBound...] } ?? ""
				return String(outcomes.prefix { $0 != "]" }) + "]"
			}
		}
		return pins
	}

	/// The receives the pins along each place's path pass `nil`, by the place's declaration, where they pin any.
	private func passedNilByPlace(in report: TypeFactsReport) -> [String: [String]] {
		var passedNil = [String: [String]]()
		for place in report.places where !place.closesCycle && !place.pinsPassNil.isEmpty {
			passedNil[place.declaration] = place.pinsPassNil
		}
		return passedNil
	}

	/// Check 40, as every tree runs it: each place passes `nil` to exactly what the pins along its path pin.
	private func expectPlacesPassNilAsTheirPathsPin(in report: TypeFactsReport) {
		let result = TypeFactsChecks.findings(of: report)
		#expect(result.comparedByCheck[40, default: 0] > 0, "\(report.world)")
		#expect(result.findingsByCheck[40] == nil, "\(result.findingsByCheck[40] ?? []): \(report.world)")
	}
}
