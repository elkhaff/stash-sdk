#include <iostream>
#include <stashcc/stash.hpp>
static std::string field(const std::string& j, const std::string& k) {
  std::string needle = "\"" + k + "\":\"";
  auto p = j.find(needle);
  if (p == std::string::npos) return "";
  p += needle.size();
  return j.substr(p, j.find('"', p) - p);
}
int main() {
  try {
    std::string h = stashcc::health();
    if (h.find("\"ok\":true") == std::string::npos && h.find("\"ok\": true") == std::string::npos) {
      std::cerr << "health not ok: " << h << "\n"; return 1;
    }
    std::string text = "stash-sdk smoke cpp";
    std::string res = stashcc::upload_bytes("smoke.txt", text, "5m", 0);
    std::string id = field(res, "id"), token = field(res, "delete_token");
    std::string got = stashcc::download(id);
    stashcc::remove(id, token);
    if (got != text) { std::cerr << "download mismatch: " << got << "\n"; return 1; }
    std::cout << "OK cpp " << id << "\n";
  } catch (const std::exception& e) { std::cerr << e.what() << "\n"; return 1; }
}
