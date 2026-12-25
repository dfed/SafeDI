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
struct MockHomes: Sendable {
	/// One mocked type's home.
	struct Home: Sendable {
		let row: Int32
		let type: TypeDescription
		let mockAttributes: String
		/// The labels the row's function captures, which the home takes first and each call hands as `label: label`.
		let capturedLabels: [String]
		let capturedTypes: [TypeDescription]
		/// See `MockBuilderHome.typesDeclaredEscaping`.
		let typesDeclaredEscaping: Set<TypeDescription>
		/// Whether the row's function takes its configuration and nothing else of its own (`MockBuilderHome.ownParameters`), so
		/// a `mock()` of the type can be one call of the home (`ownHomeCall(of:fields:indent:)`).
		let takesOnlyItsConfiguration: Bool
		/// The text of the row's function the home is spelled from, which a world's reference must name to call it.
		let key: RowTextKey
	}

	/// The homes, by row.
	let homeByRow: [Int32: Home]
	/// The homes, by the type each is of: a type has at most one.
	let homeByType: [TypeDescription: Home]
	/// Each home's declaration, by row.
	let declarationByRow: [Int32: Declaration]
	/// The rows that may have a home before the pass lays any out, which these homes are spelled from.
	let table: Table

	/// A home's declaration: its text, a member of its type's extension, the rows of the homes it calls, and the names its
	/// text gives what a world's text would name otherwise, which the claims of a world restore
	/// (`MockHomeClaims.Home.renamed`).
	struct Declaration: Sendable {
		let text: String
		let calledRows: [Int32]
		/// The name of the local function each home call in the text replaces, in text order.
		let callNames: [String]
		/// The name of each function the text declares or calls through a home, by the text the function is spelled from.
		let functionNames: [RowTextKey: String]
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

/// What a test records of a `mock()` that calls homes, from which a review of changed expectations puts each home back as
/// the local function the `mock()` declared without homes (`restoreHomes` in the `review-expectation-diffs` skill): the
/// items of its body in order, `["S"]` for a statement, `["K", name]` for a function it keeps and `["R", name]` for one a
/// home stands for; the name of the function each home call in its text replaced, in text order; and, by name, each home
/// it reaches.
public struct MockHomeClaims: Codable, Equatable, Sendable {
	/// A home a `mock()` reaches, as the review puts it back.
	public struct Home: Codable, Equatable, Sendable {
		public init(type: String, home: String, declaration: String, captures: [String], calls: [String], renamed: [String: String]) {
			self.type = type
			self.home = home
			self.declaration = declaration
			self.captures = captures
			self.calls = calls
			self.renamed = renamed
		}

		/// The homed type, as its extension spells it.
		public let type: String
		/// The home's name.
		public let home: String
		/// The home's declaration, which another output may hold.
		public let declaration: String
		/// The labels the home takes before the function's own parameters.
		public let captures: [String]
		/// The name, in the home's text, of the function each home call in that text replaced, in text order.
		public let calls: [String]
		/// The name the `mock()` gives each name the home's text declares.
		public let renamed: [String: String]
	}

	public let order: [[String]]
	public let calls: [String]
	public let homes: [String: Home]
	/// How many items of the `mock()`'s body come before those `order` lists; every item after them is a statement.
	public var prefix: Int?
	/// Whether the `mock()` is one call of its own type's home (`MockHomes.ownHomeCall(of:fields:indent:)`), whose body the
	/// review writes out as the `mock()`'s, with each home that body calls put back as a local function.
	public var callsOwnHome: Bool?

	/// How many items of a `mock()`'s body `lines` hold: each line at the body's level that does not close an item.
	static func itemCount(of lines: [String]) -> Int {
		let level = "        "
		var count = 0
		for line in GeneratedCodeText.lines(of: lines.joined(separator: "\n")) where line.utf8.starts(with: level.utf8) && !line.utf8.dropFirst(level.utf8.count).starts(with: " ".utf8) && line != "\(level)}" {
			count += 1
		}
		return count
	}
}

extension MockHomes {
	/// Which of the module's rows may have a home, from what is known before the module's pass of rows lays any out: a
	/// row has one where its decision homes it (`MockWorldsSharing.homes(isDeclaredInModule:)`), no other row of its
	/// type has such a decision, it is an input of the pass, whose function exists, and each label it captures is
	/// captured under one type by every input that captures it (`TypeKeyBody.modulePassOfRows(_:)`). Rows are added in
	/// rounds (`adding(decisions:inputs:)`), each costing what it adds: a later row only takes homes away, where it gives
	/// a type a second homed row or a label a second type, and each type and label does so once.
	struct Table: Sendable {

		/// The home each row that may have one would be.
		private(set) var homeByRow = [Int32: MockBuilderHome]()

		private let calleesByRow: [[Int32]]
		private var reachingInputsByRow = [Int32: [Int32]]()
		private var placedRowsByInput = [Int32: [Int32]]()
		private var homingDecisionByRow = [Int32: MockBuilderHome]()
		private var homedRowsByType = [TypeDescription: [Int32]]()
		private var capturedLabelsByRow = [Int32: [String]]()
		private var rowsByCapturedLabel = [String: [Int32]]()
		private var typeSourcesByLabel = [String: Set<String>]()

	}
}

