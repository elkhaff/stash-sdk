# stashcc — Elixir client for stash.cc.cd / klien Elixir untuk stash.cc.cd.
# Zero Hex dependencies (:httpc + :crypto + OTP 27 :json, all built in).
# Tanpa dependency Hex (:httpc + :crypto + :json OTP 27, semua bawaan).
defmodule Stashcc.MixProject do
  use Mix.Project

  @version "1.0.0"
  @source_url "https://github.com/elkhaff/stash-sdk"

  def project do
    [
      app: :stashcc,
      version: @version,
      elixir: "~> 1.17",
      start_permanent: Mix.env() == :prod,
      deps: [],
      description:
        "Elixir client for stash.cc.cd — free anonymous file sharing " <>
          "(upload up to 50 MB, expiry, download limits, albums), zero dependencies.",
      package: package(),
      source_url: @source_url,
      homepage_url: "https://stash.cc.cd"
    ]
  end

  def application do
    [
      extra_applications: [:inets, :ssl, :crypto]
    ]
  end

  defp package do
    [
      licenses: ["MIT"],
      links: %{
        "GitHub" => @source_url,
        "Website" => "https://stash.cc.cd"
      },
      files: ~w(lib mix.exs README.md README.id.md LICENSE)
    ]
  end
end
