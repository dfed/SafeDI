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

/// The types that a walk of a tree reaches through a library’s place whose name more than one module’s types fulfill
/// (`Instantiable.fulfillersToldApart`). A type counts once the walk has met both a library type of the type’s module and a
/// place that spells the name, in either order: a type that fulfills a name of no place met is built by nothing, and what it
/// needs is not the tree’s to provide. Where a tree leads to a type that this run doesn’t read, as Bazel’s rule leaves out the
/// modules beneath that declare nothing the run needs, the places beneath that type aren’t known, so every type counts.
struct FulfillersToldApart {
	// MARK: Internal

	/// The types of the modules met that fill a place that spells `name`, which the walk reaches.
	mutating func fulfillers(ofPlaceSpelling name: TypeDescription) -> [TypeDescription] {
		// Most trees tell no types apart, and this is asked for each type of every tree.
		fulfillersWaitingByName.isEmpty ? [] : fulfillersWaitingByName.removeValue(forKey: name) ?? []
	}

	/// The types of the modules met that fill a place that spells `name` and that the walk doesn’t reach, since nothing else
	/// fulfills the name and the place is only filled if available.
	mutating func fulfillers(ofPlaceLeftEmptySpelling name: TypeDescription) -> [TypeDescription] {
		namesOfPlacesLeftEmpty.insert(name)
		// The type may be one that this run doesn’t read, so what is beneath it isn’t known either.
		recordNameReachedOfNoTypeRead(name)
		return fulfillers(ofPlaceSpelling: name)
	}

	/// Records that the walk reached `name` and that this run reads no type that fulfills it.
	mutating func recordNameReachedOfNoTypeRead(_ name: TypeDescription) {
		namesReachedOfNoTypeRead.append(name)
	}

	/// Once everything else is reached: the types of the modules met that may fill a place beneath a type that this run doesn’t
	/// read, a type whose name none of those modules’ types fulfill.
	mutating func fulfillersOfPlacesNotRead() -> [TypeDescription] {
		guard !fulfillersWaitingByName.isEmpty else { return [] }
		mayHavePlacesNotRead = mayHavePlacesNotRead || namesReachedOfNoTypeRead.contains { !namesToldApart.contains($0) }
		namesReachedOfNoTypeRead.removeAll()
		guard mayHavePlacesNotRead else { return [] }
		defer { fulfillersWaitingByName.removeAll() }
		return fulfillersWaitingByName.values.flatMap(\.self)
	}

	/// The types of the module that declares `instantiable`, a type the walk met, that fill a place met before.
	/// - Parameter namesReached: The types the walk has reached so far, as the places that lead to them spell them.
	mutating func fulfillers(ofModuleDeclaring instantiable: Instantiable, namesReached: Set<TypeDescription>) -> [TypeDescription] {
		// One library type of a module is enough, since each names the same types.
		guard let fulfillersToldApart = instantiable.fulfillersToldApart, moduleNames.insert(instantiable.moduleName).inserted else { return [] }
		var fulfillers = [TypeDescription]()
		for (name, fulfiller) in fulfillersToldApart {
			namesToldApart.insert(name)
			if namesReached.contains(name) || namesOfPlacesLeftEmpty.contains(name) {
				fulfillers.append(fulfiller)
			} else {
				fulfillersWaitingByName[name, default: []].append(fulfiller)
			}
		}
		return fulfillers
	}

	// MARK: Private

	private var moduleNames = Set<String?>()
	private var namesOfPlacesLeftEmpty = Set<TypeDescription>()
	private var namesToldApart = Set<TypeDescription>()
	private var namesReachedOfNoTypeRead = [TypeDescription]()
	private var mayHavePlacesNotRead = false
	private var fulfillersWaitingByName = [TypeDescription: [TypeDescription]]()
}
