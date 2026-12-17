namespace :db do
  namespace :local do
    task :smoke => :environment do
      CbrainSystemChecks.check([:a002_ensure_Rails_can_find_itself])
      PortalSystemChecks.check([:a000_ensure_models_are_preloaded, :z000_ensure_we_have_a_local_ssh_agent])
      worker = Bourreau.find_by_name!('LocalBourreau')
      abort('Bourreau is not responding') unless worker.is_alive?(:ping, true)
      provider = DataProvider.find_by_name!('LocalStorage')
      tool = Tool.find_by_name!('Diagnostics')
      config = ToolConfig.find_by!(:tool_id => tool.id, :bourreau_id => worker.id, :version_name => 'local')
      params = CbrainTask::Diagnostics.default_launch_args.transform_values { |v| v.is_a?(Numeric) ? v.to_s : v }
      params[:interface_userfile_ids] = []
      task = CbrainTask::Diagnostics.create!(:user_id => User.admin.id,
        :group_id => User.admin.own_group.id, :bourreau_id => worker.id,
        :tool_config_id => config.id, :results_data_provider_id => provider.id,
        :description => 'Apple container deployment smoke test', :status => 'New', :params => params)
      puts "Created Diagnostics task #{task.id}"
      worker.send_command_wakeup_workers
      90.times do
        task.reload
        if task.status == 'Completed'
          report = Userfile.find(task.params[:report_id])
          report.sync_to_cache
          abort('Diagnostics report was not saved') unless File.size?(report.cache_full_path)
          puts "PASS: task #{task.id} completed and saved report #{report.id} (#{report.name})"
          break
        end
        abort("Task #{task.id}: #{task.status}") if task.status =~ /Failed|Terminated/
        sleep 2
      end
      abort("Task #{task.id} timed out in #{task.status}") unless task.status == 'Completed'
    end
  end
end
