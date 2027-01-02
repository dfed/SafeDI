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

/// The public mocks whose tree holds a type that requires a lamp as an optional lazy wrapper, beside types that read the lamp
/// only if available, by value or in another wrapper. They are listed cell by cell rather than drawn by seed.
///
/// `Porch` (module `Feature`, `generateMock: .public`) has a place `motor` that only `App` fills, and builds `Room` and `Nook`.
/// One of the two requires `lamp` as `LazilyInstantiated<Lamp>?` or `SendableLazilyInstantiated<Lamp>?`, so the mock makes a
/// lazy lamp. An app hands only the types that ask for that wrapper a lamp: a type that reads the lamp by value gets `nil`, as
/// an optional wrapper gives no instance. The fault was an error, “mock value missing”, that took this `nil` for a lost value.
///
/// The probes read which of `Porch`, `Room` and `Nook` have a lamp, in the mock and in the finished app, whose `Yard` receives
/// the same wrapper and builds `Porch`.
///
/// Every type’s name starts with `M<number>_`, so that the comparator compiles many graphs into one batch, which
/// `GraphFuzzerTemplateOracle` judges. No corpus graph changes with this draw.
///
/// The axes, the first two crossed with each other:
/// - The wrapper that is required, and whether `Room` or `Nook` requires it.
/// - How `Porch` and the other of the two read the lamp: in each of `Form.allCases`.
/// - Declaration order: `Porch`’s properties as written and reversed, in turn. The fault came in both orders.
///
/// Cells not listed, each with its reason:
/// - A second type that requires the lamp in another form: no app can hold both.
/// - A loop through the mock: `GraphFuzzerSetLazyMockValueInLoopDraw` lists those.
/// - A lamp that a test sets: `SafeDIToolMockSetLazyValueTests` holds those.
@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
enum GraphFuzzerPublicMockBesideLazyValueDraw {
	/// How a type reads the lamp only if available.
	enum Form: CaseIterable, Equatable {
		case value
		case lazy
		case sendableLazy
		case builder
		/// A type of another name under the same label.
		case otherType

		func type(prefix: String) -> String {
			switch self {
			case .value: "\(prefix)Lamp"
			case .lazy: "LazilyInstantiated<\(prefix)Lamp>"
			case .sendableLazy: "SendableLazilyInstantiated<\(prefix)Lamp>"
			case .builder: "Instantiator<\(prefix)Lamp>"
			case .otherType: "\(prefix)Candle"
			}
		}
	}

	struct Cell: Equatable {
		let number: Int
		/// The wrapper one type requires: `lazy` or `sendableLazy`.
		let required: Form
		let isRequiredByRoom: Bool
		let formOfPorch: Form
		/// How the one of `Room` and `Nook` that doesn’t require the wrapper reads the lamp.
		let formOfOther: Form
		let isReversed: Bool

		var typePrefix: String {
			"M\(number)_"
		}
	}

	static let cells: [Cell] = [Form.lazy, .sendableLazy].flatMap { required in
		[false, true].flatMap { isRequiredByRoom in
			Form.allCases.flatMap { formOfPorch in
				Form.allCases.map { formOfOther in
					(required: required, isRequiredByRoom: isRequiredByRoom, formOfPorch: formOfPorch, formOfOther: formOfOther)
				}
			}
		}
	}.enumerated().map { number, choice in
		Cell(
			number: number,
			required: choice.required,
			isRequiredByRoom: choice.isRequiredByRoom,
			formOfPorch: choice.formOfPorch,
			formOfOther: choice.formOfOther,
			isReversed: !number.isMultiple(of: 2),
		)
	}

	private typealias Member = (attribute: String, label: String, type: String)

	/// `Feature` and the finished `App` above it.
	static func modules(of cell: Cell) -> [ModuleFixture] {
		let prefix = cell.typePrefix
		func declaration(_ name: String, macro: String = "@Instantiable", conformances: String = "", _ members: [Member]) -> String {
			"""
			\(macro)
			public final class \(prefix)\(name): Instantiable\(conformances) {
			    public init(\(members.map { "\($0.label): \($0.type)" }.joined(separator: ", "))) {
			\(members.map { "        self.\($0.label) = \($0.label)\n" }.joined())    }

			\(members.map { "    \($0.attribute) public let \($0.label): \($0.type)\n" }.joined())}

			"""
		}
		let requiredType = cell.required.type(prefix: prefix)
		let requiringMember: Member = ("@Received", "lamp", "\(requiredType)?")
		func reading(_ form: Form) -> Member {
			("@Received(onlyIfAvailable: true)", "lamp", "\(form.type(prefix: prefix))?")
		}
		let membersOfPorch: [Member] = [
			("@Instantiated", "motor", "any \(prefix)Motor"),
			reading(cell.formOfPorch),
			("@Instantiated", "room", "\(prefix)Room"),
			("@Instantiated", "nook", "\(prefix)Nook"),
		]
		let feature = [
			"import SafeDI\n",
			"public protocol \(prefix)Motor {}\n",
			declaration("Lamp", conformances: ", Sendable", []),
			declaration("Candle", conformances: ", Sendable", []),
			declaration("Room", [cell.isRequiredByRoom ? requiringMember : reading(cell.formOfOther)]),
			declaration("Nook", [cell.isRequiredByRoom ? reading(cell.formOfOther) : requiringMember]),
			declaration("Porch", macro: "@Instantiable(generateMock: .public)", cell.isReversed ? membersOfPorch.reversed() : membersOfPorch),
		]
		let app = [
			"import Feature\nimport SafeDI\n",
			declaration("Fan", macro: "@Instantiable(fulfillingAdditionalTypes: [(any \(prefix)Motor).self])", conformances: ", \(prefix)Motor", []),
			declaration("Yard", [
				("@Received(fulfilledByDependencyNamed: \"source\", ofType: \(requiredType).self)", "lamp", "\(requiredType)?"),
				("@Instantiated", "porch", "\(prefix)Porch"),
			]),
			declaration("Home", macro: "@Instantiable(isRoot: true)", [
				("@Instantiated", "source", requiredType),
				("@Instantiated", "yard", "\(prefix)Yard"),
			]),
		]
		return [
			ModuleFixture(name: "Feature", packageName: "Shop", swiftFileContentByFilePath: ["Feature.swift": feature.joined(separator: "\n")]),
			ModuleFixture(name: "App", packageName: "Shop", swiftFileContentByFilePath: ["App.swift": app.joined(separator: "\n")], dependencies: ["Feature"]),
		]
	}

	/// Which of `Porch`, `Room` and `Nook` have a lamp, in the mock and in the app: those that ask for the required wrapper.
	static func probePaths(of cell: Cell) -> [GraphFuzzerTemplateDraw.ProbePath] {
		let prefix = cell.typePrefix
		let formsOfTypes = cell.isRequiredByRoom ? [cell.formOfPorch, cell.required, cell.formOfOther] : [cell.formOfPorch, cell.formOfOther, cell.required]
		let expected = formsOfTypes.map { $0 == cell.required ? "a lamp" : "nil" }.joined(separator: ", ")
		return [
			(name: "the mock’s lamps", porch: "\(prefix)Porch.mock(m\(cell.number)_MotorBuilder: { \(prefix)Fan() })"),
			(name: "the app’s lamps", porch: "\(prefix)Home().yard.porch"),
		].map { name, porch in
			.init(
				name: name,
				expression: "{ () -> String in let porch = \(porch); return [porch.lamp == nil, porch.room.lamp == nil, porch.nook.lamp == nil].map { $0 ? \"nil\" : \"a lamp\" }.joined(separator: \", \") }()",
				expected: expected,
			)
		}
	}

	static func graph(of cell: Cell) -> GraphFuzzerTemplateOracle.Graph {
		.init(name: "a public mock beside a lazy value, cell \(cell.number)", modules: modules(of: cell), integration: .moduleInfo, probePaths: probePaths(of: cell))
	}
}
