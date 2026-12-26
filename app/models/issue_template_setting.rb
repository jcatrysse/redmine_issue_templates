class IssueTemplateSetting < (defined?(ApplicationRecord) == 'constant' ? ApplicationRecord : ActiveRecord::Base)
  include Redmine::SafeAttributes
  belongs_to :project

  validates_uniqueness_of :project_id
  validates_presence_of :project_id

  safe_attributes 'help_message', 'enabled', 'inherit_templates', 'should_replaced'

  scope :inherit_templates, -> { where(inherit_templates: true) }

  # The project row is locked while a setting is created, so that of two requests at once the
  # second one finds the row instead of failing on the uniqueness validation or the index.
  def self.find_or_create(project_id)
    setting = IssueTemplateSetting.where(project_id: project_id).first
    return setting if setting.present?

    transaction do
      Project.lock.find_by(id: project_id)
      uncached { IssueTemplateSetting.where(project_id: project_id).first } ||
        IssueTemplateSetting.create!(project_id: project_id)
    end
  end

  #
  # Class method
  #
  class << self
    def apply_template_to_child_projects(project_id)
      setting = find_setting(project_id)
      setting.apply_template_to_child_projects
    end

    def unapply_template_from_child_projects(project_id)
      setting = find_setting(project_id)
      setting.unapply_template_from_child_projects
    end

    private

    def find_setting(project_id)
      raise ArgumentError, 'Please specify valid project_id.' if project_id.blank?

      setting = IssueTemplateSetting.where(project_id: project_id).first
      raise ActiveRecord::RecordNotFound if setting.blank?

      setting
    end
  end

  def enable_help?
    enabled == true && !help_message.blank?
  end

  def enabled_inherit_templates?
    inherit_templates
  end

  def child_projects
    project.descendants
  end

  def apply_template_to_child_projects
    update_inherit_template_of_child_projects(true)
  end

  def unapply_template_from_child_projects
    update_inherit_template_of_child_projects(false)
  end

  def get_inherit_templates(tracker = nil)
    return [] unless enabled_inherit_templates?

    project_ids = project.ancestors.collect(&:id)
    tracker = project.trackers.pluck(:tracker_id) if tracker.blank?

    # first: get inherit_templates
    IssueTemplate.get_inherit_templates(project_ids, tracker)
  end

  private

  def update_inherit_template_of_child_projects(value)
    IssueTemplateSetting.where(project_id: child_projects).update_all(inherit_templates: value)
  end
end
