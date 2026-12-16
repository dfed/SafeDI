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
	// MARK: Outcomes

	/// The nearest declaration of `label` the type key's code sees before the statement at `index` of `owner`'s body. Where
	/// `readByStatementsOwnInitializer` holds, the read is the statement's own initializer's, which its own declaration of
	/// the label does not hide: a rename under the label it fulfills, `let value: any Valuable = value`, reads the
	/// declaration above it, as the path key's look-up climbs past the statement (`lookUp(_:inBody:before:)`).
	func typeLookUp(_ label: String, inClass owner: Int, before index: Int, readByStatementsOwnInitializer: Bool = false) -> TypeDeclaration {
		if let position = lastPosition(of: label, inClass: owner, before: index) {
			.statement(owner: owner, index: position)
		} else if owner == 0 {
			.none
		} else if parameterLabelsByClass[owner].contains(label) {
			.forwarded(owner: owner, label: label)
		} else if outcomes[owner][label] == .passed {
			.read(owner: owner, label: label)
		} else if outcomes[owner][label] == ReadOutcome.none {
			// A function no call provides the label reads none, though the body that declares it may hold a declaration of
			// the label before it: a `@Sendable` function whose only call is made in a body that declares the label after
			// the call, where the path key reads none, is declared in the root's body after the root's own declaration.
			.none
		} else if hidesDeclarationsAboveLaterOnes, (bodies[membersByClass[owner][0]].positionsByLabel[label]?.last ?? (index - 1)) >= (readByStatementsOwnInitializer ? index + 1 : index) {
			// A body that declares the label at or after the statement answers a read of it inside the body, as the tree does
			// (`bodyAnswers`): the declaration is being built or not built yet, and hides every one above it, so the read finds
			// none. Production keeps the look-up below (`hidesDeclarationsAboveLaterOnes`).
			.none
		} else {
			// A function that captures its read sees the declarations of the body that declares it (`computePlacement`)
			// before its own: the root's, or, as the path key nests a loop's, a function's.
			typeLookUp(label, inClass: placementOwner[owner], before: placementIndex[owner])
		}
	}

	/// The position of the last statement of `owner`'s body before `index` that declares `label`.
	func lastPosition(of label: String, inClass owner: Int, before index: Int) -> Int? {
		// The body `statements(ofClass:)` reads, whose positions of each label are indexed in order: a lookup in the root's
		// long body stays logarithmic.
		Self.lastPosition(in: bodies[owner == 0 ? 0 : membersByClass[owner][0]].positionsByLabel[label], before: index)
	}

	/// The last of `positions`, which ascend, before `index`: a binary search, since a look-up reads it for every label at
	/// every place, so a body of many statements costs a look-up no more than a few.
	static func lastPosition(in positions: [Int]?, before index: Int) -> Int? {
		guard let positions else { return nil }
		var low = 0
		var high = positions.count
		while low < high {
			let middle = (low + high) / 2
			if positions[middle] < index {
				low = middle + 1
			} else {
				high = middle
			}
		}
		return low == 0 ? nil : positions[low - 1]
	}

	/// The type key's declaration for a path declaration.
	func typeDeclaration(for value: PathValue) -> TypeDeclaration {
		switch value {
		case .none:
			.none
		case let .statement(body, index):
			.statement(owner: classByBody[body], index: index)
		case let .forwarded(body, label):
			.forwarded(owner: classByBody[body], label: label)
		case let .cycleParameter(body, label):
			// A variant of the per-type plan whose function captures the root's statement every call passes it holds that
			// statement throughout its body, so a function built inside the body reads the statement, as today's function
			// captures it. The variants' outcomes are settled before any other class asks (`computeOutcomes`).
			if let position = rootStatementsCapturedByVariant[body]?[label],
			   outcomes[classByBody[body]][label] == .captured(.statement(owner: 0, index: position))
			{
				.statement(owner: 0, index: position)
			} else {
				// Any other function reads its cycle parameter from its caller, whatever the outcome of its label: no graph
				// of the fuzzer's corpora settles one as captured or none, and a layout that reads it so is still checked
				// against the path key read by read (`checkEveryRead`).
				.read(owner: classByBody[body], label: label)
			}
		}
	}

	/// Where `owner`'s function is declared: its placement, or, for a function a place written as text declares, each
	/// member's statement, since each member is spelled where its statement is.
	func declarationSites(ofClass owner: Int) -> [CallSite] {
		guard isCallingFunctionClass(owner) else { return [CallSite(owner: placementOwner[owner], index: placementIndex[owner])] }
		return membersByClass[owner].map { member in CallSite(owner: classByBody[bodies[member].parent], index: bodies[member].position) }
	}

	/// What each class's function does with each label it reads. A cycle parameter is read from the caller, or, where a
	/// variant captures it, is the root's statement, so the variants' classes are settled first. Every other class's
	/// outcomes depend only on those of the functions declaring it (`computePlacement`), so one pass after them, outer
	/// functions first, settles them.
	mutating func computeOutcomes() {
		rootStatementsCapturedByVariant = rootStatementsCapturedByVariants()
		outcomes = [[String: ReadOutcome]](repeatedly: [String: ReadOutcome](), count: membersByClass.count)
		for owner in membersByClass.indices.dropFirst() {
			guard let variant = membersByClass[owner].first(where: { variantBodies.contains($0) }) else { continue }
			for label in reads[membersByClass[owner][0]] {
				// Every label a variant of the per-type plan reads from above is a parameter of its body
				// (`CycleVariantRecord.parameters`), or one its body was built with `nil` for, which it reads as `nil`
				// (`variantsReadOnlyTheirCycleParameters`). Its function captures a parameter every call passes one statement of
				// the root's body, declared before the function, and takes every other one.
				let capturedPositions = Set(membersByClass[owner].map { rootStatementsCapturedByVariant[$0]?[label] })
				if !bodies[variant].cycleParameterLabels.contains(label) {
					// A read of a statement of the root's body is of that one declaration at every call, which the function
					// captures where it is declared after it, and takes otherwise, which `variantsCaptureTheRootStatementsTheyRead`
					// refuses: no call passes it.
					let rootPositions = Set(membersByClass[owner].map { member -> Int? in
						guard case let .statement(body, index) = escapingReads[member][label], body == 0 else { return nil }
						return index
					})
					outcomes[owner][label] = if rootPositions == [nil] {
						ReadOutcome.none
					} else if rootPositions.count == 1,
					          let position = rootPositions.first ?? nil,
					          typeLookUp(label, inClass: placementOwner[owner], before: placementIndex[owner]) == .statement(owner: 0, index: position)
					{
						.captured(.statement(owner: 0, index: position))
					} else {
						.passed
					}
				} else if !membersByClass[owner].contains(where: { member in
				          	// ZZ throwaway: a function its own re-entry hands the label takes it.
				          	bodies[member].statements.contains {
				          		if case let .closer(record, _) = $0 {
				          			record.reentryLabels.contains(label)
				          		} else {
				          			false
				          		}
				          	}
				          }), capturedPositions.count == 1,
				          let position = capturedPositions.first ?? nil,
				          typeLookUp(label, inClass: placementOwner[owner], before: placementIndex[owner]) == .statement(owner: 0, index: position)
				{
					outcomes[owner][label] = .captured(.statement(owner: 0, index: position))
				} else {
					outcomes[owner][label] = .passed
				}
			}
		}
		for owner in membersByClass.indices.dropFirst().sorted(by: { (placementDepth[$0], $0) < (placementDepth[$1], $1) }) where !membersByClass[owner].contains(where: { variantBodies.contains($0) }) {
			for label in reads[membersByClass[owner][0]] {
				var values = [PathValue]()
				for member in membersByClass[owner] {
					// A view's places can resolve a label to other declarations outside it, alike in kind and type, each of
					// which its call passes.
					// A place that declares only its function makes no call of it: only its closers pass it anything.
					for edge in bodies[member].edges where bodies[member].record?.declaresOnlyItsFunction != true {
						values.append(resolution(of: label, atPlace: member, edge: edge))
					}
					for closer in closersByTarget[member] ?? [] {
						values.append(closerValue(of: label, closing: closer, onPlace: member))
					}
				}
				let declarations = values.map(typeDeclaration(for:))
				// A label a member's function takes as a cycle parameter, whose calls pass declarations that differ on the path
				// but are one to the type key (an outer and an inner place of one class each declaring it), is passed: a capture
				// would read one of them at every call.
				let callsPassApartCycleParameter = values.contains(where: { $0 != values[0] }) && membersByClass[owner].contains(where: { bodies[$0].cycleParameterLabels.contains(label) })
				let outcome: ReadOutcome = if declarations.allSatisfy({ $0 == .none }) {
					.none
				} else if let first = declarations.first,
				          declarations.allSatisfy({ $0 == first }),
				          !callsPassApartCycleParameter,
				          declarationSites(ofClass: owner).allSatisfy({ typeLookUp(label, inClass: $0.owner, before: $0.index) == first })
				{
					.captured(first)
				} else {
					.passed
				}
				outcomes[owner][label] = outcome
			}
		}
	}

	/// Whether every variant of the per-type plan captures each statement of the root's body it reads without taking it
	/// as a cycle parameter (`computeOutcomes`): no call passes it such a value, so a function that would take one reads
	/// what the path key does not.
	func variantsCaptureTheRootStatementsTheyRead() -> Bool {
		membersByClass.indices.dropFirst().allSatisfy { owner in
			guard let variant = membersByClass[owner].first(where: { variantBodies.contains($0) }) else { return true }
			return outcomes[owner].allSatisfy { label, outcome in
				outcome != .passed || bodies[variant].cycleParameterLabels.contains(label)
			}
		}
	}

	/// For each variant body, the cycle parameters every call passes one statement of the root's body, by its position:
	/// the greatest set where each call passes that statement or the same parameter of a variant body in the set, which
	/// holds that statement. A call of a variant made inside another variant's body passes on that body's parameter, so
	/// the variants of one cycle hold each other's parameters, and only the greatest set finds that they all hold the
	/// root's statement. Each parameter's candidate is the statement its calls pass, directly or through the parameters
	/// that pass it on, found from the calls of the root's body outward; then every candidate some call contradicts is
	/// dropped, until none is.
	func rootStatementsCapturedByVariants() -> [Int: [String: Int]] {
		var captured = [Int: [String: Int]]()
		var assigned = true
		while assigned {
			assigned = false
			for variant in variantBodies.sorted() {
				for label in bodies[variant].cycleParameterLabels.sorted() where captured[variant]?[label] == nil {
					var positions = Set<Int>()
					var passesOtherValue = false
					for closer in closersByTarget[variant] ?? [] {
						switch closerValue(of: label, closing: closer, onPlace: variant) {
						case let .statement(body, index):
							if body == 0 {
								positions.insert(index)
							} else {
								passesOtherValue = true
							}
						case let .cycleParameter(body, passedLabel):
							if passedLabel == label, let position = captured[body]?[label] {
								positions.insert(position)
							}
						case .forwarded,
						     .none:
							passesOtherValue = true
						}
					}
					if !passesOtherValue, positions.count == 1, let position = positions.first {
						captured[variant, default: [:]][label] = position
						assigned = true
					}
				}
			}
		}
		var changed = true
		while changed {
			changed = false
			for variant in captured.keys.sorted() {
				for (label, position) in captured[variant, default: [:]].sorted(by: { $0.key < $1.key }) {
					// The loop above captured the label only where no call passes another statement, a forwarded value or
					// nothing, and every root statement a call passes is the one at `position`; it set aside a cycle parameter
					// it could not judge yet. So only a call that passes a cycle parameter can fail here: one of another label,
					// or of a function that captures the label at no position, or at another.
					let everyCallPassesStatement = (closersByTarget[variant] ?? []).allSatisfy { closer in
						guard case let .cycleParameter(body, passedLabel) = closerValue(of: label, closing: closer, onPlace: variant) else { return true }
						return passedLabel == label && captured[body]?[label] == position
					}
					if !everyCallPassesStatement {
						captured[variant]?[label] = nil
						changed = true
					}
				}
			}
		}
		return captured
	}

	/// What the closing statement `closer` passes the function of `place` for `label`: its argument for a cycle parameter,
	/// else what the place resolves the label to.
	func closerValue(of label: String, closing closer: (body: Int, index: Int), onPlace place: Int) -> PathValue {
		guard bodies[place].cycleParameterLabels.contains(label) else { return resolution(of: label, atPlace: place) }
		guard let argument = cycleArgumentsByCloser[CallSite(owner: closer.body, index: closer.index)]?[label] else { return .none }
		// An argument read by a name apart reads the label itself where a body around the closer hides that name
		// (`nameSeen(by:atEdge:)`), as a call that builds its place reads it (`resolution(of:atPlace:edge:)`).
		guard argument.label == argument.argumentLabel || nameSeen(by: argument, atEdge: (parent: closer.body, position: closer.index)) == argument.label else {
			return pathValue(of: PlaceRead(argumentLabel: argument.argumentLabel, label: argument.argumentLabel, property: Property(label: argument.argumentLabel, typeDescription: argument.property.typeDescription), source: .binding(label: argument.argumentLabel), staysOutsideSendableFunctions: argument.staysOutsideSendableFunctions), inBody: closer.body, before: closer.index)
		}
		return pathValue(of: argument, inBody: closer.body, before: closer.index)
	}

	// MARK: Parameter types

	/// The type of a type key's declaration, `nil` for none or a parameter not typed yet.
	func type(of declaration: TypeDeclaration, label readLabel: String) -> TypeDescription? {
		switch declaration {
		case .none:
			nil
		case let .statement(owner, index):
			property(of: statements(ofClass: owner)[index], label: readLabel)?.typeDescription
		case let .forwarded(owner, label):
			representative(of: owner)?.parameterProperties.first(where: { $0.label == label })?.typeDescription
		case let .read(owner, label):
			parameterTypes[owner][label]
		}
	}

	/// The type of each parameter: the type its calls' declarations share, optional where a call passes `nil` or an
	/// optional value, and the wrapper where any call holds a lazy wrapper. `false` where calls hold types no one parameter
	/// takes.
	mutating func computeParameterTypes() -> Bool {
		parameterTypes = Array(repeatedly: [String: TypeDescription](), count: membersByClass.count)
		// The labels a rename or a text place in each class reads, which the class takes as their declarations type them:
		// a rename reads the type the path key binds it from, and a text place's code, copied as written, reads each value
		// in the type it reads in the path key's code (`checkEveryRead`). A cycle parameter is typed as the path key types
		// it, optional where nothing requires it, whatever reads it; one a text place or a rename reads takes the type the
		// path key's function takes it in, as a lazy cycle's function takes the instance its calls read of their wrapper, and
		// so does one whose calls pass only `nil` or what the function was itself passed for it.
		// The closures below read these copies, not `self`: a closure in a mutating function copies the whole layout each
		// time it is made.
		let bodies = bodies
		let requiredReads = requiredReads
		// The lazy wrappers calls hold for each label: where calls hold two, as a cycle whose members declare it once as a
		// `LazilyInstantiated` and once as a `SendableLazilyInstantiated`, every function takes the value, so each call
		// creates its instance where it is made: a deliberate gap beside the mock, which takes each wrapper and creates its
		// instance at first read ("Eager instances at a lazy cycle's calls" in `cycle-generation.md`).
		// A `@Sendable` call captures the parameter its call reads for each label the called function takes. Where calls
		// hold that label in a `LazilyInstantiated`, the class whose parameter it is takes the instance, which each call
		// holding the wrapper reads where it is made, as 2.4.5 does (Swift 6.2: "capture of non-Sendable type
		// 'LazilyInstantiated<…>' in a '@Sendable' closure"). Each call site is visited here once for each label its callee
		// takes, so the captures add one check to that visit, counted where a call holds a lazy wrapper
		// (`GenerationWork.Step.findingSendableCaptures`).
		var wrappersHeld = [String: Set<String>]()
		var capturedBySendableCall = Array(repeatedly: Set<String>(), count: membersByClass.count)
		var sendableCaptures = [(declaringClass: Int, name: String, label: String)]()
		var sitesVisited = 0
		// The labels each class's calls hold in a `LazilyInstantiated`, directly or through the parameter of the class
		// whose function they are nested in: a `@Sendable` call captures a class's parameter as that class's own calls hold
		// it, so a `LazilyInstantiated` another class's calls hold for the same label takes no instance here.
		var labelsHeldInLazilyInstantiated = Array(repeatedly: Set<String>(), count: membersByClass.count)
		var classesHoldingParameter = Array(repeatedly: [String: [(owner: Int, label: String)]](), count: membersByClass.count)
		var sendableSites = [(owner: Int, label: String, declaration: TypeDeclaration, name: String)]()
		// Whether a mock's `@Sendable` call makes a function nested beneath a `LazilyInstantiated` it reads, for the check at
		// the end.
		var capturesLazyDeclarationInSendableCall = false
		// The calls that pass on a parameter of the class whose function they are in, for the check of a parameter taken as
		// the instance for a `@Sendable` capture at the end.
		var parameterSites = [(owner: Int, label: String, declaringClass: Int, parameter: String)]()
		for owner in membersByClass.indices.dropFirst() {
			// A function nested in another class's function captures that class's parameter (`.captured(.read)`), so a
			// `@Sendable` call of it captures the parameter too. In a mock, one nested beneath a `LazilyInstantiated` it reads
			// a value of (`valueReads`; a read the declaration does not answer reads `nil`) captures that wrapper.
			for label in reads[membersByClass[owner][0]] {
				guard case let .captured(declaration) = outcomes[owner][label] else { continue }
				if case let .read(declaringClass, name) = declaration {
					for site in callSitesByClass[owner] {
						sitesVisited += 1
						if isSendableCall(statements(ofClass: site.owner)[site.index]) {
							sendableCaptures.append((declaringClass, name, label))
						}
					}
				} else if !readsInstancesThroughTakenWrappers, membersByClass[owner].contains(where: { valueReads[$0].contains(label) }), type(of: declaration, label: label)?.unwrapped.propertyType == .lazilyInstantiated {
					for site in callSitesByClass[owner] {
						sitesVisited += 1
						capturesLazyDeclarationInSendableCall = capturesLazyDeclarationInSendableCall || isSendableCall(statements(ofClass: site.owner)[site.index])
					}
				}
			}
			for label in reads[membersByClass[owner][0]] where outcomes[owner][label] == .passed {
				for site in callSitesByClass[owner] where !everyMemberPassesNil(label, inClass: site.owner, at: site.index) {
					let name = nameRead(label, byCallInClass: site.owner, at: site.index)
					let declaration = typeLookUp(name, inClass: site.owner, before: site.index)
					if let type = type(of: declaration, label: name)?.unwrapped, type.lazilyInstantiatedInstanceType != nil {
						wrappersHeld[label, default: []].insert(type.asSource)
						if type.propertyType == .lazilyInstantiated {
							labelsHeldInLazilyInstantiated[owner].insert(label)
						}
					} else if case let .read(declaringClass, parameter) = declaration {
						classesHoldingParameter[declaringClass][parameter, default: []].append((owner, label))
						parameterSites.append((owner, label, declaringClass, parameter))
					}
					sitesVisited += 1
					if isSendableCall(statements(ofClass: site.owner)[site.index]) {
						sendableSites.append((owner, label, declaration, name))
						if case let .read(declaringClass, _) = declaration {
							sendableCaptures.append((declaringClass, name, label))
						}
					}
				}
			}
		}
		// A class whose calls pass on the parameter of a class that holds the label in a `LazilyInstantiated` holds it
		// too: each class and label joins once, and each call site that passes a parameter on is followed once.
		var classesToFollow = labelsHeldInLazilyInstantiated.indices.flatMap { owner in
			labelsHeldInLazilyInstantiated[owner].sorted().map { (owner: owner, label: $0) }
		}
		while let held = classesToFollow.popLast() {
			for holder in classesHoldingParameter[held.owner][held.label, default: []] {
				sitesVisited += 1
				if labelsHeldInLazilyInstantiated[holder.owner].insert(holder.label).inserted {
					classesToFollow.append(holder)
				}
			}
		}
		if !wrappersHeld.isEmpty {
			GenerationWork.record(sitesVisited, by: .findingSendableCaptures)
		}
		for capture in sendableCaptures where labelsHeldInLazilyInstantiated[capture.declaringClass].contains(capture.name) {
			capturedBySendableCall[capture.declaringClass].insert(capture.name)
		}
		// A rename's or a text place's read resolves to the parameter of its own class or of the class that declares the
		// function capturing it (`typeLookUp`), so it is filed under the class whose parameter it reads.
		var labelsTypedAsDeclared = Array(repeatedly: Set<String>(), count: membersByClass.count)
		var cycleParameterTypesReadAsText = Array(repeatedly: [String: TypeDescription](), count: membersByClass.count)
		for owner in membersByClass.indices.dropFirst() {
			for member in membersByClass[owner] {
				for case let (index, .alias(record)) in bodies[member].statements.enumerated() {
					// A rename's fulfilling label, like each label a text place reads, is filed under the class whose
					// declaration its look-up finds: a rename in a function nested in another class's reads that class's
					// parameter.
					var labelsRead = record.listedReads.filter { $0.source != .nil }.map(\.label)
					var renameLabel: String?
					if let label = record.fulfillingProperty?.label {
						if !readsInstancesThroughTakenWrappers, case let .read(declaringClass, _) = typeLookUp(label, inClass: owner, before: index), declaringClass == owner {
							// A mock's rename of its own class's parameter reads the type its calls' declarations share, or its cycle
							// parameter's, as the mock's path key binds it. A deliberate gap beside production and seams, where the class
							// takes the wrapper and the rename reads its instance: taking the wrapper here refuses mocks 2.4.5 and the line
							// generate, since a mock's path key binds the rename from the declaration's own type. The other gap of a
							// mock's layout is the required read of an optional wrapper's instance (`spelledArgumentValues`).
							if let cycleParameter = bodies[member].cycleParameters.first(where: { $0.label == label }) {
								cycleParameterTypesReadAsText[owner][label] = cycleParameter.typeDescription
							} else if !bodies[member].cycleParameterLabels.contains(label) {
								labelsTypedAsDeclared[owner].insert(label)
							}
						} else if !readsInstancesThroughTakenWrappers {
							// A mock's rename of a parameter of another class, as in a function nested in that class's, is filed
							// under its own class as the line files it, so that class takes the wrapper its calls hold and the rename
							// reads it as the mock's path key binds it: the same gap.
							if let cycleParameter = bodies[membersByClass[owner][0]].cycleParameters.first(where: { $0.label == label }) {
								cycleParameterTypesReadAsText[owner][label] = cycleParameter.typeDescription
							}
						} else {
							labelsRead.insert(label, at: 0)
							renameLabel = label
						}
					}
					for label in labelsRead {
						if case let .read(declaringClass, _) = typeLookUp(label, inClass: owner, before: index) {
							// The members of a class take one shape of cycle parameters (`structuralKey`), and `checkEveryRead`
							// checks the type each member's text reads.
							if let cycleParameter = bodies[membersByClass[declaringClass][0]].cycleParameters.first(where: { $0.label == label }) {
								cycleParameterTypesReadAsText[declaringClass][label] = cycleParameter.typeDescription
							} else if !bodies[member].cycleParameterLabels.contains(label) {
								labelsTypedAsDeclared[declaringClass].insert(label)
								// A rename reads the instance through the wrapper its class takes (`renameReads`), so what the class's
								// calls pass it is not climbed for a label only a rename reads: the calls hand on the wrapper.
								guard label != renameLabel || record.listedReads.contains(where: { $0.label == label && $0.source != .nil }) else { continue }
								// What the class's calls pass it is, up the calls that hand it on, a cycle parameter of a class that
								// encloses one, which the text reads in the type the path key's function takes it in too.
								var passingClasses = [declaringClass]
								var visitedClasses: Set = [declaringClass]
								while let passingClass = passingClasses.popLast() {
									for site in callSitesByClass[passingClass] {
										guard case let .read(callerClass, _) = typeLookUp(label, inClass: site.owner, before: site.index), visitedClasses.insert(callerClass).inserted else { continue }
										if let cycleParameter = bodies[membersByClass[callerClass][0]].cycleParameters.first(where: { $0.label == label }) {
											cycleParameterTypesReadAsText[callerClass][label] = cycleParameter.typeDescription
										} else {
											passingClasses.append(callerClass)
										}
									}
								}
							}
						}
					}
				}
			}
		}
		for _ in 0..<16 {
			var changed = false
			for owner in membersByClass.indices.dropFirst() {
				for label in reads[membersByClass[owner][0]] where outcomes[owner][label] == .passed {
					// A variant's parameter takes the type of the declaration its body's answer names, which every call passes,
					// since bodies are told apart by their answers.
					// A type set here can complete a class that passes this parameter on and was typed before it in this pass,
					// so setting one asks for another pass, as the calls' combined types below do.
					if let parameter = variantParameter(labeled: label, inClass: owner) {
						// A parameter the class's text reads, as a seam's fill or a text place does, keeps the value's type, which the
						// text spells (`cycleParameterTypesReadAsText`), and so does one a `@Sendable` call of the class captures.
						// Otherwise the variant takes the wrapper its calls hold, optional where they hold it optionally, and creates
						// the instance at first read.
						var taken = cycleParameterTypesReadAsText[owner][label] == nil && !labelsTypedAsDeclared[owner].contains(label) && !capturedBySendableCall[owner].contains(label) && wrappersHeld[label, default: []].count == 1
							? wrapperPassed(label, inClass: owner, ofValue: parameter.typeDescription) ?? parameter.typeDescription
							: parameter.typeDescription
						// A call of another variant built alike, which the one function serves too, passes `nil` where it answers the
						// read `nil` (`NodeRecords.labelsPassedNil(byCallOf:from:in:labelsAnsweredByVariantsBuiltAlike:)`): the
						// function then takes the value optionally, as 2.4.5 types it.
						if !taken.isOptional, callSitesByClass[owner].contains(where: { everyMemberPassesNil(label, inClass: $0.owner, at: $0.index) }) {
							taken = .optional(taken)
						}
						changed = changed || parameterTypes[owner][label]?.asSource != taken.asSource
						parameterTypes[owner][label] = taken
					} else if let cycleParameterType = cycleParameterTypesReadAsText[owner][label] {
						// Each call passes the value or its wrapper's instance (`spelledArgument(_:passing:to:)`).
						changed = changed || parameterTypes[owner][label]?.asSource != cycleParameterType.asSource
						parameterTypes[owner][label] = cycleParameterType
					} else {
						var types = [TypeDescription?]()
						var isComplete = true
						for site in callSitesByClass[owner].sorted(by: { ($0.owner, $0.index) < ($1.owner, $1.index) }) {
							// A call that passes `nil` for the label (`labelsPassedNilByCall`) holds no value of it, whatever its
							// nearest declaration is: that declaration provides no form the function reads.
							if everyMemberPassesNil(label, inClass: site.owner, at: site.index) {
								types.append(nil)
								continue
							}
							let name = nameRead(label, byCallInClass: site.owner, at: site.index)
							let declaration = typeLookUp(name, inClass: site.owner, before: site.index)
							if case .read = declaration, type(of: declaration, label: name) == nil {
								// A parameter whose type is not known yet passes a value of some type, never `nil`: it is
								// left out until it is known, so it never makes this parameter optional.
								isComplete = false
							} else {
								types.append(type(of: declaration, label: name))
							}
						}
						guard isComplete || parameterTypes[owner][label] == nil else { continue }
						// A label that calls hold in both lazy wrappers, or that a `@Sendable` call of the class captures, is taken as
						// the instance a call holding a wrapper reads (`parameterType(combining:takesOptionalWrapper:)`).
						let takesOptionalWrapper = wrappersHeld[label, default: []].count == 1 && !capturedBySendableCall[owner].contains(label)
						var combined = Self.parameterType(combining: types, takesOptionalWrapper: takesOptionalWrapper)
						if capturedBySendableCall[owner].contains(label), let wrapper = combined, let instance = wrapper.unwrapped.lazilyInstantiatedInstanceType {
							combined = wrapper.isOptional && !instance.isOptional ? .optional(instance) : instance
						}
						// A value nothing in the function requires is taken optionally, as the path key types a cycle's parameter,
						// but for one a rename or a text place in the function reads, which takes the type its calls'
						// declarations share.
						if !labelsTypedAsDeclared[owner].contains(label), let value = combined, !value.isOptional, value.lazilyInstantiatedInstanceType == nil,
						   !membersByClass[owner].contains(where: { requiredReads[$0].contains(label) })
						{
							combined = .optional(value)
						}
						if let combined, parameterTypes[owner][label]?.asSource != combined.asSource {
							parameterTypes[owner][label] = combined
							changed = true
						}
					}
				}
			}
			guard !changed else { continue }
			// A cycle parameter that its calls pass only `nil` or what the function was itself passed for it has no type its
			// calls give: it takes the type the path key's function takes it in, and the types that waited on it follow. A
			// label no call provides, each passing `nil` or finding no declaration, as where the nearest declaration above
			// the cycle is of another type, is none the function takes: it reads `nil`, as the path key's call passes it.
			var typesCycleParameter = false
			for owner in membersByClass.indices.dropFirst() {
				for label in reads[membersByClass[owner][0]] where outcomes[owner][label] == .passed && parameterTypes[owner][label] == nil {
					if let cycleParameter = bodies[membersByClass[owner][0]].cycleParameters.first(where: { $0.label == label }) {
						parameterTypes[owner][label] = cycleParameter.typeDescription
						typesCycleParameter = true
					} else if callSitesByClass[owner].allSatisfy({ site in
						everyMemberPassesNil(label, inClass: site.owner, at: site.index)
							|| typeLookUp(nameRead(label, byCallInClass: site.owner, at: site.index), inClass: site.owner, before: site.index) == .none
					}) {
						outcomes[owner][label] = ReadOutcome.none
						typesCycleParameter = true
					}
				}
			}
			guard typesCycleParameter else { break }
		}
		// A `@Sendable` call captures what it passes, so where its call site holds a `LazilyInstantiated` for a label the
		// function takes, the code does not compile, whether it passes the wrapper or reads its instance inside the closure
		// (Swift 6.2: "capture of non-Sendable type 'LazilyInstantiated<…>' in a '@Sendable' closure"): the layout is
		// refused. A call that holds the value wraps it inside the closure, which captures only the value, and a call that
		// holds a `SendableLazilyInstantiated` captures a `Sendable` wrapper: neither is refused, so the refusal never costs
		// a graph that compiled, in any layout.
		for owner in membersByClass.indices.dropFirst() {
			for label in reads[membersByClass[owner][0]] where outcomes[owner][label] == .passed {
				guard parameterTypes[owner][label] != nil else { return false }
			}
		}
		for site in sendableSites {
			guard type(of: site.declaration, label: site.name)?.unwrapped.propertyType != .lazilyInstantiated else { return false }
		}
		// A mock's `@Sendable` call of a function nested beneath a `LazilyInstantiated` it reads captures that wrapper, as where
		// the mock lays out a loop's second lap beneath the opener that declares it, which does not compile (Swift 6.2:
		// "capture of 'leaf' with non-Sendable type 'LazilyInstantiated<…>' in a '@Sendable' local function"): the layout is
		// refused, as the line refuses the graph. A production root's such capture is reported by
		// `validateSendableBuildersCaptureNoNonSendableWrapper`, whose diagnostic a refusal here would change.
		guard !capturesLazyDeclarationInSendableCall else { return false }
		// A parameter taken as the instance of a `LazilyInstantiated` for a `@Sendable` capture is not handed on in a
		// `SendableLazilyInstantiated`: a read of that wrapper is not answered by the `LazilyInstantiated` declaration whose
		// instance it is, as 2.4.5 answers it `nil`, so the layout is refused, as the line refuses it.
		for site in parameterSites where capturedBySendableCall[site.declaringClass].contains(site.parameter) {
			guard parameterTypes[site.owner][site.label]?.unwrapped.propertyType != .sendableLazilyInstantiated else { return false }
		}
		return true
	}

	/// The lazy wrapper of `value` a call of class `owner` holds for `label`, where every call that holds one in the layout
	/// holds the same wrapper: the function takes it in place of the value, as 2.4.5 takes a lazy cycle's
	/// parameter wherever any call holds a lazy wrapper of it, so the value is created at its first read and a call that
	/// holds the value passes it wrapped. An optional value, which an only-if-available read takes, is taken as the
	/// optional wrapper, which a call that answers the read `nil` passes as `nil`, and the body reads its instance through
	/// the optional, as the mock of the same graph does: reading the instance at the call would create it when the call
	/// is made ("Eager instances at a lazy cycle's calls" in `cycle-generation.md`). `nil` where no call holds one.
	func wrapperPassed(_ label: String, inClass owner: Int, ofValue value: TypeDescription) -> TypeDescription? {
		// The caller checks that every call holding a wrapper of the label holds the same one (`wrappersHeld`), and asks
		// only where a call holds one. Every call of the class is read, whatever its order in the set: each that holds a
		// wrapper holds that one, so the answer, and the count of calls read, are the same on every run.
		var wrapper: TypeDescription?
		var callSitesRead = 0
		for site in callSitesByClass[owner] where !everyMemberPassesNil(label, inClass: site.owner, at: site.index) {
			callSitesRead += 1
			let name = nameRead(label, byCallInClass: site.owner, at: site.index)
			if let type = type(of: typeLookUp(name, inClass: site.owner, before: site.index), label: name)?.unwrapped, type.lazilyInstantiatedInstanceType == value.unwrapped {
				wrapper = value.isOptional ? .optional(type) : type
			}
		}
		GenerationWork.record(callSitesRead, by: .findingLazyWrapperPassed)
		return wrapper
	}

	/// The parameter labeled `label` of the variant of the per-type plan among the members of class `owner`, if any.
	func variantParameter(labeled label: String, inClass owner: Int) -> Property? {
		// A loop, not a lazy chain, whose closures would copy the whole layout.
		for member in membersByClass[owner] where variantBodies.contains(member) {
			if let parameter = bodies[member].cycleParameters.first(where: { $0.label == label }) {
				return parameter
			} else {
				continue
			}
		}
		return nil
	}

	/// The parameter type that takes each of `types`, `nil` for a call that passes `nil`; `nil` where none does.
	static func parameterType(combining types: [TypeDescription?], takesOptionalWrapper: Bool) -> TypeDescription? {
		let values = types.compactMap(\.self)
		guard let first = values.first else { return nil }
		let passesNone = values.count < types.count
		let wrappers = values.filter { $0.unwrapped.lazilyInstantiatedInstanceType != nil }
		if let wrapper = wrappers.first?.unwrapped {
			guard let instanceType = wrapper.lazilyInstantiatedInstanceType else { return nil }
			guard wrappers.allSatisfy({ $0.unwrapped == wrapper }) else {
				// Calls that hold both lazy wrappers of one instance, as a seam's hole bound as a `LazilyInstantiated` beside a
				// `SendableLazilyInstantiated` a cycle member declares, hold no one wrapper the function could take: it takes
				// the instance, as a variant's function does where calls hold two (`wrappersHeld`), and each call passes its
				// wrapper's `instance` (`spelledArgument(_:passing:to:)`), as 2.4.5 does.
				guard !passesNone, values.allSatisfy({ !$0.isOptional && ($0.lazilyInstantiatedInstanceType ?? $0) == instanceType }) else { return nil }
				return instanceType
			}
			let instances = values.filter { $0.unwrapped.lazilyInstantiatedInstanceType == nil }
			if instanceType.isOptional, !instances.isEmpty, !wrappers.contains(where: \.isOptional),
			   instances.allSatisfy({ $0.unwrapped == instanceType.unwrapped })
			{
				// A wrapper of an optional instance beside that instance's values, as a seam's deferred optional parameter
				// beside a declaration of the label by value: the function takes the optional instance, which a call
				// holding the wrapper passes as its `instance` (`spelledArgument(_:passing:to:)`).
				return instanceType
			}
			if !instanceType.isOptional, takesOptionalWrapper || !wrappers.contains(where: \.isOptional), instances.contains(where: \.isOptional),
			   instances.allSatisfy({ $0.unwrapped == instanceType })
			{
				// A wrapper, or the optional wrapper a function above takes, beside its instance read only if available, as a
				// cycle member's function that takes the instance optionally calls a member beneath a declaration of the
				// wrapper: the function takes the optional wrapper, which a call holding the instance passes mapped into the
				// wrapper (`spelledArgument(_:passing:to:)`), so that the call holding the wrapper reads no instance ("Eager
				// instances at a lazy cycle's calls" in `cycle-generation.md`). Where a rename or a text place of the layout
				// reads the label, or calls hold both lazy wrappers of it, the function takes the optional instance, which a
				// call holding the wrapper passes as its `instance`, as the path key types it.
				return takesOptionalWrapper ? .optional(wrapper) : .optional(instanceType)
			}
			guard instances.allSatisfy({ !$0.isOptional && $0 == instanceType }) else { return nil }
			if passesNone || wrappers.contains(where: \.isOptional) {
				// A value beside `nil` or the optional wrapper a function above takes is passed wrapped, as a call holding an
				// optional value is above.
				guard instances.isEmpty || takesOptionalWrapper else { return nil }
				return .optional(wrapper)
			} else {
				return wrapper
			}
		} else {
			let base = first.unwrapped
			guard values.allSatisfy({ $0.unwrapped == base }) else { return nil }
			if let optional = values.first(where: \.isOptional) {
				return optional
			} else if passesNone {
				return .optional(base)
			} else {
				return first
			}
		}
	}

	/// Whether the call at `index` of `owner`'s body passes `nil` for `label` at every member of the class
	/// (`labelsPassedNilByCall`). Where only some members' calls pass it, the class's own function takes the label, and its
	/// members whose calls pass `nil` are handed `nil` for it themselves, so the call passes what the function was handed.
	func everyMemberPassesNil(_ label: String, inClass owner: Int, at index: Int) -> Bool {
		let members = owner == 0 ? [0] : membersByClass[owner]
		return members.allSatisfy { labelsPassedNilByCall[[$0, index]]?.contains(label) == true }
	}
}

extension TypeKeyLayout {
	/// Whether `statement` calls its function from a `@Sendable` closure: a built or closing place whose property is of a
	/// `Sendable…` wrapper or a `@Sendable` closure.
	func isSendableCall(_ statement: Statement) -> Bool {
		switch statement {
		case let .built(body: child):
			bodies[child].record?.property.propertyType.isSendable == true
		case let .closer(record, _):
			record.property.propertyType.isSendable
		case .inline, .alias, .function:
			false
		}
	}
}
