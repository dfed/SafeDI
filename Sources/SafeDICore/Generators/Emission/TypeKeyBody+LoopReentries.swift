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

extension TypeKeyLayout {
	// MARK: Values of loop functions

	/// What becomes of a statement that binds a value for the calls of a loop's functions (`LoopFunctionValue`), or a
	/// function's own re-entry.
	enum LoopValuePlace: Equatable {
		/// Nothing reads the value, so nothing binds it.
		case unread
		/// The one call that reads the value makes it.
		case madeByCall
	}

	/// Where the values the bodies of a public mock's functions bind for their loops' functions are made: each statement
	/// bound where it stands is left out. Each class's statements are read once, last first, so that what only an unread
	/// value reads is unread too.
	func placesOfLoopValues() -> [CallSite: LoopValuePlace] {
		var places = [CallSite: LoopValuePlace]()
		guard !variantBodies.isEmpty else { return places }
		for owner in membersByClass.indices {
			let statements = statements(ofClass: owner)
			guard statements.contains(where: Self.bindsLoopValue) else { continue }
			var readers = [Int: LoopValueReader]()
			func note(_ label: String, readBy reader: LoopValueReader, before index: Int) {
				guard let position = lastPosition(of: label, inClass: owner, before: index), Self.bindsLoopValue(statements[position]) else { return }
				readers[position] = readers[position] == nil ? reader : .several
			}
			for argument in representative(of: owner)?.arguments ?? [] {
				note(argument.label, readBy: .several, before: statements.count)
			}
			for (index, statement) in statements.enumerated().reversed() {
				if Self.bindsLoopValue(statement) {
					switch (readers[index], statement) {
					case (nil, _):
						places[CallSite(owner: owner, index: index)] = .unread
						continue
					case let (.callEnteringAfresh, .alias(record)) where record.loopFunctionValue?.expression != nil:
						places[CallSite(owner: owner, index: index)] = .madeByCall
					case (.callEnteringAfresh, _), (.several, _):
						break
					}
				}
				for (label, reader) in readsOfLoopValues(by: statement, at: index, inClass: owner) {
					note(label, readBy: reader, before: index)
				}
			}
		}
		return places
	}

	/// How a value is read.
	private enum LoopValueReader {
		/// As what one call hands a function where it enters it afresh, after it tried a re-entry.
		case callEnteringAfresh
		/// Otherwise, or more than once.
		case several
	}

	private static func bindsLoopValue(_ statement: Statement) -> Bool {
		switch statement {
		case let .alias(record): record.loopFunctionValue != nil
		case let .closer(record, _): record.reentryUse?.labelsReentryTakes != nil
		case .built, .inline, .function: false
		}
	}

	/// The labels `statement` of `owner`'s body reads, each with how.
	private func readsOfLoopValues(by statement: Statement, at index: Int, inClass owner: Int) -> [(label: String, reader: LoopValueReader)] {
		switch statement {
		case let .built(child), let .function(_, child):
			return (reads[child] + (bodies[child].record?.callCycleArguments.map(\.label) ?? []) + Self.labelsReadByBinding(statement)).map { ($0, .several) }
		case let .inline(record):
			return record.constructionReads.map { ($0.label, .several) }
		case .alias:
			return Self.labelsReadByBinding(statement).map { ($0, .several) }
		case let .closer(record, target):
			let callee = classByBody[target]
			let triesFirst = record.reentryUse?.tried != nil || record.reentryUse?.valueOfSecondFunction != nil
			let namesRead = namesRead(byStatementAt: index, inClass: owner)
			var labels = [(label: String, reader: LoopValueReader)]()
			for label in reads[membersByClass[callee][0]] {
				switch outcomes[callee][label] {
				case .passed: break
				case .captured:
					labels.append((label, .several))
					continue
				// No call provides the label, so the function reads `nil`.
				case .some(.none), nil: continue
				}
				guard !(labelsPassedNilByCall[[owner == 0 ? 0 : membersByClass[owner][0], index]]?.contains(label) ?? false && everyMemberPassesNil(label, inClass: owner, at: index)) else { continue }
				labels.append((namesRead[label] ?? label, triesFirst ? .callEnteringAfresh : .several))
			}
			return labels + (record.passedArguments.flatMap(\.value.reads) + (record.reentryUse?.reads ?? [])).map { ($0.label, .several) }
		}
	}

	/// The labels the binding of a place written as text reads, without those of a function it declares.
	private static func labelsReadByBinding(_ statement: Statement) -> [String] {
		switch statement {
		case let .alias(record), let .function(record, _): record.listedReads.map(\.label) + [record.fulfillingProperty?.label].compactMap(\.self)
		case .built, .inline, .closer: []
		}
	}

	/// How the statement at `index` of `owner`'s body uses the re-entries the body holds, where it is such a call.
	func reentryUse(ofStatementAt index: Int, inClass owner: Int) -> ReentryUse? {
		guard !variantBodies.isEmpty, case let .closer(record, _) = statements(ofClass: owner)[index] else { return ZZnil() }
		return record.reentryUse
	}

	/// The labels the re-entry the function of class `owner` binds is handed, which the function then takes from each call,
	/// also where every call sees one declaration of them.
	func labelsHandedByOwnReentry(ofClass owner: Int) -> Set<String> {
		Set(membersByClass[owner].flatMap { member in
			bodies[member].statements.flatMap { statement -> [String] in
				guard case let .closer(record, _) = statement else { return [] }
				return record.reentryUse?.labelsReentryTakes?.map(\.label) ?? []
			}
		})
	}

	// MARK: Spelling

	/// The binding of a closing place that uses the re-entries its body holds (`ReentryUse`), at `index` of `owner`'s body:
	/// each re-entry or value it tries, then the call of `target`'s function, which makes what it alone hands that function.
	func spelledCall(of target: Int, by record: ClosingPlaceRecord, using use: ReentryUse, inClass owner: Int, at index: Int) -> String? {
		let callee = classByBody[target]
		guard let representative = representative(of: callee), let arguments = spelledCallArguments(toCallOf: callee, inClass: owner, at: index) else { return ZZnil() }
		let isErased = callErases(record.isErased, theFunctionOf: target) && representative.functionReturnType == nil
		let fresh = Self.spelledValue(of: record.property, calling: functionNames[callee], forwarding: representative.forwardedProperties, handing: arguments, isErased: isErased)
		if let labels = use.labelsReentryTakes {
			return "let \(record.boundProperty.asSource) = \(labels.isEmpty ? fresh : "{ (\(labels.map(\.asSource).joined(separator: ", "))) in \(fresh) }")"
		} else if !use.bindsWhereHeld.isEmpty {
			let conditions = (use.bindsWhereMissing.map { ["\($0) == nil"] } ?? []) + use.bindsWhereHeld.map { "let \($0)" }
			return "let \(record.boundProperty.asSource) = if \(conditions.joined(separator: ", ")) { \(fresh) } else { nil }"
		} else {
			var value = fresh
			if let name = use.valueOfSecondFunction {
				value = "if let \(name) { \(name) } else { \(value) }"
			}
			if let tried = use.tried {
				guard let reentry = spelledReentry(tried, building: record.property, inClass: owner, before: index) else { return ZZnil() }
				value = "if let \(tried.name) { \(reentry) } else \(use.valueOfSecondFunction == nil ? "{ \(value) }" : value)"
			}
			return "\(Self.bindingDeclaration(of: record.property, isErased: isErased, isExtension: record.isExtension).spelled) = \(value)"
		}
	}

	/// What `reentry` builds for `property`: its wrapper, or what the wrapper of a constant's re-entry builds. `nil` where the
	/// body holds a label the re-entry takes as a lazy wrapper of the value: handing the re-entry the value would make it
	/// before what the re-entry builds reads it, so the mock is laid out without re-entries.
	func spelledReentry(_ reentry: ReentryUse.Reentry, building property: Property, inClass owner: Int, before index: Int) -> String? {
		var arguments = [String]()
		for handed in reentry.labelsHanded {
			guard let read = handed.read else {
				arguments.append("nil")
				continue
			}
			let declared = type(of: typeLookUp(read.label, inClass: owner, before: index), label: read.label)
			// ZZ: a re-entry that takes the wrapper itself is handed it.
			guard declared?.unwrapped.lazilyInstantiatedInstanceType == nil || declared?.unwrapped == handed.type.unwrapped else {
				ZZtext("LATE1 \(read.label) declared \(declared?.asSource ?? "-") takes \(handed.type.asSource)")
				return ZZnil()
			}
			arguments.append(read.label)
		}
		let wrapper = arguments.isEmpty ? reentry.name : "\(reentry.name)(\(arguments.joined(separator: ", ")))"
		return switch property.propertyType {
		case .erasedInstantiator, .instantiator where reentry.zzRewraps: "\(property.typeDescription.unwrapped.asSource) { \(wrapper).instantiate() }"
		case .constant: "\(wrapper).instantiate()"
		case .lazilyInstantiated, .sendableLazilyInstantiated: "\(property.typeDescription.unwrapped.asSource) { \(wrapper).instantiate() }"
		case .erasedInstantiator, .instantiator, .sendableErasedInstantiator, .sendableInstantiator: wrapper
		}
	}

	/// Whether a place of a public mock whose loops bind re-entries hands a builder a lazy wrapper in place of the value it
	/// takes, which does not compile: the mock is then laid out without re-entries.
	func handsBuilderWrapperOfValue(_ record: AliasPlaceRecord, inClass owner: Int, before index: Int) -> Bool {
		guard bindsLoopReentries else { return false }
		return record.listedReads.contains { read in
			guard case .binding = read.source, let declared = type(of: typeLookUp(read.label, inClass: owner, before: index), label: read.label), let instance = declared.unwrapped.lazilyInstantiatedInstanceType else { return false }
			if read.property.typeDescription.unwrapped == instance.unwrapped {
				ZZtext("LATE2 \(read.label) text \(record.text) declared \(typeLookUp(read.label, inClass: owner, before: index)) owner \(owner)")
			}
			return read.property.typeDescription.unwrapped == instance.unwrapped
		}
	}

	/// The place that binds the value `declaration` is, where the one call that reads it makes it.
	func loopValueMadeByCall(reading declaration: TypeDeclaration) -> (record: AliasPlaceRecord, expression: String)? {
		guard case let .statement(owner, index) = declaration, loopValuePlaces[CallSite(owner: owner, index: index)] == .madeByCall, case let .alias(record) = statements(ofClass: owner)[index] else { return ZZnil() }
		return record.loopFunctionValue?.expression.map { (record, $0) }
	}

	/// What a call hands one parameter.
	struct SpelledCallArgument {
		let label: String
		var value: String
		/// Whether `value` is made for the call: a wrapper's closure captures what it makes, so that it is made once, where
		/// the wrapper is, and what it is made of is not kept.
		var isMadeForCall = false

		var spelled: String {
			"\(label.spelledAsArgumentLabel): \(value)"
		}
	}

	/// A wrapper of `property`, or the constant, built by a call of the function named `functionName`.
	private static func spelledValue(of property: Property, calling functionName: String, forwarding forwardedProperties: [Property], handing arguments: [SpelledCallArgument], isErased: Bool) -> String {
		let captures = property.propertyType.isConstant ? [] : arguments.filter(\.isMadeForCall).map { "\($0.label) = \($0.value)" }
		let handed = arguments.map { argument in
			argument.isMadeForCall && !property.propertyType.isConstant ? SpelledCallArgument(label: argument.label, value: argument.label).spelled : argument.spelled
		}
		return switch property.propertyType {
		case .constant:
			Expression.call(function: functionName, arguments: handed.joined(separator: ", ")).erased(to: property.typeDescription.unwrapped, where: isErased).spelled
		case .instantiator, .erasedInstantiator, .sendableInstantiator, .sendableErasedInstantiator:
			ScopeGenerator.instantiatorExpression(of: property, spelledForConstruction: property.typeDescription.unwrapped.spelledForConstruction, isErased: isErased, handing: functionName, forwardedArguments: (spreadForwardedArguments(of: forwardedProperties) + handed).joined(separator: ", "), onOneLine: true, capturing: captures)
		case .lazilyInstantiated, .sendableLazilyInstantiated:
			ScopeGenerator.lazilyInstantiatedInstantiation(of: property, callingFunctionNamed: functionName, cycleArguments: handed.joined(separator: ", "), erasedToConcreteExistential: isErased, onOneLine: true, capturing: captures)
		}
	}

	private static func bindingDeclaration(of property: Property, isErased: Bool, isExtension: Bool) -> BindingDeclaration {
		switch property.propertyType {
		case .constant:
			BindingDeclaration(property: property, rule: .constant(isErased: isErased, constructedTypeIsPropertyType: false, hasBuilderFunction: true, isExtension: isExtension))
		case .instantiator, .erasedInstantiator, .sendableInstantiator, .sendableErasedInstantiator:
			BindingDeclaration(property: property, rule: .instantiator(isExtension: isExtension, constructionSpellsPropertyType: property.typeDescription.asSource == property.typeDescription.unwrapped.spelledForConstruction))
		case .lazilyInstantiated, .sendableLazilyInstantiated:
			BindingDeclaration(property: property, rule: .lazilyInstantiated)
		}
	}
}

extension LoopFunctionValue {
	/// The expression that makes the value, where the call that reads it may make it.
	var expression: String? {
		switch self {
		case let .madeWhereRead(expression): expression
		case .run: nil
		}
	}
}
