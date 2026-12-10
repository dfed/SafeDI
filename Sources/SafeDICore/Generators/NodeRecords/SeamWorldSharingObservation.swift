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

/// What a test observes of sharing between a module's seams' own-root worlds, where it sets `observer`. The declarations
/// two seams' own roots or more reach are laid out from one shared graph's rows, made once in a serial pass after the
/// signatures settle (`DependencyTreeGenerator.SeamWorldsGraph`), and each seam reads its top graph and the rows its
/// frontier calls take. Where `observer` is set, each such seam is laid out again from its world built whole, as a seam
/// whose walk shares nothing is, and the two layouts are compared (`SeamWorldSharingReport.differences`). Only a test
/// sets it.
public enum SeamWorldSharingObservation {
	/// Handed the sharing report of each run of a module's own-root layouts, where set. Only a test sets it.
	@TaskLocal public static var observer: TaskLocalFunction<@Sendable (SeamWorldSharingReport) -> Void>?
}

/// The seams whose own roots took rows of the shared graph, and every seam whose layout differs from the layout of its
/// world built whole (`SeamWorldSharingObservation`).
public struct SeamWorldSharingReport: Equatable, Sendable {
	/// A seam laid out from the shared graph: its type and how many of its top graph's variants take a row.
	public struct World: Equatable, Sendable {
		public let seam: String
		public let rowsTaken: Int
	}

	/// The seams laid out from the shared graph, in the order the module lays seams out; empty where no two seams' walks
	/// reach a declaration in common, and no shared graph is made.
	public let worlds: [World]
	/// The seams whose layout from the shared graph differs from their layout from the world built whole, in the order of
	/// `worlds`.
	public let differences: [String]
	/// How many declarations the shared worlds' table counts shareable after the signatures settle that the table made
	/// before they settle does not hold (`SeamPreSettleTable`), whose keys must be those every pass gives a declaration.
	public let declarationsMissingBeforeSettle: Int
}
