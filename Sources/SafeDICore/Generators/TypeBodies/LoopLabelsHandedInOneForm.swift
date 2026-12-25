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

extension TypeBodies {
	/// The labels a loop of a library's tree hands the types it builds again in one form only, while a fill of the module's
	/// reads another that a type of the loop declares, which `validateCycleLabelsArePassable` reports: each once for the
	/// module, in source order.
	///
	/// The function a loop closes on takes the label as a parameter, made from the forms the library itself receives, since
	/// the library is built before any fill is known. A read of a fill that the parameter doesn't give goes on outward to a
	/// value declared above the loop, which every later round finds again, or finds none, where the same types in one module
	/// hand it the loop's own at every round.
	///
	/// A read that needs a value the parameter holds only optionally is left to the fill judge, which reports it
	/// (`fieldHeldOnlyOptionally`).
	///
	/// The work is one look at each row of what fills a place whose fields hold a loop's label, and at each level the read
	/// passes on its way outward, one walk of the libraries' types beneath the types whose functions take such a label, and
	/// one look at each type of a loop for each form read of a label. A module whose libraries take no label around a loop
	/// costs one look at each member of its levels.
	func loopLabelsHandedInOneForm(callerModuleName: String?) -> [UnpassableCycleLabel] {
		let passingReads = readsPassingLoopParameters()
		guard !passingReads.isEmpty else { return [] }
		let loops = loops(beneath: Set(passingReads.map(\.parameter.takingType)), outside: callerModuleName)
		let loopByType = loops.enumerated().reduce(into: [TypeDescription: Int]()) { loopByType, loop in
			for type in loop.element {
				loopByType[type] = loop.offset
			}
		}
		var redeclarationByRead = [LoopRead: CycleParameter.Redeclaration?]()
		var passed = [LoopLabel: PassedForms]()
		for passing in passingReads {
			guard let loop = loopByType[passing.parameter.takingType] else { continue }
			let loopRead = LoopRead(loop: loop, read: passing.read)
			let declared = redeclarationByRead[loopRead] ?? redeclaration(of: passing.read, among: loops[loop])
			redeclarationByRead[loopRead] = .some(declared)
			guard let declared else { continue }
			let label = LoopLabel(takingType: passing.parameter.takingType, label: passing.read.property.label)
			let forms = passed[label]
			passed[label] = PassedForms(
				handed: (forms?.handed ?? []).union([passing.parameter.property]),
				read: (forms?.read ?? []).union([passing.read]),
				redeclaration: forms?.redeclaration.preceding(declared) ?? declared,
			)
		}
		return passed
			.compactMap { label, forms in unpassableLabel(label, forms) }
			.sorted { Dependency.DeclarationLocation.precedesInSourceOrder($0.receiver.declarationLocation, $1.receiver.declarationLocation) }
	}

	/// A read of a label that a type of the loop of the index may declare.
	private struct LoopRead: Hashable {
		let loop: Int
		let read: TypeBody.ReadValue
	}

	/// The reads that a fill makes at a place whose fields hold the label as a loop's parameter in a form that doesn't give
	/// them, and that find what was declared above the loop, if anything, each with the parameter.
	private func readsPassingLoopParameters() -> Set<PassingRead> {
		guard bodies.contains(where: { $0.members.contains { !$0.loopParameters.isEmpty } }) else { return [] }
		// The rows of levels' bodies that each row of another's answers, and the rows that find what a round of the loop
		// doesn't make again: a value of a level around the loop, or none.
		var rowsAnsweredBy = [LevelRow: [LevelRow]]()
		var toVisit = [LevelRow]()
		// The rows a level hands its own value where the loop opens it again, so that each round finds its own.
		var rowsHandedInRound = Set<LevelRow>()
		for index in bodies.indices {
			for call in bodies[index].calls where bodies[Int(call.body)].formsLevel {
				for (position, answer) in call.answers.enumerated() {
					let row = LevelRow(body: Int(call.body), row: Int32(position))
					switch whereReadGoes(answeredBy: answer, inBodyAt: index) {
					case .found:
						break
					case .field:
						if opensAgain(bodies[Int(call.body)], inBodyAt: index) {
							rowsHandedInRound.insert(row)
						} else {
							toVisit.append(row)
						}
					case let .up(above):
						rowsAnsweredBy[above, default: []].append(row)
					case .outside:
						toVisit.append(row)
					}
				}
			}
		}
		var rowsReadPastLoop = Set<LevelRow>()
		var steps = 0
		while let row = toVisit.popLast() {
			steps += 1
			if !rowsHandedInRound.contains(row), rowsReadPastLoop.insert(row).inserted {
				toVisit += rowsAnsweredBy[row] ?? []
			}
		}
		var passingReads = Set<PassingRead>()
		for index in bodies.indices {
			for call in bodies[index].calls where bodies[index].members.indices.contains(Int(call.spot)) {
				for parameter in bodies[index].members[Int(call.spot)].loopParameters {
					for (row, answer) in call.answers.enumerated() {
						steps += 1
						let read = values[Int(bodies[Int(call.body)].rows[row].value)]
						guard read.property.label == parameter.property.label, !Self.gives(parameter.property, read) else { continue }
						// A level's own body passes each read it doesn't find on up, never outside (`whereReadGoes`).
						if case let .up(above) = whereReadGoes(answeredBy: answer, inBodyAt: index), rowsReadPastLoop.contains(above) {
							passingReads.insert(PassingRead(parameter: parameter, read: read))
						}
					}
				}
			}
		}
		GenerationWork.record(steps, by: .answeringReadsFromAbove)
		return passingReads
	}

	/// A row of a level's body, or of the body that builds what a level's places hold.
	private struct LevelRow: Hashable {
		let body: Int
		let row: Int32
	}

	/// Where a read made in a level goes on to.
	private enum ReadTarget {
		/// To no value of the levels around the call: the read is of the place being built, or its value is bound later.
		case found
		/// To a value that the library hands at the member that makes the call.
		case field
		/// To what answers the row, in the levels around the call.
		case up(LevelRow)
		/// Past every level of the library's call.
		case outside
	}

	/// Where the read that `answer` answers at a call the body at `index` makes goes on to.
	private func whereReadGoes(answeredBy answer: TypeBody.Answer, inBodyAt index: Int) -> ReadTarget {
		switch answer {
		case let .handed(handing, row):
			.up(LevelRow(body: Int(bodies[Int(bodies[index].calls[Int(handing)].body)].placeBuilder), row: row))
		case let .row(row):
			bodies[index].formsLevel ? .up(LevelRow(body: index, row: row)) : .outside
		case .field:
			.field
		case .level, .nothing, .notBoundYet, .item, .made, .forwarded:
			// A level binds no item, nor does the body of a library's call.
			.found
		}
	}

	/// Whether the levels of `level` and of the body at `index`, which calls it, lead back to one another, so that a loop of
	/// the library that opens the one opens the other again.
	private func opensAgain(_ level: TypeBody, inBodyAt index: Int) -> Bool {
		bodies[index].formsLevel && level.levelGroup >= 0 && bodies[index].levelGroup == level.levelGroup
	}

	/// Whether a loop's `parameter` gives `read`, or holds the value it needs only optionally, which the fill judge reports.
	static func gives(_ parameter: Property, _ read: TypeBody.ReadValue) -> Bool {
		form(of: read, givenBy: parameter) != nil
			|| parameter.asUnwrappedProperty.typeDescription == read.property.typeDescription
	}

	/// A read that a loop's parameter doesn't give.
	private struct PassingRead: Hashable {
		let parameter: TypeBody.LoopParameter
		let read: TypeBody.ReadValue
	}

	/// A label the function of `takingType`, which a loop closes on, takes as a parameter.
	private struct LoopLabel: Hashable {
		let takingType: TypeDescription
		let label: String
	}

	/// What the fills read of a loop's label past its parameter.
	private struct PassedForms {
		/// The forms the parameter takes the label in.
		let handed: Set<Property>
		/// The reads it doesn't give.
		let read: Set<TypeBody.ReadValue>
		/// The first declaration of the loop, in source order, that gives one of them.
		let redeclaration: CycleParameter.Redeclaration
	}

	/// The types that build one another, over the types that `types` build and `types` themselves, none of them of the module
	/// `callerModuleName`, whose types a library's loop doesn't hold.
	private func loops(beneath types: Set<TypeDescription>, outside callerModuleName: String?) -> [Set<TypeDescription>] {
		var builtByType = [TypeDescription: [TypeDescription]]()
		var toVisit = Array(types)
		while let builder = toVisit.popLast() {
			guard builtByType[builder] == nil else { continue }
			let built = typesBuilt(by: builder).filter { instantiables[$0]?.moduleName != callerModuleName }
			GenerationWork.record(1 + built.count, by: .answeringReadsFromAbove)
			builtByType[builder] = built
			toVisit += built
		}
		return DependencyTreeGenerator.stronglyConnectedComponents(of: Array(builtByType.keys), edges: { builtByType[$0] ?? [] })
	}

	/// The types `builder` instantiates, in declaration order, each by the type that fulfills it.
	private func typesBuilt(by builder: TypeDescription) -> [TypeDescription] {
		(instantiables[builder]?.dependencies ?? [])
			.filter(\.source.isInstantiated)
			.compactMap { instantiables[$0.asInstantiatedType]?.concreteInstantiable }
	}

	/// The first declaration, in source order, that a type among `types` makes of the label of `read` and that gives it.
	private func redeclaration(of read: TypeBody.ReadValue, among types: Set<TypeDescription>) -> CycleParameter.Redeclaration? {
		GenerationWork.record(types.count, by: .answeringReadsFromAbove)
		var first: CycleParameter.Redeclaration?
		for type in types {
			guard let declaration = declaration(giving: read, by: type) else { continue }
			let redeclaration = CycleParameter.Redeclaration(property: declaration.property, declaringType: type, declarationLocation: declaration.declarationLocation)
			first = first?.preceding(redeclaration) ?? redeclaration
		}
		return first
	}

	/// The dependency of `type` that declares the label of `read` in a form that gives it.
	private func declaration(giving read: TypeBody.ReadValue, by type: TypeDescription) -> Dependency? {
		instantiables[type]?.dependencies.first {
			$0.property.label == read.property.label && !$0.source.isReceived && Self.form(of: read, givenBy: $0.property) != nil
		}
	}

	/// The error for `label`, at the first receive, in source order, of a form the parameter doesn't give among the types
	/// the function builds, the fills' included. A type that declares the form hides the label from those beneath it.
	private func unpassableLabel(_ label: LoopLabel, _ forms: PassedForms) -> UnpassableCycleLabel? {
		var first: CycleParameter.Receiver?
		var receivedForms = forms.handed
		var visited = Set([label.takingType])
		var toVisit = [[label.takingType]]
		// Breadth first, so that a type is named by its shortest chain.
		while !toVisit.isEmpty {
			var beneath = [[TypeDescription]]()
			for chain in toVisit {
				for type in chain.suffix(1) {
					for dependency in instantiables[type]?.dependencies ?? [] {
						guard let property = dependency.receivedProperty, property.label == label.label,
						      forms.read.contains(where: { $0.property == property || $0.property == property.asUnwrappedProperty })
						else { continue }
						receivedForms.insert(property)
						let receiver = CycleParameter.Receiver(property: property, declarationLocation: dependency.declarationLocation, chain: chain)
						if first.map({ Dependency.DeclarationLocation.precedesInSourceOrder(receiver.declarationLocation, $0.declarationLocation) }) ?? true {
							first = receiver
						}
					}
					for built in typesBuilt(by: type) where !forms.read.contains(where: { declaration(giving: $0, by: built) != nil }) && visited.insert(built).inserted {
						beneath.append(chain + [built])
					}
				}
			}
			toVisit = beneath
		}
		return first.map { UnpassableCycleLabel(builtType: label.takingType, receiver: $0, forms: receivedForms.sorted(), redeclaration: forms.redeclaration) }
	}
}

extension Dependency {
	/// The property the dependency receives from above its type: its own, or the one an alias renames.
	fileprivate var receivedProperty: Property? {
		switch source {
		case .received:
			property
		case let .aliased(fulfillingProperty, _, _):
			fulfillingProperty
		case .instantiated, .forwarded:
			nil
		}
	}
}
