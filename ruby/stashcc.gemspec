# frozen_string_literal: true

Gem::Specification.new do |spec|
  spec.name = "stashcc"
  spec.version = "1.0.0"
  spec.authors = ["elkhaff"]
  spec.summary = "Ruby client for stash.cc.cd"
  spec.description = "Ruby client for stash.cc.cd — free anonymous file " \
                     "sharing up to 50 MB with expiry and download limits. " \
                     "Client Ruby untuk stash.cc.cd — berbagi file anonim " \
                     "gratis hingga 50 MB dengan masa berlaku dan batas unduhan."
  spec.homepage = "https://stash.cc.cd"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 3.0"

  spec.files = Dir["lib/**/*.rb", "README.md", "README.id.md", "LICENSE"]
  spec.require_paths = ["lib"]

  spec.metadata = {
    "homepage_uri" => spec.homepage,
    "source_code_uri" => "https://github.com/elkhaff/stash-sdk",
    "bug_tracker_uri" => "https://github.com/elkhaff/stash-sdk/issues",
    "rubygems_mfa_required" => "true"
  }
end
