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
	///   - dependencyModuleNames: The modules that the named module depends on, or some of them and through these the rest, as
	///     far as SafeDITool is told.
	init(
		moduleNamesByTypeName: [String: Set<String?>] = [:],
		importKindsByTypeName: [String: [String?: Set<String>]] = [:],
		dependencyModuleNames: (@Sendable (_ moduleName: String) -> Set<String>)? = nil,
	) {
		self.moduleNamesByTypeName = moduleNamesByTypeName
		self.importKindsByTypeName = importKindsByTypeName
		self.dependencyModuleNames = dependencyModuleNames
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

	/// What the modules asked about depend on, each found once (`moduleNamesPossiblyDeclaring(_:writtenInModuleNamed:reading:)`).
	struct ModulesBeneath {
		/// How many modules were found beneath the modules asked about, each module counted once for each of these.
		var moduleCount: Int {
			moduleNamesByModuleName.values.reduce(0) { $0 + $1.count }
		}

		fileprivate var moduleNamesByModuleName = [String: Set<String>]()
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

	private let moduleNamesByTypeName: [String: Set<String?>]
	private let importKindsByTypeName: [String: [String?: Set<String>]]
	private let dependencyModuleNames: (@Sendable (_ moduleName: String) -> Set<String>)?
}
