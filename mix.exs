defmodule Playbill.MixProject do
  use Mix.Project

  @version "0.1.0"

  def project do
    [
      app: :playbill,
      version: @version,
      elixir: "~> 1.19",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      escript: escript(),

      # Test
      test_coverage: [
        summary: [threshold: 80],
        ignore_modules: [Playbill.CLI]
      ],

      # Dialyzer
      dialyzer: [
        plt_add_apps: [:mix]
      ]
    ]
  end

  def application do
    [
      extra_applications: [:logger]
    ]
  end

  defp escript do
    [
      main_module: Playbill.CLI,
      name: "playbill"
    ]
  end

  defp deps do
    [
      # CLI parsing
      {:optimus, "~> 0.5"},

      # JSON encoding
      {:jason, "~> 1.4"},

      # Dev/Test
      {:stream_data, "~> 1.0", only: [:dev, :test]},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false},
      {:ex_doc, "~> 0.35", only: :dev, runtime: false}
    ]
  end
end
