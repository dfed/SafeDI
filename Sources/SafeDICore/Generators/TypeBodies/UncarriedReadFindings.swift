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
	/// What the fills of the root at `root` read that their library cannot hand them, as the tree's fill check reports it
	/// (`validateFills`): a declaration the library binds on the place's path and leaves uncarried, and a library's parameter
	/// read in another form. Merged as the tree's check merges a root's findings; `nil` where the root's fills read nothing so.
	/// Runs once per root, over the bodies the root reaches.
	func uncarriedReadFindings(ofRoot root: Int, callerModule: ModuleIdentity) -> FillFindingsFromFacts.Recorded? {
		var merge = DependencyTreeGenerator.FillFindingsMerge()
		var found = false
		let reads = RootReads(root: roots[root], in: self)
		var seamTreeReceives = DependencyTreeGenerator.SeamTreeReceives()
		for finding in uncarriedReadFindings(of: reads, callerModule: callerModule) + parameterReadFindings(of: reads, callerModule: callerModule, seamTreeReceives: &seamTreeReceives) {
			merge.record(finding)
			found = true
		}
		guard found else { return nil }
		return .init(findings: merge.findings(completedBy: seamTreeReceives), seamTreeReceives: seamTreeReceives)
	}

	/// The libraries whose parameter a fill the root reaches reads in another form (`TypeBody.parameterReads`), one finding
	/// per label and library, as the tree's check reports them (`parameterReceivedInAnotherForm`), with every reader of the
	/// label's fields bound from that parameter recorded in `seamTreeReceives`, which completes each finding's receivers.
	private func parameterReadFindings(of reads: RootReads, callerModule: ModuleIdentity, seamTreeReceives: inout DependencyTreeGenerator.SeamTreeReceives) -> [DependencyTreeGenerator.DependencyTreeGeneratorError.FillFinding] {
		var findings = [DependencyTreeGenerator.DependencyTreeGeneratorError.FillFinding]()
		var twoFormsKeys = Set<DependencyTreeGenerator.SeamTreeReceives.Key>()
		// The libraries and labels some read takes in another form: only their readers are looked for, so a root whose fills
		// read every parameter in its own form costs one pass over the reads.
		var keysInAnotherForm = Set<DependencyTreeGenerator.SeamTreeReceives.Key>()
		for function in reads.functions {
			let level = bodies[function.body]
			for parameterRead in level.parameterReads where parameterRead.isInAnotherForm {
				guard let field = level.members[Int(parameterRead.member)].place?.fields[Int(parameterRead.field)], let origin = field.seamParameterOrigin else { continue }
				keysInAnotherForm.insert(.init(label: field.property.label, seamType: origin.seamType))
			}
		}
		guard !keysInAnotherForm.isEmpty else { return [] }
		for function in reads.functions {
			let level = bodies[function.body]
			for parameterRead in level.parameterReads {
				guard let place = level.members[Int(parameterRead.member)].place,
				      let origin = place.fields[Int(parameterRead.field)].seamParameterOrigin,
				      keysInAnotherForm.contains(.init(label: place.fields[Int(parameterRead.field)].property.label, seamType: origin.seamType)),
				      let reader = reader(of: parameterRead.value, atMember: parameterRead.member, of: level, callerModule: callerModule)
				else { continue }
				let field = place.fields[Int(parameterRead.field)]
				let key = DependencyTreeGenerator.SeamTreeReceives.Key(label: field.property.label, seamType: origin.seamType)
				seamTreeReceives.add(
					DependencyTreeGenerator.DependencyTreeGeneratorError.SeamError.Receiver(property: reader.property, declaringType: reader.type, declarationLocation: reader.declarationLocation, aliasProperty: nil, isInstantiateMethodParameter: false),
					isRequired: !reader.isOnlyIfAvailable,
					sitePath: DependencyTreeGenerator.SeamTreeReceives.sitePath(of: place),
					calledSeam: nil,
					to: key,
				)
				guard parameterRead.isInAnotherForm else { continue }
				// A receive of the parameter's own form is required where the parameter is.
				seamTreeReceives.addTwoForms(of: origin, requiredProperties: Set(field.isReceivedOnlyIfAvailable ? [] : origin.receivers.map(\.property).filter { $0 == field.property }), to: key)
				if twoFormsKeys.insert(key).inserted {
					findings.append(.init(hole: place, kind: .parameterReceivedInAnotherForm(label: field.property.label, receivers: [], remedy: .receiveTheSameWay, seamType: origin.seamType, seamDeclarationLocation: origin.seamDeclarationLocation)))
				}
			}
		}
		return findings
	}

	/// The first reader of `value` in the fill the member `member` of `level` calls.
	private func reader(of value: Int32, atMember member: Int32, of level: TypeBody, callerModule: ModuleIdentity) -> DependencyTreeGenerator.DependencyTreeGeneratorError.FillFinding.Reader? {
		guard let call = level.calls.first(where: { $0.spot == member }),
		      let row = bodies[Int(call.body)].rows.firstIndex(where: { $0.value == value })
		else { return nil }
		return firstReader(ofRow: Int32(row), inBody: Int(call.body), callerModule: callerModule)
	}

	/// The reads of fills that the bodies `reads`' root reaches cannot answer from what their library hands
	/// (`TypeBody.uncarriedReads`), each with the first reader in the fill's tree, in the order the root reaches the levels
	/// and each level meets the reads.
	private func uncarriedReadFindings(of reads: RootReads, callerModule: ModuleIdentity) -> [DependencyTreeGenerator.DependencyTreeGeneratorError.FillFinding] {
		var findings = [DependencyTreeGenerator.DependencyTreeGeneratorError.FillFinding]()
		for function in reads.functions {
			let level = bodies[function.body]
			for uncarried in level.uncarriedReads {
				guard let place = level.members[Int(uncarried.member)].place,
				      let reader = reader(of: uncarried.value, atMember: uncarried.member, of: level, callerModule: callerModule)
				else { continue }
				let declaration = place.uncarriedDeclarations[Int(uncarried.declaration)].resolvingBuildabilityAboveSeam(fillsOfCall: { site in
					labelsReceivedByFill(ofPlaceAt: site, among: reads)
				})
				let kind: DependencyTreeGenerator.DependencyTreeGeneratorError.FillFinding.Kind = switch declaration.reason {
				case .instantiatorBuildingSite:
					.receivesInstantiatorBuildingSite(reader: reader, declaration: declaration, seamModule: place.scopeSeamModule)
				case let .boundByPassingUpSeam(_, passingUpSeamModule, _):
					.declarationBoundAfterSite(reader: reader, declaration: declaration, seamModule: passingUpSeamModule)
				case .receivesPathScopeOnlyIfAvailable, .requiresOtherCarrier, .other, .boundOutsideSendableFunction:
					.declarationBoundAfterSite(reader: reader, declaration: declaration, seamModule: place.scopeSeamModule)
				}
				findings.append(.init(hole: place, kind: kind))
			}
		}
		return findings
	}

	/// The labels the fill of the place at `site` receives from above it, of the places of the levels the root reaches: the
	/// labels of the rows of the body the place's member calls. `nil` where no level the root reaches holds the place, whose
	/// fill another module makes.
	private func labelsReceivedByFill(ofPlaceAt site: SeamSignature.Hole.Site, among reads: RootReads) -> Set<String>? {
		for function in reads.functions {
			let level = bodies[function.body]
			for (member, held) in level.members.enumerated() where held.place?.site == site {
				guard let call = level.calls.first(where: { $0.spot == Int32(member) }) else { continue }
				return Set(bodies[Int(call.body)].rows.map { values[Int($0.value)].property.label })
			}
		}
		return nil
	}

	/// The first read beneath the body `body` that its row `row` answers: the body's own reads first, then the bodies it
	/// calls, in build order, each before the bodies beneath it.
	private func firstReader(ofRow row: Int32, inBody body: Int, callerModule: ModuleIdentity) -> DependencyTreeGenerator.DependencyTreeGeneratorError.FillFinding.Reader? {
		var visited = Set<[Int32]>()
		var toVisit = [(body: Int32(body), row: row)]
		while let (body, row) = toVisit.popLast() {
			guard visited.insert([body, row]).inserted else { continue }
			GenerationWork.record(1, by: .answeringReadsFromAbove)
			let reader = bodies[Int(body)]
			if let read = reader.reads.first(where: { $0.answer == .row(row) }) {
				let instantiable = reader.scope.instantiable
				let dependency = instantiable.dependencies[Int(read.dependency)]
				// An alias receives the property it renames, which the error names, as the tree's check names it.
				let property = switch dependency.source {
				case let .aliased(fulfillingProperty, _, _):
					fulfillingProperty
				case .instantiated, .received, .forwarded:
					dependency.property
				}
				return .init(property: property, type: instantiable.concreteInstantiable, declarationLocation: dependency.declarationLocation, isOnlyIfAvailable: !read.isRequired, fillingModule: callerModule)
			}
			// Pushed last to first, so that the first call is visited first.
			for call in reader.calls.reversed() {
				for (calledRow, answer) in call.answers.enumerated().reversed() where answer == .row(row) {
					toVisit.append((call.body, Int32(calledRow)))
				}
			}
			// What a level's function is handed and hands its closure, the calls made in the closure read.
			if Int(row) < reader.handedUses.count {
				for use in reader.handedUses[Int(row)].reversed() {
					toVisit.append((bodies[Int(use.body)].calls[Int(use.call)].body, use.row))
				}
			}
		}
		return nil
	}
}
