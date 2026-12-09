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

extension TaskLocal {
	/// What `operation` returns, run with this task-local value bound to `value`, in a synchronous frame of its own.
	///
	/// A synchronous `withValue` scope that the compiler inlines into an async function pushes the task-local binding on
	/// the task's allocator between the async frame's own allocations, and Swift 6.2 then frees them out of order: a debug
	/// build aborts with "freed pointer was not the last allocation", and a release build can go on with the task's memory
	/// damaged, so that the concurrency pool later runs a job whose run function is garbage (Xcode 26.0.1's Swift 6.2,
	/// signals 10 and 11 with no frame of SafeDI's on the crashed thread). A synchronous function can be inlined into an
	/// async caller, so every synchronous scope is set here, in a function that is never inlined, and
	/// `SourceRuleTests`' `syncTaskLocalScopeInAsync` rule enforces it.
	@inline(never)
	public func withValueInItsOwnFrame<Result>(_ value: Value, operation: () throws -> Result) rethrows -> Result {
		try withValue(value, operation: operation)
	}
}
