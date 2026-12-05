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
import SwiftParser
import SwiftSyntax

/// What a seam call's fills and dispatchers write that the call's record names (`seamCallRecord`). Empty for any other
/// scope.
struct SeamCallBody {
	/// The fills and dispatchers the call's code keeps in place, in the order it declares them: each fill that is neither a
	/// root function nor held by a dispatcher, and each dispatcher that is not a root function.
	var keptFunctionNames = [String]()
	/// Whether a kept fill reads what no record of the call lists, which the code around the call declares: a member of
	/// the struct of the seam whose tree makes the call, which a site inside the fill reads or a call inside it passes up,
	/// or a function of an enclosing call, which a call inside it re-enters.
	var readsWhatNoRecordLists = false
	/// The forms of what the call's fills receive that some fill receiving them finds available: on no route of its tree
	/// is the form unavailable to every scope that receives it.
	var formsAvailableToFills = Set<Property>()
	/// The forms of what the call receives that the scope around it generates after the call, which the call's code hands
	/// every fill as `nil`.
	var formsGeneratedLater = Set<Property>()
}
