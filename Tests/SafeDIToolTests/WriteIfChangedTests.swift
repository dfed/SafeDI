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

/// `writeIfChanged(toPath:atomically:)` compares an output with the bytes about to be written a chunk at a time, so a
/// build that compares modification times recompiles only what changed, and no copy of the file is held beside the bytes.
/// Each test spans several chunks, so the comparison reads more than one.
struct WriteIfChangedTests {
	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func writeIfChanged_leavesFileUntouched_whenFileHoldsSameBytes() throws {
		let bytes = Self.bytes(count: 3 * Data.comparedChunkSize + 17)
		let file = try Self.file(holding: bytes)
		defer { try? FileManager.default.removeItem(at: file) }

		try bytes.writeIfChanged(toPath: file.path)

		#expect(try FileManager.default.attributesOfItem(atPath: file.path)[.modificationDate] as? Date == Self.past)
		#expect(try Data(contentsOf: file) == bytes)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func writeIfChanged_rewritesFile_whenFileOfSameSizeDiffersInLastChunk() throws {
		let bytes = Self.bytes(count: 3 * Data.comparedChunkSize + 17)
		var held = bytes
		held[held.count - 1] ^= 1
		let file = try Self.file(holding: held)
		defer { try? FileManager.default.removeItem(at: file) }

		try bytes.writeIfChanged(toPath: file.path)

		#expect(try Data(contentsOf: file) == bytes)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func writeIfChanged_rewritesFile_whenFileHoldsSameBytesFollowedByMore() throws {
		let bytes = Self.bytes(count: 2 * Data.comparedChunkSize + 5)
		let file = try Self.file(holding: bytes + Self.bytes(count: 9))
		defer { try? FileManager.default.removeItem(at: file) }

		try bytes.writeIfChanged(toPath: file.path)

		#expect(try Data(contentsOf: file) == bytes)
	}

	@Test
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	func writeIfChanged_rewritesFile_whenFileHoldsOnlyFirstBytes() throws {
		let bytes = Self.bytes(count: 2 * Data.comparedChunkSize + 5)
		let file = try Self.file(holding: bytes.prefix(Data.comparedChunkSize + 3))
		defer { try? FileManager.default.removeItem(at: file) }

		try bytes.writeIfChanged(toPath: file.path)

		#expect(try Data(contentsOf: file) == bytes)
	}

	// MARK: Private

	private static let past = Date(timeIntervalSince1970: 1_000_000_000)

	/// `count` bytes that repeat no chunk, so a comparison that read a chunk twice or skipped one would differ.
	private static func bytes(count: Int) -> Data {
		Data((0 ..< count).map { UInt8(truncatingIfNeeded: $0 &* 31 &+ $0 / 251) })
	}

	/// A file that holds `bytes`, dated in the past so that a rewrite moves its modification date.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	private static func file(holding bytes: Data) throws -> URL {
		let file = TestTemporaryDirectory.uniquePath(prefix: "WriteIfChanged")
		try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
		try bytes.write(to: file)
		try FileManager.default.setAttributes([.modificationDate: past], ofItemAtPath: file.path)
		return file
	}
}
