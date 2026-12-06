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
import SwiftParser
import SwiftSyntax

/// The scope enums of holes the tool generates, nested by type, read from the syntax of the generated files: each enum a
/// seam's (or a public mock's) extension declares whose name begins `SafeDIScope_`, `SafeDISendableScope_` or a mock's
/// `SafeDIMockScope_` and `SafeDISendableMockScope_`, each enum nested in one (`<Stem>_Scope`), their cases, and the
/// structs nested in them (`<label>_Values`) with their stored properties.
///
/// The contract read is the design's section 2 ("Nest a hole's scope by type"): one root enum per hole type in the seam's
/// extension, one nested enum per type that holds a place, named after the type as the seam's module spells it with
/// `_Scope` appended (and `_` while a name collides), a case per property that leads to a place, named by the property's
/// label (`p_Sendable` for one that leads to a further `@Sendable` function, `<call>_<builder>` for a place inside a
/// fill), whose payload is the level's `<label>_Values` struct, then a forwarded value or the nested enum of the type the
/// property builds; an inner seam's wrapping case holds that seam's root enum alone, and a case for a place inside a
/// fill, `<call>_<builder>`, holds the level's struct, the root enum of the seam whose tree holds the filled place, and
/// the enum of the type the fill builds. The oracles below read every seam's enums; a public mock's, which keep a case
/// per path inside a fill, are left to the public mock corpus. A seam's enum that declares a builder struct is a
/// namespace with no case (`seam-builder-structs.md`): its struct's members are read as the cases it stands for, each
/// member carrying what its case carried, so that every oracle judges both forms alike.
struct GraphFuzzerScopeDeclarations {
	/// The scope enums and value structs every file of `generatedFiles` declares, in the order of the files' names.
	init(generatedFiles: [String: String]) {
		var enums = [ScopeEnum]()
		var valuesStructs = [ValuesStruct]()
		let carrierPaths = Self.carrierPaths(in: generatedFiles.values)
		for (_, contents) in generatedFiles.sorted(by: { $0.key < $1.key }) {
			let collector = ScopeEnumCollector(viewMode: .sourceAccurate, carrierPaths: carrierPaths)
			collector.walk(Parser.parse(source: contents))
			enums += collector.enums
			valuesStructs += collector.valuesStructs
		}
		self.enums = enums
		self.valuesStructs = valuesStructs
	}

	/// A scope enum: a seam's root enum, or an enum nested in one.
	struct ScopeEnum: Equatable {
		/// The type whose extension declares the root enum: the seam, or the mocked type.
		let extendedType: String
		/// The enum's name and those of the enums it is nested in, from the root enum.
		let path: [String]
		let cases: [ScopeCase]

		var isRoot: Bool {
			path.count == 1
		}

		/// Whether the enum is a public mock's: its root enum is a `SafeDIMockScope_…` or `SafeDISendableMockScope_…`.
		var isMockScope: Bool {
			(path.first ?? "").contains("MockScope_")
		}

		var qualifiedName: String {
			([extendedType] + path).joined(separator: ".")
		}
	}

	/// A case of a scope enum.
	struct ScopeCase: Equatable {
		let label: String
		/// The type of each associated value, as written.
		let payload: [String]

		/// Whether the case holds a seam's root enum, which the type qualifies: an inner seam's wrapping case, the seam's own
		/// where its tree calls it again, or a place inside a fill, which holds the filled seam's enum.
		func wrapsAnotherSeamsEnum(extendedType: String) -> Bool {
			payload.contains { type in
				ScopeEnumReference(type, extendedType: extendedType)?.isOwn == false
			}
		}

		/// Whether the case is a call's case for a builder a fill fills, `<call>_<builder>`: it holds another seam's root enum
		/// and the enum of the type the fill builds, nested in the extended type's own root enum.
		func isFillCase(extendedType: String) -> Bool {
			wrapsAnotherSeamsEnum(extendedType: extendedType) && nestedEnumPath(extendedType: extendedType) != nil
		}

		/// The path of the nested enum of the extended type the case holds, from the root enum, or `nil`.
		func nestedEnumPath(extendedType: String) -> [String]? {
			for type in payload {
				if let reference = ScopeEnumReference(type, extendedType: extendedType), reference.isOwn, reference.path.count > 1 {
					return reference.path
				}
			}
			return nil
		}
	}

	/// A struct nested in a scope enum, with its stored properties.
	struct ValuesStruct: Equatable {
		let extendedType: String
		let path: [String]
		/// Each stored property, as `<access> <label>: <type>`.
		let fields: [String]
	}

	let enums: [ScopeEnum]
	let valuesStructs: [ValuesStruct]

	/// Every enum, case, struct and field, each one line, which a hand-written caller or helper can spell.
	var entries: Set<String> {
		var entries = Set<String>()
		for scopeEnum in enums {
			entries.insert("enum \(scopeEnum.qualifiedName)")
			for scopeCase in scopeEnum.cases {
				entries.insert("case \(scopeEnum.qualifiedName).\(scopeCase.label)" + (scopeCase.payload.isEmpty ? "" : "(\(scopeCase.payload.joined(separator: ", ")))"))
			}
		}
		for valuesStruct in valuesStructs {
			let qualifiedName = ([valuesStruct.extendedType] + valuesStruct.path).joined(separator: ".")
			entries.insert("struct \(qualifiedName)")
			for field in valuesStruct.fields {
				entries.insert("field \(qualifiedName): \(field)")
			}
		}
		return entries
	}

	// MARK: Oracles

	/// A description of each enum, case, struct or field that a second path to a shared type, `typeName`'s property
	/// `label`, adds to the scope enums of the graph without it, `withoutSecondPath`, or removes from them, besides the case
	/// for the property itself in `typeName`'s enum and its values struct: a second path to a type that holds a place adds
	/// nothing (the design's section 2.10), since every enum, case and level is a fact of a type.
	func secondPathChanges(comparedWith withoutSecondPath: GraphFuzzerScopeDeclarations, typeName: String, label: String) -> [String] {
		let entries = entries
		let entriesWithoutPath = withoutSecondPath.entries
		let ownEntry = Self.expression(#"\.\#(NSRegularExpression.escapedPattern(for: Self.stem(of: typeName)))_Scope_*\.\#(NSRegularExpression.escapedPattern(for: label))(?:\(|_Values(?:$|[.:])|$)"#)
		var changes = [String]()
		for entry in entriesWithoutPath.subtracting(entries).sorted() {
			changes.append("The second path removes `\(entry)`.")
		}
		for entry in entries.subtracting(entriesWithoutPath).sorted() where !Self.matches(ownEntry, entry) {
			changes.append("The second path adds `\(entry)`.")
		}
		return changes
	}

	// MARK: Private

	/// The stem of a type's nested enum: the type as the seam's module spells it, its dots joined by `_`.
	private static func stem(of typeName: String) -> String {
		typeName.replacingOccurrences(of: ".", with: "_")
	}

	private static func expression(_ pattern: String) -> NSRegularExpression {
		// The patterns are this file's, built from escaped names.
		try! NSRegularExpression(pattern: pattern)
	}

	private static func matches(_ expression: NSRegularExpression, _ string: String) -> Bool {
		expression.firstMatch(in: string, range: NSRange(string.startIndex..., in: string)) != nil
	}
}

/// A reference to a scope enum in a case's payload: `SafeDIScope_X.U_Scope`, qualified or not by the seam whose
/// extension declares it, or `Inner.SafeDIScope_X`, another seam's root enum.
private struct ScopeEnumReference {
	init?(_ type: String, extendedType: String) {
		var components = type.trimmingCharacters(in: .whitespaces).split(separator: ".").map(String.init)
		guard let rootIndex = components.firstIndex(where: { GraphFuzzerScopeDeclarations.isRootEnumName($0) }) else { return nil }
		let qualifier = components[..<rootIndex].joined(separator: ".")
		components.removeFirst(rootIndex)
		// A root enum is a seam call's, even the extended type's own, which a call of the seam inside its own tree hands up.
		isOwn = (qualifier.isEmpty || qualifier == extendedType) && components.count > 1
		path = components
	}

	/// Whether the enum is one the extended type declares for its own levels: nested in its root enum. A case that holds a
	/// root enum, the extended type's own included, wraps the enum of a seam the tree calls.
	let isOwn: Bool
	/// The enum's path from its root enum.
	let path: [String]
}

extension GraphFuzzerScopeDeclarations {
	/// Whether `name` is the name of a seam's carrier: a root's, `__safeDI_<Stem>Carrier` or
	/// `__safeDI_<Stem>SendableCarrier`, or a level's, `__safeDI_<Stem>Carrier_<Type>`.
	static func isCarrierName(_ name: String) -> Bool {
		name.range(of: #"^__safeDI_\w+Carrier(_\w+)?$"#, options: .regularExpression) != nil
	}

	/// The path of the scope enum each carrier class any of `files` declares stands for: a root carrier,
	/// `__safeDI_<Stem>Carrier` or, `Sendable`, `__safeDI_<Stem>SendableCarrier`, stands for `SafeDIScope_<Stem>` or
	/// `SafeDISendableScope_<Stem>`, and a level's, `<root carrier>_<Type>`, for that root enum's `<Type>_Scope`. A level's
	/// root is the longest carrier name it extends by `_`, so that a stem holding `_` (an erasure's, `<Filling>_<Returned>`)
	/// is never split; a root's family is read from its declaration, so that a hole type whose name ends in `Sendable` is
	/// never read as a `@Sendable` family, and a level's from the spelling it extends, so that a plain level a `Sendable`
	/// root's member returns, spelled after a plain root the module may not declare, is read as the plain family
	/// (`GraphFuzzerCarrierReaderTests`' `scopeDeclarations_readsLevelCarrierAsPlainFamily_…`).
	static func carrierPaths(in files: some Sequence<String>) -> [String: [String]] {
		var isSendableByName = [String: Bool]()
		let declaration = expression(#"\bfinal class (__safeDI_\w+Carrier(?:_\w+)?)<__safeDI_Built>(\s*:\s*Sendable)?"#)
		for contents in files {
			for match in declaration.matches(in: contents, range: NSRange(contents.startIndex..., in: contents)) {
				guard let nameRange = Range(match.range(at: 1), in: contents) else { continue }
				isSendableByName[String(contents[nameRange])] = match.range(at: 2).location != NSNotFound
			}
		}
		let names = isSendableByName.keys.sorted()
		// A level's name extends its root's own spelling, or, beneath a `Sendable` root, that root's plain spelling,
		// `__safeDI_<Stem>Carrier`: a `Sendable` root's member can return the plain family's level carrier, whose root the
		// module may not declare.
		func plainSpelling(ofRoot root: String) -> String {
			isSendableByName[root] == true && root.hasSuffix("SendableCarrier") ? String(root.dropLast("SendableCarrier".count)) + "Carrier" : root
		}
		func prefix(of name: String, extendedFrom root: String) -> String? {
			guard name != root else { return nil }
			if name.hasPrefix(root + "_") {
				return root
			} else if name.hasPrefix(plainSpelling(ofRoot: root) + "_") {
				return plainSpelling(ofRoot: root)
			} else {
				return nil
			}
		}
		var paths = [String: [String]]()
		for name in names {
			// The longest root a level extends; where both families' roots spell it, the one whose own spelling it extends.
			let root = names
				.compactMap { candidate in prefix(of: name, extendedFrom: candidate).map { (candidate, $0) } }
				.max { ($0.1.count, $0.1 == $0.0 ? 1 : 0) < ($1.1.count, $1.1 == $1.0 ? 1 : 0) }
			// The family is the spelling's the name extends: a level that extends a `Sendable` root's plain spelling is in the
			// plain family, whatever its root's declaration says.
			let rootSpelling = root?.1 ?? name
			let isSendable = rootSpelling == (root?.0 ?? name) && isSendableByName[rootSpelling] == true
			let family = isSendable ? "SendableCarrier" : "Carrier"
			let stem = rootSpelling.hasSuffix(family) ? String(rootSpelling.dropFirst("__safeDI_".count).dropLast(family.count)) : String(rootSpelling.dropFirst("__safeDI_".count))
			let rootEnumName = (isSendable ? "SafeDISendableScope_" : "SafeDIScope_") + stem
			if let (_, matchedPrefix) = root {
				paths[name] = [rootEnumName, String(name.dropFirst(matchedPrefix.count + 1)) + "_Scope"]
			} else {
				paths[name] = [rootEnumName]
			}
		}
		return paths
	}

	/// Whether `name` is the name of a root scope enum: `SafeDIScope_…`, `SafeDISendableScope_…`, or a public mock's.
	static func isRootEnumName(_ name: String) -> Bool {
		name.range(of: #"^SafeDI(?:Sendable)?(?:Mock)?Scope_"#, options: .regularExpression) != nil
	}
}

/// Collects the scope enums each extension of a generated file declares, wherever the extension is, in a conditional
/// block included.
private final class ScopeEnumCollector: SyntaxVisitor {
	private(set) var enums = [GraphFuzzerScopeDeclarations.ScopeEnum]()
	private(set) var valuesStructs = [GraphFuzzerScopeDeclarations.ValuesStruct]()
	/// The scope enum path each carrier of the generated files stands for (`GraphFuzzerScopeDeclarations.carrierPaths(in:)`).
	private let carrierPaths: [String: [String]]

	init(viewMode: SyntaxTreeViewMode, carrierPaths: [String: [String]]) {
		self.carrierPaths = carrierPaths
		super.init(viewMode: viewMode)
	}

	override func visit(_ node: ExtensionDeclSyntax) -> SyntaxVisitorContinueKind {
		let extendedType = node.extendedType.trimmedDescription
		for member in node.memberBlock.members {
			if let enumDeclaration = member.decl.as(EnumDeclSyntax.self), GraphFuzzerScopeDeclarations.isRootEnumName(enumDeclaration.name.text) {
				collect(enumDeclaration, extendedType: extendedType, enclosingPath: [])
			} else if let classDeclaration = member.decl.as(ClassDeclSyntax.self), let path = carrierPaths[classDeclaration.name.text] {
				// A carrier is read as the scope enum it stands for, its members as that enum's cases, so that every oracle judges
				// carriers, builder structs and enums alike. Its run structs (`__safeDI_<Type>Values<N>`), which a member takes,
				// are no enum's values struct: each case is told apart by its label.
				enums.append(GraphFuzzerScopeDeclarations.ScopeEnum(extendedType: extendedType, path: path, cases: carrierCases(of: classDeclaration)))
			}
		}
		return .skipChildren
	}

	/// A case for each stored member of `carrier`, labeled as the member, whose payload is the run struct it takes, unless
	/// the carrier is `Sendable` (the `@Sendable` family's levels carry no values), then each scope enum whose carrier or
	/// builder struct it returns, outermost first; a member that is a carrier, a level that binds nothing, holds that enum
	/// alone.
	private func carrierCases(of carrier: ClassDeclSyntax) -> [GraphFuzzerScopeDeclarations.ScopeCase] {
		let isSendable = carrier.inheritanceClause?.inheritedTypes.contains { $0.type.trimmedDescription == "Sendable" } ?? false
		var cases = [GraphFuzzerScopeDeclarations.ScopeCase]()
		for member in carrier.memberBlock.members {
			guard let variable = member.decl.as(VariableDeclSyntax.self), variable.bindingSpecifier.tokenKind == .keyword(.let) else { continue }
			for binding in variable.bindings {
				guard let type = binding.typeAnnotation?.type else { continue }
				var payload = [String]()
				let returnedType: String
				if let functionType = type.as(FunctionTypeSyntax.self) ?? type.as(AttributedTypeSyntax.self)?.baseType.as(FunctionTypeSyntax.self) {
					payload = isSendable ? [] : functionType.parameters.map(\.type.trimmedDescription)
					returnedType = functionType.returnClause.type.trimmedDescription
				} else {
					returnedType = type.trimmedDescription
				}
				payload += scopeEnumsReferenced(in: returnedType)
				cases.append(GraphFuzzerScopeDeclarations.ScopeCase(label: binding.pattern.trimmedDescription.replacingOccurrences(of: "`", with: ""), payload: payload))
			}
		}
		return cases
	}

	/// Each scope enum whose carrier or builder struct `type` spells, outermost first, a carrier as the enum it stands for,
	/// qualified as `type` qualifies it.
	private func scopeEnumsReferenced(in type: String) -> [String] {
		let suffix = "." + Self.builderStructName
		return type.split { !($0.isLetter || $0.isNumber || $0 == "_" || $0 == ".") }.compactMap { token in
			var components = token.split(separator: ".").map(String.init)
			if let last = components.last, let path = carrierPaths[last] {
				components.removeLast()
				return (components + path).joined(separator: ".")
			}
			guard token.hasSuffix(suffix) else { return nil }
			let enumPath = String(token.dropLast(suffix.count))
			return enumPath.split(separator: ".").contains { GraphFuzzerScopeDeclarations.isRootEnumName(String($0)) } ? enumPath : nil
		}
	}

	/// Whether `structDeclaration` is the payload struct of one of `cases`: not the level's builder struct
	/// (`__safeDI_Builder`), and not the empty struct a member of a `@Sendable` enum's case takes, which no case carries.
	private static func isValuesStruct(_ structDeclaration: StructDeclSyntax, of cases: [GraphFuzzerScopeDeclarations.ScopeCase]) -> Bool {
		let name = structDeclaration.name.text
		return cases.contains { scopeCase in
			scopeCase.payload.contains { $0.split(separator: ".").last.map(String.init) == name }
		}
	}

	/// The cases `enumDeclaration` stands for: those it declares, or, for a seam's enum that is a namespace holding a builder
	/// struct (`__safeDI_Builder`) and no case, one case per member of the struct, as the enum declared them before it took
	/// the struct (`builderStructCases(of:)`). A public mock's enum keeps its cases beside its struct, and those are read.
	private func cases(of enumDeclaration: EnumDeclSyntax) -> [GraphFuzzerScopeDeclarations.ScopeCase] {
		var cases = [GraphFuzzerScopeDeclarations.ScopeCase]()
		for member in enumDeclaration.memberBlock.members {
			guard let caseDeclaration = member.decl.as(EnumCaseDeclSyntax.self) else { continue }
			for element in caseDeclaration.elements {
				// A case named as a keyword is spelled in backticks, which a place's label, read without them, does not spell.
				cases.append(GraphFuzzerScopeDeclarations.ScopeCase(
					label: element.name.text.replacingOccurrences(of: "`", with: ""),
					payload: element.parameterClause?.parameters.map(\.type.trimmedDescription) ?? [],
				))
			}
		}
		guard cases.isEmpty else { return cases }
		for member in enumDeclaration.memberBlock.members {
			if let structDeclaration = member.decl.as(StructDeclSyntax.self), structDeclaration.name.text == Self.builderStructName {
				return builderStructCases(of: structDeclaration)
			}
		}
		return []
	}

	/// The name of the builder struct a seam's scope enum declares in place of its cases.
	private static let builderStructName = "__safeDI_Builder"

	/// A case for each stored member of `builderStruct`, a seam's level's `__safeDI_Builder<__safeDI_Built>`, labeled as the
	/// member, whose payload is what the case it replaces carried: the struct the member takes, unless the struct is
	/// `Sendable` (a `@Sendable` enum's, whose cases carry no values, the member taking an empty struct no case carried),
	/// then each scope enum whose builder struct the member returns, outermost first – a nested enum of the seam's own, an
	/// inner seam's root enum, or, for a place inside a fill, the filled seam's root enum and then the enum of the type the
	/// fill builds. A member returning `__safeDI_Built` or a wrapper's `Builder` is a place, which carries nothing more the
	/// readers read.
	private func builderStructCases(of builderStruct: StructDeclSyntax) -> [GraphFuzzerScopeDeclarations.ScopeCase] {
		let isSendable = builderStruct.inheritanceClause?.inheritedTypes.contains { $0.type.trimmedDescription == "Sendable" } ?? false
		var cases = [GraphFuzzerScopeDeclarations.ScopeCase]()
		for member in builderStruct.memberBlock.members {
			guard let variable = member.decl.as(VariableDeclSyntax.self), variable.bindingSpecifier.tokenKind == .keyword(.let) else { continue }
			for binding in variable.bindings {
				guard let type = binding.typeAnnotation?.type else { continue }
				let functionType = type.as(FunctionTypeSyntax.self) ?? type.as(AttributedTypeSyntax.self)?.baseType.as(FunctionTypeSyntax.self)
				guard let functionType else { continue }
				var payload = isSendable ? [] : functionType.parameters.map(\.type.trimmedDescription)
				payload += scopeEnumsReferenced(in: functionType.returnClause.type.trimmedDescription)
				// A member named as a keyword is spelled in backticks, which a place's label, read without them, does not spell.
				cases.append(GraphFuzzerScopeDeclarations.ScopeCase(label: binding.pattern.trimmedDescription.replacingOccurrences(of: "`", with: ""), payload: payload))
			}
		}
		return cases
	}

	private func collect(_ enumDeclaration: EnumDeclSyntax, extendedType: String, enclosingPath: [String]) {
		let path = enclosingPath + [enumDeclaration.name.text]
		// Each enum before the enums nested in it, so that enums are listed in the order a reader meets them.
		let enumIndex = enums.count
		enums.append(GraphFuzzerScopeDeclarations.ScopeEnum(extendedType: extendedType, path: path, cases: []))
		let cases = cases(of: enumDeclaration)
		var nestedEnums = [EnumDeclSyntax]()
		for member in enumDeclaration.memberBlock.members {
			if let nestedEnum = member.decl.as(EnumDeclSyntax.self) {
				nestedEnums.append(nestedEnum)
			} else if let structDeclaration = member.decl.as(StructDeclSyntax.self), Self.isValuesStruct(structDeclaration, of: cases) {
				var fields = [String]()
				for structMember in structDeclaration.memberBlock.members {
					guard let variable = structMember.decl.as(VariableDeclSyntax.self) else { continue }
					let access = variable.modifiers.map(\.name.text).first { ["public", "package", "internal", "fileprivate", "private"].contains($0) } ?? "internal"
					for binding in variable.bindings {
						guard let typeAnnotation = binding.typeAnnotation else { continue }
						fields.append("\(access) \(binding.pattern.trimmedDescription): \(typeAnnotation.type.trimmedDescription)")
					}
				}
				valuesStructs.append(GraphFuzzerScopeDeclarations.ValuesStruct(extendedType: extendedType, path: path + [structDeclaration.name.text], fields: fields))
			}
		}
		enums[enumIndex] = GraphFuzzerScopeDeclarations.ScopeEnum(extendedType: extendedType, path: path, cases: cases)
		for nestedEnum in nestedEnums {
			collect(nestedEnum, extendedType: extendedType, enclosingPath: path)
		}
	}
}
