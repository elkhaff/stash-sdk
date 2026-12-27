require_relative 'lib/stashcc'
require 'tempfile'
raise 'health not ok' unless Stashcc.health['ok']
text = "stash-sdk smoke ruby #{Time.now.to_i}"
file = Tempfile.new(['stash-smoke-', '.txt'])
file.write(text); file.close
res = Stashcc.upload(file.path, expiry: '5m')
begin
  got = Stashcc.download(res['id'])
  raise "download mismatch: #{got}" unless got == text
  puts "OK ruby #{res['id']}"
ensure
  Stashcc.remove(res['id'], res['delete_token'])
  file.unlink
end
