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

/// The names by which a function generated into a type's extension can't name types declared at file scope, since a type nested in
/// the extended one has the name too: in `extension Home`, a bare `Vent` is `Home.Vent` wherever `Home` declares one.
///
/// The function builds types that other declarations name, which mean the type at file scope. It therefore begins with a type alias
/// for each such name, which hides the nested type from its body, of an alias at file scope, where the name means what the
/// declarations mean. The module's name in front of the type's is no way out: a type of the module's name would hide the module.
struct TypeNamesHiddenInExtension: Sendable {
	/// - Parameters:
	///   - extendedType: The type that the function is generated into an extension of.
	///   - functionName: The name of the function.
	///   - bodies: The bodies that the function writes. What fills a library’s place is built in a body of the library’s type, so a
	///     body tells the types it builds apart from those its own type declares.
	///   - instantiables: What fulfills each type, which the function builds under its own name.
	init(in extendedType: TypeDescription, functionNamed functionName: String, writing bodies: some Sequence<TypeBody>, fulfilledBy instantiables: [TypeDescription: Instantiable], declaredTypeNames: DeclaredTypeNames) {
		let hiddenNames = declaredTypeNames.namesAtFileScope(ofTypesNestedIn: extendedType)
		var namesRead = Set<String>()
		func read(_ type: TypeDescription) {
			// Finds no type, so it visits each name that the type holds once.
			_ = type.namesType { path in
				if let name = path.first, hiddenNames.contains(name) {
					namesRead.insert(name)
				}
				return false
			}
		}
		if !hiddenNames.isEmpty {
			for body in bodies {
				GenerationWork.record(1 + body.items.count + body.fulfillers.count + body.scope.instantiable.dependencies.count, by: .findingNamesHiddenInExtensions)
				for item in body.items {
					read(item.property.typeDescription)
				}
				namesRead.formUnion(body.fulfillers.lazy.map(\.outermostTypeName).filter(hiddenNames.contains))
				let declaration = body.scope.instantiable
				read(declaration.concreteInstantiable)
				for dependency in declaration.dependencies {
					read(dependency.property.typeDescription)
					if dependency.source.isInstantiated, let fulfiller = instantiables[dependency.asInstantiatedType] {
						read(fulfiller.concreteInstantiable)
					}
				}
			}
		}
		typeAliases = namesRead.sorted().map { name in
			(name: name, nameAtFileScope: ReservedName.typeAliasName(ofFileScopeTypeNamed: name, in: extendedType, functionNamed: functionName))
		}
	}

	/// The lines that declare, at file scope, what the body's type aliases stand for, each with its line break.
	var linesAtFileScope: String {
		typeAliases.map { "private typealias \($0.nameAtFileScope) = \($0.name)\n" }.joined()
	}

	/// The lines that the body of the function begins with.
	var linesInBody: [String] {
		typeAliases.map { "\(RootCode.rootStatementIndentation)typealias \($0.name) = \($0.nameAtFileScope)" }
	}

	/// Each name that the function writes, sorted, with the name of the alias at file scope.
	private let typeAliases: [(name: String, nameAtFileScope: String)]
}
