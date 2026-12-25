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

/// A function a seam call's code declares that captures nothing of the code around it, which the root holding the call
/// can declare once, at its top, for every call that declares it (`RootFunctionHoisting`). Each call of another module's
/// seam declares the dispatchers of the seam's tree, and a call made inside a fill declares those of every seam it calls,
/// so a root that calls a seam from many places declared each dispatcher once per call. A fill that reads nothing of the
/// code around it is one too, so that the fills of a seam's places are declared once however many paths reach them.
struct RootFunctionRecord: Sendable {
	/// What the declaration is written as.
	enum Declaration: Sendable {
		/// A dispatcher's declaration as the call writes it after `key.indentation`, from its keyword on: without that
		/// indentation and the attributes `isSendable` adds (`ScopeGenerator.localFunctionPrefix`).
		case text(String)
		/// A fill's declaration, its attributes included, written after `inPlaceIndentation` where the call declares it. Its
		/// plan holds the root functions its tree declares, which the root declares where it declares the fill.
		case code(GeneratedCode, inPlaceIndentation: String)
		/// A fill's shared body (`ScopeGenerator.sharedFillBodyFunction`), which a root declares at its top, its tree in the
		/// type key's layout, laid out there once, only where two or more fills of the root call it. Where it does not, the
		/// fill writes the body in its own function (`FillBodyFunction.inPlace`), as a fill without a shared body is written.
		case fillBody(FillBodyFunction, inPlaceIndentation: String)
	}

	/// What the function's text is a function of within one root: two records of one root with equal keys have equal text.
	let key: RootFunctionKey
	/// The function's name, which the call allocates and nothing renames.
	let name: String
	let declaration: Declaration
	/// Whether the call declares the function `@Sendable nonisolated`.
	let isSendable: Bool
	/// The names of the root functions the text calls, which are declared with it or not at all.
	let calls: [String]
	/// The names of the root functions the declaration's code holds, in the order `RootFunctionHoisting.names(in:)` reaches
	/// them there, where the record was made with them listed (`listingRootFunctionsOfItsCode`): that walk then reads the
	/// list, not the code, so a fill whose tree holds a call holding a fill is not read again at each call around it.
	var rootFunctionNamesOfCode: [String]?

}

/// What a root function's text is a function of, within one root: the called seam, the level of its tree the function
/// returns the struct of, and what of the call around it the text reads. Nothing compares a dispatcher's text; the graph
/// fuzzer checks that equal keys give equal text. A fill's key holds its text.
public struct RootFunctionKey: Hashable, Sendable {
	/// The seam whose tree the function walks.
	let calledSeam: TypeDescription?
	/// The level's key (`ScopeGenerator.FillDispatcher.key`), which names the hole type and family the level is of.
	let level: String
	/// Whether the call declares the function `@Sendable nonisolated`.
	let isSendable: Bool
	/// The fills of the call the function holds the bodies of, by key.
	let inlinedFillKeys: Set<String>
	/// The fills of the call whose members are handed each payload field.
	let fillsTakingPayloadFields: Set<String>
	/// The types a parameter is declared `@escaping` for.
	let typesDeclaredEscaping: Set<TypeDescription>
	/// The labels a call inside a fill binds again beneath the call.
	let labelsHiddenByReenteringCalls: Set<String>
	/// For a dispatcher, the names of the functions its cases call, in case order: a case's target is named where its call
	/// declares it, so two calls of one level can hand a case to fills of two names. Empty for a fill, whose `text` names
	/// them.
	var calledFunctionNames: [String] = []
	/// The indentation the call writes the declaration after, which the body of every scope shares, and the root's
	/// statements too (`ScopeGenerator.rootStatementIndentation`). Empty for a fill, whose plan is indented where it is
	/// written.
	let indentation: String
	/// For a fill, its text without the root functions its plan holds: a fill's text is a function of its call's
	/// position in the root, which nothing else in the key names, so the key is the text itself. `nil` for a dispatcher.
	var text: String?

}

/// The function a fill that shares its body calls (`ScopeGenerator.sharedFillBodyFunction`): its declaration line and its body.
struct FillBodyFunction: Sendable {
	/// The function's declaration, from its attributes to its opening brace.
	let declaration: String
	let body: FillBodyLayout
	let isSendable: Bool
	/// The fill's call of the function, written in the fill where the root declares the function at its top.
	let call: GeneratedCode
	/// The fill's statements where the root does not declare the function, which only one fill of the root calls: the
	/// fill binds its fields and holds the body itself, as a fill that shares no body does.
	let inPlace: GeneratedCode

}

/// The statements of a fill's shared body: the tree of the fill, between what precedes it, `leading`, and what follows it,
/// `trailing`, in a function whose parameters are `outerDeclarations`.
struct FillBodyLayout: Sendable {
	let leading: [GeneratedCode]
	/// The tree as the type key lays it out.
	let tree: [GeneratedCode]
	/// The tree in the path key's layout: `tree` itself where its plan spells that layout, as the tree's does, and the
	/// engine's nested layout of it where it does not, as a node records place's does.
	let pathTree: [GeneratedCode]
	let outerDeclarations: [Property]
	let trailing: [GeneratedCode]

}
