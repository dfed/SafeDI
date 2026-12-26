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

/// What a mock builds in the fills of a call. No overrides reach it: the called mock decides when a fill runs, and none of
/// its places has an entry in `SafeDIOverrides`.
extension MockTypeCodeForm {
	/// The construction of the type of the body at `index`, which a fill builds, or a call it makes there: with the defaults
	/// of its own function, but for those that a configuration of its type holds, which one made for this construction gives.
	func spelledInFill(_ construction: TypeConstruction, ofBody index: Int) -> String {
		let mockConstruction = bodies[index].mockConstruction
		guard !mockConstruction.fieldArguments.isEmpty else { return construction.expression.spelled }
		guard publicMock == nil else { return publiclySpelled(construction, ofBody: index) }
		let instantiable = bodies[index].scope.instantiable
		let readAfresh = NodeRecords.mockFieldArgumentsReadAfresh(of: instantiable, usesHandWrittenMock: mockConstruction.usesHandWrittenMock, among: mockConstruction.fieldArguments)
		return Self.adding(readAfresh, to: construction, omitting: mockConstruction.fieldArguments) { field in
			self.field(field, of: "\(configurationType(of: instantiable).asSource)()", readBy: index)
		}.expression.spelled
	}
}
