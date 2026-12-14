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
/// The declarations that answer each read of a world, followed through what each call hands its callee
/// (`TypeFactsWorld.sources(ofCall:of:)`), which no record reads: a check that refuses a world, never an input of a
/// record. Each variant is resolved from the first call a walk from the root meets, and read again where a later call
/// answers a read only if available that it left unanswered, as rule 1 keys such a read alike either way.
///
/// What a `@Sendable` function captures is folded from the world elsewhere (`WorldCaptureFold`); the module's fold that
/// clears a mock root's capture check reads the declarations' types (`Declaration`, `MockRoot`, `isNonSendableWrapper(_:)`).
///
/// It also folds the by-value properties each variant's whole tree reads as the instance of a wrapper declared above it
/// (`lazilyInstantiatedInstanceProperties(readBy:)`), which a call that closes a cycle passes its function's parameters;
/// a record reads its own type's from its key instead (`NodeRecords.lazilyInstantiatedInstanceProperties(of:variant:in:)`).
///
/// The same walk finds whether a seam call drops a value its world holds (`seamCallOmitsProvidedValue`), which the tree
/// check reports as an error too (`TierOmissionsFromFacts`): a read of a parameter the
/// tier the call reaches omits, or no tier takes, which the call's leaf declares a receive only if available, that a
/// declaration of the world or what the root is handed answers, but for a read passed `nil` (`isPassedNil`). A value a
/// function a lazy cycle closes on takes as a parameter, which the tree judges per call of the function, is none here:
/// node records refuse such a world where a later place reads it apart from the first call
/// (`NodeRecordRefusal.cycleTakesParameters`).
///
/// Memory: a set per variant, each empty unless the variant's tree reads a wrapper's instance, for as long as the records
/// are made, and the declaration that answers each read, one ID per key of every variant, while the walk runs; none in a
/// world that declares no lazily instantiated property, whose root is handed none, and that holds no seam call that omits
/// a parameter.
struct DeclarationsAnsweringReads: Sendable {
	/// A declaration a receive resolves to, as the tree looks it up: the property, and
	/// the by-value property with which a receive reads its instance where it is a lazy wrapper that offers one.
	struct Declaration: Equatable, Sendable {
		let property: Property
		let instanceProperty: Property?

		/// Whether a receive of `unwrappedProperty`, or of its optional form, reads this declaration.
		func provides(_ unwrappedProperty: Property) -> Bool {
			property.asUnwrappedProperty == unwrappedProperty || instanceProperty?.asUnwrappedProperty == unwrappedProperty
		}
	}

	/// What a mock root's `mock()` binds above its tree, which a receive reads where the root declares no form of its
	/// label (`TypeFactsWorldAnswersFold`).
	struct MockRoot: Sendable {
		/// The labels of what `mock()` binds for the receives its tree makes that nothing in the tree declares, once
		/// promotion is final: a read of any other label that nothing above binds is passed `nil`.
		let boundLabels: Set<String>
		/// The lazy wrappers a public mock takes whose instances its tree reads by value, each with that instance
		/// (`ScopeGenerator.instancesReadThroughPublicMockWrapperParameters(of:mockDefaults:)`); empty for every other mock.
		let wrapperParameters: [Declaration]
	}

	/// - Parameters:
	///   - world: A root's world: a production root's, a seam's own, or a mock root's.
	///   - rootParameterLabels: The labels of everything the root is handed: a seam's own root's parameters. Empty unless
	///     the root is a seam's own.
	///   - step: The step whose work this check counts (`GenerationWork`): each declaration it scans for a lazily
	///     instantiated property or an omitted parameter, and each variant it visits; `nil` where it counts none.
	init(world: some NodeRecordWholeWorld, rootLazilyInstantiatedInstanceProperties: Set<Property> = [], rootParameterLabels: Set<String> = [], countingWorkAs step: GenerationWork.Step? = nil) {
		// A world that declares no lazily instantiated property, whose root is handed none, and whose seam calls omit no
		// parameter reads no wrapper's instance and omits nothing.
		var declarationsScanned = 0
		guard !rootLazilyInstantiatedInstanceProperties.isEmpty || (0..<Int32(world.declarationCount)).contains(where: { declaration in
			declarationsScanned += 1
			return !world.scope(of: declaration).declaredLazilyInstantiatedInstanceProperties.isEmpty
				|| !Self.omittedLabels(of: declaration, in: world).isEmpty
		}) else {
			GenerationWork.record(declarationsScanned, by: step)
			seamCallOmitsProvidedValue = false
			lazilyInstantiatedInstancePropertiesByVariant = []
			return
		}
		var variantsVisited = 0
		defer { GenerationWork.record(declarationsScanned + variantsVisited, by: step) }
		var lazilyInstantiatedInstancePropertiesByVariant = [Set<Property>](repeating: [], count: world.variantCount)
		// The root's own body reads what it is handed.
		lazilyInstantiatedInstancePropertiesByVariant[Int(world.rootVariant)] = rootLazilyInstantiatedInstanceProperties
		var seamCallOmitsProvidedValue = false
		let isMockWorld = world.isMockWorld
		let root = world.rootDeclaration
		// For each variant reached, the declaration that answers each of its reads, -1 where none does, and
		// `rootParameter` where what the root is handed does: no node is above the root, so what the root is handed answers
		// what its tree reads, and a read of any other label is answered by nothing.
		var answeringDeclarations = [[DeclarationID]?](repeating: nil, count: world.variantCount)
		answeringDeclarations[Int(world.rootVariant)] = world.reads(of: root).map { rootParameterLabels.contains(world.text(ofLabel: world.read($0).label)) ? Self.rootParameter : -1 }
		// Each variant's caller, the first call a walk from the root meets, -1 for the root.
		var callerByVariant = [VariantID](repeating: -1, count: world.variantCount)
		// A stack, since a tree can be as deep as the module has types.
		var stack: [VariantID] = [world.rootVariant]
		while let caller = stack.popLast() {
			variantsVisited += 1
			let callerAnsweringDeclarations = answeringDeclarations[Int(caller)] ?? []
			for (edgeIndex, callee) in world.calls(of: caller).enumerated() {
				let calleeReads = world.reads(of: world.declaration(of: callee))
				let omittedLabels = Self.omittedLabels(of: world.declaration(of: callee), in: world)
				var calleeAnsweringDeclarations = [DeclarationID]()
				for source in world.sources(ofCall: edgeIndex, of: caller).prefix(calleeReads.count) {
					let answeringDeclaration: DeclarationID = switch source.kind {
					case .none:
						-1
					case .bound:
						source.payload
					case .passedThrough:
						callerAnsweringDeclarations[Int(source.payload)]
					}
					calleeAnsweringDeclarations.append(answeringDeclaration)
				}
				// Every call into a variant answers a read by value alike, since the variant's key holds the forms its
				// declaration provides, and crosses the one edge from its type to it, which opens a `@Sendable` function at
				// every call or at none. A read only if available is the exception: rule 1 keys it alike whether a call answers
				// it or not, so the variant is resolved as a call that answers it does, and read again, with everything it
				// calls, whichever call comes first. A capture is only ever added, so the order the calls are met in never
				// changes what is found. Its first caller stays its caller, so a capture judged through a filled answer may refuse
				// where the later path passes `nil` (`isPassedNil`).
				var calleeAnswers = calleeAnsweringDeclarations
				if let resolved = answeringDeclarations[Int(callee)] {
					var merged = resolved
					for (index, readID) in calleeReads.enumerated() where Self.isOnlyIfAvailable(world.read(readID).channel) && merged[index] < 0 && calleeAnsweringDeclarations[index] >= 0 {
						merged[index] = calleeAnsweringDeclarations[index]
					}
					guard merged != resolved else { continue }
					calleeAnswers = merged
				} else {
					callerByVariant[Int(callee)] = caller
				}
				answeringDeclarations[Int(callee)] = calleeAnswers
				stack.append(callee)
				for (answeringDeclaration, readID) in zip(calleeAnswers, calleeReads) {
					let read = world.read(readID)
					guard read.channel.asksAboutLabel else { continue }
					let label = world.text(ofLabel: read.label)
					// A read handed the nearest declaration of its label reads a wrapper's instance where that declaration's
					// scope declares one, or where what the root is handed offers one.
					// A rename in a mock's world that nothing beneath the root answers reads what the root is handed too, where
					// the root's own declarations of the label are of other forms: a public mock's wrapper parameter offers its
					// instance (`NodeRecords.renameRecord`).
					let isRenameReadingRoot = isMockWorld && (answeringDeclaration < 0 || answeringDeclaration == root) && read.channel == .alias
					if Self.isHandedNearestDeclaration(read.channel) || isRenameReadingRoot {
						let instanceProperties = answeringDeclaration >= 0 && !isRenameReadingRoot ? world.scope(of: answeringDeclaration).declaredLazilyInstantiatedInstanceProperties : rootLazilyInstantiatedInstanceProperties
						for property in instanceProperties where property.label == label {
							lazilyInstantiatedInstancePropertiesByVariant[Int(callee)].insert(property)
						}
					}
					if omittedLabels.contains(label) {
						let isAnswered = if answeringDeclaration >= 0 {
							!Self.isPassedNil(read.channel, of: label, answeredBy: answeringDeclaration, aboveCallOf: callee, by: caller, callerByVariant: callerByVariant, in: world)
						} else {
							answeringDeclaration == Self.rootParameter
						}
						seamCallOmitsProvidedValue = seamCallOmitsProvidedValue || isAnswered
					}
				}
			}
		}
		self.seamCallOmitsProvidedValue = seamCallOmitsProvidedValue
		self.lazilyInstantiatedInstancePropertiesByVariant = lazilyInstantiatedInstancePropertiesByVariant
	}

	/// The by-value properties `variant`'s body reads as a wrapper's instance, of the labels its whole tree reads from
	/// above: what a call that closes a cycle on its function passes as a wrapper's instance (`NodeRecords`' cycle
	/// arguments), which its key, holding only its own type's reads, does not show.
	func lazilyInstantiatedInstanceProperties(readBy variant: VariantID) -> Set<Property> {
		lazilyInstantiatedInstancePropertiesByVariant.isEmpty ? [] : lazilyInstantiatedInstancePropertiesByVariant[Int(variant)]
	}

	/// Whether a seam call of the world passes `nil` for a parameter its tier omits, or no tier takes, where the world
	/// holds a value for it.
	let seamCallOmitsProvidedValue: Bool

	/// By variant; empty in a world that declares no lazily instantiated property, whose root is handed none, and that
	/// opens no `@Sendable` function.
	private let lazilyInstantiatedInstancePropertiesByVariant: [Set<Property>]

	/// The answer of a read that what the root is handed answers: a seam's own root's parameter.
	private static let rootParameter: DeclarationID = -2

	/// Whether every read of `label` through `channel` that `callee`'s tree makes is passed `nil` where `answeringDeclaration`,
	/// the scope that declares the label, answers it: a read only if available (`optional`, `optionalValue`) of the
	/// declaration still being built around the call, the node of the label that `answeringDeclaration` builds on the path
	/// to `callee`, which captures nothing (`Property.formsReadByOnlyIfAvailableReceive`). A required read of the label reads
	/// `value` beside it, which is judged on its own.
	///
	/// A deliberate gap from the tree: a receive only if available that a required receive pins to a form it cannot read
	/// (`MockReceivesPassedNil`) is passed `nil` by the tree, but not judged here, so the world finds a capture the tree does
	/// not and keeps the tree, which is safe. `MockRootTreeChecksOracle` counts such roots in its log, and
	/// `SafeDIToolMockSendableCaptureCheckTests` holds the tree's code for the shape.
	///
	/// The walk above `caller` follows each variant's first caller. Where a later call's answer filled a read only if
	/// available that the first caller's chain left unanswered, no declaration of the label is on that chain (every hop
	/// passes a read of the label through, or binds it), so the walk finds none and the read counts as a capture: a
	/// refusal where the later path passes `nil`, never a capture missed. A deliberate over-refusal, kept until each answer
	/// carries whether it is read across a `@Sendable` function (above).
	private static func isPassedNil(
		_ channel: ReadChannel,
		of label: String,
		answeredBy answeringDeclaration: DeclarationID,
		aboveCallOf callee: VariantID,
		by caller: VariantID,
		callerByVariant: [VariantID],
		in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordCallSources,
	) -> Bool {
		switch channel {
		case .optional, .optionalValue:
			var child = callee
			var parent = caller
			while parent >= 0, world.declaration(of: parent) != answeringDeclaration {
				child = parent
				parent = callerByVariant[Int(parent)]
			}
			return parent >= 0 && world.property(of: world.declaration(of: child))?.label == label
		case .value, .alias, .madeAgain, .mock, .carrier, .fill, .family, .override, .inlinePlaceBuilder:
			return false
		}
	}

	/// Whether a read of `channel` is a receive only if available, which a later call into a resolved variant answers
	/// where the first left it unanswered.
	private static func isOnlyIfAvailable(_ channel: ReadChannel) -> Bool {
		switch channel {
		case .optional, .optionalValue:
			true
		case .value, .alias, .madeAgain, .mock, .carrier, .fill, .family, .override, .inlinePlaceBuilder:
			false
		}
	}

	/// Whether a read of `channel` is handed the nearest declaration of its label, in the form that declaration has: a
	/// required receive, and a receive only if available where it is handed a value.
	private static func isHandedNearestDeclaration(_ channel: ReadChannel) -> Bool {
		switch channel {
		case .value, .optionalValue:
			true
		case .optional, .alias, .madeAgain, .mock, .carrier, .fill, .family, .override, .inlinePlaceBuilder:
			false
		}
	}

	/// Whether `property` is a wrapper that is not `Sendable`, read as itself or through its instance.
	static func isNonSendableWrapper(_ property: Property) -> Bool {
		!property.asUnwrappedProperty.propertyType.isConstant && !property.asUnwrappedProperty.propertyType.isSendable
	}

	/// The labels of the parameters the tier `declaration` calls of a seam omits, or no tier of it takes; empty where it
	/// calls no seam.
	private static func omittedLabels(of declaration: DeclarationID, in world: some NodeRecordVariantFacts) -> Set<String> {
		guard let seamCall = world.scope(of: declaration).seamCall else { return [] }
		return Set((seamCall.omittedParameters + seamCall.noTierParameters).map(\.property.label))
	}
}
