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

import SafeDICore

/// Which of the modules beneath a module (`--transitive-module-info-file-path`) the module's run reads.
///
/// Dependency trees alone ask for a module beneath. The modules a build lists are read whole, as they always are, and
/// every module beneath that declares a type a tree needs and nothing read declares is read too, as if it were listed: the
/// run then generates code, or reports the error, that listing it gives, and the code imports the module. So the walk starts
/// at the module's own trees and at the root of every module read. A module with no tree of its own asks for nothing,
/// whatever the trees of the modules it lists.
///
/// At another module's seam the walk goes through the seam's tree, and a type the seam's module does not read is a hole: a
/// need of this run unless a seam between this run's tree and the hole fills it, which that seam's module does when it reads
/// a type that fulfills the hole. The run needs the fill and, to reach it, every type between its tree and the hole, since
/// a run builds a type's tree only through the declarations it read. Where the hole is one of a type that a seam between
/// fills another library's hole with, those include the types from that seam's call down to the hole it fills.
///
/// A root's tree that needs a type nothing read declares does not build, so reading for it can only fix the build or report
/// what a complete list reports. A seam's tree takes such a type as a builder, which is a hole and builds; reading for it does
/// what listing the module does, so the seam builds the type and its initializer stops taking that builder, or the run
/// reports the duplicate declaration a complete list reports. A mock takes what it cannot build as a parameter and asks for
/// nothing: reading a module for one could turn a build that passes into one that fails, in as many ways as SafeDI can reject
/// a mock. A mock builds what the list and the modules read for the trees declare.
///
/// The walk reads declarations as their modules wrote them, before normalization, which qualifies a nested type among the
/// declarations a run reads and so needs to know which those are. It follows what the generated code follows, without the
/// checks that report an unusable tree, so it can read a module no tree needs only where the tree would be rejected.
struct ModulesBeneathSelection {
	// MARK: Initialization

	/// - Parameters:
	///   - ownModule: The module the run generates code for.
	///   - listedFiles: The module info files the build lists.
	///   - references: The entries the references of the listed files' views resolve to.
	init(ownModule: ModuleInfo, listedFiles: [ModuleInfoFile], references: ResolvedModuleReferences) {
		for declaration in read(ownModule.instantiables, isOwn: true) where declaration.instantiable.isRoot || declaration.instantiable.generatesDependencyTree {
			startingVisits.append(Visit(declaration: declaration, walk: .tree))
		}
		guard !startingVisits.isEmpty else { return }
		for listedFile in listedFiles {
			read(listedFile)
			otherModules.add(listedFile, viewing: references.entries(of: listedFile.view))
		}
	}

	// MARK: Internal

	/// Whether the module's trees reach, through a seam of one of `listedFiles`, a seam that no listed file's module declares
	/// and whose signature takes a builder: the walk over the modules beneath then needs that seam's tree, which its module's
	/// projection does not hold, so the run reads the files beneath whole without opening a projection. It is known from the
	/// listed files alone, each of which names such seams its module calls (`ModuleInfoFile.typesOfCalledSeamsTakingABuilder`).
	///
	/// It decides only which files the run opens first. A run that finds none here and still needs a tree that a projection
	/// leaves out, one reached through a plain type of a module not listed, learns so from the walk itself
	/// (`ModuleProjectionInsufficiency`) and reads the files then.
	static func reachesSeamBeneathThatTakesABuilder(ownModule: ModuleInfo, listedFiles: [ModuleInfoFile]) -> Bool {
		guard listedFiles.contains(where: { !$0.typesOfCalledSeamsTakingABuilder.isEmpty }) else { return false }
		var selection = ModulesBeneathSelection(ownModule: ownModule, listedFiles: listedFiles, references: ResolvedModuleReferences(entriesByModuleName: [:]))
		for listedFile in listedFiles {
			selection.typesOfCalledSeamsTakingABuilderByModuleName[listedFile.moduleName] = Set(listedFile.typesOfCalledSeamsTakingABuilder)
		}
		do {
			_ = try selection.reachesTypeNothingReadDeclares()
			return false
		} catch {
			return true
		}
	}

	/// The modules beneath a module, without those the build lists, as the selection reads them: the index of each module's
	/// declared types, which it reads for every module, and the module's info file, which it opens only for a module it reads.
	struct ModulesBeneath {
		/// The index of each module beneath.
		let declaredTypes: [ModuleDeclaredTypes]
		/// The module info file of the module beneath whose index is at the position given, read without its view, so it
		/// carries no declarations of other modules.
		let file: (Int) throws -> ModuleInfoFile
	}

	/// Whether the module's trees reach a type that nothing read so far declares: whether the files of the modules beneath
	/// are opened at all.
	/// - Throws: `ModuleProjectionInsufficiency` when the walk enters the tree of a seam whose module the run read a
	///   projection of and whose stored signature takes a builder.
	func reachesTypeNothingReadDeclares() throws(ModuleProjectionInsufficiency) -> Bool {
		var walkState = WalkState()
		return try walk(resuming: &walkState).reachesTypeNothingReadDeclares
	}

	/// The indices of those of `files` that declare what the module's trees need.
	///
	/// Works in rounds: a whole walk over what has been read names the files it wants, and only then are they read, so that
	/// what a round wants follows from the graph alone and never from the order of a walk. Each round resumes the walk
	/// before it rather than walking again from the trees, so a chain of modules each round reaches one more of costs one
	/// walk in all: what a round reads only adds declarations, so every visit an earlier round made stays one this round's
	/// walk would make, and only the dependencies that found no declaration are looked up again. The one exception is a
	/// read that declares a type more qualified than the one a dependency was found as, which a walk from the trees would
	/// find instead; the round then walks again from the trees.
	///
	/// It reads the declarations only of the modules it reads, and otherwise their indices alone (`ModuleDeclaredTypes`), so
	/// the bytes of a file it does not read cannot change what the run writes. Inside another module's seam the walk looks
	/// declarations up among the modules that seam's run read (`OtherModules`), whose entries the views of the files the
	/// build lists carry: every module beneath is in the closure of a listed module, whose view holds each seam module of
	/// that closure and the modules that module's run read.
	/// - Parameter modulesBeneath: The modules beneath, without those the build lists.
	/// - Throws: When the file of a module the selection reads cannot be read, and as `reachesTypeNothingReadDeclares()`
	///   throws.
	mutating func indicesOfFilesToRead(among modulesBeneath: ModulesBeneath) throws -> Set<Int> {
		for (index, declaredTypes) in modulesBeneath.declaredTypes.enumerated() {
			for declaredType in declaredTypes.declaredTypes {
				fileIndicesDeclaringType[declaredType, default: []].insert(index)
			}
		}
		var indicesRead = Set<Int>()
		var walkState = WalkState()
		var indicesToRead = try walk(resuming: &walkState).fileIndicesToRead
		while !indicesToRead.isEmpty {
			for index in indicesToRead.sorted() {
				let file = try modulesBeneath.file(index)
				otherModules.add(file, viewing: [])
				read(file)
			}
			indicesRead.formUnion(indicesToRead)
			indicesToRead = try walk(resuming: &walkState).fileIndicesToRead
		}
		return indicesRead
	}

	// MARK: Private

	/// A production declaration the walk can reach.
	private struct Declaration {
		let instantiable: Instantiable
		let isOwn: Bool
	}

	/// How a tree follows a declaration's dependencies.
	private enum Walk: Hashable {
		/// As far as the first seam another module generates.
		case tree
		/// The tree of a seam another module generates, over the declarations that module's run read.
		case treeOfSeam(generatedByModuleNamed: String)
	}

	/// A type the tree of a seam another module generates instantiates and that module's run does not read.
	private struct Hole {
		/// The visit of the declaration whose dependency it is.
		let ownerKey: Visit.Key
		/// The types that would fulfill it, most qualified first.
		let types: [TypeDescription]
	}

	/// A step of a route from the type whose dependency on a seam makes the call that fills a hole to the type that fills it. The
	/// types between the call and the hole aren't on the route itself.
	private struct FillStep: Hashable {
		let callerKey: Visit.Key
		let fillKey: Visit.Key
	}

	/// How a hole is reached from the trees this run generates.
	private struct Routes {
		/// The visits on every route from one of those trees on which no seam fills the hole.
		let keysFromThisRunsTrees: Set<Visit.Key>
		/// The fill of each seam that fills the hole on a route.
		let fillsOfSeamsBetween: [(visit: Visit, callerKey: Visit.Key)]
		/// The visits after each visit on a route to the hole, whether or not a seam fills it there.
		let calleesOfKeys: [Visit.Key: [Visit.Key]]
		/// The visits whose seam's module fills the hole.
		let keysFilledBySeam: Set<Visit.Key>
	}

	private struct Visit {
		let declaration: Declaration
		let walk: Walk

		struct Key: Hashable {
			let concreteType: TypeDescription
			let walk: Walk
		}

		var key: Key {
			Key(concreteType: declaration.instantiable.concreteInstantiable, walk: walk)
		}

		/// The walk that follows the declaration's dependencies: a seam of another module is built by that module, unless no
		/// module is known to generate it, so every tree builds it inline.
		var walkOfDependencies: Walk {
			guard declaration.instantiable.generatesDependencyTree,
			      !declaration.isOwn,
			      let moduleName = declaration.instantiable.moduleName
			else { return walk }
			return .treeOfSeam(generatedByModuleNamed: moduleName)
		}
	}

	/// What a run knows of other modules from the module info files it opens and the views they carry, which it need not
	/// read: the declarations of the modules whose seams a walk can reach and of the modules those read. A module joins at
	/// most once, its first source winning, so which of its sources a lookup reads decides nothing.
	private struct OtherModules {
		mutating func add(_ file: ModuleInfoFile, viewing viewedEntries: [ViewedModuleEntry]) {
			moduleNamesReadWhole.insert(file.moduleName)
			moduleNamesReadByModuleName[file.moduleName] = Set(file.dependencyModuleNames + [file.moduleName])
			add(moduleNamed: file.moduleName, instantiables: file.instantiables)
			for identity in file.view.moduleGraph {
				moduleNamesReadByModuleName[identity.moduleName] = Set(identity.dependencyModuleNames + [identity.moduleName])
			}
			for viewed in viewedEntries {
				add(moduleNamed: viewed.entry.moduleName, instantiables: viewed.entry.instantiables)
				if let seamTypesTakingNoBuilder = viewed.projectedSeamTypesTakingNoBuilder, projectedSeamTypesTakingNoBuilderByModuleName[viewed.entry.moduleName] == nil, !moduleNamesReadWhole.contains(viewed.entry.moduleName) {
					projectedSeamTypesTakingNoBuilderByModuleName[viewed.entry.moduleName] = seamTypesTakingNoBuilder
				}
			}
		}

		/// Where the entry of the module named `moduleName` is a projection, which holds only the declarations other
		/// modules can name, the seams of the module whose stored signature takes no builder; `nil` otherwise.
		func projectedSeamTypesTakingNoBuilder(ofModuleNamed moduleName: String) -> Set<TypeDescription>? {
			projectedSeamTypesTakingNoBuilderByModuleName[moduleName]
		}

		/// Whether one of the modules added declares one of `types` in production.
		func declare(anyOf types: [TypeDescription]) -> Bool {
			types.contains { productionDeclarationsByType[$0] != nil }
		}

		/// The production declaration of the first of `types` that one of the modules the run of the module named
		/// `moduleName` read declares. That run rejected two of them, so which is found decides nothing.
		func declaration(amongTypes types: [TypeDescription], readByRunOfModuleNamed moduleName: String) -> Declaration? {
			let moduleNamesRead = moduleNamesReadByModuleName[moduleName, default: []]
			return types.lazy.compactMap { type in
				productionDeclarationsByType[type]?.first { moduleNamesRead.contains($0.moduleName) }.map { productionDeclarations[$0.index] }
			}.first
		}

		private var moduleNamesReadByModuleName = [String: Set<String>]()
		/// The modules whose files were added whole.
		private var moduleNamesReadWhole = Set<String>()
		private var projectedSeamTypesTakingNoBuilderByModuleName = [String: Set<TypeDescription>]()
		/// Each production declaration of the modules added, once, which `productionDeclarationsByType` indexes, so that a
		/// declaration of several types is held once.
		private var productionDeclarations = [Declaration]()
		private var productionDeclarationsByType = [TypeDescription: [(moduleName: String, index: Int)]]()
		private var moduleNamesAdded = Set<String>()

		private mutating func add(moduleNamed moduleName: String, instantiables: [Instantiable]) {
			guard moduleNamesAdded.insert(moduleName).inserted else { return }
			for instantiable in instantiables where !instantiable.mockOnly {
				let index = productionDeclarations.count
				productionDeclarations.append(Declaration(instantiable: instantiable, isOwn: false))
				for instantiableType in instantiable.instantiableTypes {
					productionDeclarationsByType[instantiableType, default: []].append((moduleName: moduleName, index: index))
				}
			}
		}
	}

	private var startingVisits = [Visit]()
	/// Each production declaration read so far, which `declarationIndicesByType` indexes, so that a declaration of several
	/// types is held once.
	private var declarationsRead = [Declaration]()
	/// The index in `declarationsRead` of the production declaration read so far of each type.
	private var declarationIndicesByType = [TypeDescription: Int]()
	private var fileIndicesDeclaringType = [TypeDescription: Set<Int>]()
	private var otherModules = OtherModules()
	/// Of each module a build lists, `ModuleInfoFile.typesOfCalledSeamsTakingABuilder`, while the modules those seams belong to
	/// are not known; empty once the references of the listed files are resolved.
	private var typesOfCalledSeamsTakingABuilderByModuleName = [String: Set<TypeDescription>]()

	/// Records the declarations of another module's `file` as read. A root another module declares is validated by every
	/// run that reads it, as that module's run validates it, so its tree is walked too.
	private mutating func read(_ file: ModuleInfoFile) {
		for declaration in read(file.instantiables, isOwn: false) where declaration.instantiable.isRoot {
			startingVisits.append(Visit(declaration: declaration, walk: .tree))
		}
	}

	/// Records the production declarations among `instantiables` as read, the first read of a type winning: a second is a
	/// duplicate, which the run reports, so which is walked decides nothing.
	/// - Returns: Each of them as a declaration, in the order given.
	private mutating func read(_ instantiables: [Instantiable], isOwn: Bool) -> [Declaration] {
		instantiables.filter { !$0.mockOnly }.map { instantiable in
			let declaration = Declaration(instantiable: instantiable, isOwn: isOwn)
			let index = declarationsRead.count
			declarationsRead.append(declaration)
			for instantiableType in instantiable.instantiableTypes where declarationIndicesByType[instantiableType] == nil {
				declarationIndicesByType[instantiableType] = index
			}
			return declaration
		}
	}

	/// What a walk has visited and found, which the next round's walk resumes from.
	private struct WalkState {
		var visitsToMake = [Visit]()
		var visitedKeys = Set<Visit.Key>()
		var callersOfVisits = [Visit.Key: Set<Visit.Key>]()
		var holes = [Hole]()
		/// The holes, by their index in `holes`, that each seam between this run's trees and a hole fills.
		var holesFilledByStep = [FillStep: Set<Int>]()
		/// Of `startingVisits`, how many the walk has started from.
		var startingVisitCount = 0
		/// Of `declarationsRead`, how many the walk has checked against `typesQualifyingFoundTypes`.
		var checkedDeclarationCount = 0
		/// Each dependency of a visit made that no declaration read yet fulfills, by the visit and the types that would
		/// fulfill it, most qualified first.
		var dependenciesFoundUndeclared = [(visit: Visit, types: [TypeDescription])]()
		/// The types more qualified than the one a dependency or a hole's fill was found as, which nothing read declared
		/// when it was found: a read that declares one makes a walk from the trees find that type instead.
		var typesQualifyingFoundTypes = Set<TypeDescription>()
	}

	/// Visits everything the module's trees reach over what has been read, with an explicit stack, since a dependency tree
	/// can be as deep as the module has types, resuming from `walkState`, which a walk over what was read before left. Reads
	/// nothing: it says which files of the modules beneath declare a type it reaches that nothing read declares, or that
	/// stands between its trees and a hole they fill.
	///
	/// Holes are settled when nothing is left to walk, since a fill's tree can reach another hole, or another route to one.
	///
	/// Inside the tree of a seam whose module it read a projection of, which holds only what other modules can name, it
	/// walks nothing: where the seam's stored signature takes no builder, the seam's module read every type the tree
	/// builds and filled every hole beneath it, so no hole beneath reaches this run; elsewhere it throws. So it does, before
	/// the references of the listed files are resolved, at a seam that takes a builder and no listed file declares
	/// (`reachesSeamBeneathThatTakesABuilder(ownModule:listedFiles:)`).
	private func walk(resuming walkState: inout WalkState) throws(ModuleProjectionInsufficiency) -> (reachesTypeNothingReadDeclares: Bool, fileIndicesToRead: Set<Int>) {
		// A type recorded as more qualified was declared by nothing read when it was recorded, so only the declarations read
		// since the last walk can declare one, and a round costs what it read.
		let declarationsReadSinceLastWalk = declarationsRead[walkState.checkedDeclarationCount...]
		if declarationsReadSinceLastWalk.contains(where: { $0.instantiable.instantiableTypes.contains(where: walkState.typesQualifyingFoundTypes.contains) }) {
			walkState = WalkState()
		}
		walkState.checkedDeclarationCount = declarationsRead.count
		walkState.visitsToMake += startingVisits[walkState.startingVisitCount...]
		walkState.startingVisitCount = startingVisits.count
		var reachesTypeNothingReadDeclares = false
		var fileIndicesToRead = Set<Int>()
		var stepsToHolesThisRunFills = [FillStep]()
		let dependenciesFoundUndeclared = walkState.dependenciesFoundUndeclared
		walkState.dependenciesFoundUndeclared = []
		for (visit, types) in dependenciesFoundUndeclared {
			visitDependency(ofTypes: types, of: visit, walkingFrom: visit.walkOfDependencies, walkState: &walkState, reachesTypeNothingReadDeclares: &reachesTypeNothingReadDeclares, fileIndicesToRead: &fileIndicesToRead)
		}
		var foundFillStep = false
		repeat {
			foundFillStep = false
			stepsToHolesThisRunFills = []
			while let visit = walkState.visitsToMake.popLast() {
				guard walkState.visitedKeys.insert(visit.key).inserted else { continue }
				let instantiable = visit.declaration.instantiable
				let walk = visit.walkOfDependencies
				if case let .treeOfSeam(moduleName) = walk,
				   let seamTypesTakingNoBuilder = otherModules.projectedSeamTypesTakingNoBuilder(ofModuleNamed: moduleName)
				{
					guard instantiable.generatesDependencyTree, visit.walk != walk, seamTypesTakingNoBuilder.contains(instantiable.concreteInstantiable) else {
						throw ModuleProjectionInsufficiency(moduleName: moduleName)
					}
					continue
				}
				for dependency in instantiable.dependencies where dependency.isInstantiated {
					// Most qualified first, as the compiler searches for the type where the declaration spells it.
					let types = TypeDescription.nestedOptions(
						referencedType: dependency.asInstantiatedType,
						within: instantiable.concreteInstantiable,
					)
					if case let .treeOfSeam(moduleName) = walk {
						if let declaration = otherModules.declaration(amongTypes: types, readByRunOfModuleNamed: moduleName) {
							let callee = Visit(declaration: declaration, walk: walk)
							walkState.callersOfVisits[callee.key, default: []].insert(visit.key)
							walkState.visitsToMake.append(callee)
						} else if let typesTakingABuilder = typesOfCalledSeamsTakingABuilderByModuleName[moduleName], types.contains(where: typesTakingABuilder.contains) {
							throw ModuleProjectionInsufficiency(moduleName: moduleName)
						} else {
							walkState.holes.append(Hole(ownerKey: visit.key, types: types))
						}
					} else {
						visitDependency(ofTypes: types, of: visit, walkingFrom: walk, walkState: &walkState, reachesTypeNothingReadDeclares: &reachesTypeNothingReadDeclares, fileIndicesToRead: &fileIndicesToRead)
					}
				}
			}
			for (holeIndex, hole) in walkState.holes.enumerated() {
				guard otherModules.declare(anyOf: hole.types) || hole.types.contains(where: { declarationIndicesByType[$0] != nil }) else {
					// Nothing fills the hole on any route, and a tree of this run leads to each visit, so the hole is open there.
					// Walking back from each such hole costs the holes times the visits above them.
					reachesTypeNothingReadDeclares = true
					fileIndicesToRead.formUnion(hole.types.lazy.compactMap { fileIndicesDeclaringType[$0] }.first ?? [])
					continue
				}
				let routes = routes(to: hole, callersOfVisits: walkState.callersOfVisits)
				for fill in routes.fillsOfSeamsBetween {
					walkState.callersOfVisits[fill.visit.key, default: []].insert(fill.callerKey)
					if walkState.holesFilledByStep[FillStep(callerKey: fill.callerKey, fillKey: fill.visit.key), default: []].insert(holeIndex).inserted {
						foundFillStep = true
					}
					walkState.visitsToMake.append(fill.visit)
				}
				guard !routes.keysFromThisRunsTrees.isEmpty else { continue }
				if let fill = declaration(amongTypes: hole.types, recordingMoreQualifiedTypesIn: &walkState.typesQualifyingFoundTypes) {
					walkState.visitsToMake.append(Visit(declaration: fill, walk: .tree))
					stepsToHolesThisRunFills += fillSteps(among: routes.keysFromThisRunsTrees, on: routes, walkState: walkState)
					for key in routes.keysFromThisRunsTrees where declarationIndicesByType[key.concreteType] == nil {
						reachesTypeNothingReadDeclares = true
						fileIndicesToRead.formUnion(fileIndicesDeclaringType[key.concreteType] ?? [])
					}
				} else {
					reachesTypeNothingReadDeclares = true
					fileIndicesToRead.formUnion(hole.types.lazy.compactMap { fileIndicesDeclaringType[$0] }.first ?? [])
				}
			}
			walkState.visitsToMake.removeAll { walkState.visitedKeys.contains($0.key) }
			// A step found can lead to a hole judged before it, so the last round is one that finds nothing new.
		} while !walkState.visitsToMake.isEmpty || foundFillStep
		for key in keysOnRoutesToHoles(filledAt: stepsToHolesThisRunFills, walkState: walkState) where declarationIndicesByType[key.concreteType] == nil {
			reachesTypeNothingReadDeclares = true
			fileIndicesToRead.formUnion(fileIndicesDeclaringType[key.concreteType] ?? [])
		}
		return (reachesTypeNothingReadDeclares: reachesTypeNothingReadDeclares, fileIndicesToRead: fileIndicesToRead)
	}

	/// Visits the declaration read of the first of `types` that one declares, a dependency of `visit`, or records the
	/// dependency as found undeclared, with the files that declare it.
	private func visitDependency(
		ofTypes types: [TypeDescription],
		of visit: Visit,
		walkingFrom walk: Walk,
		walkState: inout WalkState,
		reachesTypeNothingReadDeclares: inout Bool,
		fileIndicesToRead: inout Set<Int>,
	) {
		if let declaration = declaration(amongTypes: types, recordingMoreQualifiedTypesIn: &walkState.typesQualifyingFoundTypes) {
			walkState.visitsToMake.append(Visit(declaration: declaration, walk: walk))
		} else {
			reachesTypeNothingReadDeclares = true
			fileIndicesToRead.formUnion(types.lazy.compactMap { fileIndicesDeclaringType[$0] }.first ?? [])
			walkState.dependenciesFoundUndeclared.append((visit: visit, types: types))
		}
	}

	/// The steps from a visit among `keys` to the type that a seam it calls fills a hole with, on `routes`.
	private func fillSteps(among keys: Set<Visit.Key>, on routes: Routes, walkState: WalkState) -> [FillStep] {
		keys.flatMap { key in
			routes.calleesOfKeys[key, default: []].map { FillStep(callerKey: key, fillKey: $0) }
		}.filter { walkState.holesFilledByStep[$0] != nil }
	}

	/// The visits between the call that makes each of `steps` and the holes the step fills. Where a seam's fill has a hole of
	/// its own, a run fills that one only if it reads every type down to it: those above the seam's call, those between the
	/// call and the hole that the seam fills, and those of the fill. A hole that a fill's own tree reaches can itself be
	/// filled that way, so each step found is followed in turn.
	///
	/// Each step is followed once, and each hole's routes are found once and each of their visits taken once, however many
	/// seams fill the hole, so it costs no more than judging those holes once does.
	private func keysOnRoutesToHoles(filledAt steps: [FillStep], walkState: WalkState) -> Set<Visit.Key> {
		var keysBetween = Set<Visit.Key>()
		var stepsFollowed = Set<FillStep>()
		var stepsToFollow = steps
		var filledHolesByIndex = [Int: (routes: Routes, keysReached: Set<Visit.Key>)]()
		while let step = stepsToFollow.popLast() {
			guard stepsFollowed.insert(step).inserted else { continue }
			for holeIndex in walkState.holesFilledByStep[step, default: []] {
				let routes: Routes
				var keysReached: Set<Visit.Key>
				if let filledHole = filledHolesByIndex.removeValue(forKey: holeIndex) {
					(routes, keysReached) = filledHole
				} else {
					routes = self.routes(to: walkState.holes[holeIndex], callersOfVisits: walkState.callersOfVisits)
					keysReached = []
				}
				let keysFound = Self.keys(from: routes.calleesOfKeys[step.callerKey, default: []], on: routes.calleesOfKeys, except: routes.keysFilledBySeam, addingTo: &keysReached)
				GenerationWork.record(keysFound.count, by: .walkingToPlacesThatSeamsFill)
				keysBetween.formUnion(keysFound)
				stepsToFollow += fillSteps(among: keysFound.union([step.callerKey]), on: routes, walkState: walkState)
				filledHolesByIndex[holeIndex] = (routes: routes, keysReached: keysReached)
			}
		}
		return keysBetween
	}

	/// `keys` and every visit after them that `keysReached` lacks, without those of `keysLeftOut` and what only they lead to,
	/// which it adds to `keysReached`.
	private static func keys(
		from keys: [Visit.Key],
		on calleesOfKeys: [Visit.Key: [Visit.Key]],
		except keysLeftOut: Set<Visit.Key>,
		addingTo keysReached: inout Set<Visit.Key>,
	) -> Set<Visit.Key> {
		var keysFound = Set<Visit.Key>()
		var keysToWalk = keys
		while let key = keysToWalk.popLast() {
			guard !keysLeftOut.contains(key), keysReached.insert(key).inserted else { continue }
			keysFound.insert(key)
			keysToWalk += calleesOfKeys[key, default: []]
		}
		return keysFound
	}

	/// How `hole` is reached, walking back from its owner through the callers of each visit.
	private func routes(
		to hole: Hole,
		callersOfVisits: [Visit.Key: Set<Visit.Key>],
	) -> Routes {
		var fillsOfSeamsBetween = [(visit: Visit, callerKey: Visit.Key)]()
		var keysWalked = Set<Visit.Key>()
		var keysFilledBySeam = Set<Visit.Key>()
		var calleesOfKeys = [Visit.Key: [Visit.Key]]()
		var keysInThisRunsTrees = [Visit.Key]()
		var keysToWalk = [hole.ownerKey]
		while let key = keysToWalk.popLast() {
			guard keysWalked.insert(key).inserted else { continue }
			guard case let .treeOfSeam(moduleName) = key.walk else {
				keysInThisRunsTrees.append(key)
				continue
			}
			if let fill = otherModules.declaration(amongTypes: hole.types, readByRunOfModuleNamed: moduleName) {
				fillsOfSeamsBetween.append((visit: Visit(declaration: fill, walk: key.walk), callerKey: key))
				keysFilledBySeam.insert(key)
			} else {
				for callerKey in callersOfVisits[key, default: []] {
					calleesOfKeys[callerKey, default: []].append(key)
					keysToWalk.append(callerKey)
				}
			}
		}
		// Forward again from this run's trees, since a route walked back can end at a seam that fills the hole.
		var keysReached = Set<Visit.Key>()
		let keysFromThisRunsTrees = Self.keys(from: keysInThisRunsTrees, on: calleesOfKeys, except: keysFilledBySeam, addingTo: &keysReached)
		GenerationWork.record(keysWalked.count, by: .walkingBackFromPlacesBeneath)
		return Routes(keysFromThisRunsTrees: keysFromThisRunsTrees, fillsOfSeamsBetween: fillsOfSeamsBetween, calleesOfKeys: calleesOfKeys, keysFilledBySeam: keysFilledBySeam)
	}

	/// The declaration read of the first of `types` that one declares, recording each type before it in
	/// `moreQualifiedTypes`.
	private func declaration(amongTypes types: [TypeDescription], recordingMoreQualifiedTypesIn moreQualifiedTypes: inout Set<TypeDescription>) -> Declaration? {
		guard let position = types.firstIndex(where: { declarationIndicesByType[$0] != nil }),
		      let index = declarationIndicesByType[types[position]]
		else { return nil }
		moreQualifiedTypes.formUnion(types[..<position])
		return declarationsRead[index]
	}
}

extension Dependency {
	/// Whether a tree builds the dependency. A tree is handed what it receives and what is forwarded to it, from an ancestor
	/// that instantiates it or from outside the tree.
	fileprivate var isInstantiated: Bool {
		switch source {
		case .instantiated:
			true
		case .aliased, .forwarded, .received:
			false
		}
	}
}
