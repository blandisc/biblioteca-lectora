import Foundation
import LectoraCore
let root=URL(fileURLWithPath:CommandLine.arguments[1])
func timed(_ action:() throws -> Void) rethrows -> Double {
 let t=DispatchTime.now().uptimeNanoseconds
 try action()
 return Double(DispatchTime.now().uptimeNanoseconds-t)/1e6
}
for n in [100,1000,10000] {
 let log=ChangeLog(directory:root.appendingPathComponent(String(n)),deviceID:"local")
 if !FileManager.default.fileExists(atPath:log.ownFile.path) {
  let clock=HybridLogicalClock(node:"local")
  for i in 1...n { try log.append(Book(title:"Libro \(i)",authors:["Autor \(i%10)"],tags:["Ensayo"]).changes(clock:clock)) }
 }
 let expected=Set((1...n).map{"Libro \($0)"})
 for j in 1...20 {
  try autoreleasepool {
   var changes=[Change]()
   let read=try timed { let r=try log.readAll(); precondition(r.isComplete); changes=r.changes }
   var titles=Set<String>()
   let build=timed { var s=LibraryState(); s.apply(changes); titles=Set(s.books().map(\.title)) }
   precondition(titles==expected && changes.count==17*n)
   print(n,j,read,build); fflush(stdout)
  }
 }
}
