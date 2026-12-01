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

/// What a filled call hands the calls inside its fills (step 3 of `lanes/node-records-fills/step3-interface.md`), as the
/// tree gathers it for a call's children (`ScopeGeneratorUnderConstruction.callFills`): the function of every fill and
/// dispatcher of the calls above by key, which an inner call's case targets by name where it reaches a level an enclosing
/// call reaches, and the structs each enclosing level function takes. Made from a call's finished records
/// (`FilledCallRecords.enclosingCalls(beneath:)`), it holds three dictionaries with an entry per fill and dispatcher of the
/// calls above, for as long as the records of the calls inside are made, and refers to no subtree.
struct EnclosingCalls: Sendable {
	/// No call encloses: a root's call that no fill holds.
	static let none = EnclosingCalls(functionNames: [:], carriedInnerScopes: [:])

	/// The function of each fill and dispatcher of the enclosing calls, by key.
	let functionNames: [String: String]
	/// The structs each level function of the enclosing calls takes, by its key.
	let carriedInnerScopes: [String: [ScopeGenerator.FillDispatcher.CarriedInnerScope]]

	/// The names of `functionNames`, which no function of a call inside takes.
	var names: Set<String> {
		Set(functionNames.values)
	}
}

extension FilledCallRecords {
	/// What the call hands the calls inside its fills, itself beneath `enclosing`: a nearer call's function of a key
	/// replaces a farther call's, as the nearer declaration hides the farther one.
	func enclosingCalls(beneath enclosing: EnclosingCalls) -> EnclosingCalls {
		var functionNames = enclosing.functionNames
		var carriedInnerScopes = enclosing.carriedInnerScopes
		for fill in fills {
			functionNames[fill.facts.key] = fill.functionName
		}
		for dispatcher in dispatchers {
			guard let name = dispatcherNames[dispatcher.key] else { continue }
			functionNames[dispatcher.key] = name
			carriedInnerScopes[dispatcher.key] = dispatcher.dispatcher.carriedInnerScopes
		}
		GenerationWork.record(functionNames.count, by: .gatheringFillsOfACall)
		return EnclosingCalls(functionNames: functionNames, carriedInnerScopes: carriedInnerScopes)
	}
}
