# frozen_string_literal: true

# noinspection RubocopInspection
class IssueTemplatesSettingsController < ApplicationController
  before_action :find_project, :find_user
  before_action :authorize, except: %i[preview]

  # The settings are on the project settings tab.
  def index
    redirect_to settings_tab_path
  end

  def edit
    if params[:settings].present?
      update_template_setting
      flash[:notice] = l(:notice_successful_update)
    end
    redirect_to settings_tab_path
  end

  def preview
    @text = params[:settings][:help_message]
    render partial: 'common/preview'
  end

  private

  def settings_tab_path
    settings_project_path(@project, tab: IssueTemplatesSettingsTabHelper::TAB_NAME)
  end

  def find_user
    @user = User.current
  end

  def find_project
    @project = Project.find(params[:project_id])
  rescue ActiveRecord::RecordNotFound
    render_404
  end

  def update_template_setting
    issue_templates_setting = IssueTemplateSetting.find_or_create(@project.id)
    attribute = params[:settings]
    issue_templates_setting.update(enabled: attribute[:enabled],
                                   help_message: attribute[:help_message],
                                   inherit_templates: attribute[:inherit_templates],
                                   should_replaced: attribute[:should_replaced])
  end
end
