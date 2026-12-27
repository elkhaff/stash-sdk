import cc.stash.Stash
import java.nio.file.Files
fun main() {
    check(Stash.isHealthy()) { "health not ok" }
    val text = "stash-sdk smoke kotlin " + System.currentTimeMillis()
    val p = Files.createTempFile("stash-smoke-", ".txt")
    Files.writeString(p, text)
    val res = Stash.upload(p, expiry = "5m")
    val id = Stash.field(res, "id")!!
    val token = Stash.field(res, "delete_token")!!
    try {
        val got = String(Stash.download(id))
        check(got == text) { "download mismatch: $got" }
        println("OK kotlin $id")
    } finally { Stash.remove(id, token); Files.deleteIfExists(p) }
}
