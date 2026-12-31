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

import Foundation

extension DependencyTreeGenerator {
	/// Whether two types make a value that a third receives, a type receives a value that its app needn't have, a place may stay empty, or a
	/// type leads back to itself: without any of these, every type gets the one value there is.
	private func isAnyValueMadeOnTwoWays() -> Bool {
		struct Made: Hashable {
			let label: String
			let type: Int
			let isBuilder: Bool
		}
		var numberByType = [TypeDescription: Int]()
		func number(of type: TypeDescription) -> Int {
			let built = type.unwrapped.asInstantiatedType.unwrapped.asInstantiatedType.withoutAny
			let next = numberByType.count
			let concrete = typeDescriptionToFulfillingInstantiableMap[built]?.concreteInstantiable ?? built
			if let number = numberByType[concrete] {
				return number
			} else {
				numberByType[concrete] = next
				return next
			}
		}
		func made(_ property: Property) -> Made {
			Made(label: property.label, type: number(of: property.typeDescription), isBuilder: property.propertyType.isAnyInstantiator)
		}
		var makerByValue = [Made: Int]()
		var madeTwice = Set<Made>()
		var received = Set<Made>()
		var receivedOptionally = Set<Made>()
		var typesSeen = Set<Int>()
		var edges = [(from: Int, to: Int)]()
		for instantiable in typeDescriptionToFulfillingInstantiableMap.values {
			let type = number(of: instantiable.concreteInstantiable)
			guard typesSeen.insert(type).inserted else { continue }
			for dependency in instantiable.dependencies {
				let value = made(dependency.property)
				let isOptional = dependency.property.typeDescription.isOptional
				switch dependency.source {
				case let .instantiated(fulfillingType, _):
					let built = fulfillingType.map { number(of: $0) } ?? value.type
					if isOptional, typeDescriptionToFulfillingInstantiableMap[dependency.property.typeDescription.asInstantiatedType] != nil {
						return true
					}
					edges.append((type, built))
				case .received, .aliased:
					let read = if case let .aliased(property, _, _) = dependency.source {
						made(property)
					} else {
						value
					}
					received.insert(read)
					if isOptional {
						receivedOptionally.insert(read)
					}
					if case .received = dependency.source {
						continue
					}
				case .forwarded:
					break
				}
				if let maker = makerByValue.updateValue(type, forKey: value), maker != type {
					madeTwice.insert(value)
				}
			}
		}
		if !madeTwice.isDisjoint(with: received) || receivedOptionally.contains(where: { makerByValue[$0] != nil }) {
			return true
		}
		// Taking away, again and again, the types that build nothing leaves those that lead to a loop.
		var waitsFor = [Int](repeating: 0, count: numberByType.count)
		var builders = [[Int]](repeating: [], count: numberByType.count)
		for edge in edges {
			waitsFor[edge.from] += 1
			builders[edge.to].append(edge.from)
		}
		var free = waitsFor.indices.filter { waitsFor[$0] == 0 }
		var taken = 0
		while let type = free.popLast() {
			taken += 1
			for builder in builders[type] {
				waitsFor[builder] -= 1
				if waitsFor[builder] == 0 {
					free.append(builder)
				}
			}
		}
		return taken < waitsFor.count
	}

	/// Those of the app's roots `roots` for which `LoopValueWalk` shows that every type gets the value of the nearest type above it.
	///
	/// The fill findings judge what a library's signature says is lost on some way round a loop, and can't tell whether an app ever goes
	/// that way with another value. So before such an error is reported, the values are followed through the bodies that would be written.
	/// A run that read a stored signature leaves the error, since `generate` runs again without them before it reports one: that run
	/// settles the signatures of the other modules, which their bodies are made from.
	/// Only a run with such an error makes the bodies of the other modules, as each module's own run does, from the declarations that it sees.
	func rootsWhoseValuesAreRight(among roots: [Int], in bodies: TypeBodies, of declarations: TypeFactsModuleDeclarations, foreignSeamRoots: [TypeDescription: ScopeGenerator.SeamRoot?], trialRoots: [(Int, Bool)]) async throws -> Set<Int> {
		let trialPath = ProcessInfo.processInfo.environment["SAFEDI_TRIAL"]
		let clock = ProcessInfo.processInfo
		let stepsFolder = ProcessInfo.processInfo.environment["SAFEDI_TRIAL_STEPS"]
		if let stepsFolder, let trialPath, !generatedSeamTypes.isEmpty, let name = seams.currentModule.moduleName {
			let start = clock.systemUptime
			let steps = BodySteps(of: bodies, in: declarations).encoded()
			try Data(steps).write(to: URL(fileURLWithPath: stepsFolder + "/" + name + ".steps"))
			try "STORED\t\(name)\t\(steps.count)\t\(clock.systemUptime - start)\t\t\n".write(toFile: trialPath + ".lib." + name, atomically: false, encoding: .utf8)
		}
		let startOfFirst = clock.systemUptime
		let firstQuestion = isAnyValueMadeOnTwoWays()
		let timeOfFirst = clock.systemUptime - startOfFirst
		if ProcessInfo.processInfo.environment["SAFEDI_TRIAL_FIRST"] != nil, !firstQuestion {
			try "SKIPPED\t\t0\t\(timeOfFirst)\t\t\n".write(toFile: trialPath ?? "/dev/null", atomically: false, encoding: .utf8)
			return []
		}
		let startOfRecords = clock.systemUptime
		guard !roots.isEmpty || (trialPath != nil && !trialRoots.isEmpty), stepsFolder != nil && trialPath != nil || !seams.readsStoredSignature else { return [] }
		let librariesByModuleName = Dictionary(grouping: seams.foreignSeams.keys) { seams.foreignSeams[$0]?.declaringModule.moduleName }
		let librariesOfModules = librariesByModuleName.sorted { ($0.key ?? "") < ($1.key ?? "") }.map(\.value)
		// The first job, which names no library, lists what the app's own bodies do.
		// safedi-source-rule: allow outsideRead — the processor count decides only how many modules' bodies are made at once; the result is in the order of the modules' names.
		let records = try await BoundedConcurrency.map([[]] + librariesOfModules, width: ProcessInfo.processInfo.activeProcessorCount) { libraries, _ -> BodySteps in
			if let stepsFolder, trialPath != nil, let library = libraries.min(), let name = self.seams.foreignSeams[library]?.declaringModule.moduleName {
				return try BodySteps(decoding: Array(Data(contentsOf: URL(fileURLWithPath: stepsFolder + "/" + name + ".steps"))))
			}
			guard let library = libraries.min(), let foreignSeam = self.seams.foreignSeams[library] else { return BodySteps(of: bodies, in: declarations) }
			return try await self.bodiesOfLibraries(ofModule: foreignSeam.declaringModule, declaring: Set(libraries), seeing: foreignSeam.visibleDeclarations(), calling: foreignSeamRoots).steps
		}
		if let trialPath {
			var lines = ""
			let timeOfRecords = clock.systemUptime - startOfRecords
			let anythingToFollow = LoopValueWalk.anythingToFollow(in: records, typesBuilt: Set(typeDescriptionToFulfillingInstantiableMap.keys.map(BodySteps.Dependency.builtType)))
			var fulfillingTypes = [String: String]()
			for (type, instantiable) in typeDescriptionToFulfillingInstantiableMap {
				let type = BodySteps.Dependency.builtType(of: type)
				let concrete = BodySteps.Dependency.builtType(of: instantiable.concreteInstantiable)
				if type != concrete {
					fulfillingTypes[type] = concrete
				}
			}
			let twoWays = LoopValueWalk.isAnyValueMadeOnTwoWays(in: records, fulfillingTypes: fulfillingTypes, typesBuilt: Set(typeDescriptionToFulfillingInstantiableMap.keys.map(BodySteps.Dependency.builtType))) ? "T" : ""
			for (root, refused) in trialRoots {
				let start = clock.systemUptime
				var walk = LoopValueWalk(records: records, typesBuilt: Set(typeDescriptionToFulfillingInstantiableMap.keys.map(BodySteps.Dependency.builtType)))
				walk.trialFollow(root: bodies.roots[root])
				lines += "\(refused ? "REFUSED" : "BUILT")\t\(walk.trialFlags)\(anythingToFollow)\(twoWays)\(firstQuestion ? "F" : "")\t\(walk.stepCount)\t\(clock.systemUptime - start) records \(timeOfRecords) first \(timeOfFirst)\t" + walk.wrong.sorted { $0.key < $1.key }.map { "\($0.key)" }.joined(separator: ";") + "\t" + walk.unknown.sorted { $0.key < $1.key }.map { "\($0.key)" }.joined(separator: ";") + "\n"
			}
			if ProcessInfo.processInfo.environment["SAFEDI_TRIAL_RULE"] != nil {
				// The walk decides alone: a wrong value stops the app, a root that it shows right loses its findings.
				try lines.write(toFile: trialPath, atomically: false, encoding: .utf8)
				var right = Set<Int>()
				var wrongPlaces = [String]()
				for (root, refused) in trialRoots {
					var walk = LoopValueWalk(records: records, typesBuilt: Set(typeDescriptionToFulfillingInstantiableMap.keys.map(BodySteps.Dependency.builtType)))
					walk.trialFollow(root: bodies.roots[root])
					if !refused {
						wrongPlaces += walk.wrong.keys.sorted()
					} else if walk.wrong.isEmpty, walk.unknown.isEmpty, walk.trialFlags.isEmpty {
						right.insert(root)
					}
				}
				if !wrongPlaces.isEmpty {
					throw TrialStop(description: "WALKSTOP " + wrongPlaces.joined(separator: ";"))
				}
				return right
			}
			try lines.write(toFile: trialPath, atomically: false, encoding: .utf8)
		}
		var walk = LoopValueWalk(records: records, typesBuilt: Set(typeDescriptionToFulfillingInstantiableMap.keys.map(BodySteps.Dependency.builtType)))
		var rootsProvenRight = Set<Int>()
		for root in roots {
			do {
				try walk.follow(root: bodies.roots[root])
				rootsProvenRight.insert(root)
			} catch is LoopValueWalk.Unproven {
				// The root keeps its error.
			}
		}
		GenerationWork.record(walk.stepCount, by: .followingValuesThroughLoops)
		return rootsProvenRight
	}
}

struct TrialStop: Error, CustomStringConvertible, LocalizedError { let description: String; var errorDescription: String? {
	description
} }

extension DependencyTreeGenerator.DependencyTreeGeneratorError {
	/// Whether the error holds a finding that `LoopValueWalk` can prove wrong, so that a run without stored signatures can generate the root.
	var isOfValueThatLoopWalkCanProveRight: Bool {
		if case let .independentErrors(errors) = self {
			errors.contains(where: \.isOfValueThatLoopWalkCanProveRight)
		} else if case let .fillFindings(findings) = self {
			findings.contains(where: \.isOfValueThatLoopWalkCanProveRight)
		} else {
			false
		}
	}
}

extension DependencyTreeGenerator.DependencyTreeGeneratorError.FillFinding {
	/// Whether the finding says that a loop hands a value on wrongly, which `LoopValueWalk` can show it doesn't.
	var isOfValueThatLoopWalkCanProveRight: Bool {
		if case let .declarationBoundAfterSite(_, declaration, _) = kind {
			declaration.reason.isBoundOutsideSendableFunction
		} else if case .declarationBoundOnCycleReentry = kind {
			true
		} else {
			false
		}
	}
}
