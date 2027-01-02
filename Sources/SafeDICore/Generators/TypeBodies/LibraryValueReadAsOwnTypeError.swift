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

/// A value of a library’s type that types of the module receive as the module’s own type of the same name. SafeDI matches the two
/// by name, and Swift refuses to hand one over as the other, in generated code that the module’s author can’t change.
struct LibraryValueReadAsOwnTypeError: SourceLocatedError {
	struct Read {
		/// The name of the type that receives the value.
		let readerName: String
		/// The dependency that receives it.
		let dependency: Dependency
		/// The name of both types.
		let name: String
		/// The module that declares the value’s type, or `nil` where SafeDI can’t tell which does.
		let moduleName: String?
	}

	/// Never empty. Two bodies of one type hold the same read.
	let reads: [Read]

	var sourceDiagnostics: [SourceDiagnostic] {
		SourceDiagnostic.joiningInSourceOrder(reads.map { read in
			let module = read.moduleName.map { "`\($0)`" }
			return [SourceDiagnostic(
				severity: .error,
				location: read.dependency.declarationLocation,
				message: "`\(read.dependency.property.asSource)` on `\(read.readerName)` is this module’s own `\(read.name)`, but a type of another module hands it a value of the `\(read.name)` that \(module ?? "another module") declares. Give this module’s `\(read.name)` another name and receive the value as \(module ?? "that module") declares it, or receive a type that holds the value instead.",
			)]
		})
	}
}
