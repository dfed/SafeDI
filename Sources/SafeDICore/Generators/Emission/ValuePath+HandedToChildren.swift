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

extension ValuePath {
	/// The path with `.handedToChildrenByPlacingBody` resolved to `handed`, the overrides the body that places the
	/// path's record hands its children. A record reads its configuration as a member of the term, a chain of member reads
	/// above it, which is walked without recursing, since it can be as deep as the configurations it reads through. A path
	/// that holds the term anywhere else keeps it. A body that hands a node no configuration is known before the node's record is made
	/// (`MockEnteredSlots.hasConfigurationByDeclaration`), and the record then reads none.
	func resolvingHandedToChildrenByPlacingBody(to handed: ValuePath) -> ValuePath {
		resolvingHandedToChildrenByPlacingBody(readingMember: { _ in nil }, otherwise: handed)
	}

	/// The path with `.handedToChildrenByPlacingBody` resolved as `resolvingHandedToChildrenByPlacingBody(to:)` resolves it
	/// to `handed`, except that a member read of the term that `readingMember` gives a value for is that value: a body
	/// that reads each member of its overrides from a local of its own.
	func resolvingHandedToChildrenByPlacingBody(readingMember: (String) -> ValuePath?, otherwise handed: ValuePath) -> ValuePath {
		var members = [String]()
		var current = self
		while case let .memberRead(name, base) = current {
			members.append(name)
			current = base.value
		}
		let resolved: ValuePath
		switch current {
		case .rootDeclaration(ReservedName.handedToChildrenByPlacingBody):
			if let first = members.last, let read = readingMember(first) {
				members.removeLast()
				resolved = read
			} else {
				resolved = handed
			}
		// A field of the configuration stored as a closure is called where the node is built
		// (`NodeRecords.mockConfigurationFieldValue(of:readFrom:storesFieldsAsClosures:)`), so the term is beneath the call,
		// itself beneath no more than the member reads above it.
		case let .call(name, base, arguments, argumentsWrapper):
			resolved = .call(name, of: base.resolvingHandedToChildrenByPlacingBody(readingMember: readingMember, otherwise: handed), arguments: arguments, argumentsWrapper: argumentsWrapper)
		// A splice that is the whole value resolves each value it holds: a call of another module's public mock, built in
		// place, calls the field of its configuration that makes the called mock's overrides
		// (`NodeRecords.callReadsOverridesOfSendableForm(_:in:)`).
		case let .spliced(segments) where members.isEmpty:
			return .spliced(segments.map { segment in
				switch segment {
				case let .value(value):
					.value(value.resolvingHandedToChildrenByPlacingBody(readingMember: readingMember, otherwise: handed))
				case .text,
				     .declaredFunction:
					segment
				}
			})
		// No record holds the term beneath any other splice or path.
		// The loop above leaves no member read.
		case .memberRead,
		     .rootDeclaration,
		     .read,
		     .passedArgument,
		     .implicitMemberCall,
		     .emptyInitialization,
		     .spliced:
			return self
		}
		var wrapped = resolved
		for member in members.reversed() {
			wrapped = .member(member, of: wrapped)
		}
		return wrapped
	}
}

extension PassedArgument {
	/// The argument with `.handedToChildrenByPlacingBody` resolved to `handed`
	/// (`ValuePath.resolvingHandedToChildrenByPlacingBody(readingMember:otherwise:)`).
	func resolvingHandedToChildrenByPlacingBody(readingMember: (String) -> ValuePath?, otherwise handed: ValuePath) -> PassedArgument {
		PassedArgument(parameterName: parameterName, type: type, value: value.resolvingHandedToChildrenByPlacingBody(readingMember: readingMember, otherwise: handed), staysOutsideSendableFunctions: staysOutsideSendableFunctions)
	}
}

extension ConstructionAlternative {
	/// The alternative with `.handedToChildrenByPlacingBody` resolved to `handed`
	/// (`ValuePath.resolvingHandedToChildrenByPlacingBody(readingMember:otherwise:)`) in its closure and in each value that
	/// must be absent.
	func resolvingHandedToChildrenByPlacingBody(readingMember: (String) -> ValuePath?, otherwise handed: ValuePath) -> ConstructionAlternative {
		var alternative = ConstructionAlternative(
			closure: closure.resolvingHandedToChildrenByPlacingBody(readingMember: readingMember, otherwise: handed),
			bindingName: bindingName,
			requiresAbsent: requiresAbsent.map { $0.resolvingHandedToChildrenByPlacingBody(readingMember: readingMember, otherwise: handed) },
			use: use,
			resultWrapper: resultWrapper,
		)
		alternative.positionsCalledWithArgumentAsRead = positionsCalledWithArgumentAsRead
		alternative.argumentsMadeOfOtherArguments = argumentsMadeOfOtherArguments
		return alternative
	}
}

extension BuiltPlaceRecord {
	/// The record with `.handedToChildrenByPlacingBody` resolved to `handed` in every value it holds
	/// (`ValuePath.resolvingHandedToChildrenByPlacingBody(readingMember:otherwise:)`): what its calls hand its function, the closures its
	/// construction tries first, its arguments' values and its construction value. A record that holds no value is itself.
	func resolvingHandedToChildrenByPlacingBody(to handed: ValuePath) -> BuiltPlaceRecord {
		resolvingHandedToChildrenByPlacingBody(readingMember: { _ in nil }, otherwise: handed)
	}

	/// The same, reading each member `readingMember` gives a value for as that value.
	func resolvingHandedToChildrenByPlacingBody(readingMember: (String) -> ValuePath?, otherwise handed: ValuePath) -> BuiltPlaceRecord {
		guard let sharingFields else { return self }
		var record = self
		record.sharingFields = PlaceSharingFields(
			passedArguments: sharingFields.passedArguments.map { $0.resolvingHandedToChildrenByPlacingBody(readingMember: readingMember, otherwise: handed) },
			constructionValue: sharingFields.constructionValue.map { ConstructionValue(value: $0.value.resolvingHandedToChildrenByPlacingBody(readingMember: readingMember, otherwise: handed), resultWrapper: $0.resultWrapper) },
			alternatives: sharingFields.alternatives.map { $0.resolvingHandedToChildrenByPlacingBody(readingMember: readingMember, otherwise: handed) },
			argumentValues: sharingFields.argumentValues.mapValues { $0.resolvingHandedToChildrenByPlacingBody(readingMember: readingMember, otherwise: handed) },
			functionReturnType: sharingFields.functionReturnType,
		)
		return record
	}
}

extension AliasPlaceRecord {
	/// The record with `.handedToChildrenByPlacingBody` resolved to `handed` in the call it writes where its place is
	/// (`InPlaceCall`), whose function captures the configuration of the body that holds it. A record with no such call
	/// is itself.
	func resolvingHandedToChildrenByPlacingBody(to handed: ValuePath) -> AliasPlaceRecord {
		resolvingHandedToChildrenByPlacingBody(readingMember: { _ in nil }, otherwise: handed)
	}

	/// The record resolved as `resolvingHandedToChildrenByPlacingBody(to:)` resolves it, except that a member of the term
	/// that `readingMember` gives a value for is that value
	/// (`ValuePath.resolvingHandedToChildrenByPlacingBody(readingMember:otherwise:)`).
	func resolvingHandedToChildrenByPlacingBody(readingMember: (String) -> ValuePath?, otherwise handed: ValuePath) -> AliasPlaceRecord {
		guard let call else { return self }
		var record = self
		record.call = InPlaceCall(
			record: call.record.resolvingHandedToChildrenByPlacingBody(readingMember: readingMember, otherwise: handed),
			statementsBeforeLeadingStatement: call.statementsBeforeLeadingStatement,
			statementsAfterLeadingStatement: call.statementsAfterLeadingStatement,
		)
		return record
	}
}

extension AliasPlaceRecord {
	/// The record with each read `replacement` gives a value for replaced by that value in the call it writes where its
	/// place is (`BuiltPlaceRecord.replacingReads(by:)`). A record with no such call is itself.
	func replacingReads(by replacement: (PlaceRead) -> ValuePath?) -> AliasPlaceRecord {
		guard let call else { return self }
		var record = self
		record.call = InPlaceCall(
			record: call.record.replacingReads(by: replacement),
			statementsBeforeLeadingStatement: call.statementsBeforeLeadingStatement,
			statementsAfterLeadingStatement: call.statementsAfterLeadingStatement,
		)
		return record
	}
}

extension ValuePath {
	/// The path with each read of the passed argument `name` reading the passed argument `replacement` instead: a value a
	/// function's caller reads of its own parameter, read where another function takes the same value under another name.
	/// A chain of member reads is walked without recursing, as `resolvingHandedToChildrenByPlacingBody` walks it.
	func readingPassedArgument(_ name: String, as replacement: String) -> ValuePath {
		var members = [String]()
		var current = self
		while case let .memberRead(member, base) = current {
			members.append(member)
			current = base.value
		}
		let resolved: ValuePath = switch current {
		case .passedArgument(name):
			.passedArgument(replacement)
		case let .spliced(segments):
			.spliced(segments.map { segment in
				switch segment {
				case let .value(value):
					.value(value.readingPassedArgument(name, as: replacement))
				case .text,
				     .declaredFunction:
					segment
				}
			})
		// A passed argument read beneath a call, which no rebinding a test reaches hands a function, is kept as it is: the
		// caller declines a path that still reads a passed argument the other function does not take.
		case .memberRead,
		     .rootDeclaration,
		     .read,
		     .passedArgument,
		     .call,
		     .implicitMemberCall,
		     .emptyInitialization:
			current
		}
		var wrapped = resolved
		for member in members.reversed() {
			wrapped = .member(member, of: wrapped)
		}
		return wrapped
	}
}

extension ValuePath {
	/// The path with each read `replacement` gives a value for replaced by that value. The chain of member reads above a
	/// read is walked without recursing, as `resolvingHandedToChildrenByPlacingBody(readingMember:otherwise:)` walks it.
	func replacingReads(by replacement: (PlaceRead) -> ValuePath?) -> ValuePath {
		var members = [String]()
		var current = self
		while case let .memberRead(name, base) = current {
			members.append(name)
			current = base.value
		}
		var replaced: ValuePath = switch current {
		case let .read(read):
			replacement(read) ?? current
		case let .call(name, base, arguments, argumentsWrapper):
			.call(name, of: base.replacingReads(by: replacement), arguments: arguments, argumentsWrapper: argumentsWrapper)
		case let .spliced(segments):
			.spliced(segments.map { segment in
				switch segment {
				case let .value(value):
					.value(value.replacingReads(by: replacement))
				case .text,
				     .declaredFunction:
					segment
				}
			})
		// The loop above leaves no member read.
		case .memberRead,
		     .rootDeclaration,
		     .passedArgument,
		     .implicitMemberCall,
		     .emptyInitialization:
			current
		}
		for member in members.reversed() {
			replaced = .member(member, of: replaced)
		}
		return replaced
	}
}

extension BuiltPlaceRecord {
	/// The record with each read `replacement` gives a value for replaced by that value (`ValuePath.replacingReads(by:)`) in
	/// every value it holds: what its calls hand its function, the closures its construction tries first and the values
	/// they must find absent, its arguments' values and its construction value.
	func replacingReads(by replacement: (PlaceRead) -> ValuePath?) -> BuiltPlaceRecord {
		guard let sharingFields else { return self }
		var record = self
		record.sharingFields = PlaceSharingFields(
			passedArguments: sharingFields.passedArguments.map { PassedArgument(parameterName: $0.parameterName, type: $0.type, value: $0.value.replacingReads(by: replacement), staysOutsideSendableFunctions: $0.staysOutsideSendableFunctions) },
			constructionValue: sharingFields.constructionValue.map { ConstructionValue(value: $0.value.replacingReads(by: replacement), resultWrapper: $0.resultWrapper) },
			alternatives: sharingFields.alternatives.map { alternative in
				var replaced = ConstructionAlternative(
					closure: alternative.closure.replacingReads(by: replacement),
					bindingName: alternative.bindingName,
					requiresAbsent: alternative.requiresAbsent.map { $0.replacingReads(by: replacement) },
					use: alternative.use,
					resultWrapper: alternative.resultWrapper,
				)
				replaced.positionsCalledWithArgumentAsRead = alternative.positionsCalledWithArgumentAsRead
				replaced.argumentsMadeOfOtherArguments = alternative.argumentsMadeOfOtherArguments
				return replaced
			},
			argumentValues: sharingFields.argumentValues.mapValues { $0.replacingReads(by: replacement) },
			functionReturnType: sharingFields.functionReturnType,
		)
		return record
	}
}
