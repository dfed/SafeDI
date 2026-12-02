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

/// The tables of values the worlds of a module number alike (`TypeFactsWorldIDs`), so that a world's ID of a label, read or type is
/// the module's: one per store of record facts (`TypeFactsRecordFacts.ByRecord`), which the module's type facts hand every
/// world they build in the driver's serial phase (`TypeFactsModuleSet.Builder`), and which a world built on its own owns
/// alone. Each world borrows the tables while it is built and gives them back with what it added
/// (`TypeFactsWorldIDs.init(interner:tables:)`, `returningTables()`), and reads the texts through `labelTexts`, which
/// holds what every world built before it gave without copying it however many worlds come after.
struct TypeFactsModuleTables: Sendable {
	/// Each label by its ID: by the generator's class of a label a record holds an ID of, and by its text otherwise.
	var labels = TypeFactsClassInterner<String>()
	/// Each read by its ID: its channel and its label's ID in `labels`.
	var reads = TypeFactsInterner<Read>()
	/// Each type by its ID: by the generator's class of a type a record holds an ID of, and by its value otherwise.
	var types = TypeFactsClassInterner<TypeDescription>()
	/// The module's columns of the worlds built over the tables, production's and then mocks' (`TypeFactsModuleColumns`),
	/// by the IDs above: here rather than beside the tables, so that a world being built holds every row a world before
	/// it gave, as it holds their labels and reads. A world is only ever in one mode.
	var columns = [TypeFactsModuleColumns(), TypeFactsModuleColumns()]

	/// The module's ID of `declaration`, by its value, which every world of the tables gives alike: the one accessor the
	/// rows of clean declarations' edges are keyed by (`TypeFactsModuleEdges`). Interim: it numbers the declarations here,
	/// until the module's declaration IDs (`TypeFactsModuleIDs`) are given in the tables while a world is built, which
	/// this then returns.
	mutating func moduleDeclarationID(of declaration: TypeFactsDeclaration) -> Int32 {
		declarations.id(of: declaration)
	}

	/// The text of each label the tables hold, published as each world is built.
	mutating func publishedLabelTexts() -> TypeFactsSharedValues<String> {
		labelTexts.append(contentsOf: labels.values[labelTexts.count...])
		return labelTexts
	}

	/// Each read the tables hold, published as each world is built.
	mutating func publishedReads() -> TypeFactsSharedValues<Read> {
		publishedReadTable.append(contentsOf: reads.values[publishedReadTable.count...])
		return publishedReadTable
	}

	/// Each type the tables hold, published as each world is built.
	mutating func publishedTypes() -> TypeFactsSharedValues<TypeDescription> {
		publishedTypeTable.append(contentsOf: types.values[publishedTypeTable.count...])
		return publishedTypeTable
	}

	private var declarations = TypeFactsInterner<TypeFactsDeclaration>()
	private var labelTexts = TypeFactsSharedValues<String>()
	private var publishedReadTable = TypeFactsSharedValues<Read>()
	private var publishedTypeTable = TypeFactsSharedValues<TypeDescription>()
}

/// Values appended in runs and read by position, each run held once in a chunk no later run copies: a world holds every
/// label given before it was built, by one reference per run, however many runs are appended after it. Lookup by position
/// finds the run by binary search over the runs' starts.
struct TypeFactsSharedValues<Value: Sendable>: RandomAccessCollection, Sendable {
	init() {}

	init(_ values: [Value]) {
		append(contentsOf: values[...])
	}

	var startIndex: Int {
		0
	}

	private(set) var endIndex = 0

	subscript(position: Int) -> Value {
		// The last run that starts at or before `position`.
		var low = 0
		var high = runStarts.count - 1
		while low < high {
			let middle = (low + high + 1) / 2
			if runStarts[middle] <= position {
				low = middle
			} else {
				high = middle - 1
			}
		}
		return runs[low].values[position - runStarts[low]]
	}

	/// Appends `values` as one run, unless there are none.
	mutating func append(contentsOf values: ArraySlice<Value>) {
		guard !values.isEmpty else { return }
		runs.append(Run(values: Array(values)))
		runStarts.append(endIndex)
		endIndex += values.count
	}

	private final class Run: Sendable {
		init(values: [Value]) {
			self.values = values
		}

		let values: [Value]
	}

	private var runs = [Run]()
	private var runStarts = [Int]()
}

/// The ID of each label a world gave one, by its text: the lookup the cycle parameters' order asks, which finds no label
/// another world of the tables gave.
struct TypeFactsLabelIDsByText: Sendable {
	init(labels: [Int32], texts: (Int32) -> String) {
		var idByText = [String: Int32]()
		idByText.reserveCapacity(labels.count)
		for label in labels {
			idByText[texts(label)] = label
		}
		self.idByText = idByText
	}

	func existingID(of text: String) -> Int32? {
		idByText[text]
	}

	private let idByText: [String: Int32]
}
