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

/// What the module's pass read of a row's body, which a world reads in place of the row's records: the records of the
/// body's statements and what the walk declares of them (`TypeKeyLayout.declareChildren`), the labels the body reads from
/// above and those some read requires, and the body's structural key outside any family, as the pass's ids spell it.
/// Each is the row's own, whatever world reads it.
struct RowSkeleton: Sendable {
	let children: [PlaceRecord]
	let positionsByLabel: [String: [Int]]
	let positionsByDeclaredFunction: [String: [Int]]
	let declaredFunctions: [String: TypeKeyLayout.DeclaredFunction?]
	let reads: [String]
	let requiredReads: Set<String>
	let structuralKey: String
	/// The row's class in the pass (`PrelaidRows.classes`).
	let passClass: Int
}

/// What the module's pass of rows hands each world: the text of each row's function by its mark, the skeleton of each
/// row it read, and the domain of each plan node it read.
struct PrelaidRows: Sendable {
	var texts: [RowTextKey: PrelaidFunctionText]
	var skeletons: [Int32: RowSkeleton]
	var domains: [PlanNode: TypeKeyLayout.Domain]
	/// The pass's classes, by class, which a world reading a row as a leaf names beneath it.
	var classes: [PrelaidClass]
	/// The homes the module's mocked types declare, which a world calls in place of their rows' functions (`MockHomes`);
	/// `nil` where no test turns them on (`MockBuilderHomesObservation.writesHomes`).
	var homes: MockHomes?
}

