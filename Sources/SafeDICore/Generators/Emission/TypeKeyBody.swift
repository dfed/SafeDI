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
	/// The statements of a root's body in the type key's layout, each indented as a root's statements are, or `nil` where the
	/// root keeps `rootBody`, the path key's statements. `outerDeclarations` are the declarations in scope before the root's
	/// body that it does not write: a seam's parameters, as its narrowest tier binds them. A read the path key resolves to one
	/// is resolved to it in the type key's layout too, never to `nil`. No function the layout declares takes a name of
	/// `namesInScope`, the names bound around the body, such as a seam's parameters' internal names. A value path of the
	/// root's body may name each of `rootPassedArgumentNames`, the parameters of the function the body is written in that
	/// its places read as a function's place reads a passed argument; the layout takes each as a name in scope too. A mock,
	/// whose body the type key's layout replaces whatever it holds, lays out every loop of builders (`laysOutEveryLoop`);
	/// production keeps the path key's body where it writes each member's function once. A mock's layout takes a body
	/// that declares a label after a read of it as answering the read (`hidesDeclarationsAboveLaterOnes`). Where
	/// `declaresLoopMembersAsThePathKeyDoes` is set, the function of each member of a loop of builders that one statement of
	/// the root's body builds is declared right before that statement, as the path key declares a loop it writes once,
	/// rather than with the loop's other functions, and every other function is declared in the body that calls it, as the
	/// path key nests it. It applies only where the path key writes each loop once, and exists
	/// so that a root laid out from node records writes the path key's bytes where the path key keeps 2.4.0's form for a
	/// loop; once the records place functions themselves, placement comes from them and this goes.
	/// - Parameter hoisting: The root functions `rootBody` reaches (`RootFunctionHoisting.hoisting(_:indentation:)`), which a
	///   caller that keeps the path key's body where this returns `nil` reads once for both; without it, `rootBody` is a node
	///   records body (`RootFunctionHoisting.hoisting(ofNodeRecordsBody:)`).
	/// - Parameter nestsFunctionsWhereNoLoopIs: Whether, under `declaresLoopMembersAsThePathKeyDoes`, a body with no loop of
	///   builders declares each function in the body that calls it too, as the path key nests a fill's functions, rather than
	///   in the root's body, as the path key declares a root's.
	/// - Parameter nestsLoopMembersWhereReadsResolveOtherwise: Whether a layout that lays out every loop and finds a read
	///   resolving otherwise lays the body out again with each function declared as the path key nests it, loops included: a
	///   loop member that makes a mate again at the top of its function, before its own declaration of a label the mate's
	///   function reads, then calls that function where it captures the value the path key's does, which no argument named
	///   in the member's function could pass, and a function two root builders share, whose loop member reads a label its
	///   caller forwards beside a mate's own of the same name. A mock's layout and a production root's set it.
	/// - Parameter functionNamesCallsReferTo: The functions declared around the body that a call in it may refer to by name,
	///   the fills and level functions of a call whose fill the body is, from which a function the layout declares is named
	///   apart by the type it builds (`TypeKeyLayout.functionNamesCallsReferTo`).
	/// - Parameter gathersLabelsReadAsText: Whether the body is a production root's or a seam's own tree's
	///   (`TypeKeyLayout.gathersLabelsReadAsText`).
	static func statements(
		ofRootBody rootBody: [GeneratedCode],
		outerDeclarations: [Property] = [],
		namesInScope: Set<String> = [],
		rootPassedArgumentNames: Set<String> = [],
		laysOutEveryLoop: Bool = false,
		hidesDeclarationsAboveLaterOnes: Bool = false,
		declaresLoopMembersAsThePathKeyDoes: Bool = false,
		nestsFunctionsWhereNoLoopIs: Bool = false,
		nestsLoopMembersWhereReadsResolveOtherwise: Bool = false,
		hoisting: RootFunctionHoisting.Hoisting? = nil,
		indentation: String = rootStatementIndentation,
		variants: [CycleVariantRecord] = [],
		functionsDeclaredOutside: Set<String> = [],
		functionNamesCallsReferTo: Set<String> = [],
		reenteredCalls: [String: AliasPlaceRecord] = [:],
		gathersLabelsReadAsText: Bool = false,
	) -> [GeneratedCode]? {
		var layout = TypeKeyLayout()
		layout.gathersLabelsReadAsText = gathersLabelsReadAsText
		layout.functionNamesCallsReferTo = functionNamesCallsReferTo
		layout.reenteredCalls = reenteredCalls
		layout.hidesDeclarationsAboveLaterOnes = hidesDeclarationsAboveLaterOnes
		layout.declareOuter(outerDeclarations)
		layout.namesInScope = namesInScope.union(rootPassedArgumentNames).union(functionsDeclaredOutside)
		layout.functionsDeclaredOutside = functionsDeclaredOutside
		layout.rootPassedArgumentNames = rootPassedArgumentNames
		layout.variants = variants
		// The layout as given is kept only where a body whose reads resolve otherwise is laid out again: a copy shares the
		// layout's storage, so each table the layout then fills would be copied first.
		let given = nestsLoopMembersWhereReadsResolveOtherwise && laysOutEveryLoop ? layout : nil
		let result = layOut(rootBody, in: &layout, laysOutEveryLoop: laysOutEveryLoop, declaresLoopMembersAsThePathKeyDoes: declaresLoopMembersAsThePathKeyDoes, nestsFunctionsWhereNoLoopIs: nestsFunctionsWhereNoLoopIs, hoisting: hoisting, indentation: indentation)
		switch (result, given) {
		case let (.success(statements), _):
			return statements
		case var (.failure(.readResolvesOtherwise), nested?):
			nested.nestsEveryFunctionAsThePathKeyDoes = true
			GenerationWork.record(1, by: .layingOutRootBodyNested)
			guard case let .success(statements) = layOut(rootBody, in: &nested, laysOutEveryLoop: true, declaresLoopMembersAsThePathKeyDoes: true, nestsFunctionsWhereNoLoopIs: true, hoisting: hoisting, indentation: indentation) else { return nil }
			return statements
		case (.failure, _):
			return nil
		}
	}

	/// Whether two root bodies of one mock, `lhs` and `rhs`, lay out to the same text, each as
	/// `statements(ofRootBody:outerDeclarations:namesInScope:rootPassedArgumentNames:laysOutEveryLoop:)` lays out a mock's
	/// body, or both keep the path key's body.
	static func laysOutAlike(_ lhs: [GeneratedCode], _ rhs: [GeneratedCode], outerDeclarations: [Property], namesInScope: Set<String>, rootPassedArgumentNames: Set<String>) -> Bool {
		func text(_ body: [GeneratedCode]) -> String? {
			statements(ofRootBody: body, outerDeclarations: outerDeclarations, namesInScope: namesInScope, rootPassedArgumentNames: rootPassedArgumentNames, laysOutEveryLoop: true).map { GeneratedCode.lines($0).spelled() }
		}
		return text(lhs) == text(rhs)
	}

	/// The statements of a root's body laid out from the per-type plan of its cycles, or `nil` where the root keeps the path
	/// key's body: `rootBody`'s places, and the body of each variant a call place calls, each built once. A call place of a
	/// cyclic member is a closing record whose target is its variant's index (`ClosingPlaceRecord.targetVariant`), whether or not the
	/// path key would build the member there, and passes every label the variant's body reads from above as a cycle
	/// argument read where the call is made. So a variant's function takes as a parameter only what its calls resolve to
	/// different declarations, captures what they all resolve to the declaration visible where it is declared, and reads
	/// `nil` where none provides it, by the rules the path key's plan is laid out by; its name is the layout's, claimed as
	/// every other function's is. A root with a variant whose body reads a label it does not take as a cycle parameter, or a
	/// call of a variant `variants` does not hold, keeps the path key's body.
	static func statements(ofRootBody rootBody: [GeneratedCode], variants: [CycleVariantRecord], outerDeclarations: [Property] = [], namesInScope: Set<String> = [], hoisting: RootFunctionHoisting.Hoisting? = nil, gathersLabelsReadAsText: Bool = false) -> [GeneratedCode]? {
		guard case let .success(statements) = layOut(rootBody, variants: variants, outerDeclarations: outerDeclarations, namesInScope: namesInScope, hoisting: hoisting, gathersLabelsReadAsText: gathersLabelsReadAsText) else { return nil }
		return statements
	}

	/// `statements(ofRootBody:variants:outerDeclarations:namesInScope:)`, or the stage of the layout that kept the path
	/// key's body.
	static func layOut(_ rootBody: [GeneratedCode], variants: [CycleVariantRecord], outerDeclarations: [Property], namesInScope: Set<String>, hoisting: RootFunctionHoisting.Hoisting? = nil, gathersLabelsReadAsText: Bool = false) -> Result<[GeneratedCode], TypeKeyRefusal> {
		var layout = TypeKeyLayout()
		layout.gathersLabelsReadAsText = gathersLabelsReadAsText
		layout.declareOuter(outerDeclarations)
		layout.namesInScope = namesInScope
		layout.variants = variants
		// A root laid out from the per-type plan keeps no path key's body to fall back to, so it lays out every loop of
		// builders it holds, the one the path key writes once too, as a mock's layout does.
		return layOut(rootBody, in: &layout, laysOutEveryLoop: true, hoisting: hoisting)
	}

	/// `rootBody` laid out by `layout`, which holds the declarations before it and the variants its call places call, or
	/// the stage of the layout that kept the path key's body. Where `laysOutEveryLoop` holds, a loop of builders the path key
	/// writes once is laid out too, and where `declaresLoopMembersAsThePathKeyDoes` holds, its members are declared as
	/// `statements(ofRootBody:…)` says. `nestsFunctionsWhereNoLoopIs`, `hoisting` and `indentation` are
	/// `statements(ofRootBody:…)`'s.
	static func layOut(_ rootBody: [GeneratedCode], in layout: inout TypeKeyLayout, laysOutEveryLoop: Bool = false, declaresLoopMembersAsThePathKeyDoes: Bool = false, nestsFunctionsWhereNoLoopIs: Bool = false, hoisting: RootFunctionHoisting.Hoisting? = nil, indentation: String = rootStatementIndentation) -> Result<[GeneratedCode], TypeKeyRefusal> {
		let unread = layout
		let laidOut = layOutOnce(rootBody, in: &layout, laysOutEveryLoop: laysOutEveryLoop, declaresLoopMembersAsThePathKeyDoes: declaresLoopMembersAsThePathKeyDoes, nestsFunctionsWhereNoLoopIs: nestsFunctionsWhereNoLoopIs, hoisting: hoisting, indentation: indentation)
		// A class decorated for its calls alone and called from outside every decorated function holds places of both
		// contexts, which read a value apart inside `@Sendable` functions: the layout reads its views again, once, keyed by
		// the context the first reading decorated (`variantsDecoratedWhereViewsReadApart()`).
		guard let decoratedVariants = layout.variantsDecoratedWhereViewsReadApart() else { return laidOut }
		layout = unread
		layout.decoratedVariants = decoratedVariants
		return layOutOnce(rootBody, in: &layout, laysOutEveryLoop: laysOutEveryLoop, declaresLoopMembersAsThePathKeyDoes: declaresLoopMembersAsThePathKeyDoes, nestsFunctionsWhereNoLoopIs: nestsFunctionsWhereNoLoopIs, hoisting: hoisting, indentation: indentation)
	}

	static func zzLayOutOnce(_ rootBody: [GeneratedCode], in layout: inout TypeKeyLayout, laysOutEveryLoop: Bool, declaresLoopMembersAsThePathKeyDoes: Bool, nestsFunctionsWhereNoLoopIs: Bool, hoisting: RootFunctionHoisting.Hoisting?, indentation: String) -> Result<[GeneratedCode], TypeKeyRefusal> {
		let r = layOutOnceInner(rootBody, in: &layout, laysOutEveryLoop: laysOutEveryLoop, declaresLoopMembersAsThePathKeyDoes: declaresLoopMembersAsThePathKeyDoes, nestsFunctionsWhereNoLoopIs: nestsFunctionsWhereNoLoopIs, hoisting: hoisting, indentation: indentation)
		if case let .failure(f) = r {
			zzTrace("layOut failure \(f) bodies=\(layout.bodies.count) variants=\(layout.variants.count)")
		}
		return r
	}

	/// One reading of `layOut(_:in:laysOutEveryLoop:declaresLoopMembersAsThePathKeyDoes:nestsFunctionsWhereNoLoopIs:hoisting:indentation:)`.
	private static func layOutOnce(_ rootBody: [GeneratedCode], in layout: inout TypeKeyLayout, laysOutEveryLoop: Bool, declaresLoopMembersAsThePathKeyDoes: Bool, nestsFunctionsWhereNoLoopIs: Bool, hoisting: RootFunctionHoisting.Hoisting?, indentation: String) -> Result<[GeneratedCode], TypeKeyRefusal> {
		zzLayOutOnce(rootBody, in: &layout, laysOutEveryLoop: laysOutEveryLoop, declaresLoopMembersAsThePathKeyDoes: declaresLoopMembersAsThePathKeyDoes, nestsFunctionsWhereNoLoopIs: nestsFunctionsWhereNoLoopIs, hoisting: hoisting, indentation: indentation)
	}

	private static func layOutOnceInner(_ rootBody: [GeneratedCode], in layout: inout TypeKeyLayout, laysOutEveryLoop: Bool, declaresLoopMembersAsThePathKeyDoes: Bool, nestsFunctionsWhereNoLoopIs: Bool, hoisting: RootFunctionHoisting.Hoisting?, indentation: String) -> Result<[GeneratedCode], TypeKeyRefusal> {
		// The root functions the plan's places call are declared once, before every statement, as the path key declares
		// them (`RootFunctionHoisting`). A statement of the root's body that holds one the path key keeps in place keeps the
		// path key's code, which declares it where its call does, and every other statement is laid out by type; a node
		// records body's calls write such a function where they are themselves (`Hoisting.callsWriteKeptFunctions`).
		// A body given without its root functions read is a node records body: the tree's callers read them and pass them.
		let hoisting = hoisting ?? RootFunctionHoisting.hoisting(ofNodeRecordsBody: rootBody)
		let rootFunctionDeclarations = hoisting.declarations
		layout.rootFunctionNames = hoisting.declaredNames
		layout.keptRootFunctionNames = hoisting.callsWriteKeptFunctions ? [] : hoisting.rootFunctionNames.subtracting(hoisting.declaredNames)
		layout.namesInScope.formUnion(hoisting.rootFunctionNames)
		layout.functionNamesCallsReferTo.formUnion(hoisting.rootFunctionNames)
		guard layout.read(rootBody) else { return .failure(.placeNotRead) }
		GenerationWork.record(layout.bodies.count - 1, by: .layingOutTypeKeyViews)
		guard layout.computeReads() else { return .failure(.readsNotResolved) }
		guard layout.variantsReadOnlyTheirCycleParameters() else { return .failure(.variantReadsLabelItTakesNoParameterOf) }
		layout.computeClasses()
		let rowsToWalk = layout.readLeafDescendants()
		guard rowsToWalk.isEmpty else { return .failure(.leafDescendantMeetsReadClass(rowsToWalk: rowsToWalk)) }
		// A root whose loops of builders the path key writes once each keeps the path key's body, the members' functions
		// nested as before the type key laid loops out.
		let laysOutLoops = layout.laysOutLoops()
		// A body with no loop lays its loops out (`laysOutLoops()`), and nests its functions only where the path key nests a
		// fill's.
		layout.declaresLoopMembersAsThePathKeyDoes = declaresLoopMembersAsThePathKeyDoes && (!laysOutLoops || nestsFunctionsWhereNoLoopIs && layout.loopRebindingBodies.isEmpty || layout.nestsEveryFunctionAsThePathKeyDoes)
		guard laysOutEveryLoop || laysOutLoops else { return .failure(.loopWrittenOnce) }
		guard layout.computePlacement() else { return .failure(.functionNotPlaced) }
		layout.placeLeafDescendants()
		layout.computeOutcomes()
		guard layout.variantsCaptureTheRootStatementsTheyRead() else { return .failure(.variantReadsLabelItTakesNoParameterOf) }
		guard layout.keepsCapturesOfLoopMembersDeclaredAsThePathKeyDoes() else { return .failure(.loopMemberCapturesLaterBinding) }
		guard layout.computeParameterTypes() else { return .failure(.parameterHasNoType) }
		guard layout.checkEveryRead() else { return .failure(.readResolvesOtherwise) }
		guard layout.checkValuePaths() else { return .failure(.valuePathResolvesOtherwise) }
		layout.computeDecoratorsAndNames()
		guard layout.checkSendableMarks() else { return .failure(.sendableMarkDiffers) }
		guard let statements = layout.spelledRootStatements(indentation: indentation) else { return .failure(.statementNotSpelled) }
		return .success(rootFunctionDeclarations + statements)
	}

	/// The statements of a function the root declares whose body is one tree's statements (`ScopeGenerator.generateFillCode`
	/// makes one), in the type key's layout, each indented by `indentation`, or `nil` where the function keeps `functionBody`,
	/// its tree's statements in the path key's layout. `outerDeclarations` are the function's parameters. The root functions
	/// the tree declares that the root declares beside the function, `declaredNames`, are left out, as the root's own
	/// statements leave them out; every other one stays where the tree declares it: a statement that holds one keeps the path
	/// key's code.
	static func statements(ofFunctionBody functionBody: [GeneratedCode], outerDeclarations: [Property], omittingRootFunctionsNamed declaredNames: Set<String>, indentation: String) -> [GeneratedCode]? {
		let heldNames = Set(RootFunctionHoisting.names(in: functionBody))
		return statements(
			ofRootBody: functionBody,
			outerDeclarations: outerDeclarations,
			namesInScope: Set(outerDeclarations.map(\.label)),
			hoisting: RootFunctionHoisting.Hoisting(rootFunctionNames: heldNames, declaredNames: heldNames.intersection(declaredNames), declarations: [], body: functionBody),
			indentation: indentation,
		)
	}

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

	/// The variant whose body is `record`, whose declaration reads `labels` from above, the body answering them `answers`.
	init(record: BuiltPlaceRecord, isInSendableFamily: Bool, labels: [String], answers: [Answer]) {
		self.record = record
		self.isInSendableFamily = isInSendableFamily
		parameters = zip(labels, answers).compactMap { label, answer in answer.parameter(labeled: label) }
	}

	/// The variant whose body is `record`, whose function takes `parameters`, which each call passes its own nearest
	/// declarations of, `nil` where none is available at the call.
	init(record: BuiltPlaceRecord, isInSendableFamily: Bool, parameters: [Property]) {
		self.record = record
		self.isInSendableFamily = isInSendableFamily
		self.parameters = parameters
	}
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

		/// The parent body and statement index of each of the view's places.
		var edges: [(parent: Int, position: Int)] {
			[(parent, position)] + otherEdges
		}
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

	/// What tells two places of one plan node apart (`Body`).
	struct ViewKey: Hashable {
		/// The shape number of the place's plan node (`shapeNumber(of:)`).
		let node: Int
		let isInSendableFamily: Bool
		/// `Body.isInsideDecoratedFunction` of the view's place: one place inside a decorated function and one outside every
		/// such function read a value apart (`AliasPlaceRecord.textInsideSendableFunctions`), so they are no view of one.
		let isInsideDecoratedFunction: Bool
		let outerView: [String: KeyedDeclaration]
		let cycleArguments: [KeyedDeclaration]
		/// The statements of enclosing bodies whose functions the view's closers call, a loop of builders' members, in the order
		/// the walk of the names first reaches them (`closedOnFunctions(named:from:closesBeneathItsBody:)`).
		let closedOnStatements: [ClosedOnStatementKey]
		/// The statement each name of that walk resolves to, by its position in `closedOnStatements`, in the walk's order, so
		/// two views share only where their closers' names resolve alike.
		let closedOnResolutions: [Int]
		/// The value `mock()` takes that the place's binding tries first (`BuiltPlaceRecord.wrapperValueTriedFirst`): a
		/// public mock's root tries it where it builds a promoted child, and another parent of that one node builds its own,
		/// so the two places are no view of one.
		let wrapperValueTriedFirst: String?
	}

	/// What a view's key holds of a declaration outside it. Nothing inside a view depends on which body declares a value it
	/// reads outside it, only on whether there is one, what kind it is and its type, so places whose reads resolve to
	/// declarations alike in those share a view, wherever the declarations are: each call of the view's function is
	/// checked where its parent makes it (`checkCall`), and each read the view's function takes from its callers is passed by
	/// each call (`computeOutcomes` reads every edge). A statement of the root's body stays itself, since a function can
	/// capture it. A view whose closers call a function declared outside it keeps the declarations themselves (`absolute`):
	/// the closer calls the function its own place's path declares, which a view standing for several paths could not tell.
	/// A member of a loop of builders whose own statements call only its siblings' functions, declared in the body that
	/// declares it, and whose siblings do the same, is keyed by kind: each of its places' calls is checked against the
	/// siblings of that place's own body (`checkCall`).
	enum KeyedDeclaration: Hashable {
		case absolute(PathValue)
		case none
		case root(index: Int)
		case outside(kind: Kind, type: String?)

		enum Kind: Hashable {
			case statement
			case forwarded
			case cycleParameter
		}
	}

	/// What tells apart two statements of enclosing bodies whose functions a view's closers call: the view key of the place
	/// the statement is, its outer view over every label the functions called read, keyed as the view's own.
	struct ClosedOnStatementKey: Hashable {
		/// The shape number of the statement's plan node (`shapeNumber(of:)`).
		let node: Int
		let isInSendableFamily: Bool
		let outerView: [String: KeyedDeclaration]
		let cycleArguments: [KeyedDeclaration]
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
	/// filled call's: only it gathers the labels a rename or a text place reads, where a call holds a lazy wrapper, so that
	/// an optional value they read is taken as the line took it (`computeParameterTypes()`).
	var gathersLabelsReadAsText = false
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

extension AliasPlaceRecord {
	/// Whether the type key knows every read the place makes: a rename's one read, or the reads its text lists.
	var listsItsReads: Bool {
		reads != nil || text.isEmpty || fulfillingProperty != nil
	}

	/// The reads the place's text lists, which a rename's read is not among.
	var listedReads: [PlaceRead] {
		reads ?? []
	}
}

extension TypeKeyLayout.Body {
	init(parent: Int, position: Int, record: BuiltPlaceRecord?, isInSendableFamily: Bool, domainLabels: Set<String>, outerView: [String: PathValue], forwardedLabels: Set<String>, cycleParameters: [Property]) {
		self.init(
			parent: parent,
			position: position,
			record: record,
			isInSendableFamily: isInSendableFamily,
			domainLabels: domainLabels,
			outerView: outerView,
			forwardedLabels: forwardedLabels,
			cycleParameters: cycleParameters,
			cycleParameterLabels: Set(cycleParameters.map(\.label)),
		)
	}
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

import Foundation

func zzTrace(_ s: @autoclosure () -> String) {
	if ProcessInfo.processInfo.environment["ZZ_TRACE"] != nil {
		FileHandle.standardError.write((s() + "\n").data(using: .utf8)!)
	}
}
