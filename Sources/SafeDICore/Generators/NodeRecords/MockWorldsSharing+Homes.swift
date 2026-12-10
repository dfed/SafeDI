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

/// The function a mocked type's extension declares to build one of the module's rows (`MockWorldsRows.Row`) once for
/// every world that calls it, in place of each world declaring the row as a local function of its `mock()`: its home.
/// What the module's pass decides of a row alone, before any world is lowered; whether a call uses the home is the
/// calling world's to decide.
struct MockBuilderHome: Equatable, Sendable {
	/// What the module's pass decides of one row: its home, or why it keeps a local function.
	enum Decision: Equatable, Sendable {
		case home(MockBuilderHome)
		case local(LocalReason)
	}

	/// Why a row keeps a local function in every world that calls it.
	enum LocalReason: Equatable, Sendable {
		/// The row has no record, or its record builds no function.
		case noFunction
		/// The row's type has a mock that is no generated internal one: a hand-written or public mock is already a call.
		case noGeneratedInternalMock
		/// The row's type has no mock and is declared outside the module's own files, or by an `@Instantiable` extension,
		/// whose extended type may be another module's: no extension of another module's type declares a home.
		case notTypeDeclaredInModule
		/// The row is built erased to an existential, so its function returns the eraser, not the type its home would build.
		case erased
		/// The row's type's mock is written by another module's run, whose extension is not this run's to write in.
		case mockWrittenElsewhere
		/// The row's function is not handed its type's configuration, so it is no mocked place: it takes nothing, or the
		/// type's override closure alone, which a type with nothing to configure is handed.
		case notHandedConfiguration
		/// The row's type is built by a construction spelled `nonisolated` (`MockHome.typeRefusal(of:)`), while the
		/// type's own `mock()` proves its subtree in the type's isolation.
		case nonisolatedInitializer
		/// The row is built in the `@Sendable` family and its type spells `mockAttributes`: its home there would be
		/// `nonisolated` (`MockBuilderHome.isSendable`), which an attribute such as a global actor contradicts.
		case sendableFamilyWithAttributes
		/// The row calls, directly or beneath a callee, a row that holds no record, so the module's pass of rows never
		/// places it (`MockWorldsExpandedRows.expand(_:rows:mockRootNames:reusing:into:countingWorkAs:)`) and no home can
		/// be spelled of it: only a world built whole reaches it.
		case callsRowWithoutRecord
		/// The row calls a rename, or calls, directly or beneath a callee, a row that does: whether `mock()` binds a rename
		/// before its nodes is a fact of each world's names, so the module's pass of rows keeps no row text of a row that
		/// calls one (`MockWorldsExpandedRows.expand(_:rows:mockRootNames:reusing:into:countingWorkAs:)`), and no home can
		/// be spelled of a row whose functions include one: each world that takes it spells it.
		case callsRowEachWorldSpells
		/// The row builds, itself or beneath a row it calls, a property nothing fulfills, whose value each mock root takes
		/// as a parameter of `mock()` (`NodeRecords.mockUnavailableDependencyRecord(of:in:)`) and binds before its nodes: a
		/// home is declared outside every mock, where no such binding is, and takes only what its rows read from above, so
		/// it could hand the property no value. Each world's mock builds the row itself, where the binding is.
		case buildsPropertyNothingFulfills

		var description: String {
			switch self {
			case .noFunction: "no function"
			case .noGeneratedInternalMock: "no generated internal mock"
			case .notTypeDeclaredInModule: "not a type declaration of this module"
			case .erased: "erased"
			case .mockWrittenElsewhere: "mock written by another module"
			case .notHandedConfiguration: "not handed its configuration"
			case .nonisolatedInitializer: "nonisolated initializer"
			case .sendableFamilyWithAttributes: "built in the Sendable family with mock attributes"
			case .callsRowWithoutRecord: "calls a row with no record"
			case .callsRowEachWorldSpells: "calls a row each world spells"
			case .buildsPropertyNothingFulfills: "builds a property nothing fulfills"
			}
		}
	}

	/// The row's type, whose extension declares the home.
	let type: TypeDescription
	/// The type's `mockAttributes`, which the home spells, and which a caller's must equal, as written. A `Sendable`
	/// home's type spells none.
	let mockAttributes: String
	/// Whether the row is built in the `@Sendable` family, whose functions generated code spells
	/// `@Sendable nonisolated func`: its home is then `nonisolated` (`ReservedName.sendableMockBuilderFunctionName`), as
	/// the row's function is, so code in either family may call it, and a type may have one home of each family.
	let isSendable: Bool
	/// The labels the row's function captures from above, each with the type of the declaration it captures, in the
	/// order of the row's reads (`MockWorldsRows.Row.reads`), which is every world's: the home takes each as a parameter,
	/// before the row's own.
	let capturedParameters: [Property]
	/// The parameters the row's function takes, in the order it declares them (`TypeKeyBody`'s spelling of a class): what
	/// its wrapper forwards, the labels it is passed from above, then its passed arguments, its configuration among them.
	let ownParameters: [Property]
}

extension MockWorldsSharing {
	/// For each of the module's rows, in the order of `rows.rows`, the home its type's extension declares for it, or why
	/// every world that calls it keeps a local function. Each is a fact of the row and its declaration, never of a world:
	/// a row is never on a cycle (`MockWorldsRows`), and what its subtree reads from above is its reads, so a home takes
	/// what each home beneath it takes and its row does not bind. One visit per row.
	///
	/// A row of a type with no mock at all (`generateMock` off, no hand-written mock) has a home too, where an extension
	/// of the module's own may declare it: the type is declared in the module's own files (`isDeclaredInModule`) by a
	/// type declaration, not an `@Instantiable` extension, and is not built erased. Its home sits in the extension of a mocked type that calls it
	/// (`MockHomes.declarationsByHost(callers:selfHostedTypes:)`), inside the mock condition, so no public API changes.
	func homes(isDeclaredInModule: (Instantiable) -> Bool) -> [MockBuilderHome.Decision] {
		Self.homeDecisions(rows: rows, shared: shared, indexByMockedType: indexByMockedType, isDeclaredInModule: isDeclaredInModule)
	}

	/// The same, of `rows`, rows of `shared`, whose module's mocked types are the keys of `indexByMockedType`.
	static func homeDecisions(rows: MockWorldsRows, shared: MockWorldsSharedGraph, indexByMockedType: [TypeDescription: Int], isDeclaredInModule: (Instantiable) -> Bool) -> [MockBuilderHome.Decision] {
		let unspelledCallReasons = rows.unspelledCallReasons
		let buildsPropertyNothingFulfills = rows.isOrCallsRow { row in
			instantiatesPropertyNothingFulfills(shared.graph.declaration(of: row.sharedVariant), in: shared.graph)
		}
		return rows.rows.enumerated().map { index, row in
			guard case let .success(.built(record)) = row.content, record.hasFunction else { return .local(.noFunction) }
			let declaration = shared.graph.declaration(of: row.sharedVariant)
			let instantiable = shared.graph.scope(of: declaration).instantiable
			switch instantiable.generateMock {
			case .internal:
				guard indexByMockedType[instantiable.concreteInstantiable] != nil else { return .local(.mockWrittenElsewhere) }
			case .public:
				return .local(.noGeneratedInternalMock)
			case .none:
				guard instantiable.mockInitializer == nil else { return .local(.noGeneratedInternalMock) }
				if let refusal = Self.refusalOfHomeWithoutMock(of: instantiable, isDeclaredInModule: isDeclaredInModule) {
					return .local(refusal)
				}
			}
			// A row built erased returns the eraser, which its type's own `mock()`, calling the home, does not return.
			guard !shared.graph.isErased(declaration) else { return .local(.erased) }
			let configurationType = NodeRecords.mockConfigurationType(of: instantiable)
			guard record.passedArguments.contains(where: { $0.parameterName == ReservedName.mockOverridesParameterName && $0.type == configurationType }) else { return .local(.notHandedConfiguration) }
			// A `Sendable` home is `nonisolated`, as the row's function is, so a construction spelled `nonisolated` suits it.
			guard row.isInSendableFamily || MockHome.typeRefusal(of: instantiable) == nil else { return .local(.nonisolatedInitializer) }
			guard !row.isInSendableFamily || instantiable.mockAttributes.isEmpty else { return .local(.sendableFamilyWithAttributes) }
			if let reason = unspelledCallReasons[index] {
				return .local(reason)
			}
			guard !buildsPropertyNothingFulfills[index] else { return .local(.buildsPropertyNothingFulfills) }
			return .home(MockBuilderHome(
				type: instantiable.concreteInstantiable,
				mockAttributes: instantiable.mockAttributes,
				isSendable: row.isInSendableFamily,
				capturedParameters: row.reads.compactMap { read in
					guard !read.isPassed, let type = read.type else { return nil }
					return Property(label: read.label, typeDescription: type)
				},
				ownParameters: record.forwardedProperties
					+ row.reads.compactMap { read in
						guard read.isPassed, let type = read.type else { return nil }
						return Property(label: read.label, typeDescription: type)
					}
					+ record.passedArguments.map { Property(label: $0.parameterName, typeDescription: $0.type) },
			))
		}
	}

	/// Whether `declaration`, of the mock worlds' shared graph, instantiates a property that no declaration of the graph
	/// builds: one nothing in the module fulfills, whose value each mock root takes as a parameter of `mock()` and binds
	/// before its nodes (`NodeRecords.isBoundBeforeMockNodes(_:in:)`), so the graph holds no node of it.
	private static func instantiatesPropertyNothingFulfills(_ declaration: DeclarationID, in graph: TypeFactsGraph) -> Bool {
		let builtLabels = Set(graph.edges(from: declaration).compactMap { graph.property(of: $0)?.label })
		return graph.scope(of: declaration).instantiable.dependencies.contains { dependency in
			guard case .instantiated = dependency.source else { return false }
			return !builtLabels.contains(dependency.property.label)
		}
	}

	/// Why a row of `instantiable`, a type with no mock, can have no home in an extension of the module's own, or `nil`
	/// where it can, a row built erased aside, which no type's home builds. Every row's type is at least `internal` with each type enclosing it: a mock cannot construct a
	/// narrower one from its own file, which `inaccessibleConstructions` reports before any row is built. No row's type
	/// is generic: a world that builds a generic type has no rows (`homes_keepRowLocal_whenTypeWithNoMockIsGeneric`).
	private static func refusalOfHomeWithoutMock(of instantiable: Instantiable, isDeclaredInModule: (Instantiable) -> Bool) -> MockBuilderHome.LocalReason? {
		guard !instantiable.declarationType.isExtension, isDeclaredInModule(instantiable) else { return .notTypeDeclaredInModule }
		return nil
	}

	/// What a test reads of the homes (`MockBuilderHomesObservation`).
	func homesReport(isDeclaredInModule: (Instantiable) -> Bool) -> MockBuilderHomesReport {
		MockBuilderHomesReport(rows: zip(rows.rows, homes(isDeclaredInModule: isDeclaredInModule)).enumerated().map { id, rowAndHome in
			let property = shared.graph.property(of: shared.graph.declaration(of: rowAndHome.0.sharedVariant)).map { "\($0.label): \($0.typeDescription.asSource)" } ?? "root"
			switch rowAndHome.1 {
			case let .home(home):
				let captured = home.capturedParameters.map { "\($0.label): \($0.typeDescription.asSource)" }.joined(separator: ", ")
				let own = home.ownParameters.map { "\($0.label): \($0.typeDescription.asSource)" }.joined(separator: ", ")
				return "\(id) \(property): \(home.type.asSource) \(home.isSendable ? "Sendable home" : "home")(captured \(captured) | own \(own))"
			case let .local(reason):
				return "\(id) \(property): local, \(reason.description)"
			}
		})
	}
}

/// What a test reads of the module's homes (`MockWorldsSharing.homes()`).
public struct MockBuilderHomesReport: Equatable, Sendable {
	/// One line per row of the module, in row order, after its property: its home's type and parameters, the captured ones
	/// before a bar and the row's own after it, or `local` and why.
	public let rows: [String]
}

/// Only a test sets it.
public enum MockBuilderHomesObservation {
	/// Handed the module's homes after the mock worlds' pre-pass, where it runs.
	@TaskLocal public static var observer: TaskLocalFunction<@Sendable (MockBuilderHomesReport) -> Void>?
	/// Whether the mocks the worlds' pre-pass lays out call their types' homes (`MockHomes`), which the module then
	/// declares in each homed type's extension. Off unless a test turns it on, until the switch flips.
	@TaskLocal public static var writesHomes = true
}

extension MockWorldsRows {
	/// Why each row's text is never one the module's pass of rows spells for a home, `nil` where it may be: the row calls,
	/// directly or beneath a callee, a row that holds no record, which the pass never places
	/// (`MockWorldsExpandedRows.expand(_:rows:mockRootNames:reusing:into:countingWorkAs:)`), so neither is the row; or,
	/// failing that, the row or a row beneath it calls a rename, which each world that takes it spells. Each row is asked
	/// once, callees first.
	var unspelledCallReasons: [MockBuilderHome.LocalReason?] {
		var reasons = [MockBuilderHome.LocalReason??](repeating: nil, count: rows.count)
		// A row is entered once, so a loop of callees, which no row is a member of, could not walk forever.
		var entered = Set<Int>()
		for start in rows.indices {
			var pending = [(row: start, calleesAsked: false)]
			while let (row, calleesAsked) = pending.popLast() {
				guard reasons[row] == nil, calleesAsked || entered.insert(row).inserted else { continue }
				let callees = rows[row].callees.map(Int.init)
				guard calleesAsked else {
					pending.append((row, true))
					pending += callees.map { (row: $0, calleesAsked: false) }
					continue
				}
				let calleeReasons = callees.map { callee -> MockBuilderHome.LocalReason? in
					switch rows[callee].content {
					case .failure:
						.callsRowWithoutRecord
					case .success(.alias):
						.callsRowEachWorldSpells
					case .success(.built), .success(.closer):
						reasons[callee] ?? nil
					}
				}
				reasons[row] = .some(calleeReasons.contains(.callsRowWithoutRecord) ? .callsRowWithoutRecord : calleeReasons.contains(.callsRowEachWorldSpells) ? .callsRowEachWorldSpells : nil)
			}
		}
		return reasons.map { $0 ?? nil }
	}

	/// Whether each row is one `isMarked` holds of, or calls one, directly or beneath a callee. Each row is asked once,
	/// callees first.
	func isOrCallsRow(where isMarked: (Row) -> Bool) -> [Bool] {
		var marks = [Bool?](repeating: nil, count: rows.count)
		// A row is entered once, so a loop of callees, which no row is a member of, could not walk forever.
		var entered = Set<Int>()
		for start in rows.indices {
			var pending = [(row: start, calleesAsked: false)]
			while let (row, calleesAsked) = pending.popLast() {
				guard marks[row] == nil, calleesAsked || entered.insert(row).inserted else { continue }
				let callees = rows[row].callees.map(Int.init)
				guard calleesAsked else {
					pending.append((row, true))
					pending += callees.map { (row: $0, calleesAsked: false) }
					continue
				}
				marks[row] = isMarked(rows[row]) || callees.contains { marks[$0] == true }
			}
		}
		return marks.map { $0 == true }
	}
}
