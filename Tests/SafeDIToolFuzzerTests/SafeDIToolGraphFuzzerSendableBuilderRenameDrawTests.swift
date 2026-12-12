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
/// only where read-review finds are drawn, so these tests switch the draw on, and judge the graphs the tool accepts by
/// the code 2.4.5 writes for `SendRenameRoot` and, for seed 64, by compiling it.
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
	func generate_writesTheRootAs245Does_whenSendableBuilderDeclaresRenamedLabelAfterReader() async throws {
		// In each of the first ten graphs of the draw the tool accepts, `SendRenameRoot`'s code is the code 2.4.5 writes,
		// so it builds 2.4.5's values: the root's cache reads the root's store, and the session's, in its `@Sendable`
		// function, `nil`. A graph whose other types the tool rejects is not this draw's to judge; a refusal ("cannot yet
		// generate") fails the test. Not compiled, so the run stays short; seed 64 below compiles.
		var judged = [UInt64]()
		for seed in 0..<UInt64(SafeDIToolGraphFuzzerTests.corpusSeedCount) where judged.count < Self.acceptedGraphFloor {
			let source = Self.source(forSeed: seed)
			guard Self.drawsSendableBuilderRename(source, seed: seed), let root = try await Self.generatedRoot(forSeed: seed, compiling: false) else { continue }
			#expect(root == Self.rootAs245WritesIt(source, seed: seed), "seed \(seed)")
			judged.append(seed)
		}
		#expect(judged.count == Self.acceptedGraphFloor)
		#expect(judged == [64, 99, 121, 187, 204, 206, 212, 219, 277, 304])
	}

	@Test
	func generate_compilesTheRootAs245WritesIt_whenSeed64DrawsSendableBuilderRename() async throws {
		// Seed 64, the first graph of the draw the tool accepts, refused as "production root tree (kind notLaidOut)" where
		// the type key's look-up read the root's store in the session's `@Sendable` function. Its code compiles and is
		// 2.4.5's.
		let source = Self.source(forSeed: 64)
		let root = try await Self.generatedRoot(forSeed: 64, compiling: true)
		#expect(root == Self.rootAs245WritesIt(source, seed: 64))
	}

	// MARK: Private

	/// The number of the draw's graphs the tool accepts that the layout test judges.
	private static let acceptedGraphFloor = 10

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

	/// The extension the tool generates for seed `seed`'s `SendRenameRoot`, or `nil` where the tool rejects the graph. A
	/// refusal of the root records an issue.
	private static func generatedRoot(forSeed seed: UInt64, compiling: Bool) async throws -> String? {
		var files = [String: String]()
		for (index, content) in fixture(forSeed: seed).swiftFileContent.enumerated() {
			files[String(format: "F%03d.swift", index)] = content
		}
		var filesToDelete = [URL]()
		defer { for file in filesToDelete {
			try? FileManager.default.removeItem(at: file)
		} }
		let output: TestOutput
		do {
			output = try await executeSafeDIToolTest(swiftFileContent: [], swiftFileContentByFilePath: files, buildSwiftOutputDirectory: true, filesToDelete: &filesToDelete, skipCompileVerification: !compiling)
		} catch {
			let messages = "\(error)".split(separator: "\n").map { $0.components(separatedBy: ": error: ").last ?? String($0) }
			#expect(messages.filter { $0.hasPrefix("SafeDI cannot yet generate code for `S\(seed)_SendRenameRoot`") } == [], "seed \(seed)")
			return nil
		}
		let opening = "extension S\(seed)_SendRenameRoot {"
		let file = output.generatedFiles?.values.first { $0.range(of: opening) != nil } ?? ""
		// The extension ends at the first line that closes it, which may end the file.
		guard let start = file.range(of: opening), let end = file.range(of: "\n}", range: start.lowerBound..<file.endIndex) else { return "" }
		return String(file[start.lowerBound..<end.upperBound]) + "\n"
	}

	/// The extension 2.4.5 writes for seed `seed`'s `SendRenameRoot`, whose session is built through the wrapper and
	/// declared in the order `source` draws.
	private static func rootAs245WritesIt(_ source: String, seed: UInt64) -> String {
		let isLazy = buildsSessionLazily(source, seed: seed)
		let label = isLazy ? "sendRenameSession" : "sendRenameSessionBuilder"
		let wrapper = isLazy ? "SendableLazilyInstantiated" : "SendableInstantiator"
		let arguments = declaresSessionAfterStore(source, seed: seed)
			? "sendRenameCache: sendRenameCache, sendRenameStore: sendRenameStore, \(label): \(label)"
			: "sendRenameCache: sendRenameCache, \(label): \(label), sendRenameStore: sendRenameStore"
		let prefix = "S\(seed)_"
		return """
		extension \(prefix)SendRenameRoot {
		    public convenience init() {
		        let sendRenameStore = \(prefix)SendRenameStore(sendRenameCache: nil)
		        func __safeDI_sendRenameCache() -> \(prefix)SendRenameCache {
		            let sendRenameStoreIfAny: \(prefix)SendRenameStore? = sendRenameStore // Declared as \(prefix)SendRenameCache.sendRenameStoreIfAny
		            return \(prefix)SendRenameCache(sendRenameStoreIfAny: sendRenameStoreIfAny)
		        }
		        let sendRenameCache: \(prefix)SendRenameCache = __safeDI_sendRenameCache()
		        @Sendable nonisolated func __safeDI_sendRenameCache_() -> \(prefix)SendRenameCache {
		            let sendRenameStoreIfAny: \(prefix)SendRenameStore? = nil // Declared as \(prefix)SendRenameCache.sendRenameStoreIfAny
		            return \(prefix)SendRenameCache(sendRenameStoreIfAny: sendRenameStoreIfAny)
		        }
		        @Sendable nonisolated func __safeDI_\(label)() -> \(prefix)SendRenameSession {
		            let sendRenameCache: \(prefix)SendRenameCache = __safeDI_sendRenameCache_()
		            let sendRenameStore = \(prefix)SendRenameStore(sendRenameCache: sendRenameCache)
		            return \(prefix)SendRenameSession(sendRenameStore: sendRenameStore, sendRenameCache: sendRenameCache)
		        }
		        let \(label) = \(wrapper)<\(prefix)SendRenameSession>(__safeDI_\(label))
		        self.init(\(arguments))
		    }
		}

		"""
	}
}
