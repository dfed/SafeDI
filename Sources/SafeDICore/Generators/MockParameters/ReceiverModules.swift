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
		/// Every receiver of a module's mocks.
		struct Table: Sendable {
			/// By label, each module that declares a type that receives it, and its column in `rows`.
			let columnsByLabel: [String: [(column: Int32, moduleName: String?)]]
			/// The receivers beneath each state.
			let rows: MockParameterStates.Rows
		}

		init(_ modulesByLabel: [String: Set<String?>]) {
			modules = { modulesByLabel[$0, default: []] }
		}

		/// The receivers `table` holds beneath `state`.
		init(beneath state: Int32, in table: Table) {
			modules = { label in
				let receivers = table.columnsByLabel[label, default: []]
				GenerationWork.record(receivers.count, by: .workingOutMockParameters)
				return Set(receivers.lazy.filter { table.rows.contains($0.column, of: state) }.map(\.moduleName))
			}
		}

		subscript(label: String) -> Set<String?> {
			modules(label)
		}

		private let modules: @Sendable (String) -> Set<String?>
	}
}
