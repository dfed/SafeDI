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

#if canImport(Darwin)
	import Darwin
#endif

/// Hands the memory the allocator holds free back to the system, where the system's allocator keeps it otherwise.
///
/// A module's trees and its mocks are generated side by side, by generators of their own. The trees' work frees tens of
/// megabytes once their code is planned, while the mocks' work goes on allocating. On macOS each processor's part of the
/// allocator keeps what was freed on it, and the mocks' tasks, run on other processors, allocate afresh: a mock-heavy
/// module's peak memory footprint grew with the processors. On a 10-processor Mac, returning that memory once the trees
/// are released brought mock150's median peak footprint from 125 to 113 MB (2.4.6: 136 MB), its highest run from 136 to
/// 122 MB, with no change in wall time (20 runs). A later measure of 160 runs on a Mac mini, of the generator with its
/// place records boxed (`PlaceRecord`), gave a median of 104 MB against 2.4.6's 136 MB. glibc's allocator reuses freed
/// memory across threads, so Linux needs no call.
enum FreedMemory {
	static func returnToSystem() {
		#if canImport(Darwin)
			_ = malloc_zone_pressure_relief(nil, 0)
		#endif
	}
}
