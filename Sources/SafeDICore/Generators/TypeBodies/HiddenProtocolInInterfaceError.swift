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

/// A value that a library type of the module asks its callers for, or hands to what fills its places, under a protocol whose name is also
/// that of a class, a struct or an actor of this module, or of another one. Swift refuses `any` before that name in the code that SafeDI generates, which the
/// module’s author can’t change.
struct HiddenProtocolInInterfaceError: SourceLocatedError {
	struct Value {
		/// The library type.
		let libraryType: Instantiable
		let property: Property
		/// The name of the protocol and of the other type.
		let name: String
		/// The module that declares the other type, or `nil` for this one, where the run isn’t told its name.
		let moduleName: String?
	}

	/// Never empty.
	let values: [Value]

	var sourceDiagnostics: [SourceDiagnostic] {
		SourceDiagnostic.joiningInSourceOrder(values.map { value in
			let owner = value.moduleName.map { "`\($0)`" } ?? "this module"
			return [SourceDiagnostic(
				severity: .error,
				location: value.libraryType.declarationLocation,
				message: "`\(value.libraryType.concreteInstantiable.asSource)` needs `\(value.property.asSource)` from outside, but \(owner) declares a type named `\(value.name)` too, so Swift can’t tell which of the two SafeDI’s generated code means. Give the `\(value.name)` of \(owner) another name, and receive this value as `\(value.property.typeDescription.asSource)` wherever a type receives it as that `\(value.name)`.",
			)]
		})
	}
}
