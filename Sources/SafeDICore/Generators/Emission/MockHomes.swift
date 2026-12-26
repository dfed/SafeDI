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

/// The home of each mocked type the module's pass of rows lays out (`MockWorldsSharing.homes()`): a `static func` in the
/// type's own extension that builds the type as each `mock()` of the module builds it, which every `mock()` and every
/// other home calls in place of declaring the row's function. A home takes what the row's function captured, then the
/// function's own parameters, and holds the function's body beneath the functions of the rows it calls that are no home.
///
/// Holds each home's declaration, made once per module before any world is lowered, so that every world calls one text:
/// what it holds lives as long as the module's mock generation. Work: each home visits the rows it holds once, so the
/// module's homes visit at most the rows times the homes that reach each (an unmocked row two homes reach is written in
/// both, as the design accepts), and each world visits its references once.
enum MockHomes {
	/// A home's declaration: its text, a member of its type's extension, the rows of the homes it calls, and the names its
	/// text gives what a world's text would name otherwise, which the claims of a world restore
	/// (`MockHomeClaims.Home.renamed`).
	struct Declaration: Sendable {
		let text: String
		let calledRows: [Int32]
		/// The name of the local function each home call in the text replaces, in text order.
		/// The name of each function the text declares or calls through a home, by the text the function is spelled from.
		/// The rows whose text the declaration spells: the home's own row, then each row it declares as a local function, in
		/// the order it declares them. The file that hosts the home imports what these rows need imported themselves.
		let heldRows: [Int32]
	}

	/// The same, for a home that spells `homeAttributes`.
	static func may(callFromAttributes callerAttributes: String, homeAttributes: String) -> Bool {
		homeAttributes == callerAttributes
	}

	/// The same, of the homes whose types are `typeByRow`'s and whose declarations are `declarationByRow`'s.
	static func declarationsByHost(callers: [(host: TypeDescription, calledRows: [Int32])], selfHostedTypes: [TypeDescription], typeByRow: [Int32: TypeDescription], declarationByRow: [Int32: Declaration]) -> [TypeDescription: [(type: TypeDescription, text: String, rows: [Int32])]] {
		let selfHosted = Set(selfHostedTypes)
		var hostByRow = [Int32: TypeDescription]()
		var queue = [Int32]()
		var next = 0
		func host(_ row: Int32, by candidate: TypeDescription) {
			guard hostByRow[row] == nil, let type = typeByRow[row], declarationByRow[row] != nil else { return }
			hostByRow[row] = selfHosted.contains(type) ? type : candidate
			queue.append(row)
		}
		func hostingCalls() {
			while next < queue.count {
				let row = queue[next]
				next += 1
				guard let parentHost = hostByRow[row], let declaration = declarationByRow[row] else { continue }
				for called in declaration.calledRows {
					host(called, by: parentHost)
				}
			}
		}
		var reached = Set<Int32>()
		var pendingReached = callers.flatMap(\.calledRows)
		while let row = pendingReached.popLast() {
			guard reached.insert(row).inserted else { continue }
			pendingReached += declarationByRow[row]?.calledRows ?? []
		}
		// A type has at most one home.
		let rowByType = Dictionary(reached.compactMap { row in typeByRow[row].map { ($0, row) } }, uniquingKeysWith: min)
		for type in selfHostedTypes {
			guard let row = rowByType[type] else { continue }
			host(row, by: type)
		}
		hostingCalls()
		var calledByHome = Set<Int32>()
		for row in queue {
			calledByHome.formUnion(declarationByRow[row]?.calledRows ?? [])
		}
		for caller in callers {
			for row in caller.calledRows where !calledByHome.contains(row) {
				host(row, by: caller.host)
			}
		}
		hostingCalls()
		for caller in callers {
			for row in caller.calledRows {
				host(row, by: caller.host)
			}
		}
		hostingCalls()
		var textsByHost = [TypeDescription: [(type: TypeDescription, text: String, rows: [Int32])]]()
		for row in queue {
			guard let type = typeByRow[row], let declaration = declarationByRow[row], let host = hostByRow[row] else { continue }
			textsByHost[host, default: []].append((type: type, text: declaration.text, rows: declaration.heldRows))
		}
		return textsByHost.mapValues { $0.sorted { $0.type < $1.type } }
	}
}

extension MockHomes {
}

