# frozen_string_literal: true

require "spec_helper"
require "metanorma"
require "metanorma/html"

RSpec.describe Metanorma::Pdfa do
  let(:register) { Metanorma::TasteRegister.instance }

  describe "registration" do
    it "registers the pdfa taste from the gem's data directory" do
      expect(register.available_tastes).to include(:pdfa)

      config = register.get_config(:pdfa)
      expect(config.flavor).to eq("pdfa")
      expect(config.owner).to eq("PDF Association Inc.")
      expect(config.base_flavor).to eq("ribose")
      expect(config.directory).to eq(described_class::DATA_DIR)
      expect(config.base_override.value_attributes.publisher)
        .to eq("PDF Association")
      expect(register.aliases[:pdfa]).to eq(:ribose)
    end

    it "resolves the pdfa taste to its ribose base flavor in the flavor table" do
      entry = Metanorma::Core::Flavors.find(:pdfa)
      expect(entry).not_to be_nil
      expect(entry.base_flavor).to eq(:ribose)
      expect(Metanorma::Core::FlavorLoader.taste2flavor(:pdfa)).to eq(:ribose)
    end

    it "publishes the site profile from the gem data directory" do
      profile = register.site_profile(:pdfa)
      expect(profile.id).to eq("pdfa")
      expect(profile.source_dir).to eq(described_class::DATA_DIR)
    end

    it "registers the data directory as the pdfa theme home" do
      theme = Metanorma::Html::Theme.load("pdfa")
      expect(theme.theme_dir).to eq(described_class::DATA_DIR)
    end

    it "declares the fonts manifest from the taste config" do
      expect(register.fonts_manifest(:pdfa))
        .to eq("Source Sans 3" => [400, 600, 700, 800],
               "Source Code Pro" => [400, 700],
               "STIX Two Math" => [400],
               "Arial" => [400, 700],
               "Courier New" => [400, 700],
               "Times New Roman" => [400, 700])
    end

    it "resolves every file referenced by the taste config" do
      config = register.get_config(:pdfa)
      attrs = config.base_override.filename_attributes
      %i[copyright_notice i18n_dictionary publisher_logo htmlcoverpage
         htmlstylesheet_override pdfstylesheet_override
         relaton_render_config].each do |attr|
        file = File.join(config.directory, attrs.public_send(attr))
        expect(File.file?(file)).to be(true), "missing #{file}"
      end
    end
  end
end
