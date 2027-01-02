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
@testable import SafeDIToolTestSupport

extension GraphFuzzerTemplateOracle.Outcome {
	/// The outcome with the diagnostic group that ends a warning’s message dropped, for a comparison with a known issue: Swift
	/// 6.2 spells one group `[#no-usage]` and Swift 6.4 spells it `[#NoUsage]`.
	var withoutDiagnosticGroup: Self {
		guard case let .generatedCodeDrawsWarning(causeLine) = self, let group = causeLine.range(of: " [#", options: .backwards) else {
			return self
		}
		return .generatedCodeDrawsWarning(causeLine: String(causeLine[..<group.lowerBound]))
	}
}
