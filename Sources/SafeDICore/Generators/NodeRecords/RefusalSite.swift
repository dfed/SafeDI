import Foundation

/// Diagnostic only, never lands: prints each node records refusal with the line that throws it, where
/// `SAFEDI_REFUSAL_SITES` is set.
func refusalSite(_ refusal: NodeRecordRefusal, _ file: StaticString = #fileID, _ line: UInt = #line) -> NodeRecordRefusal {
	if ProcessInfo.processInfo.environment["SAFEDI_REFUSAL_SITES"] != nil {
		FileHandle.standardError.write(Data("safedi-refusal \(refusal.rawValue) at \(file):\(line)\n".utf8))
	}
	return refusal
}
