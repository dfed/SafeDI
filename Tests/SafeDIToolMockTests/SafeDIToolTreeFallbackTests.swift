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

import Testing
@testable import SafeDICore

/// What each reason for which a root isn't laid out reads as.
struct SafeDIToolTreeFallbackTests {
	@Test
	func treeFallback_namesEachKindApart_forEveryCase() {
		let fallbacks: [TreeFallback] = [
			.seamOwnRootTree(.passedUpPlacesNotReadFromFacts),
			.seamOwnRootTree(.ownSitesNotReadFromFacts),
			.mockPublicMockHolesDeclined(.siteNotInFacts),
			.mockValueMissing(value: "up", type: "Screen"),
			.nothingWritten(.mock),
		]
		#expect(fallbacks.map(\.description) == [
			"seam own root tree (passed-up places not read from facts)",
			"seam own root tree (own sites not read from facts)",
			"public mock holes declined (siteNotInFacts)",
			"mock value missing (`up` for `Screen`)",
			"its generated `mock()` is missing from the generated code",
		])
	}
}
