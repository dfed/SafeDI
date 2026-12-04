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
import SwiftSyntax

/// One definition of "these two mocks are the same program" (the harness audit of 2026-12-01, section 6.1), computed from
/// parsed Swift. Both `mock()`s run on symbols with every local function and home inlined, so where a function is declared,
/// and whether it captures a value or is handed it, is not seen; each run records its constructions, member calls and
/// reads, calls of the overrides its caller supplies and `if let`s on them, in Swift's order; the two runs must record
/// the same events one by one, their instances paired one to one, and every pair of builders they hand on must do so
/// again when invoked with the same fresh arguments, compared once per pattern of what they capture. Generated names are
/// never compared as strings. A text the comparator cannot read, or a proof past its limits, is a harness fault, never a
/// difference.
public enum MockProgramComparison {
	public enum Verdict: Equatable, Sendable, CustomStringConvertible {
		case equal
		case different(String)
		case harnessFault(String)

		public var description: String {
			switch self {
			case .equal: "EQUAL"
			case let .different(reason): "DIFFERENT: \(reason)"
			case let .harnessFault(reason): "HARNESS FAULT: \(reason)"
			}
		}
	}

	/// The most builder pairs a comparison compares before it gives up.
	static let builderPairLimit = 20_000

	/// The deepest nesting of builders handed on that a builder pair's key spells out.
	static let builderKeyDepthLimit = 8

	/// What of the two texts' declarations (`MockProgramText.declarationTexts`) must be alike before the two runs are
	/// compared.
	public enum DeclarationComparison: Sendable {
		/// Every declaration as written.
		case wholeText
		/// Only what the mock's callers read (`MockProgramText.surfaceTexts`): a public mock root's `mock()` declarations,
		/// and its `SafeDIOverrides` and configurations without private members, bodies or the order of their members. Its
		/// other text may change; the runs judge its values.
		case callersView
	}

	/// Compares the records' mock with the walk's: each a root's mock file and the files of the homes it calls.
	/// - Parameter acceptsEnteredPlaces: The form whose declaration of the entered places is exactly `lines`, or `nil`.
	/// - Parameter declarations: What of the two texts' declarations must be alike.
	public static func compare(
		records: (root: String, homes: [String]),
		walk: (root: String, homes: [String]),
		acceptsEnteredPlaces: @escaping @Sendable ([String]) -> MockProgramEnteredFormName? = MockProgramEnteredPlaces.form(declaredBy:),
		declarations: DeclarationComparison = .wholeText,
	) -> Verdict {
		comparedNotingGains(records: records, walk: walk, acceptsEnteredPlaces: acceptsEnteredPlaces, keepingCalledLines: false, declarations: declarations).verdict
	}

	/// Compares the module-level configurations of public mocks (`struct __safeDI_<Module>_<Type>_MockConfiguration`) that
	/// two outputs of one module declare, as another module's callers read them (`MockProgramText.surfaceText(of:)`): the
	/// same configurations, each with the same fields, initializers and other non-private members. A verdict's "records"
	/// is `records` and its "walk" `walk`.
	public static func compareConfigurations(records: String, walk: String) -> Verdict {
		func surfaces(of text: String) -> [String: String]? {
			let file = MockProgramText.parsed(text)
			guard !file.hasError else { return nil }
			var surfaces = [String: String]()
			for item in file.statements {
				guard let structure = item.item.as(StructDeclSyntax.self), structure.name.text.hasSuffix("_MockConfiguration") else { continue }
				surfaces[structure.name.text] = MockProgramText.surfaceText(of: DeclSyntax(structure))
			}
			return surfaces
		}
		guard let recordsSurfaces = surfaces(of: records) else { return .harnessFault("records: the configurations do not parse") }
		guard let walkSurfaces = surfaces(of: walk) else { return .harnessFault("walk: the configurations do not parse") }
		for name in Set(recordsSurfaces.keys).union(walkSurfaces.keys).sorted() {
			switch (recordsSurfaces[name], walkSurfaces[name]) {
			case let (recordsSurface?, walkSurface?):
				guard recordsSurface == walkSurface else { return .different("the records declare \(recordsSurface) against \(walkSurface)") }
			case (_?, nil):
				return .different("only the records declare \(name)")
			case (nil, _?), (nil, nil):
				return .different("only the walk declares \(name)")
			}
		}
		return .equal
	}

	/// Compares one root's shipped mock in two releases, overrides included, as `compare` does: each side is the root's
	/// mock file, the files of the homes it calls, and every production file of its build, whose initializers run inlined
	/// where the mock constructs a type with an initializer's labels (a seam's, as its caller calls it). A verdict's
	/// "records" is `first` and its "walk" `second`.
	public static func compareReleases(
		first: (root: String, homes: [String], production: [String]),
		second: (root: String, homes: [String], production: [String]),
	) -> Verdict {
		let firstProduction: [String]
		let secondProduction: [String]
		do {
			firstProduction = try first.production.map { try MockProgramText.productionAsHomes($0).text }
			secondProduction = try second.production.map { try MockProgramText.productionAsHomes($0).text }
		} catch {
			return .harnessFault("production: \(error)")
		}
		return compare(records: (first.root, first.homes + firstProduction), walk: (second.root, second.homes + secondProduction))
	}

	/// Compares two releases' production programs: `first` and `second` are every production file of a build (every
	/// module's, so that a seam's initializer runs inlined where its caller calls it). Each user-callable initializer, one
	/// whose labels name no `__safeDI_` parameter, runs on symbols for its arguments, with every initializer the files
	/// declare inlined and every type only generated code names (a seam's carrier) read as the values it holds; the two
	/// runs must make the same instances in the same order and hand on builders that do so again, as `compare` asks of
	/// two mocks. A verdict's "records" is `first` and its "walk" `second`. One verdict per initializer, in key order.
	public static func compareProduction(first: [String], second: [String]) -> [(root: String, verdict: Verdict)] {
		let firstRead = Result { try first.map(MockProgramText.productionAsHomes) }
		let secondRead = Result { try second.map(MockProgramText.productionAsHomes) }
		let firstFiles: [(text: String, roots: [MockProgramText.ProductionRoot])]
		let secondFiles: [(text: String, roots: [MockProgramText.ProductionRoot])]
		switch (firstRead, secondRead) {
		case let (.success(firstValue), .success(secondValue)):
			firstFiles = firstValue
			secondFiles = secondValue
		case let (.failure(error), _):
			return [("every root", .harnessFault("first: \(error)"))]
		case let (_, .failure(error)):
			return [("every root", .harnessFault("second: \(error)"))]
		}
		let firstRoots = Dictionary(firstFiles.flatMap(\.roots).map { ($0.key, $0) }, uniquingKeysWith: { earlier, _ in earlier })
		let secondRoots = Dictionary(secondFiles.flatMap(\.roots).map { ($0.key, $0) }, uniquingKeysWith: { earlier, _ in earlier })
		return Set(firstRoots.keys).union(secondRoots.keys).sorted().map { key in
			switch (firstRoots[key], secondRoots[key]) {
			case let (firstRoot?, secondRoot?):
				guard firstRoot == secondRoot else { return (key, .different("the parameters of \(key) differ in type")) }
				return (key, compare(records: (firstRoot.callingText, firstFiles.map(\.text)), walk: (secondRoot.callingText, secondFiles.map(\.text))))
			case (_?, nil):
				return (key, .different("only the first declares \(key)"))
			case (nil, _?), (nil, nil):
				return (key, .different("only the second declares \(key)"))
			}
		}
	}

	/// Marks a line of the notes a comparison gathers as the line of a root-file function the records' run called.
	private static let calledLinePrefix = "\u{0}called "

	/// Marks a line of the notes a comparison gathers as an override field and the runs that read it.
	private static let overrideFieldPrefix = "\u{0}field "

	/// A field of the overrides a `mock()`'s caller supplies, and whether each run read it: a field neither run reads is
	/// one the comparison never judged, since every value its caller could supply is ignored alike.
	public struct OverrideField: Equatable, Sendable, CustomStringConvertible {
		/// The `mock()` of a public mock's tiers, from 0.
		public let mock: Int
		/// The field's path from `safeDIOverrides`: a field of `SafeDIOverrides`, or one of a configuration a run read.
		public let path: String
		public let readByRecords: Bool
		public let readByWalk: Bool

		public init(mock: Int, path: String, readByRecords: Bool, readByWalk: Bool) {
			self.mock = mock
			self.path = path
			self.readByRecords = readByRecords
			self.readByWalk = readByWalk
		}

		public var description: String {
			"mock() \(mock + 1) \(path): " + (readByRecords ? (readByWalk ? "read by both" : "read by the records only") : (readByWalk ? "read by the walk only" : "read by neither"))
		}
	}

	/// `compare(records:walk:acceptsEnteredPlaces:)`, with a line for each place the records' builder function gains
	/// attributes over the walk's, naming the clauses of the attribute condition it passed, and the lines of the functions of
	/// the records' root file its run called (of every `mock()` it compared).
	public static func comparedNotingReach(
		records: (root: String, homes: [String]),
		walk: (root: String, homes: [String]),
	) -> (verdict: Verdict, gains: [String], calledRootFunctionLines: [Int], overrideFields: [OverrideField]) {
		let (verdict, notes) = comparedNotingGains(records: records, walk: walk, keepingCalledLines: true)
		let called = notes.compactMap { $0.hasPrefix(calledLinePrefix) ? Int($0.dropFirst(calledLinePrefix.count)) : nil }
		let overrideFields = notes.compactMap { note -> OverrideField? in
			guard note.hasPrefix(overrideFieldPrefix) else { return nil }
			let parts = note.dropFirst(overrideFieldPrefix.count).split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
			guard parts.count == 4, let mock = Int(parts[0]) else { return nil }
			return OverrideField(mock: mock, path: parts[1], readByRecords: parts[2] == "1", readByWalk: parts[3] == "1")
		}
		return (verdict, notes.filter { !$0.hasPrefix(calledLinePrefix) && !$0.hasPrefix(overrideFieldPrefix) }, Array(Set(called)).sorted(), overrideFields)
	}

	public static func comparedNotingGains(
		records: (root: String, homes: [String]),
		walk: (root: String, homes: [String]),
		acceptsEnteredPlaces: @escaping @Sendable ([String]) -> MockProgramEnteredFormName? = MockProgramEnteredPlaces.form(declaredBy:),
	) -> (verdict: Verdict, gains: [String]) {
		comparedNotingGains(records: records, walk: walk, acceptsEnteredPlaces: acceptsEnteredPlaces, keepingCalledLines: false)
	}

	/// Whether the records' mock, with no override supplied, makes the root's instances in the order its production
	/// initializer does: entry 35 of the approved differences holds only where it does. The production text is the root's
	/// generated production file; its initializer, which ends in `self.init(…)`, runs as a `mock()` that returns the root.
	/// The records' run binds `safeDIOverrides` to the default configuration, so every `if let` on an override takes its
	/// `else`.
	public static func compareWithProduction(
		records: (root: String, homes: [String]),
		production: String,
		acceptsEnteredPlaces: @escaping @Sendable ([String]) -> MockProgramEnteredFormName? = MockProgramEnteredPlaces.form(declaredBy:),
	) -> Verdict {
		let productionMock: String
		do {
			productionMock = try MockProgramText.productionInitializerAsMock(production, rootTypeOf: records.root)
		} catch {
			return .harnessFault("production: \(error)")
		}
		return switch comparedNotingGains(records: records, walk: (productionMock, []), acceptsEnteredPlaces: acceptsEnteredPlaces, keepingCalledLines: false, againstProduction: true).verdict {
		case .equal: .equal
		case let .different(reason): .different(reason.replacingOccurrences(of: " against walk ", with: " against production ").replacingOccurrences(of: "walk’s text", with: "production’s text"))
		case let .harnessFault(reason): .harnessFault(reason)
		}
	}

	private static func comparedNotingGains(
		records: (root: String, homes: [String]),
		walk: (root: String, homes: [String]),
		acceptsEnteredPlaces: @escaping @Sendable ([String]) -> MockProgramEnteredFormName? = MockProgramEnteredPlaces.form(declaredBy:),
		keepingCalledLines: Bool,
		againstProduction: Bool = false,
		declarations: DeclarationComparison = .wholeText,
	) -> (verdict: Verdict, gains: [String]) {
		// The run inlines every call, so a cycle's builders called eagerly nest as deep as `MockProgramRun.callDepthLimit`
		// before it gives up: deeper than a test thread's stack holds. The comparison runs on a thread of its own with room.
		let verdict = ComparisonOutcome()
		let finished = DispatchSemaphore(value: 0)
		let thread = Thread {
			verdict.set(comparing(records: records, walk: walk, acceptsEnteredPlaces: acceptsEnteredPlaces, againstProduction: againstProduction, declarations: declarations))
			finished.signal()
		}
		thread.stackSize = 1 << 30
		thread.start()
		finished.wait()
		let result = verdict.value ?? (.harnessFault("the comparison gave no verdict"), [])
		return keepingCalledLines ? result : (result.verdict, result.gains.filter { !$0.hasPrefix(calledLinePrefix) && !$0.hasPrefix(overrideFieldPrefix) })
	}

	private static func comparing(
		records: (root: String, homes: [String]),
		walk: (root: String, homes: [String]),
		acceptsEnteredPlaces: @escaping ([String]) -> MockProgramEnteredFormName?,
		againstProduction: Bool,
		declarations: DeclarationComparison,
	) -> (verdict: Verdict, gains: [String]) {
		let accepts: ([String]) -> MockProgramEnteredForm? = { lines in
			acceptsEnteredPlaces(lines).map { $0 == .plain ? .plain : .sendableBesidePlain }
		}
		// A public mock declares a `mock()` for each access tier: each is compared with the other side's of its place.
		var mockIndex = 0
		var gains = [String]()
		while true {
			let (verdict, mockCount, mockGains) = comparing(records: records, walk: walk, accepts: accepts, mockIndex: mockIndex, againstProduction: againstProduction, declarations: declarations)
			// Production builds the root one way: the first `mock()` stands for every tier's.
			guard !againstProduction else { return (verdict, mockGains) }
			// A note for the harness (`\u{0}`) names its `mock()` itself.
			gains += mockGains.map { mockIndex > 0 && !$0.hasPrefix("\u{0}") ? "mock() \(mockIndex + 1): \($0)" : $0 }
			guard verdict == .equal, let mockCount, mockIndex + 1 < mockCount else {
				guard mockIndex > 0 else { return (verdict, gains) }
				return switch verdict {
				case .equal: (.equal, gains)
				case let .different(reason): (.different("mock() \(mockIndex + 1): \(reason)"), gains)
				case let .harnessFault(reason): (.harnessFault("mock() \(mockIndex + 1): \(reason)"), gains)
				}
			}
			mockIndex += 1
		}
	}

	private static func comparing(
		records: (root: String, homes: [String]),
		walk: (root: String, homes: [String]),
		accepts: @escaping ([String]) -> MockProgramEnteredForm?,
		mockIndex: Int,
		againstProduction: Bool,
		declarations: DeclarationComparison,
	) -> (Verdict, mockCount: Int?, gains: [String]) {
		let firstRead = Result { try MockProgramText(rootText: records.root, homeTexts: records.homes, acceptsEnteredPlaces: accepts, mockIndex: mockIndex) }
		let secondRead = Result { try MockProgramText(rootText: walk.root, homeTexts: walk.homes, acceptsEnteredPlaces: accepts, mockIndex: mockIndex) }
		let first: MockProgramText
		let second: MockProgramText
		switch (firstRead, secondRead) {
		case let (.success(firstText), .success(secondText)):
			first = firstText
			second = secondText
		case let (.failure(error), .success):
			return ((error as? MockProgramFault)?.isTextDefect == true ? .different("records’ text: \(error)") : .harnessFault("records: \(error)"), nil, [])
		case let (.success, .failure(error)):
			return ((error as? MockProgramFault)?.isTextDefect == true ? .different("walk’s text: \(error)") : .harnessFault("walk: \(error)"), nil, [])
		case let (.failure(error), .failure):
			return (.harnessFault("records: \(error)"), nil, [])
		}
		guard againstProduction || first.mockCount == second.mockCount else {
			return (.different("the records declare \(first.mockCount) mock() against \(second.mockCount)"), nil, [])
		}
		let (firstDeclarations, secondDeclarations) = switch declarations {
		case .wholeText: (first.declarationTexts, second.declarationTexts)
		case .callersView: (first.surfaceTexts, second.surfaceTexts)
		}
		for (firstText, secondText) in zip(firstDeclarations, secondDeclarations) where !againstProduction && firstText != secondText {
			return (.different("the extensions declare \(firstText.prefix(80)) against \(secondText.prefix(80))"), nil, [])
		}
		guard againstProduction || firstDeclarations.count == secondDeclarations.count else {
			return (.different("the extensions declare \(firstDeclarations.count) members against \(secondDeclarations.count)"), nil, [])
		}
		var proof = Proof(first: MockProgramRun(homes: first.homes), second: MockProgramRun(homes: second.homes))
		proof.firstTakesNoOverride = againstProduction
		// Both runs read one table of defaults, from both sides' declarations: a field whose defaults differ by text reads
		// as one value both sides share, and only an edit that replaces the read with another value tells them apart.
		var fieldDefaults = [String: MockProgramExpression?]()
		for (name, defaults) in first.fieldDefaults.merging(second.fieldDefaults, uniquingKeysWith: { $0 + $1 }) {
			fieldDefaults[name] = Set(defaults.map(\.text)).count == 1 ? defaults.first?.expression : .some(nil)
		}
		proof.first.fieldDefaults = fieldDefaults
		proof.second.fieldDefaults = fieldDefaults
		proof.first.detachesLazyBuilds = !againstProduction
		proof.second.detachesLazyBuilds = !againstProduction
		proof.first.scopeBuilderFields = first.scopeBuilderFields
		proof.second.scopeBuilderFields = second.scopeBuilderFields
		proof.firstMockIsolation = first.mockIsolation
		proof.secondMockIsolation = second.mockIsolation
		do {
			let verdict = try proof.run(first, second)
			// Every field of either side's `SafeDIOverrides`, and every field beneath one that either run read.
			let prefix = "safeDIOverrides."
			let declaredFields = Set(first.overridesFieldTypes.keys).union(second.overridesFieldTypes.keys).map { prefix + $0 }
			let readFields = proof.first.readInputs.union(proof.second.readInputs).filter { $0.hasPrefix(prefix) }
			let fieldLines = Set(declaredFields).union(readFields).sorted().map { path in
				Self.overrideFieldPrefix + "\(mockIndex)\t\(path.dropFirst(prefix.count))\t\(proof.first.readInputs.contains(path) ? 1 : 0)\t\(proof.second.readInputs.contains(path) ? 1 : 0)"
			}
			return (verdict, first.mockCount, proof.gains + proof.first.calledRootFunctionLines.sorted().map { Self.calledLinePrefix + String($0) } + fieldLines)
		} catch let fault as MockProgramFault {
			return (.harnessFault(fault.description), nil, [])
		} catch {
			return (.harnessFault("\(error)"), nil, [])
		}
	}

	private struct Difference: Error {
		let reason: String
	}

	private struct Proof {
		var first: MockProgramRun
		var second: MockProgramRun
		var firstToSecond = [Int: Int]()
		var secondToFirst = [Int: Int]()
		var firstLazyToSecond = [Int: Int]()
		var secondLazyToFirst = [Int: Int]()
		/// Each pair of lazy cells related, with the place, whose instances are related once both runs are done.
		var pairedLazyCells = [(Int, Int, String)]()
		var pendingBuilders = [(Int, Int)]()
		var comparedKeys = Set<String>()
		var invocations = 0
		var firstMockIsolation = "nonisolated"
		var secondMockIsolation = "nonisolated"
		/// Whether the records' `safeDIOverrides` is the default configuration rather than a symbol: production's order.
		var firstTakesNoOverride = false
		/// A line for each place the records' builder function gains attributes over the walk's and passes the condition.
		var gains = [String]()

		init(first: MockProgramRun, second: MockProgramRun) {
			self.first = first
			self.second = second
		}

		mutating func run(_ firstText: MockProgramText, _ secondText: MockProgramText) throws -> Verdict {
			let firstScope = first.newScope(parent: nil)
			let secondScope = second.newScope(parent: nil)
			for parameter in firstText.mockParameters {
				firstScope.bindings[parameter.name] = .value(firstTakesNoOverride && parameter.name == "safeDIOverrides" ? .defaultConfiguration : .symbol(parameter.name))
			}
			for parameter in secondText.mockParameters {
				secondScope.bindings[parameter.name] = .value(.symbol(parameter.name))
			}
			for (field, type) in firstText.overridesFieldTypes {
				first.declaredTypes[.symbol("safeDIOverrides." + field)] = [type]
			}
			for (field, type) in secondText.overridesFieldTypes {
				second.declaredTypes[.symbol("safeDIOverrides." + field)] = [type]
			}
			do {
				let (firstResult, secondResult) = try both(
					{ try $0.run(firstText.mockBody, in: firstScope, implicitlyReturningLastExpression: firstText.mockBody.count == 1) },
					{ try $0.run(secondText.mockBody, in: secondScope, implicitlyReturningLastExpression: secondText.mockBody.count == 1) },
				)
				if let conflict = first.typeConflicts.first, second.typeConflicts.isEmpty {
					throw Difference(reason: "records " + conflict)
				}
				if let conflict = second.typeConflicts.first, first.typeConflicts.isEmpty {
					throw Difference(reason: "walk " + conflict)
				}
				try matchEvents(first.events[...], second.events[...])
				guard let firstResult, let secondResult else { throw Difference(reason: "a mock() returns no value") }
				try relate(firstResult, secondResult, at: "the value mock() returns")
				while let (firstBuilder, secondBuilder) = pendingBuilders.popLast() {
					try compareBuilders(firstBuilder, secondBuilder)
				}
				// A cell holds the instance its first read made: two cells alike in code stand for one value only where, once
				// both runs are done, both made it and made the same one, or neither did. A read can come after the cell is
				// handed on, so this waits until every instance is paired.
				for (firstCell, secondCell, place) in pairedLazyCells {
					switch (first.lazyInstances[firstCell], second.lazyInstances[secondCell]) {
					case let (firstInstance?, secondInstance?):
						try relate(firstInstance, secondInstance, at: place)
					case (nil, nil):
						break
					case (_?, nil), (nil, _?):
						throw Difference(reason: place + ": made on one side and not the other")
					}
				}
			} catch let difference as Difference {
				return .different(difference.reason)
			}
			return .equal
		}

		/// Runs `firstWork` on the records' run and `secondWork` on the walk's. Where only one side's text is wrong
		/// (`MockProgramFault.isTextDefect`), the two differ; any other fault is the harness's.
		private mutating func both<Result>(
			_ firstWork: (inout MockProgramRun) throws -> Result,
			_ secondWork: (inout MockProgramRun) throws -> Result,
		) throws -> (Result, Result) {
			let firstResult = Swift.Result { try firstWork(&first) }
			let secondResult = Swift.Result { try secondWork(&second) }
			switch (firstResult, secondResult) {
			case let (.success(firstValue), .success(secondValue)):
				return (firstValue, secondValue)
			case let (.failure(error), .success):
				guard let fault = error as? MockProgramFault, fault.isTextDefect else { throw error }
				throw Difference(reason: "records’ text: \(fault)")
			case let (.success, .failure(error)):
				guard let fault = error as? MockProgramFault, fault.isTextDefect else { throw error }
				throw Difference(reason: "walk’s text: \(fault)")
			case let (.failure(error), .failure):
				throw error
			}
		}

		private func describe(_ event: MockProgramEvent) -> String {
			switch event {
			case let .construct(type, labels, _, _, line): "line \(line): \(type)(\(labels.map { ($0 ?? "_") + ":" }.joined()))"
			case let .callMember(_, member, labels, _, _, line): "line \(line): .\(member)(\(labels.map { ($0 ?? "_") + ":" }.joined()))"
			case let .readMember(_, member, _, line): "line \(line): .\(member)"
			case let .callInput(input, labels, _, _, line): "line \(line): \(input)(\(labels.map { ($0 ?? "_") + ":" }.joined()))"
			case let .branch(input, _, _, _, _, _, line): "line \(line): if let … = \(input)"
			}
		}

		/// Matches two runs' events one by one, pairing the instances they make.
		mutating func matchEvents(_ firstEvents: ArraySlice<MockProgramEvent>, _ secondEvents: ArraySlice<MockProgramEvent>) throws {
			for (firstEvent, secondEvent) in zip(firstEvents, secondEvents) {
				let place = "records \(describe(firstEvent)) against walk \(describe(secondEvent))"
				switch (firstEvent, secondEvent) {
				case let (.construct(firstType, firstLabels, firstArguments, firstInstance, _), .construct(secondType, secondLabels, secondArguments, secondInstance, _)):
					guard firstType == secondType, firstLabels == secondLabels else { throw Difference(reason: place) }
					try relate(firstArguments, secondArguments, at: place)
					try pair(firstInstance, secondInstance, at: place)
				case let (.callMember(firstBase, firstMember, firstLabels, firstArguments, firstInstance, _), .callMember(secondBase, secondMember, secondLabels, secondArguments, secondInstance, _)):
					guard firstMember == secondMember, firstLabels == secondLabels else { throw Difference(reason: place) }
					try relate(firstBase, secondBase, at: place)
					try relate(firstArguments, secondArguments, at: place)
					try pair(firstInstance, secondInstance, at: place)
				case let (.readMember(firstBase, firstMember, firstInstance, _), .readMember(secondBase, secondMember, secondInstance, _)):
					guard firstMember == secondMember else { throw Difference(reason: place) }
					try relate(firstBase, secondBase, at: place)
					try pair(firstInstance, secondInstance, at: place)
				case let (.callInput(firstInput, firstLabels, firstArguments, firstInstance, _), .callInput(secondInput, secondLabels, secondArguments, secondInstance, _)):
					guard firstInput == secondInput, firstLabels == secondLabels else { throw Difference(reason: place) }
					try relate(firstArguments, secondArguments, at: place)
					try pair(firstInstance, secondInstance, at: place)
				case let (.branch(firstInput, firstThen, firstThenResult, firstElse, firstElseResult, firstInstance, _), .branch(secondInput, secondThen, secondThenResult, secondElse, secondElseResult, secondInstance, _)):
					guard firstInput == secondInput else { throw Difference(reason: place) }
					try matchEvents(firstThen[...], secondThen[...])
					try relate(firstThenResult, secondThenResult, at: place + ", where it is present")
					try matchEvents(firstElse[...], secondElse[...])
					try relate(firstElseResult, secondElseResult, at: place + ", where it is not")
					try pair(firstInstance, secondInstance, at: place)
				case (.construct, _), (.callMember, _), (.readMember, _), (.callInput, _), (.branch, _):
					throw Difference(reason: place)
				}
			}
			guard firstEvents.count == secondEvents.count else {
				let extra = firstEvents.count > secondEvents.count
					? "records \(describe(firstEvents[firstEvents.startIndex + secondEvents.count])), which the walk does not do"
					: "walk \(describe(secondEvents[secondEvents.startIndex + firstEvents.count])), which the records do not do"
				throw Difference(reason: extra)
			}
		}

		mutating func pair(_ firstInstance: Int, _ secondInstance: Int, at place: String) throws {
			guard firstToSecond[firstInstance] == nil, secondToFirst[secondInstance] == nil else { throw Difference(reason: place + " pairs an instance twice") }
			let firstFunction = first.functionOfInstance[firstInstance]
			let secondFunction = second.functionOfInstance[secondInstance]
			try checkAttributes(firstFunction, secondFunction, at: place + ", made in a function that is \(firstFunction?.attributes ?? []) against \(secondFunction?.attributes ?? [])")
			firstToSecond[firstInstance] = secondInstance
			secondToFirst[secondInstance] = firstInstance
		}

		mutating func relate(_ firstValues: [MockProgramValue], _ secondValues: [MockProgramValue], at place: String) throws {
			guard firstValues.count == secondValues.count else { throw Difference(reason: place) }
			for (firstValue, secondValue) in zip(firstValues, secondValues) {
				try relate(firstValue, secondValue, at: place)
			}
		}

		mutating func relate(_ firstValue: MockProgramValue?, _ secondValue: MockProgramValue?, at place: String) throws {
			switch (firstValue, secondValue) {
			case (nil, nil):
				return
			case let (firstValue?, secondValue?):
				try relate(firstValue, secondValue, at: place)
			case (nil, _?), (_?, nil):
				throw Difference(reason: place + ": one side has no value")
			}
		}

		/// Whether two values stand for the same value, queuing two builders to compare.
		mutating func relate(_ firstValue: MockProgramValue, _ secondValue: MockProgramValue, at place: String) throws {
			switch (firstValue, secondValue) {
			case let (.instance(firstInstance), .instance(secondInstance)):
				// Two values lazy cells built apart, first compared here: their builds are compared now, wherever each side
				// read its cell first.
				if firstToSecond[firstInstance] == nil, secondToFirst[secondInstance] == nil,
				   let firstBuild = first.lazyBuildOfInstance.removeValue(forKey: firstInstance), let secondBuild = second.lazyBuildOfInstance.removeValue(forKey: secondInstance)
				{
					try matchEvents(first.lazyBuilds[firstBuild].events[...], second.lazyBuilds[secondBuild].events[...])
				}
				guard firstToSecond[firstInstance] == secondInstance else { throw Difference(reason: place + ": another instance") }
				try checkDeclaredTypes(firstValue, secondValue, at: place)
			case let (.builder(firstBuilder), .builder(secondBuilder)):
				pendingBuilders.append((firstBuilder, secondBuilder))
			case let (.configuration(firstFields), .configuration(secondFields)):
				guard Set(firstFields.keys) == Set(secondFields.keys) else { throw Difference(reason: place + ": configurations of other fields") }
				for key in firstFields.keys.sorted() {
					try relate(firstFields[key], secondFields[key], at: place + ", field \(key)")
				}
			case let (.symbol(firstSymbol), .symbol(secondSymbol)):
				guard firstSymbol == secondSymbol else { throw Difference(reason: place + ": \(firstSymbol) against \(secondSymbol)") }
				try checkDeclaredTypes(firstValue, secondValue, at: place)
			case let (.literal(firstLiteral), .literal(secondLiteral)):
				guard firstLiteral == secondLiteral else { throw Difference(reason: place + ": \(firstLiteral) against \(secondLiteral)") }
			case (.none, .none), (.defaultConfiguration, .defaultConfiguration):
				return
			case let (.wrapper(firstType, firstArguments), .wrapper(secondType, secondArguments)):
				guard firstType == secondType else { throw Difference(reason: place + ": \(firstType) against \(secondType)") }
				try relate(firstArguments, secondArguments, at: place + ", in \(firstType)")
			case let (.tuple(firstLabels, firstElements), .tuple(secondLabels, secondElements)):
				guard firstLabels == secondLabels else { throw Difference(reason: place + ": a tuple labeled \(firstLabels) against \(secondLabels)") }
				try relate(firstElements, secondElements, at: place + ", in a tuple")
			case let (.lazy(firstCell), .lazy(secondCell)):
				// A lazy cell is one object on each side: the first relation pairs the two, and every later one must agree.
				if firstLazyToSecond[firstCell] == nil, secondLazyToFirst[secondCell] == nil {
					let firstType = first.lazyCells[firstCell].type
					let secondType = second.lazyCells[secondCell].type
					guard firstType == secondType else { throw Difference(reason: place + ": \(firstType) against \(secondType)") }
					firstLazyToSecond[firstCell] = secondCell
					secondLazyToFirst[secondCell] = firstCell
					try relate(first.lazyCells[firstCell].builder, second.lazyCells[secondCell].builder, at: place + ", in \(firstType)")
					pairedLazyCells.append((firstCell, secondCell, place + ", the instance of \(firstType)"))
				} else {
					guard firstLazyToSecond[firstCell] == secondCell else { throw Difference(reason: place + ": a lazy instance shared on one side and not the other") }
				}
			case (.lazy, _), (.instance, _), (.builder, _), (.configuration, _), (.symbol, _), (.literal, _), (.none, _), (.defaultConfiguration, _), (.entered, _), (.wrapper, _), (.tuple, _):
				throw Difference(reason: place + ": \(firstValue) against \(secondValue)")
			}
		}

		/// Where both sides declare one value with a type, they must declare it with one type they share.
		func checkDeclaredTypes(_ firstValue: MockProgramValue, _ secondValue: MockProgramValue, at place: String) throws {
			guard let firstTypes = first.declaredTypes[firstValue], let secondTypes = second.declaredTypes[secondValue], firstTypes.isDisjoint(with: secondTypes) else { return }
			// A parameter of a function the mock declares, only ever called and handed a value that is not `nil`, declares it
			// as its type with one Optional level fewer would (`MockProgramRun.optionalParameterTypes`).
			func unwrapped(_ types: Set<String>, _ optionalParameterTypes: Set<String>) -> Set<String> {
				Set(types.map { optionalParameterTypes.contains($0) ? String($0.dropLast()) : $0 })
			}
			let firstUnwrapped = unwrapped(firstTypes, first.optionalParameterTypes[firstValue] ?? [])
			let secondUnwrapped = unwrapped(secondTypes, second.optionalParameterTypes[secondValue] ?? [])
			guard firstUnwrapped.isDisjoint(with: secondUnwrapped) else { return }
			throw Difference(reason: place + ": declared \(firstTypes.sorted()) against \(secondTypes.sorted())")
		}

		/// Whether the functions two paired instances, or two builders, were made in carry attributes that agree: alike, or
		/// the records' gaining over the walk's under the attribute condition (`mock()`'s own body, `nil`, carries none).
		/// (a) The records' attributes are a superset of the walk's, gaining only `@Sendable` and `nonisolated`. They may
		/// instead drop only those two, gaining nothing, where the records' function is synchronous, escapes only into
		/// non-`Sendable` `Instantiator<T>`s (`MockProgramFunction.escapesOnlyIntoInstantiators`) and runs where the walk's does.
		/// (b) Where the records' function escapes (`MockProgramFunction.escapes`), where it runs does not change.
		/// (c) In the mock of a type a global actor isolates, no gaining function's body awaits or names that type. An
		/// actor's static `mock()` runs nonisolated, and no function is `async`, so an actor's mock gives nothing to (c).
		mutating func checkAttributes(_ firstFunction: MockProgramFunction?, _ secondFunction: MockProgramFunction?, at place: String) throws {
			let firstAttributes = Set(firstFunction?.attributes ?? [])
			let secondAttributes = Set(secondFunction?.attributes ?? [])
			guard firstAttributes != secondAttributes else { return }
			let dropped = secondAttributes.subtracting(firstAttributes)
			let gained = firstAttributes.subtracting(secondAttributes)
			let firstIsolation = firstFunction?.isolation ?? firstMockIsolation
			let secondIsolation = secondFunction?.isolation ?? secondMockIsolation
			if !dropped.isEmpty {
				// A records function may drop `@Sendable` and `nonisolated` only where nothing it is handed to can tell: it is
				// synchronous (an effectful function is no text the reader takes), it escapes only into non-`Sendable`
				// `Instantiator<T>`s, and it runs where the walk's does.
				guard gained.isEmpty, dropped.isSubset(of: ["@Sendable", "nonisolated"]), let firstFunction, firstFunction.escapesOnlyIntoInstantiators, firstIsolation == secondIsolation else {
					throw Difference(reason: place + " (clause a: the records drop \(dropped.sorted()))")
				}
				gains.append("records \(firstFunction.name) line \(firstFunction.line) drops \(dropped.sorted()) of walk \(secondFunction?.name ?? "mock()") line \(secondFunction?.line ?? 0): synchronous, handed only to Instantiator<T>, runs \(firstIsolation) on both sides")
				return
			}
			// A global actor the records spell that the walk's function runs on already, unspelled, as a function local to a
			// `mock()` takes the `mock()`'s isolation, changes nothing the function does. A `@Sendable` local function inherits
			// no isolation (Swift 6.2 makes it nonisolated), which the syntax reader does not model, so a walk's `@Sendable`
			// function never counts as running on the actor.
			let walkFunctionInherits = !secondAttributes.contains("@Sendable")
			let spellsIsolationTheWalkInherits = { (attribute: String) in walkFunctionInherits && attribute == firstIsolation && attribute == secondIsolation && MockProgramSyntaxReader.globalActor(in: [attribute]) == attribute }
			guard gained.allSatisfy({ ["@Sendable", "nonisolated"].contains($0) || spellsIsolationTheWalkInherits($0) }) else { throw Difference(reason: place + " (clause a: the records gain \(gained.sorted()))") }
			// Such a function runs where the walk's runs, so clauses b and c, which judge a function that runs elsewhere, have
			// nothing to judge.
			guard !gained.allSatisfy(spellsIsolationTheWalkInherits) else {
				gains.append("records \(firstFunction?.name ?? "mock()") line \(firstFunction?.line ?? 0) spells \(gained.sorted()) over walk \(secondFunction?.name ?? "mock()") line \(secondFunction?.line ?? 0), the isolation it inherits")
				return
			}
			let escapes = firstFunction?.escapes ?? false
			guard firstIsolation == secondIsolation || !escapes else {
				throw Difference(reason: place + " (clause b: an escaping function runs \(firstIsolation) against \(secondIsolation))")
			}
			guard firstMockIsolation == "nonisolated" || !(firstFunction?.touchesRootIsolation ?? false) else {
				throw Difference(reason: place + " (clause c: a \(firstMockIsolation) mock’s gaining function awaits or names its type)")
			}
			let isolationNote = firstIsolation == secondIsolation ? "runs \(firstIsolation) on both sides" : "runs \(firstIsolation) against \(secondIsolation), not escaping"
			let mockNote = firstMockIsolation == "nonisolated" ? "mock() nonisolated" : "\(firstMockIsolation) mock(), body names neither await nor its type"
			gains.append("records \(firstFunction?.name ?? "mock()") line \(firstFunction?.line ?? 0) gains \(gained.sorted()) over walk \(secondFunction?.name ?? "mock()") line \(secondFunction?.line ?? 0): a holds; b holds (\(escapes ? "escapes" : "does not escape"), \(isolationNote)); c holds (\(mockNote))")
		}

		/// How two captured values pair, for a key: without queuing builders.
		/// How `firstValue` and `secondValue` pair, as a key spells it: values numbered on each side apart (instances, lazy
		/// cells, entered places) by the pairing made so far or by their shape, never by their numbers.
		/// - Throws: A fault where builders nest past the key's depth, since a key cut there would merge pairs that differ
		///   deeper down, and one of them would go uncompared.
		func pairing(_ firstValue: MockProgramValue, _ secondValue: MockProgramValue, depth: Int) throws -> String {
			switch (firstValue, secondValue) {
			case let (.instance(firstInstance), .instance(secondInstance)):
				return firstToSecond[firstInstance] == secondInstance ? "=" : "≠"
			case let (.builder(firstBuilder), .builder(secondBuilder)):
				return try "(" + key(firstBuilder, secondBuilder, depth: depth + 1) + ")"
			case let (.wrapper(firstType, firstArguments), .wrapper(secondType, secondArguments)):
				guard firstType == secondType, firstArguments.count == secondArguments.count else { return "≠" }
				return try zip(firstArguments, secondArguments).map { try pairing($0, $1, depth: depth) }.joined()
			case let (.tuple(firstLabels, firstElements), .tuple(secondLabels, secondElements)):
				guard firstLabels == secondLabels, firstElements.count == secondElements.count else { return "≠" }
				return try "(" + zip(firstElements, secondElements).map { try pairing($0, $1, depth: depth) }.joined(separator: ",") + ")"
			case let (.configuration(firstFields), .configuration(secondFields)):
				let fields = firstFields.keys.sorted()
				guard fields == secondFields.keys.sorted() else { return "≠" }
				var spelled = [String]()
				for field in fields {
					guard let firstField = firstFields[field], let secondField = secondFields[field] else { continue }
					try spelled.append(field + ":" + pairing(firstField, secondField, depth: depth))
				}
				return "{" + spelled.joined(separator: ",") + "}"
			case let (.entered(firstIndex), .entered(secondIndex)):
				return Self.enteredShape(first.entered[firstIndex]) == Self.enteredShape(second.entered[secondIndex]) ? "=" : "≠"
			case let (.lazy(firstCell), .lazy(secondCell)):
				return firstLazyToSecond[firstCell] == secondCell ? "=" : firstLazyToSecond[firstCell] == nil && secondLazyToFirst[secondCell] == nil ? "?" : "≠"
			case (.lazy, _), (.instance, _), (.builder, _), (.configuration, _), (.symbol, _), (.literal, _), (.none, _), (.defaultConfiguration, _), (.entered, _), (.wrapper, _), (.tuple, _):
				return firstValue == secondValue ? "=" : "≠"
			}
		}

		/// An entered places value's shape: whether a place is entered, and whether it is left out. Its places are interned on
		/// each side apart, so their numbers are never compared.
		static func enteredShape(_ entered: MockProgramEntered) -> String {
			"\(entered.top == nil ? "-" : "+")\(entered.isLeftOut ? "l" : "")"
		}

		/// What `builder` of `run` captures: each name its code reads that a scope binds, with the value bound, and through
		/// each local function it reads, what that function reads in turn. A function is named by its declaration, and its
		/// scope followed, never named, so the key stays the same each time a cycle builds the builder again.
		static func captures(of builder: MockProgramBuilder, in run: MockProgramRun) -> [(path: String, value: MockProgramValue?, shape: String)] {
			var captures = [(path: String, value: MockProgramValue?, shape: String)]()
			var visited = Set<[Int]>()
			func visit(_ names: [String], in scope: MockProgramScope, path: String) {
				for name in names {
					switch scope.resolve(name) {
					case let .value(value):
						captures.append((path + name, value, shape(of: value)))
					case let .function(function, definingScope):
						captures.append((path + name, nil, "f\(function.identifier)"))
						guard visited.insert([function.identifier, definingScope.identifier]).inserted else { continue }
						visit(function.freeNames, in: definingScope, path: path + name + ".")
					case nil:
						captures.append((path + name, nil, "u"))
					}
				}
			}
			func shape(of value: MockProgramValue) -> String {
				switch value {
				case .builder, .wrapper: "b"
				case let .tuple(_, elements): "(" + elements.map(shape(of:)).joined(separator: ",") + ")"
				case let .lazy(cell): "l\(run.lazyInstances[cell] == nil ? "" : "!")"
				// One side's own numbering of its places, so that builders capturing different places key apart.
				case let .entered(index): "e\(run.entered[index].top.map(String.init) ?? "-")\(run.entered[index].isLeftOut ? "l" : "")"
				case .instance, .symbol, .literal, .none, .defaultConfiguration, .configuration: "v"
				}
			}
			switch builder.code {
			case let .function(function):
				captures.append(("", nil, "f\(function.identifier)"))
				visit(function.freeNames, in: builder.scope, path: "")
			case let .closure(closure):
				visit(closure.freeNames, in: builder.scope, path: "")
			case .enteredMethod:
				break
			}
			let decided = builder.decided.keys.sorted().map { "\($0)=\(builder.decided[$0] == true)" }.joined(separator: ",")
			captures.append(("decided", nil, decided))
			return captures
		}

		/// A pair of builders' key: their code, what each captures, and how every capture of one pairs with every capture
		/// of the other.
		func key(_ firstBuilder: Int, _ secondBuilder: Int, depth: Int) throws -> String {
			let firstCaptures = Self.captures(of: first.builders[firstBuilder], in: first)
			let secondCaptures = Self.captures(of: second.builders[secondBuilder], in: second)
			var key = "\(first.builders[firstBuilder].codeIdentifier)|\(second.builders[secondBuilder].codeIdentifier)|"
			key += firstCaptures.map { $0.path + ":" + $0.shape }.joined(separator: ",") + "|"
			key += secondCaptures.map { $0.path + ":" + $0.shape }.joined(separator: ",") + "|"
			guard depth < MockProgramComparison.builderKeyDepthLimit else {
				throw MockProgramFault(stage: "compare", line: nil, reason: "builders handed on nested deeper than \(MockProgramComparison.builderKeyDepthLimit) in one key")
			}
			for case let (_, firstValue?, _) in firstCaptures {
				for case let (_, secondValue?, _) in secondCaptures {
					key += try pairing(firstValue, secondValue, depth: depth)
				}
				key += ";"
			}
			return key
		}

		mutating func compareBuilders(_ firstBuilder: Int, _ secondBuilder: Int) throws {
			let builderKey = try key(firstBuilder, secondBuilder, depth: 0)
			guard comparedKeys.insert(builderKey).inserted else { return }
			invocations += 1
			guard invocations <= MockProgramComparison.builderPairLimit else {
				throw MockProgramFault(stage: "compare", line: nil, reason: "more than \(MockProgramComparison.builderPairLimit) pairs of builders")
			}
			let firstCode = first.builders[firstBuilder]
			let secondCode = second.builders[secondBuilder]
			let place = "a builder handed on (records line \(Self.line(of: firstCode)), walk line \(Self.line(of: secondCode)))"
			guard firstCode.arity == secondCode.arity else { throw Difference(reason: place + " takes another number of arguments") }
			try checkBuilderAttributes(firstCode, secondCode, at: place)
			let symbols = (0..<firstCode.arity).map { MockProgramValue.symbol("builder\(invocations).\($0)") }
			let firstStart = first.events.count
			let secondStart = second.events.count
			let (firstResult, secondResult) = try both(
				{ try $0.invoke(firstBuilder, labels: nil, with: symbols, line: 0) },
				{ try $0.invoke(secondBuilder, labels: nil, with: symbols, line: 0) },
			)
			try matchEvents(first.events[firstStart...], second.events[secondStart...])
			try relate(firstResult, secondResult, at: place)
		}

		static func line(of builder: MockProgramBuilder) -> Int {
			switch builder.code {
			case let .function(function): function.line
			case let .closure(closure): closure.line
			case .enteredMethod: 0
			}
		}

		/// Whether two builders' attributes agree: alike, or under the attribute condition (`checkAttributes`) for two
		/// functions; a closure that states no attribute takes them from where it is handed, as the other side's builder must.
		mutating func checkBuilderAttributes(_ firstCode: MockProgramBuilder, _ secondCode: MockProgramBuilder, at place: String) throws {
			guard firstCode.attributes != secondCode.attributes else { return }
			for builder in [firstCode, secondCode] {
				if case let .closure(closure) = builder.code, closure.attributes.isEmpty {
					return
				}
			}
			guard case let .function(firstFunction) = firstCode.code, case let .function(secondFunction) = secondCode.code else {
				throw Difference(reason: place + " is \(firstCode.attributes) against \(secondCode.attributes)")
			}
			try checkAttributes(firstFunction, secondFunction, at: place + " is \(firstCode.attributes) against \(secondCode.attributes)")
		}
	}
}

/// The two forms of entered places a mock declares (`MockEnteredPlacesDeclarationForm`): `.sendable` declares the plain
/// names.
public enum MockProgramEnteredFormName: Sendable {
	case plain
	case sendableBesidePlain
}

/// The verdict a comparison's own thread hands back to the thread that waits for it.
private final class ComparisonOutcome: Sendable {
	// An `NSLock` rather than a `Mutex`, which needs macOS 15: this target compiles for the package’s `platforms`.
	private let lock = NSLock()
	nonisolated(unsafe) private var outcome: (verdict: MockProgramComparison.Verdict, gains: [String])?

	func set(_ outcome: (verdict: MockProgramComparison.Verdict, gains: [String])) {
		lock.withLock { self.outcome = outcome }
	}

	var value: (verdict: MockProgramComparison.Verdict, gains: [String])? {
		lock.withLock { outcome }
	}
}
