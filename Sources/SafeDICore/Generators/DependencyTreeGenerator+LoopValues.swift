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

extension DependencyTreeGenerator {
	/// Those of the app's roots `roots` for which `LoopValueWalk` shows that every type gets the value of the nearest type above it.
	///
	/// The fill findings judge what a library's signature says is lost on some way round a loop, and can't tell whether an app ever goes
	/// that way with another value. So before such an error is reported, the values are followed through the bodies that would be written.
	/// Only a run with such an error makes the bodies of the other modules, as each module's own run does, from the declarations that it sees.
	func rootsWhoseValuesAreRight(among roots: [Int], in bodies: TypeBodies, of declarations: TypeFactsModuleDeclarations, foreignSeamRoots: [TypeDescription: ScopeGenerator.SeamRoot?]) async throws -> Set<Int> {
		guard !roots.isEmpty else { return [] }
		var records = [BodySteps(of: bodies, in: declarations)]
		let librariesByModuleName = Dictionary(grouping: seams.foreignSeams.keys) { seams.foreignSeams[$0]?.declaringModule.moduleName }
		for (_, libraries) in librariesByModuleName.sorted(by: { ($0.key ?? "") < ($1.key ?? "") }) {
			guard let library = libraries.min(), let foreignSeam = seams.foreignSeams[library] else { continue }
			try await records.append(bodiesOfLibraries(ofModule: foreignSeam.declaringModule, declaring: Set(libraries), seeing: foreignSeam.visibleDeclarations(), calling: foreignSeamRoots).steps)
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

extension DependencyTreeGenerator.DependencyTreeGeneratorError.FillFinding {
	/// Whether the finding says that a loop hands a value on wrongly, which `LoopValueWalk` can show it doesn't.
	var isOfValueThatLoopWalkCanProveRight: Bool {
		guard case let .declarationBoundAfterSite(_, declaration, _) = kind, case .boundOutsideSendableFunction = declaration.reason else { return false }
		return true
	}
}
