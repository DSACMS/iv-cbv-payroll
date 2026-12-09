import { application } from "./application"

import CbvEmployerSearch from "./cbv/employer_search"
import SessionTimeoutPageController from "./cbv/sessions_timeout_controller.js"
import SessionTimeoutModalController from "./cbv/sessions_controller.js"
import HelpController from "./help"
import PollingController from "./polling_controller.js"
import LanguageController from "./language_controller.js"
import CopyLinkController from "./copy_link_controller.js"
import CommonQuestionsController from "./common_questions_controller.js"
import CbvEntryPageController from "./cbv/entry_page_controller.js"
import AdvancedLauncherController from "./advanced_launcher_controller.js"
import LauncherController from "./launcher_controller.js"
import HoursInputController from "./hours_input_controller.js"
import SelfEmployedController from "./self_employed_controller.js"
import ActivityFlowHeaderController from "./activity_flow_header_controller.js"
import ProgressIndicatorUnitsController from "./progress_indicator_units_controller.js"
import DocumentUploadController from "./document_upload_controller.js"
import ErrorSummaryController from "./error_summary_controller.js"
import EducationTermController from "./education_term_controller.js"
import EducationOtherController from "./education_other_controller.js"
import DismissibleAlertController from "./dismissible_alert_controller.js"
import ActivityHubController from "./activity_hub_controller.js"
import ExpiredInvitationController from "./expired_invitation_controller.js"
import EmploymentPayrollNavigationController from "./employment_payroll_navigation_controller.js"
import StaleTabController from "./stale_tab_controller.js"

application.register("cbv-employer-search", CbvEmployerSearch)
application.register("polling", PollingController)
application.register("session", SessionTimeoutModalController)
application.register("help", HelpController)
application.register("language", LanguageController)
application.register("copy-link", CopyLinkController)
application.register("cbv-entry-page", CbvEntryPageController)
application.register("common-questions", CommonQuestionsController)
application.register("session-timeout", SessionTimeoutPageController)
application.register("advanced-launcher", AdvancedLauncherController)
application.register("launcher", LauncherController)
application.register("hours-input", HoursInputController)
application.register("self-employed", SelfEmployedController)
application.register("activity-flow-header", ActivityFlowHeaderController)
application.register("progress-indicator-units", ProgressIndicatorUnitsController)
application.register("document-upload", DocumentUploadController)
application.register("error-summary", ErrorSummaryController)
application.register("education-term", EducationTermController)
application.register("education-other", EducationOtherController)
application.register("dismissible-alert", DismissibleAlertController)
application.register("activity-hub", ActivityHubController)
application.register("expired-invitation", ExpiredInvitationController)
application.register("employment-payroll-navigation", EmploymentPayrollNavigationController)
application.register("stale-tab", StaleTabController)

Turbo.StreamActions.redirect = function () {
  Turbo.visit(this.target)
}
