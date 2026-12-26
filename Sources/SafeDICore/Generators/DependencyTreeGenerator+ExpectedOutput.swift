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
	/// One declaration a run of `generate` must write code for, decided from the declarations alone. The lists of roots and mocks
	/// that the generator works through can't decide it: one it leaves out of its list is what the check looks for.
	public struct ExpectedOutput: Sendable {
		public enum Kind: Hashable, Sendable {
			/// The initializer of a root or of a library type (`@Instantiable(generateDependencyTree: true)`).
			case initializer
			/// The generated `mock()`.
			case mock

			/// What a person calls the code, in an error.
			var description: String {
				switch self {
				case .initializer:
					"generated initializer"
				case .mock:
					"generated `mock()`"
				}
			}
		}

		let kind: Kind
		let declaration: Instantiable
	}

	/// The types whose code a run is about to write, by what the code declares.
	public typealias WrittenOutput = [ExpectedOutput.Kind: Set<TypeDescription>]

	/// Throws an error at each declaration that `written` lacks code for: a run never writes a file without the code a
	/// declaration asks for and says nothing. It reads each declaration once, and no scope, record or body.
	/// - Parameters:
	///   - mocks: The request whose mocks the run generated, or `nil` where it generated none.
	///   - written: The types whose code the run is about to write.
	public func validateEveryDeclarationIsWritten(mocks: MockRequest?, written: WrittenOutput) throws {
		var missing = [ExpectedOutput]()
		for declaration in Self.declarationsInInterningOrder(of: typeDescriptionToFulfillingInstantiableMap) {
			for kind in expectedKinds(of: declaration, mocks: mocks) where written[kind]?.contains(declaration.concreteInstantiable) != true {
				missing.append(ExpectedOutput(kind: kind, declaration: declaration))
			}
		}
		// A type that fulfills others is declared once and stands in the map under each.
		var reported = Set<[String]>()
		let errors = missing
			.filter { reported.insert([$0.kind.description, $0.declaration.concreteInstantiable.asSource]).inserted }
			.map { DependencyTreeGeneratorError.notLaidOut(.nothingWritten($0.kind), root: $0.declaration) }
		if let error = DependencyTreeGeneratorError.reportingAll(of: errors) {
			throw error
		}
	}

	/// What the run must write for `declaration`.
	private func expectedKinds(of declaration: Instantiable, mocks: MockRequest?) -> [ExpectedOutput.Kind] {
		var kinds = [ExpectedOutput.Kind]()
		let isOwn = emittingModule.map { module in declaration.sourceFilePath.map(module.isOwnFile) == true } ?? true
		// A root without dependencies has the initializer it declares.
		let isRootWithTree = declaration.isRoot && isOwn && !declaration.dependencies.isEmpty
		// A library type that builds nothing may have its generated initializer's signature already.
		let isLibraryTypeWithTree = seams.generatedSeams.contains(declaration.concreteInstantiable) && declaration.dependencies.contains { dependency in
			switch dependency.source {
			case .instantiated, .aliased:
				true
			case .received, .forwarded:
				false
			}
		}
		if isRootWithTree || isLibraryTypeWithTree {
			kinds.append(.initializer)
		}
		if let mocks {
			let isInModule = mocks.currentModuleSourceFilePaths.map { paths in declaration.sourceFilePath.map(paths.contains) ?? false } ?? true
			if declaration.generatesMock && isInModule || mocks.additionalMocksToGenerate.contains(declaration.concreteInstantiable.asSource) {
				kinds.append(.mock)
			}
		}
		return kinds
	}
}
