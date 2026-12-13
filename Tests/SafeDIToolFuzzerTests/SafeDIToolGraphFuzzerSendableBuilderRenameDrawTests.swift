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

/// The base corpus's draw of an only-if-available rename read in a `@Sendable` builder whose body declares the renamed
/// label after the reader (`addingRenameInSendableBuilderDeclaringItsLabelLater`), judged by default: the corpora draw it
/// only where read-review finds are drawn, so these tests switch the draw on. The tool accepts the first ten graphs of the
/// draw it reaches, and writes each one's `SendRenameRoot` file as 2.4.5 writes it; seed 64's compiles.
struct SafeDIToolGraphFuzzerSendableBuilderRenameDrawTests {
	@Test
	func baseCorpus_drawsRenameInSendableBuilderDeclaringItsLabelLater_inPinnedNumberOfGraphs() {
		// The draw is deterministic, so a change in its share is a reviewed diff.
		var drawn = 0
		var builtLazily = 0
		var sessionAfterStore = 0
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount) {
			let source = Self.source(forSeed: seed)
			guard Self.drawsSendableBuilderRename(source, seed: seed) else { continue }
			drawn += 1
			if Self.buildsSessionLazily(source, seed: seed) {
				builtLazily += 1
			}
			if Self.declaresSessionAfterStore(source, seed: seed) {
				sessionAfterStore += 1
			}
		}
		#expect(drawn == 258)
		#expect(builtLazily == 127)
		#expect(sessionAfterStore == 128)
	}

	@Test
	func generate_acceptsTheFirstTenGraphsOfTheDraw_whenSendableBuilderDeclaresRenamedLabelAfterReader() async throws {
		// The tool generates each of the first ten graphs of the draw that it accepts, which the test below judges. A graph
		// whose other types the tool rejects is not this draw's to judge; a refusal of `SendRenameRoot` ("cannot yet
		// generate") fails the test.
		var accepted = [UInt64]()
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount) where accepted.count < Self.acceptedGraphFloor {
			guard Self.drawsSendableBuilderRename(Self.source(forSeed: seed), seed: seed), try await Self.generatedFiles(forSeed: seed, compiling: false) != nil else { continue }
			accepted.append(seed)
		}
		#expect(accepted.count == Self.acceptedGraphFloor)
		#expect(accepted == DrawnGraph.firstAccepted.map(\.seed))
	}

	@Test(arguments: DrawnGraph.firstAccepted)
	func generate_writesTheRootAs245Does_whenSendableBuilderDeclaresRenamedLabelAfterReader(graph: DrawnGraph) async throws {
		// `SendRenameRoot`'s file is the one 2.4.5 writes, so it builds 2.4.5's values: the root's cache reads the root's
		// store, and the session's, in its `@Sendable` function, `nil`. Not compiled, so the run stays short; seed 64
		// below compiles.
		let source = Self.source(forSeed: graph.seed)
		#expect(Self.buildsSessionLazily(source, seed: graph.seed) == graph.buildsSessionLazily)
		#expect(Self.declaresSessionAfterStore(source, seed: graph.seed) == graph.declaresSessionAfterStore)
		let files = try await Self.generatedFiles(forSeed: graph.seed, compiling: false)
		#expect(files?[graph.rootFileName] == generatedFileHeader + """
		extension S\(graph.seed)_SendRenameRoot {
		    public convenience init() {
		        let sendRenameStore = S\(graph.seed)_SendRenameStore(sendRenameCache: nil)
		        func __safeDI_sendRenameCache() -> S\(graph.seed)_SendRenameCache {
		            let sendRenameStoreIfAny: S\(graph.seed)_SendRenameStore? = sendRenameStore // Declared as S\(graph.seed)_SendRenameCache.sendRenameStoreIfAny
		            return S\(graph.seed)_SendRenameCache(sendRenameStoreIfAny: sendRenameStoreIfAny)
		        }
		        let sendRenameCache: S\(graph.seed)_SendRenameCache = __safeDI_sendRenameCache()
		        @Sendable nonisolated func __safeDI_sendRenameCache_() -> S\(graph.seed)_SendRenameCache {
		            let sendRenameStoreIfAny: S\(graph.seed)_SendRenameStore? = nil // Declared as S\(graph.seed)_SendRenameCache.sendRenameStoreIfAny
		            return S\(graph.seed)_SendRenameCache(sendRenameStoreIfAny: sendRenameStoreIfAny)
		        }
		        @Sendable nonisolated func __safeDI_\(graph.sessionLabel)() -> S\(graph.seed)_SendRenameSession {
		            let sendRenameCache: S\(graph.seed)_SendRenameCache = __safeDI_sendRenameCache_()
		            let sendRenameStore = S\(graph.seed)_SendRenameStore(sendRenameCache: sendRenameCache)
		            return S\(graph.seed)_SendRenameSession(sendRenameStore: sendRenameStore, sendRenameCache: sendRenameCache)
		        }
		        let \(graph.sessionLabel) = \(graph.sessionWrapper)<S\(graph.seed)_SendRenameSession>(__safeDI_\(graph.sessionLabel))
		        self.init(\(graph.initializerArguments))
		    }
		}
		""")
	}

	@Test
	func generate_compilesTheRootAs245WritesIt_whenSeed64DrawsSendableBuilderRename() async throws {
		// Seed 64, the first graph of the draw the tool accepts, refused as "production root tree (kind notLaidOut)" where
		// the type key's look-up read the root's store in the session's `@Sendable` function. Its code compiles and is
		// 2.4.5's.
		let files = try await Self.generatedFiles(forSeed: 64, compiling: true)
		#expect(files?["F014+SafeDI.swift"] == generatedFileHeader + """
		extension S64_SendRenameRoot {
		    public convenience init() {
		        let sendRenameStore = S64_SendRenameStore(sendRenameCache: nil)
		        func __safeDI_sendRenameCache() -> S64_SendRenameCache {
		            let sendRenameStoreIfAny: S64_SendRenameStore? = sendRenameStore // Declared as S64_SendRenameCache.sendRenameStoreIfAny
		            return S64_SendRenameCache(sendRenameStoreIfAny: sendRenameStoreIfAny)
		        }
		        let sendRenameCache: S64_SendRenameCache = __safeDI_sendRenameCache()
		        @Sendable nonisolated func __safeDI_sendRenameCache_() -> S64_SendRenameCache {
		            let sendRenameStoreIfAny: S64_SendRenameStore? = nil // Declared as S64_SendRenameCache.sendRenameStoreIfAny
		            return S64_SendRenameCache(sendRenameStoreIfAny: sendRenameStoreIfAny)
		        }
		        @Sendable nonisolated func __safeDI_sendRenameSessionBuilder() -> S64_SendRenameSession {
		            let sendRenameCache: S64_SendRenameCache = __safeDI_sendRenameCache_()
		            let sendRenameStore = S64_SendRenameStore(sendRenameCache: sendRenameCache)
		            return S64_SendRenameSession(sendRenameStore: sendRenameStore, sendRenameCache: sendRenameCache)
		        }
		        let sendRenameSessionBuilder = SendableInstantiator<S64_SendRenameSession>(__safeDI_sendRenameSessionBuilder)
		        self.init(sendRenameCache: sendRenameCache, sendRenameSessionBuilder: sendRenameSessionBuilder, sendRenameStore: sendRenameStore)
		    }
		}
		""")
	}

	// MARK: Private

	/// The number of the draw's graphs the tool accepts that the tests judge.
	private static let acceptedGraphFloor = 10

	/// One graph of the draw the tool accepts: its seed, the file the tool writes `SendRenameRoot` to, and the two choices
	/// the draw makes.
	struct DrawnGraph: Sendable, CustomTestStringConvertible {
		let seed: UInt64
		let rootFileName: String
		let buildsSessionLazily: Bool
		let declaresSessionAfterStore: Bool

		/// The first ten graphs of the draw the tool accepts, in seed order.
		static let firstAccepted = [
			DrawnGraph(seed: 64, rootFileName: "F014+SafeDI.swift", buildsSessionLazily: false, declaresSessionAfterStore: false),
			DrawnGraph(seed: 99, rootFileName: "F019+SafeDI.swift", buildsSessionLazily: false, declaresSessionAfterStore: true),
			DrawnGraph(seed: 121, rootFileName: "F027+SafeDI.swift", buildsSessionLazily: false, declaresSessionAfterStore: false),
			DrawnGraph(seed: 187, rootFileName: "F015+SafeDI.swift", buildsSessionLazily: true, declaresSessionAfterStore: true),
			DrawnGraph(seed: 204, rootFileName: "F017+SafeDI.swift", buildsSessionLazily: true, declaresSessionAfterStore: true),
			DrawnGraph(seed: 206, rootFileName: "F018+SafeDI.swift", buildsSessionLazily: true, declaresSessionAfterStore: false),
			DrawnGraph(seed: 212, rootFileName: "F019+SafeDI.swift", buildsSessionLazily: true, declaresSessionAfterStore: false),
			DrawnGraph(seed: 219, rootFileName: "F015+SafeDI.swift", buildsSessionLazily: false, declaresSessionAfterStore: false),
			DrawnGraph(seed: 277, rootFileName: "F033+SafeDI.swift", buildsSessionLazily: true, declaresSessionAfterStore: false),
			DrawnGraph(seed: 304, rootFileName: "F026+SafeDI.swift", buildsSessionLazily: false, declaresSessionAfterStore: true),
		]

		var sessionLabel: String {
			buildsSessionLazily ? "sendRenameSession" : "sendRenameSessionBuilder"
		}

		var sessionWrapper: String {
			buildsSessionLazily ? "SendableLazilyInstantiated" : "SendableInstantiator"
		}

		/// The root's initializer's arguments, in the order the root declares its properties.
		var initializerArguments: String {
			declaresSessionAfterStore
				? "sendRenameCache: sendRenameCache, sendRenameStore: sendRenameStore, \(sessionLabel): \(sessionLabel)"
				: "sendRenameCache: sendRenameCache, \(sessionLabel): \(sessionLabel), sendRenameStore: sendRenameStore"
		}

		var testDescription: String {
			"seed \(seed)"
		}
	}

	private static func source(forSeed seed: UInt64) -> String {
		fixture(forSeed: seed).swiftFileContent.joined(separator: "\n")
	}

	private static func fixture(forSeed seed: UInt64) -> GraphFuzzerFixture {
		GraphFuzzerGenerator.$drawsReadReviewFinds.withValue(true) { GraphFuzzerGenerator.fixture(forSeed: seed, storingEveryParameter: true) }
	}

	/// Whether seed `seed`'s graph holds the draw: its root's line that declares its cache.
	private static func drawsSendableBuilderRename(_ source: String, seed: UInt64) -> Bool {
		declares("@Instantiated let sendRenameCache: S\(seed)_SendRenameCache", in: source)
	}

	/// Whether seed `seed`'s draw builds its session through a `SendableLazilyInstantiated`.
	private static func buildsSessionLazily(_ source: String, seed: UInt64) -> Bool {
		declares("@Instantiated let sendRenameSession: SendableLazilyInstantiated<S\(seed)_SendRenameSession>", in: source)
	}

	/// Whether a line of `source`, without its indentation, is `line`.
	private static func declares(_ line: String, in source: String) -> Bool {
		source.split(separator: "\n").first { $0.trimmingCharacters(in: .whitespaces) == line } != nil
	}

	/// Whether the root of seed `seed`'s draw declares its session after its store.
	private static func declaresSessionAfterStore(_ source: String, seed: UInt64) -> Bool {
		guard let initializer = source.range(of: "public init(sendRenameCache: S\(seed)_SendRenameCache, ") else { return false }
		return source[initializer.upperBound...].hasPrefix("sendRenameStore:")
	}

	/// The files the tool generates for seed `seed`'s graph, or `nil` where the tool rejects the graph. A refusal of the
	/// draw's root records an issue.
	private static func generatedFiles(forSeed seed: UInt64, compiling: Bool) async throws -> [String: String]? {
		var files = [String: String]()
		for (index, content) in fixture(forSeed: seed).swiftFileContent.enumerated() {
			files[String(format: "F%03d.swift", index)] = content
		}
		var filesToDelete = [URL]()
		defer { for file in filesToDelete {
			try? FileManager.default.removeItem(at: file)
		} }
		do {
			return try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: !compiling).generatedFiles
		} catch {
			let messages = "\(error)".split(separator: "\n").map { $0.components(separatedBy: ": error: ").last ?? String($0) }
			#expect(messages.filter { $0.hasPrefix("SafeDI cannot yet generate code for `S\(seed)_SendRenameRoot`") } == [], "seed \(seed)")
			return nil
		}
	}
}
