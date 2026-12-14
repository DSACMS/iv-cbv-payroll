# frozen_string_literal: true

class LinkOffComponent < ViewComponent::Base
  def call
    tag.div(class: "link-off-icon", aria: { hidden: true }) do
      render Uswds::Icon.new(name: "link_off")
    end
  end
end
