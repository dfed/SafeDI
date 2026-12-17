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

/// By variant of a production world that holds a cycle, the forms its reads only if available ask for (`Read.form`) that
/// some call into it answers with a value: those its function's parameter of their label carries. The function writes
/// `nil` for a read of any other form (`TypeFactsWorld.parameters(of:arrivals:in:)`).
///
/// Built once per variant, beside its outcomes, in one pass over its reads, so a caller that types one parameter after
/// another, or asks about a variant again, reads no variant's reads again. Memory: one ID per form answered.
struct TypeFactsFormsAnswered: Sendable {
	/// - Parameters:
	///   - reads: A variant's reads, in its read order.
	///   - outcomes: The world's outcomes, which know what every call into a variant answers each of its reads.
	init(variantCount: Int, readsOf reads: (_ variant: Int32) -> ArraySlice<Int32>, formOf form: (_ read: Int32) -> Int32, outcomes: TypeFactsOutcomes) {
		var forms = [Int32]()
		var offsets: [Int32] = [0]
		offsets.reserveCapacity(variantCount + 1)
		for variant in 0..<Int32(variantCount) {
			let reads = reads(variant)
			GenerationWork.record(reads.count, by: .indexingFormsAnswered)
			var answered = Set<Int32>()
			for (position, read) in reads.enumerated() where form(read) >= 0 && !outcomes.everyCallAnswersNil(variant, at: position) {
				answered.insert(form(read))
			}
			forms.append(contentsOf: answered.sorted())
			offsets.append(Int32(forms.count))
		}
		self.forms = forms
		self.offsets = offsets
	}

	/// The forms some call into `variant` answers with a value.
	func forms(of variant: Int32) -> Set<Int32> {
		Set(forms[Int(offsets[Int(variant)])..<Int(offsets[Int(variant) + 1])])
	}

	/// Each variant's forms, ascending, one variant after another.
	private let forms: [Int32]
	/// Where each variant's forms start in `forms`, and where the last variant's end.
	private let offsets: [Int32]
}
