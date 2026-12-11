# frozen_string_literal: true

class WarningIconComponent < ViewComponent::Base
  def call
    tag.div(class: "warning-icon", aria: { hidden: true }) do
      render Uswds::Icon.new(name: "warning")
    end
  end
end
