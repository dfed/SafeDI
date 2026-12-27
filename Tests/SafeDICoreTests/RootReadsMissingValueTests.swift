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
import Testing
@testable import SafeDICore

/// The error for a mock that needs a value that nothing hands it (`RootReads.throwMissingValue(in:root:)`). The
/// promotion of a mock root offers every such value or refuses the mock, so no module reaches it, and the test here leaves
/// out what `mock()` takes.
struct RootReadsMissingValueTests {
	// MARK: Tests

	@Test
	func throwMissingValue_namesValueAndType_whenMockNeedsValueNothingHandsIt() throws {
		let (root, module) = try Self.moduleTakingNoValue()
		let reads = RootReads(root: module.roots[0], in: module)
		#expect(Self.message { try reads.throwMissingValue(in: module, root: root) } == Self.expectedMessage)
	}

	// MARK: Private

	private static let expectedMessage = "SafeDI cannot yet generate code for `Root`: mock value missing (`token: Token` for `Root`). Please file an issue with this graph."

	private static func message(of body: () throws -> Void) -> String? {
		do {
			try body()
			return nil
		} catch let error as DependencyTreeGenerator.DependencyTreeGeneratorError {
			return error.sourceDiagnostics.map(\.message).joined(separator: "\n")
		} catch {
			return "\(error)"
		}
	}

	/// The bodies of a module whose mocked `Root` builds a `Child` that requires a `token`, where `mock()` takes none.
	private static func moduleTakingNoValue() throws -> (root: Instantiable, module: TypeBodies) {
		let fileVisitor = FileVisitor()
		fileVisitor.walk(Parser.parse(source: """
		@Instantiable(generateMock: true)
		public final class Root: Instantiable {
			public init(child: Child) {
				self.child = child
			}

			@Instantiated let child: Child
		}

		@Instantiable
		public final class Child: Instantiable {
			public init(token: Token) {
				self.token = token
			}

			@Received let token: Token
		}
		"""))
		let root = try #require(fileVisitor.instantiables.first)
		let rootScope = Scope(instantiable: root)
		rootScope.propertiesToGenerate = zip(root.dependencies, fileVisitor.instantiables.dropFirst()).map { dependency, instantiable in
			.instantiated(dependency.property, Scope(instantiable: instantiable), erasedToConcreteExistential: false)
		}
		let frozenScopeMap = FrozenScopeMap(
			freezing: [(key: root.concreteInstantiable, scope: rootScope)],
			interningIn: ConstructionInternerSpace(declarationsOf: fileVisitor.instantiables),
			escapingTypeNames: EscapingTypeNames(of: [rootScope]),
		)
		let (table, records) = frozenScopeMap.freezing(seamRoots: [rootScope])
		var typeFacts = TypeFactsModuleSet()
		let declarations = typeFacts.declarations(of: records.map { ConstructionScope(table: table, record: $0) }, forMockGeneration: true)
		return try (root, TypeBodies(of: declarations, boundByRoots: [], declaredTypeNames: DeclaredTypeNames(), instantiables: [:], mentionedDeclarations: { TypeAccessProof.MentionedDeclarations(instantiables: [], plainTypeDeclarations: [], reach: .unknown) }))
	}
}
