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

/// Spells an `Encodable` value as its conformance writes it, in the order it writes its keys and elements, with each
/// value's end marked: a test's comparison of two values of one type, whose conformances write sets and dictionaries in a
/// sorted order, reads alike exactly when the values do, at a small part of the time `JSONEncoder` takes to sort the keys
/// of a seam signature of thousands of holes.
enum InOrderSpelling {
	static func spelling(of value: some Encodable) -> String {
		let buffer = Buffer()
		do {
			try value.encode(to: SpellingEncoder(buffer: buffer))
		} catch {
			// A value encodes whatever it holds; an encoding failure is itself a difference worth seeing.
			buffer.text += "(unencodable: \(error))"
		}
		return buffer.text
	}

	/// The text written so far, shared by every container of one spelling, which dies with it.
	private final class Buffer {
		var text = ""

		func write(key: some CodingKey) {
			text += key.stringValue
			text += "="
		}

		func write(primitive value: String) {
			// A string's is quoted, with its quotation marks and backslashes escaped.
			text += value.debugDescription
			text += ";"
		}

		func write(primitive value: some CustomStringConvertible) {
			// A number's or a Boolean's, read without `String(reflecting:)`, whose reflection of an `Any` took a third of
			// the time spelling a signature of thousands of holes.
			text += value.description
			text += ";"
		}

		func write(encoding value: some Encodable) throws {
			try value.encode(to: SpellingEncoder(buffer: self))
			text += "};"
		}
	}

	private struct SpellingEncoder: Encoder {
		let buffer: Buffer
		var codingPath: [any CodingKey] {
			[]
		}

		var userInfo: [CodingUserInfoKey: Any] {
			[:]
		}

		func container<Key: CodingKey>(keyedBy _: Key.Type) -> KeyedEncodingContainer<Key> {
			buffer.text += "{"
			return KeyedEncodingContainer(Keyed<Key>(buffer: buffer))
		}

		func unkeyedContainer() -> any UnkeyedEncodingContainer {
			buffer.text += "["
			return Unkeyed(buffer: buffer)
		}

		func singleValueContainer() -> any SingleValueEncodingContainer {
			Single(buffer: buffer)
		}
	}

	private struct Keyed<Key: CodingKey>: KeyedEncodingContainerProtocol {
		let buffer: Buffer
		var codingPath: [any CodingKey] {
			[]
		}

		mutating func encodeNil(forKey key: Key) throws {
			buffer.write(key: key)
			buffer.text += "nil;"
		}

		mutating func encode(_ value: Bool, forKey key: Key) throws {
			buffer.write(key: key)
			buffer.write(primitive: value)
		}

		mutating func encode(_ value: String, forKey key: Key) throws {
			buffer.write(key: key)
			buffer.write(primitive: value)
		}

		mutating func encode(_ value: Double, forKey key: Key) throws {
			buffer.write(key: key)
			buffer.write(primitive: value)
		}

		mutating func encode(_ value: Float, forKey key: Key) throws {
			buffer.write(key: key)
			buffer.write(primitive: value)
		}

		mutating func encode(_ value: Int, forKey key: Key) throws {
			buffer.write(key: key)
			buffer.write(primitive: value)
		}

		mutating func encode(_ value: Int8, forKey key: Key) throws {
			buffer.write(key: key)
			buffer.write(primitive: value)
		}

		mutating func encode(_ value: Int16, forKey key: Key) throws {
			buffer.write(key: key)
			buffer.write(primitive: value)
		}

		mutating func encode(_ value: Int32, forKey key: Key) throws {
			buffer.write(key: key)
			buffer.write(primitive: value)
		}

		mutating func encode(_ value: Int64, forKey key: Key) throws {
			buffer.write(key: key)
			buffer.write(primitive: value)
		}

		mutating func encode(_ value: UInt, forKey key: Key) throws {
			buffer.write(key: key)
			buffer.write(primitive: value)
		}

		mutating func encode(_ value: UInt8, forKey key: Key) throws {
			buffer.write(key: key)
			buffer.write(primitive: value)
		}

		mutating func encode(_ value: UInt16, forKey key: Key) throws {
			buffer.write(key: key)
			buffer.write(primitive: value)
		}

		mutating func encode(_ value: UInt32, forKey key: Key) throws {
			buffer.write(key: key)
			buffer.write(primitive: value)
		}

		mutating func encode(_ value: UInt64, forKey key: Key) throws {
			buffer.write(key: key)
			buffer.write(primitive: value)
		}

		mutating func encode(_ value: some Encodable, forKey key: Key) throws {
			buffer.write(key: key)
			try buffer.write(encoding: value)
		}

		mutating func nestedContainer<NestedKey: CodingKey>(keyedBy _: NestedKey.Type, forKey key: Key) -> KeyedEncodingContainer<NestedKey> {
			buffer.write(key: key)
			buffer.text += "{"
			return KeyedEncodingContainer(Keyed<NestedKey>(buffer: buffer))
		}

		mutating func nestedUnkeyedContainer(forKey key: Key) -> any UnkeyedEncodingContainer {
			buffer.write(key: key)
			buffer.text += "["
			return Unkeyed(buffer: buffer)
		}

		mutating func superEncoder() -> any Encoder {
			buffer.text += "super="
			return SpellingEncoder(buffer: buffer)
		}

		mutating func superEncoder(forKey key: Key) -> any Encoder {
			buffer.write(key: key)
			return SpellingEncoder(buffer: buffer)
		}
	}

	private struct Unkeyed: UnkeyedEncodingContainer {
		let buffer: Buffer
		var count = 0
		var codingPath: [any CodingKey] {
			[]
		}

		mutating func encodeNil() throws {
			count += 1
			buffer.text += "nil;"
		}

		mutating func encode(_ value: Bool) throws {
			count += 1
			buffer.write(primitive: value)
		}

		mutating func encode(_ value: String) throws {
			count += 1
			buffer.write(primitive: value)
		}

		mutating func encode(_ value: Double) throws {
			count += 1
			buffer.write(primitive: value)
		}

		mutating func encode(_ value: Float) throws {
			count += 1
			buffer.write(primitive: value)
		}

		mutating func encode(_ value: Int) throws {
			count += 1
			buffer.write(primitive: value)
		}

		mutating func encode(_ value: Int8) throws {
			count += 1
			buffer.write(primitive: value)
		}

		mutating func encode(_ value: Int16) throws {
			count += 1
			buffer.write(primitive: value)
		}

		mutating func encode(_ value: Int32) throws {
			count += 1
			buffer.write(primitive: value)
		}

		mutating func encode(_ value: Int64) throws {
			count += 1
			buffer.write(primitive: value)
		}

		mutating func encode(_ value: UInt) throws {
			count += 1
			buffer.write(primitive: value)
		}

		mutating func encode(_ value: UInt8) throws {
			count += 1
			buffer.write(primitive: value)
		}

		mutating func encode(_ value: UInt16) throws {
			count += 1
			buffer.write(primitive: value)
		}

		mutating func encode(_ value: UInt32) throws {
			count += 1
			buffer.write(primitive: value)
		}

		mutating func encode(_ value: UInt64) throws {
			count += 1
			buffer.write(primitive: value)
		}

		mutating func encode(_ value: some Encodable) throws {
			count += 1
			try buffer.write(encoding: value)
		}

		mutating func nestedContainer<NestedKey: CodingKey>(keyedBy _: NestedKey.Type) -> KeyedEncodingContainer<NestedKey> {
			count += 1
			buffer.text += "{"
			return KeyedEncodingContainer(Keyed<NestedKey>(buffer: buffer))
		}

		mutating func nestedUnkeyedContainer() -> any UnkeyedEncodingContainer {
			count += 1
			buffer.text += "["
			return Unkeyed(buffer: buffer)
		}

		mutating func superEncoder() -> any Encoder {
			count += 1
			return SpellingEncoder(buffer: buffer)
		}
	}

	private struct Single: SingleValueEncodingContainer {
		let buffer: Buffer
		var codingPath: [any CodingKey] {
			[]
		}

		mutating func encodeNil() throws {
			buffer.text += "nil;"
		}

		mutating func encode(_ value: Bool) throws {
			buffer.write(primitive: value)
		}

		mutating func encode(_ value: String) throws {
			buffer.write(primitive: value)
		}

		mutating func encode(_ value: Double) throws {
			buffer.write(primitive: value)
		}

		mutating func encode(_ value: Float) throws {
			buffer.write(primitive: value)
		}

		mutating func encode(_ value: Int) throws {
			buffer.write(primitive: value)
		}

		mutating func encode(_ value: Int8) throws {
			buffer.write(primitive: value)
		}

		mutating func encode(_ value: Int16) throws {
			buffer.write(primitive: value)
		}

		mutating func encode(_ value: Int32) throws {
			buffer.write(primitive: value)
		}

		mutating func encode(_ value: Int64) throws {
			buffer.write(primitive: value)
		}

		mutating func encode(_ value: UInt) throws {
			buffer.write(primitive: value)
		}

		mutating func encode(_ value: UInt8) throws {
			buffer.write(primitive: value)
		}

		mutating func encode(_ value: UInt16) throws {
			buffer.write(primitive: value)
		}

		mutating func encode(_ value: UInt32) throws {
			buffer.write(primitive: value)
		}

		mutating func encode(_ value: UInt64) throws {
			buffer.write(primitive: value)
		}

		mutating func encode(_ value: some Encodable) throws {
			try buffer.write(encoding: value)
		}
	}
}
