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

/// The places a mock's cycle built two ways enters where its members' trees read a label only through a call that
/// re-enters a fill: 2.4.5 nests each member's function in the body of the place that first builds it, so the call
/// re-entering the fill reads the label that place captured, and a call that closes the cycle on a place above returns
/// to that place's function, with what it captured. The per-type plan has one function per member, which every call of
/// the member reaches, whether 2.4.5 would return to a place above or build a new one there: only the mock, as it runs,
/// knows which. So each member's function takes the places entered above it (`MockEnteredPlacesDeclaration`), each
/// place under its member's slot holding the labels it captured, and a call enters its callee's slot: where the slot is
/// entered above, the call returns to that place, with the places as they were there, and otherwise it enters a new one
/// holding the call's own nearest declarations. What a place holds is the captured labels alone, so the record grows with
/// the labels a fill reads, never with the paths.
extension NodeRecords {
	/// The labels each member of `cycleVariants` captures: each one a call closing on the member passes because a body
	/// between declares it (`labelsDeclaredBetween`), which the member's tree reads, and which no declaration reachable
	/// from the members, other than through a re-entered fill, receives from above the members. Empty where the world re-enters no fill or no
	/// member captures a label.
	static func labelsCapturedFromReenteredFills(cycleVariants: [VariantID], labelsDeclaredBetween _: [Set<String>], in world: some NodeRecordSources & NodeRecordEdgeFacts) -> [VariantID: [Property]] {
		guard !cycleVariants.isEmpty, let whole = world.wholeWorld, whole.holdsReenteredFill else { return [:] }
		// The labels the re-entered fills read, which bound what any place captures.
		var labelsFillsRead = Set<String>()
		var fillReadProperties = [String: Property]()
		var isVisited = [Bool](repeating: false, count: world.declarationCount)
		var pending = cycleVariants.map(world.declaration(of:))
		while let declaration = pending.popLast() {
			guard !isVisited[Int(declaration)] else { continue }
			isVisited[Int(declaration)] = true
			for (edgeIndex, child) in world.edges(from: declaration).enumerated() {
				if whole.isReenteredFill(from: declaration, edgeIndex: edgeIndex) {
					labelsFillsRead.formUnion(world.reads(of: child).map { world.text(ofLabel: world.read($0).label) })
					// The fill's declaration names the form it reads each label in, which the places hold.
					for dependency in world.scope(of: child).instantiable.dependencies where fillReadProperties[dependency.property.label] == nil {
						switch dependency.source {
						case .received, .aliased:
							fillReadProperties[dependency.property.label] = dependency.property
						case .instantiated, .forwarded:
							break
						}
					}
				} else {
					pending.append(child)
				}
			}
		}
		// The labels a declaration the members reach without re-entering a fill receives from above the members, which
		// 2.4.5 passes each call's nearest declaration of, as the per-type plan does. A receive a declaration on the way
		// satisfies, one bound before the body builds the receiver's branch (`bodyBinds(_:beforeBuilding:in:world:)`), reads
		// that declaration, not one above the members, so it leaves the label to the places: one walk per label a fill
		// reads, each declaration once.
		var receivedOutsideFills = Set<String>()
		for label in labelsFillsRead.sorted() {
			var isReached = [Bool](repeating: false, count: world.declarationCount)
			var pendingForLabel = cycleVariants.map(world.declaration(of:))
			walk: while let declaration = pendingForLabel.popLast() {
				guard !isReached[Int(declaration)] else { continue }
				isReached[Int(declaration)] = true
				let dependencies = world.scope(of: declaration).instantiable.dependencies
				for dependency in dependencies {
					switch dependency.source {
					case .received where dependency.property.label == label:
						receivedOutsideFills.insert(label)
						break walk
					case let .aliased(fulfillingProperty, _, _) where fulfillingProperty.label == label:
						receivedOutsideFills.insert(label)
						break walk
					case .received, .aliased, .instantiated, .forwarded:
						break
					}
				}
				for (edgeIndex, child) in world.edges(from: declaration).enumerated() where !whole.isReenteredFill(from: declaration, edgeIndex: edgeIndex) && !bodyBinds(label, beforeBuilding: child, in: declaration, world: world) {
					pendingForLabel.append(child)
				}
			}
		}
		var labelsByDeclaration = [DeclarationID: Set<String>]()
		for variant in cycleVariants {
			let declaration = world.declaration(of: variant)
			let labelsRead = Set(world.reads(of: declaration).map { world.text(ofLabel: world.read($0).label) })
			labelsByDeclaration[declaration, default: []].formUnion(labelsRead.intersection(labelsFillsRead).subtracting(receivedOutsideFills))
		}
		// A member whose body hands a member it builds a captured label before declaring it, or without declaring it,
		// hands what it was itself handed, as 2.4.5's function nested in it captures the declaration above it: it captures
		// the label too.
		var isChanged = true
		while isChanged {
			isChanged = false
			for declaration in labelsByDeclaration.keys.sorted() {
				for child in world.edges(from: declaration) {
					guard let handed = labelsByDeclaration[child] else { continue }
					for label in handed.sorted() where !(labelsByDeclaration[declaration]?.contains(label) ?? false) && !bodyBinds(label, beforeBuilding: child, in: declaration, world: world) {
						labelsByDeclaration[declaration, default: []].insert(label)
						isChanged = true
					}
				}
			}
		}
		var captured = [VariantID: [Property]]()
		for variant in cycleVariants {
			let properties = (labelsByDeclaration[world.declaration(of: variant)] ?? []).sorted().compactMap { fillReadProperties[$0] }
			if !properties.isEmpty {
				captured[variant] = properties
			}
		}
		guard !captured.isEmpty else { return [:] }
		for variant in cycleVariants where captured[variant] == nil {
			captured[variant] = []
		}
		return captured
	}

	/// The places that bind each of `captured`, a member's captured labels, of the places its function is handed, first in
	/// its body: the one label is what the place holds, and several are the members of the tuple it holds.
	/// A member binds only the captured labels its body reads, `labelsReadInBody`, and does not declare: it hands what its
	/// place holds to a member it calls that captures the label wherever it has no declaration of its own before the call
	/// (`capturedValuesHanded(reads:captured:byCallerCapturing:building:from:in:)`), so a label only such calls read is
	/// bound by none, which would leave a local nothing reads.
	static func capturedLabelBindings(of captured: [TypeFactsParameter], declaredBy declaration: DeclarationID, readInBody labelsReadInBody: Set<String>, in world: some NodeRecordSources) -> [GeneratedCode] {
		let configuration = "\(ReservedName.mockEnteredPlacesParameterName).\(ReservedName.mockEnteredConfigurationMemberName)"
		let declared = labelsDeclaredInBody(of: declaration, in: world)
		return captured.enumerated().compactMap { position, parameter -> GeneratedCode? in
			guard !declared.contains(parameter.property.label), labelsReadInBody.contains(parameter.property.label) else { return nil }
			let property = parameter.property
			let value = captured.count == 1 ? configuration : "\(configuration).\(position)"
			let text = "let \(property.label): \(property.typeDescription.asSource) = \(value)"
			return .place(PlacePlan(code: .text("\(text)\n"), record: .alias(AliasPlaceRecord(property: property, fulfillingProperty: nil, text: text, reads: []))))
		}
	}

	/// Whether `declaration`'s body binds `label` before it builds `child`, in the order the body builds its children
	/// (`TypeFactsNodeEdges`' build position, which puts a child after the siblings its tree receives), never the order
	/// the dependencies are spelled in: a label no edge builds, such as a forwarded property, before every child, and one
	/// an edge builds (an instantiated property, an alias) where that edge is built first. `false` where the body declares no such label.
	static func bodyBinds(_ label: String, beforeBuilding child: DeclarationID, in declaration: DeclarationID, world: some NodeRecordSources & NodeRecordEdgeFacts) -> Bool {
		guard labelsDeclaredInBody(of: declaration, in: world).contains(label) else { return false }
		let children = world.edges(from: declaration)
		let edgeFacts = world.edgeFacts(from: declaration)
		func position(ofChild built: DeclarationID) -> Int32? {
			children.firstIndex(of: built).map { edgeFacts[edgeFacts.startIndex + ($0 - children.startIndex)].buildPosition }
		}
		guard let labelPosition = children.first(where: { world.property(of: $0)?.label == label }).flatMap(position(ofChild:)) else { return true }
		return position(ofChild: child).map { labelPosition < $0 } ?? false
	}

	/// The labels `declaration`'s body declares, in its dependencies' order.
	/// The labels `declaration`'s own construction reads from above: those it receives, and those its aliases fulfill from.
	static func labelsReceived(by declaration: DeclarationID, in world: some NodeRecordSources) -> [String] {
		world.scope(of: declaration).instantiable.dependencies.compactMap { dependency in
			switch dependency.source {
			case .received:
				dependency.property.label
			case let .aliased(fulfillingProperty, _, _):
				fulfillingProperty.label
			case .instantiated, .forwarded:
				nil
			}
		}
	}

	static func labelsDeclaredInBody(of declaration: DeclarationID, in world: some NodeRecordSources) -> [String] {
		world.scope(of: declaration).instantiable.dependencies.compactMap { dependency in
			switch dependency.source {
			case .instantiated, .forwarded, .aliased:
				dependency.property.label
			case .received:
				nil
			}
		}
	}

	/// What a call from `caller`'s body of the member it builds as `built` hands each label the member captures,
	/// `captured`: the call's read of it, or, where the caller captures the label itself (`callerCaptured`) and declares
	/// it only after the call or not at all, what the caller's place holds, as 2.4.5's function nested in it captures the
	/// one above it.
	static func capturedValuesHanded(reads: [PlaceRead], captured: [TypeFactsParameter], byCallerCapturing callerCaptured: [TypeFactsParameter], building built: DeclarationID, from caller: DeclarationID, in world: some NodeRecordSources & NodeRecordEdgeFacts) -> [ValuePath] {
		zip(captured, reads).map { parameter, read in
			let label = parameter.property.label
			guard let held = callerCaptured.firstIndex(where: { $0.property.label == label }), !bodyBinds(label, beforeBuilding: built, in: caller, world: world) else { return .read(read) }
			let member = callerCaptured.count == 1 ? "" : ".\(held)"
			return .spliced([.value(.passedArgument(ReservedName.mockEnteredPlacesParameterName)), .text(".\(ReservedName.mockEnteredConfigurationMemberName)\(member)")])
		}
	}

	/// The places a call of the member at `slot` hands its function: those `takesPlaces`'s body holds, its function's own
	/// or else `mock()`'s with none entered, with the member's slot entered, holding the call's `handed` reads of the labels
	/// the member captures, `captured`, or `()` where it captures none.
	static func capturedPlacesArgument(slot: Int, captured: [TypeFactsParameter], handed: [ValuePath], takesPlaces: Bool) -> PassedArgument {
		let held: ValuePath = takesPlaces ? .passedArgument(ReservedName.mockEnteredPlacesParameterName) : .rootDeclaration(ReservedName.mockEnteredPlacesParameterName)
		let configurationType: TypeDescription
		let value: ValuePath
		if captured.isEmpty {
			configurationType = .simple(name: "Void")
			value = .spliced([.text("()")])
		} else if let only = captured.first, captured.count == 1 {
			configurationType = only.property.typeDescription
			value = handed.first ?? .spliced([.text("nil")])
		} else {
			configurationType = .tuple(captured.map { TypeDescription.TupleElement(label: nil, $0.property.typeDescription) })
			var segments = [ValueSegment.text("(")]
			for (position, value) in handed.enumerated() {
				segments.append(.value(value))
				segments.append(.text(position == handed.count - 1 ? ")" : ", "))
			}
			value = .spliced(segments)
		}
		return PassedArgument(
			parameterName: ReservedName.mockEnteredPlacesParameterName,
			type: .simple(name: ReservedName.mockEnteredTypeName, generics: [configurationType]),
			value: .callHanding(ReservedName.mockEnteringFunctionName, of: held, slot: slot, value: value, flags: []),
			staysOutsideSendableFunctions: true,
		)
	}
}
