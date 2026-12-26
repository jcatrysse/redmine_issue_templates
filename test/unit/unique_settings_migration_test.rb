# frozen_string_literal: true

require File.expand_path('../test_helper', __dir__)
require File.expand_path('../../db/migrate/20261226100000_add_unique_index_to_issue_template_settings', __dir__)

class UniqueSettingsMigrationTest < ActiveSupport::TestCase
  PROJECT_IDS = [987_001, 987_002, 987_003].freeze

  def setup
    clean_up
    migrate(:down) if unique_index?
  end

  def teardown
    clean_up
    migrate(:up) unless unique_index?
  end

  def test_up_keeps_the_oldest_row_of_a_project_and_logs_the_settings_it_removes
    same, different, single = PROJECT_IDS
    kept = [insert(same, 'Same'), insert(different, 'Saved last', enabled: true, inherit_templates: true), insert(single, 'Single')]
    insert(same, 'Same')
    removed = [insert(different, nil), insert(different, 'Third', should_replaced: true)]

    output = migrate(:up)

    assert_equal kept, rows.pluck(:id)
    assert_equal ['Same', 'Saved last', 'Single'], rows.pluck(:help_message)
    assert_equal [true, true, false], IssueTemplateSetting.find(kept.second).attributes.values_at('enabled', 'inherit_templates', 'should_replaced')
    assert_equal removed, output.scan(/removed row (\d+)/).flatten.map(&:to_i)
    assert_match(/Project #{different}: kept row #{kept.second} .*"Saved last".*removed row #{removed.second} .*"Third"/, output)
    assert unique_index?
    assert_raises(ActiveRecord::RecordNotUnique) { insert(same, 'Again') }
  end

  def test_down_removes_the_index_and_keeps_the_rows
    id = insert(PROJECT_IDS.first, 'Help')
    migrate(:up)
    assert unique_index?

    migrate(:down)

    assert_not unique_index?
    assert_equal [id], rows.pluck(:id)
  end

  private

  # No transaction: MySQL commits at every change of a table. Not with
  # use_transactional_tests, which also drops the fixtures the test helper has loaded.
  def setup_fixtures(*); end

  def teardown_fixtures; end

  def migrate(direction)
    migration = AddUniqueIndexToIssueTemplateSettings.new
    migration.verbose = true
    capture_io { migration.migrate(direction) }.first
  end

  def unique_index?
    ActiveRecord::Base.connection.index_exists?(:issue_template_settings, :project_id, unique: true)
  end

  def insert(project_id, help_message, attributes = {})
    setting = IssueTemplateSetting.new(attributes.merge(project_id: project_id, help_message: help_message))
    setting.save!(validate: false)
    setting.id
  end

  def rows
    IssueTemplateSetting.where(project_id: PROJECT_IDS).order(:id)
  end

  def clean_up
    rows.delete_all
  end
end
