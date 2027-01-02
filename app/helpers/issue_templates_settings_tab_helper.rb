# frozen_string_literal: true

# The "Issue templates" tab of the project settings, for whoever may edit the project's templates
# or its template settings, the way core offers Versions and Categories.
module IssueTemplatesSettingsTabHelper
  TAB_NAME = 'issue_templates'

  def self.visible?(project, user = User.current)
    return false if project.nil?

    user.allowed_to?(:edit_issue_templates, project) || user.allowed_to?(:manage_issue_templates, project)
  end

  def project_settings_tabs
    tabs = super
    return tabs unless IssueTemplatesSettingsTabHelper.visible?(@project) # rubocop:disable Rails/HelperInstanceVariable

    tab = { name: TAB_NAME, partial: 'issue_templates_settings/tab', label: :issue_templates }
    position = tabs.index { |t| t[:name] == 'categories' }
    position ? tabs.insert(position + 1, tab) : tabs.push(tab)
  end
end
