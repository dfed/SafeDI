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

/// A type of a drawn app, spelled as source: a `Sendable` final class with an initializer that takes each property. The
/// draws of library types that open one another write their types with it.
struct GraphFuzzerDrawnType {
	/// One property: its macro, its label and its type.
	struct Property: Equatable {
		let attribute: String
		let label: String
		let type: String

		static func instantiated(_ label: String, _ type: String) -> Property {
			Property(attribute: "@Instantiated", label: label, type: type)
		}

		static func instantiatedOnlyIfAvailable(_ label: String, _ type: String) -> Property {
			Property(attribute: "@Instantiated(onlyIfAvailable: true)", label: label, type: type)
		}

		static func received(_ label: String, _ type: String) -> Property {
			Property(attribute: "@Received", label: label, type: type)
		}

		static func receivedOnlyIfAvailable(_ label: String, _ type: String) -> Property {
			Property(attribute: "@Received(onlyIfAvailable: true)", label: label, type: type)
		}

		static func forwarded(_ label: String, _ type: String) -> Property {
			Property(attribute: "@Forwarded", label: label, type: type)
		}
	}

	/// How a type is known to SafeDI.
	enum Role: Equatable {
		case plain
		case root
		/// A library's type with a dependency tree of its own.
		case library
	}

	/// How a type opens another.
	enum Opening: CaseIterable, Equatable {
		case builder
		case sendableBuilder
		case lazy

		/// The forms that end a loop. SafeDI refuses one that only lazy values close.
		static let endingALoop = [Opening.builder, .sendableBuilder]

		/// The property that opens `type`, labelled `label` and what the form adds to it.
		func property(_ label: String, _ type: String) -> Property {
			switch self {
			case .builder:
				.instantiated("\(label)Builder", "Instantiator<\(type)>")
			case .sendableBuilder:
				.instantiated("\(label)Builder", "SendableInstantiator<\(type)>")
			case .lazy:
				.instantiated(label, "LazilyInstantiated<\(type)>")
			}
		}

		/// What follows a holder's expression to open `label`.
		func step(_ label: String) -> String {
			switch self {
			case .builder, .sendableBuilder:
				".\(label)Builder.instantiate()"
			case .lazy:
				".\(label).instance"
			}
		}
	}

	let name: String
	var role = Role.plain
	/// The protocol the type fulfills, which it also conforms to.
	var fulfilled: String?
	var properties = [Property]()
	/// Whether the type leaves its module, with its properties and its initializer.
	var isPublic = true

	var source: String {
		let arguments = [
			role == .root ? "isRoot: true" : nil,
			role == .library ? "generateDependencyTree: true" : nil,
			fulfilled.map { "fulfillingAdditionalTypes: [\($0).self]" },
		].compactMap(\.self)
		let access = isPublic ? "public " : ""
		return """
		@Instantiable\(arguments.isEmpty ? "" : "(\(arguments.joined(separator: ", ")))")
		\(access)final class \(name): Instantiable\(fulfilled.map { ", \($0)" } ?? ""), @unchecked Sendable {
		    \(access)init(\(properties.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
		\(properties.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

		\(properties.map { "    \($0.attribute) \(access)let \($0.label): \($0.type)\n" }.joined())}

		"""
	}

	/// The declaration by which a library's module asks for initializers with readable labels beside those only generated code
	/// calls. Swift compiles them with the module, so a draw that sets it judges their code.
	static let readableInitializersConfiguration = "#SafeDIConfiguration(generatePlainDependencyTreeInitializers: true)\n"

	/// A module of `declarations` in one file, in a package of its own, that imports the modules it depends on.
	static func module(_ name: String, _ declarations: [String], dependencies: [String] = [], imports: [String]? = nil) -> ModuleFixture {
		ModuleFixture(
			name: name,
			packageName: "\(name.lowercased())package",
			swiftFileContentByFilePath: ["\(name).swift": ((imports ?? dependencies).map { "import \($0)" } + ["import SafeDI\n"] + declarations).joined(separator: "\n")],
			dependencies: dependencies,
		)
	}
}
