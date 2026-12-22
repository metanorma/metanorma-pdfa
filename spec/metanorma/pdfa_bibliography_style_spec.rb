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

  it "suppresses ISO status footnotes in every document doctype" do
    config.doctypes.each do |d|
      _, overrides = base.build_all_attribute_overrides(
        [":doctype: #{d.taste}"],
      )
      expect(overrides).to include(":biblio-status-notes: false")
    end
  end

  it "keeps the designation in the reference tag, not inside the " \
     "composition" do
    yaml = YAML.load_file(style)
    expect(yaml["name"]).to include("PDF Association")
    expect(yaml["extends"]).to eq "author-date"
    # A standard's designation is the biblio-tag ahead of the
    # formattedref; the composition renders through the report form and
    # never repeats it (the Adobe docidentifier is a relaton catalogue
    # key, not a designation printed on the publication).
    expect(yaml["types"]).to eq("standard" => "report")
    expect(yaml["perType"].map { |t| t["type"] }).not_to include("standard")
    report = yaml["perType"].find { |t| t["type"] == "report" }
    expect(report["template"]).not_to include("numeration")
    expect(report["template"]).not_to include("identifier")
    expect(report["creatorFallback"]).to eq "publisher_name"
  end

  it "composes an Adobe publication per ISO 690: organisation creator, " \
     "title, publisher, date — no catalogue identifier in the reference" do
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
      source:
      - type: website
        content: https://www.adobe.com/pdfreference1.2.pdf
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
      "<em>PDF Reference: Adobe Portable Document Format, Version 1.2</em>",
    )
    expect(out).not_to include("Adobe Publication pdf-reference-1.2")
    expect(out).to include("Available from: ")
    expect(out).not_to include("Available at:")
    expect(out).not_to include("Report no.")
  end
end
