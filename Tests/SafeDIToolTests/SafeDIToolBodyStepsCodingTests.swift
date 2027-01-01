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

import Testing
@testable import SafeDICore
@testable import SafeDIToolLibrary

/// How a module info file spells the names and numbers of its module's body steps. What real modules write is read back in
/// `ModuleInfoFile.storedBlockEncodings`' tests; these hold what no small module writes.
struct SafeDIToolBodyStepsCodingTests {
	// MARK: Names

	@Test
	func namesByWord_readBackAsWritten_whenWordsDifferInCapitalsSpacesAndScripts() throws {
		let names = ["Logger", "logger", "Screen Logger plain", "", " ", "a  b ", "É é", "_Logger", "7 up", "Logger"]
			// A number at the end of a word, and what only looks like one.
			+ ["Card1", "card1", "Card 1", "Card", "7", "0", "A0", "card02", "007", "x123456789", "x1234567890", "__detail16_Section15Builder", "É9", "9É"]

		#expect(try Self.namesReadBack(names) == names)
	}

	/// The libraries of a chain differ in their numbers alone.
	@Test
	func namesByWord_takeNoMoreBytes_whenMoreNamesCountOn() {
		let encodedCounts = [8, 16, 32].map { count in
			Self.encoding { $0.writeNamesByWord((0..<count).map { "Outer\($0) Detail\($0 + 1) plain" }) }.count
		}

		#expect(encodedCounts == [37, 37, 38])
	}

	@Test(arguments: [
		// Each begins with an empty string table and how many words there are, and goes on with the names as numbers. A word of none.
		([0, 0, 2, 2 << 2, 2, 0], .sharedValueReferenceOutOfRange(reference: 0, offset: 2)),
		// More words than there are numbers, and fewer than none.
		([0, 0, 1, 1 << 2, 2], .sharedValueReferenceOutOfRange(reference: 1, offset: 2)),
		([0, 0, 1, 1 << 2, 1], .sharedValueReferenceOutOfRange(reference: .max, offset: 2)),
	] as [([UInt8], BinaryDecodingError)])
	func readNamesByWord_throws_whenNumberNamesNoWord(encoding: [UInt8], error: BinaryDecodingError) {
		#expect(throws: error) {
			try Self.read(encoding) { reader throws(BinaryDecodingError) in try reader.readNamesByWord() }
		}
	}

	@Test
	func readNamesByWord_throws_whenNumberAtEndOfWordIsMissing() {
		let encoding = Self.encoding { writer in
			writer.writeUnsigned(1)
			writer.write("card ")
			writer.writeNumbersByRepetition([1, 0])
		}

		#expect(throws: BinaryDecodingError.sharedValueReferenceOutOfRange(reference: .max, offset: encoding.count - 4)) {
			try Self.read(encoding) { reader throws(BinaryDecodingError) in try reader.readNamesByWord() }
		}
	}

	// MARK: Numbers

	@Test(arguments: [
		[],
		[0],
		[1_000, -1_000, 5, -5, 6, -6, 0, 1, 2, 9_000, 1, 2],
		[1, 0, 3, 0, 2, 900, 901, 7, 0, 0, 4, 1, 3],
		[Int.min, Int.max, 0, Int.max, Int.min, -1, Int.min, Int.max, 0, Int.max, Int.min, -1],
		// A body repeated, and one whose every second number goes on counting.
		Array(repeating: [3, 70, 0, 12, 900], count: 9).flatMap(\.self),
		(0..<40).flatMap { [$0, 2, 500 + 3 * $0, 0] },
		// More than one stretch holds, by repetition and by counting on, also where it wraps.
		Array(repeating: 7, count: 10_000),
		Array(0..<10_000),
		(0..<600).map { Int.max &+ $0 },
		// What stands too far back to be found.
		(0..<700).map { $0 * $0 % 1_009 } + (0..<700).map { $0 * $0 % 1_009 },
	] as [[Int]])
	func numbersByRepetition_readBackAsWritten(numbers: [Int]) throws {
		#expect(try Self.numbersReadBack(numbers) == numbers)
	}

	/// Each body of a module's types adds to its file only what it does otherwise than the one before.
	@Test
	func numbersByRepetition_takeNoMoreBytes_whenMoreBodiesAreAlike() {
		let encodedCounts = [8, 16, 32].map { count in
			Self.encoding { $0.writeNumbersByRepetition((0..<count).flatMap { [1, $0, 0, 300, 2 * $0 + 400, 0, 0, 5, 77] }) }.count
		}

		#expect(encodedCounts == [27, 28, 28])
	}

	@Test(arguments: [
		// Each begins with an empty string table and how many numbers there are. A stretch of no numbers.
		([0, 1, 0], .countExceedsRemainingBytes(count: 0, offset: 2)),
		// More than there are, one by one.
		([0, 1, 2 << 2, 0, 0], .countExceedsRemainingBytes(count: 2, offset: 2)),
		// A repetition longer than any that SafeDITool writes, as the other numbers could make it.
		([0, 0xFF, 0xFF, 0x7F, 1 << 2, 0, 0x86, 0x80, 0x02, 1], .countExceedsRemainingBytes(count: 8_193, offset: 6)),
		// A repetition of what stands before the first number, of nothing, and one that goes on counting from a single number.
		([0, 2, 1 << 2, 0, 1 << 2 | 2, 2], .sharedValueReferenceOutOfRange(reference: 2, offset: 5)),
		([0, 2, 1 << 2, 0, 1 << 2 | 2, 0], .sharedValueReferenceOutOfRange(reference: 0, offset: 5)),
		([0, 2, 1 << 2, 0, 1 << 2 | 3, 1], .sharedValueReferenceOutOfRange(reference: 1, offset: 5)),
	] as [([UInt8], BinaryDecodingError)])
	func readNumbersByRepetition_throws_whenStretchIsMalformed(encoding: [UInt8], error: BinaryDecodingError) {
		#expect(throws: error) {
			try Self.read(encoding) { reader throws(BinaryDecodingError) in try reader.readNumbersByRepetition() }
		}
	}

	@Test
	func moduleBodySteps_throwsRatherThanTraps_whenEncodingIsCutShortAtAnyByte() {
		let steps = ModuleBodySteps(StoredBodySteps(names: ["Screen", "screen Detail"], numbers: Array(repeating: [3, 70, 0, 12, 900, 1, 1, 1], count: 4).flatMap(\.self)))

		for length in 1..<steps.encoding.count {
			#expect(throws: BinaryDecodingError.self, "cut short at \(length) of \(steps.encoding.count) bytes") {
				try ModuleBodySteps(encoding: Array(steps.encoding.prefix(length))).decoded
			}
		}
	}

	// MARK: Private

	private static func encoding(_ write: (inout BinaryWriter) -> Void) -> [UInt8] {
		var writer = BinaryWriter()
		write(&writer)
		return writer.encoded
	}

	private static func read<Value>(_ encoding: [UInt8], _ read: (inout BinaryReader) throws(BinaryDecodingError) -> Value) throws -> Value {
		try encoding.withUnsafeBytes { bytes in
			var reader = try BinaryReader(bytes: bytes)
			let value = try read(&reader)
			try reader.finish()
			return value
		}
	}

	private static func namesReadBack(_ names: [String]) throws -> [String] {
		try read(encoding { $0.writeNamesByWord(names) }) { reader throws(BinaryDecodingError) in try reader.readNamesByWord() }
	}

	private static func numbersReadBack(_ numbers: [Int]) throws -> [Int] {
		try read(encoding { $0.writeNumbersByRepetition(numbers) }) { reader throws(BinaryDecodingError) in try reader.readNumbersByRepetition() }
	}
}
