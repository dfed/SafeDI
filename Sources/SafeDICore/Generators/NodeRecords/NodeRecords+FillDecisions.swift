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

/// What a root's seam call decides of its fills and dispatchers before any is spelled (step 3, row 4 of
/// `lanes/node-records-fills/step3-interface.md`): which are `@Sendable`, which fills a dispatcher's case holds in place of
/// calling the fill's function, which dispatchers capture the caller's declarations, and which the root may declare once
/// for every call. Each is keyed by fill or dispatcher key, never by a name. Made from the fills' facts and the call's
/// dispatchers, as the tree decides them in `ScopeGenerator.statements(of:leadingMemberWhitespace:)`, with what the calls
/// inside its fills refer to of them by name (`FillReferences`); only for a call no fill encloses.
struct FillEmissionDecisions: Sendable, Equatable {
	/// The fills and dispatchers whose function is `@Sendable`.
	let sendableKeys: Set<String>
	/// The fills a dispatcher's case holds in place of calling the fill's function.
	let inlinedFillKeys: Set<String>
	/// The fills the root may declare once for every call: those whose text is a function of what they are handed alone
	/// (`ScopeGenerator.sharesFillBody(handedParameterFields:)`).
	let rootFunctionFillKeys: Set<String>
	/// The dispatchers the root may declare once for every call: those that capture nothing of the call.
	let rootFunctionDispatcherKeys: Set<String>
	/// The dispatchers that hand a target a declaration of the caller's scope, which the root function's text would not.
	let capturingDispatcherKeys: Set<String>

}
