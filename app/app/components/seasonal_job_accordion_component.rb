# frozen_string_literal: true

class SeasonalJobAccordionComponent < ViewComponent::Base
  def initialize(flow:, heading_level: 3, tracking_page: nil)
    @flow = flow
    @heading_level = heading_level
    @tracking_options =
      if tracking_page
        {
          data_action: "click->common-questions#view",
          data_section_identifier: "seasonal_job",
          data_page: tracking_page
        }
      else
        {}
      end
  end

  def render?
    @flow.reporting_window_months < 12
  end
end
