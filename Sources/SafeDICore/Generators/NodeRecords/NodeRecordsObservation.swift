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

/// What a test observes of node records (`NodeRecords`): for each production root, of a module with seams or without,
/// whether its world was refused and why, whether its code was laid out from the records, and every way the records
/// differ from the records the tree's places made: at every place, the record of the place's node must equal the
/// place's own.
public enum NodeRecordsObservation {
	/// Whether a root whose world node records accept is laid out from them, rather than from its tree's places, whether or
	/// not `observer` is set, which only records. Off unless a test turns it on; the tree's places are laid out where the
	/// engine cannot lay the records out. Where `observer` is set the tree is still planned and laid out beside the records,
	/// for the comparison, so the engine lays each such root out twice: a test that counts the engine's views sees each
	/// count twice. A run no test observes plans no tree beside the records.
	@TaskLocal public static var laysOutRoots = false

	/// Whether a root of a module with seams, a seam's own root included, is laid out from its node records where they
	/// accept its world (`DependencyTreeGenerator.seamWorldRootLayout`, `ownSeamRootLayout`), rather than from its tree. On
	/// by default: records lay a root out only where they write its tree's bytes. Off builds every such root's tree, which
	/// only a test or a timing comparison asks for.
	@TaskLocal public static var laysOutSeamWorldRoots = true

	/// Whether a run no test observes lays out each root of a module with seams that built its tree, a seam's own root or a
	/// root a `TreeForcer` holds of, from its node records where they accept its world and the engine lays every statement
	/// out, without planning its tree's body. A root no `TreeForcer` holds of builds no tree and is laid out from its records
	/// whatever this says. A prototype's switch, for timing such a module: off unless the tool's environment turns it on.
	@TaskLocal public static var laysOutSeamWorldRootsInRun = false

	/// Whether node records make the record of a production root's seam call that fills places of the seam it calls
	/// (`NodeRecords.filledSeamCallRecord`) where its records assemble, rather than refusing it as `fill`. On, since
	/// production roots are laid out from records. A mock root's filled calls have a switch of their own
	/// (`recordsMockFilledCalls`).
	@TaskLocal public static var recordsFilledCalls = true

	/// The fewest filled seam calls plus hole arguments, over every route to a production root's filled seam calls, from
	/// which their records are made in parallel before the walk that reads them
	/// (`FilledCallRecordsMemo.madeInParallel(in:seamTree:declaredTypeNames:)`). A call's records cost about as much for the
	/// call itself as for each hole argument it passes: a world of 1,200 calls of one argument each and one of 16 calls of
	/// 10,000 arguments both spend most of their root's layout making them. A world with less makes each as the walk
	/// reaches it: making small records on several cores costs more processor time than it saves. Either way the records,
	/// and so the code, are the same. A test moves it to compare both ways.
	@TaskLocal public static var fewestCallsAndHoleArgumentsMadeInParallel = 1_024

	/// How many runs of filled calls' records are made at once where they are made in parallel, `nil` for one per
	/// processor. A test sets it, to compare widths with each other and with the serial walk.
	@TaskLocal public static var filledCallRecordsWidth: Int?

	/// Whether node records make the records of a mock root's calls that fill places, of another module's public mock
	/// (`PublicMockFilledCallRecords`), and the claims of the fills and the nodes of their trees in a mock root's world,
	/// rather than leaving the world to the walk. On by default, with mock roots laid out from node records
	/// (`laysOutMockRoots`).
	@TaskLocal public static var recordsMockFilledCalls = true

	/// `recordsMockFilledCalls` in a mock root's world, `recordsFilledCalls` in any other.
	static func recordsFilledCalls(inMockWorld isMockWorld: Bool) -> Bool {
		isMockWorld ? recordsMockFilledCalls : recordsFilledCalls
	}

	/// Whether, where `recordsFilledCalls` holds, node records make the record of a filled call in a seam's own tree too,
	/// rather than refusing it as `fill`. Off until the records of every such call write code that compiles and builds the
	/// tree's values: only a test turns it on.
	@TaskLocal public static var recordsFilledCallsInSeamTrees = false

	/// Whether a seam's place graph is the one its facts drafts assemble (`SeamPlacesDrafts.assembledPlaces`), rather than
	/// the walk's, where the walk drafts one. Off unless a test turns it on: the oracle of the places from facts.
	@TaskLocal public static var assemblesPlacesFromFacts = false

	/// The nodes a test claims as a kind would (`NodeRecords.claim(of:in:)`), by their concrete type's name, each
	/// with the raw values of the refusals the claim discharges. Only a test sets it.
	@TaskLocal public static var claimsForTesting = [String: [String]]()

	/// Whether a public mock root that builds a place, as its builder's site, is laid out from its node records where they
	/// write the place as the walk does (`NodeRecords.isPlaceLaidOutAsWalkWritesIt(_:in:)`), rather than keeping the walk's
	/// body. Off, where a public mock that holds a place keeps the walk: laid out, each such root builds its places' sites
	/// and its type-key layout from its own world, which costs the module that generates M80's public mock 1.11 times the
	/// walk's instructions. It turns on with the places as per-type facts (debt row 47), which the walk's deletion waits on;
	/// until then only a test turns it on.
	@TaskLocal public static var laysOutPublicMockPlaces = false

	/// Whether a mock root whose world node records accept has the statements that build its nodes laid out from them,
	/// rather than written by the mock's walk, whether or not `observer` is set, which only records. Off unless a test turns
	/// it on: the two write other text for a node beneath a function, which is handed its override where the walk's
	/// captures the root's.
	@TaskLocal public static var laysOutMockRoots = true

	/// Whether a module's mock generation runs the mock worlds' pre-pass (`MockWorldsSharing`) before it lowers any mock
	/// root, where it has two mock roots or more: the worlds' table, their shared graph and its rows, once per module, and
	/// the complete names of each mock root left unbuilt, which its lowering reads, and each root whose world the pre-pass
	/// decides clean is laid out from its top graph and its rows, with no world built whole
	/// (`ScopeGenerator.lowerUnbuiltMockRoot(_:of:names:context:cleanWorld:prelaidRows:)`). The driver reads it once per module.
	/// `sharesMockWorldsInProduction` unless a test turns it on.
	@TaskLocal public static var sharesMockWorlds = sharesMockWorldsInProduction

	/// Whether a run no test sets `sharesMockWorlds` in shares its mock worlds: the one switch of production's sharing, off
	/// so that no run's output can move until the sharing path is proven byte-equal on every test and corpus graph.
	static let sharesMockWorldsInProduction = true

	/// Whether a mock root's world joins the terms that claim a node in the reverse of their order
	/// (`NodeRecords.joiningProductionMarks(_:to:of:in:)`), so that a test shows the order cannot matter. Only a test sets it.
	@TaskLocal public static var joinsMockWorldTermsInReverse = false

	/// Handed each mocked type and its mock root's world (`MockWorldRoot`) as the mock root is built, where a test observes
	/// node records or `laysOutMockRoots` is on
	/// (`DependencyTreeGenerator.createMockRootScopeGenerator`). A task local rather than a parameter: an optional closure
	/// threaded through the mock roots' construction raised the peak memory of a run that sets none by a fifth on Linux.
	@TaskLocal static var recordsMockWorldRoot: TaskLocalFunction<@Sendable (TypeDescription, MockWorldRoot) -> Void>?

	/// Handed each root laid out from its node records whose seam call passes a fill, with the checks of the tree built
	/// beside its records (`RootScopeInfo.fillValidationTree`): `validateFills` and the check of the captures of
	/// `@Sendable` builders. Where either throws, node records accepted a world whose code the tree's checks reject. Only
	/// a test sets it.
	@TaskLocal public static var judgesRootFillsOnTree: TaskLocalFunction<@Sendable (RootFillsOnTree) async -> Void>?

	/// A root laid out from its node records whose seam call passes a fill, and the checks of fills on the tree built
	/// beside its records.
	public struct RootFillsOnTree: Sendable {
		/// The root's name.
		public let root: String
		/// Throws where a check of fills reports on the root's tree.
		public let check: @Sendable () async throws -> Void
	}

	/// Handed each root's report, where set. Only a test sets it.
	@TaskLocal public static var observer: TaskLocalFunction<@Sendable (NodeRecordsReport) -> Void>?

	/// Handed each production root of a module without seams and what forces its tree (`TreeForcer`), as the run decides
	/// it, before any check of the trees, which can throw: a build that fails writes no `--tree-forcers-output`. Only a
	/// test sets it.
	@TaskLocal public static var treeForcersObserver: TaskLocalFunction<@Sendable (_ root: String, _ treeForcers: [TreeForcer]) -> Void>?
	/// Handed, for each production root whose records a test makes, the root, whether the walk of its world's declarations
	/// finds a cycle member may be built two ways (`TypeFactsWalk.cycleShape`), and whether the records' per-type plan of cycles holds a variant (`NodeRecords.cycleVariants`): a
	/// test fails where the plan holds one and the walk finds none, so a run no test observes never keeps a root on its
	/// tree that the plan would lay out. Only a test sets it.
	@TaskLocal public static var cycleVariantsWalkObserver: TaskLocalFunction<@Sendable (_ root: String, _ walkFindsMemberBuiltTwoWays: Bool, _ planHoldsCycleVariant: Bool) -> Void>?

	/// Handed the body of the root a tree's places build, beside the node records made for the same root, where a root's
	/// plan is observed: set by the generator around one root's plan.
	@TaskLocal static var rootBodyObserver: TaskLocalFunction<@Sendable (_ rootBody: [GeneratedCode]) -> Void>?

	/// The ways `nodeRecordsBody`, the root's body node records make, differs from `treeBody`, the body the tree's places
	/// make: a line per difference, each naming the place by the labels on its path, and how many places the tree's body
	/// holds, each place a shared plan reaches counted once per path.
	static func differences(between treeBody: [GeneratedCode], and nodeRecordsBody: [GeneratedCode]) -> (differences: [String], treePlaceCount: Int) {
		var differences = [String]()
		var treePlaceCount = 0
		// The tree writes a loop member wrapped through a `_received` function as text with no record (`ScopeGenerator`'s
		// loop rebindings), where node records hold the places the engine lays out: the member's, which declares only its
		// function, then the `_received` function's (`NodeRecords.receivedFunctionPlace`). Those places are left to the layout's bytes, which the tests
		// that lay out records compare with the tree's.
		var pending = [(tree: treeBody, nodeRecords: nodeRecordsBody, path: "root")]
		while let (treeCodes, nodeRecordsCodes, path) = pending.popLast() {
			// A hole's place, and a place on the route to one, is a sequence of places: the payloads bound before it, each
			// a place written as text, then the place itself. Each is compared as a statement of its own.
			let tree = treeCodes.flatMap(statements(of:))
			let nodeRecords = Self.foldingReceivedFunctionMembers(nodeRecordsCodes.flatMap(statements(of:)))
			guard tree.count == nodeRecords.count else {
				differences.append("\(path): the tree builds \(tree.count) statements, node records \(nodeRecords.count)")
				continue
			}
			for (treeCode, nodeRecordsCode) in zip(tree, nodeRecords) {
				let (treeIndentation, treeInner) = unindented(treeCode)
				let (nodeRecordsIndentation, nodeRecordsInner) = unindented(nodeRecordsCode)
				guard case let .place(nodeRecordsPlan) = nodeRecordsInner.node, let nodeRecordsRecord = nodeRecordsPlan.record else {
					differences.append("\(path): node records made a statement that is no place")
					continue
				}
				let label = switch nodeRecordsRecord {
				case let .built(record): record.property.label
				case let .closer(record): "\(record.property.label) made again"
				case let .alias(record): record.property.label
				}
				let placePath = "\(path).\(label)"
				// The tree keeps a call that fills a place as its text (`ScopeGenerator.seamCallRecord`), where node records
				// hold the call the engine spells: the root's text, which the engine lays out from it, is compared instead.
				guard !fillsAPlace(nodeRecordsRecord) else { continue }
				if case let .place(treePlan) = treeInner.node, treePlan.record == nil, Self.isReceivedFunctionPlace(nodeRecordsRecord) {
					continue
				}
				guard case let .place(treePlan) = treeInner.node, let treeRecord = treePlan.record else {
					differences.append("\(placePath): the tree writes no place’s record")
					continue
				}
				treePlaceCount += 1
				if treeIndentation != nodeRecordsIndentation {
					differences.append("\(placePath): indented \(treeIndentation.count) in the tree, \(nodeRecordsIndentation.count) by node records")
				}
				switch (treeRecord, nodeRecordsRecord) {
				case let (.built(treeBuilt), .built(nodeRecordsBuilt)):
					differences += fieldDifferences(between: treeBuilt, and: nodeRecordsBuilt).map { "\(placePath): \($0)" }
					pending.append((tree: treeBuilt.children, nodeRecords: nodeRecordsBuilt.children, path: placePath))
				case let (.alias(treeAlias), .alias(nodeRecordsAlias)):
					differences += fieldDifferences(between: treeAlias, and: nodeRecordsAlias).map { "\(placePath): \($0)" }
				case let (.closer(treeCloser), .closer(nodeRecordsCloser)):
					differences += fieldDifferences(between: treeCloser, and: nodeRecordsCloser).map { "\(placePath): \($0)" }
				case (.built, _), (.alias, _), (.closer, _):
					differences.append("\(placePath): the tree writes another kind of place than node records")
				}
			}
		}
		return (differences, treePlaceCount)
	}

	/// Each function a root's two texts declare in different bodies: the type key's layout of node records declares each
	/// function by its own placement (`TypeKeyLayout.computePlacement()`), which no place's record carries, so records that
	/// match the tree's place for place can still declare a function in another body than the tree's. A line per function
	/// whose enclosing functions differ, in the order of the functions' names, each naming every body each text declares
	/// it in, in the text's order.
	static func enclosingFunctionDifferences(tree: String, nodeRecords: String) -> [String] {
		let treeFunctions = enclosingFunctions(in: tree)
		let nodeRecordsFunctions = enclosingFunctions(in: nodeRecords)
		func spelled(_ enclosing: [String]?) -> String {
			"[\((enclosing ?? []).joined(separator: ", "))]"
		}
		var differences = [String]()
		for name in Set(treeFunctions.keys).union(nodeRecordsFunctions.keys).sorted() where treeFunctions[name] != nodeRecordsFunctions[name] {
			differences.append("root: \(name) is declared in \(spelled(treeFunctions[name])) in the tree, in \(spelled(nodeRecordsFunctions[name])) by node records")
		}
		return differences
	}

	/// The body that declares each function `text` declares, by the function's name: the function whose body holds the
	/// declaration, or the root's body, once for each declaration, in the text's order. A function's body is every line
	/// after its declaration indented deeper than it, as every generated function is written. Only a test that observes node
	/// records reads it, once for each root it compares, over the root's bytes.
	private static func enclosingFunctions(in text: String) -> [String: [String]] {
		let space = UInt8(ascii: " ")
		let keyword = Array("func ".utf8)
		var functions = [String: [String]]()
		var enclosing = [(indentation: Int, name: String)]()
		for line in text.utf8.split(separator: UInt8(ascii: "\n")) {
			let indentation = line.prefix { $0 == space }.count
			while let innermost = enclosing.last, indentation <= innermost.indentation {
				enclosing.removeLast()
			}
			// A declaration's attributes and modifiers come before the keyword, each followed by a space.
			var words = line.dropFirst(indentation)[...]
			while !words.starts(with: keyword), let wordEnd = words.firstIndex(of: space) {
				words = words[words.index(after: wordEnd)...]
			}
			guard words.starts(with: keyword) else { continue }
			let nameAndRest = words.dropFirst(keyword.count)
			let name = String(decoding: nameAndRest.prefix { $0 != UInt8(ascii: "(") && $0 != UInt8(ascii: "<") }, as: UTF8.self)
			functions[name, default: []].append(enclosing.last?.name ?? "the root’s body")
			enclosing.append((indentation, name))
		}
		return functions
	}

	/// `statements`, with each member's place that declares only its function and is followed by the place of its
	/// `_received` function left out: the tree writes the two as one statement.
	private static func foldingReceivedFunctionMembers(_ statements: [GeneratedCode]) -> [GeneratedCode] {
		var folded = [GeneratedCode]()
		for (index, statement) in statements.enumerated() {
			if index + 1 < statements.count,
			   case let .built(built)? = record(of: statement),
			   built.declaresOnlyItsFunction,
			   case let .alias(alias)? = record(of: statements[index + 1]),
			   alias.function != nil
			{
				continue
			} else {
				folded.append(statement)
			}
		}
		return folded
	}

	/// The record of the place `code` is, under its indentation.
	private static func record(of code: GeneratedCode) -> PlaceRecord? {
		guard case let .place(plan) = unindented(code).code.node else { return nil }
		return plan.record
	}

	/// Whether `record` is a `_received` function's place. No call that closes a cycle calls such a function, and no place
	/// the tree writes as text holds one.
	private static func isReceivedFunctionPlace(_ record: PlaceRecord) -> Bool {
		guard case let .alias(alias) = record else { return false }
		return alias.function != nil
	}

	/// Whether `record` is a call that fills a place, whose record only node records make (`ScopeGenerator.seamCallRecord`).
	private static func fillsAPlace(_ record: PlaceRecord) -> Bool {
		guard case let .alias(alias) = record, let call = alias.call else { return false }
		return !(call.record.callFields?.builtClosures.isEmpty ?? true)
	}

	private static func unindented(_ code: GeneratedCode) -> (indentation: String, code: GeneratedCode) {
		var indentation = ""
		var inner = code
		while case let .indented(wrapped, by) = inner.node {
			indentation += by
			inner = wrapped
		}
		return (indentation, inner)
	}

	/// The fields of `nodeRecords`, a closing place, that differ from `tree`'s: every field the engine reads of a closer.
	private static func fieldDifferences(between tree: ClosingPlaceRecord, and nodeRecords: ClosingPlaceRecord) -> [String] {
		var differences = [String]()
		func compare<Value: Equatable>(_ name: String, _ treeValue: Value, _ nodeRecordsValue: Value) {
			guard treeValue != nodeRecordsValue else { return }
			differences.append("\(name) is \(treeValue) in the tree, \(nodeRecordsValue) by node records")
		}
		compare("property", tree.property, nodeRecords.property)
		compare("isErased", tree.isErased, nodeRecords.isErased)
		compare("isExtension", tree.isExtension, nodeRecords.isExtension)
		compare("closedOnFunctionName", tree.closedOnFunctionName, nodeRecords.closedOnFunctionName)
		compare("forwardedProperties", tree.forwardedProperties, nodeRecords.forwardedProperties)
		compare(differOnlyWhereTreeReadsNilOfLabel(tree.cycleArguments, nodeRecords.cycleArguments) ? NodeRecordsReport.argumentsOfOptionalParameterDifferenceName : "cycleArguments", tree.cycleArguments, nodeRecords.cycleArguments)
		compare("passedArguments", tree.passedArguments, nodeRecords.passedArguments)
		compare("rebindsLoopMember", tree.rebindsLoopMember, nodeRecords.rebindsLoopMember)
		compare("rebindsRenameAs", tree.rebindsRenameAs, nodeRecords.rebindsRenameAs)
		return differences
	}

	/// `code`'s statements: each piece of a sequence, indented as the sequence is, or `code` where it is no sequence.
	private static func statements(of code: GeneratedCode) -> [GeneratedCode] {
		let (indentation, inner) = unindented(code)
		guard case let .sequence(pieces) = inner.node else { return [code] }
		return pieces.flatMap { statements(of: .indented($0, by: indentation)) }
	}

	/// The fields of `nodeRecords`, a rename or a hole's place, that differ from `tree`'s.
	static func fieldDifferences(between tree: AliasPlaceRecord, and nodeRecords: AliasPlaceRecord) -> [String] {
		var differences = [String]()
		func compare<Value: Equatable>(_ name: String, _ treeValue: Value, _ nodeRecordsValue: Value) {
			guard treeValue != nodeRecordsValue else { return }
			differences.append("\(name) is \(treeValue) in the tree, \(nodeRecordsValue) by node records")
		}
		compare("property", tree.property, nodeRecords.property)
		compare("fulfillingProperty", tree.fulfillingProperty, nodeRecords.fulfillingProperty)
		// Node records leave a call's text to the engine, which spells it from the call (`InPlaceCall`).
		if nodeRecords.call == nil {
			compare("text", tree.text, nodeRecords.text)
		}
		// A seam's call in one function with an optional parameter reads the parameter where the tree's place at a call that
		// answers the read only if available `nil` reads `nil`, as a place's arguments do (`differOnlyWhereTreeReadsNilOfLabel`).
		let readsDifferOnlyAsOneFunctionsOptionalParameter = tree.reads.flatMap { treeReads in nodeRecords.reads.map { differOnlyWhereTreeReadsNilOfLabel(treeReads, $0) } } ?? false
		compare(readsDifferOnlyAsOneFunctionsOptionalParameter ? NodeRecordsReport.argumentsOfOptionalParameterDifferenceName : "reads", tree.reads, nodeRecords.reads)
		compare("otherBindings", tree.otherBindings, nodeRecords.otherBindings)
		compare("calledFunctionNames", tree.calledFunctionNames, nodeRecords.calledFunctionNames)
		compare("declaredFunctionNames", tree.declaredFunctionNames, nodeRecords.declaredFunctionNames)
		compare("calledRootFunctionNames", tree.calledRootFunctionNames, nodeRecords.calledRootFunctionNames)
		// The tree writes a call that makes a member of a loop of builders again as text, which the engine spells from the call
		// node records hold (`TypeKeyBody.spelledInPlace(_:inClass:at:)`).
		if !Self.rebindsLoopMember(nodeRecords.call) {
			compare("holdsCall", tree.call != nil, nodeRecords.call != nil)
		}
		if let treeCall = tree.call, let nodeRecordsCall = nodeRecords.call {
			differences += fieldDifferences(between: treeCall.record, and: nodeRecordsCall.record).map { "call: \($0)" }
			compare("call: argumentValues", treeCall.record.argumentValues, nodeRecordsCall.record.argumentValues)
			compare("call: statements before the leading statement", treeCall.statementsBeforeLeadingStatement.count, nodeRecordsCall.statementsBeforeLeadingStatement.count)
			compare("call: statements after the leading statement", treeCall.statementsAfterLeadingStatement.count, nodeRecordsCall.statementsAfterLeadingStatement.count)
		}
		return differences
	}

	/// Whether `call` makes a member of a loop of builders again before its guard.
	static func rebindsLoopMember(_ call: InPlaceCall?) -> Bool {
		call?.statementsBeforeLeadingStatement.contains { code in
			guard case let .closer(closer)? = code.placeRecord else { return false }
			return closer.rebindsLoopMember
		} ?? false
	}

	/// Whether each argument of `nodeRecords` is `tree`'s, or reads the optional parameter of one function that serves a
	/// call that answers a read only if available and a call that does not: the nearest declaration of its label where
	/// `tree`'s, the same argument otherwise, reads `nil`, by value or, where the declaration is a lazily instantiated
	/// wrapper, as its instance (a wrapper still being built where `tree` reads `nil`, which the facts key as the wrapper);
	/// or, where the parameter is a lazily instantiated wrapper some call passes `nil` (rule 3), the wrapper's instance
	/// through the optional where `tree`'s reads `nil` or the instance, or reads the parameter itself, as the tree records a
	/// read of a function's optional wrapper parameter in the form of the value a receive only if available reads.
	static func differOnlyWhereTreeReadsNilOfLabel(_ tree: [PlaceRead], _ nodeRecords: [PlaceRead]) -> Bool {
		guard tree.count == nodeRecords.count else { return false }
		for (treeRead, nodeRecordsRead) in zip(tree, nodeRecords) where treeRead != nodeRecordsRead {
			let readsValue = treeRead.source == .nil
				&& (nodeRecordsRead.source == .binding(label: treeRead.label) || nodeRecordsRead.source == .lazyInstance(label: treeRead.label, throughOptional: false))
			let readsWrappersInstance = (treeRead.source == .nil || treeRead.source == .lazyInstance(label: treeRead.label, throughOptional: false) || treeRead.source == .binding(label: treeRead.label))
				&& nodeRecordsRead.source == .lazyInstance(label: treeRead.label, throughOptional: true)
			let treeReadWithRecordsSource = PlaceRead(argumentLabel: treeRead.argumentLabel, label: treeRead.label, property: treeRead.property, source: nodeRecordsRead.source, staysOutsideSendableFunctions: treeRead.staysOutsideSendableFunctions)
			guard readsValue || readsWrappersInstance, treeReadWithRecordsSource == nodeRecordsRead else { return false }
		}
		return true
	}

	/// The fields of `nodeRecords` that differ from `tree`'s, children aside.
	static func fieldDifferences(between tree: BuiltPlaceRecord, and nodeRecords: BuiltPlaceRecord) -> [String] {
		var differences = [String]()
		func compare<Value: Equatable>(_ name: String, _ treeValue: Value, _ nodeRecordsValue: Value) {
			guard treeValue != nodeRecordsValue else { return }
			differences.append("\(name) is \(treeValue) in the tree, \(nodeRecordsValue) by node records")
		}
		compare("property", tree.property, nodeRecords.property)
		compare("isErased", tree.isErased, nodeRecords.isErased)
		compare("concreteType", tree.concreteType, nodeRecords.concreteType)
		compare("isExtension", tree.isExtension, nodeRecords.isExtension)
		compare("target", tree.target, nodeRecords.target)
		// Where one function serves a call that answers a read only if available and a call that does not, its record
		// reads the declaration at each argument the tree's place at the second call reads `nil` at, and the two write the
		// same code, the call passing `nil`: such a difference has a name of its own, which a test may approve where the
		// two texts are equal. Any other difference of the arguments keeps the plain name.
		compare(differOnlyWhereTreeReadsNilOfLabel(tree.arguments, nodeRecords.arguments) ? NodeRecordsReport.argumentsOfOptionalParameterDifferenceName : "arguments", tree.arguments, nodeRecords.arguments)
		compare("forwardedProperties", tree.forwardedProperties, nodeRecords.forwardedProperties)
		compare("cycleParameters", tree.cycleParameters, nodeRecords.cycleParameters)
		compare("callCycleArguments", tree.callCycleArguments, nodeRecords.callCycleArguments)
		// One variant's place serves every body that holds it, so its function takes the name apart that any of them gives it
		// (`CycleFunctionNames`), while the tree's place in a body that gives none names the function by its label, and calls
		// the function the place's shared generator declares under the name apart: such a difference has a name of its own,
		// which a test may approve where the two texts are equal. A tree's place that names its function apart keeps the
		// plain name.
		let namesApartWhereTreeKeepsLabel = tree.functionName == ScopeGenerator.functionName(toBuildPropertyNamed: tree.property.label) && nodeRecords.functionName != tree.functionName
		compare(namesApartWhereTreeKeepsLabel ? NodeRecordsReport.functionNamedApartByAnotherBodyDifferenceName : "functionName", tree.functionName, nodeRecords.functionName)
		compare("isSendable", tree.isSendable, nodeRecords.isSendable)
		compare("typesDeclaredEscaping", tree.typesDeclaredEscaping, nodeRecords.typesDeclaredEscaping)
		compare("lineEnd", tree.lineEnd, nodeRecords.lineEnd)
		compare("hasFunction", tree.hasFunction, nodeRecords.hasFunction)
		compare("holdsSharingFields", tree.sharingFields != nil, nodeRecords.sharingFields != nil)
		compare("leadingStatement", tree.leadingStatement, nodeRecords.leadingStatement)
		compare("closureArguments", tree.closureArguments, nodeRecords.closureArguments)
		return differences
	}
}

/// One production root's node records, beside its tree's places (`NodeRecordsObservation`).
public struct NodeRecordsReport: Sendable {
	/// The name, in a line of `differences`, of a place's arguments, or of a rename or a seam's call's reads, where they differ only as one function with an
	/// optional parameter makes them differ: the tree's place reads `nil` where the records read the nearest declaration
	/// of the argument's label.
	public static let argumentsOfOptionalParameterDifferenceName = "arguments of an optional parameter"
	/// The name, in a line of `differences`, of a place's function name where the records' variant takes a name apart that
	/// another body gives it and the tree's place, in a body that gives none, names it by its label.
	public static let functionNamedApartByAnotherBodyDifferenceName = "functionName of a variant another body names apart"
	/// Whether `difference`, a line of `differences`, is of a kind a test approves where the two texts are equal.
	public static func isApprovedWhereTextsAreEqual(_ difference: String) -> Bool {
		// safedi-source-rule: allow stringScan — only where a test observes node records, once for each difference of a root.
		difference.contains(": \(argumentsOfOptionalParameterDifferenceName) is ") || difference.contains(": \(functionNamedApartByAnotherBodyDifferenceName) is ")
	}

	/// The root's concrete type.
	public let root: String
	/// Why node records refused the root's world (`NodeRecordRefusal`), or `nil` where they made its records.
	public let refusal: String?
	/// Every refusal the root's world holds, at any node, each once (`NodeRecords.refusals(in:seamTree:declaredTypeNames:)`): empty where node records
	/// made its records.
	public let everyRefusal: [String]
	/// Whether the root's code was laid out from node records.
	public let isLaidOutFromNodeRecords: Bool
	/// Each way the records differ from the records the tree's places made, where both were made.
	public let differences: [String]
	/// How many records node records made: one per variant but the root's.
	public let recordCount: Int
	/// How many places the tree's body holds, counted per path, where node records made the root's records.
	public let treePlaceCount: Int
	/// What made the run build the root's tree (`TreeForcer`); empty where its code was laid out from node records alone,
	/// and the tree was built only for the test to compare.
	public let treeForcers: [TreeForcer]
	/// Whether the root is a mock's: its records are compared with no tree's, so `differences` is empty, and a test
	/// compares the code laid out from them, or the values that code builds, with the mock's walk's.
	public var isMockRoot = false
	/// Whether the report compares a mock root's whole text laid out from its records with the text its walk writes,
	/// in a report of its own beside the root's report (`DependencyTreeGenerator.reportMockTextDifferences`).
	public var comparesWholeMockText = false
	/// On a report of its own for a seam's own root, `nil` on every other: each way the drafts of its place graph, read
	/// off its facts world alone (`SeamPlacesDrafting`), differ from its stored places, a line opening `report:` a count
	/// and every other a difference. The other fields are empty there.
	public var placesDraftDifferences: [String]?
	/// The root's code as its tree spells it and as it is laid out from node records, where both were laid out: what a
	/// test rewrites by the approved differences before it reports the root as differing.
	public var comparedTexts: NodeRecordsComparedTexts?
	/// Where the root's text laid out from node records calls homes: what puts them back as the local functions the walk
	/// declares, which a test does before it compares the two texts.
	public var homesToRestore: NodeRecordsHomesToRestore?
	/// The differences among `differences` that no text shows, a capture or a label only the tree's checks see: no
	/// approved difference of the texts accounts for one.
	public var differencesNoTextShows = [String]()
	/// Whether node records write a shared place once where today's tree builds it again beneath a twin's place above
	/// (`NodeRecords.writesSharedPlaceOnce`): the records' places there differ from the tree's, while one function lays out
	/// both twins, so a test compares the two through their texts, and the place differences fail nothing where those are
	/// equal. No approved difference is counted for it.
	public var writesSharedPlaceOnce = false
}

/// One root's code, spelled from its tree and laid out from its node records (`NodeRecordsReport.comparedTexts`).
/// The homes a mock root's text laid out from node records calls, for a test to put back before it compares the text with
/// the walk's: the root's claims (`MockHomeClaims`) and the module's homes as its files declare them.
public struct NodeRecordsHomesToRestore: Sendable {
	/// The claims of the root's `mock()`, `nil` where it recorded none, which leaves its homes in place.
	public let claims: MockHomeClaims?
	/// Each extension of the module that declares homes, as a file writes it.
	public let homeDeclarations: [String]
}

public struct NodeRecordsComparedTexts: Sendable {
	public init(tree: String, nodeRecords: String) {
		self.tree = tree
		self.nodeRecords = nodeRecords
	}

	/// The code the tree's places spell.
	public let tree: String
	/// The code laid out from node records.
	public let nodeRecords: String
}

/// What node records are made of for a mock root, where a test observes them: the root of the mock root's world, and the
/// receives only if available its promotion found production passes `nil`
/// (`DependencyTreeGenerator.receivesPassedNilInMockTree`), which the mock root's bindings hold for the tree and no fact
/// of the world holds.
struct MockWorldRoot: Sendable {
	let scope: ConstructionScope
	let receivesPassedNil: MockReceivesPassedNil
	/// The world built whole that the mock worlds' pre-pass named the root from, where the root keeps its tree, which its
	/// walk lays it out from (`DependencyTreeGenerator.generateMockCode`); `nil` for every other root.
	var worldBuiltWhole: TypeFactsGraph?
}
