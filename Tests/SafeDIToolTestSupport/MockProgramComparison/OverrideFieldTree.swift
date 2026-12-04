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


import SwiftParser
import SwiftSyntax

/// Every field a `mock()`'s caller can set through `safeDIOverrides`: the fields of the root's `SafeDIOverrides`, and,
/// beneath a field whose type is a configuration, that configuration's fields, to `depthLimit` levels. A configuration
/// that holds itself again (a cycle's) is opened once on each path. What the mock proof's runs read is judged against it
/// (`MockProgramComparison.OverrideField`): a field neither run reads is one no comparison judged.
public enum OverrideFieldTree {
	/// The deepest path, in fields, the tree opens.
	public static let depthLimit = 6

	/// The paths of every field beneath `safeDIOverrides` (`child.safeDIBuilder`), from `root`, a mock's file, and
	/// `configurations`, every configuration its graph declares (`Scripts/mock-proof-shipped.py`'s `configurations.swift`).
	public static func declaredPaths(root: String, configurations: String) -> Set<String> {
		let fieldsByType = configurationFields(in: Parser.parse(source: configurations))
		var paths = Set<String>()
		func open(_ fields: [(name: String, type: String)], path: String, opened: Set<String>) {
			for (name, type) in fields {
				let fieldPath = path.isEmpty ? name : path + "." + name
				paths.insert(fieldPath)
				guard fieldPath.split(separator: ".").count < depthLimit, !opened.contains(type), let nested = resolved(type, in: fieldsByType) else { continue }
				open(nested, path: fieldPath, opened: opened.union([type]))
			}
		}
		for fields in overridesFields(in: Parser.parse(source: root)) {
			open(fields, path: "", opened: [])
		}
		return paths
	}

	/// A field's configuration type, by its spelling or, where a module qualifies it, without the module.
	private static func resolved(_ type: String, in fieldsByType: [String: [(name: String, type: String)]]) -> [(name: String, type: String)]? {
		if let fields = fieldsByType[type] {
			return fields
		}
		guard let dot = type.firstIndex(of: ".") else { return nil }
		return fieldsByType[String(type[type.index(after: dot)...])]
	}

	/// The fields of each `SafeDIOverrides` a file's extensions declare, by its initializer's parameters.
	private static func overridesFields(in file: SourceFileSyntax) -> [[(name: String, type: String)]] {
		file.statements.flatMap { item -> [[(name: String, type: String)]] in
			declarations(in: item).compactMap { declaration in
				guard let extensionDeclaration = declaration.as(ExtensionDeclSyntax.self) else { return nil }
				return extensionDeclaration.memberBlock.members.compactMap { member in
					member.decl.as(StructDeclSyntax.self).flatMap { $0.name.text == "SafeDIOverrides" ? fields(of: $0) : nil }
				}.first
			}
		}
	}

	/// Each configuration a file declares, by the type spelling a field names it with: `T.SafeDIMockConfiguration` for a
	/// type's own, the struct's name for a module-level one.
	private static func configurationFields(in file: SourceFileSyntax) -> [String: [(name: String, type: String)]] {
		var fieldsByType = [String: [(name: String, type: String)]]()
		for item in file.statements {
			for declaration in declarations(in: item) {
				if let structure = declaration.as(StructDeclSyntax.self), structure.name.text.hasSuffix("_MockConfiguration") {
					fieldsByType[structure.name.text] = fields(of: structure)
				} else if let extensionDeclaration = declaration.as(ExtensionDeclSyntax.self) {
					for member in extensionDeclaration.memberBlock.members {
						guard let structure = member.decl.as(StructDeclSyntax.self), structure.name.text == "SafeDIMockConfiguration" else { continue }
						// Two modules can each declare a type's configuration, one for its own mocks: either's fields can be set.
						let key = extensionDeclaration.extendedType.trimmedDescription + ".SafeDIMockConfiguration"
						let known = Set((fieldsByType[key] ?? []).map(\.name))
						fieldsByType[key, default: []] += fields(of: structure).filter { !known.contains($0.name) }
					}
				}
			}
		}
		return fieldsByType
	}

	/// A file-scope item's declarations, those inside its `#if` clauses included.
	private static func declarations(in item: CodeBlockItemSyntax) -> [DeclSyntax] {
		guard let declaration = item.item.as(DeclSyntax.self) else { return [] }
		guard let conditional = declaration.as(IfConfigDeclSyntax.self) else { return [declaration] }
		return conditional.clauses.flatMap { clause -> [DeclSyntax] in
			guard case let .statements(statements)? = clause.elements else { return [] }
			return statements.flatMap(declarations(in:))
		}
	}

	/// A configuration's fields: the parameters of its initializers, each name once, in declaration order. A public mock's
	/// `SafeDIOverrides` declares an initializer for each access tier, the narrower ones with more fields.
	private static func fields(of structure: StructDeclSyntax) -> [(name: String, type: String)] {
		var fields = [(name: String, type: String)]()
		var names = Set<String>()
		for initializer in structure.memberBlock.members.compactMap({ $0.decl.as(InitializerDeclSyntax.self) }) {
			for parameter in initializer.signature.parameterClause.parameters {
				let name = (parameter.secondName ?? parameter.firstName).text.replacingOccurrences(of: "`", with: "")
				if names.insert(name).inserted {
					fields.append((name, parameter.type.trimmedDescription))
				}
			}
		}
		return fields
	}
}
