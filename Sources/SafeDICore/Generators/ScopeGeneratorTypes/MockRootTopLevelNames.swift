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

import Foundation
import SwiftParser
import SwiftSyntax

/// What a mock root binds at its body's top level, beside the mocked type's own aliases and sites of holes.
struct MockRootTopLevelNames {
	/// Each `LazilyInstantiated` the mock wraps around an instance it cannot build, unwrapped, once per wrapper type.
	let lazilyInstantiatedPropertiesToBind: [Property]
	/// The name each of `lazilyInstantiatedPropertiesToBind` is bound under, in order.
	let lazilyInstantiatedBindingNames: [String]
	/// The name of the wrapper bound for each received `LazilyInstantiated`, by label and type.
	let lazilyInstantiatedBindingNameMap: [String: [TypeDescription: String]]
	/// The names apart that sibling disambiguation gives the property nodes of the root's level, by label and type.
	let siblingDisambiguationMap: [String: [TypeDescription: String]]
	/// The names the property nodes of the root's level are bound under.
	let treePropertyNodeBindingNames: Set<String>
	/// The names the root's level binds: its property nodes, its `onlyIfAvailable` overrides and its wrappers.
	let rootBindingNames: Set<String>
	/// The names an alias of the mocked type, or a site of one of its holes, is bound apart from (`renamingAliases`):
	/// `rootBindingNames`, and the names of the flat received parameters, which an alias whose label one of them has
	/// would hide from the trees that receive it.
	let namesAliasesAreBoundApartFrom: Set<String>
}
