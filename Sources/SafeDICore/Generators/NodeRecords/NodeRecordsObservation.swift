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
	/// engine cannot lay the records out. No tree is planned beside the records: a test holds the code to its expected text
	/// and values.
	@TaskLocal public static var laysOutRoots = false

	/// Whether every root keeps its tree, as a reader of every tree's places would make it (`TreeReader.keptByTest`), so a
	/// test that counts what a tree builds, or compares a plan with today's tree, has one to count. Off in every build: no
	/// run reads a tree it does not need, the DOT graph included (`TypeFactsDOT.init(graph:)`).
	@TaskLocal public static var keepsEveryTree = false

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
	/// production roots are laid out from records. A mock root's filled calls are recorded always.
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
	/// (`DependencyTreeGenerator.promoteMockRootScope`). A task local rather than a parameter: an optional closure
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

/// What a test observes of one root's node records (`NodeRecordsObservation`).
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
	/// Each way the records differ from what they stand for: on a mock root, its text from the walk's; on a production
	/// root, a hole more than one route reaches, or a filled call's levels from those its tree plans.
	public let differences: [String]
	/// How many records node records made: one per variant but the root's.
	public let recordCount: Int
	/// What made the run build the root's tree (`TreeForcer`); empty where its code was laid out from node records alone.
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
