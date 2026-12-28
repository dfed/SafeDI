/// The SHA-256 of a text, as `sha256sum` prints it. Foundation has none on Linux.
func sha256(_ text: String) -> String {
	func turned(_ word: UInt32, _ count: UInt32) -> UInt32 {
		word >> count | word << (32 - count)
	}
	let primes = (2...).lazy.filter { number in !(2..<number).contains { number % $0 == 0 } }.prefix(64)
	/// The first 32 bits behind the point of a root of a prime, worked out in whole numbers.
	func fraction(_ prime: Int, power: Int) -> UInt32 {
		let target = UInt128(prime) << UInt128(32 * power)
		var low: UInt128 = 0, high: UInt128 = 1 << 37
		while high - low > 1 {
			let middle = (low + high) / 2
			if (0..<power).reduce(UInt128(1), { product, _ in product * middle }) <= target {
				low = middle
			} else {
				high = middle
			}
		}
		return UInt32(truncatingIfNeeded: low)
	}
	let constants = primes.map { fraction($0, power: 3) }
	var state = primes.prefix(8).map { fraction($0, power: 2) }
	var bytes = Array(text.utf8)
	let bits = UInt64(bytes.count) * 8
	bytes.append(0x80)
	while bytes.count % 64 != 56 {
		bytes.append(0)
	}
	bytes += (0..<8).reversed().map { UInt8(truncatingIfNeeded: bits >> (UInt64($0) * 8)) }
	for start in stride(from: 0, to: bytes.count, by: 64) {
		var words = (0..<16).map { word in (0..<4).reduce(UInt32(0)) { $0 << 8 | UInt32(bytes[start + word * 4 + $1]) } }
		for index in 16..<64 {
			let early = words[index - 15], late = words[index - 2]
			let first = turned(early, 7) ^ turned(early, 18) ^ early >> 3, second = turned(late, 17) ^ turned(late, 19) ^ late >> 10
			words.append(words[index - 16] &+ first &+ words[index - 7] &+ second)
		}
		var now = state
		for index in 0..<64 {
			let choice = now[4] & now[5] ^ ~now[4] & now[6], majority = now[0] & now[1] ^ now[0] & now[2] ^ now[1] & now[2]
			let first = now[7] &+ (turned(now[4], 6) ^ turned(now[4], 11) ^ turned(now[4], 25)) &+ choice &+ constants[index] &+ words[index]
			let second = (turned(now[0], 2) ^ turned(now[0], 13) ^ turned(now[0], 22)) &+ majority
			now = [first &+ second, now[0], now[1], now[2], now[3] &+ first, now[4], now[5], now[6]]
		}
		for index in 0..<8 {
			state[index] = state[index] &+ now[index]
		}
	}
	return state.map { word in String(repeating: "0", count: word.leadingZeroBitCount / 4 - (word == 0 ? 1 : 0)) + String(word, radix: 16) }.joined()
}
