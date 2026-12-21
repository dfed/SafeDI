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

/// The wrappers that are not `Sendable` which the `@Sendable` functions of one root would capture
/// (`ScopeGenerator.NonSendableWrapperCapture`), read from the root's answers. Made only for a root whose answers find that
/// one may be captured (`RootReads.mayCaptureNonSendableWrapper`), so a root that captures none pays nothing for it.
///
/// The walk goes breadth first from the root, a body's reads before its calls and its calls in build order, so the first
/// chain it meets for a read is the shortest, and the first in build order among the shortest. It visits each body once, and
/// each row of a body once for each declaration of a wrapper that answers it.
struct RootCaptures {
	/// What the walk stands at: a body, with or without the wrapper one of its rows is answered by.
	private struct State {
		let body: Int
		/// The state the call is made in, or `nil` for the root's own body.
		let caller: Int?
		var wrapper: Wrapper?
	}

	/// A declared wrapper on its way to what reads it.
	private struct Wrapper {
		let row: Int32
		let property: Property
		/// The body that declares it.
		let declaringBody: Int
		/// The item built by the outermost `@Sendable` function between the declaration and the state, and the body that
		/// binds the item.
		var builder: (property: Property, body: Int)?
	}

	private struct VisitedRow: Hashable {
		let body: Int
		let row: Int32
		let declaringBody: Int
		let property: Property
		let isCaptured: Bool
	}

	/// A read, which is reported once whatever it captures.
	private struct Receive: Hashable {
		let body: ObjectIdentifier
		let label: String
	}

	private let reads: RootReads
	private let module: TypeBodies
	private var states = [State]()
	private var visitedBodies = Set<Int>()
	private var visitedRows = Set<VisitedRow>()
	private var captureByReceive = [Receive: Int]()
	/// The wrappers that reach a receive outside every `@Sendable` function, where the receive names the wrapper: its type
	/// must match theirs too, so the remedy of a capture there names their declarations.
	private var uncapturedByReceive = [Receive: [ScopeGenerator.NonSendableWrapperCapture.OtherWrapperDeclaration]]()
	private(set) var captures = [ScopeGenerator.NonSendableWrapperCapture]()

	init(of reads: RootReads, in module: TypeBodies) {
		self.reads = reads
		self.module = module
		visitedBodies.insert(reads.functions[0].body)
		states.append(State(body: reads.functions[0].body, caller: nil))
		var next = 0
		while next < states.count {
			visit(next)
			next += 1
		}
		for (receive, capture) in captureByReceive {
			for declaration in uncapturedByReceive[receive] ?? [] {
				add(declaration, toCapture: capture)
			}
		}
	}

	private mutating func add(_ declaration: ScopeGenerator.NonSendableWrapperCapture.OtherWrapperDeclaration, toCapture index: Int) {
		let first = captures[index]
		if first.wrapperDeclaringType != declaration.declaringType || first.wrapperDeclarationLocation != declaration.declarationLocation, !first.otherWrapperDeclarations.contains(declaration) {
			captures[index].otherWrapperDeclarations.append(declaration)
		}
	}

	private mutating func visit(_ index: Int) {
		let state = states[index]
		let body = module.bodies[state.body]
		if let wrapper = state.wrapper {
			for read in body.reads where read.answer == .row(wrapper.row) {
				report(read, of: wrapper, at: index)
			}
		}
		for call in body.calls {
			let called = module.bodies[Int(call.body)]
			let item = body.items[Int(call.spot)].property
			for (row, answer) in call.answers.enumerated() {
				let isHeldInstance = isHeldInstance(row: row, ofBody: call.body, calledInPlace: call.isInPlace)
				let wrapper: Wrapper
				if let passed = state.wrapper {
					guard answer == .row(passed.row) else { continue }
					// A function that takes the wrapper's instance captures no wrapper.
					guard passed.builder != nil || !isHeldInstance else { continue }
					wrapper = Wrapper(row: Int32(row), property: passed.property, declaringBody: passed.declaringBody, builder: passed.builder ?? (call.isInSendableFunction ? (item, state.body) : nil))
				} else {
					guard let declared = body.wrapper(answering: answer, of: module.values[Int(called.rows[row].value)], in: call.forms[row]),
					      call.isInSendableFunction || !isHeldInstance
					else { continue }
					wrapper = Wrapper(row: Int32(row), property: declared, declaringBody: state.body, builder: call.isInSendableFunction ? (item, state.body) : nil)
				}
				if visitedRows.insert(VisitedRow(body: Int(call.body), row: Int32(row), declaringBody: wrapper.declaringBody, property: wrapper.property, isCaptured: wrapper.builder != nil)).inserted {
					states.append(State(body: Int(call.body), caller: index, wrapper: wrapper))
				}
			}
			if state.wrapper == nil, !call.isInPlace, visitedBodies.insert(Int(call.body)).inserted {
				states.append(State(body: Int(call.body), caller: index))
			}
		}
	}

	private func isHeldInstance(row: Int, ofBody body: Int32, calledInPlace: Bool) -> Bool {
		!calledInPlace && reads.rows[reads.index(ofRow: Int32(row), in: reads.function(ofBody: body))].isHeldInstance
	}

	/// Reports `read`, which `wrapper` answers at the state of the index `index`: the first time a `@Sendable` function
	/// captures the wrapper as a capture, and for each further declaration as one its remedy names too.
	private mutating func report(_ read: TypeBody.Read, of wrapper: Wrapper, at index: Int) {
		let body = module.bodies[states[index].body]
		let instantiable = body.scope.instantiable
		let label: String
		let received: Property
		if Int(read.spot) < body.items.count, case let .alias(fulfilling, _, _, _) = body.items[Int(read.spot)].kind {
			label = body.items[Int(read.spot)].property.label
			received = fulfilling
		} else {
			label = module.values[Int(read.value)].property.label
			received = instantiable.dependencies.first { $0.property.label == label }?.property ?? module.spellings[Int(read.spelling)]
		}
		let declaring = module.bodies[wrapper.declaringBody].scope.instantiable
		let declaration = ScopeGenerator.NonSendableWrapperCapture.OtherWrapperDeclaration(
			declaringType: declaring.concreteInstantiable,
			declarationLocation: declaring.dependencies.first { $0.property == wrapper.property }?.declarationLocation,
		)
		let receive = Receive(body: ObjectIdentifier(body.scope.identity), label: label)
		guard let builder = wrapper.builder else {
			if !received.propertyType.isConstant {
				uncapturedByReceive[receive, default: []].append(declaration)
			}
			return
		}
		if let capture = captureByReceive[receive] {
			add(declaration, toCapture: capture)
		} else {
			var chain = [TypeDescription]()
			var caller: Int? = index
			while let state = caller {
				chain.append(module.bodies[states[state].body].scope.instantiable.concreteInstantiable)
				caller = states[state].caller
			}
			captureByReceive[receive] = captures.count
			captures.append(ScopeGenerator.NonSendableWrapperCapture(
				receivedProperty: received,
				declarationLocation: instantiable.dependencies.first { $0.property.label == label }?.declarationLocation,
				chain: chain.reversed(),
				sendableBuilder: builder.property,
				sendableBuilderDeclaringType: module.bodies[builder.body].scope.instantiable.concreteInstantiable,
				capturingSeamType: nil,
				capturingFillSeamType: nil,
				capturingFillIsPassedOn: false,
				wrapperProperty: wrapper.property,
				wrapperDeclaringType: declaration.declaringType,
				wrapperDeclarationLocation: declaration.declarationLocation,
			))
		}
	}
}

extension TypeBody {
	/// The property of the body's own that answers a call's row with a wrapper that is not `Sendable`: the wrapper the row
	/// asks for, or a `LazilyInstantiated` of what it asks for.
	fileprivate func wrapper(answering answer: Answer, of value: ReadValue, in form: ReadForm) -> Property? {
		guard form.contains(.isDeclaredLazy) || value.property.propertyType.isNonSendableWrapper else { return nil }
		switch answer {
		case let .item(item), let .made(item):
			return items[Int(item)].property
		case let .forwarded(position):
			return forwarded[Int(position)]
		case .row, .nothing, .notBoundYet:
			return nil
		}
	}
}
