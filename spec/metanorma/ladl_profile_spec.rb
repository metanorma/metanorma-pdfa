# frozen_string_literal: true

require "spec_helper"
require "kaleidl"
require "metanorma/html"

RSpec.describe "the PDFA LADL label profile" do
  let(:data_dir) { File.expand_path("../../data/pdfa", __dir__) }
  let(:path) { File.join(data_dir, "pdfa_label_style.lml") }
  let(:gem_path) do
    File.expand_path("../../lib/metanorma/pdfa/label_style.lml", __dir__)
  end

  it "loads the PdfaTaste label style" do
    profile = Kaleidl.load_profile(path).to_h
    style = profile["instances"].find { |i| i["type"] == "LabelStyle" }
    expect(style["properties"]["name"]).to eq("PdfaTaste Label Style")
    expect(style["properties"]["labellers"]).not_to be_empty
  end

  it "resolves through the flavor gem's label style path" do
    expect(Metanorma::Html::LabelProfile.path_for("pdfa")).to eq(gem_path)
  end

  it "keeps the flavor gem copy identical to the site profile data copy" do
    expect(File.binread(gem_path)).to eq(File.binread(path))
  end
end
