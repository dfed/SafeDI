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

extension DependencyTreeGenerator {
	/// Whether two types make a value that a third receives, a type receives a value that its app needn't have, a place may stay empty, or a
	/// type leads back to itself: without any of these, every type gets the one value there is.
	/// - Parameter instantiables: What builds each type.
	private static func isAnyValueMadeOnTwoWays(among instantiables: [TypeDescription: Instantiable]) -> Bool {
		struct Made: Hashable {
			let label: String
			let type: Int
			let isBuilder: Bool
		}
		var numberByType = [TypeDescription: Int]()
		func number(of type: TypeDescription) -> Int {
			let built = type.unwrapped.asInstantiatedType.unwrapped.asInstantiatedType.withoutAny
			let next = numberByType.count
			let concrete = instantiables[built]?.concreteInstantiable ?? built
			if let number = numberByType[concrete] {
				return number
			} else {
				numberByType[concrete] = next
				return next
			}
		}
		func made(_ property: Property) -> Made {
			Made(label: property.label, type: number(of: property.typeDescription), isBuilder: property.propertyType.isAnyInstantiator)
		}
		var makerByValue = [Made: Int]()
		var madeTwice = Set<Made>()
		var received = Set<Made>()
		var receivedOptionally = Set<Made>()
		var typesOfOptionalPlaces = Set<TypeDescription>()
		var typesSeen = Set<Int>()
		var edges = [(from: Int, to: Int)]()
		for instantiable in instantiables.values {
			let type = number(of: instantiable.concreteInstantiable)
			guard typesSeen.insert(type).inserted else { continue }
			for dependency in instantiable.dependencies {
				let value = made(dependency.property)
				let isOptional = dependency.property.typeDescription.isOptional
				switch dependency.source {
				case let .instantiated(fulfillingType, _):
					let built = fulfillingType.map { number(of: $0) } ?? value.type
					if isOptional {
						let typeOfPlace = BodySteps.Dependency.typeBuilt(of: dependency.property.typeDescription)
						guard instantiables[typeOfPlace] == nil else { return true }
						typesOfOptionalPlaces.insert(typeOfPlace)
					}
					edges.append((type, built))
				case .received, .aliased:
					let read = if case let .aliased(property, _, _) = dependency.source {
						made(property)
					} else {
						value
					}
					received.insert(read)
					if isOptional {
						receivedOptionally.insert(read)
					}
					if case .received = dependency.source {
						continue
					}
				case .forwarded:
					break
				}
				if let maker = makerByValue.updateValue(type, forKey: value), maker != type {
					madeTwice.insert(value)
				}
			}
		}
		if !madeTwice.isDisjoint(with: received) || receivedOptionally.contains(where: { makerByValue[$0] != nil })
			|| !typesOfOptionalPlaces.isEmpty && typesToldApartByModule(among: instantiables).values.contains(where: { !$0.isDisjoint(with: typesOfOptionalPlaces) })
		{
			return true
		}
		// Taking away, again and again, the types that build nothing leaves those that lead to a loop.
		var waitsFor = [Int](repeating: 0, count: numberByType.count)
		var builders = [[Int]](repeating: [], count: numberByType.count)
		for edge in edges {
			waitsFor[edge.from] += 1
			builders[edge.to].append(edge.from)
		}
		var free = waitsFor.indices.filter { waitsFor[$0] == 0 }
		var taken = 0
		while let type = free.popLast() {
			taken += 1
			for builder in builders[type] {
				waitsFor[builder] -= 1
				if waitsFor[builder] == 0 {
					free.append(builder)
				}
			}
		}
		return taken < waitsFor.count
	}

	/// What following the values of the app's roots found (`LoopValueWalk`).
	struct FollowedValues {
		/// The roots whose fills' findings aren't true: every type beneath them gets the value of the nearest type above it.
		var rootsProvenRight = Set<Int>()
		/// The values that the code of the roots would hand on wrongly, without an error of another kind that says so.
		var wrongValues = [LoopValueWalk.WrongValue]()
		/// The roots, by their positions, whose values weren't followed to the end, each with why. The run warns about them.
		var rootsNotFollowed = [Int: LoopValueWalk.ReasonNotFollowed]()
		/// Whether the values of every root were followed to the end, and none is wrong.
		var areAllRight = false
		/// What the run read, with the declarations of the modules that its list leaves out wherever these were asked for. Everything that
		/// judges the app's values, or says something of them, reads this one list.
		var declarations: SeamResolution.VisibleDeclarations
	}

	/// Follows the values of the app's roots, which are the first `rootCount` of the bodies' roots, through the bodies of the app and of the
	/// libraries that it calls.
	///
	/// Each error about a library type's places judges one signature or one fill at a time. This judges the code of the whole app instead: it
	/// shows that an error is false, and it finds what no such error sees. It asks nothing of an app in which no value could go wrong, which only
	/// a list of every module beneath the app’s tells.
	/// Where the bodies take a value from outside a loop, the values of each library type of the module are followed as well.
	/// - Parameter refusedRoots: The roots whose fills have a finding that the walk can prove false, and the library types of the app's module that
	///   leave no place to their callers and have one. Only an error is taken from those: a wrong value in them is reported where a root leads to it.
	/// - Parameter hasOtherErrors: Whether another root has a finding that it can't.
	/// - Throws: `MissingBodySteps` where this run read stored signatures and a library's steps aren't stored beside them. `generate` runs again then,
	///   computing both.
	func followValues(ofRoots rootCount: Int, refusedRoots: Set<Int>, hasOtherErrors: Bool, in bodies: TypeBodies, of declarations: TypeFactsModuleDeclarations, foreignSeamRoots: [TypeDescription: ScopeGenerator.SeamRoot?]) async throws -> FollowedValues {
		var followed = FollowedValues(declarations: SeamResolution.VisibleDeclarations(instantiables: typeDescriptionToFulfillingInstantiableMap, plainTypeDeclarations: plainTypeDeclarations))
		// A value taken from outside a loop is followed whatever this module sees: what makes another one may be in a module that this
		// run is told nothing of, as where Bazel lists only the modules that this one imports.
		guard !foreignSeamRoots.isEmpty, adviceTrial == nil, !refusedRoots.isEmpty || !hasOtherErrors && (bodies.takesSomeValueFromOutsideLoop || rootCount > 0 && (seams.modulesNotListed != nil || Self.isAnyValueMadeOnTwoWays(among: typeDescriptionToFulfillingInstantiableMap))) else { return followed }
		// Each library type of the app's module calls the same functions that take the value, with what its own caller hands it.
		let countToFollow = bodies.takesSomeValueFromOutsideLoop ? bodies.roots.count : rootCount
		let libraries: (records: [BodySteps], moduleNames: [String], libraryByCalledType: [[String: LoopValueWalk.CalledLibrary]])
		do {
			libraries = try await stepsOfLibrariesCalled(from: BodySteps(of: bodies, in: declarations), foreignSeamRoots: foreignSeamRoots)
		} catch let error as MissingBodySteps {
			// What a module lists holds copies of what the modules beneath it declare, without their steps. Where those declarations show that
			// no value could go wrong, the app needs none of the steps, and no second run to compute them.
			if refusedRoots.isEmpty, !bodies.takesSomeValueFromOutsideLoop, let modulesNotListed = seams.modulesNotListed {
				try modulesNotListed.requireEveryDeclaration()
				let declarations = modulesNotListed.declarations()
				if declarations.typesOfSeveralDeclarations.isEmpty, !Self.isAnyValueMadeOnTwoWays(among: declarations.instantiables) {
					return followed
				}
			}
			throw error
		}
		// Nothing a library does leads back to what the app fills, and nothing is taken from outside a loop.
		guard !refusedRoots.isEmpty || bodies.takesSomeValueFromOutsideLoop || libraries.records.count > 1 || seams.modulesNotListed == nil else { return followed }
		nonisolated(nonsending) func follow(among declarationsOfApp: SeamResolution.VisibleDeclarations) async -> (followed: FollowedValues, leavesPlaceEmpty: Bool) {
			var followed = FollowedValues(declarations: declarationsOfApp)
			var leavesPlaceEmpty = false
			let typesToldApart = Self.typesToldApartByModule(among: declarationsOfApp.instantiables)
			let walk = LoopValueWalk(
				records: libraries.records,
				namesOfOtherTypes: namesOfOtherTypes(in: libraries.records, ofModules: libraries.moduleNames, among: declarationsOfApp),
				typesToldApart: libraries.moduleNames.enumerated().map { index, moduleName in index == 0 ? [] : Set((typesToldApart[moduleName] ?? []).map(\.asSource)) },
				libraryByCalledType: libraries.libraryByCalledType,
				notesOrder: !refusedRoots.isEmpty,
				valuesOfCallers: Dictionary(refusedRoots.union(0..<countToFollow).lazy.filter { $0 >= rootCount }.map { (bodies.roots[$0], bodies.bodies[bodies.roots[$0]].forwarded) }) { first, _ in first },
				typesBuilt: { Set(declarationsOfApp.instantiables.lazy.filter { !$0.value.mockOnly }.map { BodySteps.Dependency.typeBuilt(of: $0.key).asSource }) },
				typesOfSeveralDeclarations: Set(declarationsOfApp.typesOfSeveralDeclarations.lazy.map { BodySteps.Dependency.typeBuilt(of: $0).asSource }),
			)
			nonisolated(nonsending) func outcome(ofRoots roots: [Int]) async -> LoopValueWalk.Outcome {
				var stepCount = 0
				let outcome = await walk.follow(roots: roots.map { bodies.roots[$0] }, stepCount: &stepCount)
				GenerationWork.record(stepCount, by: .followingValuesThroughLoops)
				leavesPlaceEmpty = leavesPlaceEmpty || outcome.leavesPlaceEmpty
				return outcome
			}
			let outcomeOfEveryRoot = hasOtherErrors || countToFollow == 0 ? nil : await outcome(ofRoots: Array(0..<countToFollow))
			let areRefusedRootsOfApp = refusedRoots.allSatisfy { $0 < rootCount }
			var provesRefusedRootsRight = areRefusedRootsOfApp && outcomeOfEveryRoot?.provesEveryValueRight == true
			if !provesRefusedRootsRight, !refusedRoots.isEmpty, outcomeOfEveryRoot == nil || !areRefusedRootsOfApp || refusedRoots.count < rootCount {
				// What isn't right may be beneath another root alone.
				provesRefusedRootsRight = await outcome(ofRoots: refusedRoots.sorted()).provesEveryValueRight
			}
			if provesRefusedRootsRight {
				followed.rootsProvenRight = refusedRoots
			}
			if let outcomeOfEveryRoot, provesRefusedRootsRight || refusedRoots.isEmpty {
				followed.wrongValues = outcomeOfEveryRoot.wrongValues
				followed.rootsNotFollowed = outcomeOfEveryRoot.rootsNotFollowed
				followed.areAllRight = outcomeOfEveryRoot.wrongValues.isEmpty && outcomeOfEveryRoot.rootsNotFollowed.isEmpty
			}
			return (followed, leavesPlaceEmpty)
		}
		let outcome = await follow(among: followed.declarations)
		followed = outcome.followed
		// The code says what every type gets, whatever the run's list names. Only whether a type of the app fills an empty place, and what an error
		// says of a type, asks for the declarations of the modules that the list leaves out.
		if let modulesNotListed = seams.modulesNotListed, outcome.leavesPlaceEmpty || !followed.wrongValues.isEmpty {
			try modulesNotListed.requireEveryDeclaration()
			followed.declarations = modulesNotListed.declarations()
			if outcome.leavesPlaceEmpty {
				followed = await follow(among: followed.declarations).followed
			}
		}
		return followed
	}

	/// Of the library types `types` of other modules, those whose modules list steps, or whose steps this run doesn't read.
	func libraryTypesWithSteps(among types: some Collection<TypeDescription>) throws -> Set<String> {
		var hasStepsByModule = [String: Bool]()
		return try Set(types.filter { type in
			guard let library = seams.foreignSeams[type], let moduleName = library.declaringModule.moduleName, let storedBodySteps = library.storedBodySteps else { return true }
			if let hasSteps = hasStepsByModule[moduleName] {
				return hasSteps
			} else {
				let hasSteps = try storedBodySteps() != .none
				hasStepsByModule[moduleName] = hasSteps
				return hasSteps
			}
		}.map(\.asSource))
	}

	/// The steps of the app's own bodies, `ownSteps`, followed by those of each library module that they call, by themselves or through another
	/// one, in the order in which the calls meet them. A run that reads two library types of one name reports them as an error before this.
	private func stepsOfLibrariesCalled(from ownSteps: BodySteps, foreignSeamRoots: [TypeDescription: ScopeGenerator.SeamRoot?]) async throws -> (records: [BodySteps], moduleNames: [String], libraryByCalledType: [[String: LoopValueWalk.CalledLibrary]]) {
		var records = [ownSteps]
		var moduleNames = [seams.currentModule.moduleName ?? ""]
		var libraryByModuleName: [String: LoopValueWalk.CalledLibrary] = [moduleNames[0]: .record(0)]
		// For each record, the module of each library type that its bodies call.
		var moduleNameByCalledType = [[String: String]]()
		// The library types that each module's code sees, which name the module of each one that it calls.
		var librariesToLookIn = [seams.foreignSeams]
		var next = 0
		while next < records.count {
			let typesCalled = records[next].bodies.lazy.filter { $0.kind == .libraryCall }.map { records[next].names[$0.type] }
			// A type may call another library type of its own module.
			let ownTypes = Set(records[next].roots.keys.lazy.map { records[next].names[$0] })
			let foreignTypes = Set(typesCalled).subtracting(ownTypes)
			moduleNameByCalledType.append(Dictionary(ownTypes.intersection(typesCalled).lazy.map { ($0, moduleNames[next]) }) { first, _ in first })
			let libraries = librariesToLookIn[next].filter { foreignTypes.contains($0.key.asSource) }
			for (type, library) in libraries.sorted(by: { $0.key < $1.key }) {
				// The walk doesn't follow a call into a module without a name, and says so.
				guard let moduleName = library.declaringModule.moduleName else { continue }
				moduleNameByCalledType[next][type.asSource] = moduleName
				guard libraryByModuleName[moduleName] == nil else { continue }
				libraryByModuleName[moduleName] = .record(records.count)
				let declared = librariesToLookIn[next].filter { $0.value.declaringModule.moduleName == moduleName }
				let stored = try library.storedBodySteps?()
				if stored == StoredBodySteps.none {
					libraryByModuleName[moduleName] = .moduleWithoutPlaces
				} else if let stored {
					let steps = try stored.steps()
					GenerationWork.record(steps.bodies.count, by: .followingValuesThroughLoops)
					records.append(steps)
					moduleNames.append(moduleName)
					librariesToLookIn.append(seams.foreignDeclarations(seenByModuleNamed: moduleName).seams)
				} else if seams.readsStoredSignature {
					throw MissingBodySteps()
				} else {
					try await records.append(bodiesOfLibraries(ofModule: library.declaringModule, declaring: Set(declared.keys), seeing: library.visibleDeclarations(), calling: foreignSeamRoots).steps)
					moduleNames.append(moduleName)
					librariesToLookIn.append(seams.foreignDeclarations(seenByModuleNamed: moduleName).seams)
				}
			}
			next += 1
		}
		return (records, moduleNames, moduleNameByCalledType.map { $0.compactMapValues { libraryByModuleName[$0] } })
	}

	/// By module, the types that several modules declare something for and that the app tells apart by the module's name.
	private static func typesToldApartByModule(among instantiables: [TypeDescription: Instantiable]) -> [String: Set<TypeDescription>] {
		var typesByModule = [String: Set<TypeDescription>]()
		for (type, instantiable) in instantiables where !instantiable.mockOnly {
			if let moduleName = instantiable.moduleName, let unqualifiedType = type.withoutAny.unqualified(byModuleNamed: moduleName), instantiables[unqualifiedType] == nil {
				typesByModule[moduleName, default: []].insert(unqualifiedType)
			}
		}
		return typesByModule
	}

	/// For each module of `records`, the names that mean another type in it than among the types that the app can build: a module can't mean a
	/// type that a module above it declares. So a library's own protocol isn't the app's type of the same name. An extension declares no type, so
	/// its type belongs to the modules whose plain declarations have the name; a type that SafeDI reads no declaration of is the same everywhere.
	private func namesOfOtherTypes(in records: [BodySteps], ofModules moduleNames: [String], among declarations: SeamResolution.VisibleDeclarations) -> [Set<String>] {
		let namesInLibraries = Set(records.dropFirst().lazy.flatMap(\.names))
		var modulesByName = [String: Set<String>]()
		// The extensions by the type that each builds, with the module that declares it.
		var moduleOfExtensionByType = [TypeDescription: String?]()
		for (type, instantiable) in declarations.instantiables where type == instantiable.concreteInstantiable {
			let name = BodySteps.Dependency.typeBuilt(of: type).asSource
			guard namesInLibraries.contains(name) else { continue }
			if instantiable.declarationType.isExtension {
				moduleOfExtensionByType[type] = instantiable.moduleName
			} else if let moduleName = instantiable.moduleName {
				modulesByName[name, default: []].insert(moduleName)
			}
		}
		if !moduleOfExtensionByType.isEmpty {
			let modulesByType = Dictionary(grouping: declarations.plainTypeDeclarations.lazy.filter { moduleOfExtensionByType[$0.typeDescription] != nil }, by: \.typeDescription).mapValues { Set($0.compactMap(\.moduleName)) }
			for (type, modules) in modulesByType {
				// Where the extension's own module declares the name, it means that type.
				let ownModule = (moduleOfExtensionByType[type] ?? nil).map { Set([$0]).intersection(modules) } ?? []
				modulesByName[BodySteps.Dependency.typeBuilt(of: type).asSource, default: []].formUnion(ownModule.isEmpty ? modules : ownModule)
			}
		}
		return zip(records, moduleNames).enumerated().map { index, module in
			let (record, moduleName) = module
			guard index > 0 else { return [] }
			let modulesBeneath = seams.moduleNamesBeneath(moduleName)
			return Set(record.names.lazy.filter { modulesByName[$0]?.isDisjoint(with: modulesBeneath) == true })
		}
	}
}

/// Why a run that read stored signatures can't follow the app's values: the steps of a library that the app calls through another module
/// aren't among what it read (`ViewedModule`).
struct MissingBodySteps: Error {}

extension DependencyTreeGenerator.DependencyTreeGeneratorError {
	/// Whether the error holds a finding that `LoopValueWalk` can prove wrong, so that a run without stored signatures can generate the root.
	var isOfValueThatLoopWalkCanProveRight: Bool {
		if case let .independentErrors(errors) = self {
			errors.contains(where: \.isOfValueThatLoopWalkCanProveRight)
		} else if case let .fillFindings(findings) = self {
			findings.contains(where: \.isOfValueThatLoopWalkCanProveRight)
		} else {
			false
		}
	}
}

extension DependencyTreeGenerator.DependencyTreeGeneratorError.FillFinding {
	/// The label of the value that the finding says a library binds above a call whose place it passes up, or `nil` where it says another.
	var labelBoundByPassingUpSeam: String? {
		guard case let .declarationBoundAfterSite(_, declaration, _) = kind, case .boundByPassingUpSeam = declaration.reason else { return nil }
		return declaration.property.label
	}

	/// Whether the finding says that a loop hands a value on wrongly, or that a library binds a value above a call whose place it
	/// passes up though the called library may bind a nearer one, either of which `LoopValueWalk` can show to be no fault.
	var isOfValueThatLoopWalkCanProveRight: Bool {
		if case let .declarationBoundAfterSite(_, declaration, _) = kind {
			if case .boundByPassingUpSeam = declaration.reason {
				true
			} else {
				declaration.reason.isBoundOutsideSendableFunction
			}
		} else if case .declarationBoundOnCycleReentry = kind {
			true
		} else if case .declarationBoundOnPathToReenteringCall = kind {
			true
		} else if case .fieldOfReenteringPlace = kind {
			true
		} else {
			false
		}
	}
}
