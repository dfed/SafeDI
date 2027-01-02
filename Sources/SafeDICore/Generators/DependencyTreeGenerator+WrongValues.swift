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
				move: moduleOfFulfillingType == nil ? movedType.flatMap { search.move(soThatLibraryBuilds: $0) } : nil,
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

	/// Finds the moves that the errors of one run name. It reads each declaration of the app at most a few times, and gives up at a limit, so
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
			moduleNameByPlainType = Dictionary(declarations.plainTypeDeclarations.lazy.compactMap { declaration in
				declaration.moduleName.map { (declaration.typeDescription, $0) }
			}) { first, second in min(first, second) }
		}

		/// The move after which a library builds `type`, or a type that leads to it, by itself: of the first type at or above `type` that
		/// fills a place of another module, with whatever that module can’t import. `nil` where no such type is found, or where a root of
		/// the app would have to move.
		mutating func move(soThatLibraryBuilds type: Instantiable) -> Move? {
			if let known = moves[type.concreteInstantiable] {
				return known
			}
			let move = foundMove(from: type.concreteInstantiable)
			moves[type.concreteInstantiable] = .some(move)
			return move
		}

		// MARK: Private

		private static let typeLimit = 10_000

		private let generator: DependencyTreeGenerator
		private let instantiables: [TypeDescription: Instantiable]
		private let buildersByType: [TypeDescription: [TypeDescription]]
		private let moduleNameByPlainType: [TypeDescription: String]
		private var moves = [TypeDescription: Move?]()
		private var moduleNamesBeneath = [String: Set<String>]()
		private var typeCount = 0

		private mutating func foundMove(from type: TypeDescription) -> Move? {
			var typesMet: Set = [type]
			var toVisit = [type]
			var next = 0
			while next < toVisit.count, typeCount < Self.typeLimit {
				let visited = toVisit[next]
				next += 1
				typeCount += 1
				let builders = buildersByType[visited] ?? []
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

		private func moduleName(of type: TypeDescription) -> String? {
			if let instantiable = instantiables[type], instantiable.concreteInstantiable == type {
				instantiable.moduleName ?? generator.seams.currentModule.moduleName
			} else {
				moduleNameByPlainType[type]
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
			let remedy = renaming ?? listing ?? move.map { move in
				let names = move.types
				let list = names.count > 2 ? "\(names.dropLast().joined(separator: ", ")), and \(names.last ?? "")" : names.joined(separator: " and ")
				return " One way to fix this is to move \(list) to module `\(move.moduleName)`, so that the code of that module builds \(names.count > 1 ? "them" : "it")."
			} ?? missingImport.map { missingImport in
				" One way to fix this is to add module `\(missingImport.moduleName)` to the dependencies of module `\(missingImport.importingModuleName)`, and to import it there, so that the code of module `\(missingImport.importingModuleName)` builds it."
			}
			return [SourceDiagnostic(severity: .error, location: location, message: fault + (remedy ?? ""))]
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
