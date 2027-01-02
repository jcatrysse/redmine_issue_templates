# frozen_string_literal: true

# The templates the lists of a project show: the project settings tab and the read-only lists.
class ProjectTemplateListing
  attr_reader :project

  def initialize(project)
    @project = project
  end

  def tracker_ids
    @tracker_ids ||= project.trackers.pluck(:id)
  end

  def apply_all_projects?
    Setting.plugin_redmine_issue_templates['apply_global_template_to_all_projects'].to_s == 'true'
  end

  # { tracker => the project's issue templates of that tracker }, for the trackers that have any
  def issue_template_map
    project_templates = IssueTemplate.search_by_project(project.id)
    tracker_map { |tracker_id| project_templates.search_by_tracker(tracker_id).sorted }
  end

  def note_template_map
    note_templates = NoteTemplate.search_by_project(project.id).sorted
    tracker_map { |tracker_id| note_templates.search_by_tracker(tracker_id) }
  end

  def inherit_templates
    @inherit_templates ||= IssueTemplateSetting.find_or_create(project.id).get_inherit_templates
  end

  # With global templates applied to all projects, the project's inherited templates replace them.
  def global_issue_templates
    return [] if apply_all_projects? && inherit_templates.present?

    GlobalIssueTemplate.get_templates_for_project_tracker(apply_all_projects? ? nil : project.id, tracker_ids)
  end

  def global_note_templates
    GlobalNoteTemplate.get_templates_for_project_tracker(apply_all_projects? ? nil : project.id, tracker_ids)
  end

  private

  def tracker_map
    tracker_ids.each_with_object({}) do |tracker_id, map|
      templates = yield(tracker_id)
      map[Tracker.find(tracker_id)] = templates if templates.any?
    end
  end
end
