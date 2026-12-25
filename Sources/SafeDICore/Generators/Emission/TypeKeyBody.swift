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

/// The production type key (R1): a root's body laid out so that the places that build one type alike share one builder
/// function. Places are alike when they build one type in one way, in one family (plain or `@Sendable`), read the same
/// labels they do not bind, write bodies of the same shape whose calls reach alike places, and resolve each read to a
/// declaration of one form, or none. Each shared function is declared once, in the root's body, never nested in another,
/// before the first statement of the root's that reaches it; the functions of a cycle are declared together. A read every
/// call resolves to the declaration visible where the function is declared is captured, a read no call provides is `nil`
/// inside the function, and every other read is a parameter, which each call passes its own declaration, as a wrapper
/// where any call holds one.
///
/// The layout is read from the path key's plan (`PlaceRecord`), and every read of every place is checked against what the
/// path key reads there: where any read would resolve to another declaration, or a place records nothing, the root keeps
/// the path key's body. So the type key never changes a value the path key builds.
enum TypeKeyBody {

	/// The indentation of a root's statements, which every root body is written after.
	static let rootStatementIndentation = "        "
}

/// The body of one variant of the per-type plan of a root's cycles: the record of the variant's one place, whose children
/// are its body's statements, and whether the body is in the `@Sendable` family.
struct CycleVariantRecord: Sendable {
	let record: BuiltPlaceRecord
	let isInSendableFamily: Bool
	/// The function's parameters after the forwarded value: one per label the variant's declaration reads from above whose
	/// answer is a declaration that is not still being built, typed as that declaration, or as its instance where the
	/// answer is a lazily instantiated declaration's instance. Every call of the variant passes one value for each.
	let parameters: [Property]

}

/// A declaration of the path key's body: a statement of a body, a forwarded property or a cycle parameter of a place's
/// function, or none.
enum PathValue: Hashable {
	case none
	case statement(body: Int, index: Int)
	case forwarded(body: Int, label: String)
	case cycleParameter(body: Int, label: String)
}

/// A declaration of the type key's body: a statement of a class's body or the root's (class 0), a forwarded property of a
/// class's function, a read a class's function takes as a parameter, or none.
enum TypeDeclaration: Hashable {
	case none
	case statement(owner: Int, index: Int)
	case forwarded(owner: Int, label: String)
	case read(owner: Int, label: String)
}

/// What a class's function does with a label it reads and does not bind.
enum ReadOutcome: Hashable {
	/// No call provides it: the function reads `nil`.
	case none
	/// Every call resolves it to the declaration visible where the function is declared, which the function captures.
	case captured(TypeDeclaration)
	/// The function takes it as a parameter.
	case passed
}

/// A position in a class's body (or the root's, class 0) at which a call of a class's function is made.
struct CallSite: Hashable {
	let owner: Int
	let index: Int
}

struct TypeKeyLayout {
	/// A body of the path key's walk, laid out once for each view (R1b §2a): the root's (body 0), or the builder function
	/// of the places of one plan node, in one family, whose look-ups outside it resolve to declarations alike and whose
	/// cycle parameters are passed declarations alike (`KeyedDeclaration`). Every step asks a view what it would ask each of
	/// its places through the view's first place, since every place answers alike inside the view, but asks what the view
	/// resolves a label to outside it at each of its edges (`resolution(of:atPlace:edge:)`): the outcome of each read takes
	/// every edge, and each place's call is checked where its parent makes it (`checkEveryRead`'s `.built` case, run for
	/// every body that holds a place of the view).
	struct Body {
		/// The body holding the view's first place, which the walk reached it through.
		let parent: Int
		/// The index of the first place's statement in `parent`.
		let position: Int
		/// The parent bodies and statement indices of the view's other places, which count the places the view stands for.
		var otherEdges = [(parent: Int, position: Int)]()
		let record: BuiltPlaceRecord?
		/// Whether the body is in the `@Sendable` family: its own function is `@Sendable`, or one enclosing it is.
		let isInSendableFamily: Bool
		/// Whether the body's statements are written inside a function the layout decorates `@Sendable`: the family's, or,
		/// where the layout reads its views again (`TypeKeyLayout.decoratedVariants`), a variant's whose function a
		/// `@Sendable` function calls, or one enclosing such a variant's body.
		var isInsideDecoratedFunction = false
		/// The labels the body looks up outside it: its plan node's `Domain`, and the domains of the functions its closers
		/// call.
		let domainLabels: Set<String>
		/// What each label of `domainLabels` resolves to at the view's first place, where the walk first reached the view:
		/// the nearest declaration outside the body (`lookUp(_:inBody:before:)` from `parent` before `position`), so that a
		/// look-up climbing out of the body, which climbs through that place, stops here rather than walking every body
		/// above it. The view's key holds each one as `keyed(_:label:byKind:)` gives it.
		let outerView: [String: PathValue]
		var statements = [Statement]()
		/// The positions of the statements that bind each label, ascending.
		var positionsByLabel = [String: [Int]]()
		/// The positions of the statements that declare each function, by its name (`AliasPlaceRecord.declaredFunctionNames`),
		/// apart from the labels the statements bind, so no read of a label resolves to a function.
		var positionsByDeclaredFunction = [String: [Int]]()
		let forwardedLabels: Set<String>
		/// The parameters of the body's function a cycle closes on, or of a variant's function: what its calls pass it.
		let cycleParameters: [Property]
		/// The labels of `cycleParameters`, which every look-up through the body reads.
		let cycleParameterLabels: Set<String>
		/// The function a statement of `parent` declares (`AliasPlaceRecord.function`), whose body this is: its statements,
		/// then its returned call, the body's last statement; `nil` for a place's body. Such a body has no place of its own:
		/// it is declared where its statement is, under its own name, and called by the closers on that name.
		var callingFunction: CallingFunction?

	}

	/// What a plan node's reads look up outside its own body, whatever context it is in: the labels, and the names of the
	/// functions its closers call.
	struct Domain: Sendable {
		var labels = Set<String>()
		var closedOnFunctionNames = Set<String>()
		/// Whether a closer beneath the node's own body, rather than one of its own statements, calls a function declared
		/// outside it.
		var closesBeneathItsBody = false
		/// The names among `closedOnFunctionNames` that a member of a loop of builders calls, rebinding a sibling
		/// (`ClosingPlaceRecord.rebindsLoopMember`): the only names a statement's function can answer. A node whose domain
		/// holds none resolves each name to an enclosing place's function, with no look-up among statements.
		var loopMemberFunctionNames = Set<String>()
	}

	/// A statement of a body: a place built by its own function, a constant built in place, a cycle-closing scope, a
	/// rename, or a place written as text that declares a function of its own before its binding (`function`), whose body
	/// is `body`.
	enum Statement {
		case built(body: Int)
		case inline(BuiltPlaceRecord)
		case closer(ClosingPlaceRecord, target: Int)
		case alias(AliasPlaceRecord)
		case function(AliasPlaceRecord, body: Int)
	}

	var bodies = [Body]()
	/// The number of the root body's first statements that stand for declarations outside it, which are never spelled.
	var outerDeclarationCount = 0
	/// The root functions the root declares before its statements, which the text of a statement kept as the path key's code
	/// leaves out.
	var rootFunctionNames = Set<String>()
	/// The root functions the path key keeps where their calls declare them (`RootFunctionHoisting`): a statement of the
	/// root's body that holds one keeps the path key's code.
	var keptRootFunctionNames = Set<String>()
	/// The names bound around the root's body, which no function the layout declares takes.
	var namesInScope = Set<String>()
	/// The functions declared around the root's body that a place of it may close a cycle on by name: a body laid out on its
	/// own whose tree closes on a place above it calls that place's function, declared around it, as its records closed on
	/// it.
	var functionsDeclaredOutside = Set<String>()
	/// The seam calls a fill's body laid out on its own re-enters, by the name of the call's function: where the fill's tree
	/// builds the call it fills again, its records close on the call above, whose function the fill cannot see, and the
	/// body declares the call again in its place, as the tree does, naming the call's dispatchers, which the fill's
	/// function sees, rather than declaring its fills again.
	var reenteredCalls = [String: AliasPlaceRecord]()
	/// The functions declared around or before the body that a call in it may refer to by name: the root functions the
	/// plan's places call, and the fills and level functions of a call whose fill the body is. A function the layout
	/// declares under one's name is named apart by the type it builds, as the tree named a builder function apart from a
	/// fill or level function a call beneath it refers to.
	var functionNamesCallsReferTo = Set<String>()
	/// Whether a body that declares a label after a read of it answers the read, as the tree does (`bodyAnswers`), so that
	/// the read finds no declaration above the body: a mock's layout, where one variant's calls may see a declaration and
	/// that declaration hidden (`OnlyIfAvailableAnswers.context(merging:with:isMockWorld:)`). Production refuses such
	/// calls, and keeps look-ups that climb past a body's later declarations until F5 lifts that refusal.
	var hidesDeclarationsAboveLaterOnes = false
	/// Whether the layout is a production root's (`DependencyTreeGenerator.laidOutRootCode(of:body:cycleVariants:)`) or a
	/// seam's own tree's (`DependencyTreeGenerator.laidOutSeamRootCode(of:seamRoot:nodeRecords:)`), not a mock's or a
	/// filled call's: it decides the deliberate gap of a mock's layout, how a rename of a class's own parameter is typed
	/// (`computeParameterTypes()`).
	var readsInstancesThroughTakenWrappers = false
	/// The parameters of the function the root's body is written in that a value path of the root's body may name as a
	/// passed argument.
	var rootPassedArgumentNames = Set<String>()
	/// The views whose bodies wrap a member of a loop of builders again (`ClosingPlaceRecord.rebindsLoopMember`).
	var loopRebindingBodies = Set<Int>()
	/// The views other than the root's in post-order of the view DAG.
	var postOrder = [Int]()
	/// The domain of each plan node the walk reached.
	var domainsByNode = [PlanNode: Domain]()
	/// The shape number of each plan node a view's key has read (`shapeNumber(of:)`).
	var shapeNumbersByNode = [PlanNode: Int]()
	/// The plan nodes given a number of a shape of their own, by what their records hold that every comparison of shapes
	/// reads first (`ShapeBucket`), each with its number and its shape once a node of its bucket was compared with it: a
	/// node alone in its bucket is never compared, so its shape, which holds its body's code, is never made
	/// (`shapeNumber(of:)`).
	var numberedNodesByBucket = [ShapeBucket: [NumberedNode]]()
	/// How many shape numbers the walk has given, in the order it first met the shapes.
	var shapeCount = 0
	/// The functions the statements of each body the walk has reached declare, by name, the first of each name: where a
	/// closer's function is resolved (`resolvedFunction(named:from:)`), in one look-up per enclosing body rather than a scan
	/// of its statements, which a wide body of a cycle would repeat for each of its statements.
	/// A function a place written as text declares is `nil`: no closer's function resolves to it, or past it.
	var declaredFunctionsByBody = [Int: [String: DeclaredFunction?]]()
	/// The closing statements that call each body's function: their body and their index in it.
	var closersByTarget = [Int: [(body: Int, index: Int)]]()
	/// What each closing statement passes each label it passes, by its body and index (`recordCloser(_:at:closing:)`).
	var cycleArgumentsByCloser = [CallSite: [String: PlaceRead]]()
	/// The labels each body's function reads and does not bind, in the order it first reads them.
	var reads = [[String]]()
	/// The labels of each body's reads that some read inside it reads a value of: a read whose source is no `nil`
	/// (`ArgumentSource.nil`), as a receive only if available of a type no declaration above it gives is not. One set per
	/// body, a subset of its `reads`, filled in the pass that settles them (`GenerationWork.Step.settlingValueReadsOfViews`).
	var valueReads = [Set<String>]()
	/// The labels of each body's reads that some read inside it requires a value of.
	var requiredReads = [Set<String>]()
	/// For each body, a declaration outside it each label it reads resolves to, `.none` where every such read is `nil`:
	/// only which labels are `.none` is read (`resolution(of:atPlace:edge:)`), since a view a body holds can stand for
	/// places beneath other bodies, whose declarations it holds alike, not the same.
	var escapingReads = [[String: PathValue]]()
	/// Each body's class, numbered from 1 in the order the walk first reaches a member; the root is class 0.
	var classByBody = [Int]()
	/// Each class's members, in walk order.
	var membersByClass = [[Int]]()
	/// The labels each class's function is handed (`BuiltPlaceRecord.parameterProperties`), empty for the root's.
	var parameterLabelsByClass = [Set<String>]()
	/// The classes each class's body calls, and the call sites of each class.
	var calleesByClass = [Set<Int>]()
	var callSitesByClass = [Set<CallSite>]()
	/// The `_received` functions' classes declared where every function is only because such a function calls them
	/// (`callingFunctionClassesCalledFromFunctionsDeclaredWhereEveryFunctionIs()`), set by `computePlacement`.
	var callingFunctionClassesDeclaredForTheirCallers = Set<Int>()
	/// Where each class's function is declared: the class whose body declares it (0 for the root's), the index of the
	/// statement it is declared before, and the depth of that body.
	var placementOwner = [Int]()
	var placementIndex = [Int]()
	var placementDepth = [Int]()
	/// The functions declared before each statement of each class's body: those declared for every call in that body,
	/// ordered by the first reach of their cycle and then their own, and last the one whose only call is the statement.
	var hoistedFunctions = [CallSite: [Int]]()
	var attachedFunction = [CallSite: Int]()
	/// The statements that bind a value for the calls of a public mock's loop functions and are not bound where they stand
	/// (`placesOfLoopValues()`), set before the statements are spelled.
	var loopValuePlaces = [CallSite: LoopValuePlace]()
	/// Whether the functions of a public mock's loops bind wrappers that enter them again (`ReentryUse`), set with them.
	var bindsLoopReentries = false
	/// Whether each member of a loop of builders whose function one statement of the root's body alone reaches is declared
	/// right before that statement (`TypeKeyBody.statements(ofRootBody:…)`), and the members so declared.
	var declaresLoopMembersAsThePathKeyDoes = false
	/// Whether the layout declares every function as the path key nests it, loops included, whatever loops it lays out
	/// (`TypeKeyBody.statements(ofRootBody:…)`'s `nestsLoopMembersWhereReadsResolveOtherwise`).
	var nestsEveryFunctionAsThePathKeyDoes = false
	var loopMembersDeclaredAsThePathKeyDoes = [Int]()
	var outcomes = [[String: ReadOutcome]]()
	/// For each variant body of the per-type plan, the labels of its cycle parameters that every call passes one
	/// statement of the root's body, by that statement's position: its function captures the statement, as today's does
	/// (`rootStatementsCapturedByVariants()`).
	var rootStatementsCapturedByVariant = [Int: [String: Int]]()
	var parameterTypes = [[String: TypeDescription]]()
	/// The value each cycle parameter of a place holds at every call of its function, where every call passes one.
	var normalizedCycleParameters = [Int: [String: PathValue]]()
	var isDecorated = [Bool]()
	/// Each class's function name, as its slot (`NameSlots`), and `""` for a class with no representative.
	var functionNames = [String]()
	/// The names the layout claims, by slot.
	var slotNames = [String]()
	/// The rows whose functions another layout spells: a class whose representative is one is spelled as a reference
	/// (`RowReference`), its text put in its place once every layout is done (`NameSlots.replacingRowReferences`).
	var rowsSpelledElsewhere = Set<Int32>()
	/// Whether the layout is the module's pass of rows (`TypeKeyBody.prelaidRows`), which checks and spells no call
	/// its root makes.
	var isModulePass = false
	/// Whether the layout spells each name it claims as a slot (`NameSlots`): only a layout that reads or writes rows.
	var spellsNamesAsSlots = false
	/// What the module's pass read of each row it laid out (`PrelaidRows`), which a world reads in place of the row's
	/// records, or `nil` where the layout reads every record itself.
	var prelaidRows: PrelaidRows?
	/// The skeleton each body read from the module's pass was read from.
	var skeletonsByBody = [Int: RowSkeleton]()
	/// The rows the layout reads as leaves where the module's pass laid them out: it reads none of their statements, and
	/// names the classes beneath them from the pass's classes (`LeafDescendantClass`).
	var rowsReadAsLeaves = Set<Int32>()
	/// Whether the world calls a row from elsewhere in place of its function: such a row is read as a leaf beneath which
	/// nothing is named, and is never walked.
	var readsRowAsCall: @Sendable (Int32) -> Bool = { _ in false }
	/// The bodies read as leaves.
	var leafBodies = Set<Int>()
	/// Each class's place among the classes and the leaf descendants, in the order a walk into the rows would first reach a
	/// member, by class.
	var classPositions = [Int]()
	/// The classes beneath the leaves, in the order a walk into them would first reach a member.
	var leafDescendants = [LeafDescendantClass]()
	/// The leaf descendant of each class of the module's pass beneath a leaf.
	var leafDescendantByPassClass = [Int: Int]()
	/// The leaf descendants first reached beneath each leaf's class.
	var leafDescendantsByClass = [Int: Range<Int>]()
	/// The leaf descendants whose functions are declared before each statement of the root's body.
	var hoistedLeafDescendants = [CallSite: [Int]]()
	/// The first class of each class's strongly connected component of calls, by class.
	var firstClassOfComponent = [Int]()
	/// The reference marker of each leaf descendant's function, by leaf descendant.
	var leafDescendantFunctionCode = [GeneratedCode]()
	/// The references to rows spelled elsewhere, by the index each reference's marker holds.
	var rowReferences = [RowReference]()
	/// The text of each row's function this layout spells, its names as slots numbered within it.
	var rowTexts = [RowTextKey: PrelaidFunctionText]()
	/// The slot of each class's function name, and -1 for a class with no representative.
	var functionNameSlots = [Int]()
	/// The variants of the per-type plan, which call places name by index; empty where the layout reads the path key's plan
	/// alone.
	var variants = [CycleVariantRecord]()
	/// Whether each variant's function is decorated `@Sendable`, as the layout's first reading decorated it, where a class
	/// that reads a value apart inside `@Sendable` functions was called from outside every decorated function
	/// (`variantsDecoratedWhereViewsReadApart()`); `nil` on the first reading.
	var decoratedVariants: [Bool]?
	/// The body of each variant the walk has reached, by the variant's index.
	var variantBodiesByIndex = [Int: Int]()
	/// The bodies of the variants, which have no place of their own: every call of one is a closing statement.
	var variantBodies = Set<Int>()
	/// The passed arguments each call of a place's function hands it, keyed by the body and index of the call: the places
	/// of one view can each hand their own.
	var passedArgumentsByCall = [[Int]: [PassedArgument]]()
	/// The labels the call at each edge passes `nil` though a declaration of each is visible there
	/// (`BuiltPlaceRecord.labelsCallPassesNil`), by `[parent, position]`.
	var labelsPassedNilByCall = [[Int]: Set<String>]()
	/// The declaration each label a view reads outside it resolves to at each of its places, keyed by the body and index of
	/// the place's statement: what the walk looked up for the view's key, which `resolution(of:atPlace:edge:)` reads rather
	/// than walking up again.
	var outerDeclarationsByEdge = [[Int]: [String: PathValue]]()
}

extension Array {
	/// `count` copies of `value`, as `Array(repeating:count:)` makes them. In Swift 6.2 that initializer allocates its
	/// buffer in a standard library function that is not specialized for the element type, which looks the buffer's type
	/// up at every call: on the small tables a layout makes for each body, the look-up costs more than the table. Growing
	/// the array allocates through code specialized for the element type.
	init(repeatedly value: Element, count: Int) {
		self.init()
		reserveCapacity(count)
		for _ in 0..<count {
			append(value)
		}
	}
}
