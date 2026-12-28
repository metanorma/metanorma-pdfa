# frozen_string_literal: true

require "metanorma-ribose"

module Metanorma
  module Pdfa
    # PDFA compiles through the Ribose document pipeline (the Ribose
    # Asciidoctor converter, presentation XML and PDF/doc adapters; the
    # processor's Asciidoctor backend is therefore :ribose). The PDFA
    # processor adds the flavor's own configuration: the input-header
    # attribute overrides and the PDFA fonts.
    class Processor < Metanorma::Ribose::Processor
      def initialize # rubocop:disable Lint/MissingSuper
        @short = :pdfa
        @input_format = :asciidoc
        @asciidoctor_backend = :ribose
      end

      def version
        "Metanorma::Pdfa #{Metanorma::Pdfa::VERSION}"
      end

      # The flavor's own configuration model (data/pdfa/config.yaml),
      # carrying the document-attribute overrides.
      def flavor_data
        Metanorma::Pdfa::Configuration.data
      end

      # Apply the PDFA flavor's configuration to the input header:
      # file-based overrides, value attributes, and the doctype and stage
      # maps. The flavor owns its data; no taste is consulted.
      def process_input_adoc_overrides(attrs, options)
        flavor_data.process_input_adoc_overrides(attrs, options)
        true
      end

      # The flavor's declared fonts: the Ribose pipeline's manifest
      # overlaid with the typefaces and weights the PDFA stylesheets ask
      # of them.
      def fonts_manifest
        super.merge(Metanorma::Pdfa::Configuration.fonts_manifest)
      end
    end
  end
end
