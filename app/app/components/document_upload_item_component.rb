# frozen_string_literal: true

class DocumentUploadItemComponent < ViewComponent::Base
  def initialize(filename:, remove_path: nil, pdf: false, **html_attributes)
    @filename = filename
    @remove_path = remove_path
    @pdf = pdf
    @html_attributes = html_attributes
  end
end
