# frozen_string_literal: true

require "spec_helper"
require "metanorma"
require "metanorma/html"

RSpec.describe Metanorma::Pdfa do
  let(:flavor) { Metanorma::Core::Flavors.find(:pdfa) }
  let(:processor) { Metanorma::Pdfa::Processor.new }
  let(:configuration) { described_class::Configuration }

  describe "registration" do
    it "registers pdfa as a direct flavor with its own model root and processor" do
      expect(flavor).not_to be_nil
      expect(flavor.taste?).to be(false)
      expect(flavor.gem).to eq("metanorma-pdfa")
      expect(flavor.model_root_class).to eq(Metanorma::Pdfa::Document::Root)
      expect(flavor.processor).to eq(Metanorma::Pdfa::Processor)
      expect(flavor.publisher_abbr).to eq("PDF Association")
      expect(flavor.doctype_map).to eq(
        specification: :standard,
        :"application-note" => :report,
        :"technical-note" => :report,
        :"best-practice-guide" => :report,
      )
      expect(flavor.html_engine).to eq(:document)
    end

    it "has its own processor registered" do
      expect(Metanorma::Registry.instance.find_processor(:pdfa))
        .to be_a(Metanorma::Pdfa::Processor)
    end

    it "registers no pdfa taste" do
      register = Metanorma::TasteRegister.instance
      expect(register.aliases).not_to include(:pdfa)
      expect(register.available_tastes).not_to include(:pdfa)
    end

    it "loads the flavor configuration from the gem's data directory" do
      config = configuration.config
      expect(config.flavor).to eq("pdfa")
      expect(config.owner).to eq("PDF Association Inc.")
      expect(config.base_flavor).to eq("ribose")
      expect(configuration.data.directory).to eq(described_class::DATA_DIR)
      expect(config.base_override.value_attributes.publisher)
        .to eq("PDF Association")
    end

    it "publishes the site profile from the gem data directory" do
      profile = configuration.site_profile
      expect(profile.id).to eq("pdfa")
      expect(profile.source_dir).to eq(described_class::DATA_DIR)
    end

    it "registers the data directory as the pdfa theme home" do
      theme = Metanorma::Html::Theme.load("pdfa")
      expect(theme.theme_dir).to eq(described_class::DATA_DIR)
    end

    it "declares the fonts manifest from the flavor config" do
      expect(configuration.fonts_manifest)
        .to eq("Source Sans 3" => [400, 600, 700, 800],
               "Source Code Pro" => [400, 700],
               "STIX Two Math" => [400],
               "Arial" => [400, 700],
               "Courier New" => [400, 700],
               "Times New Roman" => [400, 700])
      expect(processor.fonts_manifest)
        .to include(configuration.fonts_manifest)
      expect(processor.fonts_manifest).to include("Open Sans" => nil)
    end

    it "resolves every file referenced by the flavor config" do
      config = configuration.config
      attrs = config.base_override.filename_attributes
      %i[copyright_notice i18n_dictionary publisher_logo htmlcoverpage
         htmlstylesheet_override pdfstylesheet_override
         relaton_render_config].each do |attr|
        file = File.join(described_class::DATA_DIR, attrs.public_send(attr))
        expect(File.file?(file)).to be(true), "missing #{file}"
      end
      expect(File.file?(configuration.publisher_logo_path)).to be(true)
    end

    it "keeps the Asciidoctor backend on the ribose pipeline" do
      expect(Metanorma::Core::FlavorLoader.asciidoctor_backend(:pdfa))
        .to eq(:ribose)
    end
  end

  describe "processor" do
    it "reads its flavor_data from the flavor config" do
      expect(processor.flavor_data).to be_a(Metanorma::Taste::Base)
      expect(processor.flavor_data.directory).to eq(described_class::DATA_DIR)
    end

    it "applies the flavor's input header overrides from config.yaml" do
      attrs = [":doctype: application-note", ":title: Note"]
      options = {}
      expect(processor.process_input_adoc_overrides(attrs, options))
        .to be(true)
      expect(attrs).to include(":doctype: report")
      expect(attrs).to include(
        ":presentation-metadata-doctype-alias: application-note",
      )
      expect(attrs).to include(":publisher: PDF Association")
      expect(attrs).to include(":publisher_abbr: PDF Association")
      expect(options[":boilerplate-authority:"]).to end_with("copyright.adoc")
    end
  end
end
