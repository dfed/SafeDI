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

/// The `carrier.member` check (rule 3 of the seam contract, as a carrier states it): each closure of a seam's carrier
/// captures only its carrier's carried set, so generated code stores or passes a carrier, never one of its closure members
/// apart from it. A member read and not called – passed as an argument, stored or returned – would let what holds it outlive
/// the carrier's own lifetime rules, so every read of a closure member of a value whose type is a carrier must be the callee
/// of a call, or the value of a `let` that is itself only called. A closure that captures such a `let` holds less than one
/// that captures the carrier, whose other members would live as long as it does. A parameter of a function declared inside
/// the initializer is such a name too: a member may be handed to one that the function only calls, or hands on to a function
/// that does. A member that is itself a carrier (a level that binds nothing) is a carrier, and may be stored.
///
/// The type of a value is read from the generated text alone: a parameter, or a `let` with a type annotation, whose type
/// spells a carrier, and a `let` bound to another carrier, to a call of a carrier's member that returns one, or to a member
/// that is one, however long the way through such members and calls is. A name counts only in the function, closure or block
/// that binds it.
/// A carrier is one any file of the graph declares: a class (`final class __safeDI_…Carrier…<__safeDI_Built>`) or the struct of
/// a level (`struct __safeDI_Builder<__safeDI_Built>`). Two types can declare carriers of one name, so each is known by the
/// types and enums around it (`SafeDIToolGraphFuzzerCarrierMemberTests.membersReadApart_tellsLevelsOfOneNameApart_byTheTypesAroundThem`), and a spelling is looked up from the innermost of those around it outward, as Swift does.
enum GraphFuzzerCarrierMembers {
	/// Each read of a closure member of a carrier in `generatedFiles` that is not the callee of a call, or that is of a `let`
	/// bound to such a member, as `` `<file>` line <n>: `<read>` is read apart from its carrier: <statement> ``, in file name
	/// order and then in source order.
	static func membersReadApart(in generatedFiles: [String: String]) -> [String] {
		let members = carrierMembers(in: generatedFiles)
		guard !members.isEmpty else { return [] }
		var findings = [String]()
		for (fileName, contents) in generatedFiles.sorted(by: { $0.key < $1.key }) where holdsCarriers(contents) {
			let tree = Parser.parse(source: contents)
			let visitor = Visitor(fileName: fileName, converter: SourceLocationConverter(fileName: fileName, tree: tree), members: members)
			visitor.walk(tree)
			findings += visitor.findings
		}
		return findings
	}

	/// How many reads of a carrier's closure members the check judges in `generatedFiles`, or of a level's struct alone.
	static func judgedReadCount(in generatedFiles: [String: String], ofLevelStructsOnly: Bool = false) -> Int {
		let members = carrierMembers(in: generatedFiles)
		guard !members.isEmpty else { return 0 }
		var count = 0
		for (fileName, contents) in generatedFiles where holdsCarriers(contents) {
			let tree = Parser.parse(source: contents)
			let visitor = Visitor(fileName: fileName, converter: SourceLocationConverter(fileName: fileName, tree: tree), members: members)
			visitor.walk(tree)
			count += ofLevelStructsOnly ? visitor.judgedReadCountOfLevelStructs : visitor.judgedReadCount
		}
		return count
	}

	/// A member of a carrier: whether the carrier is the struct of a level, whether the member is a closure, and the carrier it
	/// returns or is, if any.
	struct Member: Equatable {
		let isOfLevelStruct: Bool
		let isClosure: Bool
		let carrier: CarrierSpelling?
	}

	/// A carrier as a type spells it, and the types and enums around that spelling, the outermost first.
	struct CarrierSpelling: Equatable {
		let components: [String]
		let scopes: [String]
	}

	/// Whether `contents` can declare or read a carrier.
	private static func holdsCarriers(_ contents: String) -> Bool {
		contents.contains("Carrier") || contents.contains(levelStructName)
	}

	/// The name that the struct of each level has.
	private static let levelStructName = "__safeDI_Builder"

	/// The members of each carrier the files declare, by the carrier's dotted path from the outermost type around it, and by
	/// member label.
	static func carrierMembers(in generatedFiles: [String: String]) -> [String: [String: Member]] {
		var members = [String: [String: Member]]()
		for (_, contents) in generatedFiles.sorted(by: { $0.key < $1.key }) where holdsCarriers(contents) {
			let collector = CarrierCollector(viewMode: .sourceAccurate)
			collector.walk(Parser.parse(source: contents))
			members.merge(collector.members) { first, _ in first }
		}
		return members
	}

	/// The first carrier that `type` spells, inside `scopes`.
	static func firstCarrier(in type: String, scopes: [String]) -> CarrierSpelling? {
		for token in type.split(whereSeparator: { !($0.isLetter || $0.isNumber || $0 == "_" || $0 == ".") }) {
			let components = token.split(separator: ".").map(String.init)
			guard let last = components.last, isCarrierName(last) else { continue }
			return CarrierSpelling(components: components, scopes: scopes)
		}
		return nil
	}

	private static func isCarrierName(_ name: String) -> Bool {
		name == levelStructName || GraphFuzzerScopeDeclarations.isCarrierName(name)
	}

	/// A walk that knows the extended types and enums around the node it is at.
	private class ScopedVisitor: SyntaxVisitor {
		private(set) var scopes = [String]()

		override func visit(_ node: ExtensionDeclSyntax) -> SyntaxVisitorContinueKind {
			scopes = node.extendedType.trimmedDescription.split(separator: ".").map(String.init)
			return .visitChildren
		}

		override func visitPost(_: ExtensionDeclSyntax) {
			scopes.removeAll()
		}

		override func visit(_ node: EnumDeclSyntax) -> SyntaxVisitorContinueKind {
			scopes.append(node.name.text)
			return .visitChildren
		}

		override func visitPost(_: EnumDeclSyntax) {
			scopes.removeLast()
		}
	}

	private final class CarrierCollector: ScopedVisitor {
		private(set) var members = [String: [String: Member]]()

		override func visit(_ node: ClassDeclSyntax) -> SyntaxVisitorContinueKind {
			collect(node.name.text, node.memberBlock)
		}

		override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind {
			collect(node.name.text, node.memberBlock)
		}

		private func collect(_ name: String, _ memberBlock: MemberBlockSyntax) -> SyntaxVisitorContinueKind {
			guard isCarrierName(name) else { return .visitChildren }
			var carrierMembers = [String: Member]()
			for member in memberBlock.members {
				guard let variable = member.decl.as(VariableDeclSyntax.self) else { continue }
				for binding in variable.bindings {
					guard let type = binding.typeAnnotation?.type else { continue }
					let label = binding.pattern.trimmedDescription.replacingOccurrences(of: "`", with: "")
					if let functionType = type.as(FunctionTypeSyntax.self) ?? type.as(AttributedTypeSyntax.self)?.baseType.as(FunctionTypeSyntax.self) {
						carrierMembers[label] = Member(isOfLevelStruct: name == levelStructName, isClosure: true, carrier: firstCarrier(in: functionType.returnClause.type.trimmedDescription, scopes: scopes))
					} else {
						carrierMembers[label] = Member(isOfLevelStruct: name == levelStructName, isClosure: false, carrier: firstCarrier(in: type.trimmedDescription, scopes: scopes))
					}
				}
			}
			members[(scopes + [name]).joined(separator: ".")] = carrierMembers
			return .skipChildren
		}
	}

	private final class Visitor: ScopedVisitor {
		init(fileName: String, converter: SourceLocationConverter, members: [String: [String: Member]]) {
			self.fileName = fileName
			self.converter = converter
			self.members = members
			super.init(viewMode: .sourceAccurate)
		}

		private(set) var findings = [String]()
		private(set) var judgedReadCount = 0
		private(set) var judgedReadCountOfLevelStructs = 0

		override func visit(_ node: ClassDeclSyntax) -> SyntaxVisitorContinueKind {
			// A carrier's own declaration stores its members; it reads none.
			isCarrierName(node.name.text) ? .skipChildren : .visitChildren
		}

		override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind {
			isCarrierName(node.name.text) ? .skipChildren : .visitChildren
		}

		override func visit(_: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
			openScope()
		}

		override func visitPost(_: FunctionDeclSyntax) {
			closeScope()
		}

		override func visit(_: InitializerDeclSyntax) -> SyntaxVisitorContinueKind {
			openScope()
		}

		override func visitPost(_: InitializerDeclSyntax) {
			closeScope()
		}

		override func visit(_: ClosureExprSyntax) -> SyntaxVisitorContinueKind {
			openScope()
		}

		override func visitPost(_: ClosureExprSyntax) {
			closeScope()
		}

		override func visit(_: CodeBlockSyntax) -> SyntaxVisitorContinueKind {
			openScope()
		}

		override func visitPost(_: CodeBlockSyntax) {
			closeScope()
		}

		override func visit(_ node: FunctionParameterSyntax) -> SyntaxVisitorContinueKind {
			bind((node.secondName ?? node.firstName).text, toValueOf: node.type)
			return .visitChildren
		}

		override func visit(_ node: ClosureParameterSyntax) -> SyntaxVisitorContinueKind {
			bind((node.secondName ?? node.firstName).text, toValueOf: node.type)
			return .visitChildren
		}

		override func visit(_ node: ClosureShorthandParameterSyntax) -> SyntaxVisitorContinueKind {
			bind(node.name.text, toValueOf: nil)
			return .visitChildren
		}

		override func visitPost(_ node: ClosureCaptureSyntax) {
			guard let value = node.initializer?.value else { return }
			bind(node.name.text, toValueOf: nil)
			names.carriers[node.name.text] = carrier(of: value)
		}

		override func visitPost(_ node: PatternBindingSyntax) {
			guard let name = node.pattern.as(IdentifierPatternSyntax.self)?.identifier.text else { return }
			let member = node.initializer.flatMap { closureMember(of: $0.value) }
			if let annotation = node.typeAnnotation, member == nil {
				bind(name, toValueOf: annotation.type)
			} else {
				bind(name, toValueOf: nil)
				names.carriers[name] = node.initializer.flatMap { carrier(of: $0.value) }
			}
			names.members[name] = member
		}

		override func visitPost(_ node: MemberAccessExprSyntax) {
			guard let member = closureMember(of: ExprSyntax(node)) else { return }
			judgedReadCount += 1
			if member.isOfLevelStruct {
				judgedReadCountOfLevelStructs += 1
			}
			guard !isBoundByLet(node) else { return }
			judge(node)
		}

		override func visitPost(_ node: DeclReferenceExprSyntax) {
			guard names.members[node.baseName.text] != nil else { return }
			if let access = node.parent?.as(MemberAccessExprSyntax.self), access.declName.id == node.id {
				return
			}
			judge(node)
		}

		/// Reports `node`, which reads a closure member of a carrier, unless it is the callee of a call or an argument that a
		/// function declared around it only calls.
		private func judge(_ node: some ExprSyntaxProtocol) {
			guard !HandedMember.isOnlyCalled(ExprSyntax(node)) else { return }
			let statement = node.ancestorOrSelf(mapping: { $0.is(CodeBlockItemSyntax.self) ? $0 : nil }) ?? Syntax(node)
			findings.append("`\(fileName)` line \(converter.location(for: node.positionAfterSkippingLeadingTrivia).line): `\(node.trimmedDescription)` is read apart from its carrier: \(statement.trimmedDescription)")
		}

		/// Whether `node` is the whole value of a `let`, whose own reads are judged in its place.
		private func isBoundByLet(_ node: MemberAccessExprSyntax) -> Bool {
			guard let binding = node.parent?.as(InitializerClauseSyntax.self)?.parent?.as(PatternBindingSyntax.self),
			      binding.pattern.is(IdentifierPatternSyntax.self),
			      let variable = binding.parent?.parent?.as(VariableDeclSyntax.self)
			else { return false }
			return variable.bindingSpecifier.tokenKind == .keyword(.let)
		}

		/// The closure member of a carrier that `expression` reads, if it reads one and doesn't call it.
		private func closureMember(of expression: ExprSyntax) -> Member? {
			guard let member = expression.as(MemberAccessExprSyntax.self).flatMap(carrierMember(of:)), member.isClosure else { return nil }
			return member
		}

		/// The member that `memberAccess` reads, if the value before the dot is a carrier.
		private func carrierMember(of memberAccess: MemberAccessExprSyntax) -> Member? {
			guard let carrier = memberAccess.base.flatMap(carrier(of:)) else { return nil }
			return members(ofCarrier: carrier)[memberAccess.declName.baseName.text.replacingOccurrences(of: "`", with: "")]
		}

		/// The members of the carrier that `spelling` means: the one declared in the innermost of the scopes around it that has
		/// it, else the one it names itself, whose path can begin with a module's name.
		private func members(ofCarrier spelling: CarrierSpelling) -> [String: Member] {
			let paths = (0...spelling.scopes.count).reversed().map { spelling.scopes.prefix($0) + spelling.components }
				+ spelling.components.indices.dropFirst().map { Array(spelling.components[$0...]) }
			return paths.lazy.compactMap { [members] in members[$0.joined(separator: ".")] }.first ?? [:]
		}

		/// The carrier `expression` evaluates to: a name of one, a member that is one, or a call of a carrier's member that
		/// returns one.
		private func carrier(of expression: ExprSyntax) -> CarrierSpelling? {
			if let reference = expression.as(DeclReferenceExprSyntax.self) {
				return names.carriers[reference.baseName.text]
			} else if let optionalChaining = expression.as(OptionalChainingExprSyntax.self) {
				return carrier(of: optionalChaining.expression)
			} else if let memberAccess = expression.as(MemberAccessExprSyntax.self) {
				return carrierMember(of: memberAccess).flatMap { $0.isClosure ? nil : $0.carrier }
			} else if let callee = expression.as(FunctionCallExprSyntax.self)?.calledExpression {
				guard let name = callee.as(DeclReferenceExprSyntax.self)?.baseName.text else { return closureMember(of: callee)?.carrier }
				return names.members[name]?.carrier ?? names.carriersReturned[name]
			} else {
				return nil
			}
		}

		private func bind(_ name: String, toValueOf type: TypeSyntax?) {
			let isFunction = type.map { ($0.as(AttributedTypeSyntax.self)?.baseType ?? $0).is(FunctionTypeSyntax.self) } ?? false
			let carrier = type.flatMap { firstCarrier(in: $0.trimmedDescription, scopes: scopes) }
			names.carriers[name] = isFunction ? nil : carrier
			names.carriersReturned[name] = isFunction ? carrier : nil
			names.members[name] = nil
		}

		private func openScope() -> SyntaxVisitorContinueKind {
			namesAround.append(names)
			return .visitChildren
		}

		private func closeScope() {
			names = namesAround.removeLast()
		}

		/// What the names in reach stand for.
		private struct Names {
			/// The carrier that each name was last bound to.
			var carriers = [String: CarrierSpelling]()
			/// The carrier that calling each name returns, for a parameter whose type is a function.
			var carriersReturned = [String: CarrierSpelling]()
			/// The closure member of a carrier that each name was last bound to.
			var members = [String: Member]()
		}

		private let fileName: String
		private let converter: SourceLocationConverter
		private let members: [String: [String: Member]]
		private var names = Names()
		/// The names in reach outside each open function, closure and block, the innermost last.
		private var namesAround = [Names]()
	}
}

/// What the functions declared inside generated code do with a member of a carrier that a call hands them.
private enum HandedMember {
	/// Whether `read` is the callee of a call, or an argument of a call to a function declared in a block around it that only
	/// calls the parameter it is handed as, or hands that parameter on in the same way.
	static func isOnlyCalled(_ read: ExprSyntax) -> Bool {
		var parametersMet = Set<SyntaxIdentifier>()
		return isOnlyCalled(read, parametersMet: &parametersMet)
	}

	private static func isOnlyCalled(_ read: ExprSyntax, parametersMet: inout Set<SyntaxIdentifier>) -> Bool {
		if let call = read.parent?.as(FunctionCallExprSyntax.self), call.calledExpression.id == read.id {
			return true
		}
		guard let (function, parameter) = parameterHanded(read), let body = function.body else { return false }
		// A function of a loop hands its parameter to itself.
		guard parametersMet.insert(parameter.id).inserted else { return true }
		let reads = ReadsOfName((parameter.secondName ?? parameter.firstName).text)
		reads.walk(body)
		return reads.found.allSatisfy { isOnlyCalled($0, parametersMet: &parametersMet) }
	}

	/// The function that a call hands `argument` to, and the parameter it is handed as, if the function is declared in a block
	/// around the call.
	private static func parameterHanded(_ argument: ExprSyntax) -> (function: FunctionDeclSyntax, parameter: FunctionParameterSyntax)? {
		guard let labeled = argument.parent?.as(LabeledExprSyntax.self),
		      let call = labeled.parent?.as(LabeledExprListSyntax.self)?.parent?.as(FunctionCallExprSyntax.self),
		      let name = call.calledExpression.as(DeclReferenceExprSyntax.self)?.baseName.text,
		      let label = labeled.label?.text
		else { return nil }
		var block = call.parent
		while let around = block {
			if let statements = around.as(CodeBlockItemListSyntax.self),
			   let function = statements.lazy.compactMap({ $0.item.as(FunctionDeclSyntax.self) }).first(where: { $0.name.text == name })
			{
				return function.signature.parameterClause.parameters.first { $0.firstName.text == label }.map { (function, $0) }
			}
			block = around.parent
		}
		return nil
	}

	/// Each read of one name.
	private final class ReadsOfName: SyntaxVisitor {
		init(_ name: String) {
			self.name = name
			super.init(viewMode: .sourceAccurate)
		}

		private(set) var found = [ExprSyntax]()

		override func visitPost(_ node: DeclReferenceExprSyntax) {
			guard node.baseName.text == name else { return }
			if let access = node.parent?.as(MemberAccessExprSyntax.self), access.declName.id == node.id {
				return
			}
			found.append(ExprSyntax(node))
		}

		private let name: String
	}
}

@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
extension GraphFuzzerToolRuns {
	/// The failure of a graph whose generated code reads a closure member of a carrier apart from its carrier, in one
	/// module or under the module-info integration of a split of it, or `nil`.
	var carrierMemberReadApartFailure: GraphFuzzerFailure? {
		for (description, files) in judgedGeneratedFiles {
			let findings = GraphFuzzerCarrierMembers.membersReadApart(in: files)
			guard !findings.isEmpty else { continue }
			return GraphFuzzerFailure(
				seed: fixture.seed,
				kind: .carrierMemberReadApart,
				details: "\(findings.joined(separator: "\n"))\n\(description):\n\(files.keys.sorted().map { "// \($0)\n\(files[$0, default: ""])" }.joined(separator: "\n"))",
			)
		}
		return nil
	}
}
