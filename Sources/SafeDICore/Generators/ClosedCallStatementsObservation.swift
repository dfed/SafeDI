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

/// A test's view of the roots that read a shared call's statements from the store (`MockWorldsCallParts.closedStatements(of:)`):
/// where a test sets the observer, such a root also spells the statements itself, through the per-fill path, and hands
/// the observer both, so a test fails where the stored statements are not the root's own.
public enum ClosedCallStatementsObservation {
	/// The text of the statements one root read from the store, and of those it spells itself.
	public struct Reading: Sendable {
		public let stored: [String]
		public let spelledByReader: [String]

		/// Spells both lists, here and not where the records read them: a records file spells no text.
		init(stored: [GeneratedCode], spelledByReader: [GeneratedCode]) {
			self.stored = stored.map { $0.spelled() }
			self.spelledByReader = spelledByReader.map { $0.spelled() }
		}
	}

	@TaskLocal public static var observer: TaskLocalFunction<@Sendable (Reading) -> Void>?
}
