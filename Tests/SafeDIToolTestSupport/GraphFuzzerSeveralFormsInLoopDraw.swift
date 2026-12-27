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

/// The “several forms in a loop” draw: a production app of one module in which types built again and again by a loop of
/// builders receive one label in two or three different forms, most of them ones that no one value carries, such as an
/// instance and a builder of its type. A layout that hands each function one value per label refuses such an app.
///
/// `Root` builds `A` through a builder, and now and then through `Other` too. `A` holds two or three readers, by value or
/// through a builder, and a builder of `S1`; `S1` to `S3` each declare `x` and hold the next, and the last builds `A`
/// again. The declarations of `x` are in one form or two (`Form`), `Root` declares `x` too in about half the graphs, and at
/// least two readers receive it in different forms: under its label or renamed, and only if available or, where every place
/// has a value to read, required. In a third of the graphs every type is `Sendable` and every wrapper is the `Sendable` one.
/// Every type declares its properties in the drawn order or, in half the graphs, in reverse.
///
/// What each place holds follows from the draw alone: `UnrolledProductionTree` writes the app’s tree out place by place, each
/// receive reading the nearest declaration above it that carries its form, or `nil`.
///
/// The axes of the shape matrix the draw draws:
/// - Declaration order: drawn (`reversesProperties`).
/// - The form of the declaration, and the form each reader receives: drawn (`Form`), with `Root`'s declaration apart from
///   the types' own.
/// - A type reached under two parents, only one of which provides the label: every graph where `Root` declares no `x`. `A` is
///   built beneath `Root` and beneath the last type of the loop, and in the graphs with two ways in beneath `Other` too.
/// - The type's own property versus the tree's: every graph. Each `S1` to `S3` declares the label its loop hands on.
/// - The receive: required, only if available and renamed are drawn.
///
/// Cells not drawn, each with its reason:
/// - A module boundary, and with it the two integrations: which module declares a type changes no read of a root’s own
///   code. With every type but `Root` in a second module, the root’s code differs only in its `import`.
/// - A position inside a fill, a module that declares or uses a type declared with `generateDependencyTree: true`, and a
///   mock: SafeDI rejects forms there that one value cannot provide together, as the Manual’s “Dependency cycles” says.
///   Forms that one value does provide, an instance and its lazy wrapper, are drawn there without a second form of the
///   label's declaration: by the seam corpus at a place and in a seam, and by `GraphFuzzerMockValueInTwoFormsDraw` in a mock.
/// - A declaration only if available: it is `nil` where nothing fulfills it, in whichever form it is read, and where
///   something does it is handed on as a required one is, only optional.
/// - Other spellings of the type (a closure, a tuple, a nested or generic type, a typealias, a type of another module): one that differs from the declaration’s is
///   another type, as `Y` is, and one that equals it is the same form.
/// - A reader that a nearer declaration of the label hides from the one it could read (`x: LazilyInstantiated<X>` above
///   `x: X`, read as the wrapper): the tool rejects it as hidden, on purpose.
/// - A plain wrapper declared outside a `Sendable` builder and read beneath it: the compiler refuses the capture, whatever
///   form is read.
/// - A receive of the other lazy wrapper than the declared one, and a reader inside `x`’s own tree: the shapes
///   `OtherWrapperBeside`, `OtherWrapperAbove` and `InsideItself` of `SafeDIToolReadsFromAboveValueTests` hold them
///   outside a loop.
/// - A builder that erases its type, one that forwards a value, and a forwarded `x`: the draw is about the forms of `x`,
///   and a forwarded value has only the form it is handed in.
/// - A reader or a type of the loop held lazily: open, since no draw crosses it with several forms. A holder changes when a
///   reader is made, not which form it receives.
/// - A rename of the optional form (`ofType: X?.self`): the spelling draw holds it with one form of a label. The renamed
///   receives here are of the other forms.
///
/// The draw takes a stream of its own (`randomSeedMask`), so no corpus graph changes with it.
///
/// Cost: the ordinary suite judges 40 seeds (`SafeDIToolGraphFuzzerSeveralFormsInLoopDrawTests`), with its other tests
/// about 35 s of processor time in a debug build.
enum GraphFuzzerSeveralFormsInLoopDraw {
	/// "FormLoop" in ASCII.
	static let randomSeedMask: UInt64 = 0x466F726D4C6F6F70

	/// How a declaration or a receive of `x` spells it.
	enum Form: CaseIterable, Equatable {
		case instance
		case lazy
		case builder
		/// The protocol the instance fulfills.
		case existential
		/// An unrelated type.
		case otherType

		/// Whether a receive in this form can read a declaration in `declared`.
		func reads(_ declared: Form) -> Bool {
			switch self {
			case .instance:
				declared == .instance || declared == .lazy
			case .lazy, .builder, .existential, .otherType:
				declared == self
			}
		}

		func spelling(isSendable: Bool) -> String {
			switch self {
			case .instance:
				"X"
			case .lazy:
				isSendable ? "SendableLazilyInstantiated<X>" : "LazilyInstantiated<X>"
			case .builder:
				isSendable ? "SendableInstantiator<X>" : "Instantiator<X>"
			case .existential:
				"any Shape"
			case .otherType:
				"Y"
			}
		}

		/// What follows the property of a line where the spelled type does not name the type that fulfills it.
		var fulfillment: String {
			switch self {
			case .existential:
				" = X"
			case .instance, .lazy, .builder, .otherType:
				""
			}
		}
	}

	/// A type of the loop that receives `x`.
	struct Reader: Equatable {
		let form: Form
		let isRequired: Bool
		let isRenamed: Bool
		/// Whether `A` holds the reader through a builder, rather than by value.
		let isHeldInBuilder: Bool
	}

	/// One seed's draw, before it is spelled as source.
	struct Draw: Equatable {
		let seed: UInt64
		/// The form `Root` declares `x` in, if it does.
		let rootForm: Form?
		/// The forms `S1` and the types it holds declare `x` in.
		let declaredForms: [Form]
		let readers: [Reader]
		let hasTwoWaysIn: Bool
		let isSendable: Bool
		let reversesProperties: Bool

		/// Whether some reader reads what the loop’s types declare and another reads nothing of it.
		var readersPartAtTheDeclarations: Bool {
			let findsADeclaration = readers.map { declaredForms.contains(where: $0.form.reads) }
			return findsADeclaration.contains(true) && findsADeclaration.contains(false)
		}
	}

	static func draw(seed: UInt64) -> Draw {
		var random = GraphFuzzerRandomNumberGenerator(seed: seed ^ randomSeedMask)
		let isSendable = random.percentChance(33)
		let first = random.element(of: Form.allCases)
		let second = random.percentChance(30) ? random.element(of: Form.allCases) : first
		let declaredForms = [first] + (0..<random.integer(in: 0...2)).map { _ in random.percentChance(50) ? first : second }
		// A form that reads some of the types' declarations and not others is hidden from the ones it reads.
		let unhiddenForms = Form.allCases.filter { form in declaredForms.allSatisfy(form.reads) || !declaredForms.contains(where: form.reads) }
		// Half of `Root`'s declarations repeat the types' form, so that a reader can require one at every place.
		let drawnRootForm = random.percentChance(50) ? (random.percentChance(50) ? first : random.element(of: Form.allCases)) : nil
		let formsBeneathRoot = unhiddenForms.filter { form in drawnRootForm.map { !form.reads($0) || declaredForms.allSatisfy(form.reads) } ?? true }
		let rootForm = formsBeneathRoot.count < 2 ? nil : drawnRootForm
		var remainingForms = rootForm == nil ? unhiddenForms : formsBeneathRoot
		// The first reader reads the types' declarations where any form does, so that not every reader gets `nil`.
		let readingForms = remainingForms.filter { declaredForms.allSatisfy($0.reads) }
		var forms = [Form]()
		for index in 0..<random.integer(in: 2...3) where !remainingForms.isEmpty {
			let form = random.element(of: index == 0 && !readingForms.isEmpty ? readingForms : remainingForms)
			forms.append(form)
			remainingForms.removeAll { $0 == form }
		}
		let readers = forms.map { form in
			let alwaysFindsAValue = rootForm.map(form.reads) == true && declaredForms.allSatisfy(form.reads)
			return Reader(
				form: form,
				isRequired: random.percentChance(50) && alwaysFindsAValue,
				isRenamed: random.percentChance(25),
				isHeldInBuilder: random.percentChance(40),
			)
		}
		return Draw(
			seed: seed,
			rootForm: rootForm,
			declaredForms: declaredForms,
			readers: readers,
			hasTwoWaysIn: random.percentChance(40),
			isSendable: isSendable,
			reversesProperties: random.percentChance(50),
		)
	}

	/// `draw`'s app, one line per type, as `UnrolledProductionTree` reads it.
	static func lines(of draw: Draw) -> String {
		let instantiator = draw.isSendable ? "SendableInstantiator" : "Instantiator"
		func declaration(of form: Form) -> String {
			"+ x: \(form.spelling(isSendable: draw.isSendable))\(form.fulfillment)"
		}
		var types = [(name: String, properties: [String])]()
		types.append(("Root", draw.rootForm.map { [declaration(of: $0)] } ?? []))
		types[0].properties.append("+ aBuilder: \(instantiator)<A>")
		if draw.hasTwoWaysIn {
			types[0].properties.append("+ other: Other")
			types.append(("Other", ["+ aBuilder: \(instantiator)<A>"]))
		}
		types.append(("A", draw.readers.enumerated().map { index, reader in
			reader.isHeldInBuilder ? "+ reader\(index)Builder: \(instantiator)<Reader\(index)>" : "+ reader\(index): Reader\(index)"
		} + ["+ s1Builder: \(instantiator)<S1>"]))
		for (index, reader) in draw.readers.enumerated() {
			let sign = reader.isRequired ? "-" : "-?"
			let spelling = reader.form.spelling(isSendable: draw.isSendable)
			let property = reader.isRenamed ? "renamed: \(spelling) from x: \(spelling)" : "x: \(spelling)"
			types.append(("Reader\(index)", ["\(sign) \(property)\(reader.form.fulfillment)"]))
		}
		for (index, form) in draw.declaredForms.enumerated() {
			let isLast = index == draw.declaredForms.count - 1
			types.append(("S\(index + 1)", [declaration(of: form), isLast ? "+ aBuilder: \(instantiator)<A>" : "+ next: S\(index + 2)"]))
		}
		types.append(("X", []))
		types.append(("Y", []))
		return types.map { type in
			"\(draw.isSendable ? "Sendable " : "")\(type.name)\(type.properties.isEmpty ? "" : " = \(type.properties.joined(separator: "; "))")"
		}.joined(separator: "\n")
	}

	/// `draw`'s app and its tree written out.
	///
	/// Four calls of builders in a row reach the readers of the loop’s second round: `Root`’s builder of `A`, `A`’s of `S1`,
	/// the last type’s of `A` again, and that `A`’s of a reader it holds in a builder. Those readers are the first that find
	/// what the loop’s own types declare.
	@available(macOS 13.0, iOS 16.0, tvOS 16.0, watchOS 9.0, *)
	static func tree(of draw: Draw) -> UnrolledProductionTree {
		UnrolledProductionTree("S\(draw.seed)", lines(of: draw), reversesProperties: draw.reversesProperties, depth: 4)
	}
}
