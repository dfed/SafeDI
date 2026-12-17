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
	///   - functionNames: The names of the functions that build the world's variants, which no value may hide.
	static func loopValueNames(
		nameByType: [[String: String]],
		calls: [[[SeamHoles.ValuesBinding]]],
		namesRead: [Set<String>],
		placesByVariant: [[VariantID]],
		functionNames: Set<String>,
		in world: some NodeRecordWholeWorld,
		seamHoles: SeamHoles,
	) throws -> LoopValueNames {
		var names = LoopValueNames(nameByType: nameByType, bindings: calls.map { _ in [] })
		var typesByName = [String: Set<String>]()
		for binding in calls.joined().joined() {
			typesByName[binding.bindingName, default: []].insert(binding.boundType.asSource)
		}
		let valuesReadByHoles = valuesRead(byHolesIn: placesByVariant, in: world, seamHoles: seamHoles)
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
			for read in valuesReadByHoles[callee] where typeBySource[read.levelType.asSource] != nil {
				namesReadByType[read.levelType.asSource, default: []].insert(read.bindingName)
			}
			for (type, bound) in namesByType.sorted(by: { $0.key < $1.key }) {
				let read = namesReadByType[type, default: []]
				guard bound.union(read).count > 1, let valueType = typeBySource[type] else { continue }
				let name = ReservedName.loopValueName(ofLabel: property.label, typeIdentifier: property.typeDescription.asIdentifier)
				// The name is taken where a label of the world spells it, or where the function takes values of two types so: the
				// mock is then laid out without re-entries.
				guard typesByName[name] == nil, !functionNames.contains(name), !names.nameByType[callee].values.contains(name) else { throw NodeRecordRefusal.loopNotWrittenWithReentries }
				names.nameByType[callee][type] = name
				names.bindings[callee] += read.sorted().map { ($0, Property(label: name, typeDescription: valueType)) }
			}
		}
		return names
	}

	/// The builder values the holes each variant's body places read, each the last that the first route to the body binds on
	/// the way to the hole's site. One walk holds the path to the body it is in, so that only the look-up of a site, by its
	/// path as the builders of `mock()` hold it, is as long as the path.
	private static func valuesRead(byHolesIn placesByVariant: [[VariantID]], in world: some NodeRecordWholeWorld, seamHoles: SeamHoles) -> [[SeamSignature.Hole.RouteStep.Member]] {
		var valuesRead = [[SeamSignature.Hole.RouteStep.Member]](repeating: [], count: placesByVariant.count)
		var isEntered = [Bool](repeating: false, count: placesByVariant.count)
		isEntered[Int(world.rootVariant)] = true
		var path = [Property]()
		var open: [(body: VariantID, next: Int, pathLength: Int)] = [(world.rootVariant, 0, 0)]
		while let (body, next, pathLength) = open.last {
			path.removeLast(path.count - pathLength)
			guard next < placesByVariant[Int(body)].count else {
				open.removeLast()
				continue
			}
			open[open.count - 1].next += 1
			GenerationWork.record(1, by: .readingLoopReentries)
			let placed = placesByVariant[Int(body)][next]
			let declaration = world.declaration(of: placed)
			guard let property = world.property(of: declaration) else { continue }
			let isHole = world.kind(of: declaration) == .hole
			guard isHole || !isEntered[Int(placed)] else { continue }
			path += sitePathSegment(to: declaration, building: property, from: world.declaration(of: body), in: world, isEdge: { _ in true })
			if isHole, let member = seamHoles.routeMembers(at: path).last ?? nil {
				valuesRead[Int(body)].append(member)
			} else if !isHole {
				isEntered[Int(placed)] = true
				open.append((placed, 0, path.count))
			}
		}
		return valuesRead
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
			text: "let \(property.label) = \((property.typeDescription.lazilyInstantiatedInstanceType != nil || reentry.zzRewraps && !property.propertyType.isConstant && !property.propertyType.isSendable) ? "\(property.typeDescription.asSource) { " : "")\(reentry.name)\(handed.isEmpty ? "" : "(\(handed.joined(separator: ", ")))")\(property.propertyType.isConstant || (property.typeDescription.lazilyInstantiatedInstanceType != nil || reentry.zzRewraps && !property.propertyType.isConstant && !property.propertyType.isSendable) ? ".instantiate()" : "")\((property.typeDescription.lazilyInstantiatedInstanceType != nil || reentry.zzRewraps && !property.propertyType.isConstant && !property.propertyType.isSendable) ? " }" : "")",
			reads: reentry.reads,
		)
		record.reentryHeld = reentry
		return .place(PlacePlan(code: .empty, record: .alias(record)))
	}
}
