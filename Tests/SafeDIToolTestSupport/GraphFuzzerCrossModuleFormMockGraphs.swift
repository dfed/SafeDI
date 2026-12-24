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

// MARK: - Cross-module matrix: FormMock

extension GraphFuzzerCrossModuleFormMock {
	/// The properties the apps' classes declare, one a line (`attribute#label#type`, and `#` and the initializer's parameter
	/// type where it differs), numbered from 0.
	static let propertyTable = """
	@Forwarded#leaf#LazilyInstantiated<Leaf?>
	@Instantiated#need#any Need
	@Instantiated#panelBuilder#Instantiator<Panel>
	@Received(onlyIfAvailable: true)#leaf#Leaf?
	@Received(onlyIfAvailable: true)#leaf#LazilyInstantiated<Leaf?>?
	@Instantiated#row#Row
	@Instantiated#cell#Cell
	@Instantiated#screenBuilder#Instantiator<Screen>
	@Received(onlyIfAvailable: true)#leaf#LazilyInstantiated<Leaf>?
	@Received(onlyIfAvailable: true)#leaf#SendableLazilyInstantiated<Leaf>?
	@Received(onlyIfAvailable: true)#leaf#SendableLazilyInstantiated<Leaf?>?
	@Received(onlyIfAvailable: true)#leaf#Instantiator<Leaf>?
	@Received(onlyIfAvailable: true)#leaf#SendableInstantiator<Leaf>?
	@Forwarded#leaf#Leaf
	@Instantiated#leaf#Leaf
	@Forwarded#leaf#Leaf?
	@Forwarded#leaf#LazilyInstantiated<Leaf>
	@Instantiated#leaf#LazilyInstantiated<Leaf>
	@Forwarded#leaf#SendableLazilyInstantiated<Leaf>
	@Instantiated#leaf#SendableLazilyInstantiated<Leaf>
	@Forwarded#leaf#SendableLazilyInstantiated<Leaf?>
	@Forwarded#leaf#Instantiator<Leaf>
	@Instantiated#leaf#Instantiator<Leaf>
	@Forwarded#leaf#SendableInstantiator<Leaf>
	@Instantiated#leaf#SendableInstantiator<Leaf>
	"""

	/// The declarations the apps hold, one a line, numbered from 0: `M~module~imports~sees`, which begins a module;
	/// `C~arguments~name~conformances~access~properties`, an `@Instantiable` final class whose properties are numbers of
	/// `propertyTable`; `R~text`, any other declaration as the test matrix wrote it, its line breaks spelled `^`.
	static let declarationTable = """
	M~Base~~
	R~public protocol Need: Sendable {}
	C~~Leaf~Instantiable, @unchecked Sendable~public~
	C~~Panel~Instantiable, @unchecked Sendable~public~0,1
	M~Feature~Base~
	C~generateDependencyTree: true, generateMock: .public~Screen~Instantiable, @unchecked Sendable~~2
	M~App~Base Feature~Feature
	C~~Row~Instantiable, @unchecked Sendable~public~3
	C~~Cell~Instantiable, @unchecked Sendable~public~4
	C~fulfillingAdditionalTypes: [Need.self]~Provider~Instantiable, Need, @unchecked Sendable~public~5,6
	C~generateMock: true~Root~Instantiable, @unchecked Sendable~public~7
	C~fulfillingAdditionalTypes: [Need.self]~Provider~Instantiable, Need, @unchecked Sendable~public~3,6
	C~fulfillingAdditionalTypes: [Need.self]~Provider~Instantiable, Need, @unchecked Sendable~public~5
	C~generateMock: .public~Root~Instantiable, @unchecked Sendable~public~7
	C~generateMock: .public~Screen~Instantiable, @unchecked Sendable~~2
	C~fulfillingAdditionalTypes: [Need.self]~Provider~Instantiable, Need, @unchecked Sendable~public~3,7
	C~~Row~Instantiable, @unchecked Sendable~public~8
	C~fulfillingAdditionalTypes: [Need.self]~Provider~Instantiable, Need, @unchecked Sendable~public~8,6,7
	C~fulfillingAdditionalTypes: [Need.self]~Provider~Instantiable, Need, @unchecked Sendable~public~5,7
	C~fulfillingAdditionalTypes: [Need.self]~Provider~Instantiable, Need, @unchecked Sendable~public~9,6
	C~fulfillingAdditionalTypes: [Need.self]~Provider~Instantiable, Need, @unchecked Sendable~public~9,7
	C~~Row~Instantiable, @unchecked Sendable~public~9
	C~fulfillingAdditionalTypes: [Need.self]~Provider~Instantiable, Need, @unchecked Sendable~public~5,6,7
	C~fulfillingAdditionalTypes: [Need.self]~Provider~Instantiable, Need, @unchecked Sendable~public~10,6
	C~~Row~Instantiable, @unchecked Sendable~public~10
	C~fulfillingAdditionalTypes: [Need.self]~Provider~Instantiable, Need, @unchecked Sendable~public~10,7
	C~fulfillingAdditionalTypes: [Need.self]~Provider~Instantiable, Need, @unchecked Sendable~public~10
	C~~Row~Instantiable, @unchecked Sendable~public~11
	C~fulfillingAdditionalTypes: [Need.self]~Provider~Instantiable, Need, @unchecked Sendable~public~11,7
	C~fulfillingAdditionalTypes: [Need.self]~Provider~Instantiable, Need, @unchecked Sendable~public~11
	C~~Row~Instantiable, @unchecked Sendable~public~12
	C~fulfillingAdditionalTypes: [Need.self]~Provider~Instantiable, Need, @unchecked Sendable~public~12
	C~fulfillingAdditionalTypes: [Need.self]~Provider~Instantiable, Need, @unchecked Sendable~public~12,6,7
	C~~Panel~Instantiable, @unchecked Sendable~public~13,1
	C~~Cell~Instantiable, @unchecked Sendable~public~3
	C~~Panel~Instantiable, @unchecked Sendable~public~14,1
	C~~Row~Instantiable, @unchecked Sendable~public~4
	C~~Panel~Instantiable, @unchecked Sendable~public~15,1
	C~~Panel~Instantiable, @unchecked Sendable~public~16,1
	C~~Cell~Instantiable, @unchecked Sendable~public~8
	C~~Panel~Instantiable, @unchecked Sendable~public~17,1
	C~~Panel~Instantiable, @unchecked Sendable~public~18,1
	C~~Cell~Instantiable, @unchecked Sendable~public~9
	C~~Panel~Instantiable, @unchecked Sendable~public~19,1
	C~~Panel~Instantiable, @unchecked Sendable~public~20,1
	C~~Cell~Instantiable, @unchecked Sendable~public~10
	C~fulfillingAdditionalTypes: [Need.self]~Provider~Instantiable, Need, @unchecked Sendable~public~8
	C~fulfillingAdditionalTypes: [Need.self]~Provider~Instantiable, Need, @unchecked Sendable~public~8,7
	C~fulfillingAdditionalTypes: [Need.self]~Provider~Instantiable, Need, @unchecked Sendable~public~4
	C~fulfillingAdditionalTypes: [Need.self]~Provider~Instantiable, Need, @unchecked Sendable~public~4,6
	C~fulfillingAdditionalTypes: [Need.self]~Provider~Instantiable, Need, @unchecked Sendable~public~4,7
	C~fulfillingAdditionalTypes: [Need.self]~Provider~Instantiable, Need, @unchecked Sendable~public~9
	C~fulfillingAdditionalTypes: [Need.self]~Provider~Instantiable, Need, @unchecked Sendable~public~11,6,7
	C~~Panel~Instantiable, @unchecked Sendable~public~21,1
	C~~Cell~Instantiable, @unchecked Sendable~public~11
	C~~Panel~Instantiable, @unchecked Sendable~public~22,1
	C~~Panel~Instantiable, @unchecked Sendable~public~23,1
	C~~Cell~Instantiable, @unchecked Sendable~public~12
	C~~Panel~Instantiable, @unchecked Sendable~public~24,1
	C~fulfillingAdditionalTypes: [Need.self]~Provider~Instantiable, Need, @unchecked Sendable~public~3
	C~fulfillingAdditionalTypes: [Need.self]~Provider~Instantiable, Need, @unchecked Sendable~public~3,6,7
	C~fulfillingAdditionalTypes: [Need.self]~Provider~Instantiable, Need, @unchecked Sendable~public~8,6
	C~fulfillingAdditionalTypes: [Need.self]~Provider~Instantiable, Need, @unchecked Sendable~public~9,6,7
	C~fulfillingAdditionalTypes: [Need.self]~Provider~Instantiable, Need, @unchecked Sendable~public~10,6,7
	C~fulfillingAdditionalTypes: [Need.self]~Provider~Instantiable, Need, @unchecked Sendable~public~11,6
	C~fulfillingAdditionalTypes: [Need.self]~Provider~Instantiable, Need, @unchecked Sendable~public~12,6
	C~fulfillingAdditionalTypes: [Need.self]~Provider~Instantiable, Need, @unchecked Sendable~public~12,7
	C~fulfillingAdditionalTypes: [Need.self]~Provider~Instantiable, Need, @unchecked Sendable~public~4,6,7
	"""

	/// The apps, one a line: the numbers of their declarations in `declarationTable`, in order. A line's index is its seed.
	/// The first 120 hold every pair of values each of the matrix's kits gives its apps; the rest follow in the set's order. A
	/// new app goes at the end, so that the seeds of the others stay.
	static let list = """
	0 1 2 3 4 5 6 7 8 9 10
	0 1 2 3 4 5 6 8 11 10
	0 1 2 3 4 5 6 7 12 13
	0 1 2 3 4 14 6 15 10
	0 1 2 3 4 5 6 16 8 9 10
	0 1 2 3 4 5 6 8 17 10
	0 1 2 3 4 14 6 16 18 13
	0 1 2 3 4 5 6 8 19 10
	0 1 2 3 4 5 6 20 10
	0 1 2 3 4 14 6 21 8 22 13
	0 1 2 3 4 5 6 8 23 10
	0 1 2 3 4 5 6 24 8 22 10
	0 1 2 3 4 5 6 25 10
	0 1 2 3 4 14 6 26 13
	0 1 2 3 4 14 6 24 18 13
	0 1 2 3 4 5 6 27 8 9 10
	0 1 2 3 4 5 6 28 10
	0 1 2 3 4 14 6 29 13
	0 1 2 3 4 5 6 30 8 9 10
	0 1 2 3 4 5 6 31 13
	0 1 2 3 4 14 6 8 32 13
	0 1 2 33 4 5 6 7 34 9 10
	0 1 2 33 4 14 6 7 34 9 10
	0 1 2 35 4 5 6 7 34 9 13
	0 1 2 33 4 5 6 16 34 9 13
	0 1 2 33 4 14 6 16 34 9 10
	0 1 2 35 4 5 6 16 34 9 10
	0 1 2 33 4 5 6 36 34 9 13
	0 1 2 33 4 14 6 36 34 9 10
	0 1 2 35 4 5 6 36 34 9 10
	0 1 2 33 4 5 6 21 34 9 10
	0 1 2 33 4 5 6 21 34 9 13
	0 1 2 35 4 14 6 21 34 9 10
	0 1 2 33 4 14 6 24 34 9 10
	0 1 2 35 4 5 6 24 34 9 13
	0 1 2 33 4 5 6 27 34 9 10
	0 1 2 33 4 14 6 27 34 9 10
	0 1 2 35 4 5 6 27 34 9 13
	0 1 2 33 4 5 6 30 34 9 10
	0 1 2 33 4 14 6 30 34 9 10
	0 1 2 35 4 5 6 30 34 9 13
	0 1 2 37 4 5 6 7 34 9 10
	0 1 2 37 4 5 6 7 34 9 13
	0 1 2 37 4 14 6 7 34 9 10
	0 1 2 37 4 5 6 16 34 9 10
	0 1 2 37 4 5 6 16 34 9 13
	0 1 2 37 4 5 6 36 34 9 10
	0 1 2 37 4 5 6 21 34 9 13
	0 1 2 37 4 14 6 21 34 9 10
	0 1 2 37 4 5 6 24 34 9 10
	0 1 2 37 4 5 6 27 34 9 10
	0 1 2 37 4 5 6 30 34 9 10
	0 1 2 38 4 5 6 7 39 9 13
	0 1 2 40 4 14 6 7 39 9 10
	0 1 2 38 4 5 6 36 39 9 10
	0 1 2 40 4 14 6 36 39 9 10
	0 1 2 38 4 5 6 21 39 9 10
	0 1 2 40 4 5 6 21 39 9 13
	0 1 2 38 4 5 6 24 39 9 10
	0 1 2 40 4 5 6 24 39 9 13
	0 1 2 38 4 14 6 27 39 9 10
	0 1 2 40 4 5 6 27 39 9 13
	0 1 2 38 4 5 6 30 39 9 10
	0 1 2 40 4 5 6 30 39 9 13
	0 1 2 41 4 5 6 7 42 9 10
	0 1 2 43 4 5 6 7 42 9 13
	0 1 2 41 4 14 6 16 42 9 10
	0 1 2 43 4 5 6 16 42 9 13
	0 1 2 41 4 5 6 36 42 9 10
	0 1 2 43 4 5 6 36 42 9 13
	0 1 2 41 4 5 6 24 42 9 10
	0 1 2 43 4 5 6 24 42 9 13
	0 1 2 41 4 5 6 27 42 9 10
	0 1 2 43 4 5 6 27 42 9 13
	0 1 2 41 4 5 6 30 42 9 13
	0 1 2 43 4 14 6 30 42 9 10
	0 1 2 44 4 5 6 7 45 22 10
	0 1 2 44 4 5 6 7 18 13
	0 1 2 44 4 14 6 45 11 13
	0 1 2 44 4 5 6 16 45 9 10
	0 1 2 44 4 5 6 46 10
	0 1 2 44 4 14 6 47 13
	0 1 2 44 4 5 6 48 10
	0 1 2 44 4 5 6 36 18 10
	0 1 2 44 4 14 6 45 49 10
	0 1 2 44 4 14 6 50 13
	0 1 2 44 4 5 6 21 45 9 10
	0 1 2 44 4 5 6 21 18 10
	0 1 2 44 4 14 6 51 13
	0 1 2 44 4 5 6 27 12 10
	0 1 2 44 4 5 6 27 45 22 10
	0 1 2 44 4 14 6 45 52 13
	0 1 2 44 4 5 6 30 12 10
	0 1 2 44 4 5 6 45 32 10
	0 1 2 44 4 14 6 30 18 13
	0 1 2 53 4 14 6 7 54 9 10
	0 1 2 55 4 5 6 7 54 9 13
	0 1 2 53 4 5 6 16 54 9 10
	0 1 2 53 4 5 6 16 54 9 13
	0 1 2 55 4 14 6 16 54 9 10
	0 1 2 53 4 5 6 36 54 9 10
	0 1 2 55 4 5 6 36 54 9 13
	0 1 2 53 4 14 6 21 54 9 10
	0 1 2 55 4 5 6 21 54 9 13
	0 1 2 53 4 5 6 24 54 9 10
	0 1 2 55 4 14 6 24 54 9 10
	0 1 2 53 4 5 6 30 54 9 10
	0 1 2 55 4 5 6 30 54 9 13
	0 1 2 56 4 5 6 7 57 9 13
	0 1 2 56 4 14 6 7 57 9 10
	0 1 2 56 4 5 6 16 57 9 10
	0 1 2 58 4 5 6 16 57 9 13
	0 1 2 56 4 14 6 36 57 9 10
	0 1 2 58 4 5 6 36 57 9 13
	0 1 2 56 4 5 6 21 57 9 10
	0 1 2 58 4 5 6 21 57 9 13
	0 1 2 56 4 5 6 24 57 9 10
	0 1 2 58 4 5 6 24 57 9 13
	0 1 2 56 4 5 6 27 57 9 10
	0 1 2 58 4 14 6 27 57 9 10
	0 1 2 3 4 5 6 7 12 10
	0 1 2 3 4 5 6 59 10
	0 1 2 3 4 5 6 7 8 22 10
	0 1 2 3 4 5 6 8 60 10
	0 1 2 3 4 5 6 7 18 10
	0 1 2 3 4 5 6 15 10
	0 1 2 3 4 5 6 7 8 9 13
	0 1 2 3 4 5 6 8 11 13
	0 1 2 3 4 5 6 59 13
	0 1 2 3 4 5 6 7 8 22 13
	0 1 2 3 4 5 6 8 60 13
	0 1 2 3 4 5 6 7 18 13
	0 1 2 3 4 5 6 15 13
	0 1 2 3 4 14 6 7 8 9 10
	0 1 2 3 4 14 6 8 11 10
	0 1 2 3 4 14 6 7 12 10
	0 1 2 3 4 14 6 59 10
	0 1 2 3 4 14 6 7 8 22 10
	0 1 2 3 4 14 6 8 60 10
	0 1 2 3 4 14 6 7 18 10
	0 1 2 3 4 14 6 7 8 9 13
	0 1 2 3 4 14 6 8 11 13
	0 1 2 3 4 14 6 7 12 13
	0 1 2 3 4 14 6 59 13
	0 1 2 3 4 14 6 7 8 22 13
	0 1 2 3 4 14 6 8 60 13
	0 1 2 3 4 14 6 7 18 13
	0 1 2 3 4 14 6 15 13
	0 1 2 3 4 5 6 8 61 10
	0 1 2 3 4 5 6 16 12 10
	0 1 2 3 4 5 6 46 10
	0 1 2 3 4 5 6 16 8 22 10
	0 1 2 3 4 5 6 16 18 10
	0 1 2 3 4 5 6 47 10
	0 1 2 3 4 5 6 16 8 9 13
	0 1 2 3 4 5 6 8 61 13
	0 1 2 3 4 5 6 16 12 13
	0 1 2 3 4 5 6 46 13
	0 1 2 3 4 5 6 16 8 22 13
	0 1 2 3 4 5 6 8 17 13
	0 1 2 3 4 5 6 16 18 13
	0 1 2 3 4 5 6 47 13
	0 1 2 3 4 14 6 16 8 9 10
	0 1 2 3 4 14 6 8 61 10
	0 1 2 3 4 14 6 16 12 10
	0 1 2 3 4 14 6 46 10
	0 1 2 3 4 14 6 16 8 22 10
	0 1 2 3 4 14 6 8 17 10
	0 1 2 3 4 14 6 16 18 10
	0 1 2 3 4 14 6 47 10
	0 1 2 3 4 14 6 16 8 9 13
	0 1 2 3 4 14 6 8 61 13
	0 1 2 3 4 14 6 16 12 13
	0 1 2 3 4 14 6 46 13
	0 1 2 3 4 14 6 16 8 22 13
	0 1 2 3 4 14 6 8 17 13
	0 1 2 3 4 14 6 47 13
	0 1 2 3 4 5 6 21 8 9 10
	0 1 2 3 4 5 6 21 12 10
	0 1 2 3 4 5 6 51 10
	0 1 2 3 4 5 6 21 8 22 10
	0 1 2 3 4 5 6 8 62 10
	0 1 2 3 4 5 6 21 18 10
	0 1 2 3 4 5 6 21 8 9 13
	0 1 2 3 4 5 6 8 19 13
	0 1 2 3 4 5 6 21 12 13
	0 1 2 3 4 5 6 51 13
	0 1 2 3 4 5 6 21 8 22 13
	0 1 2 3 4 5 6 8 62 13
	0 1 2 3 4 5 6 21 18 13
	0 1 2 3 4 5 6 20 13
	0 1 2 3 4 14 6 21 8 9 10
	0 1 2 3 4 14 6 8 19 10
	0 1 2 3 4 14 6 21 12 10
	0 1 2 3 4 14 6 51 10
	0 1 2 3 4 14 6 21 8 22 10
	0 1 2 3 4 14 6 8 62 10
	0 1 2 3 4 14 6 21 18 10
	0 1 2 3 4 14 6 20 10
	0 1 2 3 4 14 6 21 8 9 13
	0 1 2 3 4 14 6 8 19 13
	0 1 2 3 4 14 6 21 12 13
	0 1 2 3 4 14 6 51 13
	0 1 2 3 4 14 6 8 62 13
	0 1 2 3 4 14 6 21 18 13
	0 1 2 3 4 14 6 20 13
	0 1 2 3 4 5 6 24 8 9 10
	0 1 2 3 4 5 6 24 12 10
	0 1 2 3 4 5 6 26 10
	0 1 2 3 4 5 6 8 63 10
	0 1 2 3 4 5 6 24 18 10
	0 1 2 3 4 5 6 24 8 9 13
	0 1 2 3 4 5 6 8 23 13
	0 1 2 3 4 5 6 24 12 13
	0 1 2 3 4 5 6 26 13
	0 1 2 3 4 5 6 24 8 22 13
	0 1 2 3 4 5 6 8 63 13
	0 1 2 3 4 5 6 24 18 13
	0 1 2 3 4 5 6 25 13
	0 1 2 3 4 14 6 24 8 9 10
	0 1 2 3 4 14 6 8 23 10
	0 1 2 3 4 14 6 24 12 10
	0 1 2 3 4 14 6 26 10
	0 1 2 3 4 14 6 24 8 22 10
	0 1 2 3 4 14 6 8 63 10
	0 1 2 3 4 14 6 24 18 10
	0 1 2 3 4 14 6 25 10
	0 1 2 3 4 14 6 24 8 9 13
	0 1 2 3 4 14 6 8 23 13
	0 1 2 3 4 14 6 24 12 13
	0 1 2 3 4 14 6 24 8 22 13
	0 1 2 3 4 14 6 8 63 13
	0 1 2 3 4 14 6 25 13
	0 1 2 3 4 5 6 8 64 10
	0 1 2 3 4 5 6 27 12 10
	0 1 2 3 4 5 6 29 10
	0 1 2 3 4 5 6 27 8 22 10
	0 1 2 3 4 5 6 8 52 10
	0 1 2 3 4 5 6 27 18 10
	0 1 2 3 4 5 6 27 8 9 13
	0 1 2 3 4 5 6 8 64 13
	0 1 2 3 4 5 6 27 12 13
	0 1 2 3 4 5 6 29 13
	0 1 2 3 4 5 6 27 8 22 13
	0 1 2 3 4 5 6 8 52 13
	0 1 2 3 4 5 6 27 18 13
	0 1 2 3 4 5 6 28 13
	0 1 2 3 4 14 6 27 8 9 10
	0 1 2 3 4 14 6 8 64 10
	0 1 2 3 4 14 6 27 12 10
	0 1 2 3 4 14 6 29 10
	0 1 2 3 4 14 6 27 8 22 10
	0 1 2 3 4 14 6 8 52 10
	0 1 2 3 4 14 6 27 18 10
	0 1 2 3 4 14 6 28 10
	0 1 2 3 4 14 6 27 8 9 13
	0 1 2 3 4 14 6 8 64 13
	0 1 2 3 4 14 6 27 12 13
	0 1 2 3 4 14 6 27 8 22 13
	0 1 2 3 4 14 6 8 52 13
	0 1 2 3 4 14 6 27 18 13
	0 1 2 3 4 14 6 28 13
	0 1 2 3 4 5 6 8 65 10
	0 1 2 3 4 5 6 30 12 10
	0 1 2 3 4 5 6 31 10
	0 1 2 3 4 5 6 30 8 22 10
	0 1 2 3 4 5 6 8 32 10
	0 1 2 3 4 5 6 30 18 10
	0 1 2 3 4 5 6 66 10
	0 1 2 3 4 5 6 30 8 9 13
	0 1 2 3 4 5 6 8 65 13
	0 1 2 3 4 5 6 30 12 13
	0 1 2 3 4 5 6 30 8 22 13
	0 1 2 3 4 5 6 8 32 13
	0 1 2 3 4 5 6 30 18 13
	0 1 2 3 4 5 6 66 13
	0 1 2 3 4 14 6 30 8 9 10
	0 1 2 3 4 14 6 8 65 10
	0 1 2 3 4 14 6 30 12 10
	0 1 2 3 4 14 6 31 10
	0 1 2 3 4 14 6 30 8 22 10
	0 1 2 3 4 14 6 8 32 10
	0 1 2 3 4 14 6 30 18 10
	0 1 2 3 4 14 6 66 10
	0 1 2 3 4 14 6 30 8 9 13
	0 1 2 3 4 14 6 8 65 13
	0 1 2 3 4 14 6 30 12 13
	0 1 2 3 4 14 6 31 13
	0 1 2 3 4 14 6 30 8 22 13
	0 1 2 3 4 14 6 30 18 13
	0 1 2 3 4 14 6 66 13
	0 1 2 33 4 5 6 7 34 9 13
	0 1 2 35 4 5 6 7 34 9 10
	0 1 2 35 4 14 6 7 34 9 10
	0 1 2 33 4 5 6 16 34 9 10
	0 1 2 35 4 5 6 16 34 9 13
	0 1 2 35 4 14 6 16 34 9 10
	0 1 2 33 4 5 6 36 34 9 10
	0 1 2 35 4 5 6 36 34 9 13
	0 1 2 35 4 14 6 36 34 9 10
	0 1 2 33 4 14 6 21 34 9 10
	0 1 2 35 4 5 6 21 34 9 10
	0 1 2 35 4 5 6 21 34 9 13
	0 1 2 33 4 5 6 24 34 9 10
	0 1 2 33 4 5 6 24 34 9 13
	0 1 2 35 4 5 6 24 34 9 10
	0 1 2 35 4 14 6 24 34 9 10
	0 1 2 33 4 5 6 27 34 9 13
	0 1 2 35 4 5 6 27 34 9 10
	0 1 2 35 4 14 6 27 34 9 10
	0 1 2 33 4 5 6 30 34 9 13
	0 1 2 35 4 5 6 30 34 9 10
	0 1 2 35 4 14 6 30 34 9 10
	0 1 2 37 4 14 6 16 34 9 10
	0 1 2 37 4 5 6 36 34 9 13
	0 1 2 37 4 14 6 36 34 9 10
	0 1 2 37 4 5 6 21 34 9 10
	0 1 2 37 4 5 6 24 34 9 13
	0 1 2 37 4 14 6 24 34 9 10
	0 1 2 37 4 5 6 27 34 9 13
	0 1 2 37 4 14 6 27 34 9 10
	0 1 2 37 4 5 6 30 34 9 13
	0 1 2 37 4 14 6 30 34 9 10
	0 1 2 38 4 5 6 7 39 9 10
	0 1 2 38 4 14 6 7 39 9 10
	0 1 2 40 4 5 6 7 39 9 10
	0 1 2 40 4 5 6 7 39 9 13
	0 1 2 38 4 5 6 36 39 9 13
	0 1 2 38 4 14 6 36 39 9 10
	0 1 2 40 4 5 6 36 39 9 10
	0 1 2 40 4 5 6 36 39 9 13
	0 1 2 38 4 5 6 21 39 9 13
	0 1 2 38 4 14 6 21 39 9 10
	0 1 2 40 4 5 6 21 39 9 10
	0 1 2 40 4 14 6 21 39 9 10
	0 1 2 38 4 5 6 24 39 9 13
	0 1 2 38 4 14 6 24 39 9 10
	0 1 2 40 4 5 6 24 39 9 10
	0 1 2 40 4 14 6 24 39 9 10
	0 1 2 38 4 5 6 27 39 9 10
	0 1 2 38 4 5 6 27 39 9 13
	0 1 2 40 4 5 6 27 39 9 10
	0 1 2 40 4 14 6 27 39 9 10
	0 1 2 38 4 5 6 30 39 9 13
	0 1 2 38 4 14 6 30 39 9 10
	0 1 2 40 4 5 6 30 39 9 10
	0 1 2 40 4 14 6 30 39 9 10
	0 1 2 41 4 5 6 7 42 9 13
	0 1 2 41 4 14 6 7 42 9 10
	0 1 2 43 4 5 6 7 42 9 10
	0 1 2 43 4 14 6 7 42 9 10
	0 1 2 41 4 5 6 16 42 9 10
	0 1 2 41 4 5 6 16 42 9 13
	0 1 2 43 4 5 6 16 42 9 10
	0 1 2 43 4 14 6 16 42 9 10
	0 1 2 41 4 5 6 36 42 9 13
	0 1 2 41 4 14 6 36 42 9 10
	0 1 2 43 4 5 6 36 42 9 10
	0 1 2 43 4 14 6 36 42 9 10
	0 1 2 41 4 5 6 24 42 9 13
	0 1 2 41 4 14 6 24 42 9 10
	0 1 2 43 4 5 6 24 42 9 10
	0 1 2 43 4 14 6 24 42 9 10
	0 1 2 41 4 5 6 27 42 9 13
	0 1 2 41 4 14 6 27 42 9 10
	0 1 2 43 4 5 6 27 42 9 10
	0 1 2 43 4 14 6 27 42 9 10
	0 1 2 41 4 5 6 30 42 9 10
	0 1 2 41 4 14 6 30 42 9 10
	0 1 2 43 4 5 6 30 42 9 10
	0 1 2 43 4 5 6 30 42 9 13
	0 1 2 44 4 5 6 7 45 9 10
	0 1 2 44 4 5 6 45 11 10
	0 1 2 44 4 5 6 7 12 10
	0 1 2 44 4 5 6 59 10
	0 1 2 44 4 5 6 45 60 10
	0 1 2 44 4 5 6 7 18 10
	0 1 2 44 4 5 6 15 10
	0 1 2 44 4 5 6 7 45 9 13
	0 1 2 44 4 5 6 45 11 13
	0 1 2 44 4 5 6 7 12 13
	0 1 2 44 4 5 6 59 13
	0 1 2 44 4 5 6 7 45 22 13
	0 1 2 44 4 5 6 45 60 13
	0 1 2 44 4 5 6 15 13
	0 1 2 44 4 14 6 7 45 9 10
	0 1 2 44 4 14 6 45 11 10
	0 1 2 44 4 14 6 7 12 10
	0 1 2 44 4 14 6 59 10
	0 1 2 44 4 14 6 7 45 22 10
	0 1 2 44 4 14 6 45 60 10
	0 1 2 44 4 14 6 7 18 10
	0 1 2 44 4 14 6 15 10
	0 1 2 44 4 14 6 7 45 9 13
	0 1 2 44 4 14 6 7 12 13
	0 1 2 44 4 14 6 59 13
	0 1 2 44 4 14 6 7 45 22 13
	0 1 2 44 4 14 6 45 60 13
	0 1 2 44 4 14 6 7 18 13
	0 1 2 44 4 14 6 15 13
	0 1 2 44 4 5 6 45 61 10
	0 1 2 44 4 5 6 16 12 10
	0 1 2 44 4 5 6 16 45 22 10
	0 1 2 44 4 5 6 45 17 10
	0 1 2 44 4 5 6 16 18 10
	0 1 2 44 4 5 6 47 10
	0 1 2 44 4 5 6 16 45 9 13
	0 1 2 44 4 5 6 45 61 13
	0 1 2 44 4 5 6 16 12 13
	0 1 2 44 4 5 6 46 13
	0 1 2 44 4 5 6 16 45 22 13
	0 1 2 44 4 5 6 45 17 13
	0 1 2 44 4 5 6 16 18 13
	0 1 2 44 4 5 6 47 13
	0 1 2 44 4 14 6 16 45 9 10
	0 1 2 44 4 14 6 45 61 10
	0 1 2 44 4 14 6 16 12 10
	0 1 2 44 4 14 6 46 10
	0 1 2 44 4 14 6 16 45 22 10
	0 1 2 44 4 14 6 45 17 10
	0 1 2 44 4 14 6 16 18 10
	0 1 2 44 4 14 6 47 10
	0 1 2 44 4 14 6 16 45 9 13
	0 1 2 44 4 14 6 45 61 13
	0 1 2 44 4 14 6 16 12 13
	0 1 2 44 4 14 6 46 13
	0 1 2 44 4 14 6 16 45 22 13
	0 1 2 44 4 14 6 45 17 13
	0 1 2 44 4 14 6 16 18 13
	0 1 2 44 4 5 6 36 45 9 10
	0 1 2 44 4 5 6 45 49 10
	0 1 2 44 4 5 6 36 12 10
	0 1 2 44 4 5 6 36 45 22 10
	0 1 2 44 4 5 6 45 67 10
	0 1 2 44 4 5 6 50 10
	0 1 2 44 4 5 6 36 45 9 13
	0 1 2 44 4 5 6 45 49 13
	0 1 2 44 4 5 6 36 12 13
	0 1 2 44 4 5 6 48 13
	0 1 2 44 4 5 6 36 45 22 13
	0 1 2 44 4 5 6 45 67 13
	0 1 2 44 4 5 6 36 18 13
	0 1 2 44 4 5 6 50 13
	0 1 2 44 4 14 6 36 45 9 10
	0 1 2 44 4 14 6 36 12 10
	0 1 2 44 4 14 6 48 10
	0 1 2 44 4 14 6 36 45 22 10
	0 1 2 44 4 14 6 45 67 10
	0 1 2 44 4 14 6 36 18 10
	0 1 2 44 4 14 6 50 10
	0 1 2 44 4 14 6 36 45 9 13
	0 1 2 44 4 14 6 45 49 13
	0 1 2 44 4 14 6 36 12 13
	0 1 2 44 4 14 6 48 13
	0 1 2 44 4 14 6 36 45 22 13
	0 1 2 44 4 14 6 45 67 13
	0 1 2 44 4 14 6 36 18 13
	0 1 2 44 4 5 6 45 19 10
	0 1 2 44 4 5 6 21 12 10
	0 1 2 44 4 5 6 51 10
	0 1 2 44 4 5 6 21 45 22 10
	0 1 2 44 4 5 6 45 62 10
	0 1 2 44 4 5 6 20 10
	0 1 2 44 4 5 6 21 45 9 13
	0 1 2 44 4 5 6 45 19 13
	0 1 2 44 4 5 6 21 12 13
	0 1 2 44 4 5 6 51 13
	0 1 2 44 4 5 6 21 45 22 13
	0 1 2 44 4 5 6 45 62 13
	0 1 2 44 4 5 6 21 18 13
	0 1 2 44 4 5 6 20 13
	0 1 2 44 4 14 6 21 45 9 10
	0 1 2 44 4 14 6 45 19 10
	0 1 2 44 4 14 6 21 12 10
	0 1 2 44 4 14 6 51 10
	0 1 2 44 4 14 6 21 45 22 10
	0 1 2 44 4 14 6 45 62 10
	0 1 2 44 4 14 6 21 18 10
	0 1 2 44 4 14 6 20 10
	0 1 2 44 4 14 6 21 45 9 13
	0 1 2 44 4 14 6 45 19 13
	0 1 2 44 4 14 6 21 12 13
	0 1 2 44 4 14 6 21 45 22 13
	0 1 2 44 4 14 6 45 62 13
	0 1 2 44 4 14 6 21 18 13
	0 1 2 44 4 14 6 20 13
	0 1 2 44 4 5 6 27 45 9 10
	0 1 2 44 4 5 6 45 64 10
	0 1 2 44 4 5 6 29 10
	0 1 2 44 4 5 6 45 52 10
	0 1 2 44 4 5 6 27 18 10
	0 1 2 44 4 5 6 28 10
	0 1 2 44 4 5 6 27 45 9 13
	0 1 2 44 4 5 6 45 64 13
	0 1 2 44 4 5 6 27 12 13
	0 1 2 44 4 5 6 29 13
	0 1 2 44 4 5 6 27 45 22 13
	0 1 2 44 4 5 6 45 52 13
	0 1 2 44 4 5 6 27 18 13
	0 1 2 44 4 5 6 28 13
	0 1 2 44 4 14 6 27 45 9 10
	0 1 2 44 4 14 6 45 64 10
	0 1 2 44 4 14 6 27 12 10
	0 1 2 44 4 14 6 29 10
	0 1 2 44 4 14 6 27 45 22 10
	0 1 2 44 4 14 6 45 52 10
	0 1 2 44 4 14 6 27 18 10
	0 1 2 44 4 14 6 28 10
	0 1 2 44 4 14 6 27 45 9 13
	0 1 2 44 4 14 6 45 64 13
	0 1 2 44 4 14 6 27 12 13
	0 1 2 44 4 14 6 29 13
	0 1 2 44 4 14 6 27 45 22 13
	0 1 2 44 4 14 6 27 18 13
	0 1 2 44 4 14 6 28 13
	0 1 2 44 4 5 6 30 45 9 10
	0 1 2 44 4 5 6 45 65 10
	0 1 2 44 4 5 6 31 10
	0 1 2 44 4 5 6 30 45 22 10
	0 1 2 44 4 5 6 30 18 10
	0 1 2 44 4 5 6 66 10
	0 1 2 44 4 5 6 30 45 9 13
	0 1 2 44 4 5 6 45 65 13
	0 1 2 44 4 5 6 30 12 13
	0 1 2 44 4 5 6 31 13
	0 1 2 44 4 5 6 30 45 22 13
	0 1 2 44 4 5 6 45 32 13
	0 1 2 44 4 5 6 30 18 13
	0 1 2 44 4 5 6 66 13
	0 1 2 44 4 14 6 30 45 9 10
	0 1 2 44 4 14 6 45 65 10
	0 1 2 44 4 14 6 30 12 10
	0 1 2 44 4 14 6 31 10
	0 1 2 44 4 14 6 30 45 22 10
	0 1 2 44 4 14 6 45 32 10
	0 1 2 44 4 14 6 30 18 10
	0 1 2 44 4 14 6 66 10
	0 1 2 44 4 14 6 30 45 9 13
	0 1 2 44 4 14 6 45 65 13
	0 1 2 44 4 14 6 30 12 13
	0 1 2 44 4 14 6 31 13
	0 1 2 44 4 14 6 30 45 22 13
	0 1 2 44 4 14 6 45 32 13
	0 1 2 44 4 14 6 66 13
	0 1 2 53 4 5 6 7 54 9 10
	0 1 2 53 4 5 6 7 54 9 13
	0 1 2 55 4 5 6 7 54 9 10
	0 1 2 55 4 14 6 7 54 9 10
	0 1 2 53 4 14 6 16 54 9 10
	0 1 2 55 4 5 6 16 54 9 10
	0 1 2 55 4 5 6 16 54 9 13
	0 1 2 53 4 5 6 36 54 9 13
	0 1 2 53 4 14 6 36 54 9 10
	0 1 2 55 4 5 6 36 54 9 10
	0 1 2 55 4 14 6 36 54 9 10
	0 1 2 53 4 5 6 21 54 9 10
	0 1 2 53 4 5 6 21 54 9 13
	0 1 2 55 4 5 6 21 54 9 10
	0 1 2 55 4 14 6 21 54 9 10
	0 1 2 53 4 5 6 24 54 9 13
	0 1 2 53 4 14 6 24 54 9 10
	0 1 2 55 4 5 6 24 54 9 10
	0 1 2 55 4 5 6 24 54 9 13
	0 1 2 53 4 5 6 30 54 9 13
	0 1 2 53 4 14 6 30 54 9 10
	0 1 2 55 4 5 6 30 54 9 10
	0 1 2 55 4 14 6 30 54 9 10
	0 1 2 56 4 5 6 7 57 9 10
	0 1 2 58 4 5 6 7 57 9 10
	0 1 2 58 4 5 6 7 57 9 13
	0 1 2 58 4 14 6 7 57 9 10
	0 1 2 56 4 5 6 16 57 9 13
	0 1 2 56 4 14 6 16 57 9 10
	0 1 2 58 4 5 6 16 57 9 10
	0 1 2 58 4 14 6 16 57 9 10
	0 1 2 56 4 5 6 36 57 9 10
	0 1 2 56 4 5 6 36 57 9 13
	0 1 2 58 4 5 6 36 57 9 10
	0 1 2 58 4 14 6 36 57 9 10
	0 1 2 56 4 5 6 21 57 9 13
	0 1 2 56 4 14 6 21 57 9 10
	0 1 2 58 4 5 6 21 57 9 10
	0 1 2 58 4 14 6 21 57 9 10
	0 1 2 56 4 5 6 24 57 9 13
	0 1 2 56 4 14 6 24 57 9 10
	0 1 2 58 4 5 6 24 57 9 10
	0 1 2 58 4 14 6 24 57 9 10
	0 1 2 56 4 5 6 27 57 9 13
	0 1 2 56 4 14 6 27 57 9 10
	0 1 2 58 4 5 6 27 57 9 10
	0 1 2 58 4 5 6 27 57 9 13
	"""
}
