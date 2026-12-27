import Foundation
import Stashcc
let health = try await Stash.health()
guard (health["ok"] as? Bool) == true else { fatalError("health not ok") }
let text = "stash-sdk smoke swift \(Date().timeIntervalSince1970)"
let res = try await Stash.upload(data: Data(text.utf8), name: "smoke.txt", mime: "text/plain", expiry: "5m", maxDownloads: nil)
let id = res["id"] as! String
let token = res["delete_token"] as! String
do {
    let got = String(data: try await Stash.download(id: id), encoding: .utf8)
    guard got == text else { fatalError("download mismatch: \(got ?? "nil")") }
    print("OK swift \(id)")
} catch {
    _ = try? await Stash.remove(id: id, token: token)
    throw error
}
_ = try await Stash.remove(id: id, token: token)
