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
	/// One error for each of the wrong values of `followed`, at the property that would get it, in their order.
	func errors(ofWrongValuesIn followed: FollowedValues) -> [DependencyTreeGeneratorError] {
		guard !followed.wrongValues.isEmpty else { return [] }
		let declarations = followed.declarations
		let types = Dictionary(declarations.instantiables.values.lazy.map { ($0.concreteInstantiable.asSource, $0) }) { first, second in
			(second.moduleName ?? "", second.sourceFilePath ?? "") < (first.moduleName ?? "", first.sourceFilePath ?? "") ? second : first
		}
		// Only an error about a type of another module's own asks for these, since the type's declaration isn't among those that the app can build.
		let typeByFulfilledName = followed.wrongValues.contains(where: \.isOfOtherTypeOfItsName) ? Dictionary(declarations.instantiables.lazy.map { (BodySteps.Dependency.typeBuilt(of: $0.key).asSource, $0.value.concreteInstantiable) }, uniquingKeysWith: min) : [:]
		var search = MoveSearch(generator: self, declarations: declarations)
		return followed.wrongValues.map { value in
			guard !value.isOfOtherTypeOfItsName else {
				return .valueHandedWrongly(DependencyTreeGeneratorError.ValueHandedWrongly(
					value: value,
					property: nil,
					fulfillingType: typeByFulfilledName[value.valueType],
					location: nil,
					moduleName: types[value.type]?.moduleName,
					moduleNamesToList: [],
					tooNarrow: nil,
					move: nil,
					missingImport: nil,
				))
			}
			let dependency = types[value.type]?.dependencies.first { $0.property.label == value.label }
			// A type of a module's own, which the app tells apart by the module's name (`LoopValueWalk`).
			let moduleOfFulfillingType = value.kind == .emptyPlace ? value.declaringType.flatMap { types[$0]?.moduleName } : nil
			let fulfillingType = dependency.flatMap { dependency in
				if let moduleOfFulfillingType {
					dependency.asInstantiatedType.withoutAny.qualified(byModuleNamed: moduleOfFulfillingType).flatMap { declarations.instantiables[$0] }
				} else {
					declarations.instantiables[dependency.asInstantiatedType]
				}
			}
			let movedType = if value.kind == .emptyPlace {
				fulfillingType
			} else {
				types[value.type]
			}
			return .valueHandedWrongly(DependencyTreeGeneratorError.ValueHandedWrongly(
				value: value,
				property: dependency?.property,
				fulfillingType: fulfillingType?.concreteInstantiable,
				location: dependency?.declarationLocation,
				moduleName: types[value.type]?.moduleName,
				moduleNamesToList: value.kind == .emptyPlace ? seams.modulesNotListed?.moduleNamesToList ?? [] : [],
				tooNarrow: value.kind == .missing ? types[value.type].flatMap { type in
					dependency.flatMap { search.typesTooNarrow(toHand: $0.property, to: type, fromTypeNamed: value.declaringType) }
				} : nil,
				move: moduleOfFulfillingType == nil ? movedType.flatMap { type in
					if value.kind == .emptyPlace {
						types[value.type].flatMap { search.move(soThatLibraryBuilds: type, forPlaceOf: $0) }
					} else {
						search.move(soThatLibraryBuilds: type, fromTypeNamed: value.declaringType)
					}
				} : nil,
				missingImport: moduleOfFulfillingType.flatMap { importing in
					types[value.type]?.moduleName.map { DependencyTreeGeneratorError.ValueHandedWrongly.MissingImport(moduleName: $0, importingModuleName: importing) }
				},
			))
		}
	}

	/// One warning for each root whose values SafeDI didn't follow to the end, so that no app goes unchecked without a word.
	func warnings(ofRootsNotFollowed roots: [(root: TypeDescription, reason: LoopValueWalk.ReasonNotFollowed)]) -> [SourceDiagnostic] {
		roots.map { root, reason in
			let name = root.asSource
			let cause = switch reason {
			case .reachesLimit:
				"the types beneath `\(name)` lead through more library places than SafeDI follows"
			case .meetsUnknownCode:
				"the code that builds them does something that SafeDI can’t follow"
			case let .leavesPlaceOfSeveralDeclarationsEmpty(type):
				"a place for `\(type)` stays empty, and several modules each have something that fulfills it"
			}
			return SourceDiagnostic(
				severity: .warning,
				location: typeDescriptionToFulfillingInstantiableMap[root]?.declarationLocation,
				message: "SafeDI didn’t check every value that `\(name)` hands to library types of other modules, because \(cause). A type beneath `\(name)` could get `nil`, or another value than the one that the nearest type above it has. To make sure, write a test that builds `\(name)` and compares the optional values beneath it with the ones you expect.",
			)
		}
	}

	/// Which types an app can move into a library’s module, so that the module’s own code hands them their values.
	struct Move: Hashable {
		/// How an error names each type, in the order of the types.
		let types: [String]
		let moduleName: String
	}

	/// The types of a value that a library on its way can’t name, since it belongs to another package than they do.
	struct TooNarrowTypes: Hashable {
		/// How an error names each type, in the order of the types.
		let types: [String]
		/// The access of the first of them, and the module that declares it.
		let access: AccessLevel
		let declaringModule: ModuleIdentity
		let libraryModule: ModuleIdentity
	}

	/// Finds the ways out that the errors of one run name. It reads each declaration of the app at most a few times, and gives up at a limit, so
	/// an error costs no more than a fixed time in an app of any size. Only a run that fails makes one.
	private struct MoveSearch {
		init(generator: DependencyTreeGenerator, declarations: SeamResolution.VisibleDeclarations) {
			self.generator = generator
			instantiables = declarations.instantiables
			var buildersByType = [TypeDescription: Set<TypeDescription>]()
			for instantiable in declarations.instantiables.values {
				for dependency in instantiable.dependencies where dependency.isInstantiated {
					if let built = declarations.instantiables[dependency.asInstantiatedType]?.concreteInstantiable {
						buildersByType[built, default: []].insert(instantiable.concreteInstantiable)
					}
				}
			}
			self.buildersByType = buildersByType.mapValues { $0.sorted() }
			// A type declared in several clauses of an `#if` block has several declarations, and counts as the narrowest of them.
			plainTypeDeclarationByType = Dictionary(declarations.plainTypeDeclarations.lazy.filter { $0.moduleName != nil }.map { ($0.typeDescription, $0) }) { first, second in
				(second.moduleName ?? "", second.levelBeforeExtendedTypeCap) < (first.moduleName ?? "", first.levelBeforeExtendedTypeCap) ? second : first
			}
		}

		/// The types that `property` of `type` names and that a library type between `type` and the type named `declaringTypeName` can’t name.
		/// No move helps there: a library can’t build a type that it can’t name either.
		mutating func typesTooNarrow(toHand property: Property, to type: Instantiable, fromTypeNamed declaringTypeName: String?) -> TooNarrowTypes? {
			let narrowTypes = Set(TypeAccessProof.mentionedTypes(in: property.typeDescription)).compactMap { named in
				narrowDeclaration(of: named)
			}.sorted { $0.type < $1.type }
			guard !narrowTypes.isEmpty else { return nil }
			let way = way(to: type.concreteInstantiable, fromTypeNamed: declaringTypeName)
			var typesMet: Set = [type.concreteInstantiable]
			var toVisit = [type.concreteInstantiable]
			var next = 0
			while next < toVisit.count, typeCount < Self.typeLimit {
				let visited = toVisit[next]
				next += 1
				typeCount += 1
				guard visited.asSource != declaringTypeName else { continue }
				if let library = module(of: visited), library.moduleName != generator.seams.currentModule.moduleName {
					let typesOutOfReach = narrowTypes.filter { narrow in
						!narrow.access.satisfies(AccessLevel.required(toConstructFrom: library, declaredIn: narrow.module, isOwnFile: false))
					}
					if let first = typesOutOfReach.first {
						return TooNarrowTypes(
							types: typesOutOfReach.map { "`\($0.type.asSource)`" },
							access: first.access,
							declaringModule: first.module,
							libraryModule: library,
						)
					}
				}
				toVisit += (way[visited] ?? []).filter { typesMet.insert($0).inserted }
			}
			return nil
		}

		/// The move after which a library builds `type`, or a type that leads to it, by itself: of the first type at or above `type` that
		/// fills a place of another module, with whatever that module can’t import. `nil` where no such type is found, or where a root of
		/// the app would have to move. Only the types beneath the type named `declaringTypeName`, which makes the value, count: a library
		/// that builds `type` elsewhere in the app has no part in losing it.
		mutating func move(soThatLibraryBuilds type: Instantiable, fromTypeNamed declaringTypeName: String?) -> Move? {
			let ends = WayEnds(type: type.concreteInstantiable, declaringTypeName: declaringTypeName)
			if let known = moves[ends] {
				return known
			}
			let way = way(to: type.concreteInstantiable, fromTypeNamed: declaringTypeName)
			let move = foundMove(of: type.concreteInstantiable, builtBy: way[type.concreteInstantiable] ?? [], on: way)
			moves[ends] = .some(move)
			return move
		}

		/// The same for the type that fills an empty place of `owner`. Only a library that the code of the owner’s module sees can build `type`
		/// for that place.
		mutating func move(soThatLibraryBuilds type: Instantiable, forPlaceOf owner: Instantiable) -> Move? {
			guard let ownerModule = moduleName(of: owner.concreteInstantiable) else { return nil }
			let modulesSeen = modulesBeneath(ownerModule).union([ownerModule])
			let builders = (buildersByType[type.concreteInstantiable] ?? []).filter { moduleName(of: $0).map(modulesSeen.contains) == true }
			return foundMove(of: type.concreteInstantiable, builtBy: builders, on: buildersByType)
		}

		// MARK: Private

		private static let typeLimit = 10_000

		private let generator: DependencyTreeGenerator
		private let instantiables: [TypeDescription: Instantiable]
		private let buildersByType: [TypeDescription: [TypeDescription]]
		private let plainTypeDeclarationByType: [TypeDescription: PlainTypeDeclaration]
		private var moves = [WayEnds: Move?]()
		private var ways = [WayEnds: [TypeDescription: [TypeDescription]]]()
		private var moduleNamesBeneath = [String: Set<String>]()
		private var typeCount = 0

		/// A type that gets a wrong value, and the name of the type that makes the right one.
		private struct WayEnds: Hashable {
			let type: TypeDescription
			let declaringTypeName: String?
		}

		/// The builders of each type on a way from the type named `declaringTypeName` down to `type`, as far as they are on such a way themselves.
		/// All builders where no type makes the value. It looks at each type above `type` twice at most.
		private mutating func way(to type: TypeDescription, fromTypeNamed declaringTypeName: String?) -> [TypeDescription: [TypeDescription]] {
			guard let declaringTypeName else { return buildersByType }
			let ends = WayEnds(type: type, declaringTypeName: declaringTypeName)
			if let known = ways[ends] {
				return known
			}
			var builtOnWay = [TypeDescription: [TypeDescription]]()
			var typesAbove: Set = [type]
			var toVisit = [type]
			while let visited = toVisit.popLast(), typeCount < Self.typeLimit {
				typeCount += 1
				guard visited.asSource != declaringTypeName else { continue }
				for builder in buildersByType[visited] ?? [] {
					builtOnWay[builder, default: []].append(visited)
					if typesAbove.insert(builder).inserted {
						toVisit.append(builder)
					}
				}
			}
			var typesOnWay = typesAbove.filter { $0.asSource == declaringTypeName }
			toVisit = Array(typesOnWay)
			while let visited = toVisit.popLast() {
				toVisit += (builtOnWay[visited] ?? []).filter { typesOnWay.insert($0).inserted }
			}
			let way = typesOnWay.reduce(into: [TypeDescription: [TypeDescription]]()) { way, built in
				guard built.asSource != declaringTypeName else { return }
				way[built] = (buildersByType[built] ?? []).filter(typesOnWay.contains)
			}
			ways[ends] = way
			return way
		}

		private mutating func foundMove(of type: TypeDescription, builtBy buildersOfType: [TypeDescription], on way: [TypeDescription: [TypeDescription]]) -> Move? {
			var typesMet: Set = [type]
			var toVisit = [type]
			var next = 0
			while next < toVisit.count, typeCount < Self.typeLimit {
				let visited = toVisit[next]
				next += 1
				typeCount += 1
				let builders = visited == type ? buildersOfType : way[visited] ?? []
				guard let moduleName = moduleName(of: visited) else { continue }
				let placeModules = Set(builders.compactMap { self.moduleName(of: $0) }.filter { $0 != moduleName && modulesBeneath(moduleName).contains($0) })
				if placeModules.isEmpty {
					toVisit += builders.filter { typesMet.insert($0).inserted }
				} else {
					// The place of the library that sees the fewest modules is the one whose code no other library builds.
					let lowest = placeModules.map { (count: modulesBeneath($0).count, name: $0) }.min { $0 < $1 }
					return lowest.flatMap { moving(visited, toModuleNamed: $0.name) }
				}
			}
			return nil
		}

		/// The move of `type` with each type that it names and that the module named `moduleName` can’t import, since its module imports that one.
		private mutating func moving(_ type: TypeDescription, toModuleNamed moduleName: String) -> Move? {
			var moved: Set = [type]
			var toVisit = [type]
			while let visited = toVisit.popLast() {
				typeCount += 1
				guard typeCount < Self.typeLimit else { return nil }
				guard let instantiable = instantiables[visited] else { continue }
				guard !instantiable.isRoot else { return nil }
				let typesNamed = instantiable.instantiableTypes.map(\.self) + instantiable.dependencies.flatMap { dependency in
					TypeAccessProof.mentionedTypes(in: dependency.property.typeDescription) + [dependency.asInstantiatedType]
				}
				for named in typesNamed {
					let named = instantiables[named]?.concreteInstantiable == named ? named : named.withoutAny
					if let declaringModule = self.moduleName(of: named), declaringModule != moduleName, modulesBeneath(declaringModule).contains(moduleName), moved.insert(named).inserted {
						toVisit.append(named)
					}
				}
			}
			return Move(
				types: moved.sorted().map { type in
					instantiables[type]?.declarationType.isExtension == true ? "the extension that builds `\(type.asSource)`" : "`\(type.asSource)`"
				},
				moduleName: moduleName,
			)
		}

		/// The access and the module of the declaration of `type`, where it is narrower than `public`.
		private func narrowDeclaration(of type: TypeDescription) -> (type: TypeDescription, access: AccessLevel, module: ModuleIdentity)? {
			let (access, module): (AccessLevel, ModuleIdentity?) = if let instantiable = instantiables[type], instantiable.concreteInstantiable == type {
				(.effective(ofTypeDeclaredBy: instantiable), self.module(of: type))
			} else if let declaration = plainTypeDeclarationByType[type] {
				(declaration.levelBeforeExtendedTypeCap, ModuleIdentity(moduleName: declaration.moduleName, packageName: declaration.packageName))
			} else {
				(.public, nil)
			}
			guard let module, !access.satisfies(.public) else { return nil }
			return (type, access, module)
		}

		private func module(of type: TypeDescription) -> ModuleIdentity? {
			guard let instantiable = instantiables[type], instantiable.concreteInstantiable == type else { return nil }
			return instantiable.moduleName == nil ? generator.seams.currentModule : ModuleIdentity(moduleName: instantiable.moduleName, packageName: instantiable.packageName)
		}

		private func moduleName(of type: TypeDescription) -> String? {
			if let instantiable = instantiables[type], instantiable.concreteInstantiable == type {
				instantiable.moduleName ?? generator.seams.currentModule.moduleName
			} else {
				plainTypeDeclarationByType[type]?.moduleName
			}
		}

		private mutating func modulesBeneath(_ moduleName: String) -> Set<String> {
			if let known = moduleNamesBeneath[moduleName] {
				return known
			}
			let names = generator.seams.moduleNamesBeneath(moduleName)
			moduleNamesBeneath[moduleName] = names
			return names
		}
	}
}

extension DependencyTreeGenerator.DependencyTreeGeneratorError {
	/// A property whose type would get another value than the types above it say, where a library type of another module leads to it
	/// (`LoopValueWalk`).
	struct ValueHandedWrongly: Hashable {
		let value: LoopValueWalk.WrongValue
		/// The property, or `nil` where this run read no declaration of its type.
		let property: Property?
		/// The type that would fill the place, where the value is one.
		let fulfillingType: TypeDescription?
		let location: Dependency.DeclarationLocation?
		/// The module that declares the type, which the error names where it has no location: a module’s file leaves those out of what it copies
		/// of the modules beneath it. Where the type is another one than the app’s type of its name, the module that declares that one.
		let moduleName: String?
		/// The modules that the app's own list leaves out, one of which may be on the way to a place that stays empty.
		let moduleNamesToList: [String]
		/// The types of the value that a library on the way can’t name.
		let tooNarrow: DependencyTreeGenerator.TooNarrowTypes?
		let move: DependencyTreeGenerator.Move?
		let missingImport: MissingImport?

		/// The module of a place that another module, which has a type of its own for the place, would fill if it saw it.
		struct MissingImport: Hashable {
			let moduleName: String
			let importingModuleName: String
		}

		var sourceDiagnostics: [SourceDiagnostic] {
			let type = "`\(value.type)`"
			let property = "`\(property?.asSource ?? value.label)`"
			let way = "on some way to \(type) through a library type of another module"
			let typeWithModule = if value.isOfOtherTypeOfItsName {
				type
			} else if location == nil, let moduleName {
				"\(type) of module `\(moduleName)`"
			} else {
				type
			}
			let fault = switch value.kind {
			case .another, .missing:
				"SafeDI cannot hand \(typeWithModule) the \(property) that `\(value.declaringType ?? "")`, the nearest type above it that makes one, makes: \(way), it would get \(value.kind == .missing ? "`nil`" : "another one") instead."
			case .undeclared:
				"SafeDI cannot build \(typeWithModule) as the types above it say: \(way), none of them makes \(property) for it, but it would get one from further out."
			case .emptyPlace:
				"SafeDI cannot build \(property) of \(typeWithModule) everywhere: \(way), it would be `nil`, although `\(fulfillingType?.asSource ?? value.valueType)` fulfills it."
			}
			let listing = moduleNamesToList.isEmpty ? nil : " This module doesn’t list \(moduleNamesToList.count == 1 ? "module" : "modules") \(moduleNamesToList.map { "`\($0)`" }.joinedAsList). First list every module beneath this one among its SafeDI dependencies, as a module that declares a root does under Tuist and in a custom build."
			let renaming = value.isOfOtherTypeOfItsName ? " This \(type) isn’t the one that module `\(moduleName ?? "")` declares, but another type of that name, and SafeDI doesn’t tell the two apart everywhere. First rename one of them." : nil
			let widening = tooNarrow.map { tooNarrow in
				let list = Self.listed(tooNarrow.types)
				let library = "module `\(tooNarrow.libraryModule.moduleName ?? "")`"
				let fix = if let packageNameRemedy = ModuleIdentity.packageNameRemedy(emitter: tooNarrow.libraryModule, declarer: tooNarrow.declaringModule, declaredLevel: tooNarrow.access) {
					"\(packageNameRemedy.prefix(1).uppercased())\(packageNameRemedy.dropFirst()), or make \(list) `public`"
				} else {
					"Make \(list) `public`"
				}
				return " The way leads through \(library), whose code can’t name \(list), since \(tooNarrow.types.count > 1 ? "they aren’t" : "it isn’t") `public`. \(fix) to fix."
			}
			let remedy = renaming ?? listing ?? widening ?? move.map { move in
				let names = move.types
				return " One way to fix this is to move \(Self.listed(names)) to module `\(move.moduleName)`, so that the code of that module builds \(names.count > 1 ? "them" : "it")."
			} ?? missingImport.map { missingImport in
				" One way to fix this is to add module `\(missingImport.moduleName)` to the dependencies of module `\(missingImport.importingModuleName)`, and to import it there, so that the code of module `\(missingImport.importingModuleName)` builds it."
			}
			return [SourceDiagnostic(severity: .error, location: location, message: fault + (remedy ?? ""))]
		}

		// MARK: Private

		private static func listed(_ names: [String]) -> String {
			names.count > 2 ? "\(names.dropLast().joined(separator: ", ")), and \(names.last ?? "")" : names.joined(separator: " and ")
		}
	}
}

// MARK: - ErrorAtPlacesOfModulesNotListed

extension DependencyTreeGenerator.DependencyTreeGeneratorError: ErrorAtPlacesOfModulesNotListed {
	public var moduleNamesToListToFillPlaces: [String] {
		let moduleNames: [String] = if case let .unfilledHoles(holes) = self {
			holes.filter(\.isFilledByListingModules).flatMap(\.unlistedModuleNames)
		} else if case let .valueHandedWrongly(value) = self {
			value.moduleNamesToList
		} else if case let .independentErrors(errors) = self {
			errors.flatMap(\.moduleNamesToListToFillPlaces)
		} else {
			[]
		}
		return moduleNames.uniqued()
	}
}
