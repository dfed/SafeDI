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

/// What still makes `generate` build a production root's place tree (`ScopeGenerator`): a kind node records do not make
/// yet, or a reader of the tree that has no fold over the per-type facts yet. A root that none holds builds no tree. Its
/// code is laid out from its node records (`NodeRecordsLayout`), and each check that reads a root's tree reads them:
///
/// - `validateFills` and the tier omission check (`TierOmissionsFromFacts`, read from the world of each root built as a tree) judge seam calls and fills, which a module without seams has none of. In a
///   module with seams, node records refuse every fill (`.fill`), a world that holds one makes no records at
///   all (`SeamCallCheck.passesFill`). A root laid out from its records whose seam call omits a value the world holds
///   (`NodeRecordsLayout.seamCallOmitsProvidedValue`, from `DeclarationsAnsweringReads`) is judged from its world.
/// - A `@Sendable` builder function's captures are folded from every root's world (`WorldCaptureFold`), whatever the root
///   is laid out from, so they force no tree. Node records refuse every cycle (`.cycle`), whose labels no one parameter can
///   pass the world's facts find (`unpassableCycleLabels(of:)`).
/// - The imports are folded over the root's declarations (`TypeFactsImports`).
public enum TreeForcer: Hashable, Sendable, CustomStringConvertible {
	/// Node records refused the root's world, with this kind: a `NodeRecordRefusal`'s raw value, `notLaidOut` where the
	/// engine could not lay the records out.
	case nodeRecordKind(String)
	/// The run reads every root's tree beside its code.
	case reader(TreeReader)
	/// A check of the root's seam calls reads its tree, where no fact answers it yet.
	case seamCallCheck(SeamCallCheck)

	public var description: String {
		switch self {
		case let .nodeRecordKind(kind):
			"kind \(kind)"
		case let .reader(reader):
			reader.rawValue
		case let .seamCallCheck(check):
			check.rawValue
		}
	}
}

/// What a check of a production root's seam calls reads of its tree before any code is generated, which no fact of its
/// world answers yet: a root of a module with seams whose world holds such a call keeps its tree, whatever its node
/// records make, so the check reports what it reports without them.
public enum SeamCallCheck: String, Hashable, Sendable {
	/// A seam call passes a fill, whose fills and dispatchers only the tree's fill pass makes, and which `validateFills`
	/// judges from the tree. Node records refuse such a world (`NodeRecordRefusal.fill`), so its root makes none.
	case passesFill = "seam call passes a fill"
}

/// What a run can read of every root's tree beside its code, which no root's node records stand in for yet.
public enum TreeReader: String, Hashable, Sendable {
	/// The DOT graph of a seam's own root whose layout built no world, which a build draws from the tree its signature
	/// keeps. Every other root is drawn from its world's facts (`TypeFactsDOT.init(graph:)`), fills included, with no tree.
	case dotGraph = "DOT graph"
}

/// The trees one run of `generate` built, and what forced each (`TreeForcer`), for each production root in type order.
public struct TreeForcerReport: Sendable {
	/// Each root's concrete type, and what forced its tree: empty where it built none.
	public let forcersByRoot: [(root: String, forcers: [TreeForcer])]
	/// Each mock root the run generates, and whether its body is walked from its tree; `nil` where the run generates no
	/// mocks.
	var mockRoots: MockRootReport?

	/// This report of the production roots, with the mock roots of `mocksReport`, the report of the run that generated
	/// the module's mocks beside them.
	public func listingMockRoots(of mocksReport: TreeForcerReport) -> TreeForcerReport {
		var report = self
		report.mockRoots = mocksReport.mockRoots
		return report
	}

	/// How many roots built a tree. The gate of row 7 is 0.
	public var forcedRootCount: Int {
		forcersByRoot.count { !$0.forcers.isEmpty }
	}

	/// A line per root, `<root>\t<forcers, or none>`, then a line per mock root (`MockRootReport.lines`), then the count of
	/// roots that built a tree, which counts no mock root, then the count of mock roots listed, 0 where the run generates
	/// none: the line that tells a module with no mock root from a tool that lists none.
	public var lines: [String] {
		let mockRootLines = mockRoots?.lines ?? []
		return forcersByRoot.map { root in
			"\(root.root)\t\(root.forcers.isEmpty ? "none" : root.forcers.map(\.description).joined(separator: ", "))"
		} + mockRootLines + ["roots that built a tree: \(forcedRootCount) of \(forcersByRoot.count)", "mock roots listed: \(mockRootLines.count)"]
	}
}

/// A production root's code laid out from its node records, and the facts the checks of its tree read instead of it.
struct NodeRecordsLayout: Sendable {
	/// The extension that declares the root's generated initializer.
	let code: GeneratedCode
	/// The root's body as node records make it, which a test compares with the tree's: empty where no test observes node
	/// records, since nothing else reads it, and every root's layout lives until every root is planned.
	let rootBody: [GeneratedCode]
	/// How many records node records made.
	let recordCount: Int
	/// Whether the root is laid out from the per-type plan of its cycles (`NodeRecords.cycleVariants`), whose call places
	/// stand where the tree builds a place or closes on one, so that only the code compares with the tree's.
	let isLaidOutFromCyclePlan: Bool
	/// Whether a seam call of the root's world omits a value the world holds (`NodeRecords.seamCallOmitsProvidedValue`),
	/// which the tier omission check judges from the world.
	let seamCallOmitsProvidedValue: Bool
	/// The parameters each variant's function takes (`NodeRecords.functionParametersByVariant`), which the fold of the root's
	/// captures reads.
	let functionParametersByVariant: [[Property]]

	/// The layout of `instantiable`'s code from `nodeRecords`, which throws `NodeRecordRefusal.notLaidOut` where the
	/// engine cannot lay them out.
	init(of instantiable: Instantiable, nodeRecords: NodeRecords) throws {
		guard let code = try DependencyTreeGenerator.laidOutRootCode(of: instantiable, body: nodeRecords.rootBody, cycleVariants: nodeRecords.cycleVariants) else {
			throw NodeRecordRefusal.notLaidOut
		}
		self.init(code: code, nodeRecords: nodeRecords)
	}

	/// The layout of `instantiable`'s code from `nodeRecords`, or, where they take a production cycle member's labels for the
	/// calls a declaration answers (`NodeRecords.takesLabelsForCallsAnsweredByDeclaration`), from them only where the
	/// records made again without those labels (`recordsWithoutTakingLabels`) lay the world out too, and from the records
	/// made again where `nodeRecords` do not lay it out. Those labels make right a value the records without them read
	/// `nil` for; they never refuse a world the records without them lay out, nor open one those records refuse, whose
	/// refusal's mechanism stays. The second walk runs only for a world whose records take such a label.
	/// Temporary: the per-caller table (each emitted function's cells answered per call) writes every caller's answer in
	/// one walk, and removes this second walk and `NodeRecords.madeTakingLabelsForCallsAnsweredByDeclarationInSight(_:)`
	/// with it; until then a world that falls back keeps the code the records without the labels write.
	static func laidOutTakingLabelsForCallsAnsweredByDeclaration(of instantiable: Instantiable, nodeRecords: NodeRecords, recordsWithoutTakingLabels: () throws -> NodeRecords) throws -> NodeRecordsLayout {
		guard nodeRecords.takesLabelsForCallsAnsweredByDeclaration else {
			return try NodeRecordsLayout(of: instantiable, nodeRecords: nodeRecords)
		}
		let layoutWithoutTakingLabels = try NodeRecords.$takesLabelsForCallsAnsweredByDeclarationInWalk.withValueInItsOwnFrame(false) {
			try NodeRecordsLayout(of: instantiable, nodeRecords: recordsWithoutTakingLabels())
		}
		do {
			return try NodeRecordsLayout(of: instantiable, nodeRecords: nodeRecords)
		} catch {
			return layoutWithoutTakingLabels
		}
	}

	/// The layout `code` writes, of a root whose records are `nodeRecords`.
	init(code: GeneratedCode, nodeRecords: NodeRecords) {
		self.code = code
		rootBody = NodeRecordsObservation.observer == nil ? [] : nodeRecords.rootBody
		recordCount = nodeRecords.recordCount
		isLaidOutFromCyclePlan = !nodeRecords.cycleVariants.isEmpty
		seamCallOmitsProvidedValue = nodeRecords.seamCallOmitsProvidedValue
		functionParametersByVariant = nodeRecords.functionParametersByVariant
	}
}
