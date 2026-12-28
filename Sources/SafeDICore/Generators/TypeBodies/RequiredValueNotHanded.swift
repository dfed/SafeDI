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

extension TypeBodies {
	/// The required receives of the module's types that a library type's place would hand `nil`, each once for each library
	/// type, in source order.
	///
	/// A library type builds some of a place again inside a `@Sendable` function, whose builder takes only what is known
	/// there, and the module's types beneath it may read more. Whether the library ever makes that read isn't told here: the
	/// parameter for it can't be `nil`, so the code would not compile.
	///
	/// The work is one look at each value that a root reads from above. What beneath the root reads one that is missing is
	/// looked for only where one is: each body once for each such value and each library type.
	func requiredValuesNotHanded() -> [RequiredValueNotHanded] {
		var toVisit = roots.flatMap { root in
			bodies[root].rows.enumerated().filter { $0.element.isRequired && values[Int($0.element.value)].level == nil }.map { RowRead(body: root, row: $0.offset, place: nil) }
		}
		var visited = Set(toVisit)
		var valuesNotHanded = Set<RequiredValueNotHanded>()
		var steps = roots.reduce(0) { $0 + bodies[$1].rows.count }
		while let row = toVisit.popLast() {
			let body = bodies[row.body]
			let answer = TypeBody.Answer.row(Int32(row.row))
			let place = if case let .level(key) = body.kind {
				LibraryPlace(libraryType: key.seamType, instantiatedType: key.holeType.instantiatedType)
			} else {
				row.place
			}
			steps += body.reads.count
			if let place {
				for read in body.reads where read.answer == answer && read.isRequired {
					let dependency = body.scope.instantiable.dependencies[Int(read.dependency)]
					valuesNotHanded.insert(RequiredValueNotHanded(
						property: dependency.property,
						readerType: body.scope.instantiable.concreteInstantiable,
						location: dependency.declarationLocation,
						libraryType: place.libraryType,
						libraryModuleName: instantiables[place.libraryType]?.moduleName,
						instantiatedType: place.instantiatedType,
					))
				}
			}
			for call in body.calls {
				steps += call.answers.count
				for (position, handed) in call.answers.enumerated() where handed == answer && bodies[Int(call.body)].rows[position].isRequired {
					let next = RowRead(body: Int(call.body), row: position, place: place)
					if visited.insert(next).inserted {
						toVisit.append(next)
					}
				}
			}
		}
		GenerationWork.record(steps, by: .answeringReadsFromAbove)
		return valuesNotHanded.sorted { SourceDiagnostic.precedesInSourceOrder($0.sourceDiagnostics[0], $1.sourceDiagnostics[0]) }
	}

	/// The places of one type that a library type leaves open.
	private struct LibraryPlace: Hashable {
		let libraryType: TypeDescription
		let instantiatedType: TypeDescription
	}

	/// A value that a body reads from above, and the place that the body builds or stands beneath, if any.
	private struct RowRead: Hashable {
		let body: Int
		let row: Int
		let place: LibraryPlace?
	}
}

/// A required receive beneath a library type's place that the module's code would hand `nil`.
struct RequiredValueNotHanded: Hashable, SourceLocatedError {
	let property: Property
	let readerType: TypeDescription
	let location: Dependency.DeclarationLocation?
	/// The library type that leaves the place open.
	let libraryType: TypeDescription
	let libraryModuleName: String?
	/// The type that the place instantiates.
	let instantiatedType: TypeDescription

	var sourceDiagnostics: [SourceDiagnostic] {
		let label = property.label
		return [SourceDiagnostic(
			severity: .error,
			location: location,
			message: "`\(readerType.asSource)` receives `\(property.asSource)`, which SafeDI cannot hand to every `\(instantiatedType.asSource)` in `\(libraryType.asSource)`’s dependency tree: the tree also leads there from inside a `@Sendable` function, which knows no `\(label)` from outside it. To fix this, receive it on `\(readerType.asSource)` only if available, with `@\(Dependency.Source.receivedRawValue)(onlyIfAvailable: true) let \((property.typeDescription.isOptional ? property : property.asOptionalProperty).asSource)`, or \(SeamAccessExplanation.fulfillRemedy(fulfilling: instantiatedType, seamModuleName: libraryModuleName, effect: .seamTreeBuildsIt(libraryType))).",
		)]
	}
}
