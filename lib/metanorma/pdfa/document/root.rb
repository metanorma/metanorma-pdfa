# frozen_string_literal: true

require "metanorma-ribose"

module Metanorma
  module Pdfa
    module Document
      # PDFA documents follow the Ribose (generic/standoc) schema. A class
      # of their own lets the flavor table tell them apart from Ribose
      # ones, so the PDFA theme is used.
      class Root < Metanorma::Ribose::Document::Root
      end
    end
  end
end
