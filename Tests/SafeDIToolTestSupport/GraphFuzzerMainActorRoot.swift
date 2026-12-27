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

/// Puts the root of a drawn app on the main actor, as an app’s own root nearly always is. Only a root written that way has
/// Swift check what generated code on the main actor hands a library: a level that a library’s actor takes as `sending`, for
/// one (“task or actor isolated value cannot be sent”). The draws write their roots without an actor, so the oracle they
/// share (`GraphFuzzerTemplateOracle`) judges every second graph of a batch in this form.
enum GraphFuzzerMainActorRoot {
	/// `source` with each of its roots on the main actor. A root that already names an actor, or whose mock would have to
	/// name one too, stays as it is.
	static func puttingRootsOnMainActor(in source: String) -> String {
		var source = source
		for match in source.matches(of: /@Instantiable\((?<arguments>(?:[^()]|\([^()]*\))*)\)(?<between>\s*)(?=(?:(?:public|package|internal|final) )*class )/).reversed() {
			let arguments = match.output.arguments
			guard arguments.contains("isRoot: true"), !arguments.contains("Attributes:"), !arguments.contains("generateMock:"),
			      !source[..<match.range.lowerBound].hasSuffix("@MainActor\n")
			else { continue }
			source.replaceSubrange(match.range, with: "@MainActor\n@Instantiable(\(arguments), generatedInitializerAttributes: \"@MainActor\")\(match.output.between)")
		}
		return source
	}
}
