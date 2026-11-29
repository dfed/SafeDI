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

/// What a test reads of a mock world that the module's shared graph cannot stand for (`MockWorldsSharedGraph.World`),
/// as the mock worlds' table reports it (`MockWorldsTableReport.World.builtWholeReason`).
public enum MockWorldSharingReport {
	/// Why a world takes nothing of the shared graph and is built whole, as it is with no sharing.
	public enum BuiltWholeReason: String, Equatable, Sendable {
		/// The world reaches two variants of one shared declaration that differ only in the class a read is offered (a
		/// root statement, a parameter, or nothing): built whole, the world joins their calls into one variant, whose
		/// outcome neither shared variant has.
		case callsSharedDeclarationInOtherClasses
	}
}
