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

/// Whether a test binds the observers a run reads on its production path. Each such observer's task-local holds its
/// own function type, so the first read of it makes that generic type's metadata, which every module's run paid at
/// start-up although no build binds one; behind this flag, whose task-local type the tool's command already makes, a
/// run no test observes reads none of them. Gated so: `ConstructionMemoOracle.boundObserver`,
/// `FillFindingsObservation.boundObserver` and `NodeRecordsOracleObservation.report(_:)`. A test that binds one of
/// them binds this too, which the test support does around every run it makes.
public enum TestObservation {
	@TaskLocal public static var bindsObservers = false
}
