# frozen_string_literal: true

class CommonQuestionsComponent < ViewComponent::Base
  def initialize(heading_id:)
    @heading_id = heading_id
  end
end
