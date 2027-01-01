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

/// What generated code offers a person who calls it, by entry: the parameters of each `mock()` and generated initializer of
/// a type, and of the initializer of each type a person passes to a mock, `SafeDIOverrides` and `SafeDIMockConfiguration`.
///
/// The value probes can't compare these. A probe of an entry passes what that release's own entry takes, so one that passes
/// a parameter only one release offers is a probe only that release generates, which compares nothing, and no probe passes
/// `safeDIOverrides`. A person's test that passes the parameter stops compiling.
struct GraphFuzzerOfferedParameters: Equatable {
	struct Parameter: Equatable {
		let label: String
		let type: String
		let hasDefault: Bool
	}

	/// The parameters of each entry, `Home.SafeDIOverrides.init`, by its path beneath the type the generated code extends. An
	/// entry declared more than once holds each declaration's.
	let parametersByEntry: [String: [[Parameter]]]

	init(generatedFiles: [String: String]) {
		let collector = Collector(viewMode: .sourceAccurate)
		for (_, contents) in generatedFiles.sorted(by: { $0.key < $1.key }) {
			collector.walk(Parser.parse(source: contents))
		}
		parametersByEntry = collector.parametersByEntry
	}

	/// What a caller of `older` can write that these entries don't take, one line each, in the entries' order: an entry that
	/// is gone, a parameter that is gone or takes another type, one that a call must pass now, and parameters whose order
	/// changed. An entry declared more than once is compared with the declaration that takes the most of it.
	func losses(since older: Self) -> [String] {
		older.parametersByEntry.sorted { $0.key < $1.key }.flatMap { entry, olderDeclarations -> [String] in
			guard let declarations = parametersByEntry[entry] else {
				return ["\(entry) is gone"]
			}
			return olderDeclarations.flatMap { olderParameters in
				declarations.map { Self.losses(from: olderParameters, to: $0) }.min { $0.count < $1.count }.map { losses in losses.map { "\(entry) \($0)" } } ?? []
			}
		}
	}

	/// What these entries take that a caller of `older` couldn’t write, one line each, in the entries’ order, named as what
	/// `older` lacks of them. A further declaration of an entry whose older declarations all stand unchanged is none: every
	/// call of `older` still compiles. Swift can prefer the further one for a call that leaves parameters out. The values of
	/// such calls are for the probes, which write them.
	func additions(since older: Self) -> [String] {
		let changed = parametersByEntry.filter { entry, declarations in
			guard let olderDeclarations = older.parametersByEntry[entry] else { return true }
			return !olderDeclarations.allSatisfy(declarations.contains)
		}
		return older.losses(since: Self(parametersByEntry: changed))
	}

	private init(parametersByEntry: [String: [[Parameter]]]) {
		self.parametersByEntry = parametersByEntry
	}

	private static func losses(from older: [Parameter], to current: [Parameter]) -> [String] {
		var losses = [String]()
		for parameter in older {
			if let kept = current.first(where: { $0.label == parameter.label }) {
				if kept.type != parameter.type {
					losses.append("takes `\(parameter.label)` as `\(kept.type)`, not `\(parameter.type)`")
				}
				if parameter.hasDefault, !kept.hasDefault {
					losses.append("requires `\(parameter.label)`")
				}
			} else {
				losses.append("no longer takes `\(parameter.label)`")
			}
		}
		let olderLabels = older.map(\.label)
		let currentLabels = current.map(\.label)
		losses += current.filter { !$0.hasDefault && !olderLabels.contains($0.label) }.map { "requires `\($0.label)`" }
		let keptLabels = olderLabels.filter(currentLabels.contains)
		if keptLabels != currentLabels.filter(olderLabels.contains) {
			losses.append("takes its parameters in another order")
		}
		return losses
	}

	private final class Collector: SyntaxVisitor {
		private(set) var parametersByEntry = [String: [[Parameter]]]()

		override func visit(_ node: ExtensionDeclSyntax) -> SyntaxVisitorContinueKind {
			enter(node.extendedType.trimmedDescription)
		}

		override func visitPost(_: ExtensionDeclSyntax) {
			path.removeLast()
		}

		override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind {
			enter(node.name.text)
		}

		override func visitPost(_: StructDeclSyntax) {
			path.removeLast()
		}

		override func visit(_ node: EnumDeclSyntax) -> SyntaxVisitorContinueKind {
			enter(node.name.text)
		}

		override func visitPost(_: EnumDeclSyntax) {
			path.removeLast()
		}

		/// A generated class only stores what a structure's initializer took.
		override func visit(_: ClassDeclSyntax) -> SyntaxVisitorContinueKind {
			.skipChildren
		}

		override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
			if node.name.text == "mock" {
				add(node.signature.parameterClause.parameters, to: node.name.text)
			}
			return .skipChildren
		}

		override func visit(_ node: InitializerDeclSyntax) -> SyntaxVisitorContinueKind {
			add(node.signature.parameterClause.parameters, to: "init")
			return .skipChildren
		}

		/// The names of the declarations around the visited one, from the extended type's.
		private var path = [String]()

		private func enter(_ name: String) -> SyntaxVisitorContinueKind {
			path.append(name)
			return .visitChildren
		}

		/// Adds an entry a person calls. Only generated code calls an initializer or passes a type whose name, or a
		/// parameter's, begins with `__safeDI_`, or one beneath a mock's or a seam's scope.
		private func add(_ parameters: FunctionParameterListSyntax, to name: String) {
			guard !path.isEmpty,
			      path.allSatisfy({ !$0.hasPrefix("__safeDI_") && !$0.hasPrefix("SafeDIMockScope_") && !$0.hasPrefix("SafeDISendableMockScope_") && !$0.hasPrefix("SafeDIScope_") && !$0.hasPrefix("SafeDISendableScope_") }),
			      !parameters.contains(where: { $0.firstName.text.hasPrefix("__safeDI_") })
			else { return }
			parametersByEntry[(path + [name]).joined(separator: "."), default: []].append(parameters.map { parameter in
				Parameter(label: parameter.firstName.text, type: parameter.type.trimmedDescription, hasDefault: parameter.defaultValue != nil)
			})
		}
	}
}
