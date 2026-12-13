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

/// `GraphFuzzerSendableBuilderRenameDraw`'s pins and judges: the tool accepts the first ten seeds' graphs and writes each
/// one's `SendRenameRoot` file as 2.4.5 writes it, and seed 64's compiles.
struct SafeDIToolGraphFuzzerSendableBuilderRenameDrawTests {
	@Test
	func draw_choosesWrapperAndOrder_inPinnedNumberOfSeeds() {
		// The draw is deterministic, so a change in its share is a reviewed diff.
		let draws = (0..<Self.seedCount).map(GraphFuzzerSendableBuilderRenameDraw.draw(seed:))
		#expect(draws.count { $0.buildsSessionLazily } == 50)
		#expect(draws.count { $0.declaresSessionAfterStore } == 42)
	}

	@Test
	func generate_acceptsTheFirstTenSeeds_whenSendableBuilderDeclaresRenamedLabelAfterReader() async throws {
		// A refusal of `SendRenameRoot` ("cannot yet generate") records an issue; any rejection leaves the seed out.
		var accepted = [UInt64]()
		for seed in 0..<UInt64(Self.acceptedGraphFloor) {
			guard try await Self.generatedFiles(forSeed: seed, compiling: false) != nil else { continue }
			accepted.append(seed)
		}
		#expect(accepted.count == Self.acceptedGraphFloor)
		#expect(accepted == DrawnGraph.firstTen.map(\.seed))
	}

	@Test(arguments: DrawnGraph.firstTen)
	func generate_writesTheRootAs245Does_whenSendableBuilderDeclaresRenamedLabelAfterReader(graph: DrawnGraph) async throws {
		// `SendRenameRoot`'s file is the one 2.4.5 writes, so it builds 2.4.5's values: the root's cache reads the root's
		// store, and the session's, in its `@Sendable` function, `nil`. Not compiled, so the run stays short; seed 64
		// below compiles.
		let draw = GraphFuzzerSendableBuilderRenameDraw.draw(seed: graph.seed)
		#expect(DrawnGraph.Shape(draw) == graph.shape)
		let files = try await Self.generatedFiles(forSeed: graph.seed, compiling: false)
		switch graph.shape {
		case .instantiatorBetweenCacheAndStore:
			#expect(files?["SendRenameRoot+SafeDI.swift"] == generatedFileHeader + """
			extension SendRenameRoot {
			    public convenience init() {
			        let sendRenameStore = SendRenameStore(sendRenameCache: nil)
			        func __safeDI_sendRenameCache() -> SendRenameCache {
			            let sendRenameStoreIfAny: SendRenameStore? = sendRenameStore // Declared as SendRenameCache.sendRenameStoreIfAny
			            return SendRenameCache(sendRenameStoreIfAny: sendRenameStoreIfAny)
			        }
			        let sendRenameCache: SendRenameCache = __safeDI_sendRenameCache()
			        @Sendable nonisolated func __safeDI_sendRenameCache_() -> SendRenameCache {
			            let sendRenameStoreIfAny: SendRenameStore? = nil // Declared as SendRenameCache.sendRenameStoreIfAny
			            return SendRenameCache(sendRenameStoreIfAny: sendRenameStoreIfAny)
			        }
			        @Sendable nonisolated func __safeDI_sendRenameSessionBuilder() -> SendRenameSession {
			            let sendRenameCache: SendRenameCache = __safeDI_sendRenameCache_()
			            let sendRenameStore = SendRenameStore(sendRenameCache: sendRenameCache)
			            return SendRenameSession(sendRenameStore: sendRenameStore, sendRenameCache: sendRenameCache)
			        }
			        let sendRenameSessionBuilder = SendableInstantiator<SendRenameSession>(__safeDI_sendRenameSessionBuilder)
			        self.init(sendRenameCache: sendRenameCache, sendRenameSessionBuilder: sendRenameSessionBuilder, sendRenameStore: sendRenameStore)
			    }
			}
			""")
		case .instantiatorAfterStore:
			#expect(files?["SendRenameRoot+SafeDI.swift"] == generatedFileHeader + """
			extension SendRenameRoot {
			    public convenience init() {
			        let sendRenameStore = SendRenameStore(sendRenameCache: nil)
			        func __safeDI_sendRenameCache() -> SendRenameCache {
			            let sendRenameStoreIfAny: SendRenameStore? = sendRenameStore // Declared as SendRenameCache.sendRenameStoreIfAny
			            return SendRenameCache(sendRenameStoreIfAny: sendRenameStoreIfAny)
			        }
			        let sendRenameCache: SendRenameCache = __safeDI_sendRenameCache()
			        @Sendable nonisolated func __safeDI_sendRenameCache_() -> SendRenameCache {
			            let sendRenameStoreIfAny: SendRenameStore? = nil // Declared as SendRenameCache.sendRenameStoreIfAny
			            return SendRenameCache(sendRenameStoreIfAny: sendRenameStoreIfAny)
			        }
			        @Sendable nonisolated func __safeDI_sendRenameSessionBuilder() -> SendRenameSession {
			            let sendRenameCache: SendRenameCache = __safeDI_sendRenameCache_()
			            let sendRenameStore = SendRenameStore(sendRenameCache: sendRenameCache)
			            return SendRenameSession(sendRenameStore: sendRenameStore, sendRenameCache: sendRenameCache)
			        }
			        let sendRenameSessionBuilder = SendableInstantiator<SendRenameSession>(__safeDI_sendRenameSessionBuilder)
			        self.init(sendRenameCache: sendRenameCache, sendRenameStore: sendRenameStore, sendRenameSessionBuilder: sendRenameSessionBuilder)
			    }
			}
			""")
		case .lazyBetweenCacheAndStore:
			#expect(files?["SendRenameRoot+SafeDI.swift"] == generatedFileHeader + """
			extension SendRenameRoot {
			    public convenience init() {
			        let sendRenameStore = SendRenameStore(sendRenameCache: nil)
			        func __safeDI_sendRenameCache() -> SendRenameCache {
			            let sendRenameStoreIfAny: SendRenameStore? = sendRenameStore // Declared as SendRenameCache.sendRenameStoreIfAny
			            return SendRenameCache(sendRenameStoreIfAny: sendRenameStoreIfAny)
			        }
			        let sendRenameCache: SendRenameCache = __safeDI_sendRenameCache()
			        @Sendable nonisolated func __safeDI_sendRenameCache_() -> SendRenameCache {
			            let sendRenameStoreIfAny: SendRenameStore? = nil // Declared as SendRenameCache.sendRenameStoreIfAny
			            return SendRenameCache(sendRenameStoreIfAny: sendRenameStoreIfAny)
			        }
			        @Sendable nonisolated func __safeDI_sendRenameSession() -> SendRenameSession {
			            let sendRenameCache: SendRenameCache = __safeDI_sendRenameCache_()
			            let sendRenameStore = SendRenameStore(sendRenameCache: sendRenameCache)
			            return SendRenameSession(sendRenameStore: sendRenameStore, sendRenameCache: sendRenameCache)
			        }
			        let sendRenameSession = SendableLazilyInstantiated<SendRenameSession>(__safeDI_sendRenameSession)
			        self.init(sendRenameCache: sendRenameCache, sendRenameSession: sendRenameSession, sendRenameStore: sendRenameStore)
			    }
			}
			""")
		case .lazyAfterStore:
			#expect(files?["SendRenameRoot+SafeDI.swift"] == generatedFileHeader + """
			extension SendRenameRoot {
			    public convenience init() {
			        let sendRenameStore = SendRenameStore(sendRenameCache: nil)
			        func __safeDI_sendRenameCache() -> SendRenameCache {
			            let sendRenameStoreIfAny: SendRenameStore? = sendRenameStore // Declared as SendRenameCache.sendRenameStoreIfAny
			            return SendRenameCache(sendRenameStoreIfAny: sendRenameStoreIfAny)
			        }
			        let sendRenameCache: SendRenameCache = __safeDI_sendRenameCache()
			        @Sendable nonisolated func __safeDI_sendRenameCache_() -> SendRenameCache {
			            let sendRenameStoreIfAny: SendRenameStore? = nil // Declared as SendRenameCache.sendRenameStoreIfAny
			            return SendRenameCache(sendRenameStoreIfAny: sendRenameStoreIfAny)
			        }
			        @Sendable nonisolated func __safeDI_sendRenameSession() -> SendRenameSession {
			            let sendRenameCache: SendRenameCache = __safeDI_sendRenameCache_()
			            let sendRenameStore = SendRenameStore(sendRenameCache: sendRenameCache)
			            return SendRenameSession(sendRenameStore: sendRenameStore, sendRenameCache: sendRenameCache)
			        }
			        let sendRenameSession = SendableLazilyInstantiated<SendRenameSession>(__safeDI_sendRenameSession)
			        self.init(sendRenameCache: sendRenameCache, sendRenameStore: sendRenameStore, sendRenameSession: sendRenameSession)
			    }
			}
			""")
		}
	}

	@Test
	func generate_compilesTheRootAs245WritesIt_whenSeed64DrawsSendableBuilderRename() async throws {
		// Seed 64 builds its session lazily, declared between the root's cache and its store. A type key that read the root's
		// store in the session's `@Sendable` function refused it as "production root tree (kind notLaidOut)". Its code
		// compiles and is 2.4.5's.
		#expect(GraphFuzzerSendableBuilderRenameDraw.draw(seed: 64) == GraphFuzzerSendableBuilderRenameDraw.Draw(seed: 64, buildsSessionLazily: true, declaresSessionAfterStore: false))
		let files = try await Self.generatedFiles(forSeed: 64, compiling: true)
		#expect(files?["SendRenameRoot+SafeDI.swift"] == generatedFileHeader + """
		extension SendRenameRoot {
		    public convenience init() {
		        let sendRenameStore = SendRenameStore(sendRenameCache: nil)
		        func __safeDI_sendRenameCache() -> SendRenameCache {
		            let sendRenameStoreIfAny: SendRenameStore? = sendRenameStore // Declared as SendRenameCache.sendRenameStoreIfAny
		            return SendRenameCache(sendRenameStoreIfAny: sendRenameStoreIfAny)
		        }
		        let sendRenameCache: SendRenameCache = __safeDI_sendRenameCache()
		        @Sendable nonisolated func __safeDI_sendRenameCache_() -> SendRenameCache {
		            let sendRenameStoreIfAny: SendRenameStore? = nil // Declared as SendRenameCache.sendRenameStoreIfAny
		            return SendRenameCache(sendRenameStoreIfAny: sendRenameStoreIfAny)
		        }
		        @Sendable nonisolated func __safeDI_sendRenameSession() -> SendRenameSession {
		            let sendRenameCache: SendRenameCache = __safeDI_sendRenameCache_()
		            let sendRenameStore = SendRenameStore(sendRenameCache: sendRenameCache)
		            return SendRenameSession(sendRenameStore: sendRenameStore, sendRenameCache: sendRenameCache)
		        }
		        let sendRenameSession = SendableLazilyInstantiated<SendRenameSession>(__safeDI_sendRenameSession)
		        self.init(sendRenameCache: sendRenameCache, sendRenameSession: sendRenameSession, sendRenameStore: sendRenameStore)
		    }
		}
		""")
	}

	/// One of the first ten seeds' graphs and the shape the draw chose for it.
	struct DrawnGraph: Sendable, CustomTestStringConvertible {
		/// The draw's four shapes: the session's wrapper, and where the root declares the session.
		enum Shape: Sendable {
			case instantiatorBetweenCacheAndStore
			case instantiatorAfterStore
			case lazyBetweenCacheAndStore
			case lazyAfterStore

			init(_ draw: GraphFuzzerSendableBuilderRenameDraw.Draw) {
				switch (draw.buildsSessionLazily, draw.declaresSessionAfterStore) {
				case (false, false):
					self = .instantiatorBetweenCacheAndStore
				case (false, true):
					self = .instantiatorAfterStore
				case (true, false):
					self = .lazyBetweenCacheAndStore
				case (true, true):
					self = .lazyAfterStore
				}
			}
		}

		let seed: UInt64
		let shape: Shape

		static let firstTen = [
			DrawnGraph(seed: 0, shape: .lazyBetweenCacheAndStore),
			DrawnGraph(seed: 1, shape: .lazyBetweenCacheAndStore),
			DrawnGraph(seed: 2, shape: .instantiatorBetweenCacheAndStore),
			DrawnGraph(seed: 3, shape: .instantiatorBetweenCacheAndStore),
			DrawnGraph(seed: 4, shape: .instantiatorAfterStore),
			DrawnGraph(seed: 5, shape: .lazyAfterStore),
			DrawnGraph(seed: 6, shape: .instantiatorAfterStore),
			DrawnGraph(seed: 7, shape: .lazyAfterStore),
			DrawnGraph(seed: 8, shape: .instantiatorBetweenCacheAndStore),
			DrawnGraph(seed: 9, shape: .lazyBetweenCacheAndStore),
		]

		var testDescription: String {
			"seed \(seed)"
		}
	}

	// MARK: Private

	/// The seeds the pins count.
	private static let seedCount: UInt64 = 100

	/// The number of the draw's graphs the tool accepts that the tests judge.
	private static let acceptedGraphFloor = 10

	/// The files the tool generates for seed `seed`'s graph, or `nil` where the tool rejects the graph. A refusal of the
	/// draw's root records an issue.
	private static func generatedFiles(forSeed seed: UInt64, compiling: Bool) async throws -> [String: String]? {
		var filesToDelete = [URL]()
		defer { for file in filesToDelete {
			try? FileManager.default.removeItem(at: file)
		} }
		do {
			return try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: GraphFuzzerSendableBuilderRenameDraw.draw(seed: seed).swiftFileContentByFilePath, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: !compiling).generatedFiles
		} catch {
			let messages = "\(error)".split(separator: "\n").map { $0.components(separatedBy: ": error: ").last ?? String($0) }
			#expect(messages.filter { $0.hasPrefix("SafeDI cannot yet generate code for `SendRenameRoot`") } == [], "seed \(seed)")
			return nil
		}
	}
}
