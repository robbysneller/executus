defmodule Executus.Mixfile do
  use Mix.Project

  def project do
    [
      app: :executus,
      version: "0.7.0",
      elixir: "~> 1.6",
      build_embedded: Mix.env == :prod,
      start_permanent: Mix.env == :prod,
      description: description(),
      package: package(),
      deps: deps(),
      # this makes dialyzer include mix behaviors in the PLT so that
      # dialyxir doesn't complain about our mix tasks and unknown
      # mix module behaviors, thanks Stack Overflow: https://stackoverflow.com/questions/51208388/how-to-fix-dialyzer-callback-info-about-the-behaviour-is-not-available
      dialyzer: [plt_add_apps: [:mix]],
      name: "Executus"
    ]
  end

  # Run "mix help compile.app" to learn about applications.
  def application do
    [
      extra_applications: [:erlexec, :logger],
      mod: {Executus.Application, []},
    ]
  end

  # Run "mix help deps" to learn about dependencies.
  defp deps do
    [
      {:ex_doc, "~> 0.16", only: :dev, runtime: false},
      {:erlexec, "~> 2.2.0"},
      {:dialyxir, "~> 1.1", only: [:dev, :test], runtime: false}
    ]
  end

  defp description() do
    "A Majordomo for your OS!"
  end


  defp package() do
    [
      name: "executus",
      files: ["lib", "mix.exs", "README*"],
      maintainers: ["Jackson Hayward"],
      licenses: ["Apache 2.0"],
      links: %{"Hex.pm" => "https://hex.pm/packages/executus"}
    ]
  end

end
