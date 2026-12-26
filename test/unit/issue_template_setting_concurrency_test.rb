# frozen_string_literal: true

require File.expand_path('../test_helper', __dir__)

class IssueTemplateSettingConcurrencyTest < ActiveSupport::TestCase
  PROJECT_ID = 987_654

  def setup
    clean_up
    now = Time.current
    Project.insert_all!([{ id: PROJECT_ID, name: 'Concurrency', identifier: 'concurrency-settings', status: 1,
                           lft: 987_654, rgt: 987_655, created_on: now, updated_on: now }])
  end

  def teardown
    clean_up
  end

  def test_find_or_create_at_the_same_time_makes_one_setting
    # Between the uniqueness validation and the insert: time for the other thread.
    pause = -> { sleep 0.5 }
    IssueTemplateSetting.set_callback(:validation, :after, pause)
    ids = Array.new(2) { Thread.new { find_or_create_in_a_request } }.map(&:value)

    assert_equal 1, IssueTemplateSetting.where(project_id: PROJECT_ID).count
    assert_equal 1, ids.uniq.size
    assert IssueTemplateSetting.find(ids.first).update(help_message: 'Help!')
  ensure
    IssueTemplateSetting.skip_callback(:validation, :after, pause)
  end

  private

  # No transaction: each thread needs to see what the other one committed. Not with
  # use_transactional_tests, which also drops the fixtures the test helper has loaded.
  def setup_fixtures(*); end

  def teardown_fixtures; end

  # With the query cache, as in a request.
  def find_or_create_in_a_request
    ActiveRecord::Base.connection_pool.with_connection do
      ActiveRecord::Base.cache { IssueTemplateSetting.find_or_create(PROJECT_ID).id }
    end
  end

  def clean_up
    IssueTemplateSetting.where(project_id: PROJECT_ID).delete_all
    Project.where(id: PROJECT_ID).delete_all
  end
end
