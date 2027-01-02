module IssueTemplatesHelper
  # Where the project's templates are listed for the current user: the settings tab for whoever
  # manages them, the read-only list (reader_path) for the others.
  def template_list_path(project, reader_path)
    return reader_path unless IssueTemplatesSettingsTabHelper.visible?(project)

    settings_project_path(project, tab: IssueTemplatesSettingsTabHelper::TAB_NAME)
  end

  # The heading of a template page: Settings » Issue templates » current, or the read-only list.
  def template_page_title(project, current, reader_label, reader_path)
    if IssueTemplatesSettingsTabHelper.visible?(project)
      title [l(:label_settings), settings_project_path(project)],
            [l(:issue_templates), template_list_path(project, reader_path)], current
    else
      title [reader_label, reader_path], current
    end
  end

  def project_tracker?(tracker, project)
    return false unless tracker.present?

    project.trackers.exists?(tracker.id)
  end

  # SVG icons for the built-in field generator (scripts/components), keyed by sprite name
  def template_field_icons
    %w[help add reload checked del].index_with { |name| sprite_icon(name).to_str }
  end

  def non_project_tracker_msg(flag)
    return '' if flag

    content_tag(:font, sprite_icon('warning', l(:unused_tracker_at_this_project)), class: 'non_project_tracker')
  end

  def template_target_trackers(project, issue_template)
    trackers = project.trackers
    trackers |= [issue_template.tracker] unless issue_template.tracker.blank?
    trackers.collect { |obj| [obj.name, obj.id] }
  end

  def options_for_template_pulldown(options)
    options.map do |option|
      text = option.try(:name).to_s
      tag_builder.content_tag_string(:option, text, option, true)
    end.join("\n").html_safe
  end

  def localize_to_script
    return {
      button_add: l(:button_add),
      button_apply: l(:button_apply),
      button_reset: l(:button_reset),
      enter_value: l(:enter_value, default: "Please enter a value"),
      field_value: l(:field_value),
      help_for_this_field: l(:help_for_this_field),
      label_field_information: l(:label_field_information, default: "Field information"),
      label_builtin_fields_json: l(:label_builtin_fields_json, default: "JSON for fields"),
      label_select_field: l(:label_select_field, default: "Select a field"),
      unavailable_fields_for_this_tracker: l(:unavailable_fields_for_this_tracker, default: "Unavailable field for this tracker"),
    }
  end
end
