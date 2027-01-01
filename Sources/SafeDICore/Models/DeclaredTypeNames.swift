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

/// The names the modules SafeDI read declare types by at file scope, each with the modules that declare it.
struct DeclaredTypeNames: Sendable {
	/// - Parameters:
	///   - moduleNamesByTypeName: The modules that declare a type of each name, `nil` for a declaration whose module
	///     SafeDITool does not know.
	///   - importKindsByTypeName: The words that each module’s declarations of a type that isn’t `@Instantiable`, of each
	///     name, are imported by themselves with (`PlainTypeDeclaration.importKind`).
	///   - isConcreteByNameOfEmittingModule: See the property.
	///   - dependencyModuleNames: The modules that the named module depends on, or some of them and through these the rest, as
	///     far as SafeDITool is told.
	///   - imports: The imports of the named module, as far as SafeDITool is told, or `nil` where
	///     `dependencyModuleNames` already names every module that a module can import.
	init(
		moduleNamesByTypeName: [String: Set<String?>] = [:],
		importKindsByTypeName: [String: [String?: Set<String>]] = [:],
		isConcreteByNameOfEmittingModule: [String: Bool] = [:],
		dependencyModuleNames: (@Sendable (_ moduleName: String) -> Set<String>)? = nil,
		imports: (@Sendable (_ moduleName: String) -> [ModuleImport])? = nil,
	) {
		self.moduleNamesByTypeName = moduleNamesByTypeName
		self.importKindsByTypeName = importKindsByTypeName
		self.isConcreteByNameOfEmittingModule = isConcreteByNameOfEmittingModule
		self.dependencyModuleNames = dependencyModuleNames
		self.imports = imports
	}

	/// What an import tells of the types that it lets a module name.
	struct ModuleImport {
		let moduleName: String
		/// The one type imported, or `nil` where the whole module is.
		let typeName: String?
		/// Whether the modules that import this one can name the types too.
		let isExported: Bool
	}

	/// Whether any module declares a type named `name`.
	func contains(_ name: String) -> Bool {
		moduleNamesByTypeName[name] != nil
	}

	/// Whether a module other than the one named `moduleName` declares a type named `name`. A declaration of an unknown
	/// module counts as another's, since it may be.
	func isDeclared(_ name: String, outsideModuleNamed moduleName: String) -> Bool {
		moduleNamesByTypeName[name, default: []].contains { $0 != moduleName }
	}

	/// The one module other than the one named `moduleName` that declares a type named `name`, or `nil` where several do or SafeDI
	/// doesn’t know which.
	func onlyModuleName(declaring name: String, otherThanModuleNamed moduleName: String?) -> String? {
		let moduleNames = moduleNamesByTypeName[name, default: []].filter { $0 != moduleName }
		return moduleNames.count == 1 ? moduleNames.first ?? nil : nil
	}

	/// The names that the module generated code is written for declares types by, each with whether SafeDI knows that the type is
	/// a class, a struct, an actor or an enum, which `any` can’t be written before. It doesn’t know so of a protocol or of a
	/// typealias.
	let isConcreteByNameOfEmittingModule: [String: Bool]

	/// The module that declares the type that the module named `moduleName` writes as `name`, or `nil` where SafeDI reads no
	/// declaration of it or can’t tell which of several it means, and where a type has that module’s own name, so that
	/// `Module.Type` would name a member of that type. The module named `emittingModuleName`, which is above the one that
	/// writes, declares a type of the name too, and isn’t meant.
	///
	/// The modules listed for the one that writes are nearly always all that are beneath it, and where each module that declares
	/// the name is among them, no other module’s list is read. Otherwise each list is read at most once more for each such
	/// module (`isModule(named:beneathModuleNamed:reading:)`), so a chain of modules costs what its lists hold.
	func moduleName(declaring name: String, writtenInModuleNamed moduleName: String, beneathModuleNamed emittingModuleName: String, reading modulesBeneath: inout ModulesBeneath) -> String? {
		let moduleNames = moduleNamesByTypeName[name, default: []].compactMap(\.self).filter { $0 != emittingModuleName }
		let declaringModuleNames = if moduleNames.contains(moduleName) {
			[moduleName]
		} else {
			moduleNames.filter { isModule(named: $0, beneathModuleNamed: moduleName, reading: &modulesBeneath) }
		}
		guard declaringModuleNames.count == 1, let declaringModuleName = declaringModuleNames.first, !contains(declaringModuleName) else { return nil }
		return declaringModuleName
	}

	/// Whether the module named `moduleName` depends on the one named `lowerModuleName`, directly or not, as far as SafeDITool is
	/// told. The answer is kept for each module that is looked at on the way, so the list of each is read once for each
	/// `lowerModuleName`, whichever modules are asked about.
	private func isModule(named lowerModuleName: String, beneathModuleNamed moduleName: String, reading modulesBeneath: inout ModulesBeneath) -> Bool {
		guard !moduleNamesListed(forModuleNamed: moduleName, reading: &modulesBeneath).contains(lowerModuleName) else { return true }
		var isAboveByModuleName = modulesBeneath.isAboveByModuleNameByLowerModuleName[lowerModuleName] ?? [lowerModuleName: true]
		if let isAbove = isAboveByModuleName[moduleName] {
			return isAbove
		} else {
			var moduleNamesAboveByModuleName = [String: [String]]()
			var moduleNamesAbove = [String]()
			var moduleNamesToVisit = [moduleName]
			isAboveByModuleName[moduleName] = false
			while let visitedModuleName = moduleNamesToVisit.popLast() {
				let listedModuleNames = moduleNamesListed(forModuleNamed: visitedModuleName, reading: &modulesBeneath)
				modulesBeneath.listedNameCount += listedModuleNames.count
				for listedModuleName in listedModuleNames {
					if isAboveByModuleName[listedModuleName] == true {
						moduleNamesAbove.append(visitedModuleName)
					} else {
						moduleNamesAboveByModuleName[listedModuleName, default: []].append(visitedModuleName)
						if isAboveByModuleName.updateValue(false, forKey: listedModuleName) == nil {
							moduleNamesToVisit.append(listedModuleName)
						}
					}
				}
			}
			while let moduleNameAbove = moduleNamesAbove.popLast() {
				if isAboveByModuleName.updateValue(true, forKey: moduleNameAbove) == false {
					moduleNamesAbove.append(contentsOf: moduleNamesAboveByModuleName[moduleNameAbove, default: []])
				}
			}
			modulesBeneath.isAboveByModuleNameByLowerModuleName[lowerModuleName] = isAboveByModuleName
			return isAboveByModuleName[moduleName] == true
		}
	}

	/// The modules that SafeDITool is told the module named `moduleName` depends on.
	private func moduleNamesListed(forModuleNamed moduleName: String, reading modulesBeneath: inout ModulesBeneath) -> Set<String> {
		if let moduleNames = modulesBeneath.listedModuleNamesByModuleName[moduleName] {
			return moduleNames
		} else {
			let moduleNames = dependencyModuleNames?(moduleName) ?? []
			modulesBeneath.listedModuleNamesByModuleName[moduleName] = moduleNames
			modulesBeneath.listedNameCount += moduleNames.count
			return moduleNames
		}
	}

	/// What the modules asked about depend on, each found once (`moduleNamesPossiblyDeclaring(_:writtenInModuleNamed:reading:)`),
	/// and what they import (`moduleMayMean(_:declaredInOneOfModulesNamed:writtenInModuleNamed:reading:)`).
	struct ModulesBeneath {
		/// How many modules were found beneath the modules asked about, and how many imports were read of them, each counted
		/// once for each of these.
		var stepCount: Int {
			moduleNamesByModuleName.values.reduce(0) { $0 + $1.count } + importedModulesByModuleName.values.reduce(0) { $0 + $1.importCount }
		}

		/// How many names the lists that were read of what modules depend on held, for each time that one was read.
		fileprivate(set) var listedNameCount = 0

		fileprivate var listedModuleNamesByModuleName = [String: Set<String>]()
		/// Whether a module is above another, by the other’s name, for the modules looked at so far.
		fileprivate var isAboveByModuleNameByLowerModuleName = [String: [String: Bool]]()
		fileprivate var moduleNamesByModuleName = [String: Set<String>]()
		fileprivate var importedModulesByModuleName = [String: ImportedModules]()
	}

	/// The modules whose types a module can name through its imports.
	fileprivate struct ImportedModules {
		/// The modules imported whole.
		var moduleNames = Set<String>()
		/// The modules of which a type is imported by itself, by that type’s name.
		var moduleNamesByTypeName = [String: Set<String>]()
		/// How many imports were read to find them.
		var importCount = 0
	}

	/// The modules one of which may declare the type that the module named `moduleName` writes as `name`: that module alone
	/// where it declares a type of the name, and otherwise each module that it depends on, directly or not, as far as SafeDI
	/// reads them. `nil` where SafeDITool isn’t told which modules depend on which. `modulesBeneath` keeps what a module
	/// depends on for the next name it writes.
	func moduleNamesPossiblyDeclaring(_ name: String, writtenInModuleNamed moduleName: String, reading modulesBeneath: inout ModulesBeneath) -> Set<String>? {
		guard !moduleNamesByTypeName[name, default: []].contains(moduleName) else { return [moduleName] }
		guard let dependencyModuleNames else { return nil }
		if let moduleNames = modulesBeneath.moduleNamesByModuleName[moduleName] {
			return moduleNames
		} else {
			var moduleNames: Set<String> = [moduleName]
			var moduleNamesToVisit = [moduleName]
			while let visitedModuleName = moduleNamesToVisit.popLast() {
				for dependencyModuleName in dependencyModuleNames(visitedModuleName) where moduleNames.insert(dependencyModuleName).inserted {
					moduleNamesToVisit.append(dependencyModuleName)
				}
			}
			modulesBeneath.moduleNamesByModuleName[moduleName] = moduleNames
			return moduleNames
		}
	}

	/// Whether the module named `moduleName` may mean a type of one of the modules `declaringModuleNames` where it writes
	/// `name`. A module that doesn’t run SafeDI is in no module’s dependencies where each module is generated from the module
	/// info of those it depends on, so there the imports tell of it: those of the module itself, and those that a module
	/// beneath it re-exports. What a module that doesn’t run SafeDI re-exports, SafeDITool isn’t told. True where it isn’t told
	/// which modules depend on which. `modulesBeneath` keeps what a module depends on and imports for the next name it writes.
	func moduleMayMean(_ name: String, declaredInOneOfModulesNamed declaringModuleNames: Set<String>, writtenInModuleNamed moduleName: String, reading modulesBeneath: inout ModulesBeneath) -> Bool {
		guard let moduleNamesPossiblyMeant = moduleNamesPossiblyDeclaring(name, writtenInModuleNamed: moduleName, reading: &modulesBeneath), declaringModuleNames.isDisjoint(with: moduleNamesPossiblyMeant) else { return true }
		// A module means its own type wherever it declares one.
		guard let imports, !moduleNamesByTypeName[name, default: []].contains(moduleName) else { return false }
		let importedModules: ImportedModules
		if let modulesFound = modulesBeneath.importedModulesByModuleName[moduleName] {
			importedModules = modulesFound
		} else {
			importedModules = Self.modulesImported(byModuleNamed: moduleName, above: moduleNamesPossiblyMeant, imports: imports)
			modulesBeneath.importedModulesByModuleName[moduleName] = importedModules
		}
		return !declaringModuleNames.isDisjoint(with: importedModules.moduleNames)
			|| !declaringModuleNames.isDisjoint(with: importedModules.moduleNamesByTypeName[name, default: []])
	}

	/// The module that declares the type, not `@Instantiable`, that the module named `moduleName` writes as `name`, and the
	/// word that an import of the type by itself is written with. `nil` where SafeDITool doesn’t know the word, where more
	/// than one module may declare the type, or where its declarations, each in a clause of an `#if` block, differ in the
	/// word.
	func importableDeclaration(ofTypeNamed name: String, namedInModuleNamed moduleName: String, reading modulesBeneath: inout ModulesBeneath) -> (moduleName: String, importKind: String)? {
		guard let importKindsByModuleName = importKindsByTypeName[name] else { return nil }
		let moduleNamesPossiblyMeant = moduleNamesPossiblyDeclaring(name, writtenInModuleNamed: moduleName, reading: &modulesBeneath) ?? [moduleName]
		let declaringModuleNames = importKindsByModuleName.keys.compactMap(\.self).filter(moduleNamesPossiblyMeant.contains)
		guard declaringModuleNames.count == 1, let declaringModuleName = declaringModuleNames.first, let importKinds = importKindsByModuleName[declaringModuleName], importKinds.count == 1 else { return nil }
		return importKinds.first.map { (declaringModuleName, $0) }
	}

	/// The modules whose types the module named `moduleName` can name through its own imports, or through those that a module
	/// it imports, or one of `moduleNamesBeneath`, re-exports. Each module’s imports are read once.
	private static func modulesImported(byModuleNamed moduleName: String, above moduleNamesBeneath: Set<String>, imports: (_ moduleName: String) -> [ModuleImport]) -> ImportedModules {
		var importedModules = ImportedModules()
		var moduleNamesFound = moduleNamesBeneath
		var moduleNamesToVisit = Array(moduleNamesBeneath)
		while let visitedModuleName = moduleNamesToVisit.popLast() {
			let imports = imports(visitedModuleName)
			importedModules.importCount += imports.count
			for moduleImport in imports where visitedModuleName == moduleName || moduleImport.isExported {
				if let typeName = moduleImport.typeName {
					importedModules.moduleNamesByTypeName[typeName, default: []].insert(moduleImport.moduleName)
				} else {
					importedModules.moduleNames.insert(moduleImport.moduleName)
					if moduleNamesFound.insert(moduleImport.moduleName).inserted {
						moduleNamesToVisit.append(moduleImport.moduleName)
					}
				}
			}
		}
		return importedModules
	}

	private let moduleNamesByTypeName: [String: Set<String?>]
	private let importKindsByTypeName: [String: [String?: Set<String>]]
	private let dependencyModuleNames: (@Sendable (_ moduleName: String) -> Set<String>)?
	private let imports: (@Sendable (_ moduleName: String) -> [ModuleImport])?
}
