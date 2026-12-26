# frozen_string_literal: true

class AddUniqueIndexToIssueTemplateSettings < ActiveRecord::Migration[5.2]
  class Setting < ActiveRecord::Base
    self.table_name = 'issue_template_settings'
  end

  # The plugin has always read and saved the oldest row of a project, and refused to save it
  # while there was a second one. So the oldest row holds the settings that were saved last.
  def up
    Setting.where.not(project_id: nil).group(:project_id).having('COUNT(*) > 1').pluck(:project_id).sort.each do |project_id|
      kept, *duplicates = Setting.where(project_id: project_id).order(:id).to_a
      duplicates.each do |duplicate|
        removal = "kept row #{kept.id} #{values(kept)}, removed row #{duplicate.id} #{values(duplicate)}"
        say "Project #{project_id}: #{removal}" if values(duplicate) != values(kept)
        duplicate.delete
      end
    end

    add_index :issue_template_settings, :project_id, unique: true
  end

  def down
    remove_index :issue_template_settings, :project_id
  end

  private

  def values(setting)
    setting.attributes.except('id', 'project_id')
  end
end
