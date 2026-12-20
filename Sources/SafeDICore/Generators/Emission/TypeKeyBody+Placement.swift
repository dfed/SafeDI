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
	// MARK: Placement

	/// The class a statement of a class's body calls, or `nil` for one that calls none.
	func callee(of statement: Statement) -> Int? {
		OldAnswer.called("TypeKeyBody+Placement:callee:25")
		return switch statement {
		case let .built(child):
			// A place that declares only its function makes no call of it.
			bodies[child].record?.declaresOnlyItsFunction == true ? nil : classByBody[child]
		case let .closer(_, target):
			classByBody[target]
		case let .function(_, function):
			// The statement declares the function, which is placed there (`computePlacement`), so it stands to the cycles of
			// calls as a call of it does.
			classByBody[function]
		case .inline, .alias:
			nil
		}
	}

	/// Whether `owner` is the class of functions places written as text declare (`AliasPlaceRecord.function`), each
	/// declared where its statement is, under its own name.
	func isCallingFunctionClass(_ owner: Int) -> Bool {
		OldAnswer.called("TypeKeyBody+Placement:isCallingFunctionClass:43")
		return owner != 0 && bodies[membersByClass[owner][0]].callingFunction?.isDeclaredWhereEveryFunctionIs == false && !callingFunctionClassesDeclaredForTheirCallers.contains(owner)
	}

	/// Whether `owner` is the class of a function a place written as text declares that reads nothing of the body its
	/// statement is in (`CallingFunction.isDeclaredWhereEveryFunctionIs`): a mock's that takes what its binding hands it as
	/// parameters, or one whose rebindings and returned call read only the mates it makes again. It is placed as every
	/// other function is, where each function that calls it finds it, and its statement binds only its wrapper.
	func isHoistedCallingFunctionClass(_ owner: Int) -> Bool {
		OldAnswer.called("TypeKeyBody+Placement:isHoistedCallingFunctionClass:51")
		return owner != 0 && (bodies[membersByClass[owner][0]].callingFunction?.isDeclaredWhereEveryFunctionIs == true || callingFunctionClassesDeclaredForTheirCallers.contains(owner))
	}

	/// The classes of functions places written as text declare that read something of the body their statement is in, but
	/// that a function declared where every function is calls by name (a mate's `_received` function's rebinding): declared
	/// at their statement, they would be out of that function's sight, so they are declared where every function is too,
	/// and take what they read of the body from their callers (`labelsTakenFromCallers(byCallingFunctionOf:)`), which
	/// their binding hands them. A fixed point over `callSitesByClass`: each class joins at most once.
	func callingFunctionClassesCalledFromFunctionsDeclaredWhereEveryFunctionIs() -> Set<Int> {
		OldAnswer.called("TypeKeyBody+Placement:callingFunctionClassesCalledFromFunctionsDeclaredWhereEveryFunctionIs:60")
		var declared = Set<Int>()
		var changed = true
		while changed {
			changed = false
			for owner in membersByClass.indices.dropFirst() where !declared.contains(owner) && bodies[membersByClass[owner][0]].callingFunction?.isDeclaredWhereEveryFunctionIs == false {
				let isCalledFromHoistedFunction = callSitesByClass[owner].contains { site in
					site.owner != 0 && (bodies[membersByClass[site.owner][0]].callingFunction?.isDeclaredWhereEveryFunctionIs == true || declared.contains(site.owner))
				}
				if isCalledFromHoistedFunction {
					declared.insert(owner)
					changed = true
				}
			}
		}
		return declared
	}

	/// `site`, or, for a call made in a function a place written as text declares, the statements declaring the function,
	/// out to the first that is no such call: where the call is made in the bodies that declare it. Each member of the class
	/// is spelled at its own statement, and the members' declaring bodies can be of several classes (a `_received` function
	/// the root declares and one a place inside it declares, alike in what they read), so every member's statement counts.
	///
	/// Where functions are nested as the path key nests them (`declaresLoopMembersAsThePathKeyDoes`), the call that a
	/// function declared where every function is (`isHoistedCallingFunctionClass`) returns is made, for placement, where
	/// that function is declared (`placementOwner`, `placementIndex`): the function writes that call as the value it
	/// returns, after its statements (`spelledCallingFunction`), so a function placed before it would be written nowhere.
	/// The function it calls is declared beside it instead, as 2.4.5 declares a loop member's function beside the
	/// member's `_received` function, and takes what it reads of each build from its callers. Without the nesting every
	/// function is declared in the root's body, at the index `position(inBodyOf:reaching:)` reads out of the function
	/// already, so the call stays where it is.
	func declaringSites(of site: CallSite) -> Set<CallSite> {
		OldAnswer.called("TypeKeyBody+Placement:declaringSites:91")
		// Each member's declaring body is its parent, which the walk reached first, so the walk ends. A function declared
		// where every function is calls the function its call returns, so its component finishes after that function's and
		// is placed first (`computePlacement()`): its own placement is set, and its body is never the site's again.
		var sites = Set<CallSite>()
		var pending = [site]
		while let next = pending.popLast() {
			if isCallingFunctionClass(next.owner) {
				pending.append(contentsOf: membersByClass[next.owner].map { member in CallSite(owner: classByBody[bodies[member].parent], index: bodies[member].position) })
			} else if declaresLoopMembersAsThePathKeyDoes, isHoistedCallingFunctionClass(next.owner), next.index == statements(ofClass: next.owner).count - 1, placementOwner[next.owner] >= 0 {
				pending.append(CallSite(owner: placementOwner[next.owner], index: placementIndex[next.owner]))
			} else {
				sites.insert(next)
			}
		}
		return sites
	}

	/// The position in `owner`'s body of the statement that reaches `site`: the site's own where the site is in that body,
	/// and otherwise that of the function declaring the site's body, out along the functions placed already. Under
	/// `declaresLoopMembersAsThePathKeyDoes` a function can be declared in another function's body, whose positions are not
	/// the root's.
	func position(inBodyOf owner: Int, reaching site: CallSite) -> Int {
		OldAnswer.called("TypeKeyBody+Placement:position:113")
		var (current, index) = (site.owner, site.index)
		while current != owner, placementOwner[current] >= 0 {
			(current, index) = (placementOwner[current], placementIndex[current])
		}
		return index
	}

	/// Whether the functions of `owner`, a class placed already, are declared in `body`'s or in a body declared there, out
	/// along the functions placed already. Each step out adds one to `steps`.
	func isPlaced(_ owner: Int, within body: Int, steps: inout Int) -> Bool {
		OldAnswer.called("TypeKeyBody+Placement:isPlaced:123")
		var current = owner
		while current != body {
			guard current != 0, placementOwner[current] >= 0 else { return false }
			steps += 1
			current = placementOwner[current]
		}
		return true
	}

	/// The statements of a class's body, which every member's body shares: its first member's, or the root's.
	func statements(ofClass owner: Int) -> [Statement] {
		OldAnswer.called("TypeKeyBody+Placement:statements:134")
		return owner == 0 ? bodies[0].statements : bodies[membersByClass[owner][0]].statements
	}

	func representative(of owner: Int) -> BuiltPlaceRecord? {
		OldAnswer.called("TypeKeyBody+Placement:representative:138")
		return owner == 0 ? nil : bodies[membersByClass[owner][0]].record
	}

	/// Declares each class's function in the root's body, a cycle's functions together, but for a loop's functions nested as
	/// the path key nests them, and a loop's functions that call `_received` functions another body declares, which are
	/// declared in that body.
	mutating func computePlacement() -> Bool {
		OldAnswer.called("TypeKeyBody+Placement:computePlacement:145")
		let classCount = membersByClass.count
		calleesByClass = Array(repeatedly: [], count: classCount)
		callSitesByClass = Array(repeatedly: [], count: classCount)
		for owner in 0..<classCount {
			for (index, statement) in statements(ofClass: owner).enumerated() {
				guard let callee = callee(of: statement) else { continue }
				calleesByClass[owner].insert(callee)
				callSitesByClass[callee].insert(CallSite(owner: owner, index: index))
			}
		}
		callingFunctionClassesDeclaredForTheirCallers = callingFunctionClassesCalledFromFunctionsDeclaredWhereEveryFunctionIs()
		let componentByClass = ScopeGenerator.stronglyConnectedComponents(of: calleesByClass)
		var classesByComponent = [Int: [Int]]()
		for owner in 1..<max(classCount, 1) {
			classesByComponent[componentByClass[owner], default: []].append(owner)
		}
		placementOwner = Array(repeatedly: -1, count: classCount)
		placementIndex = Array(repeatedly: 0, count: classCount)
		placementDepth = Array(repeatedly: 0, count: classCount)
		placementOwner[0] = 0
		// A function a place written as text declares is placed at its statement, in the body of its first member's: the
		// members of its class spell one function, each at its own statement (`spelledStatement`), where it reads what the
		// body holds. Every member's statement counts
		// for the functions it calls (`declaringSites(of:)`) and for what it captures (`declarationSites(ofClass:)`).
		// A closure rather than a method reference (`filter(isCallingFunctionClass)`), which in this mutating method copied
		// the whole layout for every class.
		let callingFunctionClasses = (1..<max(classCount, 1)).filter { isCallingFunctionClass($0) }
		for owner in callingFunctionClasses {
			let member = membersByClass[owner][0]
			placementOwner[owner] = classByBody[bodies[member].parent]
			placementIndex[owner] = bodies[member].position
		}
		// Tarjan's algorithm finishes a component after every component it reaches, so callers come last: they are placed
		// first.
		for component in classesByComponent.keys.sorted(by: >) {
			guard let componentClasses = classesByComponent[component]?.sorted() else { continue }
			let memberSet = Set(componentClasses)
			let members = componentClasses.filter { !isCallingFunctionClass($0) }
			guard !members.isEmpty else { continue }
			let allSites = members.flatMap { callSitesByClass[$0] }.filter { !memberSet.contains($0.owner) || !isCallingFunctionClass($0.owner) }
			// A call made in a function a place written as text declares is made, for placement, where that function's
			// statement is.
			// A loop rather than `flatMap`, whose closure in this mutating method copied the whole layout for every component.
			// A call made in a `_received` function of the component, which makes a member of a loop of builders again
			// (`CallingFunction.rebindings`), is made where that function's statement is too.
			var externalSites = Set<CallSite>()
			for member in members {
				for site in callSitesByClass[member] where !memberSet.contains(site.owner) || isCallingFunctionClass(site.owner) {
					for declaringSite in declaringSites(of: site) where !memberSet.contains(declaringSite.owner) {
						externalSites.insert(declaringSite)
					}
				}
			}
			// Every function is declared in the root's body, never nested in another, but under
			// `declaresLoopMembersAsThePathKeyDoes` and where a loop's functions call `_received` functions another body declares
			// (below): Swift 6.2's compile time doubles with each level of nested local functions
			// past about twenty. Under the flag the nesting is the path key's own, a cycle's functions included, which the tree
			// writes too, so the type key adds no depth.
			guard let firstSite = externalSites.first else { return false }
			// Where the path key writes each loop once, it declares each function in the body that calls it, a loop's
			// functions in the body that builds the loop. A component the path key writes once per calling body, which the
			// type key keys as one view, has no one body to be declared in: it is declared once in the root's body, as every
			// other function is, and takes as parameters what its calling bodies bind apart, such as a seam's loop payloads
			// each path binds before its own loop.
			let isNested = declaresLoopMembersAsThePathKeyDoes && externalSites.allSatisfy { $0.owner == firstSite.owner }
			// A member that calls a `_received` function a statement of another body declares (a place written as text, declared
			// at its statement) sees it only from inside that body: the component is declared there, where every call of it is
			// made within that body, as 2.4.5 declares it. Declared in the root's body, the name would be out of sight, or would
			// find a function of the same name the root's body declares.
			var bodiesDeclaringCalledFunctions = Set<Int>()
			var findingBodyWork = 0
			for member in members {
				findingBodyWork += calleesByClass[member].count
				for callee in calleesByClass[member] where isCallingFunctionClass(callee) {
					let declaringClass = classByBody[bodies[membersByClass[callee][0]].parent]
					if declaringClass != 0, !memberSet.contains(declaringClass) {
						bodiesDeclaringCalledFunctions.insert(declaringClass)
					}
				}
			}
			let bodySeeingCalledFunctions: Int? = if bodiesDeclaringCalledFunctions.count == 1, let declaringClass = bodiesDeclaringCalledFunctions.first, externalSites.allSatisfy({ isPlaced($0.owner, within: declaringClass, steps: &findingBodyWork) }) {
				declaringClass
			} else {
				nil
			}
			GenerationWork.record(findingBodyWork, by: .findingBodyDeclaringCalledReceivedFunctions)
			let owner = isNested ? firstSite.owner : bodySeeingCalledFunctions ?? 0
			let isAttached = members.count == 1 && externalSites.count == 1 && allSites.count == 1 && firstSite.owner == owner
			// The functions are declared before the first statement of the owner's body that reaches them: one that calls a
			// member, or one that reaches a function that calls one, which is placed already, since callers are placed first.
			let index = externalSites.reduce(Int.max) { first, site in
				min(first, position(inBodyOf: owner, reaching: site))
			}
			for member in members {
				placementOwner[member] = owner
				placementIndex[member] = index
				placementDepth[member] = placementDepth[owner] + 1
			}
			// A loop of builders whose members the root's statements each build once, and nothing else reaches, declares each
			// member's function right before the statement that builds it, as the path key does: a member's function may call
			// a later one's, which `keepsCapturesOfLoopMembersDeclaredAsThePathKeyDoes()` checks once captures are known.
			let sitesByMember = members.map { member in callSitesByClass[member].filter { !memberSet.contains($0.owner) } }
			if isNested, members.count > 1, sitesByMember.allSatisfy({ $0.count == 1 && $0.first?.owner == owner }) {
				for (member, sites) in zip(members, sitesByMember) {
					for site in sites {
						placementIndex[member] = site.index
						attachedFunction[site] = member
					}
				}
				loopMembersDeclaredAsThePathKeyDoes.append(contentsOf: members)
			} else if isNested, members.count > 1 {
				// The path key declares each function of a cycle in the body of the place that builds it, nested as deep as
				// that place, and a call that closes the cycle names one of them: only the function a body outside the
				// component calls is declared there. A component it does not nest so, which has several entries, a member
				// built in several places, or a closing call that would not find its target, declares every member in the
				// calling body, beside one another, where each closing call finds its target: no deeper than the entry, so it
				// adds no depth.
				guard let nesting = nestingAsThePathKeyDoes(members, memberSet: memberSet) else {
					hoistedFunctions[CallSite(owner: owner, index: index), default: []].append(contentsOf: members)
					// A member's function may be called before a value it captures is bound, as for a loop's members.
					loopMembersDeclaredAsThePathKeyDoes.append(contentsOf: members)
					continue
				}
				hoistedFunctions[CallSite(owner: owner, index: index), default: []].append(nesting.entry)
				for (member, site) in nesting.nested {
					placementOwner[member] = site.owner
					placementIndex[member] = site.index
					placementDepth[member] = placementDepth[site.owner] + 1
					attachedFunction[site] = member
				}
				// A member declared before its statement can be called by a closing call before a value its function captures
				// is bound, which `keepsCapturesOfLoopMembersDeclaredAsThePathKeyDoes()` checks as for a loop's members.
				loopMembersDeclaredAsThePathKeyDoes.append(contentsOf: nesting.nested.map(\.member))
			} else if isAttached {
				attachedFunction[CallSite(owner: owner, index: index)] = members[0]
			} else {
				hoistedFunctions[CallSite(owner: owner, index: index), default: []].append(contentsOf: members)
			}
		}
		firstClassOfComponent = Array(0..<classCount)
		for members in classesByComponent.values {
			let first = members.min() ?? 0
			for member in members {
				firstClassOfComponent[member] = first
			}
		}
		// Each member is spelled at its own statement, in whichever body holds it, so the function is spelled before every
		// class one of its statements is in.
		for owner in callingFunctionClasses {
			placementDepth[owner] = (membersByClass[owner].map { placementDepth[classByBody[bodies[$0].parent]] }.max() ?? 0) + 1
		}
		// Functions declared before one statement are ordered by the first reach of their cycle, then by their own.
		for (site, functions) in hoistedFunctions {
			hoistedFunctions[site] = functions.sorted { lhs, rhs in
				let lhsComponent = componentByClass[lhs]
				let rhsComponent = componentByClass[rhs]
				let lhsFirst = classesByComponent[lhsComponent]?.min() ?? lhs
				let rhsFirst = classesByComponent[rhsComponent]?.min() ?? rhs
				return lhsFirst == rhsFirst ? lhs < rhs : lhsFirst < rhsFirst
			}
		}
		return true
	}

	/// Where the call at `site` builds its callee, for the nesting of a component whose classes are `memberSet`: the
	/// statement itself where it builds a place of a member, or, where it is the call a mate's `_received` function
	/// returns (a function a place written as text declares, `isCallingFunctionClass`), that function's statement in the
	/// mate's body. 2.4.5 declares the function that call names beside the `_received` function, in the body of the build
	/// that declares it, so a `_received` function the callee names is that build's, never an outer one of the same name;
	/// `nil` for any other call.
	func buildingSite(of site: CallSite, memberSet: Set<Int>) -> CallSite? {
		OldAnswer.called("TypeKeyBody+Placement:buildingSite:316")
		guard memberSet.contains(site.owner) else { return nil }
		if case .built = statements(ofClass: site.owner)[site.index] {
			return site
		} else if isCallingFunctionClass(site.owner), membersByClass[site.owner].count == 1, site.index == statements(ofClass: site.owner).count - 1 {
			let function = membersByClass[site.owner][0]
			let statementSite = CallSite(owner: classByBody[bodies[function].parent], index: bodies[function].position)
			return memberSet.contains(statementSite.owner) ? statementSite : nil
		} else {
			return nil
		}
	}

	/// The member of `members`, a component of the calls between classes, that a body outside it calls, and each other
	/// member with the statement of a member's body that builds it (`buildingSite(of:memberSet:)`), entry first and each
	/// member after the one whose body builds it: or `nil` where the component has several entries, a member that no one
	/// statement of the component builds, which the path key would write in several places, or a closing call inside it
	/// whose target the nesting declares in a body that does not enclose the call, where Swift would not find the name. A
	/// closing call names a function and builds nothing. The members' bodies are read from the places' nesting: a member
	/// is built at a statement of the body enclosing its place, or, through a mate's `_received` function, at the
	/// statement of the body declaring that function, which encloses the function's place in turn, so the bodies that
	/// build them form a tree under the entry, and a walk of it reaches every member.
	func nestingAsThePathKeyDoes(_ members: [Int], memberSet: Set<Int>) -> (entry: Int, nested: [(member: Int, site: CallSite)])? {
		OldAnswer.called("TypeKeyBody+Placement:nestingAsThePathKeyDoes:338")
		let entries = members.filter { callSitesByClass[$0].contains { !memberSet.contains($0.owner) } }
		var builtByOwner = [Int: [(member: Int, site: CallSite)]]()
		var isBuiltOnce = true
		for member in members where !entries.contains(member) {
			let buildingSites = callSitesByClass[member].compactMap { site in
				buildingSite(of: site, memberSet: memberSet)
			}
			isBuiltOnce = isBuiltOnce && buildingSites.count == 1
			if let site = buildingSites.first {
				builtByOwner[site.owner, default: []].append((member, site))
			}
		}
		guard entries.count == 1, let entry = entries.first, isBuiltOnce else { return nil }
		// Each member's place in a depth-first walk of the nesting from the entry, and the number of members nested in it,
		// itself included, so a body encloses another exactly where the other's place falls in its span.
		var nested = [(member: Int, site: CallSite)]()
		var walkIndex = [Int: Int]()
		var walkOrder = [Int]()
		var declaringOwner = [Int: Int]()
		var pending = [(member: entry, owner: -1)]
		while let (member, owner) = pending.popLast() {
			walkIndex[member] = walkOrder.count
			walkOrder.append(member)
			declaringOwner[member] = owner
			for built in (builtByOwner[member] ?? []).reversed() {
				nested.append(built)
				pending.append((built.member, member))
			}
		}
		var span = [Int](repeatedly: 1, count: walkOrder.count)
		for (position, member) in walkOrder.enumerated().reversed() {
			if let owner = declaringOwner[member], let ownerIndex = walkIndex[owner] {
				span[ownerIndex] += span[position]
			}
		}
		var enclosed = [Int: Range<Int>]()
		for (position, member) in walkOrder.enumerated() {
			enclosed[member] = position..<(position + span[position])
		}
		// The entry is declared outside the component, around every member; any other member is declared in the body that
		// builds it, which must enclose each closing call of it. A function a place written as text declares
		// (`isCallingFunctionClass`) stays at its statement, so the body holding that statement must enclose the call: a loop
		// member's function nested in a type built again finds the `_received` function of its mate that this build
		// declares, as 2.4.5's does, where declared beside the entry it would find the outer build's one of the same name.
		let everyCloserSeesItsTarget = members.allSatisfy { caller in
			statements(ofClass: caller).allSatisfy { statement in
				guard case let .closer(_, target) = statement, memberSet.contains(classByBody[target]), classByBody[target] != entry else { return true }
				let declaringBody = isCallingFunctionClass(classByBody[target]) ? classByBody[bodies[target].parent] : declaringOwner[classByBody[target]]
				return declaringBody.flatMap { enclosed[$0] }?.contains(walkIndex[caller] ?? -1) ?? false
			}
		}
		guard everyCloserSeesItsTarget else { return nil }
		return (entry, nested)
	}
}

extension TypeKeyLayout {
	/// Whether each loop member declared right before the statement that builds it (`declaresLoopMembersAsThePathKeyDoes`)
	/// reaches, through every function it calls, only captures the body declaring it binds before that statement. Its statement uses
	/// its function, and Swift rejects the use of a function before a value any function it calls captures ("closure
	/// captures 'x' before it is declared"): a member declared before a later member's statement calls that member's
	/// function, which captures what the root binds before its own statement. Read after `computeOutcomes()`, which
	/// settles what each function captures from where `computePlacement()` declares it, so placement cannot check it.
	///
	/// A function a place written as text declares stays at that place's statement, while a function that calls it is
	/// declared where `computePlacement()` puts it, so each class whose function reaches one (`classesReachingCallingFunctions()`)
	/// is checked the same way.
	func keepsCapturesOfLoopMembersDeclaredAsThePathKeyDoes() -> Bool {
		OldAnswer.called("TypeKeyBody+Placement:keepsCapturesOfLoopMembersDeclaredAsThePathKeyDoes:406")
		let checkedClasses = loopMembersDeclaredAsThePathKeyDoes + classesReachingCallingFunctions()
		// Most layouts hold neither, and join nothing of what their functions capture.
		guard !checkedClasses.isEmpty else { return true }
		let latestCaptures = latestCapturesInReach()
		return checkedClasses.allSatisfy { member in
			latestCaptures[member][placementOwner[member]].map { $0 < placementIndex[member] } ?? true
		}
	}

	/// For each class, the latest statement of each body class that its function, or a function it reaches through its
	/// calls, captures (`computeOutcomes()`), of the bodies outside it: a statement of the class's own body, or of a body
	/// of a function declared inside it, is bound by each call of its function, so a caller does not capture it, even a
	/// caller declared inside that body, which calls the function around it again (a loop member nested in its mate's body
	/// that makes the mate again). Each component of the calls between classes is read after every component it reaches,
	/// and joins what those reach, so the work is the classes and their calls, each call joining what its callee captures:
	/// a function captures only from the bodies around where it is declared, so a join holds no more than the nesting
	/// around a caller. Walked from each class, a chain of n classes above one function read the chain's n² calls. Inside
	/// a component of several classes, what each class's calls join is read again until it no longer grows: each round
	/// grows some class's set, which holds no more than the nesting around it.
	func latestCapturesInReach() -> [[Int: Int]] {
		OldAnswer.called("TypeKeyBody+Placement:latestCapturesInReach:426")
		let componentByClass = ScopeGenerator.stronglyConnectedComponents(of: calleesByClass)
		// Tarjan's algorithm finishes a component after every component it reaches, so a component's callees come first.
		var classesByComponent = [[Int]](repeatedly: [], count: componentByClass.count)
		for (owner, component) in componentByClass.enumerated() {
			classesByComponent[component].append(owner)
		}
		// Whether `body` is the body of `function`'s class or of a function declared inside it.
		func isBound(byCallOf function: Int, _ body: Int) -> Bool {
			var enclosing = body
			while enclosing != function {
				let next = placementOwner[enclosing]
				guard next >= 0, next != enclosing else { return false }
				enclosing = next
			}
			return true
		}
		var latestCaptures = [[Int: Int]](repeatedly: [Int: Int](), count: componentByClass.count)
		var work = 0
		for classes in classesByComponent where !classes.isEmpty {
			var reached = [Int: Int]()
			for owner in classes {
				for case let .captured(.statement(capturedOwner, index)) in outcomes[owner].values {
					reached[capturedOwner] = max(reached[capturedOwner] ?? index, index)
				}
				for callee in calleesByClass[owner] where componentByClass[callee] != componentByClass[owner] {
					work += 1 + latestCaptures[callee].count
					reached.merge(latestCaptures[callee], uniquingKeysWith: max)
				}
			}
			work += classes.count
			for owner in classes {
				latestCaptures[owner] = reached.filter { !isBound(byCallOf: owner, $0.key) }
			}
			// A single class, or a component whose classes bind none of what it reaches, joins nothing apart.
			guard classes.count > 1, classes.contains(where: { latestCaptures[$0].count != reached.count }) else { continue }
			for owner in classes {
				latestCaptures[owner] = [:]
				for case let .captured(.statement(capturedOwner, index)) in outcomes[owner].values where !isBound(byCallOf: owner, capturedOwner) {
					latestCaptures[owner][capturedOwner] = max(latestCaptures[owner][capturedOwner] ?? index, index)
				}
				for callee in calleesByClass[owner] where componentByClass[callee] != componentByClass[owner] {
					for (capturedOwner, index) in latestCaptures[callee] where !isBound(byCallOf: owner, capturedOwner) {
						latestCaptures[owner][capturedOwner] = max(latestCaptures[owner][capturedOwner] ?? index, index)
					}
				}
			}
			var grows = true
			while grows {
				grows = false
				for owner in classes {
					for callee in calleesByClass[owner] where componentByClass[callee] == componentByClass[owner] {
						work += 1 + latestCaptures[callee].count
						for (capturedOwner, index) in latestCaptures[callee] where !isBound(byCallOf: owner, capturedOwner) && latestCaptures[owner][capturedOwner].map({ $0 < index }) ?? true {
							latestCaptures[owner][capturedOwner] = index
							grows = true
						}
					}
				}
			}
		}
		GenerationWork.record(work, by: .joiningCapturesOfCalledFunctions)
		return latestCaptures
	}

	/// The classes whose functions call a function a place written as text declares, directly or through other functions,
	/// in class order.
	func classesReachingCallingFunctions() -> [Int] {
		OldAnswer.called("TypeKeyBody+Placement:classesReachingCallingFunctions:493")
		var pending = membersByClass.indices.filter { isCallingFunctionClass($0) }
		guard !pending.isEmpty else { return [] }
		var callersByClass = [[Int]](repeatedly: [], count: membersByClass.count)
		for owner in membersByClass.indices.dropFirst() {
			for callee in calleesByClass[owner] {
				callersByClass[callee].append(owner)
			}
		}
		var reached = Set<Int>()
		while let callee = pending.popLast() {
			for caller in callersByClass[callee] where reached.insert(caller).inserted {
				pending.append(caller)
			}
		}
		return reached.sorted()
	}
}
