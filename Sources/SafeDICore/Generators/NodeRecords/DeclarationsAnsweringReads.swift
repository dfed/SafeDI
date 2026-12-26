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
/// Memory: a set per variant, each empty unless the variant's tree reads a wrapper's instance, for as long as the records
/// are made, and the declaration that answers each read, one ID per key of every variant, while the walk runs; none in a
/// world that declares no lazily instantiated property and whose root is handed none.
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
	///   - step: The step whose work this check counts (`GenerationWork`): each declaration it scans for a lazily
	///     instantiated property, and each variant it visits; `nil` where it counts none.
	init(world: some NodeRecordWholeWorld, rootLazilyInstantiatedInstanceProperties: Set<Property> = [], countingWorkAs step: GenerationWork.Step? = nil) {
		// A world that declares no lazily instantiated property and whose root is handed none reads no wrapper's instance.
		var declarationsScanned = 0
		guard !rootLazilyInstantiatedInstanceProperties.isEmpty || (0..<Int32(world.declarationCount)).contains(where: { declaration in
			declarationsScanned += 1
			return !world.scope(of: declaration).declaredLazilyInstantiatedInstanceProperties.isEmpty
		}) else {
			GenerationWork.record(declarationsScanned, by: step)
			lazilyInstantiatedInstancePropertiesByVariant = []
			return
		}
		var variantsVisited = 0
		defer { GenerationWork.record(declarationsScanned + variantsVisited, by: step) }
		var lazilyInstantiatedInstancePropertiesByVariant = [Set<Property>](repeating: [], count: world.variantCount)
		// The root's own body reads what it is handed.
		lazilyInstantiatedInstancePropertiesByVariant[Int(world.rootVariant)] = rootLazilyInstantiatedInstanceProperties
		let isMockWorld = world.isMockWorld
		let root = world.rootDeclaration
		// For each variant reached, the declaration that answers each of its reads, -1 where none does: no node is above the root,
		// so nothing answers what the root itself reads from above.
		var answeringDeclarations = [[DeclarationID]?](repeating: nil, count: world.variantCount)
		answeringDeclarations[Int(world.rootVariant)] = [DeclarationID](repeating: -1, count: world.reads(of: root).count)
		// A stack, since a tree can be as deep as the module has types.
		var stack: [VariantID] = [world.rootVariant]
		while let caller = stack.popLast() {
			variantsVisited += 1
			let callerAnsweringDeclarations = answeringDeclarations[Int(caller)] ?? []
			for (edgeIndex, callee) in world.calls(of: caller).enumerated() {
				let calleeReads = world.reads(of: world.declaration(of: callee))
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
				// changes what is found.
				var calleeAnswers = calleeAnsweringDeclarations
				if let resolved = answeringDeclarations[Int(callee)] {
					var merged = resolved
					for (index, readID) in calleeReads.enumerated() where Self.isOnlyIfAvailable(world.read(readID).channel) && merged[index] < 0 && calleeAnsweringDeclarations[index] >= 0 {
						merged[index] = calleeAnsweringDeclarations[index]
					}
					guard merged != resolved else { continue }
					calleeAnswers = merged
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
				}
			}
		}
		self.lazilyInstantiatedInstancePropertiesByVariant = lazilyInstantiatedInstancePropertiesByVariant
	}

	/// The by-value properties `variant`'s body reads as a wrapper's instance, of the labels its whole tree reads from
	/// above: what a call that closes a cycle on its function passes as a wrapper's instance (`NodeRecords`' cycle
	/// arguments), which its key, holding only its own type's reads, does not show.
	func lazilyInstantiatedInstanceProperties(readBy variant: VariantID) -> Set<Property> {
		lazilyInstantiatedInstancePropertiesByVariant.isEmpty ? [] : lazilyInstantiatedInstancePropertiesByVariant[Int(variant)]
	}

	/// By variant; empty in a world that declares no lazily instantiated property, whose root is handed none, and that
	/// opens no `@Sendable` function.
	private let lazilyInstantiatedInstancePropertiesByVariant: [Set<Property>]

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
}
