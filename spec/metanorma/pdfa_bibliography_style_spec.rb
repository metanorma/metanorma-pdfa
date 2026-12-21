# frozen_string_literal: true

require "spec_helper"
require "metanorma/taste/base"
require "relaton"
require "relaton/render"
require "relaton/render/iso690"

RSpec.describe "PDFA bibliography style configuration" do
  let(:dir) { File.expand_path("../../data/pdfa", __dir__) }
  let(:style) { File.join(dir, "relaton-render-config.yaml") }
  let(:config) do
    Metanorma::Taste::TasteConfig.from_yaml(
      File.read(File.join(dir, "config.yaml")),
    )
  end
  let(:base) do
    Metanorma::Taste::Base.new(:pdfa, config, directory: dir)
  end

  it "passes the CitationStyle and the display-text label to the document" do
    _, overrides = base.build_all_attribute_overrides([])
    expect(overrides).to include(
      ":relaton-render-config: #{File.join(dir, 'relaton-render-config.yaml')}",
    )
    expect(overrides).to include(":biblio-tag-display: true")
  end

  it "declares a CitationStyle instance that follows ISO 690 for standards" do
    yaml = YAML.load_file(style)
    expect(yaml["name"]).to include("PDF Association")
    expect(yaml["extends"]).to eq "author-date"
    # No standard=>report remap: ISO 690:2021 8.11.1 keeps the standard
    # kind, whose designation leads the title inside the emphasis.
    expect(yaml["types"]).to be_nil
    standard = yaml["perType"].find { |t| t["type"] == "standard" }
    expect(standard).not_to be_nil
    expect(standard["template"]).not_to include("numeration")
    expect(standard["template"]).not_to include("identifier")
    expect(standard["creatorFallback"]).to eq "publisher_name"
    report = yaml["perType"].find { |t| t["type"] == "report" }
    expect(report["template"]).not_to include("numeration")
    expect(report["template"]).not_to include("identifier")
  end

  it "composes an Adobe standard per ISO 690: organization creator, " \
     "designation leading the title" do
    item = Relaton::Bib::Item.from_yaml(<<~YAML)
      id: pdf-reference-1.2
      type: standard
      title:
      - language: eng
        content: 'PDF Reference: Adobe Portable Document Format, Version 1.2'
        type: main
      docidentifier:
      - content: Adobe Publication pdf-reference-1.2
        type: ADOBE
        primary: true
      date:
      - type: published
        from: '1996'
      contributor:
      - role:
        - type: publisher
        organization:
          name:
          - content: Adobe Systems Incorporated
          abbreviation:
            content: Adobe
    YAML
    out = Relaton::Render::Iso690::Renderer.new(style: style, lang: "en")
      .render(item)
    expect(out).to start_with("ADOBE SYSTEMS INCORPORATED (Adobe). ")
    expect(out).to include(
      "<em>Adobe Publication pdf-reference-1.2 PDF Reference: " \
      "Adobe Portable Document Format, Version 1.2</em>",
    )
    expect(out).not_to include("Report no.")
  end
end
