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

public actor DependencyTreeGenerator {
	// MARK: Initialization

	/// - Parameters:
	///   - importStatements: The imports generated dependency-tree code needs.
	///   - mockImportStatements: The imports generated mock code needs.
	///   - compilesGeneratedMocks: Whether the build compiles the generated mocks
	///     (`ConditionalCompilationEvaluator.compilesGeneratedMocks`). A call of a hand-written mock, a calling mock's fill
	///     of a place it cannot fill, and a calling mock's fill that a called public mock hands only an optional wrapper of
	///     a value the fill requires, that a build compiles no generated mock in are never compiled, so each is checked
	///     only where they are compiled.
	///   - emittingModule: The module the generated code compiles in, which decides what access each declaration the
	///     generated code constructs needs, or `nil` to check no access, as `SafeDITool query` does.
	///   - seams: The seams among the declarations – the types declared with `generateDependencyTree: true` – whose
	///     generated initializers this module generates or calls. Validation inlines every seam's tree; generation
	///     builds each generated seam's tree in its own initializer and calls the initializer wherever a tree
	///     reaches the seam.
	///   - plainTypeDeclarations: The declarations of types that are not `@Instantiable` in the modules whose
	///     declarations SafeDITool read, each with the module that declares it, among which the declaration of a type
	///     an extension extends bounds the types declared in or by that extension.
	///   - writtenImportAccessLevels: The access levels the files SafeDI read spell on their imports, the module's own
	///     apart from its dependencies', which decide the level each generated import spells.
	///   - unreadImports: What the run knows of the modules a file imports that it read nothing of, or `nil` when it
	///     cannot tell which modules it could have read.
	///   - readOwnFiles: Reads what the module's own files say that decides an import added for a fulfiller, or `nil` when
	///     the run cannot read them. Called at most once, the first time a generated file would gain such an import apart
	///     from a type of the module that shadows the fulfiller, which only what this reads can find.
	///   - viewInstantiablesByModuleName: The declarations the module infos this run was given carry of modules whose
	///     module info it was not given, by module, which a seam or public mock of another module is computed from. They
	///     never fulfill a type of this module's trees: they attribute the types generated code names to the modules that
	///     declare them, and tell an error whether listing a module would fill a builder.
	///   - viewPlainTypeDeclarations: The plain type declarations of those modules, which attribute types too.
	///   - viewDeclaringModules: The module each type those declarations fulfill is declared in, with the module this
	///     module reaches it through, which an error about a type no declaration this module reads fulfills names.
	///   - unfulfilledReceiveLocations: Where each received dependency and alias is declared that the trees are built
	///     around although nothing provides it: `validatePropertiesAreFulfillable` reports no such dependency as
	///     unfulfillable. Only `query graph` passes any, to read what the other receives of a graph mid-edit are handed
	///     (`receivedValueSupplies()`); `generate` passes none, and reports every one.
	///   - ownsRoots: Whether the declarations' `isRoot` types are roots of this generator's trees. A generator made to work
	///     out only what another module's library types ask for has none.
	///   - adviceTrial: What a generator that only tries an error’s advice does with places left `nil`
	///     (`namingPlacesLeftNilByAdvice(of:)`), and `nil` for any other, which generates code.
	///   - storedSeamSignaturesByModuleName: The signatures of modules whose library types this one’s trees can call, which
	///     are read rather than computed. Only that trial has any beside what `seams` holds.
	///   - namesHiddenByCaller: The names hidden by the module whose code calls what this generator computes of another
	///     module, which it marks rather than those its own module hides.
	///   - spellsNamesAsDeclared: Whether every type is spelled as its declaration spells it, also where the module’s own
	///     type of the name hides it. A run that throws does so, since the advice of an error is to be written as declared.
	public init(
		importStatements: [ImportStatement],
		mockImportStatements: [ImportStatement],
		typeDescriptionToFulfillingInstantiableMap: [TypeDescription: Instantiable],
		compilesGeneratedMocks: Bool,
		emittingModule: EmittingModule? = nil,
		seams: SeamResolution = .none,
		plainTypeDeclarations: [PlainTypeDeclaration] = [],
		writtenImportAccessLevels: GeneratedImportAccess.WrittenLevels = .none,
		unreadImports: UnreadImports? = nil,
		readOwnFiles: (@Sendable () async -> FulfillerImports.OwnFiles)? = nil,
		viewInstantiablesByModuleName: [String: [Instantiable]] = [:],
		viewPlainTypeDeclarations: [PlainTypeDeclaration] = [],
		viewDeclaringModules: [TypeDescription: ViewDeclaringModule] = [:],
		unfulfilledReceiveLocations: Set<Dependency.DeclarationLocation> = [],
		ownsRoots: Bool = true,
		adviceTrial: AdviceTrial? = nil,
		storedSeamSignaturesByModuleName: [String: [StoredSeamSignature]] = [:],
		namesHiddenByCaller: NamesHiddenByModule? = nil,
		spellsNamesAsDeclared: Bool = false,
	) {
		self.ownsRoots = ownsRoots
		self.adviceTrial = adviceTrial
		self.storedSeamSignaturesByModuleName = storedSeamSignaturesByModuleName
		self.unreadImports = unreadImports
		self.unfulfilledReceiveLocations = unfulfilledReceiveLocations
		self.viewInstantiablesByModuleName = viewInstantiablesByModuleName
		self.viewDeclaringModules = viewDeclaringModules
		let viewInstantiables = Array(viewInstantiablesByModuleName.values.joined())
		self.importStatements = importStatements
		self.mockImportStatements = mockImportStatements
		let importAccessSpellingOwnLevels: @Sendable ([String: Set<AccessLevel>]) -> GeneratedImportAccess = { ownLevelsByModuleName in
			GeneratedImportAccess(
				writtenLevels: writtenImportAccessLevels.addingOwnLevels(ownLevelsByModuleName),
				instantiables: Array(typeDescriptionToFulfillingInstantiableMap.values) + viewInstantiables,
				plainTypeDeclarations: plainTypeDeclarations + viewPlainTypeDeclarations,
				emittingModuleName: emittingModule?.identity.moduleName,
				isOwnFile: emittingModule?.isOwnFile,
			)
		}
		self.importAccessSpellingOwnLevels = importAccessSpellingOwnLevels
		importAccess = importAccessSpellingOwnLevels([:])
		self.readOwnFiles = readOwnFiles
		self.compilesGeneratedMocks = compilesGeneratedMocks
		self.emittingModule = emittingModule
		self.seams = seams
		self.plainTypeDeclarations = plainTypeDeclarations
		// A module the run reads only through a view is one this module does not depend on directly, so a bare name in its
		// generated code can mean that module's type only where the type's access reaches it: a type it cannot name hides
		// nothing there. Only a run that names its module reads views, so an unnamed run keeps every view declaration.
		let viewTypeDeclarationsTheEmitterCanName = emittingModule.map { emittingModule in
			let canName = { (level: AccessLevel, moduleName: String?, packageName: String?) in
				level.satisfies(AccessLevel.required(toConstructFrom: emittingModule.identity, declaredIn: ModuleIdentity(moduleName: moduleName, packageName: packageName), isOwnFile: false))
			}
			return (
				instantiables: viewInstantiables.filter { canName(.effective(ofTypeDeclaredBy: $0), $0.moduleName, $0.packageName) },
				plainTypeDeclarations: viewPlainTypeDeclarations.filter { canName($0.levelBeforeExtendedTypeCap, $0.moduleName, $0.packageName) },
			)
		} ?? (instantiables: viewInstantiables, plainTypeDeclarations: viewPlainTypeDeclarations)
		let dependencyModuleNames: (@Sendable (_ moduleName: String) -> Set<String>)? = if let modulesRead = emittingModule?.modulesReadByRunOfModule {
			{ moduleName in modulesRead(moduleName).moduleNames }
		} else {
			nil
		}
		let declaredTypeNames = Self.namesOfTypesDeclaredAtFileScope(
			instantiables: Array(typeDescriptionToFulfillingInstantiableMap.values) + viewTypeDeclarationsTheEmitterCanName.instantiables,
			plainTypeDeclarations: plainTypeDeclarations + viewTypeDeclarationsTheEmitterCanName.plainTypeDeclarations,
			emittingModuleName: emittingModule?.identity.moduleName,
			dependencyModuleNames: dependencyModuleNames,
			importStatementsOfModule: emittingModule?.importStatementsOfModule,
		)
		self.declaredTypeNames = declaredTypeNames
		var hiddenNames: NamesHiddenByModule? = if spellsNamesAsDeclared {
			nil
		} else {
			namesHiddenByCaller ?? emittingModule?.identity.moduleName.flatMap { moduleName in
				NamesHiddenByModule(moduleName: moduleName, declaredTypeNames: declaredTypeNames, instantiables: typeDescriptionToFulfillingInstantiableMap.values)
			}
		}
		var typeDescriptionToFulfillingInstantiableMap = typeDescriptionToFulfillingInstantiableMap
		let declarationsInInterningOrder = Self.declarationsInInterningOrder(of: &typeDescriptionToFulfillingInstantiableMap, marking: &hiddenNames)
		self.hiddenNames = hiddenNames
		self.typeDescriptionToFulfillingInstantiableMap = typeDescriptionToFulfillingInstantiableMap
		// What the declarations spell is interned first, in the order of their keys, which no arrival order decides. The
		// order assigns the IDs, which only an `==` reads, never output: the tests intern in other orders to show it.
		internerSpace = ConstructionInternerSpace(declarationsOf: declarationsInInterningOrder)
		extendedTypeDeclarations = ExtendedTypeDeclarations(
			instantiables: typeDescriptionToFulfillingInstantiableMap,
			plainTypeDeclarations: plainTypeDeclarations,
		)
	}

	// MARK: Public

	/// What a run of `generate` knows of the modules a file imports that it read nothing of. A type no declaration the run
	/// read fulfills may be declared in such a module, which the build did not give the run, so the error at a file that
	/// instantiates the type says how the run's integration reads one more module. The error names none of the file's
	/// modules: a file imports the SDK's and the toolchain's modules too, which SafeDI cannot tell from the user's.
	public struct UnreadImports: Sendable {
		/// How the run learns of the modules it reads, which decides how to give it one more.
		public enum Integration: Hashable, Sendable {
			/// The run reads the module info of the modules the build system lists: Bazel's, Tuist's, a custom build's.
			case moduleInfo
			/// The run reads the files of the targets in the SwiftPM plugin's target graph.
			case targetGraph
		}

		/// - Parameter importsModuleNotRead: Whether the file at a path, as the run names the file, imports a module the run
		///   read nothing of, or `nil` when the run does not know what the file imports. Called only on the path of an error.
		public init(integration: Integration, importsModuleNotRead: @escaping @Sendable (_ filePath: String) -> Bool?) {
			self.integration = integration
			self.importsModuleNotRead = importsModuleNotRead
		}

		public let integration: Integration
		public let importsModuleNotRead: @Sendable (_ filePath: String) -> Bool?
	}

	/// A module whose declarations a module info's view carries, which this module depends on through another module but
	/// does not list, so none of its declarations fulfills a type of this module's trees.
	public struct ViewDeclaringModule: Hashable, Sendable {
		public init(moduleName: String, throughModuleName: String) {
			self.moduleName = moduleName
			self.throughModuleName = throughModuleName
		}

		/// The module that declares the type.
		public let moduleName: String
		/// The module this module lists whose module info carries that module's declarations.
		public let throughModuleName: String
	}

	/// The module the generated code compiles in, which decides what access each declaration the generated code
	/// constructs needs.
	public struct EmittingModule: Sendable {
		/// - Parameters:
		///   - identity: The module, as far as SafeDITool knows it.
		///   - isOwnFile: Whether a file a declaration records is one of the module's own files, which the module
		///     compiles: a construction of a declaration in such a file needs `internal` access only.
		///   - isReadableFile: Whether a file a declaration records can be read at the path it records, so that an
		///     error can be reported at the declaration with a fix-it that edits it.
		///   - additionalMocksToGenerateLocation: Where the `#SafeDIConfiguration` that lists the module's
		///     `additionalMocksToGenerate` is declared, at which an error about a construction in a listed type's
		///     generated mock is reported when the declaration that must change cannot be read.
		///   - modulesReadByRunOfModule: The modules whose declarations the run of `generate` for the named module
		///     reads, itself included, from which it would build the tree of a seam it declares: a seam candidate's
		///     module keeps a construction out of this module only when it reads the declaration of every type on the
		///     path from the candidate to it (`SeamCandidateOnPaths`); and whether SafeDI knows the module can import no
		///     other, which lets a proof drop a declaration of a module the mentioning module does not read
		///     (`TypeAccessProof.ModuleReach`). `nil` when SafeDI is not told, as `query needs` is not: no candidate's
		///     module then reads another, and every mention reads every module.
		///   - importStatementsOfModule: The imports of the named module’s files that hold what SafeDI reads, or `nil` where
		///     `modulesReadByRunOfModule` names every module that a module can import.
		public init(
			identity: ModuleIdentity,
			isOwnFile: @escaping @Sendable (String) -> Bool,
			isReadableFile: @escaping @Sendable (String) -> Bool,
			additionalMocksToGenerateLocation: Dependency.DeclarationLocation?,
			modulesReadByRunOfModule: (@Sendable (_ moduleName: String) -> TypeAccessProof.ModuleReach.ModulesRead)?,
			importStatementsOfModule: (@Sendable (_ moduleName: String) -> [ImportStatement])? = nil,
		) {
			self.identity = identity
			self.isOwnFile = isOwnFile
			self.isReadableFile = isReadableFile
			self.additionalMocksToGenerateLocation = additionalMocksToGenerateLocation
			self.modulesReadByRunOfModule = modulesReadByRunOfModule
			self.importStatementsOfModule = importStatementsOfModule
		}

		let identity: ModuleIdentity
		let isOwnFile: @Sendable (String) -> Bool
		let isReadableFile: @Sendable (String) -> Bool
		let additionalMocksToGenerateLocation: Dependency.DeclarationLocation?
		let modulesReadByRunOfModule: (@Sendable (_ moduleName: String) -> TypeAccessProof.ModuleReach.ModulesRead)?
		let importStatementsOfModule: (@Sendable (_ moduleName: String) -> [ImportStatement])?
	}

	public struct GeneratedRoot: Sendable {
		public let typeDescription: TypeDescription
		public let sourceFilePath: String?
		/// The generated extension code for this root, without the file header.
		public let code: String
		/// The types `code` builds that the properties it builds them for do not name, whose modules the header can need.
		public let fulfillers: Set<FulfillerImports.Fulfiller>
		/// The functions `code` calls that the module declares once at file scope, for every root that needs one, sorted by
		/// name: the first file that holds a root that needs it declares it.
		public var functionsDeclaredOncePerModule = [FunctionDeclaredOncePerModule]()
	}

	public struct MockGenerationResult: Sendable {
		public let generatedRoots: [GeneratedRoot]
		public let mockConfigurationCode: String?
		/// The types whose configurations `mockConfigurationCode` declares that the properties they are built for do not
		/// name, whose modules the header can need.
		public let mockConfigurationFulfillers: Set<FulfillerImports.Fulfiller>
		/// The plan of each public mock the module's own files declare, sorted by type, as a module that calls the mock
		/// reads it, which the module's module info carries (`SeamResolution.ForeignPublicMock.storedPlans`); empty unless
		/// the request stores them (`MockRequest.storesPublicMockPlans`).
		public let storedPublicMockPlans: [StoredPublicMockPlan]
	}

	/// The code a generated file holds, which decides what its header imports.
	public enum GeneratedFileContent: Sendable {
		/// Dependency-tree code. Each case holds its code as a function, which the header calls only where the file's
		/// imports spell levels, since a module's whole output can be tens of megabytes to join.
		case dependencyTree(code: @Sendable () -> String)
		/// Mock code, as each generated mock file and the shared mock configuration file hold, which only builds in
		/// which `mockConditionalCompilation` is active compile, or every build when it is `nil`.
		case mock(code: @Sendable () -> String, mockConditionalCompilation: String?)
		/// Both dependency-tree code and mock code, as one file that holds a module's whole output does.
		case dependencyTreeAndMock(dependencyTreeCode: @Sendable () -> String, mockCode: @Sendable () -> String, mockConditionalCompilation: String?)
	}

	/// A generated file whose header `fileHeaders(for:)` makes: its code, and the types the trees it holds build that the
	/// properties they are built for do not name.
	public struct GeneratedFile: Sendable {
		public init(content: GeneratedFileContent, fulfillers: Set<FulfillerImports.Fulfiller>) {
			self.content = content
			self.fulfillers = fulfillers
		}

		public let content: GeneratedFileContent
		public let fulfillers: Set<FulfillerImports.Fulfiller>
	}

	/// The file header to prepend to each of `files`, in their order: the imports its content needs, each spelling the
	/// access level the file's declarations need where they compile (`GeneratedImportAccess`). Every file of a run is
	/// asked for in one call, so that what the module's own files say is read at most once, by the first file that would
	/// gain an import for a fulfiller, and kept for the others in a local of this call.
	public func fileHeaders(for files: [GeneratedFile]) async -> [String] {
		var ownFilesRead: OwnFilesRead?
		var headers = [String]()
		for file in files {
			let imports = switch file.content {
			case let .dependencyTree(code):
				await imports(importStatements, building: file.fulfillers, forUnconditionalCode: code, mockCode: nil, ownFilesRead: &ownFilesRead)
			case let .mock(code, mockConditionalCompilation):
				if let mockConditionalCompilation {
					await imports(mockImportStatements, building: file.fulfillers, forUnconditionalCode: { "" }, mockCode: (code, mockConditionalCompilation), ownFilesRead: &ownFilesRead)
				} else {
					await imports(mockImportStatements, building: file.fulfillers, forUnconditionalCode: code, mockCode: nil, ownFilesRead: &ownFilesRead)
				}
			case let .dependencyTreeAndMock(dependencyTreeCode, mockCode, mockConditionalCompilation):
				if let mockConditionalCompilation {
					await imports(importStatements + mockImportStatements, building: file.fulfillers, forUnconditionalCode: dependencyTreeCode, mockCode: (mockCode, mockConditionalCompilation), ownFilesRead: &ownFilesRead)
				} else {
					await imports(importStatements + mockImportStatements, building: file.fulfillers, forUnconditionalCode: { dependencyTreeCode() + "\n\n" + mockCode() }, mockCode: nil, ownFilesRead: &ownFilesRead)
				}
			}
			headers.append(Self.fileHeader(importing: imports))
		}
		return headers
	}

	/// What a run of `generate` asks `generate(_:)` for.
	public struct GenerationRequest: Sendable {
		/// - Parameters:
		///   - generatesDependencyTrees: Whether to generate the code of the roots and seams this module generates, and the
		///     warnings about their trees.
		///   - mocks: What to generate mocks with, or `nil` to generate none.
		///   - generatesDOTTree: Whether to draw the roots' and seams' trees as a DOT graph.
		///   - endOfTreesWalk: What the walk of the trees' routes and the mocks' run in turn by, where another generator makes
		///     the module's mocks at the same time.
		///   - storesBodySteps: Whether the result holds what the bodies of the module's library types do, which a run that writes a
		///     module info file stores in it.
		public init(generatesDependencyTrees: Bool, mocks: MockRequest?, generatesDOTTree: Bool, endOfTreesWalk: EndOfTreesWalk? = nil, storesBodySteps: Bool = false) {
			self.storesBodySteps = storesBodySteps
			self.generatesDependencyTrees = generatesDependencyTrees
			self.mocks = mocks
			self.generatesDOTTree = generatesDOTTree
			self.endOfTreesWalk = endOfTreesWalk
		}

		public let generatesDependencyTrees: Bool
		public let mocks: MockRequest?
		public let generatesDOTTree: Bool
		public let endOfTreesWalk: EndOfTreesWalk?
		public let storesBodySteps: Bool
	}

	/// What `generate(_:)` generates mocks with.
	public struct MockRequest: Sendable {
		/// - Parameters:
		///   - mockConditionalCompilation: The condition the generated mocks compile under, or `nil` for every build.
		///   - currentModuleSourceFilePaths: The module's own files, whose `generateMock` types get a mock, or `nil` when
		///     every file is the module's.
		///   - additionalMocksToGenerate: The names of the types whose mocks are generated because they are listed.
		///   - storesPublicMockPlans: Whether the result holds the plan of each public mock the module declares, which a
		///     run that writes a module info file stores in it.
		public init(mockConditionalCompilation: String?, currentModuleSourceFilePaths: Set<String>? = nil, additionalMocksToGenerate: Set<String> = [], storesPublicMockPlans: Bool = false) {
			self.mockConditionalCompilation = mockConditionalCompilation
			self.currentModuleSourceFilePaths = currentModuleSourceFilePaths
			self.additionalMocksToGenerate = additionalMocksToGenerate
			self.storesPublicMockPlans = storesPublicMockPlans
		}

		public let mockConditionalCompilation: String?
		public let currentModuleSourceFilePaths: Set<String>?
		public let additionalMocksToGenerate: Set<String>
		public let storesPublicMockPlans: Bool
	}

	/// What `generate(_:)` generated.
	public struct GenerationResults: Sendable {
		/// The code of each root and seam this module generates, then a file for each root another module declares;
		/// empty unless the request generates dependency trees.
		public let generatedRoots: [GeneratedRoot]
		/// Warnings about trees that generate successfully, which `SafeDITool generate` returns rather than throwing; empty
		/// unless the request generates dependency trees.
		public let warnings: [SourceDiagnostic]
		/// The mocks, or `nil` when the request generates none.
		public let mocks: MockGenerationResult?
		/// The DOT graph of the roots' and seams' trees, or `nil` when the request draws none.
		public let dotTree: String?
		/// The signature of each seam this module generates, sorted by seam, which its module info carries for the
		/// modules that call the seams (`SeamResolution.ForeignSeam.storedSignature`); empty unless the request generates
		/// dependency trees, so a module info written without them makes its callers compute the signatures.
		public let storedSeamSignatures: [StoredSeamSignature]
		/// The types by which this module's trees call seams of other modules whose signature takes a builder, sorted, which
		/// its module info carries (`ModuleInfoFile.typesOfCalledSeamsTakingABuilder`); empty unless the request generates
		/// dependency trees.
		public let typesOfCalledSeamsTakingABuilder: [TypeDescription]
		/// What the bodies of the module's library types do, which its module info carries for the modules that call them;
		/// `nil` unless the request stores it and generates dependency trees.
		public let storedBodySteps: StoredBodySteps?
	}

	/// Generates what `request` asks for, building each layer of the work once, in order, and handing it down as a value:
	/// the trees of the roots and seams, once, which their code, their warnings and the DOT graph all read; then the mocks.
	/// The first error, in that order, is thrown: an error in the roots' and seams' trees before any mock is built.
	///
	/// The trees of the roots and seams are validated and built serially on this actor, and their code is generated by a task group, one child per tree; the mock roots are planned serially
	/// and their code is generated by a task group, one child per mock root.
	public func generate(_ request: GenerationRequest) async throws -> GenerationResults {
		let buildsDependencyTrees = request.generatesDependencyTrees || request.generatesDOTTree
		// Only a public mock that is a mock root here reads the public mock context: a module that only sees other modules'
		// public mocks makes none.
		let runGeneratesPublicMockRoot = request.mocks.map { self.generatesPublicMockRoot(declaredIn: $0.currentModuleSourceFilePaths, listed: $0.additionalMocksToGenerate) } ?? false
		// The proof of every type's access over the module's declarations, which the public mock context and the
		// signatures of the module's own seams share, built once, when the first of them reads it.
		let ownAccessProof = ownAccessProof()
		// The context the module's public mocks share, made once when one is generated; the initializers of its seams carry
		// only its comment, made alone where no public mock is.
		let publicMockContext: PublicMockContext? = runGeneratesPublicMockRoot ? makePublicMockContext(proof: ownAccessProof.proof) : nil
		let seamsUnreadTypeComment: UnreadTypeComment? = if let publicMockContext {
			publicMockContext.unreadTypeComment
		} else if buildsDependencyTrees, !seams.isEmpty, !generatedSeamTypes.isEmpty {
			unreadTypeComment(proof: ownAccessProof.proof)
		} else {
			nil
		}
		let trees: DependencyTrees?
		do {
			trees = try await buildsDependencyTrees
				? dependencyTrees(
					unreadTypeComment: seamsUnreadTypeComment,
					ownAccessProof: ownAccessProof,
					drawsTrees: request.generatesDOTTree,
					endOfTreesWalk: request.endOfTreesWalk,
					storesBodySteps: request.storesBodySteps && request.generatesDependencyTrees,
				)
				: nil
		} catch let error as DependencyTreeGeneratorError {
			throw await namingPlacesLeftNilByAdvice(of: error)
		}
		// The checks run in this task, not the one that plans the code: their walks are as deep as the trees, and a task
		// frees the memory its frames took when it ends, which on a deep module took as long as releasing the trees.
		if request.generatesDependencyTrees, let trees {
			do {
				try await validateBeforeGeneratingCode(of: trees.roots, fillFindingsFromFacts: trees.fillFindingsFromFacts)
			} catch let error as DependencyTreeGeneratorError {
				throw await namingPlacesLeftNilByAdvice(of: error)
			}
		}
		// The roots' plans generate in a child task while the warnings and the DOT graph are made from the same trees.
		// The mocks are made only once the trees are released, so a module's root trees and its mock trees are never held
		// at once: making them beside the plans raised a mock-heavy module's peak memory by a fifth.
		let storedSeamSignatures = if request.generatesDependencyTrees, let trees {
			trees.storedSeamSignatures
		} else {
			[StoredSeamSignature]()
		}
		let typesOfCalledSeamsTakingABuilder = if request.generatesDependencyTrees, let trees {
			trees.typesOfCalledSeamsTakingABuilder
		} else {
			[TypeDescription]()
		}
		let storedBodySteps = trees?.storedBodySteps
		let plans: [PlannedRoot]
		let warnings: [SourceDiagnostic]
		let drawnTree: String?
		do {
			// The trees as the work below reads them, released at the end of this block, or as an error in the roots' and
			// seams' code leaves it, which is reported before any mock is built.
			let trees = trees
			(plans, warnings, drawnTree) = try await withThrowingTaskGroup(
				of: [PlannedRoot].self,
				returning: ([PlannedRoot], [SourceDiagnostic], String?).self,
			) { taskGroup in
				if request.generatesDependencyTrees, let trees {
					taskGroup.addTask { [roots = trees.roots, rootsOfOtherModules = trees.rootsOfOtherModules] in
						try await self.plannedCode(of: roots, rootsOfOtherModules: rootsOfOtherModules)
					}
				}
				let warnings = if let trees, request.generatesDependencyTrees {
					trees.warnings
				} else {
					[SourceDiagnostic]()
				}
				// Drawn from the trees the code is generated from, before any mock is built. Drawing a tree throws nothing.
				let drawnTree: String? = if let trees, request.generatesDOTTree {
					await generateDOTTree(of: trees.roots)
				} else {
					nil
				}
				let plans = try await taskGroup.next() ?? []
				return (plans, warnings, drawnTree)
			}
		}
		// A read, not an assignment, so the optimizer cannot keep the trees past this point.
		_ = consume trees
		// What the trees' work freed goes back to the system before the mocks' work, beside it, allocates more
		// (`FreedMemory`).
		FreedMemory.returnToSystem()
		// The roots' plans are spelled in a child task while the mocks are made. No `TaskLocal.withValue` scope opens in
		// this frame while it runs: Swift 6.2 (Xcode 26) miscompiles that, and the task allocator aborts with "freed pointer
		// was not the last allocation" (`generateMocks(of:publicMockContext:)`).
		// safedi-source-rule: allow asyncLet — no task-local scope opens in this frame while the child runs, as the comment above says
		async let roots = Self.spelled(plans)
		var mocks: MockGenerationResult?
		if let mockRequest = request.mocks {
			mocks = try await generateMocks(of: mockRequest, publicMockContext: publicMockContext, endOfTreesWalk: request.endOfTreesWalk)
		}
		return await GenerationResults(generatedRoots: roots, warnings: warnings, mocks: mocks, dotTree: drawnTree, storedSeamSignatures: storedSeamSignatures, typesOfCalledSeamsTakingABuilder: typesOfCalledSeamsTakingABuilder, storedBodySteps: storedBodySteps)
	}

	/// The mocks `mockRequest` asks for.
	private func generateMocks(of mockRequest: MockRequest, publicMockContext: PublicMockContext?, endOfTreesWalk: EndOfTreesWalk?) async throws -> MockGenerationResult {
		try await generateMockCode(
			mockConditionalCompilation: mockRequest.mockConditionalCompilation,
			currentModuleSourceFilePaths: mockRequest.currentModuleSourceFilePaths,
			additionalMocksToGenerate: mockRequest.additionalMocksToGenerate,
			storesPublicMockPlans: mockRequest.storesPublicMockPlans,
			publicMockContext: publicMockContext,
			endOfTreesWalk: endOfTreesWalk,
		)
	}

	/// Runs every whole-module check of `roots`, the trees this module generates, which their code needs to pass, and
	/// reports the findings of `fillFindingsFromFacts`, the roots whose worlds answer their fills' findings, among theirs.
	func validateBeforeGeneratingCode(of roots: [RootScopeInfo], fillFindingsFromFacts: [FillFindingsFromFactsRoot]) async throws {
		// Each root whose world answers its fills' findings reports them where the walk of the roots would have, before
		// the root that follows it.
		var fillFindingsSources = [FillFindingsSource]()
		var factsRoots = fillFindingsFromFacts[...]
		for index in roots.indices {
			while let factsRoot = factsRoots.first, factsRoot.position == index {
				fillFindingsSources.append(.facts(factsRoot.recorded))
				factsRoots = factsRoots.dropFirst()
			}
		}
		fillFindingsSources.append(contentsOf: factsRoots.map { .facts($0.recorded) })
		try Self.validateFills(of: fillFindingsSources, callerModule: seams.currentModule)
		try validateSendableBuildersCaptureNoNonSendableWrapper(capturing: roots.flatMap { $0.sendableCaptures ?? [] })
		try validateNoSeamTierOmitsProvidedValue(inTreesRootedAt: roots)
	}

	/// The plan of each root's and seam's code among `roots`, the trees this module generates, then a file for each of
	/// `rootsOfOtherModules`, the roots another module declares.
	private func plannedCode(of roots: [RootScopeInfo], rootsOfOtherModules: [Instantiable]) async throws -> [PlannedRoot] {
		let rootScopeGenerators = roots
		let plannedRoots = try await withThrowingTaskGroup(
			of: PlannedRoot?.self,
			returning: [PlannedRoot].self,
		) { taskGroup in
			for rootInfo in rootScopeGenerators {
				taskGroup.addTask {
					let code = Self.plannedRootCode(of: rootInfo)
					// The imports are the root's union fact, read from its declarations where its tree was built, not from
					// its generator tree.
					return PlannedRoot(
						typeDescription: rootInfo.typeDescription,
						sourceFilePath: rootInfo.sourceFilePath,
						code: code,
						fulfillers: rootInfo.fulfillers,
						functionsDeclaredOncePerModule: rootInfo.functionsDeclaredOncePerModule,
					)
				}
			}
			var plannedRoots = [PlannedRoot]()
			for try await plannedRoot in taskGroup {
				if let plannedRoot {
					plannedRoots.append(plannedRoot)
				}
			}
			return plannedRoots
		}
		// The file `scan` plans for a root another module declares holds no code: that module generates the root's
		// `init()`, so the file says where, and what to do when that module does not run SafeDI. A root without
		// dependencies gets no `init()` in its own module either, so its file says nothing.
		return plannedRoots + rootsOfOtherModules.map { root in
			let rootType = root.concreteInstantiable.asSource
			// Type and module names are written bare in generated comments, as the root's is.
			let declaringModule = root.moduleName.map { "\($0), the module that declares \(rootType)" } ?? "the module that declares \(rootType)"
			return PlannedRoot(
				typeDescription: root.concreteInstantiable,
				sourceFilePath: root.sourceFilePath,
				code: root.dependencies.isEmpty
					? ""
					: "// SafeDI generates \(rootType)’s init() only in \(declaringModule). If \(rootType)() does not compile, add the SafeDI plugin to the target that declares \(rootType).",
				fulfillers: [],
			)
		}
	}

	/// Warnings about a dependency tree that generates successfully, whose validated scopes are `validatedScopes`.
	/// `SafeDITool generate` returns them rather than throwing them.
	///
	/// There is one warning here, and `warnings(ofRootsNotFollowed:)` gives the other: a `LazilyInstantiated` dependency that is instantiated whenever the type that
	/// declares it is created, because a type created along with that one reads its instance. Nothing is lazy
	/// about such a dependency, and nothing else says so. They come in no order, since a set holds the scopes.
	private func generateWarnings(validatedScopes: Set<Scope>) -> [SourceDiagnostic] {
		// The analysis visits every scope, so only a tree that lazily instantiates something pays for it.
		guard typeDescriptionToFulfillingInstantiableMap.values.contains(where: { instantiable in
			instantiable.dependencies.contains { $0.isInstantiated && $0.property.propertyType.isLazilyInstantiated }
		}) else {
			return []
		}
		var cache = [ObjectIdentifier: InstantiationAnalysis]()
		return validatedScopes
			.flatMap { scope in
				Self.instantiationAnalysis(of: scope, cache: &cache).lazilyInstantiatedPropertiesInstantiatedWithOwner.map {
					$0.warning(owner: scope.instantiable)
				}
			}
	}

	/// The DOT graph of `roots`: each drawn where it was laid out
	/// (`RootScopeInfo.dotGraph`).
	private func generateDOTTree(of roots: [RootScopeInfo]) async -> String {
		let dependencyTree = await withTaskGroup(
			of: String.self,
			returning: String.self,
		) { taskGroup in
			for root in roots {
				if let dotGraph = root.dotGraph {
					taskGroup.addTask { dotGraph }
				}
			}
			var generatedRoots = [String]()
			for await generatedRoot in taskGroup {
				generatedRoots.append(generatedRoot)
			}
			return generatedRoots.removingEmpty().sorted().joined(separator: "\n\n")
		}

		return """
		\(dependencyTree)
		"""
	}

	// MARK: Private

	let importStatements: [ImportStatement]
	let mockImportStatements: [ImportStatement]
	/// How the imports of each generated file spell their access levels.
	private let importAccess: GeneratedImportAccess
	/// How the imports of a generated file spell their access levels once the module's own files are known to spell the
	/// given ones, which `importAccess` is without any.
	private let importAccessSpellingOwnLevels: @Sendable ([String: Set<AccessLevel>]) -> GeneratedImportAccess
	private let readOwnFiles: (@Sendable () async -> FulfillerImports.OwnFiles)?
	let typeDescriptionToFulfillingInstantiableMap: [TypeDescription: Instantiable]
	/// Where each received dependency and alias is declared that the trees are built around although nothing provides
	/// it. Empty but for `query graph`'s generator of a graph whose only errors are such dependencies.
	let unfulfilledReceiveLocations: Set<Dependency.DeclarationLocation>
	private let ownsRoots: Bool
	/// See `init`.
	let adviceTrial: AdviceTrial?
	/// See `init`.
	let storedSeamSignaturesByModuleName: [String: [StoredSeamSignature]]
	/// The generator's one ID space: every map it freezes interns its records' values here, so that every ID a tree or a
	/// construction memo compares means one value however many maps and tables the generator makes. Only the generator's
	/// serial code reaches it.
	let internerSpace: ConstructionInternerSpace
	/// The names of the module’s own types, which mean other types where another module writes them, or `nil` where the run
	/// doesn’t know the module’s name, or spells every type as declared.
	let hiddenNames: NamesHiddenByModule?
	/// Whether a type that another module declares may be spelled here other than as declared, because the module declares a
	/// type of its name, and a run that spells every type as declared still builds the same tree. It doesn’t where a type
	/// fills a library’s place of its own name by listing the protocol with its module, which the place doesn’t show as declared.
	nonisolated public var canSpellHiddenNamesAsDeclared: Bool {
		hiddenNames?.hidesTypeOfAnotherModule == true
			&& !typeDescriptionToFulfillingInstantiableMap.values.contains(where: \.listsTypeOfItsNameWithModule)
	}

	/// The declarations of `instantiables` in the order a generator interns them: the order of their keys, which no arrival
	/// order decides, or the order the tests set (`ConstructionInternerObservation.declarationOrder`).
	static func declarationsInInterningOrder(of instantiables: [TypeDescription: Instantiable]) -> [Instantiable] {
		var instantiables = instantiables
		var hiddenNames: NamesHiddenByModule?
		return declarationsInInterningOrder(of: &instantiables, marking: &hiddenNames)
	}

	/// What `declarationsInInterningOrder(of:)` returns, with the names that the module hides marked in the declarations and in
	/// `instantiables` in the same reading.
	private static func declarationsInInterningOrder(of instantiables: inout [TypeDescription: Instantiable], marking hiddenNames: inout NamesHiddenByModule?) -> [Instantiable] {
		var orderedDeclarations = [(order: TypeDescription.ScopeOrderKey, declaration: Instantiable)]()
		orderedDeclarations.reserveCapacity(instantiables.count)
		readEach(of: &instantiables, marking: &hiddenNames) { orderedDeclarations.append((order: TypeDescription.ScopeOrderKey($0), declaration: $1)) }
		let declarations = orderedDeclarations
			.sorted { $0.order.precedes($1.order) }
			.map(\.declaration)
		guard let declarationOrder = ConstructionInternerObservation.declarationOrder else { return declarations }
		return declarationOrder(declarations.count).map { declarations[$0] }
	}

	/// Hands `read` each declaration of `instantiables` once, with the names that the module hides marked in it and in
	/// `instantiables`, so that marking them takes no reading of its own.
	static func readEach(of instantiables: inout [TypeDescription: Instantiable], marking hiddenNames: inout NamesHiddenByModule?, _ read: (TypeDescription, Instantiable) -> Void) {
		for (type, instantiable) in instantiables {
			let markedInstantiable = hiddenNames?.marked(instantiable)
			if let markedInstantiable {
				instantiables[type] = markedInstantiable
			}
			read(type, markedInstantiable ?? instantiable)
		}
	}

	/// See `init`.
	let compilesGeneratedMocks: Bool
	let emittingModule: EmittingModule?
	let unreadImports: UnreadImports?
	let seams: SeamResolution
	/// The declarations of types that are not `@Instantiable` this generator was given, which a generator computing
	/// another module's view is given too.
	let plainTypeDeclarations: [PlainTypeDeclaration]
	/// The names the modules SafeDI read declare types by at file scope (`namesOfTypesDeclaredAtFileScope`).
	let declaredTypeNames: DeclaredTypeNames
	/// See `init`'s `viewInstantiablesByModuleName`.
	let viewInstantiablesByModuleName: [String: [Instantiable]]
	/// See `init`'s `viewDeclaringModules`.
	let viewDeclaringModules: [TypeDescription: ViewDeclaringModule]
	/// The declarations among which the declaration of a type an extension extends bounds the types declared in or by
	/// that extension.
	let extendedTypeDeclarations: ExtendedTypeDeclarations
	struct RootScopeInfo: Sendable {
		/// How a root's code is made.
		enum Built: Sendable {
			/// From its node records.
			case nodeRecords(NodeRecordsLayout)
		}

		let typeDescription: TypeDescription
		let sourceFilePath: String?
		let built: Built
		/// The modules the root's file imports for the types its tree builds, the union over the declarations its tree is
		/// built from (`TypeFactsImports`). Read where the tree is built, so that the table the root's scope is frozen
		/// into, a copy of the module's frozen map, is freed with the build rather than kept for every root at once.
		let fulfillers: Set<FulfillerImports.Fulfiller>
		/// The root's DOT graph where the caller draws the trees, drawn from its world's facts, or from the module's
		/// declarations in a module without seams (`TypeFactsDOT`).
		var dotGraph: String?
		/// The `@Sendable` captures of a wrapper that is not `Sendable` folded from the root's world, one
		/// per receive, wrapper and capturing function, where the module checks captures
		/// (`namesNonSendableWrapperAndSendableBuilder`); `nil` otherwise. Folded where the root is made, whatever its code is
		/// laid out from, so no check reads a tree for them.
		var sendableCaptures: [ScopeGenerator.NonSendableWrapperCapture]?

		/// The values the root's tree holds that the tiers it calls omit, and no root before it reports
		/// (`TypeBodies.valuesTiersOmit`), which the module reports
		/// (`validateNoSeamTierOmitsProvidedValue(inTreesRootedAt:)`).
		var seamTierOmissions: [ScopeGenerator.SeamTierOmission]
		/// The labels the facts of the root's world find no one parameter of a function a lazy cycle closes on can pass
		/// (`DependencyTreeGenerator.unpassableCycleLabels(of:)`), which the module reports
		/// (`validateCycleLabelsArePassable(_:)`), whatever the root's code is made from.
		var unpassableCycleLabels: [UnpassableCycleLabel]
		/// See `GeneratedRoot.functionsDeclaredOncePerModule`.
		var functionsDeclaredOncePerModule = [FunctionDeclaredOncePerModule]()

		init(typeDescription: TypeDescription, instantiable _: Instantiable, sourceFilePath: String?, built: Built, fulfillers: Set<FulfillerImports.Fulfiller>, sendableCaptures: [ScopeGenerator.NonSendableWrapperCapture]? = nil, seamTierOmissions: [ScopeGenerator.SeamTierOmission] = [], unpassableCycleLabels: [UnpassableCycleLabel], dotGraph: String? = nil) {
			self.typeDescription = typeDescription
			self.sourceFilePath = sourceFilePath
			self.built = built
			self.fulfillers = fulfillers
			self.sendableCaptures = sendableCaptures
			self.seamTierOmissions = seamTierOmissions
			self.unpassableCycleLabels = unpassableCycleLabels
			self.dotGraph = dotGraph
		}
	}

	/// The validated scopes, frozen. Made only in this file, once `dependencyTrees(unreadTypeComment:)` has validated them,
	/// and handed to each construction that validation must come first for and that reads them: the trees of the roots of
	/// a module without seams, and the inline worlds of foreign seams with holes (`unpassableCycleLabelsOfForeignSeamsWithHoles(in:validatedWorld:foreignSeamRoots:)`).
	/// It is a convention the compiler enforces by access, not a proof that the walks ran correctly.
	struct ValidatedWorld {
		fileprivate init(frozenScopeMap: FrozenScopeMap) {
			self.frozenScopeMap = frozenScopeMap
		}

		/// The validated scopes' table.
		let frozenScopeMap: FrozenScopeMap
	}

	/// That the validated scopes' walks have passed, as a value a task can hold: made only in this file, once
	/// `dependencyTrees(unreadTypeComment:)` has validated them, and handed to each construction that validation must come
	/// first for and that reads no validated table: this module's own seams' signature trees (`SignatureConstruction.ownSeams`),
	/// and, through a `SeamWorld`, the trees of the roots and seams a module with seams generates. Another module's seams'
	/// signature trees and its public mocks' plans take none: they read the declarations alone.
	struct ValidationPassed: Sendable {
		fileprivate init() {}
	}

	/// A root's code as a plan, which `spelled(_:)` writes once the trees are no longer needed.
	struct PlannedRoot: Sendable {
		let typeDescription: TypeDescription
		let sourceFilePath: String?
		let code: String
		let fulfillers: Set<FulfillerImports.Fulfiller>
		/// See `GeneratedRoot.functionsDeclaredOncePerModule`.
		var functionsDeclaredOncePerModule = [FunctionDeclaredOncePerModule]()
	}

	/// The text of each root's plan.
	private static func spelled(_ plannedRoots: [PlannedRoot]) -> [GeneratedRoot] {
		plannedRoots.map { plannedRoot in
			GeneratedRoot(
				typeDescription: plannedRoot.typeDescription,
				sourceFilePath: plannedRoot.sourceFilePath,
				code: plannedRoot.code,
				fulfillers: plannedRoot.fulfillers,
				functionsDeclaredOncePerModule: plannedRoot.functionsDeclaredOncePerModule,
			)
		}
	}

	/// The trees of the roots and seams a run of `generate` builds once, validated, which their code, their warnings and
	/// the DOT graph read.
	struct DependencyTrees {
		/// The generators of the trees this module generates: the roots of the dependency tree, then the seams this module
		/// generates.
		let roots: [RootScopeInfo]
		/// The warnings about the validated dependency tree (`generateWarnings(validatedScopes:)`), found while its scopes
		/// are built so that no scope outlives the trees into code generation, whose peak memory it would raise.
		let warnings: [SourceDiagnostic]
		/// The roots another module declares, in type order, whose `init()` that module generates rather than this one.
		let rootsOfOtherModules: [Instantiable]
		/// See `GenerationResults.storedSeamSignatures`.
		let storedSeamSignatures: [StoredSeamSignature]
		/// See `GenerationResults.typesOfCalledSeamsTakingABuilder`.
		let typesOfCalledSeamsTakingABuilder: [TypeDescription]
		/// See `GenerationResults.storedBodySteps`.
		var storedBodySteps: StoredBodySteps?
		/// The roots whose worlds answer their fills' findings, which are in none of `roots` and generate nothing,
		/// in the order of `roots`.
		var fillFindingsFromFacts = [FillFindingsFromFactsRoot]()
		/// What the trees of the module's roots hand each receive, where a query reads that alone, which lays no root out: then
		/// `roots` is empty.
		var receivedValueSupplies: ReceivedValueSupplies?
		/// The calls of library types that hand a place `nil` though a type of the module would fill it, which the trial of an
		/// error’s advice reads (`namingPlacesLeftNilByAdvice(of:)`).
		var callsLeavingPlacesNil = [SeamCall]()
		/// What the fills of those places are refused for, where the trial asks and judged them before leaving them out.
		var errorOfPlacesLeftNil: DependencyTreeGeneratorError?
	}

	/// A root of a module with seams whose world answers the findings of its fills in place of its tree.
	/// It holds the findings and, where a test compares
	/// them with the tree's, that tree, until the run reports them, which it always does before any code is planned.
	struct FillFindingsFromFactsRoot {
		/// The number of the module's roots (`DependencyTrees.roots`) before this one, where its findings are reported among
		/// theirs.
		let position: Int
		let typeDescription: TypeDescription
		let recorded: FillFindingsFromFacts.Recorded
	}

	/// Validates the dependency tree and builds the trees this module generates, computing the signatures of the seams
	/// this module calls or generates once, here, and handing them down.
	/// - Parameters:
	///   - unreadTypeComment: The comment the `public` initializers of the seams this module generates carry
	///     (`PublicMockContext.unreadTypeComment`).
	///   - ownAccessProof: The proof of every type's access over the module's declarations, which the signatures of the
	///     seams this module generates read (`ownAccessProof()`).
	///   - drawsTrees: Whether the caller draws the trees, so a root laid out from its plan also keeps a tree per path
	///     (`RootScopeInfo.drawnTree`). It decides nothing about any root's code.
	///   - readsSuppliesOnly: Whether the caller reads what each receive is handed and no code
	///     (`DependencyTrees.receivedValueSupplies`). The generator holds no seam.
	///   - endOfTreesWalk: Told once every route of the trees is walked, where another generator waits for it.
	///   - storesBodySteps: See `GenerationRequest.storesBodySteps`.
	func dependencyTrees(unreadTypeComment: UnreadTypeComment?, ownAccessProof: OwnAccessProof, drawsTrees: Bool = false, readsSuppliesOnly: Bool = false, endOfTreesWalk: EndOfTreesWalk? = nil, storesBodySteps: Bool = false) async throws -> DependencyTrees {
		// The labels no one parameter can pass in the foreign seams with holes, built inline with the fills this module
		// generates.
		var inlineForeignSeamUnpassableCycleLabels = [UnpassableCycleLabel]()
		var loopLabelsHandedInOneForm = [UnpassableCycleLabel]()
		var unreachableOpenPlaces = [DependencyTreeGeneratorError.UnreachableOpenPlace]()
		var valuesKeptUnread = [DependencyTreeGeneratorError.ValueKeptUnread]()
		var validatedScopes = Set<Scope>()
		var rootsOfOtherModules = [Instantiable]()
		var storedSeamSignatures = [StoredSeamSignature]()
		var storedBodySteps: StoredBodySteps?
		var wrongValues = [LoopValueWalk.WrongValue]()
		var rootsNotFollowed = [(root: TypeDescription, reason: LoopValueWalk.ReasonNotFollowed)]()
		var typesOfCalledSeamsTakingABuilder = [TypeDescription]()
		var fillFindingsFromFacts = [FillFindingsFromFactsRoot]()
		var receivedValueSupplies: ReceivedValueSupplies?
		var callsLeavingPlacesNil = [SeamCall]()
		var errorOfPlacesLeftNil: DependencyTreeGeneratorError?
		let rootScopeGenerators: [RootScopeInfo]
		// The module's type facts, built in this serial phase and frozen before any root's code is planned.
		var typeFacts = TypeFactsModuleSet()
		do {
			// The roots' trees and the generated seams' trees build exactly the reachable types, the foreign seams
			// their trees call included. First, before any seam signature is computed: a seam's parameters are keyed
			// by property, so a seam that repeats a label is reported here rather than generating a tier that
			// repeats it.
			try Self.validateDependencyLabelsAreDistinct(in: reachableTypeDescriptions.compactMap { typeDescriptionToFulfillingInstantiableMap[$0] })
			try Self.validateRenamesAreSpelledAsTheMacroAccepts(in: reachableTypeDescriptions.compactMap { typeDescriptionToFulfillingInstantiableMap[$0] })
			// A foreign seam whose module's files this run read under another mock condition is reported before
			// its signature is computed from them.
			try validateCalledSeamModulesShareMockCondition()
			// A foreign seam's module info this run lacks is reported before the inlined trees, which reach that
			// module's declarations, are found unfulfillable.
			let foreignSeamRoots = try await computeForeignSeamRoots()
			try validateReachableTypeDescriptions(foreignSeamRoots: foreignSeamRoots)

			let typeDescriptionToScopeMap = try createTypeDescriptionToScopeMapping()
			// Frozen once, before validation, which changes no scope: the frozen map is not yet a validated world, which
			// only the validation below makes of it, so the facts that validation will read from it are made over graphs
			// it rejects too. Frozen only where a tree reads it: a module without seams builds its roots' trees from it, and
			// one with seams reads it only for the inline worlds of foreign seams with holes, since its own trees read the
			// seam world (`seamWorldRootScopeGenerators`).
			let frozenScopeMap: FrozenScopeMap?
			if seams.isEmpty || !foreignSeamTypesWithHoles(among: foreignSeamRoots).isEmpty {
				frozenScopeMap = FrozenScopeMap(freezing: typeDescriptionToScopeMap.lazy.map { (key: $0.key, scope: $0.value) }, interningIn: internerSpace, escapingTypeNames: EscapingTypeNames(of: Set(typeDescriptionToScopeMap.values)))
				GenerationLayerObservation.record(.frozenScopeMap, inRunOf: seams.currentModule.moduleName)
			} else {
				frozenScopeMap = nil
			}
			var receivedPropertiesCache = ReceivedPropertiesCache()
			do {
				let trees = treesToValidate(
					typeDescriptionToScopeMap: typeDescriptionToScopeMap,
					receivedPropertiesCache: &receivedPropertiesCache,
					cyclesOnly: false,
				)
				try validatePropertiesAreFulfillable(in: trees, routeThatMayFail: trees.firstRouteThatMayFail())
				endOfTreesWalk?.reach()
				// The walk above does not follow a received `Instantiator` to the scope it builds,
				// so it misses siblings that capture one another; report them now that it has passed.
				// A root is enclosed by no scope.
				var childrenRequiringEachOtherValidation = ChildrenRequiringEachOtherValidation()
				try Self.validateChildrenDoNotRequireEachOther(
					inTreesRootedAt: validatedRootInstantiables.sorted().compactMap { typeDescriptionToScopeMap[$0] },
					cache: &receivedPropertiesCache,
					validation: &childrenRequiringEachOtherValidation,
				)
			} catch let error as DependencyTreeGeneratorError {
				// The trees build each foreign seam inline with the fills of its holes, which the seam's module calls
				// through its builders. Only membership in what each fill declares is read, so the seams' order is moot.
				let foreignSeamHoles = foreignSeamRoots.compactMapValues { $0?.signature.holes }
				throw error.markingCyclesClosedInSeamFills(DependencyTreeGeneratorError.SeamFillDeclarations.ofFills(ofHolesOf: foreignSeamHoles, in: typeDescriptionToScopeMap))
			}
			// Every tree built from the validated scopes reads them frozen, once. Without the frozen map, no foreign seam
			// has holes, so no inline world holds a label to report.
			let validatedWorld = frozenScopeMap.map(ValidatedWorld.init(frozenScopeMap:))
			if let validatedWorld {
				inlineForeignSeamUnpassableCycleLabels = unpassableCycleLabelsOfForeignSeamsWithHoles(in: typeDescriptionToScopeMap, validatedWorld: validatedWorld, foreignSeamRoots: foreignSeamRoots)
			}
			validatedScopes = Set(typeDescriptionToScopeMap.values)
			// A module whose declarations hold no seam generates from the validated scopes.
			// One that holds a seam generates from a second map, in which every reach of a seam is a call to
			// its generated initializer, built once the validated scopes have been checked. Each construction is
			// checked where it is generated, so the validated scopes decide nothing about access in a module
			// that holds a seam: a root's tree constructs the seam with its generated initializer, and the
			// seam's tree compiles in the module that declares the seam.
			// A module without seams always has the frozen map, so the branch below is the one of every module with seams.
			if seams.isEmpty, let validatedWorld {
				// Creating a generator starts generating its code, so every construction must be known to compile first.
				let rootScopesToGenerate = try rootScopesThisModuleGenerates(
					from: rootInstantiables.sorted().compactMap { typeDescription in
						typeDescriptionToScopeMap[typeDescription].map { (typeDescription: typeDescription, scope: $0) }
					},
				)
				rootsOfOtherModules = rootScopesToGenerate.rootsOfOtherModules
				// The roots are frozen together, so that a type several of them build has one record.
				let (table, records) = validatedWorld.frozenScopeMap.freezing(seamRoots: rootScopesToGenerate.rootScopes.map(\.scope))
				let constructionScopes = records.map { ConstructionScope(table: table, record: $0) }
				for constructionScope in constructionScopes {
					TypeFactsReportObservation.observe(root: constructionScope, forMockGeneration: false)
				}
				let declarations = typeFacts.declarations(of: constructionScopes, forMockGeneration: false)
				let bodies = try TypeBodies(of: declarations, boundByRoots: [], declaredTypeNames: declaredTypeNames, instantiables: typeDescriptionToFulfillingInstantiableMap, mentionedDeclarations: { self.mentionedDeclarations() })
				if readsSuppliesOnly {
					receivedValueSupplies = ReceivedValues(in: bodies, around: unfulfilledReceiveLocations).supplies()
					rootScopeGenerators = []
				} else {
					let drawing = drawsTrees ? TypeFactsDOT(declarations: declarations) : nil
					rootScopeGenerators = try await rootTrees(
						of: zip(rootScopesToGenerate.rootScopes, constructionScopes).map { RootToWrite(typeDescription: $0.typeDescription, scope: $1) },
						bodies: bodies,
						dotGraph: { index in drawing.map { $0.unfolded(from: declarations.roots[index]) } },
					)
				}
			} else {
				let seamWorldRoots = try await seamWorldRootScopeGenerators(validationPassed: ValidationPassed(), foreignSeamRoots: foreignSeamRoots, unreadTypeComment: unreadTypeComment, ownAccessProof: ownAccessProof, drawsTrees: drawsTrees, storesBodySteps: storesBodySteps, typeFacts: &typeFacts)
				storedBodySteps = seamWorldRoots.storedBodySteps
				wrongValues = seamWorldRoots.wrongValues
				rootsNotFollowed = seamWorldRoots.rootsNotFollowed
				rootsOfOtherModules = seamWorldRoots.rootsOfOtherModules
				storedSeamSignatures = seamWorldRoots.storedSeamSignatures
				typesOfCalledSeamsTakingABuilder = self.typesOfCalledSeamsTakingABuilder(among: reachableTypeDescriptions, foreignSeamRoots: foreignSeamRoots)
				rootScopeGenerators = seamWorldRoots.roots
				fillFindingsFromFacts = seamWorldRoots.fillFindingsFromFacts
				unreachableOpenPlaces = seamWorldRoots.unreachableOpenPlaces
				valuesKeptUnread = seamWorldRoots.valuesKeptUnread
				callsLeavingPlacesNil = seamWorldRoots.callsLeavingPlacesNil
				errorOfPlacesLeftNil = seamWorldRoots.errorOfPlacesLeftNil
				// A label the inline world already reports is reported as it reports it.
				loopLabelsHandedInOneForm = seamWorldRoots.loopLabelsHandedInOneForm.filter { label in
					!inlineForeignSeamUnpassableCycleLabels.contains { $0.builtType == label.builtType && $0.receiver.property.label == label.receiver.property.label }
				}
			}
		}
		// Each root's labels are its world's, whatever its code is made from.
		try Self.validateCycleLabelsArePassable(
			rootScopeGenerators.flatMap(\.unpassableCycleLabels)
				+ inlineForeignSeamUnpassableCycleLabels
				+ loopLabelsHandedInOneForm,
		)
		if let error = DependencyTreeGeneratorError.reportingAll(of: unreachableOpenPlaces.map(DependencyTreeGeneratorError.unreachableOpenPlace) + valuesKeptUnread.map(DependencyTreeGeneratorError.valueKeptUnread)) {
			throw error
		}
		if let error = DependencyTreeGeneratorError.reportingAll(of: errors(ofWrongValues: wrongValues)) {
			throw error
		}
		var dependencyTrees = DependencyTrees(roots: rootScopeGenerators, warnings: (generateWarnings(validatedScopes: validatedScopes) + warnings(ofRootsNotFollowed: rootsNotFollowed)).sorted(by: SourceDiagnostic.precedesInSourceOrder), rootsOfOtherModules: rootsOfOtherModules, storedSeamSignatures: storedSeamSignatures, typesOfCalledSeamsTakingABuilder: typesOfCalledSeamsTakingABuilder)
		dependencyTrees.storedBodySteps = storedBodySteps
		dependencyTrees.fillFindingsFromFacts = fillFindingsFromFacts
		dependencyTrees.receivedValueSupplies = receivedValueSupplies
		dependencyTrees.callsLeavingPlacesNil = callsLeavingPlacesNil
		dependencyTrees.errorOfPlacesLeftNil = errorOfPlacesLeftNil
		return dependencyTrees
	}

	/// The code of each of `rootsToWrite`, a module's roots and the library types it generates, laid out from the bodies of the types they
	/// build, which are made once for the module: a root adds what its own calls hand over (`RootReads`) and the text it
	/// writes. The roots are written in several tasks at once, since each only reads the bodies, and of
	/// the roots that fail, the error of the first in `rootsToWrite` is thrown.
	/// - Parameters:
	///   - bodies: The module's bodies, whose roots are `rootsToWrite`, in their order.
	///   - refused: The positions of the roots whose fills' findings the run reports in place of their code.
	///   - dotGraph: The DOT graph of the root at a position, where the run draws it.
	///   - valuesTiersOmit: The values that the tiers a root calls omit, by the root's position.
	func rootTrees(
		of rootsToWrite: [RootToWrite],
		bodies: TypeBodies,
		leavingOut refused: Set<Int> = [],
		dotGraph: (Int) -> String?,
		valuesTiersOmit: [Int: [ScopeGenerator.SeamTierOmission]] = [:],
	) async throws -> [RootScopeInfo] {
		// Made once for all the roots, which only name those they call.
		let writesCode = adviceTrial == nil
		let functionsDeclaredOnce = try !writesCode ? [:] : Dictionary(
			RootReads(functionsDeclaredOnceIn: bodies).map { try RootCode(of: $0, in: bodies, writtenAs: ProductionTypeCodeForm()).functionsDeclaredOncePerModule() }?.map { ($0.name, $0) } ?? [],
			uniquingKeysWith: { first, _ in first },
		)
		var jobs = [RootWritingJob]()
		jobs.reserveCapacity(rootsToWrite.count)
		for (index, root) in rootsToWrite.enumerated() where !refused.contains(index) {
			jobs.append(RootWritingJob(
				root: root,
				body: bodies.roots[index],
				sourceFilePath: typeDescriptionToFulfillingInstantiableMap[root.typeDescription]?.sourceFilePath,
				seamTierOmissions: valuesTiersOmit[index] ?? [],
				dotGraph: dotGraph(index),
			))
		}
		// Only a module that names a wrapper that is not `Sendable` and a `Sendable` builder reports a capture
		// (`validateSendableBuildersCaptureNoNonSendableWrapper(capturing:)`).
		let findsCaptures = namesNonSendableWrapperAndSendableBuilder
		// A few runs of neighboring roots for each task that writes at once: one run for each would leave the others waiting for
		// the run with the largest roots.
		// safedi-source-rule: allow outsideRead — the processor count decides only how many tasks write the roots at once; what they write depends on no completion order.
		let width = min(SeamSignatureObservation.width ?? ProcessInfo.processInfo.activeProcessorCount, BoundedConcurrency.rootWritingWidth)
		let runCount = min(jobs.count, max(bodies.bodies.count / BoundedConcurrency.bodiesPerRootWritingTask, 1), width * 4)
		let runs = (0..<runCount).map { run in
			(jobs.count * run / runCount)..<(jobs.count * (run + 1) / runCount)
		}
		return try await BoundedConcurrency.map(runs, width: min(width, runCount)) { [jobs, declaredTypeNames] run, _ in
			try WrittenRoots(roots: jobs[run].map { job in
				try Self.rootTree(writtenFor: job, bodies: bodies, functionsDeclaredOnce: functionsDeclaredOnce, declaredTypeNames: declaredTypeNames, findsCaptures: findsCaptures, writesCode: writesCode)
			})
		}.flatMap(\.roots)
	}

	/// The code of the root of `job`, one of those `rootTrees(of:bodies:leavingOut:dotGraph:valuesTiersOmit:)` writes.
	/// - Parameters:
	///   - functionsDeclaredOnce: The functions the module's file declares once for all its roots, by name.
	///   - declaredTypeNames: The names the modules SafeDI read declare types by.
	///   - findsCaptures: Whether the root's `@Sendable` functions can capture a wrapper that is not `Sendable`.
	///   - writesCode: Whether the code is read. Otherwise the root holds only what its checks read.
	private static func rootTree(writtenFor job: RootWritingJob, bodies: TypeBodies, functionsDeclaredOnce: [String: FunctionDeclaredOncePerModule], declaredTypeNames: DeclaredTypeNames, findsCaptures: Bool, writesCode: Bool) throws -> RootScopeInfo {
		let root = job.root
		let scope = root.scope
		var reads = RootReads(root: job.body, in: bodies)
		if findsCaptures, reads.mayCaptureNonSendableWrapper() {
			reads.leaveOutParametersThatEveryCallHandsNil()
		}
		func written(as code: String, fulfillers: Set<FulfillerImports.Fulfiller>) -> RootScopeInfo {
			RootScopeInfo(
				typeDescription: root.typeDescription,
				instantiable: scope.instantiable,
				sourceFilePath: job.sourceFilePath,
				built: .nodeRecords(NodeRecordsLayout(code: code)),
				fulfillers: fulfillers,
				sendableCaptures: !findsCaptures ? nil : reads.mayCaptureNonSendableWrapper() ? RootCaptures(of: reads, in: bodies).captures : [],
				seamTierOmissions: job.seamTierOmissions,
				unpassableCycleLabels: [],
				dotGraph: job.dotGraph,
			)
		}
		var typesOfValues = RootCode.TypesOfValues(namedInFileOf: scope.instantiable, declaredTypeNames: declaredTypeNames, module: bodies)
		reads.readWhereBound { value in
			if case .nestedInUnknownType = typesOfValues.naming(ofValue: value) {
				true
			} else {
				false
			}
		}
		reads.findFunctionsForActors(in: bodies)
		let bodiesReached = reads.functions.map { bodies.bodies[$0.body] }
		if let mismatch = bodiesReached.lazy.compactMap(\.erasedInstantiatorMismatch).first {
			throw mismatch
		} else if !writesCode {
			return written(as: "", fulfillers: [])
		} else {
			var rootCode = RootCode(of: reads, in: bodies, writtenAs: ProductionTypeCodeForm())
			// The lines written to be compared are those declared, so they are written as the code below is.
			try LocalFunctionInlining.$isNeverInlined.withValueInItsOwnFrame(root.ownSeamRoot != nil) {
				try rootCode.declareFunctionsForActorsOnce()
			}
			let code = if let seamRoot = root.ownSeamRoot {
				// Only a library's code declares its local functions `@inline(never)` (`LocalFunctionInlining`).
				try LocalFunctionInlining.$isNeverInlined.withValueInItsOwnFrame(true) {
					try ScopeGenerator.seamRootCode(
						of: scope.instantiable,
						seamRoot: seamRoot,
						narrowestTierBody: rootCode.body(),
						// Only a parameter held in a wrapper asks what the code reads.
						labelsReadOfParameters: seamRoot.signature.parameters.contains(where: \.isDeferred) ? rootCode.labelsReadOfForwarded() : [],
						// What the library hands its caller is spelled as any type of its tree declares it.
						typesDeclaredEscaping: bodiesReached.reduce(into: []) { $0.formUnion($1.scope.typesDeclaredEscaping) },
						instantiables: bodies.instantiables,
					)
				}
			} else {
				try ScopeGenerator.rootInitializer(of: scope.instantiable)?.spelled(writing: rootCode.body()) ?? ""
			}
			var written = written(as: code, fulfillers: bodiesReached.reduce(into: rootCode.typesToImport(reading: &typesOfValues)) { $0.formUnion($1.fulfillers) })
			// In the order the root's calls reach them, which follows the order properties are declared in.
			written.functionsDeclaredOncePerModule = rootCode.namesOfFunctionsDeclaredOncePerModule.compactMap { functionsDeclaredOnce[$0] }
			return written
		}
	}

	/// What the task that writes a root is handed: what only the generator can read, read before the tasks start.
	private struct RootWritingJob: Sendable {
		let root: RootToWrite
		/// The position of the root's body in the module's bodies.
		let body: Int
		let sourceFilePath: String?
		let seamTierOmissions: [ScopeGenerator.SeamTierOmission]
		let dotGraph: String?
	}

	/// The roots one task wrote, in the order it was handed them.
	private struct WrittenRoots: Sendable {
		let roots: [RootScopeInfo]
	}

	/// A root `rootTrees(of:bodies:leavingOut:dotGraph:valuesTiersOmit:)` writes.
	struct RootToWrite: Sendable {
		let typeDescription: TypeDescription
		let scope: ConstructionScope
		/// The signature of the library type whose initializer is written, or `nil` for an app's root.
		var ownSeamRoot: ScopeGenerator.SeamRoot?
	}

	/// Rejects each of `unpassableCycleLabels` (see `UnpassableCycleLabel`) once, in source order, however many worlds
	/// found it: the worlds of several roots, production or mock, can each build the function whose label it is, and so
	/// can the inline world of a foreign seam with holes
	/// (`unpassableCycleLabelsOfForeignSeamsWithHoles(in:validatedWorld:foreignSeamRoots:)`).
	static func validateCycleLabelsArePassable(_ unpassableCycleLabels: [UnpassableCycleLabel]) throws {
		let unpassableCycleLabels = unpassableCycleLabels.uniqued()
		if let error = DependencyTreeGeneratorError.reportingAll(of: unpassableCycleLabels.map(DependencyTreeGeneratorError.unpassableCycleLabel)) {
			throw error
		}
	}

	/// Whether every declaration any generated code could construct, with any of the methods that construct it, is
	/// `public` or `open` where it is declared, which code in every module can use. No construction then needs to be
	/// checked, which is the case for a project whose types are all `public`.
	lazy var constructsOnlyPublicDeclarations: Bool = typeDescriptionToFulfillingInstantiableMap.values.allSatisfy { instantiable in
		Self.isPubliclyConstructible(instantiable, withMockMethod: false, extendedTypes: extendedTypeDeclarations)
			&& (instantiable.mockInitializer == nil || Self.isPubliclyConstructible(instantiable, withMockMethod: true, extendedTypes: extendedTypeDeclarations))
	}

	/// Whether the module's types name both a wrapper that is not `Sendable` and a `Sendable` builder. Folding a root's
	/// world for a `@Sendable` builder function's captures costs a pass over the world, so only such a module pays for it.
	/// Every root asks, so the module's types are read once for all of them.
	lazy var namesNonSendableWrapperAndSendableBuilder: Bool = {
		let propertyTypes = typeDescriptionToFulfillingInstantiableMap.values.flatMap { $0.dependencies.map(\.property.propertyType) }
		GenerationWork.record(propertyTypes.count, by: .findingWrappersAndSendableBuilders)
		return propertyTypes.contains(where: { !$0.isConstant && !$0.isSendable }) && propertyTypes.contains(where: \.isSendable)
	}()

	/// The emitting module whose constructions need checking, or `nil` when none do: no module was given, or every
	/// declaration any generated code could construct is `public` or `open`.
	lazy var emittingModuleToCheck: EmittingModule? = constructsOnlyPublicDeclarations ? nil : emittingModule

	/// The roots whose trees this module generates code for, from `rootScopes`, the module's roots in type order: those
	/// declared in one of the module's own files. Each is generated once every construction in its tree is known to
	/// compile in the module; otherwise one error reports each declaration that keeps a construction from compiling,
	/// however many of the roots' trees construct it. A root declared elsewhere – a file of another module that the
	/// build tool plugin's input or `additionalDirectoriesToInclude` reaches, or a module info file – is generated only
	/// by the module that declares it, which the result's `rootsOfOtherModules` records, in type order, so nothing is
	/// reported about it here.
	/// - Parameters:
	///   - rootScopes: The module's roots in type order, each with the scope its tree is generated from.
	///   - seamTrees: The seams this module generates an initializer for, each with the scope its tree is generated
	///     from. A seam is declared in one of the module's own files, so its tree's constructions are checked as an
	///     own root's are, and reported together with the roots'.
	func rootScopesThisModuleGenerates(
		from rootScopes: [(typeDescription: TypeDescription, scope: Scope)],
		checkingSeamTrees seamTrees: [(instantiable: Instantiable, scope: Scope)] = [],
	) throws -> (rootScopes: [(typeDescription: TypeDescription, scope: Scope)], rootsOfOtherModules: [Instantiable]) {
		guard let emittingModule else { return (rootScopes, []) }
		// A project whose types are all `public` has no construction to check.
		let checksConstructions = !constructsOnlyPublicDeclarations
		var rootScopesToGenerate = [(typeDescription: TypeDescription, scope: Scope)]()
		var rootsOfOtherModules = [Instantiable]()
		var inaccessibleConstructions = [DependencyTreeGeneratorError.InaccessibleConstruction]()
		for seamTree in seamTrees where checksConstructions {
			inaccessibleConstructions += Self.inaccessibleConstructions(
				Self.constructions(
					inTreeRootedAt: seamTree.scope,
					rootIsConstructedWithMockMethod: false,
					rootReferenceLocation: seamTree.instantiable.declarationLocation,
					isMock: false,
					emittingModule: emittingModule,
					extendedTypes: extendedTypeDeclarations,
				),
				from: emittingModule,
				extendedTypes: extendedTypeDeclarations,
			)
		}
		for rootScope in rootScopes {
			let rootInstantiable = rootScope.scope.instantiable
			guard rootInstantiable.sourceFilePath.map(emittingModule.isOwnFile) == true else {
				rootsOfOtherModules.append(rootInstantiable)
				continue
			}
			if checksConstructions {
				inaccessibleConstructions += Self.inaccessibleConstructions(
					Self.constructions(
						inTreeRootedAt: rootScope.scope,
						rootIsConstructedWithMockMethod: false,
						rootReferenceLocation: rootInstantiable.declarationLocation,
						isMock: false,
						emittingModule: emittingModule,
						extendedTypes: extendedTypeDeclarations,
					),
					from: emittingModule,
					extendedTypes: extendedTypeDeclarations,
				)
			}
			rootScopesToGenerate.append(rootScope)
		}
		// A calling mock whose fill of a called public mock's place makes such a construction reports it too, where the mock
		// makes it as the twin does (`holesFilled(byCallsOf:in:)`).
		guard inaccessibleConstructions.isEmpty else {
			throw DependencyTreeGeneratorError.inaccessibleConstructions(inaccessibleConstructions)
		}
		return (rootScopesToGenerate, rootsOfOtherModules)
	}

	// MARK: Seams

	/// The concrete types of the seams this module generates the initializers of: those declared in its own files,
	/// among the declarations it reads.
	lazy var generatedSeamTypes: Set<TypeDescription> = Set(
		typeDescriptionToFulfillingInstantiableMap
			.values
			.filter { $0.generatesDependencyTree && seams.generatedSeams.contains($0.concreteInstantiable) }
			.map(\.concreteInstantiable),
	)

	/// The types at the roots of the trees validation walks: the roots of the dependency tree and the seams this
	/// module generates, whose trees it validates as it validates a root's, with what each tree receives from outside
	/// the seam fulfilled by the seam's parameters.
	lazy var validatedRootInstantiables: Set<TypeDescription> = rootInstantiables.union(generatedSeamTypes)

	private static func fileHeader(importing imports: String) -> String {
		let importsWhitespace = imports.isEmpty ? "" : "\n"
		return "// This file was generated by the SafeDIGenerateDependencyTree build tool plugin.\n// Any modifications made to this file will be overwritten on subsequent builds.\n// Please refrain from editing this file directly.\n\(importsWhitespace)\(imports)\(importsWhitespace)\n"
	}

	/// The imports of a generated file whose code is `unconditionalCode`, which every build compiles, and `mockCode`, which
	/// only builds in which its condition is active compile, from `importStatements`, each spelling the access level
	/// `importAccess` decides.
	/// - Parameter ownFilesReadByEarlierFile: What the module's own files say, once a file before this one of the same
	///   `fileHeaders(for:)` call read it; this file reads it when it needs it and no file before it did.
	private func imports(
		_ importStatements: [ImportStatement],
		building fulfillers: Set<FulfillerImports.Fulfiller>,
		forUnconditionalCode unconditionalCode: () -> String,
		mockCode: (code: () -> String, condition: String)?,
		ownFilesRead ownFilesReadByEarlierFile: inout OwnFilesRead?,
	) async -> String {
		let fulfillersToImport = FulfillerImports.fulfillers(among: fulfillers, notMadeVisibleBy: importStatements, emittingModuleName: emittingModule?.identity.moduleName)
		let ownFilesRead: OwnFilesRead?
		if fulfillersToImport.isEmpty {
			ownFilesRead = nil
		} else if let ownFilesReadByEarlierFile {
			ownFilesRead = ownFilesReadByEarlierFile
		} else {
			let read = await ownFilesReadNow()
			ownFilesReadByEarlierFile = read
			ownFilesRead = read
		}
		let fulfillerImportStatements = ownFilesRead.map { FulfillerImports.importStatements(for: fulfillersToImport, ownFiles: $0.ownFiles) } ?? []
		let moduleNamesImportedForFulfillers = Set(fulfillerImportStatements.map(\.moduleName))
		// The compiler compares each import with those of every file of the module, including the files SafeDI read nothing
		// of, so an import added for a fulfiller takes account of what those spell. Only that import does: nothing else
		// about the generated file changes for what a file that declares no SafeDI content spells.
		let moduleNamesSpellingOwnFilesLevels = moduleNamesImportedForFulfillers.filter { ownFilesRead?.ownFiles.levelsByModuleName[$0] != nil }
		// An import's level is the generated file's to decide, so imports that differ only in level are one.
		let importStatementsByModuleName = (importStatements + fulfillerImportStatements).reduce(into: [String: Set<ImportStatement>]()) { partialResult, importStatement in
			partialResult[importStatement.moduleName, default: []].insert(importStatement.withoutAccessLevel)
		}
		let namedTypes: GeneratedImportAccess.FileNamedTypes? = if importAccess.spellsAccessLevels || !moduleNamesSpellingOwnFilesLevels.isEmpty {
			GeneratedImportAccess.FileNamedTypes(
				unconditional: importAccess.namedTypes(inGeneratedCode: unconditionalCode()),
				underMockCondition: mockCode.map { mockCode in (mockCode.condition, importAccess.namedTypes(inGeneratedCode: mockCode.code())) },
			)
		} else {
			nil
		}
		let importedModuleNames = Set(importStatementsByModuleName.keys)
		let typeImportsByModuleName = FulfillerImports.typeImports(for: fulfillers)
		return importStatementsByModuleName
			.flatMap { moduleName, importStatements in
				// A module imported whole in several ways is imported the way that asks for least: without
				// attributes if any file imports it so, and otherwise with the attributes that sort first,
				// which puts `@testable`, an error where the module is not built for testing, after the others.
				// A whole-module import added for a fulfiller stands beside the by-type imports files spell, whose
				// attributes it lacks, and which can tell their types from those of the same names in other modules.
				let writtenImportStatements = if !moduleNamesImportedForFulfillers.contains(moduleName),
				                                 let wholeModuleImport = importStatements
				                                 	.filter({ $0.kind.isEmpty && $0.type.isEmpty })
				                                 	.min(by: { $0.attributeToGenerate < $1.attributeToGenerate })
				{
					[wholeModuleImport]
				} else {
					Array(importStatements)
				}
				let moduleImportAccess = moduleNamesSpellingOwnFilesLevels.contains(moduleName) ? ownFilesRead?.importAccess ?? importAccess : importAccess
				// Every import of one module in a file spells the same level, as the compiler requires.
				let spelling: GeneratedImportAccess.Spelling = if moduleImportAccess.spellsAccessLevels, let namedTypes {
					moduleImportAccess.spelling(
						ofImportOf: moduleName,
						isExported: writtenImportStatements.contains(where: \.isExported),
						namedTypes: namedTypes,
						importedModuleNames: importedModuleNames,
					)
				} else {
					.noLevel
				}
				let typeImports = typeImportsByModuleName[moduleName.spelledWithoutBackticks] ?? []
				guard !typeImports.isEmpty, let wholeModuleImport = writtenImportStatements.first(where: \.type.isEmpty) else {
					return writtenImportStatements.map { spelling.source(of: $0, and: []) }
				}
				return writtenImportStatements.map { importStatement in
					// A type is imported by itself beside the whole module, whose import shows that the file can have it.
					spelling.source(of: importStatement, and: importStatement == wholeModuleImport ? typeImports.map { $0.beside(wholeModuleImport) } : [])
				}
			}
			.sorted()
			.joined(separator: "\n")
	}

	/// What the module's own files say, and how an import added for a fulfiller spells its level given that.
	private struct OwnFilesRead {
		let ownFiles: FulfillerImports.OwnFiles
		let importAccess: GeneratedImportAccess
	}

	/// What the module's own files say, read when a generated file would gain an import apart from a type of the module that
	/// shadows the fulfiller, which only this read can find.
	private func ownFilesReadNow() async -> OwnFilesRead {
		let ownFiles = await readOwnFiles?() ?? FulfillerImports.OwnFiles(typeNames: [], importStatements: [])
		return OwnFilesRead(ownFiles: ownFiles, importAccess: importAccessSpellingOwnLevels(ownFiles.levelsByModuleName))
	}

	/// A collection of `@Instantiable`-decorated types that are at the roots of their respective dependency trees.
	lazy var rootInstantiables: Set<TypeDescription> = ownsRoots ? Self.roots(among: typeDescriptionToFulfillingInstantiableMap) : []

	/// A collection of `@Instantiable`-decorated types that are instantiated by at least one other
	/// `@Instantiable`-decorated type or do not explicitly receive dependencies, including those reached only beneath
	/// a seam another module declares.
	lazy var reachableTypeDescriptions: Set<TypeDescription> = typesReachable(fromRoots: validatedRootInstantiables)
}

// MARK: - Instantiable

extension Instantiable {
	/// The type the extension this declaration is inside extends – the type enclosing the outermost type declaration of
	/// its file, which is directly inside the extension – or, for an `@Instantiable` extension, the type it declares; `nil`
	/// for a declaration outside every extension.
	var extendedType: TypeDescription? {
		// The extended type is the one the declaring module's declarations name, as its own name there records it.
		let declaredType = declaredName ?? concreteInstantiable
		return if declarationType.isExtension {
			declaredType
		} else if enclosingExtensionAccess != nil {
			(0...enclosingTypeAccess.count).reduce(declaredType as TypeDescription?) { type, _ in type?.popNested }
		} else {
			nil
		}
	}
}

// MARK: - Dependency

extension Dependency {
	var isInstantiated: Bool {
		switch source {
		case .instantiated:
			true
		case .aliased, .forwarded, .received:
			false
		}
	}

	var isForwarded: Bool {
		switch source {
		case .forwarded:
			true
		case .aliased, .instantiated, .received:
			false
		}
	}

	/// Whether the dependency can close a dependency cycle through the property it is fulfilled by. A forwarded
	/// dependency cannot: it is an argument of the `Instantiator` that builds its type. Nor can an `onlyIfAvailable`
	/// receive or alias: generation passes it `nil` while the property it receives is still being built, whatever
	/// kind of property that is, as it does when the property is the non-optional form of the one received.
	var canCloseDependencyCycle: Bool {
		switch source {
		case let .received(onlyIfAvailable),
		     let .aliased(_, _, onlyIfAvailable):
			!onlyIfAvailable
		case .instantiated:
			true
		case .forwarded:
			false
		}
	}
}

// MARK: - Set

extension Set<Property> {
	/// Whether the set contains `property` or, for an optional `property`, its non-optional form.
	func containsPropertyOrItsUnwrappedForm(_ property: Property) -> Bool {
		contains(property) || contains(property.asUnwrappedProperty)
	}
}

// MARK: - TypeDescription

extension TypeDescription {
	var leastQualifiedTypeDescription: TypeDescription {
		switch self {
		case let .nested(name, _, generics):
			.simple(name: name, generics: generics)
		case let .any(typeDescription),
		     let .implicitlyUnwrappedOptional(typeDescription),
		     let .optional(typeDescription),
		     let .some(typeDescription):
			typeDescription.leastQualifiedTypeDescription
		case .array,
		     .attributed,
		     .closure,
		     .composition,
		     .dictionary,
		     .hidden,
		     .metatype,
		     .simple,
		     .tuple,
		     .unknown,
		     .variadic,
		     .void:
			self
		}
	}
}

// MARK: - [Property: Property]

extension [Property: Property] {
	/// The lazily instantiated properties being instantiated, keyed by the constant each is validated as,
	/// with `declaredProperty` added when it is lazily instantiated.
	func recordingLazilyInstantiated(_ declaredProperty: Property) -> Self {
		guard declaredProperty.propertyType.isLazilyInstantiated else { return self }
		var lazilyInstantiatedDeclarations = self
		lazilyInstantiatedDeclarations[declaredProperty.asValidatedForDependencyCycles] = declaredProperty
		return lazilyInstantiatedDeclarations
	}
}
