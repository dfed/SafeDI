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

/// For each receive only if available of each variant of a world, whether some call into the variant hands it a value:
/// read from the facts' source of each call (`TypeFactsWorld.sources(ofCall:of:)`), never from a walk of the
/// declarations above the call.
///
/// Rule 1 of the per-type facts keys a read only if available alike whether it is `nil` or a value, so one variant is
/// called where the read finds a declaration and where it finds none. A call's source of the read says which: a
/// declaration the caller binds at the call's edge (`AnswerSource.Kind.bound`), nothing (`none`), or what the caller's
/// own calls hand it (`passedThrough`). A declaration gives a receive a value where it is built before the call
/// (`TypeFactsAnswer.Form.declared`, or `madeAgain` by a loop of builders) and provides a form the receive reads
/// (`ScopeGenerator.provides(_:aFormReadBy:)`); a declaration of another type, one still being built, and no declaration
/// give it `nil`. A variant whose every call gives a receive `nil` is passed `nil` for it. Any other reads the label,
/// which its function captures or takes as one optional parameter, and each call spells what its own look-up finds
/// (`TypeKeyBody.spelledArgumentValues`): the declaration, or `nil` where it finds none that serves the read.
///
/// One cell per read only if available of each variant: a bit for each receive only if available of the read's label
/// in the world, set where some call hands that receive a value. A fixed point over the calls, as
/// `TypeFactsReadArrivals` is, so neither call order nor a cycle changes it: a cell only gains bits, at most one per
/// receive of its label, so the work is the world's call sources times the receives only if available of one label.
///
/// Memory: one word per read of each variant for every 64 receives only if available of one label, for as long as the
/// world's records are made.
struct OnlyIfAvailableCallSources: Sendable {
	/// - Parameters:
	///   - world: The world whose calls are read.
	///   - receives: The properties the world's types receive only if available.
	///   - rootParameters: What the root's body is declared inside, each the nearest declaration of its label wherever a
	///     read of the label passes through to the root: a seam's parameters; empty for a production root.
	init(world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordCallSources & NodeRecordLoopFacts, receives: Set<Property>, rootParameters: [Property]) {
		var receivesByLabel = [String: [Property]]()
		for receive in receives {
			receivesByLabel[receive.label, default: []].append(receive)
		}
		// Each label's receives in one order for every run: a bit's position names a receive.
		var bitByReceive = [Property: Int]()
		var wordCount = 1
		for (label, receivesOfLabel) in receivesByLabel {
			let sortedReceives = receivesOfLabel.sorted()
			receivesByLabel[label] = sortedReceives
			for (bit, receive) in sortedReceives.enumerated() {
				bitByReceive[receive] = bit
			}
			wordCount = max(wordCount, (sortedReceives.count + 63) / 64)
		}
		// By variant, where its cells begin: one per key, `wordCount` words each.
		var offsets = [Int](repeating: 0, count: world.variantCount + 1)
		// By variant, the position among its keys of its read only if available of each label.
		var positionByLabelByVariant = [[String: Int]](repeating: [:], count: world.variantCount)
		for variant in 0..<Int32(world.variantCount) {
			let reads = world.reads(of: world.declaration(of: variant))
			offsets[Int(variant) + 1] = offsets[Int(variant)] + reads.count * wordCount
			for (position, read) in reads.enumerated() where world.read(read).channel == .optional {
				let label = world.text(ofLabel: world.read(read).label)
				if receivesByLabel[label] != nil {
					positionByLabelByVariant[Int(variant)][label] = position
				}
			}
		}
		self.wordCount = wordCount
		self.bitByReceive = bitByReceive
		self.offsets = offsets
		self.positionByLabelByVariant = positionByLabelByVariant
		var cells = [UInt64](repeating: 0, count: offsets[world.variantCount])
		guard !receivesByLabel.isEmpty else {
			self.cells = cells
			sourceStepCount = 0
			return
		}
		var sourceCount = 0
		// The receives of its label that `declared` gives a value: one bit each.
		func mask(of declared: Property) -> [UInt64] {
			var mask = [UInt64](repeating: 0, count: wordCount)
			for (bit, receive) in (receivesByLabel[declared.label] ?? []).enumerated() where ScopeGenerator.provides(declared, aFormReadBy: receive) {
				mask[bit / 64] |= 1 << UInt64(bit % 64)
			}
			return mask
		}
		// What the root's body is declared inside answers each read of the root's own.
		for parameter in rootParameters where receivesByLabel[parameter.label] != nil {
			guard let position = positionByLabelByVariant[Int(world.rootVariant)][parameter.label] else { continue }
			for (word, bits) in mask(of: parameter).enumerated() {
				cells[offsets[Int(world.rootVariant)] + position * wordCount + word] |= bits
			}
		}
		// A worklist of callers whose cells changed, each once at a time; every variant starts on it, since a call that
		// binds a read hands its callee a value whatever its own callers hand it.
		var worklist = Array((0..<Int32(world.variantCount)).reversed())
		var isQueued = [Bool](repeating: true, count: world.variantCount)
		// What one call hands its callee, folded into the callee's cells; queues the callee when they grew.
		func hand(_ sources: ArraySlice<AnswerSource>, from caller: VariantID, to callee: VariantID) {
			var changed = false
			let calleeReads = world.reads(of: world.declaration(of: callee))
			for (position, (source, read)) in zip(sources, calleeReads).enumerated() where world.read(read).channel == .optional {
				sourceCount += 1
				let handed: [UInt64]
				switch source.kind {
				case .none:
					continue
				case .bound:
					switch world.answer(source.answer).form {
					case .declared, .madeAgain:
						guard let declared = world.declaredProperty(ofKey: source.answer) else { continue }
						handed = mask(of: declared)
					case .none, .beingBuilt, .optionalParameter, .optionalLazilyInstantiatedParameter, .optionalSendableLazilyInstantiatedParameter:
						continue
					}
				case .passedThrough:
					let start = offsets[Int(caller)] + Int(source.payload) * wordCount
					handed = Array(cells[start..<start + wordCount])
				}
				for (word, bits) in handed.enumerated() {
					let index = offsets[Int(callee)] + position * wordCount + word
					if cells[index] | bits != cells[index] {
						cells[index] |= bits
						changed = true
					}
				}
			}
			if changed, !isQueued[Int(callee)] {
				isQueued[Int(callee)] = true
				worklist.append(callee)
			}
		}
		while let caller = worklist.popLast() {
			isQueued[Int(caller)] = false
			for (edgeIndex, callee) in world.calls(of: caller).enumerated() {
				hand(world.sources(ofCall: edgeIndex, of: caller), from: caller, to: callee)
			}
			// A member a loop of builders makes again is called from the top of the caller's body too.
			for (index, callee) in world.madeAgainCalls(of: caller).enumerated() {
				hand(world.sources(ofMadeAgainCall: index, of: caller), from: caller, to: callee)
			}
		}
		self.cells = cells
		sourceStepCount = sourceCount
	}

	/// Whether some call into `variant` hands `receive`, which its type receives only if available, a value. Not so for
	/// a receive whose label no read of the variant asks about: nothing above the variant answers it.
	func someCallHandsValue(to receive: Property, of variant: VariantID) -> Bool {
		guard let bit = bitByReceive[receive], let position = positionByLabelByVariant[Int(variant)][receive.label] else { return false }
		return cells[offsets[Int(variant)] + position * wordCount + bit / 64] & (1 << UInt64(bit % 64)) != 0
	}

	/// How many sources of reads only if available the fold read, a call's source once each time its caller's cells grew:
	/// what its work grows with.
	let sourceStepCount: Int

	private let wordCount: Int
	private let bitByReceive: [Property: Int]
	private let offsets: [Int]
	private let positionByLabelByVariant: [[String: Int]]
	private let cells: [UInt64]
}
