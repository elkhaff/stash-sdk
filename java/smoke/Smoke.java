import cc.stash.Stash;
import java.nio.file.*;
public class Smoke {
  public static void main(String[] args) throws Exception {
    if (!Stash.isHealthy()) throw new AssertionError("health not ok");
    String text = "stash-sdk smoke java " + System.currentTimeMillis();
    Path p = Files.createTempFile("stash-smoke-", ".txt");
    Files.writeString(p, text);
    String res = Stash.upload(p, "5m", null);
    String id = Stash.field(res, "id");
    String token = Stash.field(res, "delete_token");
    try {
      String got = new String(Stash.download(id));
      if (!got.equals(text)) throw new AssertionError("download mismatch: " + got);
      System.out.println("OK java " + id);
    } finally { Stash.remove(id, token); Files.deleteIfExists(p); }
  }
}
