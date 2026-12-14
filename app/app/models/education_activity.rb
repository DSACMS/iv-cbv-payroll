class EducationActivity < Activity
  include Redactable

  has_redactable_fields(
    school_name: :string,
    contact_name: :string,
    contact_title: :string,
    contact_email: :email,
    contact_phone_number: :string,
    street_address: :string,
    street_address_line_2: :string,
    city: :string,
    state: :string,
    zip_code: :string,
    additional_comments: :string
  )

  include DocumentUploadable

  CREDIT_HOUR_CE_MULTIPLIER = 13
  EDUCATION_TYPES = %w[college_or_university high_school_ged trade_or_technical other].freeze
  SELF_ATTESTED_ENROLLMENT_STATUSES = %w[full_time half_time less_than_half_time unknown].freeze
  SELF_ATTESTED_CREDIT_HOURS_STATUSES = %w[less_than_half_time unknown].freeze
  FIELDS = %w[
    school_name
    street_address
    street_address_line_2
    city
    state
    zip_code
    contact_name
    contact_title
    contact_email
    contact_phone_number
  ].freeze

  has_many :nsc_enrollment_terms, dependent: :destroy

  def self.activity_type
    :education
  end

  validates :education_type, inclusion: { in: EDUCATION_TYPES }, allow_nil: true
  validates :school_name, presence: true, if: :fully_self_attested?
  validates :self_attested_enrollment_status, inclusion: { in: SELF_ATTESTED_ENROLLMENT_STATUSES }, on: :add_your_term
  validates :self_attested_term_start, :self_attested_term_end, presence: true, on: :add_your_term
  validates :credit_hours, numericality: { greater_than_or_equal_to: 0 }, allow_nil: true,
    if: :self_attested_credit_hours_applicable?, on: :add_your_term
  validate :self_attested_term_dates_in_order, on: :add_your_term
  before_validation :clear_inapplicable_self_attested_credit_hours, on: :add_your_term

  enum :data_source, {
    fully_self_attested: "fully_self_attested",
    partially_self_attested: "partially_self_attested",
    validated: "validated"
  }, default: :validated

  # Status is the API request/verification status
  enum :status, {
    unknown: "unknown",
    no_enrollments: "no_enrollments",
    succeeded: "succeeded",
    failed: "failed"
  }, default: :unknown, prefix: :sync

  def self.data_source_from_nsc_results(enrollment_terms, reporting_months:, required_month_count: nil)
    return :partially_self_attested if enrollment_terms.blank?

    reporting_terms = enrollment_terms.select { |term| reporting_months.any? { |month| term.overlaps_month?(month) } }
    latest_terms = NscEnrollmentTerm.enrollment_histories(reporting_terms).map(&:first)
    # A withdrawal at one school must not bypass supplemental details at another.
    # Validated describes the NSC-backed flow, not sufficient enrollment for eligibility.
    return :validated if latest_terms.any? && latest_terms.all?(&:non_enrolled?)

    required_month_count ||= reporting_months.length
    resolver = EducationReportingMonthResolver.new(terms: enrollment_terms, reporting_months: reporting_months)
    sufficient_month_count = resolver.reporting_month_enrollments.count(&:sufficient_enrollment?)

    sufficient_month_count >= required_month_count ? :validated : :partially_self_attested
  end

  def education_type_display
    education_type.present? ? I18n.t("activities.education.types.#{education_type}") : I18n.t("shared.not_applicable")
  end

  def formatted_address
    locality = [ city, state ].compact_blank.join(", ")
    locality_zip = [ locality, zip_code ].compact_blank.join(" ")
    [ street_address, street_address_line_2, locality_zip ].compact_blank.join(", ").presence
  end

  def community_engagement_hours(credit_hours)
    (credit_hours || 0) * CREDIT_HOUR_CE_MULTIPLIER
  end

  def self_attested_term?
    fully_self_attested? && self_attested_term_start.present? && self_attested_term_end.present? && self_attested_enrollment_status.present?
  end

  def self_attested_credit_hours_applicable?
    SELF_ATTESTED_CREDIT_HOURS_STATUSES.include?(self_attested_enrollment_status)
  end

  def self_attested_sufficient_enrollment?
    NscEnrollmentTerm::HALF_TIME_OR_ABOVE_STATUSES.include?(self_attested_enrollment_status)
  end

  def self_attested_enrollment_status_display
    I18n.t("activities.education.add_your_term.edit.enrollment_status_options.#{self_attested_enrollment_status}")
  end

  def self_attested_term_overlaps_month?(month_start)
    self_attested_term? && self_attested_term_start <= month_start.end_of_month && self_attested_term_end >= month_start.beginning_of_month
  end

  def self_attested_reporting_months
    activity_flow.reporting_months.select { |month| self_attested_term_overlaps_month?(month) }
  end

  def self_attested_term_date_display
    return if self_attested_term_start.blank? || self_attested_term_end.blank?

    start_format = self_attested_term_start.year == self_attested_term_end.year ? :abbreviated_month : :abbreviated_month_year
    "#{I18n.l(self_attested_term_start, format: start_format)} - #{I18n.l(self_attested_term_end, format: :abbreviated_month_year)}"
  end

  def less_than_half_time_terms_in_reporting_window
    reporting_range = activity_flow.reporting_window_range
    NscEnrollmentTerm.enrollment_histories(nsc_enrollment_terms)
      .reject { |history| history.first.non_enrolled? }
      .flatten
      .select { |term| !term.non_enrolled? && term.less_than_half_time? && term.within_reporting_window?(reporting_range) }
      .sort_by { |term| [ term.term_begin, term.id ] }
  end

  def has_less_than_half_time_terms?
    less_than_half_time_terms_in_reporting_window.any?
  end

  def review_header_school_name
    school_name.presence || nsc_enrollment_terms.first&.school_name
  end

  def review_description_school_names
    return review_header_school_name unless partially_self_attested?

    school_names = nsc_enrollment_terms.filter_map(&:school_name).uniq.sort
    school_names = [ I18n.t("shared.not_applicable") ] if school_names.empty?
    school_names.to_sentence
  end

  def review_term_credit_hours(term)
    term.attributes["credit_hours"].to_i
  end

  def document_upload_object_title
    if partially_self_attested?
      school_names = document_upload_school_names
      return school_names.first if school_names.one?

      return nil
    end

    school_name
  end

  def manual_education_upload?
    fully_self_attested?
  end

  def document_upload_suggestion_text
    "activities.document_uploads.new.education.suggestions_html"
  end

  def document_upload_header_title_i18n_key
    "activities.education.title_singular"
  end

  def document_upload_terms_to_verify
    return [] unless partially_self_attested?

    nsc_enrollment_terms
      .select do |term|
        term.enrollment_less_than_half_time? ||
          (term.enrollment_enrolled? && (term.supplemental_enrollment_status.present? || term.credit_hours.present?))
      end
      .sort_by { |term| [ term.term_begin || Date.new(1900, 1, 1), term.term_end || Date.new(1900, 1, 1), term.school_name.to_s ] }
  end

  def document_upload_verification_items
    document_upload_terms_to_verify.map do |term|
      details = [ term.supplemental_enrollment_status_display ]
      details << I18n.t("shared.credit_hours", count: ApplicationHelper.format_decimal_amount(term.credit_hours)) if term.credit_hours.present?

      {
        label: I18n.t("activities.education.document_upload_term_label",
          school_name: term.school_name,
          start_date: I18n.l(term.term_begin, format: :short),
          end_date: I18n.l(term.term_end, format: :short)),
        details: details.join(", ")
      }
    end
  end

  def progress_hours_for_month(month_start)
    progress_calculator.progress_hours_for_month(month_start)
  end

  def routing_hours_for_month(month_start)
    progress_calculator.routing_hours_for_month(month_start)
  end

  def sufficient_enrollment_for_month?(month_start)
    progress_calculator.sufficient_enrollment_for_month?(month_start)
  end

  private

  def clear_inapplicable_self_attested_credit_hours
    self.credit_hours = nil unless self_attested_credit_hours_applicable?
  end

  def self_attested_term_dates_in_order
    return if self_attested_term_start.blank? || self_attested_term_end.blank?
    return if self_attested_term_start < self_attested_term_end

    errors.add(:self_attested_term_end, :invalid)
  end

  # No date column -- skip the inherited date validation from Activity
  def date_within_reporting_window; end

  def document_upload_school_names
    document_upload_terms_to_verify.filter_map(&:school_name).uniq
  end

  def progress_calculator
    @progress_calculator ||= EducationActivityProgressCalculator.new(self)
  end
end
