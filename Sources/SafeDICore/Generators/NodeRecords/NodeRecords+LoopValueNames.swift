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

extension NodeRecords {
	/// What each function of a public mock's loop takes the builder values it reads under, where the loop is written with
	/// re-entries (`LoopReentryPlan`).
	struct LoopValueNames {
		/// By variant, the name its function takes a value of each type under, by the type's source.
		var nameByType: [[String: String]]
		/// By variant, the names its body reads such a value by besides, each with the parameter it is bound from at the
		/// body's top.
		var bindings: [[(name: String, parameter: Property)]]
	}

	/// The names of the values bound on the calls of `calls`, by the variant each calls. A function takes a value under the
	/// one name every call binds it by and its body reads it by. Where there is more than one such name, as where members
	/// of a loop are held under one label, it takes the value under a name made of what it builds, label and type, and its
	/// body binds each name it reads to that parameter, so that which name it is never depends on the order the calls are
	/// met in.
	/// - Parameters:
	///   - nameByType: The name each variant's own bindings read a value of each type by, where a call binds one under it.
	///   - calls: By variant, the values each call of it binds.
	///   - namesRead: By variant, the names its body's bindings make their values from.
	///   - placesByVariant: By variant, the variants its body places, in order.
	static func loopValueNames(
		nameByType: [[String: String]],
		calls: [[[SeamHoles.ValuesBinding]]],
		namesRead: [Set<String>],
		placesByVariant: [[VariantID]],
		in world: some NodeRecordWholeWorld,
		seamHoles: SeamHoles,
		heldInstanceProperties: HeldInstanceProperties,
	) -> LoopValueNames {
		var names = LoopValueNames(nameByType: nameByType, bindings: calls.map { _ in [] })
		var typesByName = [String: Set<String>]()
		for binding in calls.joined().joined() {
			typesByName[binding.bindingName, default: []].insert(binding.boundType.asSource)
		}
		let placerByVariant = firstPlacers(placesByVariant, from: world.rootVariant)
		for (callee, callsOfCallee) in calls.enumerated() where !callsOfCallee.isEmpty {
			guard let property = world.property(of: world.declaration(of: VariantID(callee))) else { continue }
			var typeBySource = [String: TypeDescription]()
			var namesByType = [String: Set<String>]()
			for binding in callsOfCallee.joined() where binding.formsRunAfter == nil {
				namesByType[binding.boundType.asSource, default: []].insert(binding.bindingName)
				typeBySource[binding.boundType.asSource] = binding.boundType
			}
			var namesReadByType = [String: Set<String>]()
			for name in namesRead[callee] {
				for type in typesByName[name, default: []] where typeBySource[type] != nil {
					namesReadByType[type, default: []].insert(name)
				}
			}
			// The bodies around the function on the first route to it, which a hole's place reads its path from.
			var route = [VariantID(callee)]
			if placesByVariant[callee].contains(where: { world.kind(of: world.declaration(of: $0)) == .hole }) {
				while let last = route.last, last != world.rootVariant, let placer = placerByVariant[Int(last)], route.count <= placerByVariant.count {
					route.append(placer)
				}
			}
			for placed in placesByVariant[callee] {
				guard let read = valueRead(byHole: world.declaration(of: placed), through: route.map(world.declaration(of:)), in: world, seamHoles: seamHoles, heldInstanceProperties: heldInstanceProperties),
				      typeBySource[read.levelType.asSource] != nil
				else { continue }
				namesReadByType[read.levelType.asSource, default: []].insert(read.bindingName)
			}
			for (type, bound) in namesByType.sorted(by: { $0.key < $1.key }) {
				let read = namesReadByType[type, default: []]
				guard bound.union(read).count > 1, let valueType = typeBySource[type] else { continue }
				var name = ReservedName.loopValueName(ofLabel: property.label, typeIdentifier: property.typeDescription.asIdentifier)
				while typesByName[name] != nil || names.nameByType[callee].values.contains(name) {
					name += "_"
				}
				names.nameByType[callee][type] = name
				names.bindings[callee] += read.sorted().map { ($0, Property(label: name, typeDescription: valueType)) }
			}
		}
		return names
	}

	/// The body a walk from `root` first places each variant in, each body's places in order; `nil` for the root.
	private static func firstPlacers(_ placesByVariant: [[VariantID]], from root: VariantID) -> [VariantID?] {
		var placerByVariant = [VariantID?](repeating: nil, count: placesByVariant.count)
		var isEntered = [Bool](repeating: false, count: placesByVariant.count)
		isEntered[Int(root)] = true
		var open: [(body: VariantID, next: Int)] = [(root, 0)]
		while let (body, next) = open.popLast() {
			guard next < placesByVariant[Int(body)].count else { continue }
			open.append((body, next + 1))
			let callee = placesByVariant[Int(body)][next]
			GenerationWork.record(1, by: .readingLoopReentries)
			if !isEntered[Int(callee)] {
				isEntered[Int(callee)] = true
				placerByVariant[Int(callee)] = body
				open.append((callee, 0))
			}
		}
		return placerByVariant
	}

	/// The place at the top of a function's body that binds `name`, which the body reads a builder value by, to the
	/// parameter the function takes the value under.
	static func loopValueBindingPlace(name: String, parameter: Property) -> GeneratedCode {
		var record = AliasPlaceRecord(
			property: Property(label: name, typeDescription: parameter.typeDescription),
			fulfillingProperty: nil,
			text: "let \(name) = \(parameter.label)",
			reads: [PlaceRead(argumentLabel: parameter.label, label: parameter.label, property: parameter, source: .binding(label: parameter.label))],
		)
		record.loopFunctionValue = .madeWhereRead(parameter.label)
		return .place(PlacePlan(code: .empty, record: .alias(record)))
	}

	/// The place of a call that is `reentry`, which the body always holds: `property` bound to what the re-entry builds.
	static func reentryPlace(of property: Property, building reentry: ReentryUse.Reentry) -> GeneratedCode {
		let handed = reentry.labelsHanded.map { $0.read?.label ?? "nil" }
		var record = AliasPlaceRecord(
			property: property,
			fulfillingProperty: nil,
			text: "let \(property.label) = \(reentry.name)\(handed.isEmpty ? "" : "(\(handed.joined(separator: ", ")))")\(property.propertyType.isConstant ? ".instantiate()" : "")",
			reads: reentry.reads,
		)
		record.reentryHeld = reentry
		return .place(PlacePlan(code: .empty, record: .alias(record)))
	}
}
