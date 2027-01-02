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

/// How a mock overrides a call it makes of another module's public mock: with the overrides that mock takes itself, or,
/// where it takes none, with a closure in place of the call.
extension TypeBody {
	/// The member of the caller's configuration, or of `SafeDIOverrides`, for the call this body makes, under `name`; `nil`
	/// where nothing overrides it.
	///
	/// A `SafeDIOverrides` isn't `Sendable`, so where a `@Sendable` function captures the member (`isSendable`), and in a
	/// configuration whose members are closures, it is a `@Sendable` closure that makes the overrides.
	/// - Parameter tellsWhetherSet: Whether the member is `nil` where a test sets none, since the mock asks (`MockOverridesBeforePassedValues`).
	func memberOverridingCall(named name: String, isSendable: Bool, tellsWhetherSet: Bool = false) -> MockLowering.ConfigurationRecord.ChildField? {
		let plain: (typeSource: String, defaultValue: String)
		let sendableTypeSource: String
		switch mockConstruction.override {
		case .none, .closure, .configuration:
			return nil
		case .overridesOfCalledMock:
			plain = tellsWhetherSet ? ("\(typeOfCalledMockOverrides.asSource)?", "nil") : (typeOfCalledMockOverrides.asSource, ".init()")
			sendableTypeSource = "(@Sendable () -> \(typeOfCalledMockOverrides.asSource))?"
		case .closureInPlaceOfCall:
			plain = ("(\(closureInPlaceOfCall))?", "nil")
			sendableTypeSource = "(@Sendable \(closureInPlaceOfCall))?"
		}
		return MockLowering.ConfigurationRecord.ChildField(
			name: name,
			typeSource: isSendable ? sendableTypeSource : plain.typeSource,
			defaultValue: isSendable ? "nil" : plain.defaultValue,
			sendableForm: MockLowering.ConfigurationRecord.ChildField.SendableForm(typeSource: sendableTypeSource, defaultValue: "nil", configuredTypeName: nil),
			isSendable: isSendable,
		)
	}

	/// The `SafeDIOverrides` of the called mock.
	var typeOfCalledMockOverrides: TypeDescription {
		.nested(name: ReservedName.mockOverridesTypeName, parentType: scope.instantiable.concreteInstantiable, generics: [])
	}

	/// The type of the closure that takes the place of the call: handed what the call passes the called mock, it returns the
	/// type the caller's property asks for.
	var closureInPlaceOfCall: String {
		"(\(scope.publicMockCall?.leafMockOverrideClosureParameterTypes ?? "")) -> \(returnedType.asSource)"
	}
}

extension MockTypeCodeForm {
	/// The overrides handed the function that calls a public mock, out of `member`, which holds them or a closure that makes
	/// them.
	func overridesOfCalledMock(heldBy member: String, at call: TypeCodeCall) -> String {
		if holdsOverridesAsClosure(at: call) {
			"\(member)?() ?? .init()"
		} else if types.overridesBeforePassedValues.contains(Int(call.call), ofBody: call.caller) {
			"\(member) ?? .init()"
		} else {
			member
		}
	}

	/// Whether the caller's member for `call`, a call of a public mock, is a closure that makes its overrides
	/// (`TypeBody.memberOverridingCall(named:isSendable:)`).
	func holdsOverridesAsClosure(at call: TypeCodeCall) -> Bool {
		let caller = bodies[call.caller]
		return !caller.isRoot && storesFieldsAsClosures(call.caller) || caller.requiresSendableOverride(ofMockCalledAt: call.call)
	}
}

extension TypeBody {
	/// Whether what overrides the type `call` builds is captured by a `@Sendable` function, or sent to an actor.
	func requiresSendableOverride(at call: Int32) -> Bool {
		requiresSendableOverride(ofMockCalledAt: call) || sendsArgumentsToActor
	}

	/// Whether what overrides the public mock that `call` calls is captured by a `@Sendable` function. An actor’s argument
	/// asks for no `@Sendable` there, which 2.4.6 doesn’t ask of a test either.
	func requiresSendableOverride(ofMockCalledAt call: Int32) -> Bool {
		isSendable || items[Int(calls[Int(call)].spot)].property.propertyType.isSendable
	}
}

extension MockTypeCodeForm {
	/// The names `mock()` calls its builders and closures by.
	var namesRead: Set<String> {
		namesBoundBeforeTypes.union(builders.values.map(\.name))
	}

	/// The called mock's builder is formed from the one `mock()` takes for the same places, where a test passes one.
	func handed(_ level: String, for builder: TypeBody.BuilderArgument, ofBody index: Int) -> String {
		buildersRead(for: builder, ofBody: index).reversed().reduce(level) { fillsStruct, taken in
			taken.structValue(fillsStruct: fillsStruct)
		}
	}

	func handedToClosureInPlaceOfCall(for builder: TypeBody.BuilderArgument, ofBody index: Int, calling fill: () -> (value: String, forwardsValue: Bool)?) -> String? {
		guard bodies[index].mockConstruction.override == .closureInPlaceOfCall, let (fill, forwardsValue) = fill() else { return nil }
		let taken = buildersRead(for: builder, ofBody: index)
		let optional = taken.prefix(while: \.isOptional)
		let required = taken.dropFirst(optional.count).first
		if forwardsValue {
			let sendable = self.builder(for: builder.enumKey.holeType, isSendable: true)?.name
			return if required == nil, !builder.enumKey.isSendable, optional.contains(where: { $0.name == sendable }) {
				// Beside a `Sendable` builder, `??` makes the closure `@Sendable` too, and Swift 6.2 fails with "capture of
				// 'session' with non-Sendable type 'Session' in a '@Sendable' closure".
				"{ \(optional.map { "if let \($0.name) { \($0.name)($0) }" }.joined(separator: " else ")) else { \(fill) } }"
			} else {
				(optional.map(\.name) + [required?.name ?? "{ \(fill) }"]).joined(separator: " ?? ")
			}
		} else {
			let last = required.map(\.callForwardingNothing) ?? fill
			return optional.isEmpty ? "{ \(last) }" : "{ \(optional.map { "if let \($0.name) { \($0.callForwardingNothing) }" }.joined(separator: " else ")) else { \(last) } }"
		}
	}

	/// The builders of `mock()` that the call of a public mock, which the body of the index `index` makes, reads for the places
	/// of `builder`. The first that a test passes counts.
	///
	/// A place can take a `Sendable` builder and a plain one apart, and a call reads the one of its own way. Where one function
	/// makes the call both for a plain round and for one that a `@Sendable` function started, it reads the plain one first and
	/// then the `Sendable` one: 2.4.6 wrote two functions there, and a test that passes either builder must still reach it.
	private func buildersRead(for builder: TypeBody.BuilderArgument, ofBody index: Int) -> [MockFilledCallBuilder] {
		guard let taken = self.builder(for: builder, ofBody: index) else { return [] }
		guard types.loopsWithSendableWay.bodiesBuiltBothWays.contains(index), let sendable = self.builder(for: builder.enumKey.holeType, isSendable: true), sendable.name != taken.name else { return [taken] }
		return [taken, sendable]
	}

	/// The builder `mock()` takes for the places of `builder`, of the call that the body of the index `index` makes: a
	/// `Sendable` one where a `@Sendable` function makes the call.
	private func builder(for builder: TypeBody.BuilderArgument, ofBody index: Int) -> MockFilledCallBuilder? {
		self.builder(for: builder.enumKey.holeType, isSendable: builder.enumKey.isSendable || bodies[index].isSendable)
	}

	/// The builder `mock()` takes for places of `holeType`, of the `Sendable` family or not.
	func builder(for holeType: SeamSignature.HoleType, isSendable: Bool) -> MockFilledCallBuilder? {
		// `mock()` takes a `Sendable` builder alone where every call for the places stands beneath a `@Sendable` function in
		// the mock's tree, though a body several places share may make one outside such a function.
		builders[MockFilledCallBuilder.Family(holeType: holeType, isSendable: isSendable)]
			?? (isSendable ? nil : builders[MockFilledCallBuilder.Family(holeType: holeType, isSendable: true)])
	}
}
