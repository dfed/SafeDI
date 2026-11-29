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

/// Whether the process ends once the generation it runs returns, as the `SafeDITool` executable's does. The process's
/// end frees everything at once, while releasing what a run built, one object after another, took a few percent of a
/// module's run, so such a run keeps the values it is done with instead of releasing them.
///
/// `DependencyTreeGenerator.generate(_:)` sets this only for a run that makes no mock, in a module that declares no
/// seam and sees none of another module's seams or public mocks, so nothing such a run makes after a value raises its
/// peak memory beside it: a run that makes mocks releases its trees, worlds and layouts before any mock tree is built,
/// and a seam module's run releases them as it goes, as 2.4.3 did.
public enum ProcessLifetime {
	/// `true` only in a process that ends with the command it runs. A test, which runs many commands in one process,
	/// leaves it `false`, and everything is released as the run goes.
	@TaskLocal public static var endsWithGeneration = false

	/// Keeps `value` from ever being released, where the process ends with the generation that built it. It holds the
	/// value until the process ends, and holds nothing in any other process.
	static func holdUntilProcessEnds(_ value: some Any) {
		guard endsWithGeneration else { return }
		_ = Unmanaged.passRetained(Held(value))
	}

	/// A value kept until the process ends.
	private final class Held<Value> {
		init(_ value: Value) {
			self.value = value
		}

		let value: Value
	}
}
