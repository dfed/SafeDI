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

extension ScopeGenerator {
	/// The modules of the types that receive each label in a mock's tree, `nil` for a type no module's info names: asked one
	/// label at a time, so a mock written from the facts lists none of the labels it shares with others.
	struct ReceiverModules: Sendable {
		/// A type that receives `label`, as its module alone tells it: `nil` for a type no module's info names.
		struct Receiver: Hashable, Sendable {
			let label: String
			let moduleName: String?
		}

		/// A column for each receiver, those of one label side by side, so that a mock reads the receivers beneath it and
		/// none that receive the label elsewhere in the module.
		struct Columns: Sendable {
			/// - Parameter receivers: Each receiver once.
			init(receivers: [Receiver]) {
				var labelIDs = TypeFactsInterner<String>()
				var receiversByLabel = [[Int32]]()
				for (index, receiver) in receivers.enumerated() {
					let (label, isNew) = labelIDs.insertingID(of: receiver.label)
					if isNew {
						receiversByLabel.append([])
					}
					receiversByLabel[Int(label)].append(Int32(index))
				}
				var columnByReceiver = [Int32](repeating: 0, count: receivers.count)
				var moduleNames = [String?]()
				var columnsByLabel = [String: Range<Int32>]()
				for (label, name) in labelIDs.values.enumerated() {
					let first = Int32(moduleNames.count)
					for receiver in receiversByLabel[label] {
						columnByReceiver[Int(receiver)] = Int32(moduleNames.count)
						moduleNames.append(receivers[Int(receiver)].moduleName)
					}
					columnsByLabel[name] = first..<Int32(moduleNames.count)
				}
				self.columnByReceiver = columnByReceiver
				self.columnsByLabel = columnsByLabel
				self.moduleNames = moduleNames
			}

			let columnByReceiver: [Int32]
			fileprivate let columnsByLabel: [String: Range<Int32>]
			/// The module each column stands for.
			fileprivate let moduleNames: [String?]
		}

		/// Every receiver of a module's mocks.
		struct Table: Sendable {
			let columns: Columns
			/// The receivers beneath each state.
			let rows: MockParameterStates.Rows
		}

		init(_ modulesByLabel: [String: Set<String?>]) {
			modules = { modulesByLabel[$0, default: []] }
		}

		/// The receivers `table` holds beneath `state`.
		init(beneath state: Int32, in table: Table) {
			modules = { label in
				guard let columns = table.columns.columnsByLabel[label] else { return [] }
				var readWordCount = 0
				let receivers = table.rows.columns(of: state, in: columns, readWordCount: &readWordCount)
				// Reading a word and listing the receivers it holds are one step for each, whichever are more.
				GenerationWork.record(max(readWordCount, receivers.count), by: .workingOutMockParameters)
				return Set(receivers.lazy.map { table.columns.moduleNames[Int($0)] })
			}
		}

		subscript(label: String) -> Set<String?> {
			modules(label)
		}

		private let modules: @Sendable (String) -> Set<String?>
	}
}
