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

import SwiftSyntax

/// A syntax visitor that can read an entire file.
public final class FileVisitor: SyntaxVisitor {
	// MARK: Initialization

	/// - Parameters:
	///   - conditionalCompilationEvaluator: Decides which clauses of each `#if` block are scanned. Defaults to no active conditions, which scans platform-conditioned blocks and skips blocks guarded by bare conditions.
	///   - sourceLocationConverter: A converter for the tree being walked. When provided, each declaration records where it begins.
	///   - sourceFilePath: The path each instantiable the walk finds records as its `sourceFilePath`, or `nil` to record
	///     none. A scan names the file so as it walks it, rather than copying every instantiable afterwards to name it.
	public init(
		conditionalCompilationEvaluator: ConditionalCompilationEvaluator = ConditionalCompilationEvaluator(activeCompilationConditions: []),
		sourceLocationConverter: SourceLocationConverter? = nil,
		sourceFilePath: String? = nil,
	) {
		self.conditionalCompilationEvaluator = conditionalCompilationEvaluator
		self.sourceLocationConverter = sourceLocationConverter
		self.sourceFilePath = sourceFilePath
		super.init(viewMode: .sourceAccurate)
	}

	// MARK: SyntaxVisitor

	public override func visit(_ node: ProtocolDeclSyntax) -> SyntaxVisitorContinueKind {
		// A protocol declares no type SafeDI scans for, but its declaration proves its access, as any plain type's does.
		// Its body declares nothing SafeDI reads: a type nested in it counts as the protocol does (`TypeAccessProof`). The
		// type aliases and associated types it declares can have reserved names.
		recordPlainTypeDeclaration(
			typeDefined(named: node.name.text),
			access: node.modifiers.access(introducedBy: node.protocolKeyword, sourceLocationConverter: sourceLocationConverter),
			isInstantiable: false,
			importKind: node.protocolKeyword.text,
			refusesTypeAlias: InstantiableVisitor.refusesTypeAlias(of: node),
			inheritedTypes: InstantiableVisitor.typesInherited(by: node.inheritanceClause),
		)
		recordReservedTypeName(node.name, isInstantiable: false)
		if recordsReservedTypeNamesAtPosition {
			reservedTypeNameDeclarations += ReservedTypeNameDeclaration.declaredAmongMembers(of: node, sourceLocationConverter: sourceLocationConverter)
		}
		return .skipChildren
	}

	public override func visit(_: VariableDeclSyntax) -> SyntaxVisitorContinueKind {
		.skipChildren
	}

	public override func visit(_: InitializerDeclSyntax) -> SyntaxVisitorContinueKind {
		.skipChildren
	}

	public override func visit(_ node: ImportDeclSyntax) -> SyntaxVisitorContinueKind {
		let importStatement = node.asImportStatement
		imports.append(importStatement)
		if importOnlyBlockDepth == 0 {
			// An import outside every block that guards only imports is selected the same way for mock code.
			mockImports.append(importStatement)
			if case let .imports(importStatements) = importSegments.last {
				importSegments[importSegments.count - 1] = .imports(importStatements + [importStatement])
			} else {
				importSegments.append(.imports([importStatement]))
			}
		}
		return .skipChildren
	}

	public override func visit(_: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
		.skipChildren
	}

	public override func visit(_ node: TypeAliasDeclSyntax) -> SyntaxVisitorContinueKind {
		// A typealias declares no type SafeDI scans for, but its declaration proves its access, as any plain type's does:
		// Swift caps a typealias at its underlying type's access, so the level it spells is what other code can name.
		recordPlainTypeDeclaration(
			typeDefined(named: node.name.text),
			access: node.modifiers.access(introducedBy: node.typealiasKeyword, sourceLocationConverter: sourceLocationConverter),
			isInstantiable: false,
			aliasedType: node.initializer.value.typeDescription.withoutGenericArguments ?? .unknown(text: ""),
			importKind: node.typealiasKeyword.text,
			refusesTypeAlias: InstantiableVisitor.refusesTypeAlias(of: node),
		)
		recordReservedTypeName(node.name, isInstantiable: false)
		return .skipChildren
	}

	public override func visit(_ node: IfConfigDeclSyntax) -> SyntaxVisitorContinueKind {
		// The block's declarations in every clause, including those of nested blocks, which this visitor
		// reaches again only in the clauses it scans. A reserved name is reserved under every condition, so the walk of
		// the outermost block records the declarations of reserved names in every clause, of nested blocks too.
		let recordsReservedTypeNames = recordsReservedTypeNamesAtPosition
		enclosingBlocksNameConditionOnlyTheCompilerDecides.append(node.namesConditionOnlyTheCompilerDecides)
		let (content, blockOutputFileDeclarations, plainTypeNames, blockReservedTypeNameDeclarations) = node.safeDIContentAmongDeclarations(
			enclosedBy: parentType,
			enclosingTypeAccess: enclosingTypeAccess,
			inExtensionOf: enclosingExtendedType,
			enclosingExtensionAccess: enclosingExtensionAccess,
			sourceLocationConverter: sourceLocationConverter,
			recordsReservedTypeNames: recordsReservedTypeNames,
		)
		outputFileDeclarations.formUnion(blockOutputFileDeclarations)
		reservedTypeNameDeclarations += blockReservedTypeNameDeclarations
		// A plain type declaration is recorded from the clauses this visitor scans, which the conditions select as they
		// select a block guarding production declarations. A block that also guards mock-only declarations is selected as
		// if the mock condition were active, and its plain declarations are also recorded from the clauses a build where
		// that condition is inactive selects.
		let declaresPlainType = !plainTypeNames.isEmpty
		let scannable = conditionalCompilationEvaluator.scannableClauses(in: node, guarding: content == .none && declaresPlainType ? .production : content)
		activeIfConfigClauses.formUnion(scannable.clauses.map(\.id))
		if content == .mockOnly, declaresPlainType {
			recordPlainTypeDeclarationsWhereMockConditionIsInactive(in: node, declaring: plainTypeNames, besides: scannable.clauses)
		}
		if content == .none {
			// The conditions decide which plain declarations this visitor records, and the decisions matter, only when the
			// module keeps a declaration the block could hold, which it decides once every file is walked.
			if declaresPlainType, !scannable.consultedConditions.isEmpty {
				plainTypeDeclarationDecisions.append(plainTypeNames.guarded(by: scannable))
			}
		} else {
			record(scannable.decisions)
		}
		if importOnlyBlockDepth > 0 {
			// The enclosing block's source, which `importSegments` holds, contains this block too.
			importOnlyBlockDepth += 1
			importOnlyConsultedCompilationConditions.formUnion(scannable.consultedConditions)
		} else if content == .none, !node.hasError, node.containsImport {
			// This block decides nothing but which imports this visitor finds, and which plain declarations it records,
			// which ``ImportSegment/conditionalImports(source:)`` lets a caller decide again without the file for the
			// imports.
			importOnlyBlockDepth = 1
			importSegments.append(.conditionalImports(source: node.trimmedDescription))
			importOnlyConsultedCompilationConditions.formUnion(scannable.consultedConditions)
			// Generated mock code compiles only where the mock condition is active, so its imports are
			// selected as a block guarding mock-only declarations is. Blocks nested in the selected
			// clauses are selected the same way.
			let mockScannable = conditionalCompilationEvaluator.scannableClauses(in: node, guarding: .mockOnly)
			let mockClauseVisitor = FileVisitor(conditionalCompilationEvaluator: conditionalCompilationEvaluator)
			for elements in mockScannable.clauses.compactMap(\.elements) {
				mockClauseVisitor.walk(elements)
			}
			mockImports.append(contentsOf: mockClauseVisitor.mockImports)
			importOnlyConsultedCompilationConditions.formUnion(mockScannable.consultedConditions)
			importOnlyConsultedCompilationConditions.formUnion(mockClauseVisitor.importOnlyConsultedCompilationConditions)
		} else if content != .none || node.hasError {
			// A block guarding nothing SafeDI scans for still decides which syntax errors this visitor finds.
			consultedCompilationConditions.formUnion(scannable.consultedConditions)
		}
		return .visitChildren
	}

	public override func visitPost(_: IfConfigDeclSyntax) {
		enclosingBlocksNameConditionOnlyTheCompilerDecides.removeLast()
		if importOnlyBlockDepth > 0 {
			importOnlyBlockDepth -= 1
		}
	}

	public override func visit(_ node: IfConfigClauseSyntax) -> SyntaxVisitorContinueKind {
		if activeIfConfigClauses.contains(node.id) {
			return .visitChildren
		} else {
			if let recorded = recordsOfClausesWhereMockConditionIsInactive.removeValue(forKey: node.id) {
				// In source order, where the clause is.
				plainTypeDeclarations += recorded.plainTypeDeclarations
				plainTypeDeclarationDecisions += recorded.plainTypeDeclarationDecisions
			}
			return .skipChildren
		}
	}

	public override func visit(_ node: ClassDeclSyntax) -> SyntaxVisitorContinueKind {
		visitDecl(node)
	}

	public override func visitPost(_: ClassDeclSyntax) {
		exitType()
	}

	public override func visit(_ node: ActorDeclSyntax) -> SyntaxVisitorContinueKind {
		visitDecl(node)
	}

	public override func visitPost(_: ActorDeclSyntax) {
		exitType()
	}

	public override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind {
		visitDecl(node)
	}

	public override func visitPost(_: StructDeclSyntax) {
		exitType()
	}

	public override func visit(_ node: MacroExpansionExprSyntax) -> SyntaxVisitorContinueKind {
		if parentType == nil, node.macroName.text == SafeDIConfigurationVisitor.macroName {
			var configuration = SafeDIConfigurationVisitor.extractConfiguration(from: node)
			configuration.declarationLocation = sourceLocationConverter?.declarationLocation(for: node.positionAfterSkippingLeadingTrivia)
			configurations.append(configuration)
			outputFileDeclarations.record(configuration)
		}
		return .skipChildren
	}

	public override func visit(_ node: EnumDeclSyntax) -> SyntaxVisitorContinueKind {
		// Enums can't be instantiable because they can't have `let` properties.
		// However, they can have nested types within them that are instantiable.
		recordReservedTypeName(node.name, isInstantiable: node.attributes.instantiableMacro != nil)
		enterType(
			typeDefined(named: node.name.text),
			access: node.modifiers.access(introducedBy: node.enumKeyword, sourceLocationConverter: sourceLocationConverter),
			isInstantiable: node.attributes.instantiableMacro != nil,
			importKind: node.enumKeyword.text,
			refusesTypeAlias: InstantiableVisitor.refusesTypeAlias(of: node),
			inheritedTypes: InstantiableVisitor.typesInherited(by: node.inheritanceClause),
		)
		return .visitChildren
	}

	public override func visitPost(_: EnumDeclSyntax) {
		exitType()
	}

	public override func visit(_ node: ExtensionDeclSyntax) -> SyntaxVisitorContinueKind {
		let instantiableVisitor = InstantiableVisitor(
			declarationType: .extensionDecl,
			parentType: nil,
			conditionalCompilation: .evaluate(conditionalCompilationEvaluator),
			sourceLocationConverter: sourceLocationConverter,
		)
		instantiableVisitor.walk(node)
		appendInstantiables(of: instantiableVisitor)
		record(instantiableVisitor.conditionalCompilationDecisions)
		consultedCompilationConditions.formUnion(instantiableVisitor.consultedCompilationConditions)
		// Recorded from the attribute, whether or not an `instantiate()` method the members' `#if` blocks
		// may skip produced an instantiable. SafeDI never treats an extension as a root, nor generates its
		// dependency tree.
		if node.attributes.instantiableMacro != nil {
			outputFileDeclarations.recordInstantiable(
				named: node.extendedType.typeDescription.asSource,
				inExtensionOf: node.extendedType.typeDescription,
				isRoot: false,
				generatesDependencyTree: false,
				generatesMock: instantiableVisitor.generateMock.generatesMock,
			)
		}

		let inheritedTypes = InstantiableVisitor.typesInherited(by: node.inheritanceClause)
		if !inheritedTypes.isEmpty {
			typesInheritedInExtensions[node.extendedType.typeDescription, default: []] += inheritedTypes
		}

		// Extensions are always top-level.
		parentType = node.extendedType.typeDescription
		enclosingExtendedType = node.extendedType.typeDescription
		enclosingExtensionAccess = node.modifiers.access(introducedBy: node.extensionKeyword, sourceLocationConverter: sourceLocationConverter)
		isInsideDeclarationTheMacroReads = node.attributes.instantiableMacro != nil

		// Continue to find child types.
		return .visitChildren
	}

	public override func visitPost(_: ExtensionDeclSyntax) {
		// Extensions are always top-level.
		parentType = nil
		enclosingExtendedType = nil
		enclosingExtensionAccess = nil
		isInsideDeclarationTheMacroReads = false
	}

	public override func visitPost(_: SourceFileSyntax) {
		// An extension can stand before the declaration of its type, so what each says is put together at the end.
		for index in instantiables.indices where instantiables[index].instantiableTypes.count > 1 {
			let type = instantiables[index].concreteInstantiable
			instantiables[index].inheritedTypes = typesInheritedByInstantiables[type, default: []] + typesInheritedInExtensions[type, default: []]
		}
		guard !typesInheritedInExtensions.isEmpty else { return }
		for index in plainTypeDeclarations.indices {
			plainTypeDeclarations[index].inheritedTypes += typesInheritedInExtensions[plainTypeDeclarations[index].typeDescription, default: []]
		}
	}

	// SwiftSyntax 602 and prior could not recover from certain parse errors, causing the remainder
	// of a file to be unparseable. This led to SafeDI emitting bogus "missing type" errors before
	// the compiler had a chance to surface the real build error. Detecting unexpected nodes and
	// bailing out avoids this class of false-positive diagnostics.
	public override func visit(_: UnexpectedNodesSyntax) -> SyntaxVisitorContinueKind {
		encounteredUnexpectedNodesSyntax = true
		return .skipChildren
	}

	// MARK: Public

	/// The imports generated dependency-tree code needs: those in the clauses the evaluator selects.
	public private(set) var imports = [ImportStatement]()
	/// The imports generated mock code needs. Generated mock code compiles only where the evaluator's
	/// mock condition is active, so each `#if` block that guards only imports is evaluated as if that
	/// condition were active, as a block that guards mock-only declarations is.
	public private(set) var mockImports = [ImportStatement]()
	public private(set) var instantiables = [Instantiable]()
	public private(set) var configurations = [SafeDIConfiguration]()
	public private(set) var encounteredUnexpectedNodesSyntax = false
	/// How each `#if` condition that guards SafeDI declarations was evaluated, in source order.
	public private(set) var conditionalCompilationDecisions = [ConditionalCompilationDecision]()
	/// How the conditions of each `#if` block that guards nothing else SafeDI reads but declares a plain type in some
	/// clause were evaluated, with the conditions the selection consulted and the types the block declares, in source
	/// order. Which of them decide what the module reads, and which decisions generated code asserts, depends on which
	/// declarations the module keeps, which the module decides.
	public private(set) var plainTypeDeclarationDecisions = [GuardedPlainTypeNames]()
	/// Every bare condition whose value decided what this visitor found, except imports in `#if` blocks
	/// that guard nothing else this visitor reports, and plain type declarations in `#if` blocks that guard nothing else
	/// SafeDI reads, whose blocks' conditions `plainTypeDeclarationDecisions` holds. Walking the same file with any
	/// evaluator that gives each of these conditions the same value finds the same declarations, configurations, syntax
	/// errors, and decisions, the imports `importSegments` describe, and the plain type declarations outside such blocks
	/// and in each such block whose conditions are given the same value.
	public private(set) var consultedCompilationConditions = Set<String>()
	/// The file's imports in source order, with each `#if` block that guards nothing but imports and
	/// other code SafeDI ignores kept as source, so its imports can be found again with another evaluator.
	public private(set) var importSegments = [ImportSegment]()
	/// Every bare condition whose value decided which imports the `#if` blocks in `importSegments` hold,
	/// in `imports` or in `mockImports`.
	public private(set) var importOnlyConsultedCompilationConditions = Set<String>()
	/// The declarations that decide which files SafeDI generates, found in every clause of every `#if`
	/// block. They depend on no condition, so walking the file with any evaluator finds the same.
	public private(set) var outputFileDeclarations = OutputFileDeclarations()
	/// The declarations of the types whose names begin with one of `ReservedName.reservedTypeNamePrefixes` that the
	/// `@Instantiable` macro does not see – neither `@Instantiable` themselves nor inside an `@Instantiable` type or
	/// extension, at any depth – in every clause of every `#if` block, in source order. A reserved name is reserved under
	/// every condition, so walking the file with any evaluator finds the same.
	public private(set) var reservedTypeNameDeclarations = [ReservedTypeNameDeclaration]()
	/// Every `struct`, `class`, `actor`, `enum`, `protocol`, and `typealias` declaration that is not `@Instantiable`, outside
	/// every `#if` block or in a clause this visitor scans, directly inside an extension or not, in source order. The
	/// conditions of each block that declares one in any clause are among `consultedCompilationConditions`, or, for a
	/// block that guards nothing else SafeDI reads, among its entry of `plainTypeDeclarationDecisions`.
	public private(set) var plainTypeDeclarations = [PlainTypeDeclaration]()

	/// A run of a file's imports.
	public enum ImportSegment: Codable, Hashable, Sendable {
		/// Imports outside any `#if` block that guards only imports.
		case imports([ImportStatement])
		/// An `#if` block that guards only imports and code SafeDI ignores.
		case conditionalImports(source: String)
	}

	// MARK: Private

	private var parentType: TypeDescription?
	/// The access of each type declaration enclosing the walk's position, outermost first.
	private var enclosingTypeAccess = [AccessDeclaration]()
	/// The access of the extension enclosing the walk's position, if one does.
	private var enclosingExtensionAccess: AccessDeclaration?
	/// The type the extension enclosing the walk's position extends, if one does.
	private var enclosingExtendedType: TypeDescription?
	/// For each `#if` block that encloses the walk's position, outermost first, whether a clause's condition names
	/// something only the compiler decides (`IfConfigDeclSyntax.namesConditionOnlyTheCompilerDecides`).
	private var enclosingBlocksNameConditionOnlyTheCompilerDecides = [Bool]()
	/// Whether the walk's position is inside a declaration the `@Instantiable` macro reads: an `@Instantiable` type or
	/// extension, at any depth.
	private var isInsideDeclarationTheMacroReads = false
	/// `isInsideDeclarationTheMacroReads` outside each type declaration enclosing the walk's position, outermost first.
	private var outerIsInsideDeclarationTheMacroReads = [Bool]()
	/// Whether a declaration at the walk's position of a type whose name begins with a reserved prefix is recorded here:
	/// outside every `#if` block, whose outermost block's walk records those of every clause, and outside every
	/// declaration the `@Instantiable` macro reads.
	private var recordsReservedTypeNamesAtPosition: Bool {
		enclosingBlocksNameConditionOnlyTheCompilerDecides.isEmpty && !isInsideDeclarationTheMacroReads
	}

	private let conditionalCompilationEvaluator: ConditionalCompilationEvaluator
	private let sourceLocationConverter: SourceLocationConverter?
	/// The path each instantiable the walk finds records as its `sourceFilePath`, when one is given.
	private let sourceFilePath: String?
	/// The `#if` clauses the evaluator selected for scanning.
	private var activeIfConfigClauses = Set<SyntaxIdentifier>()
	/// How many `#if` blocks deep the walk is inside a block that `importSegments` holds as source.
	private var importOnlyBlockDepth = 0
	/// The plain type declarations, and the decisions about the blocks that hold them, of each clause of a block guarding
	/// mock-only declarations that only a build where the mock condition is inactive selects, recorded where the walk
	/// passes the clause (`recordPlainTypeDeclarationsWhereMockConditionIsInactive`).
	private var recordsOfClausesWhereMockConditionIsInactive = [SyntaxIdentifier: (plainTypeDeclarations: [PlainTypeDeclaration], plainTypeDeclarationDecisions: [GuardedPlainTypeNames])]()

	/// What the declaration of each `@Instantiable` type that is no extension says the type inherits from or conforms to.
	private var typesInheritedByInstantiables = [TypeDescription: [TypeDescription]]()
	/// What the file's extensions of each type say the type conforms to.
	private var typesInheritedInExtensions = [TypeDescription: [TypeDescription]]()

	/// Records the instantiables `instantiableVisitor` found at the walk's position, each marked with whether a block
	/// whose condition only the compiler decides encloses it.
	private func appendInstantiables(of instantiableVisitor: InstantiableVisitor) {
		let isInsideCompilerDecidedBlock = enclosingBlocksNameConditionOnlyTheCompilerDecides.contains(true)
		let firstIndex = instantiables.endIndex
		instantiables.append(contentsOf: instantiableVisitor.instantiables)
		for index in firstIndex..<instantiables.endIndex {
			instantiables[index].isInsideCompilerDecidedBlock = isInsideCompilerDecidedBlock
			if let sourceFilePath {
				instantiables[index].sourceFilePath = sourceFilePath
			}
		}
	}

	private func visitDecl(_ node: some ConcreteDeclSyntaxProtocol) -> SyntaxVisitorContinueKind {
		let instantiableVisitor = InstantiableVisitor(
			declarationType: .concreteDecl,
			parentType: parentType,
			enclosingTypeAccess: enclosingTypeAccess,
			enclosingExtensionAccess: enclosingExtensionAccess,
			conditionalCompilation: .evaluate(conditionalCompilationEvaluator),
			sourceLocationConverter: sourceLocationConverter,
		)
		instantiableVisitor.walk(node)
		appendInstantiables(of: instantiableVisitor)
		record(instantiableVisitor.conditionalCompilationDecisions)
		consultedCompilationConditions.formUnion(instantiableVisitor.consultedCompilationConditions)
		// Finding the attribute compares the name of each, so it is found once.
		let isInstantiable = node.attributes.instantiableMacro != nil
		recordReservedTypeName(node.name, isInstantiable: isInstantiable)
		let definedType = typeDefined(named: node.name.text)
		if isInstantiable {
			outputFileDeclarations.recordInstantiable(
				named: definedType.asSource,
				inExtensionOf: enclosingExtendedType,
				isRoot: instantiableVisitor.isRoot,
				generatesDependencyTree: instantiableVisitor.generatesDependencyTree,
				generatesMock: instantiableVisitor.generateMock.generatesMock,
			)
		}

		let inheritedTypes = InstantiableVisitor.typesInherited(by: node.inheritanceClause)
		if isInstantiable, !inheritedTypes.isEmpty {
			typesInheritedByInstantiables[definedType, default: []] += inheritedTypes
		}

		// Keep track of how nested we are.
		enterType(
			definedType,
			access: node.modifiers.access(introducedBy: node.keyword, sourceLocationConverter: sourceLocationConverter),
			isInstantiable: isInstantiable,
			importKind: node.keyword.tokenKind == .keyword(.actor) ? TokenSyntax.keyword(.class).text : node.keyword.text,
			refusesTypeAlias: InstantiableVisitor.refusesTypeAlias(of: node),
			inheritedTypes: inheritedTypes,
		)

		// Continue to find child types.
		return .visitChildren
	}

	/// Makes `type`, which a type definition with `access` defines, the type whose members the walk visits, and
	/// records it among `plainTypeDeclarations` when it is not `@Instantiable`.
	private func enterType(_ type: TypeDescription, access: AccessDeclaration, isInstantiable: Bool, importKind: String, refusesTypeAlias: Bool, inheritedTypes: [TypeDescription]) {
		recordPlainTypeDeclaration(type, access: access, isInstantiable: isInstantiable, importKind: importKind, refusesTypeAlias: refusesTypeAlias, inheritedTypes: inheritedTypes)
		parentType = type
		enclosingTypeAccess.append(access)
		outerIsInsideDeclarationTheMacroReads.append(isInsideDeclarationTheMacroReads)
		isInsideDeclarationTheMacroReads = isInsideDeclarationTheMacroReads || isInstantiable
	}

	/// Records `type`, which a declaration with `access` declares, among `plainTypeDeclarations` when it is not
	/// `@Instantiable`.
	private func recordPlainTypeDeclaration(_ type: TypeDescription, access: AccessDeclaration, isInstantiable: Bool, aliasedType: TypeDescription? = nil, importKind: String, refusesTypeAlias: Bool, inheritedTypes: [TypeDescription] = []) {
		if !isInstantiable {
			plainTypeDeclarations.append(PlainTypeDeclaration(
				typeDescription: type,
				access: access,
				enclosingTypeAccess: enclosingTypeAccess,
				enclosingExtensionAccess: enclosingExtensionAccess,
				aliasedType: aliasedType,
				importKind: importKind,
				refusesTypeAlias: refusesTypeAlias,
				inheritedTypes: inheritedTypes,
			))
		}
	}

	/// Reads the mock condition as a platform condition for the plain type declarations of `node`, a block guarding
	/// mock-only declarations, whose clauses `selectedClauses` are selected as if that condition were active: the
	/// declarations of each clause a build where the condition is inactive selects instead, and of the blocks nested in
	/// it, are recorded too, so a type counts as the narrowest level either selection declares it at. Production code
	/// that names such a type – a seam's generated initializer – compiles where the condition is inactive, and its
	/// signature must not depend on which. No decision about the mock condition is reported: SafeDI reads both
	/// selections, as it reads every clause a platform condition could select. The decisions of the selection where it is
	/// inactive, about the other conditions, are kept with `plainTypeNames`, the types the block declares, as a block's
	/// that guards nothing else SafeDI reads are, and so are those of the blocks nested in the clauses it selects, where
	/// the walk passes each clause. Nothing else those clauses declare is recorded: their SafeDI content is mock-only, and
	/// generated mocks compile only where the condition is active.
	private func recordPlainTypeDeclarationsWhereMockConditionIsInactive(in node: IfConfigDeclSyntax, declaring plainTypeNames: PlainTypeNamesInAnyClause, besides selectedClauses: [IfConfigClauseSyntax]) {
		guard conditionalCompilationEvaluator.mockConditionalCompilation != nil else { return }
		let evaluator = conditionalCompilationEvaluator.whereMockConditionIsInactive
		let scannable = evaluator.scannableClauses(in: node, guarding: .production)
		if !scannable.consultedConditions.isEmpty {
			plainTypeDeclarationDecisions.append(plainTypeNames.guarded(by: scannable))
		}
		let selectedClauseIDs = Set(selectedClauses.map(\.id))
		let clauseVisitor = FileVisitor(conditionalCompilationEvaluator: evaluator, sourceLocationConverter: sourceLocationConverter)
		clauseVisitor.parentType = parentType
		clauseVisitor.enclosingTypeAccess = enclosingTypeAccess
		clauseVisitor.enclosingExtensionAccess = enclosingExtensionAccess
		clauseVisitor.enclosingExtendedType = enclosingExtendedType
		for clause in scannable.clauses where !selectedClauseIDs.contains(clause.id) {
			let recordedDeclarationCount = clauseVisitor.plainTypeDeclarations.count
			let recordedDecisionCount = clauseVisitor.plainTypeDeclarationDecisions.count
			if let elements = clause.elements {
				clauseVisitor.walk(elements)
			}
			recordsOfClausesWhereMockConditionIsInactive[clause.id] = (
				Array(clauseVisitor.plainTypeDeclarations[recordedDeclarationCount...]),
				Array(clauseVisitor.plainTypeDeclarationDecisions[recordedDecisionCount...]),
			)
		}
		consultedCompilationConditions.formUnion(clauseVisitor.consultedCompilationConditions)
	}

	/// The type a type definition named `name` defines among the members of `parentType`.
	private func typeDefined(named name: String) -> TypeDescription {
		if let parentType {
			.nested(name: name, parentType: parentType)
		} else {
			.simple(name: name)
		}
	}

	private func exitType() {
		parentType = parentType?.popNested
		enclosingTypeAccess.removeLast()
		isInsideDeclarationTheMacroReads = outerIsInsideDeclarationTheMacroReads.removeLast()
	}

	/// Records the declaration of the type `name` names, unless it is `@Instantiable`, when its name begins with a reserved
	/// prefix and the declaration is recorded here (`recordsReservedTypeNamesAtPosition`).
	private func recordReservedTypeName(_ name: TokenSyntax, isInstantiable: Bool) {
		guard recordsReservedTypeNamesAtPosition,
		      !isInstantiable,
		      let declaration = ReservedTypeNameDeclaration.declaredBy(name, sourceLocationConverter: sourceLocationConverter)
		else { return }
		reservedTypeNameDeclarations.append(declaration)
	}

	/// Records each decision once, even when both this visitor and an `InstantiableVisitor` walk the block.
	private func record(_ decisions: [ConditionalCompilationDecision]) {
		for decision in decisions where !conditionalCompilationDecisions.contains(decision) {
			conditionalCompilationDecisions.append(decision)
		}
	}
}

extension IfConfigDeclSyntax {
	/// Whether any clause holds an import, which `FileVisitor` reports even when nothing SafeDI scans for is inside.
	fileprivate var containsImport: Bool {
		tokens(viewMode: .sourceAccurate).contains { $0.tokenKind == .keyword(.import) }
	}
}
