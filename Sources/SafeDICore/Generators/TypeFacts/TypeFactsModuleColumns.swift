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

/// What the module's type facts hold once per declaration for every world of one mode, rather than once per world:
/// filled in the driver's serial phase as worlds are built (`TypeFactsModuleSet.Builder`), by the module's IDs
/// (`TypeFactsModuleIDs`), and handed to each world's build.
struct TypeFactsModuleColumns: Sendable {
	/// The rows of what clean declarations read and receive from above.
	var reads = TypeFactsModuleReads()
	/// The edges each declaration declares.
	var graph = TypeFactsModuleGraph()
	/// The kind, construction and declared edges' build order of each clean declaration.
	var edges = TypeFactsModuleEdges()
	/// The forms each clean declaration of a production world declares and reads only if available beneath it.
	var formsBeneath = TypeFactsModuleFormRows()
}
