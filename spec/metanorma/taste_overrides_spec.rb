# frozen_string_literal: true

require "spec_helper"

RSpec.describe "PDFA taste overrides" do
  let(:taste) { Metanorma::TasteRegister.get(:pdfa) }
  let(:options) { {} }

  it "maps the PDFA doctypes and stages to the ribose base flavor" do
    result = taste.process_input_adoc_overrides(
      [":doctype: application-note"], options
    )
    expect(result).to include(":doctype: report")
    expect(result).to include(":presentation-metadata-doctype-alias: application-note")
    expect(result).to include(":doctype-abbrev: AN")
    expect(result).to include(":docstage: published")
    expect(result).to include(":docstage-published: true")

    result = taste.process_input_adoc_overrides(
      [":doctype: application-note", ":docstage: release-candidate"], options
    )
    expect(result).to include(":docstage: draft")
    expect(result).to include(":presentation-metadata-stage-alias: release-candidate")
    expect(result).to include(":docstage-abbrev: RC")
    expect(result).not_to include(":docstage-published: true")
    expect(result).to include(":docstage-valid: draft,published")
  end

  it "warns and falls back to the default stage on an unrecognised stage" do
    result = nil
    expect do
      result = taste.process_input_adoc_overrides(
        [":doctype: application-note", ":docstage: working-draft"], options
      )
    end.to output(/working-draft is not a recognised status for taste pdfa/)
      .to_stderr_from_any_process
    expect(result).to include(":docstage: published")
    expect(result).to include(":docstage-published: true")
    expect(result).to include(":presentation-metadata-stage-alias: published")
    expect(result).to include(":docstage-valid: draft,published")
    expect(result).not_to include(":docstage: working-draft")
  end
end
