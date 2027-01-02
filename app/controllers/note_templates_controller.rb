# frozen_string_literal: true

class NoteTemplatesController < ApplicationController
  include ProjectTemplatesCommon
  layout 'base'
  helper :issue_templates
  menu_item :issues

  def index
    respond_to do |format|
      format.html { render_index_html }
      format.api do
        note_templates = NoteTemplate.search_by_project(@project.id).sorted
        visible_templates = note_templates.select { |template| template.loadable?(user_id: User.current.id) }
        render locals: { note_templates: visible_templates }
      end
    end
  end

  def new
    @note_template ||= NoteTemplate.new(author: @user, project: @project)
    render render_form_params
  end

  def create
    @note_template = NoteTemplate.new(template_params)
    @note_template.author = User.current
    @note_template.project = @project
    save_and_flash(:notice_successful_create, :new) && return
  end

  def update
    # Workaround in case author id is null
    @note_template.author = User.current if @note_template.author.blank?
    @note_template.safe_attributes = template_params
    @note_template.role_ids =
      if template_params.key?(:role_ids)
        template_params[:role_ids]
      else
        @note_template.note_visible_roles.pluck(:role_id)
      end

    save_and_flash(:notice_successful_update, :show)
  end

  # load template description
  def load
    note_template_id = template_params[:note_template_id]
    template_type = template_params[:template_type]

    if template_type.present? && template_type == 'global'
      project_id = template_params[:project_id]
      note_template = GlobalNoteTemplate.find(note_template_id)

      # prevent to load if the template visibility does not match.
      raise ActiveRecord::RecordNotFound unless note_template.loadable?(user_id: User.current.id, project_id: project_id)
      # and only where it is offered (see GlobalNoteTemplate.visible_note_templates_condition)
      unless User.current.admin?
        project = Project.find(project_id)
        raise ActiveRecord::RecordNotFound unless User.current.allowed_to?(:show_issue_templates, project) &&
                                                  (apply_all_projects? || note_template.project_ids.include?(project.id))
      end
    else
      note_template = NoteTemplate.find(note_template_id)
      # prevent to load if the template visibility does not match.
      raise ActiveRecord::RecordNotFound unless User.current.allowed_to?(:show_issue_templates, note_template.project) &&
                                                note_template.loadable?(user_id: User.current.id)
    end

    render plain: note_template.template_json
  rescue ActiveRecord::RecordNotFound
    render_404
  end

  def list_templates
    tracker_id = params[:tracker_id]
    project_id = params[:project_id]

    note_templates = NoteTemplate.visible_note_templates_condition(
      user_id: User.current.id, project_id: project_id, tracker_id: tracker_id
    ).sorted

    global_note_templates = GlobalNoteTemplate.visible_note_templates_condition(
      user_id: User.current.id, project_id: project_id, tracker_id: tracker_id
    ).sorted

    respond_to do |format|
      format.html do
        render action: '_list_note_templates',
               layout: false,
               locals: { note_templates: note_templates, global_note_templates: global_note_templates }
      end
    end
  end

  private

  def find_object
    # only templates of the project the permission was checked on, and that the list shows
    @note_template = NoteTemplate.find_by!(id: params[:id], project_id: @project.id)
    raise ActiveRecord::RecordNotFound unless @note_template.loadable?(user_id: User.current.id)
  rescue ActiveRecord::RecordNotFound
    render_404
  end

  def template_params
    params.require(:note_template)
          .permit(:note_template_id, :project_id, :template_type, :tracker_id, :name, :memo, :description,
                  :enabled, :author_id, :position, :visibility, role_ids: [])
  end

  def template
    @note_template
  end

  def render_form_params
    { layout: !request.xhr?,
      locals: { note_template: template, project: @project } }
  end
end
