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
	/// The refusals of `declaration` as a member of a loop of builders, whatever kind claims it: a mock world's member of a
	/// shape whose configurations these records do not hand yet (`mockLoopRefusesNothing(ofMember:in:)`). A member two
	/// parents' loops make different members of again has a variant per parent, each with a record of its own, which rebinds
	/// that variant's set (`loopRebindings(of:functionName:cycleParameters:in:mockLoopLevels:ownFunctionArguments:enteredSlots:)`);
	/// in a mock, only the variants a level builds beside another member of their loop take the loop's level
	/// (`mockLoopLevelArgument(of:variant:in:loopsOfBuilders:levels:)`).
	static func loopRefusals(of declaration: DeclarationID, in world: some NodeRecordSources) -> [NodeRecordRefusal] {
		// A member built beneath a fill takes no level (`mockLoopLevels(in:)`): no override reaches a fill's tree, so its loop
		// is made as production makes it, whatever its members' configurations hold.
		let isMockMember = world.wholeWorld.map { whole in
			isMockLoopMember(declaration, in: whole)
				&& !mockLoopRefusesNothing(ofMember: declaration, in: whole)
				&& !FilledCallRecordsMemo.declarationsBuiltBeneathFill(in: whole)[Int(declaration)]
		} == true
		return isMockMember ? [.builderLoop] : []
	}

	/// Whether `member`, a member of a loop of builders in a mock root's world, reads its override where the root's body
	/// declares its function and is handed nothing: only the root builds it, it hands no configuration to its children,
	/// and its function is not `@Sendable` (`mockOverrideSlot(of:labeled:typed:in:hasFunction:handsOverridesToChildren:isSendable:)`),
	/// so a rebinding of it inside another member's function calls it as the root's body does.
	static func mockLoopMemberTakesNothing(_ member: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts & NodeRecordLoopFacts) -> Bool {
		// A `@Sendable` function the root's body declares captures the local its override is read into
		// (`NodeRecords+MockSendable.swift`).
		world.isBuiltByRootAlone(member)
			&& (world.property(of: member)?.propertyType.isSendable == true || !isConfiguredMockNode(member, in: world))
	}

	/// Whether the loop of builders `member` belongs to, in a mock root's world, is of a shape these records make: every
	/// member at its level is handed nothing (`mockLoopMemberTakesNothing(_:in:)`), or no level that builds a member leaves
	/// its edge to a member of the loop out of its configuration, every level that builds one member of the loop builds every member
	/// alike, whatever path its body reads its overrides by, each loop's members are all `@Sendable` or none is (`@Sendable` members take their level's overrides in a `Sendable`
	/// struct, `MockLoopLevels.sendableStructByLevel`), and none builds a property nothing fulfills, whose override a member's
	/// function would take beside its own. A member that calls another module's public mock makes its loop's members again
	/// in its function before the call, as any member does (`NodeRecords.publicMockCallRecord(of:variant:in:receivesBoundAgain:enteredSlots:typesDeclaredEscaping:loopRebindings:)`).
	static func mockLoopRefusesNothing(ofMember member: DeclarationID, in world: some NodeRecordMockLoopFacts) -> Bool {
		let members = mockLoopMembers(atLevelOf: member, in: world)
		guard !members.allSatisfy({ mockLoopMemberTakesNothing($0, in: world) }) else { return true }
		// A member another level builds too has one function, whose level's argument is typed as the loop's home level's
		// (`MockLoopLevels.homeLevelByMember`), so every level that builds a member hands it the members' fields of its own
		// overrides, and must build each member alike at each. A member that makes only itself again takes no level
		// (`mockLoopLevels(in:)`), so any level builds it. Each loop's members are found once, and each level's edges are one
		// set, both dying with this check, so a level costs its members times their parents. Each level's place of a member
		// hands the overrides its own body hands its children (`mockLoopLevelArgument(of:variant:in:loopsOfBuilders:levels:)`),
		// however that body reads them: `mock()`'s own at the root, the configuration a level's function is handed, the local
		// a level built in a `@Sendable` function captures or its field of its parent's beneath one, or, at a level on a
		// cycle of the mock, the configuration the level was entered with. So levels that read their overrides by other
		// paths build the members alike.
		var componentByMember = [DeclarationID: Set<DeclarationID>]()
		var edgesByLevel = [DeclarationID: Set<DeclarationID>]()
		var loopLevelsByComponent = [Set<DeclarationID>: [DeclarationID: Set<DeclarationID>]]()
		// The levels that build each of a loop's members as a member of it, as `mockLoopLevels(in:)` finds them.
		func loopLevels(of component: Set<DeclarationID>) -> [DeclarationID: Set<DeclarationID>] {
			if let found = loopLevelsByComponent[component] {
				return found
			}
			let found = mockLoopLevelsByMember(ofComponent: component, in: world)
			loopLevelsByComponent[component] = found
			return found
		}
		for member in members where world.madeAgainByAnyVariant(from: member) != [member] {
			let component: Set<DeclarationID>
			if let found = componentByMember[member] {
				component = found
			} else {
				component = Set(mockLoopComponent(of: member, in: world))
				for componentMember in component {
					componentByMember[componentMember] = component
				}
			}
			// Only a level where the member is in its loop builds it as a member: a level that builds it beside no other member
			// of its loop builds a variant of it that makes none of them again, which takes no level's overrides.
			let levels = loopLevels(of: component)
			let memberLevels = levels[member] ?? []
			for parent in world.parents(of: member) where memberLevels.contains(parent.parent) {
				let edges = edgesByLevel[parent.parent] ?? Set(world.edges(from: parent.parent))
				edgesByLevel[parent.parent] = edges
				// The home level's overrides type the level's argument (`MockLoopLevels.homeLevelByMember`), and a member the
				// home's configuration leaves out is made again with no override (`mockLoopRebindingArguments`), as the walk
				// builds it beneath an edge left out. So every level leaves out the members the home leaves out: a level that
				// holds an override the home's type has no field of would have it read. A level that leaves out a member the
				// home holds hands that field's default, an empty configuration or no closure, which makes the member again
				// with no override, as the walk does beneath the edge (`mockLoopLevelValue(ofHome:component:placedBy:in:levels:)`).
				let home = mockLoopHome(amongLevels: levels, in: world)
				guard !component.contains(where: { mockConfigurationLeavesOut($0, builtBy: home, in: world) && !mockConfigurationLeavesOut($0, builtBy: parent.parent, in: world) })
				else { return false }
				// A level of another type than the home's hands a value of the home's type made of the fields of its own overrides
				// for the members the home's value holds (`mockLoopLevelValue(ofHome:component:placedBy:in:levels:)`), so it must build
				// each of them: a level that receives one, as a mock root's received builder, which the root builds, is received
				// beneath it, has no field of it to read.
				guard mockLoopLevelType(of: parent.parent, in: world) == mockLoopLevelType(of: home, in: world)
					|| !mockLoopLevelLacksFieldOfHomeValue(parent.parent, home: home, component: component, in: world)
				else { return false }
			}
		}
		// A loop of `@Sendable` members and members that are not would hand one struct to functions of both kinds. A level
		// that builds a loop of each kind hands each its own argument (`MockLoopLevels.sendableStructByLevel`).
		let component = componentByMember[member] ?? Set(mockLoopComponent(of: member, in: world))
		let sendableMembers = component.count { world.property(of: $0)?.propertyType.isSendable == true }
		guard sendableMembers == 0 || sendableMembers == component.count else { return false }
		// A configuration these records make evaluates the default value of each field it is not given again, where the walk
		// evaluates each default once, when `mock()` makes the configuration. They make one in two places. Where a level or
		// the home level leaves a member out: the field of the home level's type that such a level hands (`.init()`), the
		// member made again with an empty one, and the member made beneath an edge left out, which takes its own defaults on
		// every call where the walk reads its level's configuration, but only where the home is the mock root: beneath a home
		// that is not, the member made again rebinds its mates with the home's own fields, not left out
		// (`mockLoopRebindingArguments`), and its own empty configuration reads no field another default is made from. Nor
		// where the level is built beneath a place of the member on every path, where every member made again finds that
		// place and reads no field (`mockLoopLeftOutFieldValue(of:level:in:levels:)`). Nor where the level is of the member's own
		// type, which hands its own configuration for the member and is the place of its type every member made again
		// beneath it finds (`mockLoopLevelIsOfTypeOf(_:level:in:)`). And where a level of another type than the home's builds
		// a member that takes its level: every level then hands the value of the home level's type made of the members'
		// fields (`mockLoopLevelValue(ofHome:component:placedBy:in:levels:)`), whose other fields take their defaults on every call
		// (`declarationsConfiguredAgain(byValueOfHome:component:in:)`). Elsewhere every configuration a member takes is one
		// the walk makes too, a field of its level's, handed whole. A loop where a declaration so configured again takes a
		// default-valued parameter into its configuration keeps the walk, whose values a default with a side effect would
		// otherwise tell apart, unless every such default makes the same value on every evaluation
		// (`defaultValueIsTheSameOnEveryEvaluation(of:)`), or every construction evaluates it, in the walk as in these
		// records (`mockConfigurationFieldEvaluatesItsDefaultOnEveryConstruction(_:of:in:)`).
		let levelsByMember = loopLevels(of: component)
		let levels = levelsByMember.values.reduce(into: Set<DeclarationID>()) { $0.formUnion($1) }
		let home = mockLoopHome(amongLevels: levelsByMember, in: world)
		let homeType = mockLoopLevelType(of: home, in: world)
		// A loop of plain members whose value of the home level's type would make such a default again is handed a struct of
		// the members' fields instead (`mockLoopHandsMembersStruct(component:levelsByMember:home:in:)`), as a loop of
		// `@Sendable` members is, whose field for a member a level leaves out is `nil` there
		// (`SendableLoopStruct.Field.isNilWhereLeftOut`), so no member left out makes one either. A loop handed a struct only so
		// that it can say where it was entered (`mockLoopMembersReadFromMock(component:levelsByMember:home:in:)`) is judged here as
		// if it were handed the home level's value, the stricter answer: a mock that refuses it stays refused, with no value
		// changed. Asking `MockLoopLevels.plainStructByLevel` here instead would end the difference.
		let handsStruct = mockLoopHandsMembersStruct(component: component, levelsByMember: levelsByMember, home: home, in: world)
		var reachedAvoidingPlacesByMember = [DeclarationID: Set<DeclarationID>]()
		let leavesMemberOut = !handsStruct && component.contains { member in
			levels.union([home]).contains { level in
				guard mockConfigurationLeavesOut(member, builtBy: level, in: world), !mockLoopLevelIsOfTypeOf(member, level: level, in: world), home == world.rootDeclaration else { return false }
				guard sendableMembers == 0 else { return true }
				let reached = reachedAvoidingPlacesByMember[member] ?? mockLoopDeclarationsReached(avoidingPlacesOf: member, component: component, in: world)
				reachedAvoidingPlacesByMember[member] = reached
				return reached.contains(level) && !mockLoopLevelIsOfTypeOfEveryChild(of: member, level: level, component: component, in: world)
			}
		}
		// A loop of `@Sendable` members is handed a struct of the members' fields alone at every level
		// (`MockLoopLevels.sendableStructByLevel`), never a value of the home level's type, so no other field's default is
		// evaluated again there.
		let handsValueOfHomeType = sendableMembers == 0 && component.contains { member in
			world.madeAgainByAnyVariant(from: member) != [member] && (levelsByMember[member] ?? []).contains { mockLoopLevelType(of: $0, in: world) != homeType }
		}
		// The mock root's own default-valued parameters are `mock()`'s, evaluated once per call as the walk does, unless a
		// member makes the root again from a configuration.
		let configuredAgain = (leavesMemberOut ? component.union(levels) : [])
			.union(handsValueOfHomeType && !handsStruct ? declarationsConfiguredAgain(byValueOfHome: home, component: component, in: world) : [])
			.subtracting(component.contains(world.rootDeclaration) ? [] : [world.rootDeclaration])
		guard !configuresAgainDefaultEvaluatedOnce(configuredAgain, in: world) else { return false }
		return !members.contains { buildsUnavailableDependency(beneath: $0, in: world) }
	}

	/// The labels of the fields of each loop of plain members' struct (`MockLoopLevels.plainStructByLevel`) that a level other
	/// than the mock root places a member with and has no field of in its configuration, where the place would otherwise hand
	/// the value that serves every level (`mockLoopLevelArgument(of:variant:in:loopsOfBuilders:levels:)`), which reads each
	/// field of the overrides the level's body hands its children. A copy of the root's type made again inside one loop that
	/// places the members of another loop the root is home to is such a level: it holds no field of its own loop's members
	/// it receives or is. No member it places reads such a field, each a member of another loop than the field's.
	static func mockLoopPlainStructFieldsLackedByLevel(in world: some NodeRecordMockLoopFacts, levels: MockLoopLevels) -> [DeclarationID: Set<String>] {
		var lackedByLevel = [DeclarationID: Set<String>]()
		for (member, home) in levels.homeLevelByMember where levels.takingLevel.contains(member) {
			guard let plainStruct = levels.plainStructByLevel[home] else { continue }
			for level in levels.loopLevelsByMember[member] ?? [] where level != world.rootDeclaration && !mockLoopLevel(level, leavesOutMemberOf: levels.componentByMember[member] ?? [], heldByHome: home, in: world) {
				let configuredLabels = Set(world.edges(from: level).filter { !mockConfigurationLeavesOut($0, builtBy: level, in: world) }.compactMap { world.property(of: $0)?.label })
				// A field of its own loop that the level builds no member under, where every function reads that field of `mock()`'s
				// own overrides, is handed those (`mockLoopMemberIsReadOfRootOverrides(_:component:in:)`), not left `nil`.
				let component = Set(levels.componentByMember[member] ?? [])
				let fields = plainStruct.holdsOnlyItsLoop ? component.compactMap { plainStruct.fieldIndexByMember[$0] }.map { plainStruct.fields[$0] } : plainStruct.fields
				let lacked = fields.filter { field in
					let label = world.property(of: field.member)?.label ?? field.label
					return !configuredLabels.contains(label)
						&& !(component.contains(field.member) && !mockLoopLevel(level, buildsMemberLabeled: label, in: world) && mockLoopMemberIsReadOfRootOverrides(field.member, component: component, in: world))
				}.map { world.property(of: $0.member)?.label ?? $0.label }
				if !lacked.isEmpty {
					lackedByLevel[level, default: []].formUnion(lacked)
				}
			}
		}
		return lackedByLevel
	}

	/// Whether `level`, a level of a loop whose members are `component` and whose home level is `home`, builds no member
	/// under the label of a field the value of the home's type holds (`mockLoopLevelValue(ofHome:component:placedBy:in:levels:)`),
	/// which its overrides therefore have no field of.
	private static func mockLoopLevelLacksFieldOfHomeValue(_ level: DeclarationID, home: DeclarationID, component: Set<DeclarationID>, in world: some NodeRecordMockLoopFacts) -> Bool {
		let labels = Set(world.edges(from: level).compactMap { world.property(of: $0)?.label })
		return world.edges(from: home).contains { field in
			component.contains(field)
				&& mockLoopOverridesType(of: field, in: world) != nil
				&& !mockConfigurationLeavesOut(field, builtBy: home, in: world)
				&& world.property(of: field).map { !labels.contains($0.label) } ?? false
				&& !mockLoopMemberIsReadOfRootOverrides(field, component: component, in: world)
		}
	}

	/// Whether every function that makes `member`, a member of a loop, `component`, again from its level's value reads it of
	/// `mock()`'s own overrides as 2.4.5's does: the member is one only the mock root builds
	/// (`mockLoopMemberIsBuiltOnlyByRoot(_:component:in:)`), or only such members make it again. 2.4.5 declares the function
	/// of a member only the root builds in `mock()`'s body, and every member that function makes again reads `mock()`'s
	/// own override, at whatever level the loop was entered. So a level that builds none of `member` under its label, as a
	/// level of the type of another member of the loop that the root builds, hands that override rather than a field its own
	/// overrides lack.
	private static func mockLoopMemberIsReadOfRootOverrides(_ member: DeclarationID, component: Set<DeclarationID>, in world: some NodeRecordVariantFacts & NodeRecordParentFacts & NodeRecordLoopFacts) -> Bool {
		mockLoopMemberIsBuiltOnlyByRoot(member, component: component, in: world) || component.allSatisfy { mate in
			world.loopsOfBuilders?.madeAgain(from: mate).contains(member) != true || mockLoopMemberIsBuiltOnlyByRoot(mate, component: component, in: world)
		}
	}

	/// Whether the only functions that read `member`'s field of a level's value are those of mates only the mock root
	/// builds: at least one mate other than `member` makes it again, and every such mate is one only the root builds
	/// (`mockLoopMemberIsBuiltOnlyByRoot(_:component:in:)`). `member` making itself again reads no field of the level, as
	/// its own configuration holds none of it. 2.4.5 declares such a mate's function in `mock()`'s body, so every member
	/// it makes again reads `mock()`'s own override, at whatever level the loop was entered: a level of another type that
	/// builds a member under the same label hands that override, not its own field, which is another place's.
	private static func mockLoopMemberIsReadOnlyByMatesTheRootBuilds(_ member: DeclarationID, component: Set<DeclarationID>, in world: some NodeRecordVariantFacts & NodeRecordParentFacts & NodeRecordLoopFacts) -> Bool {
		let makers = component.filter { $0 != member && world.loopsOfBuilders?.madeAgain(from: $0).contains(member) == true }
		return !makers.isEmpty && makers.allSatisfy { mockLoopMemberIsBuiltOnlyByRoot($0, component: component, in: world) }
	}

	/// Whether `member`, a member of a loop, `component`, is one only the mock root builds: every member of the loop under
	/// its label is a child of the root alone. Every level then receives the root's, whose function reads `mock()`'s own
	/// override of it, as 2.4.5's does, so a level that receives it hands that override
	/// (`mockLoopLevelValue(ofHome:component:placedBy:in:levels:)`) rather than a field its own overrides lack.
	private static func mockLoopMemberIsBuiltOnlyByRoot(_ member: DeclarationID, component: Set<DeclarationID>, in world: some NodeRecordVariantFacts & NodeRecordParentFacts) -> Bool {
		guard let label = world.property(of: member)?.label else { return false }
		return component.allSatisfy { mate in
			world.property(of: mate)?.label != label || world.parents(of: mate).allSatisfy { $0.parent == world.rootDeclaration }
		}
	}

	/// The declarations whose configurations the value of `home`'s type made of the fields for `component`'s members makes
	/// again (`mockLoopLevelValue(ofHome:component:placedBy:in:levels:)`): `home`, whose other fields take their defaults, unless it
	/// is the root, whose own parameters `mock()` takes, and every declaration beneath an edge of `home` the value takes no
	/// field of, whose configuration is that field's default or nested in it.
	private static func declarationsConfiguredAgain(byValueOfHome home: DeclarationID, component: Set<DeclarationID>, in world: some NodeRecordMockLoopFacts) -> Set<DeclarationID> {
		var configuredAgain: Set<DeclarationID> = home == world.rootDeclaration ? [] : [home]
		var stack = world.edges(from: home).filter { edge in
			!(component.contains(edge) && mockLoopOverridesType(of: edge, in: world) != nil && !mockConfigurationLeavesOut(edge, builtBy: home, in: world))
		}
		while let next = stack.popLast() {
			guard next != home, configuredAgain.insert(next).inserted else { continue }
			stack.append(contentsOf: world.edges(from: next))
		}
		return configuredAgain
	}

	/// The members of loops of builders in a mock root's world that `member` makes again or is made again by, each in turn,
	/// in declaration order: the members one level's argument passes between, which take one type of it.
	static func mockLoopComponent(of member: DeclarationID, in world: some NodeRecordMockLoopFacts) -> [DeclarationID] {
		var component: Set<DeclarationID> = [member]
		var stack = [member]
		while let next = stack.popLast() {
			var neighbors = Array(world.madeAgainByAnyVariant(from: next))
			for parent in world.parents(of: next) {
				neighbors.append(contentsOf: world.edges(from: parent.parent).filter { world.madeAgainByAnyVariant(from: $0).contains(next) })
			}
			for neighbor in neighbors where component.insert(neighbor).inserted {
				stack.append(neighbor)
			}
		}
		return component.sorted()
	}

	/// The levels that build each member of the loop whose members are `component` as a member of it. Every parent of a
	/// member whose variants make one set again does, or of a member on a cycle, whose closers call the function every
	/// variant shares, but a parent whose call closes the cycle on the member, which hands the function the level it was
	/// itself handed (`closesCycle(onMember:from:in:)`). A member two levels' loops make different members of again (`TypeFactsWorld.loopMembersSharedApart`)
	/// is built as a member only where its level builds another member beside it: a level that builds it alone builds a
	/// variant that makes none of its loop's members again, as the walk builds it, whose function reads the wrappers above
	/// it and takes no level's overrides. Counted over each member's parents once.
	static func mockLoopLevelsByMember(ofComponent component: Set<DeclarationID>, in world: some NodeRecordMockLoopFacts) -> [DeclarationID: Set<DeclarationID>] {
		var membersByLevel = [DeclarationID: Set<DeclarationID>]()
		for member in component {
			for parent in world.parents(of: member) {
				membersByLevel[parent.parent, default: []].insert(member)
			}
		}
		var levelsByMember = [DeclarationID: Set<DeclarationID>]()
		let buildsSendableMember = component.contains { world.property(of: $0)?.propertyType.isSendable == true }
		for member in component {
			let callsOneFunction = callsOneFunctionAtEveryLevel(member, loopsOfBuilders: world.loopsOfBuilders, in: world)
			levelsByMember[member] = Set(world.parents(of: member).map(\.parent).filter { parent in
				!closesCycle(onMember: member, from: parent, in: world) && ((callsOneFunction && (buildsSendableMember || !buildsAloneOnCycle(member, at: parent, membersByLevel: membersByLevel, in: world))) || (membersByLevel[parent]?.count ?? 0) > 1)
			})
		}
		return levelsByMember
	}

	/// Whether `parent` builds `member`, a member on a cycle whose variants make no one set again, beside no other member of
	/// its loop: the function it builds there is the one the cycle's closers call, which reads that level's overrides as
	/// the walk does, so it takes no loop's level.
	static func buildsAloneOnCycle(_ member: DeclarationID, at parent: DeclarationID, membersByLevel: [DeclarationID: Set<DeclarationID>], in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts & NodeRecordLoopFacts) -> Bool {
		parent == world.rootDeclaration && world.loopsOfBuilders?.madeAgain(from: member).isEmpty != false && (membersByLevel[parent]?.count ?? 0) <= 1
	}

	/// Whether every level that builds `member`, a member of a mock's loop of builders, calls one function of it, which
	/// takes the loop's level wherever any level builds it as a member: a member whose variants make one set again, and a
	/// member on a cycle, whose closers call the function the cycle closes on.
	static func callsOneFunctionAtEveryLevel(_ member: DeclarationID, loopsOfBuilders: TypeFactsGraph?, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts & NodeRecordLoopFacts) -> Bool {
		loopsOfBuilders?.madeAgain(from: member).isEmpty == false || world.isOnCycle(member)
	}

	/// Whether `parent`'s place of `member` closes a cycle on it: a parent of the member's own component.
	static func closesCycle(onMember member: DeclarationID, from parent: DeclarationID, in world: some NodeRecordMockLoopFacts) -> Bool {
		world.isOnCycle(member) && world.component(of: parent) == world.component(of: member)
	}

	/// The home level of a loop whose members' levels are `levelsByMember` (`mockLoopLevelsByMember(ofComponent:in:)`): the
	/// first of them.
	static func mockLoopHome(amongLevels levelsByMember: [DeclarationID: Set<DeclarationID>], in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts & NodeRecordLoopFacts) -> DeclarationID {
		levelsByMember.values.compactMap { $0.min() }.min() ?? world.rootDeclaration
	}

	/// The members of loops of builders at the level that builds `member`, in the order the level builds them.
	static func mockLoopMembers(atLevelOf member: DeclarationID, in world: some NodeRecordMockLoopFacts) -> [DeclarationID] {
		let level = world.parents(of: member).first?.parent ?? world.rootDeclaration
		return world.edges(from: level).filter { isMockLoopMember($0, in: world) }
	}

	/// Whether a node in `declaration`'s tree builds a property nothing fulfills, whose override `mock()` hands down as an
	/// argument of its own (`NodeRecords+MockUnavailableDependency.swift`).
	private static func buildsUnavailableDependency(beneath declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts & NodeRecordLoopFacts) -> Bool {
		var stack = Array(world.edges(from: declaration))
		var visited = Set<DeclarationID>()
		while let next = stack.popLast() {
			guard visited.insert(next).inserted else { continue }
			guard !world.scope(of: next).isUnavailableDependency else { return true }
			stack.append(contentsOf: world.edges(from: next))
		}
		return false
	}

	/// Which members of a mock root's loops of builders take their level's overrides, and the name each level's argument
	/// is passed under. Computed once per world (`NodeRecords.init`), and holding only declaration IDs and names, for as
	/// long as the world's records are made.
	struct MockLoopLevels: Sendable {
		/// The members whose functions take their level's overrides: each makes again a member that takes its own
		/// overrides or its level's, so that a member that hands nothing keeps the walk's bytes.
		var takingLevel = Set<DeclarationID>()
		/// The level whose overrides' type each member taking its level's overrides takes them as: the first of the levels
		/// that build a member of its loop (`mockLoopComponent(of:in:)`), so that every member of a loop takes one type,
		/// which another level hands a value of made of its own overrides' fields (`mockLoopLevelArgument(of:variant:in:loopsOfBuilders:levels:)`).
		var homeLevelByMember = [DeclarationID: DeclarationID]()
		/// The members of each member's loop, for the fields another level hands.
		var componentByMember = [DeclarationID: [DeclarationID]]()
		/// The levels that build each member as a member of its loop (`mockLoopLevelsByMember(ofComponent:in:)`).
		var loopLevelsByMember = [DeclarationID: Set<DeclarationID>]()
		/// The members the mock root promotes whose label another level of their loop builds too
		/// (`mockLoopMembersReadFromMock(component:levelsByMember:home:in:)`), each with the member of its level's struct that
		/// says which of the two a mate makes again (`SendableLoopStruct.entriesFromMock`): one name for each loop.
		var entryFromMockByMember = [DeclarationID: String]()
		/// The parents of the members in `entryFromMockByMember`, by their loop's name there: each builds a label of the loop
		/// the root promotes, so a loop it enters makes its own again.
		var parentsByEntryFromMock = [String: Set<DeclarationID>]()
		/// The variants of loop members that a loop entered from the mock root's body reaches
		/// (`mockLoopVariantsEnteredFromMock(members:in:)`), found where `entryFromMockByMember` holds a member: a variant that only
		/// other levels enter makes each such member again as its level's own.
		var variantsEnteredFromMock = Set<VariantID>()
		/// The name each home level's argument is passed under, `__safeDI_<LevelType>_loopConfiguration`, claimed apart
		/// from every builder function name of the world and from the names of the levels claimed before it.
		var parameterNameByLevel = [DeclarationID: String]()
		/// The struct each home level of a loop of `@Sendable` members hands them in its configuration's place, which is
		/// not `Sendable`: one per level, holding each member's override, so that a loop of k members spells k fields.
		var sendableStructByLevel = [DeclarationID: SendableLoopStruct]()
		/// The struct each home level of a loop of plain members hands them where a level of another type than the home
		/// builds a member that takes its level (`mockLoopHandsMembersStruct(component:levelsByMember:home:in:)`): one per
		/// level, holding each member's override, made of each level's own fields, so that no other field of the home's
		/// configuration is made again with its default on every call, which the walk evaluates once.
		var plainStructByLevel = [DeclarationID: SendableLoopStruct]()
		/// The levels of a loop of plain members whose home is the mock root that leave each member of it out and are built
		/// beneath a place of the member on every path (`mockLoopDeclarationsReached(avoidingPlacesOf:component:in:)`):
		/// each hands `mock()`'s own field for the member (`mockLoopLeftOutFieldValue(of:level:in:levels:)`).
		var levelsHandingRootFieldByMember = [DeclarationID: Set<DeclarationID>]()
		/// The home levels other than the mock root that may be entered left out
		/// (`MockEnteredSlots.mayBeEnteredLeftOutByDeclaration`): their members take the level's overrides optionally, `nil`
		/// where the level was entered left out, so no configuration of it is made where 2.4.5's walk makes none.
		var optionalHomes = Set<DeclarationID>()
		/// The members taking their level whose functions, once made, read none of it (`NodeRecords.membersReadingNoLevel`):
		/// a member whose function takes its mates and makes none again, so that only its `_received` function, through the
		/// copies it hands each mate, reads its level. Their functions, and every call of them, take no level, which the
		/// world's records are made again for.
		var membersTakingNoLevel = Set<DeclarationID>()
		/// The labels of the fields of a loop of plain members' struct (`plainStructByLevel`) that each level other than the
		/// mock root places members with and has no field of in its configuration
		/// (`mockLoopPlainStructFieldsLackedByLevel(in:levels:)`): a copy of the root's type made again inside one loop that
		/// places the members of another loop the root is home to, which neither receives nor is a field of its own
		/// configuration. Each such level hands the struct made of its own fields, `nil` for each field it lacks.
		var plainStructFieldsLackedByLevel = [DeclarationID: Set<String>]()
		/// The levels of `plainStructFieldsLackedByLevel` that may be entered left out
		/// (`MockEnteredSlots.mayBeEnteredLeftOutByDeclaration`): each hands `nil` for every field where it was, so that the
		/// members it places are made with no override, as 2.4.5's walk makes them beneath the edge left out, rather than
		/// from the empty configuration it was entered with, whose defaults the walk does not make.
		var plainStructLevelsMayBeEnteredLeftOut = Set<DeclarationID>()
	}

	/// A `Sendable` struct `mock()` declares for a loop of `@Sendable` members: each member's override, a `@Sendable`
	/// closure or a configuration of the `Sendable` form, under the member's label. Every level that builds the members
	/// binds one, made of the locals it reads the members' overrides into (`mockLoopSendableStructBindings(atLevel:in:levels:slots:fieldsReadOfOverrides:)`),
	/// and hands it to each member's function, which hands it on.
	struct SendableLoopStruct: Sendable {
		/// The struct's name, claimed apart from every builder function name of the world and every level's argument.
		let typeName: String
		/// The name each level binds it under, and each member's function takes it by: the home level's argument's.
		let parameterName: String
		/// A field for each member whose function takes overrides, in the home level's order.
		var fields: [Field]
		/// Whether the struct is `Sendable`, for a loop of `@Sendable` members. A loop of plain members that a level of
		/// another type than its home builds is handed one that is not (`MockLoopLevels.plainStructByLevel`).
		var isSendable = true
		/// The name of a `Bool` for each loop of the home level, the mock root, in which another level builds a label the root
		/// promotes. A member made again under one is the wrapper `mock()` was passed where the loop was entered from the
		/// root's body, and the level's own where a level that builds the label entered it. One is enough for a loop: a
		/// member's function that a level enters makes again only members whose labels that level builds, and reads the others
		/// from above. A loop that no such level enters has none. Each is named after a parameter of `mock()` its own loop
		/// has, and no member is in two loops, so no two are named alike, nor like a field, whose label SafeDI's prefix cannot
		/// start. Which of a loop's parameters it is named after follows the order its members are declared in; nothing else does.
		var entriesFromMock = [String]()
		/// Whether a value of the struct holds only the fields and the `entriesFromMock` of the loop whose member it is handed
		/// to, every other taking its default: nothing beneath a member of one loop reads what is another's
		/// (`mockLoopPlainStructValue(_:placedBy:component:in:levels:)`). Otherwise each call would write every loop of the
		/// home, and the code would grow with the square of their number.
		var holdsOnlyItsLoop = false
		/// The place in `fields` of each member's field, for a loop of plain members.
		var fieldIndexByMember = [DeclarationID: Int]()

		/// A member's override: the member's label and the type of its override.
		struct Field: Sendable {
			let member: DeclarationID
			let label: String
			let type: TypeDescription
			/// Whether the field is optional, `nil` where the level handing the struct leaves the member out: a configuration
			/// made there would evaluate its defaults on every call, where the walk evaluates them once
			/// (`mockLoopPlainStructValue(_:placedBy:component:in:levels:)`). A member made again from `nil` is entered left out
			/// (`mockLoopRebindingArguments`), as the walk makes it beneath the edge left out.
			var isNilWhereLeftOut = false
			/// Whether the field is optional, `nil` where a level of another loop of the same home, a home other than the mock
			/// root, hands the struct and builds no member under the field's label: nothing beneath that level reads the field,
			/// and no binding of the home's configuration is in scope there (`mockLoopPlainStructValue(_:placedBy:component:in:levels:)`).
			/// Also set where the struct's values hold only their loop's fields (`SendableLoopStruct.holdsOnlyItsLoop`), whose
			/// home is the mock root: a value of another loop leaves the field out.
			var isNilAtLevelsOfOtherLoops = false

			/// Whether the field is optional.
			var isOptional: Bool {
				isNilWhereLeftOut || isNilAtLevelsOfOtherLoops
			}
		}

		/// The struct's type.
		var type: TypeDescription {
			.simple(name: typeName)
		}

		/// The struct's declaration, its lines unindented.
		var declaration: [String] {
			["nonisolated struct \(typeName)\(isSendable ? ": Sendable" : "") {"]
				+ fields.map { "\(ScopeGenerator.standardIndent)\(holdsOnlyItsLoop ? "var" : "let") \($0.label.spelledAsMemberDeclarationName): \(($0.isOptional ? .optional($0.type) : $0.type).asSource)\(holdsOnlyItsLoop ? " = nil" : "")" }
				+ entriesFromMock.map { "\(ScopeGenerator.standardIndent)\(holdsOnlyItsLoop ? "var" : "let") \($0): Bool\(holdsOnlyItsLoop ? " = false" : "")" }
				+ ["}"]
		}
	}

	/// The members of `world`'s loops of builders that take their level's overrides (`MockLoopLevels`), a least fixed
	/// point over the members, and their levels' names, claimed in declaration order.
	static func mockLoopLevels(in world: some NodeRecordMockLoopFacts) -> MockLoopLevels {
		var levels = MockLoopLevels()
		guard world.isMockWorld else { return levels }
		let loopMembers = (0..<world.declarationCount).map { DeclarationID($0) }.filter { isMockLoopMember($0, in: world) }
		guard !loopMembers.isEmpty else { return levels }
		// No override reaches a fill's tree, which is built as production builds it (`insideFillClaim(of:in:filledCalls:)`),
		// so a loop of builders there hands its members nothing, as the walk's does.
		let isBuiltBeneathFill = FilledCallRecordsMemo.declarationsBuiltBeneathFill(in: world)
		let members = loopMembers.filter { !isBuiltBeneathFill[Int($0)] }
		var changed = true
		while changed {
			changed = false
			// A member that makes again only itself hands its rebinding its own overrides (`loopRebindings(of:functionName:cycleParameters:in:mockLoopLevels:ownFunctionArguments:enteredSlots:)`),
			// so it takes no level, whichever levels build it.
			for member in members where !levels.takingLevel.contains(member) && world.madeAgainByAnyVariant(from: member) != [member] {
				let makesAgainMemberTakingOverrides = world.madeAgainByAnyVariant(from: member).contains { madeAgain in
					!mockLoopMemberTakesNothing(madeAgain, in: world) || levels.takingLevel.contains(madeAgain)
				}
				guard makesAgainMemberTakingOverrides else { continue }
				levels.takingLevel.insert(member)
				changed = true
			}
		}
		var names = GeneratedNameAllocator(reserving: Set((0..<world.declarationCount).compactMap { declaration in
			world.property(of: DeclarationID(declaration)).map { ScopeGenerator.functionName(toBuildPropertyNamed: $0.label) }
		}))
		var sendableHomes = [DeclarationID: String]()
		var plainHomes = Set<DeclarationID>()
		var plainStructHomes = Set<DeclarationID>()
		for member in members where levels.takingLevel.contains(member) {
			if levels.homeLevelByMember[member] == nil {
				let component = mockLoopComponent(of: member, in: world)
				let loopLevels = mockLoopLevelsByMember(ofComponent: Set(component), in: world)
				let home = mockLoopHome(amongLevels: loopLevels, in: world)
				for componentMember in component {
					levels.homeLevelByMember[componentMember] = home
					levels.componentByMember[componentMember] = component
					levels.loopLevelsByMember[componentMember] = loopLevels[componentMember] ?? []
				}
				let membersReadFromMock = mockLoopMembersReadFromMock(component: component, levelsByMember: loopLevels, home: home, in: world)
				if let first = membersReadFromMock.first {
					let entryName = ReservedName.loopEntryFromMockMemberName(ofParameterNamed: first.parameterName)
					for memberReadFromMock in membersReadFromMock {
						levels.entryFromMockByMember[memberReadFromMock.member] = entryName
						levels.parentsByEntryFromMock[entryName, default: []].formUnion(world.parents(of: memberReadFromMock.member).map(\.parent))
					}
				}
				// A value of the home level's type cannot say where the loop was entered, so a loop of plain members that must say
				// so is handed a struct. `mockLoopRefusesNothing` asks `mockLoopHandsMembersStruct` alone and so judges such a loop
				// more strictly, as if it were handed that value.
				let isLoopOfPlainMembers = !component.contains { world.property(of: $0)?.propertyType.isSendable == true }
				if isLoopOfPlainMembers, !membersReadFromMock.isEmpty || mockLoopHandsMembersStruct(component: Set(component), levelsByMember: loopLevels, home: home, in: world) {
					plainStructHomes.insert(home)
				}
				if home == world.rootDeclaration, isLoopOfPlainMembers {
					let allLevels = loopLevels.values.reduce(into: Set<DeclarationID>()) { $0.formUnion($1) }
					for field in world.edges(from: home) where component.contains(field) {
						let leavingOut = allLevels.filter { mockConfigurationLeavesOut(field, builtBy: $0, in: world) }
						guard !leavingOut.isEmpty else { continue }
						let reached = mockLoopDeclarationsReached(avoidingPlacesOf: field, component: Set(component), in: world)
						levels.levelsHandingRootFieldByMember[field] = leavingOut.subtracting(reached)
					}
				}
			}
			guard let level = levels.homeLevelByMember[member] else { continue }
			let parameterName: String
			if let claimed = levels.parameterNameByLevel[level] {
				parameterName = claimed
			} else {
				let typeIdentifier = world.scope(of: level).instantiable.concreteInstantiable.asIdentifier
				parameterName = names.claim(ReservedName.loopLevelConfigurationParameterName(ofTypeIdentifier: typeIdentifier))
				levels.parameterNameByLevel[level] = parameterName
			}
			// The members of one loop are all `@Sendable` or none is (`mockLoopRefusesNothing(ofMember:in:)`), but a level
			// can build a loop of each kind.
			if world.property(of: member)?.propertyType.isSendable == true {
				sendableHomes[level] = parameterName
			} else {
				plainHomes.insert(level)
			}
		}
		if !levels.entryFromMockByMember.isEmpty {
			levels.variantsEnteredFromMock = mockLoopVariantsEnteredFromMock(members: Set(levels.componentByMember.keys), in: world)
		}
		func entriesFromMock(ofLoopsAt home: DeclarationID, areSendable: Bool) -> [String] {
			var entries = [String]()
			var visited = Set<String>()
			for member in world.edges(from: home) {
				if let name = levels.entryFromMockByMember[member], world.property(of: member)?.propertyType.isSendable == areSendable, visited.insert(name).inserted {
					entries.append(name)
				}
			}
			return entries
		}
		// Each home level of `@Sendable` members, once every loop's home is known, in declaration order. A level that also
		// hands its configuration to plain members hands the struct under a name claimed apart from it.
		for (level, parameterName) in sendableHomes.sorted(by: { $0.key < $1.key }) {
			let typeIdentifier = world.scope(of: level).instantiable.concreteInstantiable.asIdentifier
			var fields = [SendableLoopStruct.Field]()
			for member in world.edges(from: level) where levels.homeLevelByMember[member] == level && world.property(of: member)?.propertyType.isSendable == true {
				if let property = world.property(of: member), let type = mockLoopOverridesType(of: member, in: world) {
					fields.append(SendableLoopStruct.Field(member: member, label: property.label, type: type))
				}
			}
			levels.sendableStructByLevel[level] = SendableLoopStruct(
				typeName: names.claim(ReservedName.sendableLoopOverridesTypeName(ofTypeIdentifier: typeIdentifier)),
				parameterName: plainHomes.contains(level) ? names.claim(ReservedName.loopLevelConfigurationParameterName(ofTypeIdentifier: typeIdentifier)) : parameterName,
				fields: fields,
				entriesFromMock: entriesFromMock(ofLoopsAt: level, areSendable: true),
			)
		}
		// Each home level of plain members that hands them a struct, in declaration order, named after the `@Sendable` ones.
		for level in plainStructHomes.sorted() where plainHomes.contains(level) {
			let typeIdentifier = world.scope(of: level).instantiable.concreteInstantiable.asIdentifier
			var fields = [SendableLoopStruct.Field]()
			// The plain loops of this home, where it is not the mock root.
			var plainComponents = Set<[DeclarationID]>()
			for (member, home) in levels.homeLevelByMember where home == level && level != world.rootDeclaration && world.property(of: member)?.propertyType.isSendable != true {
				if let component = levels.componentByMember[member] {
					plainComponents.insert(component)
				}
			}
			for member in world.edges(from: level) where levels.homeLevelByMember[member] == level && world.property(of: member)?.propertyType.isSendable != true && !mockConfigurationLeavesOut(member, builtBy: level, in: world) {
				if let property = world.property(of: member), let type = mockLoopOverridesType(of: member, in: world) {
					var field = SendableLoopStruct.Field(member: member, label: levelFieldLabel(of: member, property: property, in: world, levels: levels), type: type)
					// A closure override is optional already, and `nil` where left out.
					let loopLevels = (levels.componentByMember[member] ?? []).reduce(into: Set<DeclarationID>()) { $0.formUnion(levels.loopLevelsByMember[$1] ?? []) }
					field.isNilWhereLeftOut = isConfigured(member, in: world) && loopLevels.contains { mockLoopLevel($0, leavesOutMemberLabeled: property.label, in: world) }
					// A home other than the mock root that is home to another plain loop too has no configuration of its own in scope
					// at a level of that loop, other than the root, that builds no member under this field's label, which hands the
					// field `nil` (`mockLoopPlainStructValue(_:placedBy:component:in:levels:)`).
					field.isNilAtLevelsOfOtherLoops = isConfigured(member, in: world) && plainComponents.contains { otherComponent in
						!otherComponent.contains(member) && otherComponent.contains { otherMember in
							(levels.loopLevelsByMember[otherMember] ?? []).contains { otherLevel in
								otherLevel != world.rootDeclaration && !world.edges(from: otherLevel).contains { world.property(of: $0)?.label == property.label }
							}
						}
					}
					fields.append(field)
				}
			}
			var plainStruct = SendableLoopStruct(
				typeName: names.claim(ReservedName.sendableLoopOverridesTypeName(ofTypeIdentifier: typeIdentifier)),
				parameterName: levels.parameterNameByLevel[level] ?? ReservedName.loopLevelConfigurationParameterName(ofTypeIdentifier: typeIdentifier),
				fields: fields,
				entriesFromMock: entriesFromMock(ofLoopsAt: level, areSendable: false),
			)
			plainStruct.isSendable = false
			if !plainStruct.entriesFromMock.isEmpty, Set(fields.compactMap { levels.componentByMember[$0.member]?.first }).count > 1 {
				plainStruct.holdsOnlyItsLoop = true
				// Optional, so that a value of another loop leaves it out.
				for index in fields.indices where isConfigured(fields[index].member, in: world) {
					plainStruct.fields[index].isNilAtLevelsOfOtherLoops = true
				}
			}
			plainStruct.fieldIndexByMember = fields.enumerated().reduce(into: [:]) { $0[$1.element.member] = $1.offset }
			levels.plainStructByLevel[level] = plainStruct
		}
		return levels
	}

	/// The members of a loop, `component`, whose home level is `home`, that a public mock's root promotes and whose label
	/// another level of the loop builds too, which is the label's nearest declaration in the loop that level enters, with
	/// the name `mock()` takes each by, in the loop's order; none where no mate makes one of them again, since no function
	/// then chooses between the two.
	static func mockLoopMembersReadFromMock(component: some Collection<DeclarationID>, levelsByMember: [DeclarationID: Set<DeclarationID>], home: DeclarationID, in world: some NodeRecordMockLoopFacts) -> [(member: DeclarationID, parameterName: String)] {
		guard home == world.rootDeclaration, world.mockRootNames.publicMock != nil else { return [] }
		GenerationWork.record(component.count, by: .findingMockLoopMembersReadFromMock)
		// A member some other level of the loop builds, whether or not it is that member's level: a level whose place of a
		// member closes a cycle on it is no level of that member, and builds its label all the same. Asked of each member's
		// parents, so a level many loops share is read once for each member it builds, not once for each loop.
		let otherLevels = component.reduce(into: Set<DeclarationID>()) { $0.formUnion(levelsByMember[$1] ?? []) }.subtracting([home])
		let labelsBuiltAtOtherLevels = Set(component.filter { member in
			let parents = world.parents(of: member)
			GenerationWork.record(parents.count, by: .findingMockLoopMembersReadFromMock)
			return parents.contains { otherLevels.contains($0.parent) }
		}.compactMap { world.property(of: $0)?.label })
		let promoted = component.compactMap { member in
			world.property(of: member).flatMap { labelsBuiltAtOtherLevels.contains($0.label) ? promotedValueTriedFirst(for: $0, in: world) : nil }.map { (member: member, parameterName: $0.name) }
		}
		let promotedMembers = Set(promoted.map(\.member))
		let isMadeAgain = !promoted.isEmpty && component.contains { mate in
			let madeAgain = world.madeAgainByAnyVariant(from: mate)
			GenerationWork.record(madeAgain.count, by: .findingMockLoopMembersReadFromMock)
			return madeAgain.contains { $0 != mate && promotedMembers.contains($0) }
		}
		return isMadeAgain ? promoted : []
	}

	/// The variants of `members`, members of loops of builders, that the mock root calls or such a variant calls in turn. A
	/// mate made again adds none: a loop entered from the root makes again only what the root's body binds, by the variant
	/// the root calls.
	private static func mockLoopVariantsEnteredFromMock(members: Set<DeclarationID>, in world: some NodeRecordMockLoopFacts) -> Set<VariantID> {
		var entered = Set<VariantID>()
		var stack = Array(world.calls(of: world.rootVariant))
		while let next = stack.popLast() {
			GenerationWork.record(1, by: .findingMockLoopVariantsEnteredFromMock)
			guard members.contains(world.declaration(of: next)), entered.insert(next).inserted else { continue }
			stack.append(contentsOf: world.calls(of: next))
		}
		return entered
	}

	/// What `level` hands the members of its loops in the members of `loopStruct` that say whether a loop was entered from
	/// the mock root's body (`SendableLoopStruct.entriesFromMock`): `false` at a level that builds a label of the loop's
	/// itself, what `level`'s own function was handed where it is a member of the loop that builds none, and `true`
	/// elsewhere, as at the mock root, whose value is the one that serves where `level` is `nil`. A struct whose values hold
	/// only their loop's fields is handed the one member of the loop `component` is.
	private static func mockLoopEntryFromMockSegments(_ loopStruct: SendableLoopStruct, placedBy level: DeclarationID?, component: Set<DeclarationID>? = nil, isFirst: Bool, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts & NodeRecordLoopFacts, levels: MockLoopLevels) -> [ValueSegment] {
		let entries = if loopStruct.holdsOnlyItsLoop, let component {
			component.lazy.compactMap { levels.entryFromMockByMember[$0] }.first.map { [$0] } ?? []
		} else {
			loopStruct.entriesFromMock
		}
		guard !entries.isEmpty else { return [] }
		let levelBeneathRoot = level.flatMap { $0 == world.rootDeclaration ? nil : $0 }
		let handsOn = levelBeneathRoot.map { takesLevel(named: loopStruct.parameterName, $0, in: world, levels: levels) } ?? false
		return entries.enumerated().flatMap { index, entry -> [ValueSegment] in
			let value: ValueSegment = if let levelBeneathRoot, levels.parentsByEntryFromMock[entry]?.contains(levelBeneathRoot) == true {
				.text("false")
			} else if handsOn {
				.value(.member(entry, of: .passedArgument(loopStruct.parameterName)))
			} else {
				.text("true")
			}
			return [.text("\(isFirst && index == 0 ? "" : ", ")\(entry): "), value]
		}
	}

	/// Whether the plain members of a loop, `component`, whose home level is `home`, are handed a struct of their fields
	/// (`MockLoopLevels.plainStructByLevel`) rather than a value of the home level's type: where a level of another type
	/// than the home builds a member that takes its level, so that every level hands a value made of its own fields, and
	/// that value of the home's type would make again a configuration whose default the walk evaluates once
	/// (`declarationsConfiguredAgain(byValueOfHome:component:in:)`). Every other loop keeps the value of the home's type,
	/// but one whose functions must be told where the loop was entered (`mockLoopMembersReadFromMock(component:levelsByMember:home:in:)`).
	static func mockLoopHandsMembersStruct(component: Set<DeclarationID>, levelsByMember: [DeclarationID: Set<DeclarationID>], home: DeclarationID, in world: some NodeRecordMockLoopFacts) -> Bool {
		guard !component.contains(where: { world.property(of: $0)?.propertyType.isSendable == true }) else { return false }
		let homeType = mockLoopLevelType(of: home, in: world)
		let handsValueOfHomeType = component.contains { member in
			world.madeAgainByAnyVariant(from: member) != [member] && (levelsByMember[member] ?? []).contains { mockLoopLevelType(of: $0, in: world) != homeType }
		}
		return handsValueOfHomeType && configuresAgainDefaultEvaluatedOnce(declarationsConfiguredAgain(byValueOfHome: home, component: component, in: world), in: world)
	}

	/// Whether a configuration of one of `declarations` that these records make again takes a default-valued parameter
	/// whose default may make another value on another evaluation (`defaultValueIsTheSameOnEveryEvaluation(of:)`), where the
	/// walk evaluates it once (`mockConfigurationFieldEvaluatesItsDefaultOnEveryConstruction(_:of:in:)`).
	private static func configuresAgainDefaultEvaluatedOnce(_ declarations: Set<DeclarationID>, in world: some NodeRecordMockLoopFacts) -> Bool {
		declarations.contains { declaration in
			mockConfigurationFieldArguments(of: declaration, in: world).contains { !defaultValueIsTheSameOnEveryEvaluation(of: $0.argument) && !mockConfigurationFieldEvaluatesItsDefaultOnEveryConstruction($0.argument, of: declaration, in: world) }
		}
	}

	/// The passed argument under which the function of `member`, a member of a loop of builders in a mock root's world,
	/// takes the overrides of its loop's level, so that it can hand each member it makes again that member's field of them:
	/// the configuration its level's children read, or `mock()`'s own at the root, read where the level builds the member.
	/// `nil` where `member` makes again no member that takes overrides (`MockLoopLevels.takingLevel`), whose function then
	/// reads its override as the root's body does, and for `variant`, where given, a variant of a member two levels' loops
	/// make different members of again that makes no other member again: one a level builds beside no other member of its
	/// loop (`mockLoopLevelsByMember(ofComponent:in:)`). Every variant of any other member calls one function, which a
	/// cycle's closer of it calls too.
	static func mockLoopLevelArgument(of member: DeclarationID, variant: VariantID?, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts & NodeRecordLoopFacts, loopsOfBuilders: TypeFactsGraph?, levels: MockLoopLevels) -> PassedArgument? {
		guard levels.takingLevel.contains(member), !levels.membersTakingNoLevel.contains(member),
		      (callsOneFunctionAtEveryLevel(member, loopsOfBuilders: loopsOfBuilders, in: world) && levels.loopLevelsByMember[member]?.isEmpty == false) || variant.map({ variant in world.madeAgain(of: variant).contains { $0 != member } }) ?? true,
		      let home = levels.homeLevelByMember[member],
		      let parameterName = levels.parameterNameByLevel[home]
		else { return nil }
		// `@Sendable` members are handed the struct their level binds (`mockLoopSendableStructBindings(atLevel:in:levels:slots:fieldsReadOfOverrides:)`).
		if let sendableStruct = levels.sendableStructByLevel[home], world.property(of: member)?.propertyType.isSendable == true {
			return PassedArgument(parameterName: sendableStruct.parameterName, type: sendableStruct.type, value: .read(sendableStructLocal(named: sendableStruct.parameterName, typed: sendableStruct.type)), staysOutsideSendableFunctions: false)
		}
		// Only the levels that build the member as a member of its loop hand the level's overrides.
		let loopLevels = levels.loopLevelsByMember[member] ?? []
		let parents = world.parents(of: member).filter { loopLevels.contains($0.parent) }
		// A member whose every level is built inside a `@Sendable` function is handed that level's overrides there, the local
		// the function captures, as a node's own overrides are read.
		let readInSendableFunction = !parents.isEmpty && parents.allSatisfy { isBuiltInsideSendableFunction($0.parent, in: world) }
		// Plain members handed a struct of their fields are handed one made of the placing body's overrides at every level.
		if let plainStruct = levels.plainStructByLevel[home] {
			return PassedArgument(parameterName: parameterName, type: plainStruct.type, value: mockLoopLevelValue(ofHome: home, component: Set(levels.componentByMember[member] ?? []), placedBy: nil, in: world, levels: levels), staysOutsideSendableFunctions: !readInSendableFunction)
		}
		let type = mockLoopLevelType(of: home, in: world)
		// Each level's place of the member hands the overrides that level's body hands its children, which the body that
		// places the record resolves (`mockPlace(_:record:of:builtBy:in:slots:)`): `mock()`'s own, or, at a level on a cycle
		// of the mock, the configuration the level was entered with.
		let overrides = ValuePath.handedToChildrenByPlacingBody
		// One value serves every call of the member's function, and every level builds every member of the loop, so where
		// any level is of another type, the home level too hands the value made of its fields rather than its overrides.
		let value: ValuePath = if parents.allSatisfy({ mockLoopLevelType(of: $0.parent, in: world) == type }) {
			overrides
		} else {
			mockLoopLevelValue(ofHome: home, component: Set(levels.componentByMember[member] ?? []), placedBy: nil, in: world, levels: levels)
		}
		if levels.optionalHomes.contains(home) {
			return PassedArgument(parameterName: parameterName, type: .optional(type), value: .spliced([.text("\(ReservedName.mockEnteredPlacesParameterName).\(ReservedName.mockEnteredIsLeftOutMemberName) ? nil : "), .value(value)]), staysOutsideSendableFunctions: !readInSendableFunction)
		}
		return PassedArgument(parameterName: parameterName, type: type, value: value, staysOutsideSendableFunctions: !readInSendableFunction)
	}

	/// The value of the home level's type that a level of another type hands the members of a loop, `component`, whose home
	/// level is `home` (`mockLoopLevelArgument(of:variant:in:loopsOfBuilders:levels:)`): made of the fields for the loop's members of the
	/// overrides the placing body hands its children, in the home level's order, every other field taking its default, as
	/// the members' functions read only those. A level that leaves out a member the home holds, `level` where given, hands
	/// that field as the walk reads it beneath the edge (`mockLoopLeftOutFieldValue(of:level:in:levels:)`), or leaves it to its
	/// default, which makes the member again with no override. Spelled `.init(<label>: overrides.<label>, …)`.
	private static func mockLoopLevelValue(ofHome home: DeclarationID, component: Set<DeclarationID>, placedBy level: DeclarationID?, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts & NodeRecordLoopFacts, levels: MockLoopLevels) -> ValuePath {
		// A loop of plain members handed a struct of their fields is handed that struct instead.
		if let plainStruct = levels.plainStructByLevel[home] {
			return mockLoopPlainStructValue(plainStruct, placedBy: level, component: component, in: world, levels: levels)
		}
		var segments: [ValueSegment] = [.text(".init(")]
		var index = 0
		for field in world.edges(from: home) where component.contains(field) && mockLoopOverridesType(of: field, in: world) != nil && !mockConfigurationLeavesOut(field, builtBy: home, in: world) {
			guard let property = world.property(of: field) else { continue }
			let isLeftOut = level.map { mockConfigurationLeavesOut(field, builtBy: $0, in: world) } ?? false
			let leftOutValue = if isLeftOut, let level {
				mockLoopLeftOutFieldValue(of: field, level: level, in: world, levels: levels)
			} else {
				nil as ValueSegment?
			}
			guard !isLeftOut || leftOutValue != nil else { continue }
			segments.append(.text("\(index == 0 ? "" : ", ")\(property.label.spelledAsArgumentLabel): "))
			// A member only the mock root builds is read of `mock()`'s own overrides at every level, which a level that
			// receives it has no field of (`mockLoopMemberIsBuiltOnlyByRoot(_:component:in:)`), and so is a member read only
			// by mates the root alone builds (`mockLoopMemberIsReadOnlyByMatesTheRootBuilds(_:component:in:)`).
			let rootField: ValueSegment? = mockLoopMemberIsBuiltOnlyByRoot(field, component: component, in: world)
				|| (mockLoopLevelsPlacing(component, placedBy: level, levels: levels).contains { !mockLoopLevel($0, buildsMemberLabeled: property.label, in: world) } && mockLoopMemberIsReadOfRootOverrides(field, component: component, in: world))
				|| mockLoopMemberIsReadOnlyByMatesTheRootBuilds(field, component: component, in: world)
				? .text("\(ReservedName.mockOverridesParameterName).\((world.rootLevelNames.nameApart(of: property) ?? property.label).spelledAsMemberDeclarationName)")
				: nil
			segments.append(leftOutValue ?? rootField ?? .value(.member(property.label.spelledAsMemberDeclarationName, of: .handedToChildrenByPlacingBody)))
			index += 1
		}
		segments.append(.text(")"))
		return .spliced(segments)
	}

	/// The value of the field for `member`, a member of a loop of builders, that `level`, which leaves the member out, hands
	/// its loop's members: the field of `mock()`'s own overrides where `MockLoopLevels.levelsHandingRootFieldByMember`
	/// names `level`. Each member `level` builds then makes the member again at a place entered above, never from this
	/// field, so it hands one `mock()` already made rather than a configuration made again. The configuration `level`'s body
	/// reads where `level` is of the member's own type (`mockLoopLevelIsOfTypeOf(_:level:in:)`). `nil` elsewhere: the field takes
	/// its default, which makes the member again with no override, as the walk does beneath `level`'s own edge.
	private static func mockLoopLeftOutFieldValue(of member: DeclarationID, level: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts & NodeRecordLoopFacts, levels: MockLoopLevels) -> ValueSegment? {
		if levels.levelsHandingRootFieldByMember[member]?.contains(level) == true, let property = world.property(of: member) {
			.text("\(ReservedName.mockOverridesParameterName).\((world.rootLevelNames.nameApart(of: property) ?? property.label).spelledAsMemberDeclarationName)")
		} else if mockLoopLevelIsOfTypeOf(member, level: level, in: world) {
			.value(.handedToChildrenByPlacingBody)
		} else {
			nil
		}
	}

	/// Whether `level`, which leaves `member` out of its configuration, builds the member's own type, as a member that builds
	/// itself again or an erased builder of the member's type does. The walk makes the member beneath such a level from the
	/// level's own configuration, the nearest of its type.
	private static func mockLoopLevelIsOfTypeOf(_ member: DeclarationID, level: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> Bool {
		world.scope(of: level).instantiable.concreteInstantiable == world.scope(of: member).instantiable.concreteInstantiable
	}

	/// Whether `level`, which leaves `member` out of its configuration, is of the type of every child `member` builds but
	/// the members of its loop under its own label. The member made beneath such a level is made with no configuration, its
	/// defaults evaluated on each construction, as the walk makes it beneath the edge left out; and each child it builds
	/// finds `level`'s own place the nearest of its type entered above, and reads `level`'s configuration, the one the
	/// walk's closes on, evaluated once by `mock()`. So the empty configurations made for the member and for its children
	/// beneath the edge are never read, and no default is evaluated again. A member with a child of another type would
	/// make that child's configuration again, so its loop keeps the walk. Linear in the member's children.
	private static func mockLoopLevelIsOfTypeOfEveryChild(of member: DeclarationID, level: DeclarationID, component: Set<DeclarationID>, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts & NodeRecordLoopFacts) -> Bool {
		let label = world.property(of: member)?.label
		return world.edges(from: member).allSatisfy { child in
			(component.contains(child) && world.property(of: child)?.label == label) || mockLoopLevelIsOfTypeOf(child, level: level, in: world)
		}
	}

	/// The declarations of the mock root's world one walk from the root reaches without entering a place of the loop
	/// member `member` is a place of, one of `component` under its label. A level of the loop it does not reach is built
	/// beneath a place of the member on every path, so every member made again beneath it finds that place entered above,
	/// as the walk's closes on the function that place's level declares; one it reaches makes the member again with no
	/// place of it above, as the walk makes it beneath the level's own edge. One walk per member each time it is asked, linear in the world
	/// (`GenerationWork.Step.findingMockLoopLevelsBeneathEveryPlace`).
	private static func mockLoopDeclarationsReached(avoidingPlacesOf member: DeclarationID, component: Set<DeclarationID>, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts & NodeRecordLoopFacts) -> Set<DeclarationID> {
		let label = world.property(of: member)?.label
		var reached: Set<DeclarationID> = [world.rootDeclaration]
		var unvisited = [world.rootDeclaration]
		while let declaration = unvisited.popLast() {
			for child in world.edges(from: declaration) where !reached.contains(child) && !(component.contains(child) && world.property(of: child)?.label == label) {
				reached.insert(child)
				unvisited.append(child)
			}
		}
		GenerationWork.record(reached.count, by: .findingMockLoopLevelsBeneathEveryPlace)
		return reached
	}

	/// The struct of a loop of plain members' fields (`MockLoopLevels.plainStructByLevel`) that the body placing a member
	/// at `level` hands its function, made of the overrides that body hands its children: `<Struct>(<label>: overrides.<field>, …)`,
	/// a field `level` leaves out taking the value the walk reads beneath the edge (`mockLoopLeftOutFieldValue(of:level:in:levels:)`),
	/// or its override's default, `.init()` or `nil`, which makes the member again with no override. `level` is `nil` where
	/// the value serves every level, none of which leaves a field out. Of the loop `component` alone where the struct's values
	/// hold only their loop's fields (`SendableLoopStruct.holdsOnlyItsLoop`).
	private static func mockLoopPlainStructValue(_ plainStruct: SendableLoopStruct, placedBy level: DeclarationID?, component: Set<DeclarationID>? = nil, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts & NodeRecordLoopFacts, levels: MockLoopLevels) -> ValuePath {
		var segments: [ValueSegment] = [.text("\(plainStruct.typeName)(")]
		let fields = if plainStruct.holdsOnlyItsLoop, let component {
			component.compactMap { plainStruct.fieldIndexByMember[$0] }.sorted().map { plainStruct.fields[$0] }
		} else {
			plainStruct.fields
		}
		for (index, field) in fields.enumerated() {
			segments.append(.text("\(index == 0 ? "" : ", ")\(field.label.spelledAsArgumentLabel): "))
			let label = world.property(of: field.member)?.label ?? field.label
			if let level, levels.plainStructFieldsLackedByLevel[level]?.contains(label) == true {
				// A field `level`'s configuration has none of is `nil` (`MockLoopLevels.plainStructFieldsLackedByLevel`).
				segments.append(.text("nil"))
			} else if let level, let component, !component.contains(field.member), level != world.rootDeclaration, !world.edges(from: level).contains(where: { world.property(of: $0)?.label == label }) {
				// A field of another loop the home is home to, which `level` builds no member of, is never read beneath `level`.
				// The struct `level` makes here is handed only to the functions of this loop's members (`mockLoopLevelArgument(of:variant:in:loopsOfBuilders:levels:)`),
				// and to the declarations that carry it to a call closing a cycle on one of them (`mockLoopLevelCarriers(entries:in:levels:slots:)`).
				// A field is read only where a member of its own loop is placed from the struct: by that member's function, to make
				// a mate again or to read its own overrides, or by a closer of that member. This loop's members make again only
				// members of this loop (`component` is closed under `madeAgainByAnyVariant`, `mockLoopComponent(of:in:)`), so no
				// function called with this struct is the other loop's; a member of the other loop that something beneath builds
				// fresh is placed by its own level from that level's overrides (`mockLoopLevelValue(ofHome:component:placedBy:in:levels:)`'s
				// `handedToChildrenByPlacingBody`), one that something beneath receives reads the declaration above it, a fill's
				// tree reads no override (`insideFillClaim(of:in:filledCalls:)`), and a promoted child is the root's; and `level`
				// builds no child under the field's label itself.
				// Two sites hand a member of a loop a struct by the home's parameter name rather than by its own level's: a body
				// that is no level of the member's loop places it with the struct it carries (`mockLoopPlaceLevelValue(of:placedBy:carriedLevel:in:levels:)`),
				// and a call closing a cycle on it hands what its body was handed (`mockCloserLevelArgument(closingOn:variant:from:in:levels:slots:)`).
				// Both hand on a struct of this home that a level of the member's own loop made, or the struct handed to the
				// function of a member above the body (`mockLoopLevelCarriers(entries:in:levels:slots:)` climbs only to such members).
				// A struct this `level` makes reaches a member of the field's loop there only if a place of that member encloses
				// `level` and a member beneath `level` closes a cycle on it, making that member again; the layout refuses that
				// shape (`notLaidOut`: a level of the field's loop that builds a level of this loop, whose member builds the
				// field's member again). A change that lays that shape out carries the home's configuration to `level` instead,
				// as the nearest configured ancestor (`MockLowering.AncestorOverridePath`).
				// So the field holds what 2.4.5 holds without making it again: `mock()`'s own configuration at the mock root, and
				// `nil` at any other home, whose configuration is in scope only in its own builder function
				// (`SendableLoopStruct.Field.isNilAtLevelsOfOtherLoops`, set wherever such a `level` exists, so a configured
				// field of another home is optional below). A member with no configuration takes `nil` everywhere. That `nil` is a deliberate difference from 2.4.5, which
				// hands the home's existing configuration; the values are the same, since nothing reads the field. `.init()` would
				// make the configuration again on every call, evaluating each of its defaults where 2.4.5 evaluates them once.
				if field.type.isOptional || field.isOptional || !isConfigured(field.member, in: world) {
					segments.append(.text("nil"))
				} else {
					// Only the mock root's home reaches here: at any other home the configured field is optional (above). `level`
					// is not the root, and every node's function is declared in `mock()`'s body, so `safeDIOverrides` names
					// `mock()`'s own parameter unless `level`'s function declares one of that name, which a function handed the
					// places entered never does (`MockEnteredSlots`: every declaration on a cycle takes them, and a level of a
					// loop of builders other than the root is on one, or is refused as `builderLoop`).
					segments.append(.text("\(ReservedName.mockOverridesParameterName).\((world.property(of: field.member).flatMap { world.rootLevelNames.nameApart(of: $0) } ?? label).spelledAsMemberDeclarationName)"))
				}
			} else if let component, component.contains(field.member),
			          mockLoopLevelsPlacing(component, placedBy: level, levels: levels).contains(where: { !mockLoopLevel($0, buildsMemberLabeled: label, in: world) }),
			          mockLoopMemberIsReadOfRootOverrides(field.member, component: component, in: world),
			          let property = world.property(of: field.member)
			{
				// A level that builds no member under the field's label has no field of it, and every function that reads the
				// field reads `mock()`'s own override in 2.4.5 (`mockLoopMemberIsReadOfRootOverrides(_:component:in:)`).
				segments.append(.text("\(ReservedName.mockOverridesParameterName).\((world.rootLevelNames.nameApart(of: property) ?? property.label).spelledAsMemberDeclarationName)"))
			} else if let level, mockLoopLevel(level, leavesOutMemberLabeled: label, in: world) {
				// The field is optional where configured (`SendableLoopStruct.Field.isNilWhereLeftOut`), so no configuration is made here.
				segments.append(mockLoopLeftOutFieldValue(of: field.member, level: level, in: world, levels: levels) ?? .text("nil"))
			} else if let level, levels.plainStructLevelsMayBeEnteredLeftOut.contains(level) {
				// The field is `nil` where `level` was entered left out (`MockLoopLevels.plainStructLevelsMayBeEnteredLeftOut`).
				segments.append(.text("\(ReservedName.mockEnteredPlacesParameterName).\(ReservedName.mockEnteredIsLeftOutMemberName) ? nil : "))
				segments.append(.value(.member(label.spelledAsMemberDeclarationName, of: .handedToChildrenByPlacingBody)))
			} else {
				segments.append(.value(.member(label.spelledAsMemberDeclarationName, of: .handedToChildrenByPlacingBody)))
			}
		}
		segments += mockLoopEntryFromMockSegments(plainStruct, placedBy: level, component: component, isFirst: fields.isEmpty, in: world, levels: levels)
		segments.append(.text(")"))
		return .spliced(segments)
	}

	/// The levels whose bodies a value of a loop, `component`, is spliced into: `level` where given, else every level of the
	/// loop's members, which the value serves alike.
	private static func mockLoopLevelsPlacing(_ component: Set<DeclarationID>, placedBy level: DeclarationID?, levels: MockLoopLevels) -> Set<DeclarationID> {
		level.map { [$0] } ?? component.reduce(into: Set<DeclarationID>()) { $0.formUnion(levels.loopLevelsByMember[$1] ?? []) }
	}

	/// Whether `level` builds a member of a loop under `label`.
	private static func mockLoopLevel(_ level: DeclarationID, buildsMemberLabeled label: String, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> Bool {
		world.edges(from: level).contains { world.property(of: $0)?.label == label }
	}

	/// Whether `level` leaves out of its configuration the member of a loop it builds under `label`.
	private static func mockLoopLevel(_ level: DeclarationID, leavesOutMemberLabeled label: String, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> Bool {
		world.edges(from: level).contains { world.property(of: $0)?.label == label && mockConfigurationLeavesOut($0, builtBy: level, in: world) }
	}

	/// Whether `level` leaves out of its configuration a member of a loop, `component`, that the loop's home level, `home`,
	/// holds.
	private static func mockLoopLevel(_ level: DeclarationID, leavesOutMemberOf component: [DeclarationID], heldByHome home: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> Bool {
		component.contains { mockConfigurationLeavesOut($0, builtBy: level, in: world) && !mockConfigurationLeavesOut($0, builtBy: home, in: world) }
	}

	/// The value of the home level's type `level` hands the function of `member`, a member of a loop of builders in a mock
	/// root's world, where `level` leaves out a member of the loop its home level holds: that field is the one the walk
	/// reads beneath the edge, or its default (`mockLoopLeftOutFieldValue(of:level:in:levels:)`). `nil` where `level` hands the
	/// value the home does.
	static func mockLoopLevelValue(of member: DeclarationID, placedBy level: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts & NodeRecordLoopFacts, levels: MockLoopLevels) -> ValuePath? {
		guard let home = levels.homeLevelByMember[member],
		      let component = levels.componentByMember[member]
		else { return nil }
		// A level that lacks a field of its loop's struct hands the struct made of its own fields
		// (`MockLoopLevels.plainStructFieldsLackedByLevel`).
		if levels.plainStructFieldsLackedByLevel[level] != nil, let plainStruct = levels.plainStructByLevel[home] {
			return mockLoopPlainStructValue(plainStruct, placedBy: level, component: Set(component), in: world, levels: levels)
		}
		// So does a level other than the mock root where the struct says which level made it.
		if let value = mockLoopLevelValueSayingWhichMadeIt(of: member, placedBy: level, in: world, levels: levels) {
			return value
		}
		guard mockLoopLevel(level, leavesOutMemberOf: component, heldByHome: home, in: world) else { return nil }
		return mockLoopLevelValue(ofHome: home, component: Set(component), placedBy: level, in: world, levels: levels)
	}

	/// The struct `level`, a level other than the home, hands the function of `member`, a member of a loop of plain
	/// builders whose struct says whether a member made again is the wrapper `mock()` was passed
	/// (`SendableLoopStruct.entriesFromMock`); `nil` where the struct says nothing of the kind.
	static func mockLoopLevelValueSayingWhichMadeIt(of member: DeclarationID, placedBy level: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts & NodeRecordLoopFacts, levels: MockLoopLevels) -> ValuePath? {
		guard let home = levels.homeLevelByMember[member],
		      let component = levels.componentByMember[member],
		      level != home,
		      levels.plainStructByLevel[home]?.entriesFromMock.isEmpty == false,
		      levels.loopLevelsByMember[member]?.contains(level) == true
		else { return nil }
		return mockLoopLevelValue(ofHome: home, component: Set(component), placedBy: level, in: world, levels: levels)
	}

	/// The value of the home level's type a call that closes a cycle on `member`, a member of a loop of builders in a mock
	/// root's world, hands its function from the body of `level`, where `level` builds another member of the loop as a
	/// member of it: the overrides `level`'s body hands its children, as a place there hands them, or a value made of their
	/// fields where `level` is of another type than the home (`mockLoopLevelValue(ofHome:component:placedBy:in:levels:)`). `nil`
	/// where `level` is no level of the loop, whose call is in a member's function and hands the level that function took.
	static func mockLoopCloserLevelValue(of member: DeclarationID, closedFrom level: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts & NodeRecordLoopFacts, levels: MockLoopLevels) -> ValuePath? {
		guard let home = levels.homeLevelByMember[member],
		      let component = levels.componentByMember[member],
		      component.contains(where: { levels.loopLevelsByMember[$0]?.contains(level) == true })
		else { return nil }
		// A level of the home's type hands its own overrides, unless the members take a struct of their fields.
		return mockLoopLevelType(of: level, in: world) == mockLoopLevelType(of: home, in: world) && levels.plainStructByLevel[home] == nil
			? .handedToChildrenByPlacingBody
			: mockLoopLevelValue(ofHome: home, component: Set(component), placedBy: level, in: world, levels: levels)
	}

	/// The struct a call that closes a cycle on `member`, a `@Sendable` member of a loop of builders in a mock root's world,
	/// hands its function from the body of `level`, where `level` builds another member of the loop as a member of it and
	/// is of another type than the home: `<Struct>(<label>: overrides.<label>, …)` of the overrides `level`'s body hands
	/// its children, every field `level` leaves out taking its override's default, as the home level's `.init()` does for
	/// a plain loop (`mockLoopLevelValue(ofHome:component:placedBy:in:levels:)`), whose struct has no defaults. `nil` where the
	/// call hands what the plain loop's does: the struct the level binds, or the one its function took.
	private static func mockLoopSendableCloserLevelValue(of member: DeclarationID, closedFrom level: DeclarationID, sendableStruct: SendableLoopStruct, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts & NodeRecordLoopFacts, levels: MockLoopLevels) -> ValuePath? {
		guard let home = levels.homeLevelByMember[member],
		      let component = levels.componentByMember[member],
		      component.contains(where: { levels.loopLevelsByMember[$0]?.contains(level) == true }),
		      mockLoopLevelType(of: level, in: world) != mockLoopLevelType(of: home, in: world)
		else { return nil }
		var segments: [ValueSegment] = [.text("\(sendableStruct.typeName)(")]
		for (index, field) in sendableStruct.fields.enumerated() {
			segments.append(.text("\(index == 0 ? "" : ", ")\(field.label.spelledAsArgumentLabel): "))
			if mockConfigurationLeavesOut(field.member, builtBy: home, in: world) || mockConfigurationLeavesOut(field.member, builtBy: level, in: world) {
				segments.append(.text(isConfigured(field.member, in: world) ? ".init()" : "nil"))
			} else {
				segments.append(.value(.member(field.label.spelledAsMemberDeclarationName, of: .handedToChildrenByPlacingBody)))
			}
		}
		segments += mockLoopEntryFromMockSegments(sendableStruct, placedBy: level, isFirst: sendableStruct.fields.isEmpty, in: world, levels: levels)
		segments.append(.text(")"))
		return .spliced(segments)
	}

	/// The struct the place of `member`, a `@Sendable` member of a loop of builders in a mock root's world, hands the
	/// member's function where `level` builds it as a member of the loop and is of another type than the home, rather than
	/// the struct the function `level`'s place is built in took: the struct `level` binds of its `Sendable` locals
	/// (`mockLoopSendableStructBindings(atLevel:in:levels:slots:fieldsReadOfOverrides:)`), never one made again of `level`'s overrides, which are
	/// not `Sendable` and which the member's `@Sendable` builder captures. Where `level` leaves out a field of the struct,
	/// whose local it binds nowhere, the struct made of the overrides `level`'s body hands its children, each left-out field
	/// taking its default (`mockLoopSendableCloserLevelValue(of:closedFrom:sendableStruct:in:levels:)`). `nil` for every
	/// other place.
	static func mockLoopSendablePlaceLevelValue(of member: DeclarationID, placedBy level: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts & NodeRecordLoopFacts, levels: MockLoopLevels) -> ValuePath? {
		guard world.property(of: member)?.propertyType.isSendable == true,
		      levels.loopLevelsByMember[member]?.contains(level) == true,
		      let home = levels.homeLevelByMember[member],
		      let sendableStruct = levels.sendableStructByLevel[home],
		      mockLoopLevelType(of: level, in: world) != mockLoopLevelType(of: home, in: world)
		else { return nil }
		guard sendableStruct.fields.contains(where: { mockConfigurationLeavesOut($0.member, builtBy: level, in: world) }) else {
			return .read(sendableStructLocal(named: sendableStruct.parameterName, typed: sendableStruct.type))
		}
		return mockLoopSendableCloserLevelValue(of: member, closedFrom: level, sendableStruct: sendableStruct, in: world, levels: levels)
	}

	/// `record`, the record of `member`, a `@Sendable` member of a loop of builders in a mock root's world, handing `value`
	/// as the struct of its level (`mockLoopSendablePlaceLevelValue(of:placedBy:in:levels:)`).
	static func mockLoopRecord(_ record: PlaceRecord?, handingSendableLevelValue value: ValuePath, of member: DeclarationID, levels: MockLoopLevels) -> PlaceRecord? {
		guard case var .built(built) = record,
		      let parameterName = levels.homeLevelByMember[member].flatMap({ levels.sendableStructByLevel[$0]?.parameterName }),
		      let index = built.passedArguments.firstIndex(where: { $0.parameterName == parameterName })
		else { return record }
		let argument = built.passedArguments[index]
		built.passedArguments[index] = PassedArgument(parameterName: parameterName, type: argument.type, value: value, staysOutsideSendableFunctions: argument.staysOutsideSendableFunctions)
		return .built(built)
	}

	/// `record`, the record of `member`, a member of a loop of builders in a mock root's world, handing `value` as its level
	/// argument (`mockLoopLevelValue(of:placedBy:in:levels:)`). A `@Sendable` member is handed the struct its level binds
	/// instead, whose fields that level reads.
	static func mockLoopRecord(_ record: PlaceRecord?, handingLevelValue value: ValuePath, of member: DeclarationID, levels: MockLoopLevels) -> PlaceRecord? {
		guard case var .built(built) = record,
		      let parameterName = levels.homeLevelByMember[member].flatMap({ levels.parameterNameByLevel[$0] }),
		      let index = built.passedArguments.firstIndex(where: { $0.parameterName == parameterName })
		else { return record }
		let argument = built.passedArguments[index]
		guard case .spliced = argument.value else { return record }
		built.passedArguments[index] = PassedArgument(parameterName: parameterName, type: argument.type, value: value, staysOutsideSendableFunctions: argument.staysOutsideSendableFunctions)
		return .built(built)
	}

	/// The level argument a place of `member`, a member of a loop of builders in a mock root's world whose function takes
	/// its level's overrides, hands from the body of `level`, where a variant of the member placed there is told apart from
	/// the one placed at its level (`TypeFactsVariants`). A body that is no level of the loop is a function beneath a member's,
	/// which takes the level's overrides and hands them on, as its call that closes a cycle on the member does
	/// (`mockCloserLevelArgument(closingOn:variant:from:in:levels:slots:)`). A level of another type than the home whose
	/// place hands the overrides its body hands its children, as every level of the home's type does, hands a value made of
	/// its fields instead, as a call there that closes a cycle on the member does (`mockLoopCloserLevelValue(of:closedFrom:in:levels:)`).
	/// `nil` where the place's own value serves.
	static func mockLoopPlaceLevelValue(of member: DeclarationID, placedBy level: DeclarationID, carriedLevel: PassedArgument?, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts & NodeRecordLoopFacts, levels: MockLoopLevels) -> (value: ValuePath, replacesOnlyHandedOverrides: Bool)? {
		guard level != world.rootDeclaration,
		      let home = levels.homeLevelByMember[member],
		      let component = levels.componentByMember[member],
		      let parameterName = levels.parameterNameByLevel[home],
		      levels.sendableStructByLevel[home] == nil
		else { return nil }
		guard component.contains(where: { levels.loopLevelsByMember[$0]?.contains(level) == true }) else {
			// Only a body whose function takes the level's overrides hands them on (`mockLoopLevelCarriers(entries:in:levels:slots:)`),
			// as a member's own function does that takes them (`MockLoopLevels.takingLevel`), whose body places a mate the
			// level builds too: the configuration that body hands its children is of the member's own type.
			let takesLevelAsMember = levels.takingLevel.contains(level) && !levels.membersTakingNoLevel.contains(level) && levels.homeLevelByMember[level].flatMap { levels.parameterNameByLevel[$0] } == parameterName
			guard carriedLevel?.parameterName == parameterName || takesLevelAsMember else { return nil }
			return (.passedArgument(parameterName), false)
		}
		guard levels.plainStructByLevel[home] == nil,
		      mockLoopLevelType(of: level, in: world) != mockLoopLevelType(of: home, in: world),
		      let value = mockLoopCloserLevelValue(of: member, closedFrom: level, in: world, levels: levels)
		else { return nil }
		return (value, true)
	}

	/// `record`, the record of `member`, handing `value` as its level argument (`mockLoopPlaceLevelValue(of:placedBy:in:levels:)`):
	/// in place of any value, or only of the overrides the placing body hands its children.
	static func mockLoopRecord(_ record: PlaceRecord?, handingPlaceLevelValue value: ValuePath, replacingOnlyHandedOverrides: Bool, of member: DeclarationID, levels: MockLoopLevels) -> PlaceRecord? {
		guard case var .built(built) = record,
		      let parameterName = levels.homeLevelByMember[member].flatMap({ levels.parameterNameByLevel[$0] }),
		      let index = built.passedArguments.firstIndex(where: { $0.parameterName == parameterName && (!replacingOnlyHandedOverrides || $0.value == .handedToChildrenByPlacingBody) })
		else { return record }
		let argument = built.passedArguments[index]
		built.passedArguments[index] = PassedArgument(parameterName: parameterName, type: argument.type, value: value, staysOutsideSendableFunctions: argument.staysOutsideSendableFunctions)
		return .built(built)
	}

	/// The local a level binds the struct it hands a loop's `@Sendable` members to, named as their functions take it.
	private static func sendableStructLocal(named name: String, typed type: TypeDescription) -> PlaceRead {
		PlaceRead(argumentLabel: name, label: name, property: Property(label: name, typeDescription: type), source: .binding(label: name))
	}

	/// The binding of the local the body of `level`'s place reads the configuration it hands `member`'s function from,
	/// where `member` is a `@Sendable` member of a loop `level` builds it in and the body binds one
	/// (`mockEnteredConfigurationBinding(of:labeled:handedBy:in:slots:)`): the struct the level hands the loop's members is
	/// made of that local (`mockLoopSendableStructBindings(atLevel:in:levels:slots:fieldsReadOfOverrides:)`), so the level binds it with the loop's
	/// other locals, ahead of the struct and of every member's place. A member only the mock root builds, `variant` of which
	/// makes a mate again, is bound so too. `nil` for every other place.
	static func mockLoopEnteredConfigurationBinding(of member: DeclarationID, variant: VariantID, atLevel level: DeclarationID, record: PlaceRecord?, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts & NodeRecordLoopFacts, levels: MockLoopLevels, slots: MockEnteredSlots) -> BuiltPlaceRecord? {
		guard case let .built(built) = record, takesMockEnteredPlaces(member, in: slots) else { return nil }
		let isFieldOfLevelsStruct = world.property(of: member)?.propertyType.isSendable == true
			&& levels.loopLevelsByMember[member]?.contains(level) == true
			&& levels.homeLevelByMember[member].flatMap { levels.sendableStructByLevel[$0] } != nil
		// A member only the mock root builds takes no level (`mockLoopMemberTakesNothing(_:in:)`), and a mate that makes it
		// again hands it the configuration the root's body hands it (`loopRebindings`), read of this local inside the mate's
		// function, which the root's body declares ahead of it.
		let isRootMemberMadeAgainByMate = level == world.rootDeclaration
			&& world.madeAgain(of: variant).contains { $0 != member }
			&& mockLoopMemberTakesNothing(member, in: world)
		guard isFieldOfLevelsStruct || isRootMemberMadeAgainByMate else { return nil }
		return mockEnteredConfigurationBinding(of: member, labeled: built.property.label, handedBy: level, in: world, slots: slots)
	}

	/// Whether `record`, a call in a level's body, hands a function the struct of a loop of `@Sendable` members the level
	/// binds (`mockLoopSendableStructBindings(atLevel:in:levels:slots:fieldsReadOfOverrides:)`), as an argument or as a cycle parameter of the
	/// function's, which the level then binds ahead of the call.
	static func readsSendableStructLocal(_ record: PlaceRecord?, levels: MockLoopLevels) -> Bool {
		let names = Set(levels.sendableStructByLevel.values.map(\.parameterName))
		let (cycleArguments, passedArguments): ([PlaceRead], [PassedArgument]) = switch record {
		case let .closer(call): (call.cycleArguments, call.passedArguments)
		case let .built(built): (built.callCycleArguments, built.passedArguments)
		case .alias, .none: ([], [])
		}
		return cycleArguments.contains { names.contains($0.label) } || passedArguments.contains { argument in
			guard case let .read(read) = argument.value else { return false }
			return read.label == argument.parameterName && names.contains(argument.parameterName)
		}
	}

	/// The places `level` binds, after the locals of its loop members' overrides, the struct of each loop of `@Sendable`
	/// members it builds to (`MockLoopLevels.sendableStructByLevel`): `<Struct>(<label>: <the member's local>, …)`, read once
	/// and handed to every member's function, so that the level spells each member's override once.
	static func mockLoopSendableStructBindings(atLevel level: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts & NodeRecordLoopFacts, levels: MockLoopLevels, slots: MockEnteredSlots?, fieldsReadOfOverrides: Set<String> = []) -> [BuiltPlaceRecord] {
		var homes = Set<DeclarationID>()
		var structs = [SendableLoopStruct]()
		// A level that builds a member beside no other member of its loop builds a variant that takes no level's overrides.
		for member in world.edges(from: level) where world.property(of: member)?.propertyType.isSendable == true && levels.loopLevelsByMember[member]?.contains(level) == true {
			if let home = levels.homeLevelByMember[member], let sendableStruct = levels.sendableStructByLevel[home], homes.insert(home).inserted {
				structs.append(sendableStruct)
			}
		}
		return structs.map { sendableStruct in
			var segments: [ValueSegment] = [.text("\(sendableStruct.typeName)(")]
			for (index, field) in sendableStruct.fields.enumerated() {
				segments.append(.text("\(index == 0 ? "" : ", ")\(field.label.spelledAsArgumentLabel): "))
				// A member whose function takes the places entered reads its configuration from the local the level binds it to
				// (`mockLoopEnteredConfigurationBinding(of:variant:atLevel:record:in:levels:slots:)`), named as a configured node's.
				let member = world.edges(from: level).first { world.property(of: $0)?.label == field.label } ?? field.member
				let enteredConfiguration = slots.flatMap { slots in
					takesMockEnteredPlaces(member, in: slots) ? mockEnteredConfigurationLocal(of: member, labeled: field.label, handedBy: level, in: world, slots: slots) : nil
				}
				// A field whose member's local the level binds nowhere before the struct reads the overrides the level hands
				// its children, which the caller resolves.
				if mockConfigurationLeavesOut(member, builtBy: level, in: world) {
					// A member the level leaves out, which the overrides it hands its children have no field for and whose local it
					// binds nowhere, takes what the walk hands its function beneath the level's edge, as a plain loop's struct does
					// (`mockLoopPlainStructValue(_:placedBy:component:in:levels:)`).
					segments.append(mockLoopLeftOutFieldValue(of: member, level: level, in: world, levels: levels) ?? .text(isConfigured(member, in: world) ? ".init()" : "nil"))
				} else if fieldsReadOfOverrides.contains(field.label) {
					segments.append(.value(.member(field.label.spelledAsMemberDeclarationName, of: .handedToChildrenByPlacingBody)))
				} else {
					segments.append(.value(.read(enteredConfiguration ?? mockOverridesLocal(of: field.member, labeled: field.label, typed: field.type, isConfigured: isConfigured(field.member, in: world), in: world))))
				}
			}
			segments += mockLoopEntryFromMockSegments(sendableStruct, placedBy: level, isFirst: sendableStruct.fields.isEmpty, in: world, levels: levels)
			segments.append(.text(")"))
			let local = sendableStructLocal(named: sendableStruct.parameterName, typed: sendableStruct.type)
			var binding = BuiltPlaceRecord(
				property: local.property,
				isErased: false,
				concreteType: sendableStruct.type,
				isExtension: false,
				target: .initializer(sendableStruct.type),
				arguments: [],
				forwardedProperties: [],
				cycleParameters: [],
				callCycleArguments: [],
				functionName: sendableStruct.parameterName,
				isSendable: false,
				typesDeclaredEscaping: [],
				lineEnd: "",
				hasFunction: false,
				children: [],
				node: PlanNode(),
			)
			binding.constructionValue = ConstructionValue(value: .spliced(segments), resultWrapper: nil)
			return binding
		}
	}

	/// The type of the overrides `level` hands the members of its loops of builders: `mock()`'s own at the root, else the
	/// level's configuration.
	private static func mockLoopLevelType(of level: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts & NodeRecordLoopFacts) -> TypeDescription {
		level == world.rootDeclaration ? .simple(name: ReservedName.mockOverridesTypeName) : mockConfigurationType(of: world.scope(of: level).instantiable, in: world)
	}

	/// What a rebinding of `member` inside another member's function hands `member`'s function, where the members take
	/// their level's overrides (`mockLoopLevelArgument(of:variant:in:loopsOfBuilders:levels:)`): `member`'s own overrides, its field of the level's,
	/// where its function takes them, then the level's, where its function takes that.
	/// A member whose function takes the places a mock's cycles entered is handed its overrides with the places its level
	/// held where it bound the member: the rebinding stands for the level's own wrapper, which 2.4.5's walk reads from
	/// inside `declaration`'s function by Swift's scope, so the places `declaration`'s callers entered below the level are
	/// none of the member's. Where the mock root alone binds the member (`mockLoopMemberIsBoundOnlyByMockRoot(_:in:levels:)`),
	/// those are none; otherwise, and for a member that may be left out, the places `declaration` holds are handed.
	/// - Parameter levelRead: What the rebinding reads the level as: by default the parameter `level` names, which the
	///   function that rebinds `member` takes; where another member's `_received` function makes `member` again, the value
	///   the level is handed where that rebinding is written.
	static func mockLoopRebindingArguments(of member: DeclarationID, level: PassedArgument, readingLevelAs levelRead: ValuePath? = nil, reboundIn declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts & NodeRecordLoopFacts, levels: MockLoopLevels, slots: MockEnteredSlots?) -> [PassedArgument] {
		var arguments = [PassedArgument]()
		let levelRead = levelRead ?? .passedArgument(level.parameterName)
		// A level's configuration is not `Sendable`; the struct a loop of `@Sendable` members is handed is.
		let staysOutsideSendableFunctions = level.staysOutsideSendableFunctions
		// The level's argument is of its home level's type, which has no field of a member the home's configuration leaves
		// out: every level then leaves it out (`mockLoopRefusesNothing(ofMember:in:)`), and the member is made again with no
		// override, as a call along such an edge hands it (`mockArgumentsHanded(to:labeled:by:in:slots:)`).
		let leavesOut = levels.homeLevelByMember[member].map { mockConfigurationLeavesOut(member, builtBy: $0, in: world) } ?? false
		if let slots, takesMockEnteredPlaces(member, in: slots), let property = world.property(of: member) {
			let form = mockEnteredPlacesDeclarationForm(handedTo: member, in: slots)
			// `declaration`'s function takes places of the member's form under the name `mock()` binds none entered to, so a
			// rebinding that hands none spells a value with none entered in its place.
			// A member left out, or entered left out, is made from the nearest place of its type entered on the caller's path, as
			// 2.4.5 makes it beneath the edge left out, so it keeps the places `declaration` holds.
			let mayBeLeftOut = leavesOut || slots.mayBeEnteredLeftOutByDeclaration[Int(member)] || slots.mayBeEnteredLeftOutByDeclaration[Int(declaration)]
			let handsDeclarationsPlaces = handsMockEnteredPlaces(from: declaration, to: member, in: slots) && (mayBeLeftOut || !mockLoopMemberIsBoundOnlyByMockRoot(member, in: world, levels: levels) || !mockLoopLabelIsBoundAboveOnlyByMockRoot(of: member, above: declaration, in: world))
			let handed: ValuePath = if handsDeclarationsPlaces {
				.passedArgument(ReservedName.mockEnteredPlacesParameterName)
			} else if handsMockEnteredPlaces(from: declaration, to: member, in: slots) {
				.spliced([.text("\(form.enteredTypeName)(\(ReservedName.mockEnteredConfigurationMemberName): (), top: nil)")])
			} else {
				.rootDeclaration(form.noneEnteredName)
			}
			// The level's field is its own overrides', never the empty configuration of a member a level made again with no
			// override, so the member it configures is not left out, even where `declaration` was entered left out: the walk's
			// copy of `declaration` nested in the level's function reaches the member's builder function that reads the level's
			// field. The places are handed on with the mark cleared.
			// A member of the root's loops is made again as 2.4.5 makes it, by the function the root declares, which reads none
			// of the places entered between the root and the function that rebinds it: a place entered there under a slot the
			// member's tree enters again would hand that tree its configuration. So the places are handed on from the
			// member's own place where the path entered it, and otherwise from none entered, as `mock()`'s own body hands
			// them. A world whose calls read their own field first, or look up the nearest of their type, reads the places
			// above (`MockEnteredSlots.readsFieldBeforeNearest`, `MockEnteredSlot.nearestOfTypeSlotName`), and so does a member
			// another body builds too: a receive beneath that body reads the one it builds, under its places.
			let slot = mockEnteredSlot(of: member, in: slots)
			let entersFromRoot = levels.homeLevelByMember[member] == world.rootDeclaration && declaration != world.rootDeclaration && handsMockEnteredPlaces(from: declaration, to: member, in: slots) && !slots.readsFieldBeforeNearest && slot != nil && slot?.nearestOfTypeSlotName == nil && world.parents(of: member).allSatisfy { $0.parent == world.rootDeclaration || $0.parent == member }
			// The member's own place is looked up among the places `declaration` holds, also where the rebinding would otherwise
			// hand none (`mockLoopMemberIsBoundOnlyByMockRoot(_:in:levels:)`).
			let declarationsPlaces: ValuePath = .passedArgument(ReservedName.mockEnteredPlacesParameterName)
			let held: ValuePath = if entersFromRoot {
				.spliced([
					.text("\(mockEnteredPlacesDeclarationForm(handedTo: member, in: slots).enteredTypeName)(\(ReservedName.mockEnteredConfigurationMemberName): (), top: "),
					.value(.member("top", of: declarationsPlaces)),
					.text("?.has(\(slots.slotIndexByDeclaration[Int(member)])) == true ? "),
					.value(.member("top", of: declarationsPlaces)),
					.text(" : nil)"),
				])
			} else if !leavesOut, slots.mayBeEnteredLeftOutByDeclaration[Int(declaration)], handsMockEnteredPlaces(from: declaration, to: member, in: slots) {
				.spliced([
					.text("\(mockEnteredPlacesDeclarationForm(handedTo: member, in: slots).enteredTypeName)(\(ReservedName.mockEnteredConfigurationMemberName): (), top: "),
					.value(.member("top", of: handed)),
					.text(")"),
				])
			} else {
				handed
			}
			let configurationType = mockConfigurationType(of: world.scope(of: member).instantiable, in: world)
			// A member only the mock root builds is handed the local the root's body reads its configuration into, where the
			// body binds one (`mockLoopEnteredConfigurationBinding(of:variant:atLevel:record:in:levels:slots:)`): a `@Sendable`
			// member's has no field of the level's struct (`mockLoopOverridesType(of:in:)`), and the function that rebinds it
			// captures the local, as the root's own place of the member hands it and as the walk reads it.
			let levelField: ValuePath = .member(levelFieldLabel(of: member, property: property, in: world, levels: levels), of: levelRead)
			let field: ValuePath = mockLoopMemberTakesNothing(member, in: world)
				? mockEnteredConfigurationLocal(of: member, labeled: levelFieldLabel(of: member, property: property, in: world, levels: levels), handedBy: world.rootDeclaration, in: world, slots: slots).map { .read($0) } ?? levelField
				: levelField
			// The level's overrides are optional where its home may be entered left out, but never the struct a loop of
			// `@Sendable` members is handed, which a level binds of its own locals.
			let levelIsOptional = if case .optional = level.type {
				true
			} else {
				false
			}
			let optionalHome = levelIsOptional && (levels.homeLevelByMember[member].map { levels.optionalHomes.contains($0) } ?? false)
			if !leavesOut, let home = levels.homeLevelByMember[member], optionalHome || levels.plainStructByLevel[home].flatMap({ plainStruct in plainStruct.fieldIndexByMember[member].map { plainStruct.fields[$0].isOptional } }) == true {
				// The struct's field is `nil` where the level that made it leaves the member out
				// (`SendableLoopStruct.Field.isNilWhereLeftOut`): the member is then entered left out, as a call along the edge left
				// out enters it (`mockArgumentsHanded(to:labeled:by:in:slots:)`), its empty configuration made only if read.
				let entered = mockEnteredPlacesArgument(to: member, handing: .spliced([.text(optionalHome ? "$0.\(levelFieldLabel(of: member, property: property, in: world, levels: levels).spelledAsMemberDeclarationName)" : "$0")]), ownFieldLeftOut: false, from: held, in: world, slots: slots)
				let enteredLeftOut = mockEnteredPlacesArgument(
					to: member,
					handing: .emptyInitialization(configurationType),
					ownFieldLeftOut: true,
					from: slots.mayBeEnteredLeftOutByDeclaration[Int(member)] ? .member(ReservedName.mockEnteredLeavingOutMemberName, of: held) : held,
					in: world,
					slots: slots,
				)
				arguments.append(PassedArgument(
					parameterName: entered.parameterName,
					type: entered.type,
					value: optionalHome
						? .spliced([.value(levelRead), .text(".map { "), .value(entered.value), .text(" } ?? "), .value(enteredLeftOut.value)])
						: .spliced([.value(field), .text(".map { "), .value(entered.value), .text(" } ?? "), .value(enteredLeftOut.value)]),
					staysOutsideSendableFunctions: entered.staysOutsideSendableFunctions,
				))
			} else {
				arguments.append(mockEnteredPlacesArgument(to: member, handing: leavesOut ? .emptyInitialization(configurationType) : field, ownFieldLeftOut: leavesOut, from: held, in: world, slots: slots))
			}
		} else if let property = world.property(of: member), let type = mockLoopOverridesType(of: member, in: world),
		          // A member that reads its field of the local a `@Sendable` function above it captures takes no overrides.
		          !readsOverridesCapturedBySendableFunction(member, in: world, slots: slots)
		{
			// A member read here takes no places entered, and its struct field is `nil` where left out
			// (`SendableLoopStruct.Field.isNilWhereLeftOut`) only beside a member that takes them (the branch above): no test
			// or fuzzer corpus graph draws a loop of plain members whose field is optional for a member taking none, so such a
			// field is read as it was before it could be optional. A field optional only because a level of another loop of a
			// home other than the mock root hands `nil` (`SendableLoopStruct.Field.isNilAtLevelsOfOtherLoops`) is read with
			// `?? .init()`, whose fallback never runs: nothing beneath that level reads the field
			// (`mockLoopPlainStructValue(_:placedBy:component:in:levels:)`). That `nil` is a deliberate difference from 2.4.5,
			// which hands the home's existing configuration there; the values are the same, since nothing reads it.
			let fieldValue: ValuePath = .member(levelFieldLabel(of: member, property: property, in: world, levels: levels), of: levelRead)
			let fieldIsNilOnlyAtLevelsOfOtherLoops = levels.homeLevelByMember[member].flatMap { levels.plainStructByLevel[$0] }.flatMap { plainStruct in plainStruct.fieldIndexByMember[member].map { plainStruct.fields[$0].isNilAtLevelsOfOtherLoops && !plainStruct.fields[$0].isNilWhereLeftOut } } == true
			let overrides: ValuePath = fieldIsNilOnlyAtLevelsOfOtherLoops ? .spliced([.value(fieldValue), .text(" ?? .init()")]) : fieldValue
			arguments.append(PassedArgument(
				parameterName: ReservedName.mockOverridesParameterName,
				type: type,
				value: overrides,
				staysOutsideSendableFunctions: staysOutsideSendableFunctions,
			))
			// After its overrides, a member is handed each field its construction passes to a `@Sendable` `@autoclosure`
			// (`handsSendableAutoclosureFieldsToItsFunction(_:in:)`), read of the level's field, as every other call of its
			// function hands it.
			arguments += sendableAutoclosureFieldArguments(of: member, readOf: fieldIsNilOnlyAtLevelsOfOtherLoops ? .spliced([.text("("), .value(overrides), .text(")")]) : overrides, hasConfiguration: slots?.hasConfigurationByDeclaration[Int(member)] ?? true, staysOutsideSendableFunctions: staysOutsideSendableFunctions, in: world).map(\.argument)
		}
		if levels.takingLevel.contains(member), !levels.membersTakingNoLevel.contains(member) {
			arguments.append(PassedArgument(parameterName: level.parameterName, type: level.type, value: levelRead, staysOutsideSendableFunctions: staysOutsideSendableFunctions))
		}
		return arguments
	}

	/// Whether `member`, a member of a loop of builders, is bound only where no place is entered: the mock root is its only
	/// level, builds it itself, and is of another type than the member. 2.4.5 reads such a member, wherever a mate's
	/// function makes it again, as the mock root's own wrapper. A member of the mock root's own type, or one the root
	/// leaves to another level, is reached through a level that may hold places, which the rebinding cannot name.
	static func mockLoopMemberIsBoundOnlyByMockRoot(_ member: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts & NodeRecordLoopFacts, levels: MockLoopLevels) -> Bool {
		levels.loopLevelsByMember[member] == [world.rootDeclaration]
			&& world.parents(of: member).contains { $0.parent == world.rootDeclaration }
			&& world.scope(of: member).instantiable.concreteInstantiable != world.scope(of: world.rootDeclaration).instantiable.concreteInstantiable
	}

	/// Whether no parent of `declaration` builds a member under `member`'s label but the mock root, `declaration` itself
	/// where it makes itself again, and `member`, whose own label is the member made again by the function the root's place
	/// calls: every place `declaration`'s function is called from then reads the label as the mock root's own wrapper, as
	/// 2.4.5's walk does by Swift's scope. Another parent that builds a member under the label, as a type that builds both
	/// mates of a loop, nests `declaration`'s function in its own in 2.4.5, whose rebinding reads that parent's wrapper,
	/// found through the places the parent entered. Linear in `declaration`'s parents' children.
	static func mockLoopLabelIsBoundAboveOnlyByMockRoot(of member: DeclarationID, above declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts & NodeRecordLoopFacts) -> Bool {
		guard let label = world.property(of: member)?.label else { return false }
		return world.parents(of: declaration).allSatisfy { parent in
			parent.parent == world.rootDeclaration || parent.parent == declaration || parent.parent == member || !world.edges(from: parent.parent).contains { world.property(of: $0)?.label == label }
		}
	}

	/// The field of `member`'s home level's overrides that holds its override: its label, but the name apart where its
	/// home level is the root's, which names it apart (`MockRootNames`) and whose overrides hold it under that name.
	static func levelFieldLabel(of member: DeclarationID, property: Property, in world: some NodeRecordVariantFacts, levels: MockLoopLevels) -> String {
		guard levels.homeLevelByMember[member] == world.rootDeclaration, world.edges(from: world.rootDeclaration).contains(member) else { return property.label }
		return world.rootLevelNames.nameApart(of: property) ?? property.label
	}

	/// The type of the overrides the function of `member`, a member of a loop of builders in a mock root's world, takes:
	/// its configuration, or its override closure where it reads no configuration, `@Sendable` for a `@Sendable` member, as
	/// the local its level reads it into is typed (`mockOverrideType(of:usesHandWrittenMock:isConfigured:isSendable:instantiable:)`).
	/// `nil` where its function is handed nothing (`mockLoopMemberTakesNothing(_:in:)`).
	private static func mockLoopOverridesType(of member: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts & NodeRecordLoopFacts) -> TypeDescription? {
		guard !mockLoopMemberTakesNothing(member, in: world), let property = world.property(of: member) else { return nil }
		return isConfigured(member, in: world)
			? mockConfigurationType(of: world.scope(of: member).instantiable, in: world)
			: mockOverrideClosureType(of: member, builtAs: property, in: world)
	}

	/// The type of the closure that overrides `declaration`, a node of a mock root's world built as `property` that reads no
	/// configuration, as the local its parent reads it into is typed (`mockOverrideType(of:usesHandWrittenMock:isConfigured:isSendable:instantiable:)`).
	static func mockOverrideClosureType(of declaration: DeclarationID, builtAs property: Property, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts) -> TypeDescription {
		let instantiable = world.scope(of: declaration).instantiable
		let usesHandWrittenMock = world.construction(of: declaration) == .handWrittenMock && instantiable.mockInitializer != nil
		return .unknown(text: "(\(property.propertyType.isSendable ? "@Sendable " : "")\(MockLowering.BuilderParameters(of: instantiable, usesMockInitializer: usesHandWrittenMock).closureType(returning: property.typeDescription.asInstantiatedTypeSpelledAsDeclared.asSource)))?")
	}

	/// Whether `declaration` is a member of a loop of builders in a mock root's world: its function makes another member
	/// again, or a sibling's function makes it again.
	static func isMockLoopMember(_ declaration: DeclarationID, in world: some NodeRecordMockLoopFacts) -> Bool {
		// A world with no loop makes nothing again, so no node is a member; asking each parent's children of every node
		// would walk the root's children once per node.
		guard world.isMockWorld, world.loopsOfBuilders != nil else { return false }
		guard world.madeAgainByAnyVariant(from: declaration).isEmpty else { return true }
		GenerationWork.record(1, by: .findingMockLoopMembers)
		return world.parents(of: declaration).contains { parent in
			world.edges(from: parent.parent).contains { world.madeAgainByAnyVariant(from: $0).contains(declaration) }
		}
	}

	/// The places `variant`'s builder function begins with, before every child: a wrapper made again of each member of its
	/// loop it rebinds, in the order it rebinds them, each a call of that member's builder function
	/// (`ClosingPlaceRecord.rebindsLoopMember`), declaring the rename it rebinds where it rebinds one of the member (`ClosingPlaceRecord.rebindsRenameAs`), but for a member whose label a parameter of the function names (its
	/// forwarded properties and `cycleParameters`), which is the nearest declaration there. Its own property, where the
	/// function takes `cycleParameters`, is wrapped again with them, around the function named `functionName`. The members
	/// are the variant's (`madeAgain(of:)`): a node two parents build can make one set again under one and another, or
	/// none, under the other, and each parent's body calls its own variant (oracle B, check 32 of the per-type facts'
	/// checks).
	/// - Parameter ownFunctionArguments: What a call of the variant's own function hands it, which a member that makes only
	///   itself again hands its rebinding of itself, under the names its function takes them by.
	/// - Parameter labelsTakenAsParameters: The labels a variant of the per-type plan takes as parameters, which its
	///   `_received` function makes again (`NodeRecords.receivedFunctionRebindings(of:named:in:)`).
	static func loopRebindings(
		of variant: VariantID,
		functionName: String?,
		cycleParameters: [Property],
		labelsTakenAsParameters: Set<String> = [],
		rebindingCalls: [DeclarationID: ClosingPlaceRecord] = [:],
		rebindingCallsTakingNoLevel: Set<DeclarationID> = [],
		in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts & NodeRecordLoopFacts,
		mockLoopLevels: MockLoopLevels,
		ownFunctionArguments: [PassedArgument],
		enteredSlots: MockEnteredSlots?,
		namesApartSeen: [String: [TypeDescription: String]] = [:],
	) -> [GeneratedCode] {
		let declaration = world.declaration(of: variant)
		// In a mock, each rebinding hands the member's function what the member's level hands it.
		let level = mockLoopLevelArgument(of: declaration, variant: variant, in: world, loopsOfBuilders: world.loopsOfBuilders, levels: mockLoopLevels)
		let hiddenLabels = Set(world.scope(of: declaration).instantiable.dependencies.filter { $0.source == .forwarded }.map(\.property.label) + cycleParameters.map(\.label)).union(labelsTakenAsParameters)
		return zip(world.madeAgain(of: variant), world.madeAgainProperties(of: variant)).compactMap { member, rebound in
			guard let declaredProperty = world.property(of: member), !hiddenLabels.contains(rebound.label) else { return nil }
			// A mock promotes a member received optionally and binds it non-optional, as its rebinding does.
			let unwrappedProperty = world.isMockWorld ? declaredProperty.asUnwrappedProperty : declaredProperty
			let rebindsOwnFunction = member == declaration && !cycleParameters.isEmpty
			// A member wrapped through a `_received` function is a loop of one (`NodeRecords.swift`'s refusals), so only its
			// own function is called by another name.
			// A child of the mock root's level that the mock names apart is built in a function named after that name
			// (`mockConstructionRecord`).
			let nameApart = world.isMockWorld && world.edges(from: world.rootDeclaration).contains(member) && !bindsUnderLabelBesideNameApart(member, in: world) ? world.rootLevelNames.nameApart(of: declaredProperty) : nil
			let property = nameApart.map { Property(label: $0, typeDescription: unwrappedProperty.typeDescription) } ?? unwrappedProperty
			let closedOnFunctionName = (rebindsOwnFunction ? functionName : nil) ?? ScopeGenerator.functionName(toBuildPropertyNamed: property.label)
			var closer = rebindingCalls[member] ?? rebindingRecord(
				of: member,
				property: property,
				closedOnFunctionName: closedOnFunctionName,
				cycleArguments: rebindsOwnFunction ? cycleParameters.map { PlaceRead(argumentLabel: $0.label, label: $0.label, property: $0, source: .binding(label: $0.label)) } : [],
				in: world,
			)
			// A member named apart binds its name apart, which a receive of its label bound again reads (`MockReceiveBoundAgain`).
			// A rename the function sees under a name apart, as one the mock root names apart from a sibling of its label,
			// is rebound under that name, which the receives and renames in the function read, as the walk rebinds it.
			closer.rebindsRenameAs = rebound.label == property.label || nameApart != nil ? nil : namesApartSeen[rebound.label]?[rebound.typeDescription].map { Property(label: $0, typeDescription: rebound.typeDescription) } ?? rebound
			// A member a public mock's root promotes reads first the wrapper `mock()` takes, wherever it is made again, as the
			// root's own binding of it does (`BuiltPlaceRecord.wrapperValueTriedFirst`). Where another level of the loop builds the
			// member's label too, only a loop entered from the root's body does (`SendableLoopStruct.entriesFromMock`), and the
			// member's own function never does: `mock()` calls it only where it was passed no such wrapper.
			// Nor does a variant that only other levels enter, where the member made again is the level's own.
			let entryFromMock = mockLoopLevels.entryFromMockByMember[member]
			let readsFromMock = (member != declaration || world.isBuiltByRootAlone(member)) && (entryFromMock == nil || mockLoopLevels.variantsEnteredFromMock.contains(variant))
			if readsFromMock, var value = promotedValueTriedFirst(for: declaredProperty, in: world), world.edges(from: world.rootDeclaration).contains(member) {
				if let level, let entryFromMock {
					value.condition = ValueTriedFirst.Condition(parameterName: level.parameterName, memberName: entryFromMock)
				}
				closer.wrapperValueTriedFirst = value
			}
			if let level {
				// A call of a `_received` function hands it, after these, what it hands its rebinding of the variant
				// (`rebindingCalls(of:)`).
				var handed = mockCallArguments(to: member, labeled: property.label, from: .loopRebinding(reboundIn: declaration, level: level, levels: mockLoopLevels, slots: enteredSlots), bodyValues: closer.cycleArguments, in: world).passed
				// A `_received` function whose call takes no level's overrides is handed none (`rebindingCallsTakingNoLevel`).
				if rebindingCalls[member] != nil, rebindingCallsTakingNoLevel.contains(member) {
					handed.removeAll { $0.parameterName == level.parameterName }
				}
				closer.passedArguments = handed + closer.passedArguments
			} else if member == declaration {
				// A member that makes only itself again hands the rebinding what its own function was handed, under the names
				// the function takes it by, which the walk's copy of the function reads at whichever level built it. A
				// function that captures its overrides takes nothing.
				closer.passedArguments = mockCallArguments(to: member, labeled: property.label, from: .ownFunction(handed: ownFunctionArguments), bodyValues: closer.cycleArguments, in: world).passed
			} else if let enteredSlots, takesMockEnteredPlaces(member, in: enteredSlots), mockLoopMemberTakesNothing(member, in: world) {
				// A member only the mock root builds takes no level (`mockLoopMemberTakesNothing(_:in:)`), but a function that takes
				// the places a mock's cycles entered is handed them by every call: the rebinding hands what the root's body hands
				// it, entered beneath the places entered above the rebinding, as the walk makes the member again there.
				closer.passedArguments = mockCallArguments(to: member, labeled: property.label, from: .body(of: world.rootDeclaration, slots: enteredSlots), bodyValues: closer.cycleArguments, in: world).passed
			}
			return .indented(.place(PlacePlan(code: .empty, record: .closer(closer))), by: ScopeGenerator.standardIndent)
		}
	}

	/// The rebindings a `_received` function begins with: each member of `madeAgain`, rebound as its property, a call of
	/// the member's own `_received` function, named among `names` by its declaration.
	static func receivedFunctionRebindings(of madeAgain: [(member: DeclarationID, rebound: Property)], named names: [DeclarationID: String], in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts & NodeRecordLoopFacts) throws(NodeRecordRefusal) -> [ClosingPlaceRecord] {
		var rebindings = [ClosingPlaceRecord]()
		for (member, rebound) in madeAgain {
			guard let property = world.property(of: member) else { throw .cycleMemberBuiltTwoWays }
			// A mate the body wraps through no `_received` function of its own is made again by its own function.
			let name = names[member] ?? ScopeGenerator.functionName(toBuildPropertyNamed: property.label)
			var rebinding = rebindingRecord(of: member, property: property, closedOnFunctionName: name, cycleArguments: [], in: world)
			// A rename's rebinding is never given what the body's caller handed to try first (`wrapperValueTriedFirst`), as
			// a mate the body receives only if available is in `wrapMatesMadeAgainThroughReceivedFunctions`: a deliberate gap,
			// stated at both sites, since no graph of the loop mates draws or their sets receives a renamed mate only if available.
			rebinding.rebindsRenameAs = rebound.label == property.label ? nil : rebound
			rebindings.append(rebinding)
		}
		return rebindings
	}

	/// The record of a place that makes `member`'s wrapper, built as `property`, again around the function named
	/// `closedOnFunctionName`, passing it `cycleArguments`.
	static func rebindingRecord(of member: DeclarationID, property: Property, closedOnFunctionName: String, cycleArguments: [PlaceRead], in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts & NodeRecordLoopFacts) -> ClosingPlaceRecord {
		let instantiable = world.scope(of: member).instantiable
		return ClosingPlaceRecord(
			property: property,
			isErased: world.isErased(member),
			isExtension: instantiable.declarationType.isExtension,
			closedOnFunctionName: closedOnFunctionName,
			forwardedProperties: instantiable.dependencies.filter { $0.source == .forwarded }.map(\.property).sorted(),
			cycleArguments: cycleArguments,
			rebindsLoopMember: true,
		)
	}

	/// The statement that binds `property`, the wrapper of a loop member built by the function named `functionName`, through
	/// the member's `__safeDI_<label>_received` function, `name`, which the statement declares before its binding, after the
	/// member's place in its parent's body (`ScopeGenerator`'s loop rebindings): a function that returns a call of
	/// `functionName` passing its parameters `arguments`, what the body around it holds, after `rebindings`: the members of
	/// its loop it makes again whose labels its parameters take, each through its own `_received` function, which the
	/// arguments read in place of the body's.
	static func receivedFunctionPlace(
		of declaration: DeclarationID,
		property: Property,
		named name: String,
		callingFunctionNamed functionName: String,
		returnsPropertyType: Bool = false,
		arguments: [PlaceRead],
		passedArguments: [PassedArgument] = [],
		rebindings: [ClosingPlaceRecord],
		isSendable: Bool,
		typesDeclaredEscaping: Set<TypeDescription>,
		wrapperValueTriedFirst: ValueTriedFirst?,
		in world: some NodeRecordSources,
	) -> GeneratedCode {
		let instantiable = world.scope(of: declaration).instantiable
		var call = ClosingPlaceRecord(
			property: property,
			isErased: false,
			isExtension: instantiable.declarationType.isExtension,
			closedOnFunctionName: functionName,
			forwardedProperties: instantiable.dependencies.filter { $0.source == .forwarded }.map(\.property).sorted(),
			cycleArguments: arguments,
		)
		// A mock's member function takes what its place hands it (the places entered, a level's overrides), which the call
		// hands it too.
		call.passedArguments = passedArguments
		return receivedFunctionPlace(
			of: declaration,
			property: property,
			named: name,
			returning: call,
			rebindings: rebindings,
			isSendable: isSendable,
			typesDeclaredEscaping: typesDeclaredEscaping,
			returnsPropertyType: returnsPropertyType,
			wrapperValueTriedFirst: wrapperValueTriedFirst,
			in: world,
		)
	}

	/// The statement that binds `property` through the `_received` function `name`, which returns `call` after
	/// `rebindings`. The statement lists what the call reads but the labels the rebindings bind, which the function binds
	/// itself.
	static func receivedFunctionPlace(
		of declaration: DeclarationID,
		property: Property,
		named name: String,
		returning call: ClosingPlaceRecord,
		rebindings: [ClosingPlaceRecord],
		isSendable: Bool,
		typesDeclaredEscaping: Set<TypeDescription>,
		bindsNothing: Bool = false,
		returnsPropertyType: Bool = false,
		wrapperValueTriedFirst: ValueTriedFirst? = nil,
		in world: some NodeRecordSources,
	) -> GeneratedCode {
		// What a mock's call hands its function beside the forwarded values (the places entered, a level's overrides), the
		// function takes as parameters of its own and hands the call, and its binding hands it what the call would read
		// (`CallingFunction.bindingArguments`). The value `mock()` takes for the member is the binding's to read, never the
		// call's: two bodies whose bindings differ in nothing else declare one function.
		var call = call
		call.wrapperValueTriedFirst = nil
		var bindingArguments = call.passedArguments
		call.passedArguments = bindingArguments.map { argument in
			PassedArgument(parameterName: argument.parameterName, type: argument.type, value: .passedArgument(argument.parameterName), staysOutsideSendableFunctions: argument.staysOutsideSendableFunctions)
		}
		// So does what a mock's rebinding of a mate hands the mate's function, which the function takes named apart
		// (`receivedFunctionParameterName(of:rebinding:)`).
		// A rebinding of the member itself calls this function again, handing each parameter its rebinding takes named apart
		// on as it is (`NodeRecords.init`'s rebindings of a member that makes itself again).
		var rebindings = rebindings
		// An argument that reads one of this function's own parameters, as a mate's rebinding hands what the function holds of
		// a mate it makes again at its caller's place (`wrapMatesMadeAgainThroughReceivedFunctions`), is handed as it is.
		let ownParameterNames = Set(call.passedArguments.map(\.parameterName))
		func readsOwnParameter(_ argument: PassedArgument) -> Bool {
			if case let .passedArgument(name) = argument.value {
				ownParameterNames.contains(name)
			} else {
				false
			}
		}
		for index in rebindings.indices {
			let label = rebindings[index].property.label
			let namesApart = Set(rebindings[index].passedArguments.map { receivedFunctionParameterName(of: $0, rebinding: label) })
			bindingArguments += rebindings[index].passedArguments.filter { !namesApart.contains($0.parameterName) && !readsOwnParameter($0) }.map { argument in
				PassedArgument(parameterName: receivedFunctionParameterName(of: argument, rebinding: label), type: argument.type, value: argument.value, staysOutsideSendableFunctions: argument.staysOutsideSendableFunctions)
			}
			rebindings[index].passedArguments = rebindings[index].passedArguments.map { argument in
				guard !readsOwnParameter(argument) else { return argument }
				let parameterName = namesApart.contains(argument.parameterName) ? argument.parameterName : receivedFunctionParameterName(of: argument, rebinding: label)
				return PassedArgument(parameterName: argument.parameterName, type: argument.type, value: .passedArgument(parameterName), staysOutsideSendableFunctions: argument.staysOutsideSendableFunctions)
			}
		}
		// A rebinding of the member itself hands this function, too, what its rebindings of its mates take, as it was handed it.
		let mateParameters = rebindings.filter { $0.property.label != property.label }.flatMap { rebinding in
			rebinding.passedArguments.compactMap { argument -> PassedArgument? in
				guard case let .passedArgument(parameterName) = argument.value else { return nil }
				return PassedArgument(parameterName: parameterName, type: argument.type, value: .passedArgument(parameterName), staysOutsideSendableFunctions: argument.staysOutsideSendableFunctions)
			}
		}
		for index in rebindings.indices where rebindings[index].property.label == property.label && !rebindings[index].passedArguments.isEmpty {
			let passedNames = Set(rebindings[index].passedArguments.map(\.parameterName))
			// The call hands the parameters in the order the function declares them.
			let positions = Dictionary(bindingArguments.enumerated().map { ($1.parameterName, $0) }, uniquingKeysWith: { first, _ in first })
			rebindings[index].passedArguments = (rebindings[index].passedArguments + mateParameters.filter { !passedNames.contains($0.parameterName) }).sorted { positions[$0.parameterName, default: .max] < positions[$1.parameterName, default: .max] }
		}
		let reboundLabels = Set(rebindings.map(\.property.label))
		// The function makes the mates again before its returned call, which passes each such label what the function binds
		// rather than what the body held at the call, `nil` before a mate placed after it.
		call.cycleArguments = call.cycleArguments.map { argument in
			guard reboundLabels.contains(argument.label) else { return argument }
			return PlaceRead(argumentLabel: argument.argumentLabel, label: argument.label, property: argument.property, source: .binding(label: argument.label), staysOutsideSendableFunctions: argument.staysOutsideSendableFunctions)
		}
		// The engine spells the binding after the function (`AliasPlaceRecord.function`), so the text is empty.
		var record = AliasPlaceRecord(property: property, fulfillingProperty: nil, text: "", reads: call.cycleArguments.filter { !reboundLabels.contains($0.label) })
		record.declaredFunctionNames = [name]
		record.bindsNothing = bindsNothing
		record.function = CallingFunction(
			name: name,
			isSendable: isSendable,
			parameters: call.forwardedProperties,
			typesDeclaredEscaping: typesDeclaredEscaping,
			// A function that returns the property's type, as a mock's of an erased member does (`mockErasedDecoration(of:)`),
			// is returned as it is: its binding erases nothing.
			returnType: returnsPropertyType ? property.typeDescription.asInstantiatedTypeSpelledAsDeclared : world.scope(of: declaration).instantiable.concreteInstantiable,
			rebindings: rebindings,
			returnedCall: call,
			bindingIsErased: world.isErased(declaration) && !returnsPropertyType,
			bindingArguments: bindingArguments,
			wrapperValueTriedFirst: wrapperValueTriedFirst,
		)
		return .place(PlacePlan(code: .text(""), record: .alias(record)))
	}

	/// `place`, a `_received` function's statement (`receivedFunctionPlace(of:property:named:returning:rebindings:isSendable:typesDeclaredEscaping:in:)`),
	/// with `.handedToChildrenByPlacingBody` in what its binding hands the function resolved to `handed`, the overrides of
	/// the body that writes it: a level's overrides its member takes are that body's, as a place of the member there reads.
	static func receivedFunctionPlace(_ place: GeneratedCode, resolvingHandedToChildrenByPlacingBodyTo handed: ValuePath, isWrittenByRootBody: Bool) -> GeneratedCode {
		guard case let .place(plan) = place.node, case let .alias(unresolved) = plan.record, let function = unresolved.function else { return place }
		var record = unresolved
		var bindingArguments = function.bindingArguments.map { $0.resolvingHandedToChildrenByPlacingBody(readingMember: { (_: String) -> ValuePath? in nil }, otherwise: handed) }
		// A function that takes what its binding hands it is declared where every other function is
		// (`CallingFunction.isDeclaredWhereEveryFunctionIs`), beside the root's statements, which it captures. Written by a
		// level's body below the root, it is out of reach of that body, so it takes each value of the body its returned
		// call and rebindings read as a parameter of its own, under the value's label, which its binding hands it: what
		// 2.4.5's function nested in that body captures.
		var rebindings = function.rebindings
		if !isWrittenByRootBody, !bindingArguments.isEmpty {
			let reboundLabels = Set(function.rebindings.map(\.property.label))
			var takenLabels = Set(function.parameters.map(\.label)).union(bindingArguments.map(\.parameterName))
			var takenValues = [PassedArgument]()
			for read in function.rebindings.flatMap(\.cycleArguments) + function.returnedCall.cycleArguments {
				guard case let .binding(label) = read.source, !reboundLabels.contains(label), takenLabels.insert(label).inserted else { continue }
				takenValues.append(PassedArgument(parameterName: label, type: read.property.typeDescription, value: .read(read), staysOutsideSendableFunctions: read.staysOutsideSendableFunctions))
			}
			bindingArguments += takenValues
			// A rebinding of the member itself calls the function again, which takes those values too: it hands each the
			// function's own, as every lap closes on the same call.
			for index in rebindings.indices where rebindings[index].closedOnFunctionName == function.name {
				rebindings[index].passedArguments += takenValues.map { value in
					PassedArgument(parameterName: value.parameterName, type: value.type, value: .passedArgument(value.parameterName), staysOutsideSendableFunctions: value.staysOutsideSendableFunctions)
				}
			}
		}
		record.function = CallingFunction(
			name: function.name,
			isSendable: function.isSendable,
			parameters: function.parameters,
			typesDeclaredEscaping: function.typesDeclaredEscaping,
			returnType: function.returnType,
			rebindings: rebindings,
			returnedCall: function.returnedCall,
			bindingIsErased: function.bindingIsErased,
			bindingArguments: bindingArguments,
			// Only the mock root's body reads the value `mock()` takes for its child: another parent's child of the same
			// declaration is its own.
			wrapperValueTriedFirst: isWrittenByRootBody ? function.wrapperValueTriedFirst : nil,
		)
		return .place(PlacePlan(code: plan.code, record: .alias(record)))
	}

	/// The name a mock's `_received` function takes `argument` by, which its rebinding of the mate labeled `label` hands the
	/// mate's function: apart from what its returned call is handed, and from every other mate's. A label a keyword spells
	/// with backticks joins without them (`spelledAsJoinedIdentifier`).
	static func receivedFunctionParameterName(of argument: PassedArgument, rebinding label: String) -> String {
		"\(argument.parameterName)_\(label)".spelledAsJoinedIdentifier
	}

	/// The level's overrides a mock's call in `caller`'s body that closes a cycle on `member`, a member of a loop of builders,
	/// hands the member's function: that level's, as a place there hands it, or what the body was itself handed. A closer is
	/// no level of the member (`mockLoopLevelsByMember(ofComponent:in:)`).
	static func mockCloserLevelArgument(closingOn member: DeclarationID, variant closedOn: VariantID? = nil, from caller: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts & NodeRecordLoopFacts, levels: MockLoopLevels, slots: MockEnteredSlots?) -> PassedArgument? {
		guard let level = mockLoopLevelArgument(of: member, variant: closedOn, in: world, loopsOfBuilders: world.loopsOfBuilders, levels: levels) else { return nil }
		// A `@Sendable` member is handed the struct its level binds, which a level of another type than the home makes
		// of the fields it holds (`mockLoopSendableCloserLevelValue(of:closedFrom:in:levels:)`).
		if let home = levels.homeLevelByMember[member], let sendableStruct = levels.sendableStructByLevel[home], world.property(of: member)?.propertyType.isSendable == true {
			let value = mockLoopSendableCloserLevelValue(of: member, closedFrom: caller, sendableStruct: sendableStruct, in: world, levels: levels)
			return PassedArgument(parameterName: level.parameterName, type: level.type, value: value.map { $0.resolvingHandedToChildrenByPlacingBody(to: mockOverridesOfChildren(of: caller, in: world, slots: slots)) } ?? level.value, staysOutsideSendableFunctions: level.staysOutsideSendableFunctions)
		}
		let value = mockLoopCloserLevelValue(of: member, closedFrom: caller, in: world, levels: levels)
			.map { $0.resolvingHandedToChildrenByPlacingBody(to: mockOverridesOfChildren(of: caller, in: world, slots: slots)) }
			.map { value -> ValuePath in
				guard let home = levels.homeLevelByMember[member], levels.optionalHomes.contains(home) else { return value }
				return .spliced([.text("\(ReservedName.mockEnteredPlacesParameterName).\(ReservedName.mockEnteredIsLeftOutMemberName) ? nil : "), .value(value)])
			}
		return PassedArgument(parameterName: level.parameterName, type: level.type, value: value ?? .passedArgument(level.parameterName), staysOutsideSendableFunctions: level.staysOutsideSendableFunctions)
	}

	/// The level's overrides each declaration of a mock root's world takes only to hand on, by declaration: a call that
	/// closes a cycle on a member of a loop of builders from the body of a declaration that is no level of the loop and no
	/// member that takes the level hands the level that body was handed (`mockCloserLevelArgument(closingOn:from:in:levels:slots:)`),
	/// so that declaration, and each between it and the members above it, takes the level from its caller, as the walk's
	/// function nested in the member's reads the member's. Where some path climbs to anything but such a member (a level,
	/// or the root) the chain takes nothing, and the closer's read keeps the world refused. Each declaration is climbed
	/// once per level parameter.
	static func mockLoopLevelCarriers(entries: [[BodyEntry]], in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts & NodeRecordLoopFacts, levels: MockLoopLevels, slots: MockEnteredSlots) -> [DeclarationID: MockLoopLevelCarrier] {
		guard !levels.takingLevel.isEmpty else { return [:] }
		var carried = [DeclarationID: MockLoopLevelCarrier]()
		for (variant, variantEntries) in entries.enumerated() {
			let caller = world.declaration(of: VariantID(variant))
			for case let .closer(closingOn: callee, building: _) in variantEntries {
				let member = world.declaration(of: callee)
				// A loop of `@Sendable` members is handed the struct its level binds, read under the parameter's own name.
				guard let argument = mockCloserLevelArgument(closingOn: member, from: caller, in: world, levels: levels, slots: slots),
				      let name = mockLevelReadUnderItsOwnName(argument),
				      !takesLevel(named: name, caller, in: world, levels: levels),
				      carried[caller]?.argument.parameterName != name
				else { continue }
				let handedOn = PassedArgument(parameterName: name, type: argument.type, value: .passedArgument(name), staysOutsideSendableFunctions: argument.staysOutsideSendableFunctions)
				// Climb from the caller to the members that take the level, every path. A declaration the level itself builds,
				// and nothing else, is handed the level's overrides there, as the level hands a member its own: a second
				// builder of a member's type beside the member, whose cycle's variants the member's place shares. Any other
				// end (the root, another level, a declaration carrying another level, a declaration the level builds beside
				// another parent) leaves the chain out.
				var chain = [caller]
				var visited: Set<DeclarationID> = [caller]
				var builtByLevel = Set<DeclarationID>()
				var index = 0
				while index < chain.count {
					let declaration = chain[index]
					index += 1
					let parents = world.parents(of: declaration).map(\.parent)
					if !parents.isEmpty, parents.allSatisfy({ levels.parameterNameByLevel[$0] == name }) {
						builtByLevel.insert(declaration)
						continue
					}
					// A level of the loop among other parents builds the declaration beside the chain, and its place there hands the
					// level's own overrides (`mockLoopPlaceCarriedLevelValue(_:placedBy:levels:)`), as the level hands a member its own.
					for parent in parents where !takesLevel(named: name, parent, in: world, levels: levels) && levels.parameterNameByLevel[parent] != name && visited.insert(parent).inserted {
						chain.append(parent)
					}
				}
				guard !chain.contains(where: { world.parents(of: $0).isEmpty }),
				      !chain.dropFirst().contains(where: { levels.parameterNameByLevel[$0] != nil || carried[$0].map { $0.argument.parameterName != name } == true })
				else { continue }
				// The level hands the declaration what it hands the member itself: its overrides, or the struct of the loop's
				// fields its body makes (`mockLoopLevelArgument(of:variant:in:loopsOfBuilders:levels:)`).
				let handedByLevel = mockLoopLevelArgument(of: member, variant: nil, in: world, loopsOfBuilders: world.loopsOfBuilders, levels: levels).flatMap { $0.parameterName == name ? $0.value : nil } ?? .handedToChildrenByPlacingBody
				for declaration in chain {
					carried[declaration] = MockLoopLevelCarrier(
						argument: builtByLevel.contains(declaration)
							? PassedArgument(parameterName: name, type: argument.type, value: handedByLevel, staysOutsideSendableFunctions: argument.staysOutsideSendableFunctions)
							: handedOn,
						handedByLevel: handedByLevel,
					)
				}
			}
		}
		return carried
	}

	/// The name of the level a closer's level argument reads as the level its body was handed: the parameter of that name,
	/// or, for a loop of `@Sendable` members, the struct of that name its level binds (`sendableStructLocal(named:typed:)`).
	/// `nil` where the argument hands another value.
	private static func mockLevelReadUnderItsOwnName(_ argument: PassedArgument) -> String? {
		switch argument.value {
		case let .passedArgument(name) where name == argument.parameterName:
			name
		case let .read(read) where read.label == argument.parameterName:
			read.label
		case .passedArgument, .read, .memberRead, .rootDeclaration, .call, .implicitMemberCall, .emptyInitialization, .spliced:
			nil
		}
	}

	/// The level's overrides a declaration takes only to hand on (`mockLoopLevelCarriers(entries:in:levels:slots:)`): what each
	/// call of its function hands it, and what a level of the loop that builds it beside the chain hands it there.
	struct MockLoopLevelCarrier {
		/// The argument each call hands: the level the calling body was handed, or, for a declaration only the level builds,
		/// the level's own overrides.
		let argument: PassedArgument
		/// What the level hands where it builds the declaration: its overrides, or the struct of the loop's fields its body
		/// makes.
		let handedByLevel: ValuePath
	}

	/// `record`, the record of a declaration that carries a level's overrides placed in the body of `level`, handing the
	/// level's own overrides where `level` is that level, as a level hands a member its own, rather than the level the body
	/// was handed, which a level's body takes none of.
	static func mockLoopPlaceCarriedLevelValue(_ record: PlaceRecord?, carrier: MockLoopLevelCarrier?, placedBy level: DeclarationID, levels: MockLoopLevels) -> PlaceRecord? {
		guard let carrier,
		      levels.parameterNameByLevel[level] == carrier.argument.parameterName,
		      case var .built(built) = record,
		      let index = built.passedArguments.firstIndex(where: { $0.parameterName == carrier.argument.parameterName && $0.value == .passedArgument(carrier.argument.parameterName) })
		else { return record }
		let argument = built.passedArguments[index]
		built.passedArguments[index] = PassedArgument(parameterName: argument.parameterName, type: argument.type, value: carrier.handedByLevel, staysOutsideSendableFunctions: argument.staysOutsideSendableFunctions)
		return .built(built)
	}

	/// What a mock's call of a declaration that carries a level's overrides (`mockLoopLevelCarriers(entries:in:levels:slots:)`),
	/// made in `caller`'s body, hands its function: the overrides `caller` hands its children where the level builds the
	/// declaration, or where `caller` is the level itself, whose body takes no level under the carried name, as the mock
	/// root that is the loop's home does not; else the level `caller` was itself handed under the same name.
	static func mockCarriedLevelArgument(_ carrier: MockLoopLevelCarrier?, handedBy caller: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts, levels: MockLoopLevels, slots: MockEnteredSlots?) -> PassedArgument? {
		carrier.map { carrier in
			let carried = carrier.argument
			let value = levels.parameterNameByLevel[caller] == carried.parameterName && carried.value == .passedArgument(carried.parameterName) ? carrier.handedByLevel : carried.value
			return PassedArgument(parameterName: carried.parameterName, type: carried.type, value: value.resolvingHandedToChildrenByPlacingBody(to: mockOverridesOfChildren(of: caller, in: world, slots: slots)), staysOutsideSendableFunctions: carried.staysOutsideSendableFunctions)
		}
	}

	/// Whether `declaration`'s function takes the level's overrides named `name` as a member of a loop of builders
	/// (`mockLoopLevelArgument(of:variant:in:loopsOfBuilders:levels:)`).
	private static func takesLevel(named name: String, _ declaration: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts & NodeRecordLoopFacts, levels: MockLoopLevels) -> Bool {
		mockLoopLevelArgument(of: declaration, variant: nil, in: world, loopsOfBuilders: world.loopsOfBuilders, levels: levels)?.parameterName == name
	}

	/// What a mock's call in `caller`'s body that closes a cycle on `member`, built as the property labeled `label`, hands the
	/// member's function before its cycle parameters: what the body hands it (`mockCallArguments(to:labeled:from:bodyValues:in:)`),
	/// then its level's overrides (`mockCloserLevelArgument(closingOn:from:in:levels:slots:)`).
	static func mockArgumentsOfCallClosingOn(_ member: DeclarationID, labeled label: String, from caller: DeclarationID, in world: some NodeRecordVariantFacts & NodeRecordWorldCounts & NodeRecordParentFacts & NodeRecordLoopFacts, levels: MockLoopLevels, slots: MockEnteredSlots) -> [PassedArgument] {
		mockCallArguments(to: member, labeled: label, from: .body(of: caller, slots: slots), bodyValues: [], in: world).passed
			+ (mockCloserLevelArgument(closingOn: member, from: caller, in: world, levels: levels, slots: slots).map { [$0] } ?? [])
	}

	/// Whether `entry` places a mate whose function makes `declaration` again by its `_received` function's name
	/// (`rebindingCalls(of:)`).
	static func isPlace(_ entry: BodyEntry, ofMateMakingAgain declaration: DeclarationID, makesMatesAgain: (VariantID) -> Bool, in world: some NodeRecordSources) -> Bool {
		guard case let .place(mate) = entry else { return false }
		return makesMatesAgain(mate) && world.madeAgain(of: mate).contains(declaration)
	}

	/// Whether the function `record` declares reads its passed argument `name` in its own body: in its construction, or in a
	/// statement of its body, a place built in line with its function's children included. A piece of the body that is no
	/// place, or a read the engine spells as text, counts as a read where its text names `name`, so that an argument is
	/// dropped only where no statement can read it.
	static func functionReads(passedArgumentNamed name: String, of record: BuiltPlaceRecord) -> Bool {
		ValueNameReads(name: name, entersFunctions: false).construction(of: record) || ValueNameReads(name: name, entersFunctions: false).anyReads(in: record.children)
	}

	/// Whether a statement of `codes`, or a function one of them declares, reads the local `name`, as `functionReads` reads.
	static func codeReads(localNamed name: String, in codes: [GeneratedCode]) -> Bool {
		ValueNameReads(name: name, entersFunctions: true).anyReads(in: codes)
	}

	/// The reads of one name in a body's records and text (`functionReads(passedArgumentNamed:of:)`), entering the bodies of
	/// the functions the body declares where `entersFunctions`, which capture the body's locals.
	private struct ValueNameReads {
		let name: String
		let entersFunctions: Bool

		func path(_ path: ValuePath) -> Bool {
			path.passedArgumentNames.contains(name) || path.reads.contains(where: read) || readsRootDeclaration(path)
		}

		/// Whether `path` reads the root's declaration `name`, which a function the root declares captures.
		func readsRootDeclaration(_ path: ValuePath) -> Bool {
			switch path {
			case let .rootDeclaration(declared):
				declared == name
			case .read,
			     .passedArgument,
			     .emptyInitialization,
			     .implicitMemberCall:
				false
			case let .memberRead(_, base):
				readsRootDeclaration(base)
			case let .call(_, value, _, _):
				readsRootDeclaration(value)
			case let .spliced(segments):
				segments.contains { segment in
					guard case let .value(value) = segment else { return false }
					return readsRootDeclaration(value)
				}
			}
		}

		/// A level or a level's struct is a local named with SafeDI's reserved prefix, which records read only by label, never
		/// in an argument's spelled text.
		func read(_ read: PlaceRead) -> Bool {
			read.label == name
		}

		func construction(of built: BuiltPlaceRecord) -> Bool {
			built.arguments.contains(where: read)
				|| built.argumentValues.values.contains(where: path)
				|| built.alternatives.contains { path($0.closure) || $0.requiresAbsent.contains(where: path) }
				|| built.constructionValue.map { path($0.value) } == true
		}

		func anyReads(in codes: [GeneratedCode]) -> Bool {
			var pending = codes
			while let code = pending.popLast() {
				// A level and a level's struct are read only through places' records: a body's text never names a local with
				// SafeDI's reserved prefix, so a text level adds nothing and is passed over.
				let node = code.node
				switch node {
				case let .sequence(codes),
				     let .lines(codes):
					pending.append(contentsOf: codes)
				case let .indented(inner, _),
				     let .rootFunction(_, inner),
				     let .sendableFunction(inner),
				     let .omittingRootFunctions(inner, _):
					pending.append(inner)
				case .text,
				     .place:
					break
				}
				if case let .place(plan) = node {
					switch plan.record {
					case let .built(built):
						pending.append(plan.code)
						guard !built.passedArguments.contains(where: { path($0.value) }),
						      !built.callCycleArguments.contains(where: read),
						      built.wrapperValueTriedFirst?.reads(name) != true
						else { return true }
						// A constant built in line writes its construction and its children in this body, and a function the body
						// declares captures what its body reads.
						// A function that takes a parameter of the name reads that parameter, not the body's local.
						if !built.hasFunction || entersFunctions && !built.passedArguments.contains(where: { $0.parameterName == name }) && !built.cycleParameters.contains(where: { $0.label == name }) {
							guard !construction(of: built) else { return true }
							pending.append(contentsOf: built.children)
						}
					case let .closer(closer):
						pending.append(plan.code)
						guard !closer.passedArguments.contains(where: { path($0.value) }),
						      !closer.cycleArguments.contains(where: read),
						      closer.wrapperValueTriedFirst?.reads(name) != true
						else { return true }
					case let .alias(alias):
						guard !alias.text.contains(name),
						      !(alias.reads ?? []).contains(where: read),
						      !(alias.function?.bindingArguments ?? []).contains(where: { path($0.value) })
						else { return true }
					}
				}
			}
			return false
		}
	}
}
