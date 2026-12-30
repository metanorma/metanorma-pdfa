# frozen_string_literal: true

require "metanorma-core"
require "metanorma-ribose"

module Metanorma
  module Pdfa
    module Document
      autoload :Builder, "#{__dir__}/document/builder"
      autoload :Root, "#{__dir__}/document/root"
    end
  end
end

Metanorma::Registry.instance.register(Metanorma::Pdfa::Processor)

# The :pdfa flavor-table entry: a direct flavor (no base_flavor) on its
# own document model (Metanorma::Pdfa::Document::Root) and PDFA
# processor, which carries the flavor's data/pdfa/config.yaml data and
# fonts over the Ribose pipeline. The HTML renderer is the document
# pipeline's standard renderer; the PDFA theme home is registered by
# Metanorma::Pdfa.register!.
Metanorma::Core::Flavors.register(
  Metanorma::Core::Flavor.new(
    name: :pdfa,
    gem: "metanorma-pdfa",
    model_root: Metanorma::Pdfa::Document::Root,
    processor: Metanorma::Pdfa::Processor,
    pubid_module: nil,
    publisher_abbr: Metanorma::Pdfa::Configuration.publisher_abbr,
    doctype_map: Metanorma::Pdfa::Configuration.doctype_map,
    renderers: { html: lambda do |_document, **_options|
      require "metanorma/html"
      Metanorma::Html::StandardRenderer
    end },
    html_engine: :document,
  ),
)
