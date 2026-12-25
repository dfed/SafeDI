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

/// The level functions a call of another module's public mock declares (`PublicMockLevelFunctions`), as values the engine
/// spells: every decision of a function's text is a field, so the spelling reads no text but the bodies of the fills it
/// inlines, which are the fills' own, and the names, which are allocated apart from the records.
struct LevelFunctionRecords: Hashable, Sendable {
	/// The functions, in the order the call first reaches them.
	let functions: [LevelFunctionRecord]
	/// The name of each function, by its index in `functions`.
	let functionNames: [String]
	/// The name of each fill a member calls, by the fill's key.
	let fillNames: [String: String]

}

/// One level function: the level's builder struct it returns, what it takes, and a member per case of its level.
struct LevelFunctionRecord: Hashable, Sendable {
	/// The key of the dispatcher whose level the function is.
	let dispatcherKey: String
	/// The level's builder struct.
	let builderType: TypeDescription
	let isSendable: Bool
	/// The struct of each of the caller's levels the function takes, under its `up` name, typed as this level's struct
	/// carrying it (`FillDispatcher.carried(_:through:)`).
	let carriedInnerScopes: [Parameter]
	/// The values the function takes, by label, each typed as a function's parameter spells it.
	let parameters: [Parameter]
	let members: [LevelMember]

	/// A parameter: its label and the type its declaration spells.
	struct Parameter: Hashable, Sendable {
		let label: String
		let type: TypeDescription
	}
}

/// What a member of a level function's struct holds for one case of the level (`PublicMockLevelFunctions.Member`).
enum LevelMember: Hashable, Sendable {
	/// The fill of the case's place, by the fill's key, handed each value it takes beside the payload, in `form`.
	case fill(caseName: String, fillKey: String, arguments: [LevelArgument], form: FillForm)
	/// The function of the level the case leads to, by its index, handed each value it takes.
	case level(caseName: String, functionIndex: Int, arguments: [LevelArgument])
	/// The re-entry of a level function an enclosing call declares, by its name, handed the values the re-entering call
	/// reads of its own scope, spelled until calls inside fills are planned, and the structs of the caller's levels.
	case reentry(caseName: String, functionName: String, spelledArguments: [String], carriedArguments: [LevelArgument])

	/// How a member holds a fill.
	enum FillForm: Hashable, Sendable {
		/// The fill's body inlined, binding the case's payload as `scope` where the body reads it.
		case inlined(bindsScope: Bool)
		/// A call of the fill handed each of these payload fields by label.
		case takesPayloadFields(payloadLabels: [String])
		/// A call of the fill handed the payload where the case carries one.
		case called(carriesPayload: Bool)
	}
}

/// A value a member hands on (`PublicMockLevelFunctions.Argument`): the label of the parameter it is handed under, and
/// where the member reads it.
struct LevelArgument: Hashable, Sendable {
	let label: String
	/// The payload's field of the label, or the function's own parameter.
	let readsPayload: Bool
	/// Whether the member hands the instance of the `LazilyInstantiated` it reads: the routes bind the wrapper where the
	/// target reads the value.
	let readsInstance: Bool
	/// For the struct of a level of the caller's that a fill inside a fill of the call is handed, the name the function takes
	/// the struct of its own level under, whose member for the case returns it.
	let carriedUpName: String?

}

