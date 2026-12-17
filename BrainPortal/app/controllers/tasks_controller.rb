
#
# CBRAIN Project
#
# Copyright (C) 2008-2012
# The Royal Institution for the Advancement of Learning
# McGill University
#
# This program is free software: you can redistribute it and/or modify
# it under the terms of the GNU General Public License as published by
# the Free Software Foundation, either version 3 of the License, or
# (at your option) any later version.
#
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
# GNU General Public License for more details.
#
# You should have received a copy of the GNU General Public License
# along with this program.  If not, see <http://www.gnu.org/licenses/>.
#

# RESTful controller for the CbrainTask resource.
class TasksController < ApplicationController

  Revision_info=CbrainFileRevision[__FILE__] #:nodoc:

  api_available :except => [:update, :destroy, :zenodo, :create_zenodo, :reset_zenodo ]

  before_action :login_required

  # Lists tasks accessible to the authenticated user.
  def index
    @scope      = scope_from_session

    # Default sorting order and batch mode
    if api_request?
      scope_default_order(@scope, 'updated_at', :desc)
    else
      scope_default_order(@scope, 'rank')
      @scope.custom[:batch] = true if @scope.custom[:batch].nil?
    end

    @scope.pagination ||= Scope::Pagination.from_hash({ :per_page => 25 })
    @base_scope   = user_scope(current_user.available_tasks)
      #.includes([:bourreau, :user, :group])
    @custom_scope = custom_scope(@base_scope)
    @view_scope   = @scope.apply(@custom_scope)

    # Display totals
    @total_tasks       = @view_scope.count
    @total_space_known = @view_scope.sum(:cluster_workdir_size)
    @total_space_unkn  = @view_scope
      .where(:cluster_workdir_size => nil)
      .where('cluster_workdir IS NOT NULL')
      .count

    # Batch mode & pagination
    single_batch    = @scope.filters.any? { |f| f.attribute == 'batch_id' }
    @showing_batch  = @scope.custom[:batch] && single_batch

    if ! api_request? && @scope.custom[:batch] && ! single_batch
      @tasks = @scope.pagination.apply(@view_scope.group(:batch_id).count.to_a)
      @tasks.map! do |id, count|
        first = @view_scope
            .where(:batch_id => id)
            .order(['cbrain_tasks.rank', 'cbrain_tasks.level', 'cbrain_tasks.id'])
            .first

        { :batch => id, :first => first, :count => count } if first
      end
      @tasks.compact!
    else
      @tasks = @scope.pagination.apply(@view_scope, api_request?).to_a
      if ! api_request?
        @tasks.map! do |task|
          { :batch => task.batch_id, :first => task, :count => 1 }
        end
      end
    end

    # Bourreaux status
    @bourreau_status = Bourreau.find_all_accessible_by_user(current_user)
      .map { |b| [b.id, b.online?] }
      .to_h

    # Save the modified scope object
    scope_to_session(@scope)

    respond_to do |format|
      format.html
      format.js
      format.xml  { render :xml  => @tasks.sort_by(&:id).for_api_xml }
      format.json { render :json => @tasks.sort_by(&:id).for_api     }
    end
  end

  # Renders a set of tasks associated with a batch.
  def batch_list
    @scope = scope_from_session('tasks#index')
    @scope.order.clear

    @base_scope = custom_scope(user_scope(
      current_user
        .available_tasks
        .real_tasks
        .where(:batch_id => params[:batch_id])
        #.includes([:bourreau, :user, :group])
    ))

    @tasks = @scope.apply(@base_scope)
      .order(['cbrain_tasks.rank', 'cbrain_tasks.level', 'cbrain_tasks.id'])
      .map { |task| { :batch => task.batch_id, :first => task, :count => 1 } }

    @bourreau_status = Bourreau
      .find_all_accessible_by_user(current_user)
      .map { |b| [b.id, b.online?] }
      .to_h

    @row_fetch = true

    render :partial => 'tasks_display', :layout => false
  end


  # Returns a task's status, restartability, and results location.
  #
  # GET /tasks/1
  # GET /tasks/1.xml
  def show
    task_id     = params[:id]
    @scope      = scope_from_session('tasks#index')

    @task              = current_user.available_tasks.find(task_id)
    @task_batch_count  = current_user.available_tasks.where(:batch_id => @task.batch_id).count

    @task.add_new_params_defaults # auto-adjust params with new defaults if needed
    @run_number        = params[:run_number] || @task.run_number

    @stdout_lim        = params[:stdout_lim].to_i
    @stdout_lim        = 2000 if @stdout_lim <= 100 || @stdout_lim > 999999

    @stderr_lim        = params[:stderr_lim].to_i
    @stderr_lim        = 2000 if @stderr_lim <= 100 || @stderr_lim > 999999

    if ((! api_request?) || params[:get_task_outputs]) && @task.full_cluster_workdir.present? && ! @task.workdir_archived?
      begin
        @task.capture_job_out_err(@run_number,@stdout_lim,@stderr_lim) # PortalTask method: sends command to bourreau to get info
        @task.script_text = nil unless current_user.has_role?(:admin_user)
      rescue Errno::EADDRNOTAVAIL, # all sorts of things can go wrong here
             Errno::ECONNREFUSED,
             Errno::ECONNRESET,
             EOFError,
             CbrainException,
             ActiveResource::ServerError,
             ActiveResource::TimeoutError,
             ActiveResource::MethodNotAllowed,
             ActiveResource::ResourceNotFound
        flash.now[:notice] = t('tasks.flash.bourreau_not_available', name: @task.bourreau.name )
        @task.cluster_stdout = "Execution Server is DOWN!"
        @task.cluster_stderr = "Execution Server is DOWN!"
        @task.script_text    = nil
      end
    end

    # This variable can be used by the task's _show_params partial
    # to selectively display pieces of information based on the
    # current version of the tool, using things like @tool_config.is_at_least_version('2.0.0).
    @tool_config = @task.tool_config

    respond_to do |format|
      format.html # show.html.erb
      format.xml   { render :xml  => @task.for_api_xml }
      format.json  { render :json => @task.for_api     }
    end
  end

  def new #:nodoc:

    # NOTE: Sep 2021 The entire logic while entering this action is
    # to be redesigned. We should require a tool_config_id as a preference,
    # and a tool_id + bourreau_id as a second option (and then maybe not at all)

    # This ID normally implies both what tool and what bourreau to use
    tool_config_id = params[:tool_config_id].presence
    # These two are fallback for compatibility reasons
    tool_id        = params[:tool_id].presence
    bourreau_id    = params[:bourreau_id].presence

    # SANITY CHECKS ON TOOL_CONFIG_ID, TOOL_ID and BOURREAU_ID
    autoconfig = false
    if tool_config_id # the prefered method
      @tool_config = ToolConfig.find(tool_config_id)
      if ! @tool_config.can_be_accessed_by?(current_user)
         raise ActiveRecord::RecordNotFound.new("Cannot access ToolConfig ##{tool_config_id}")
      end
    else # Try to propose a version; usually that's when we get just a tool_id
      if tool_id.blank?
        flash[:error] = t('tasks.flash.select_a_tool')
        redirect_to :controller  => :userfiles, :action  => :index
        return
      end
      tool = Tool.find(tool_id)
      if ! tool.can_be_accessed_by?(current_user)
         raise ActiveRecord::RecordNotFound.new("Cannot access Tool ##{tool_id}")
      end
      bourreau_id = Bourreau.find_all_accessible_by_user(current_user).where(:online => true).pluck(:id) if bourreau_id.nil? # try them all
      toolconfigs = ToolConfig.where(
         :bourreau_id => bourreau_id,
         :tool_id     => tool.id,
      ).order(:created_at).to_a
      toolconfigs.reject! { |tc| ! tc.can_be_accessed_by?(current_user) }
      if toolconfigs.empty?
        flash[:error] = t('tasks.flash.no_tool_versions', name: tool.name)
        redirect_to :controller  => :userfiles, :action  => :index
        return
      end
      @tool_config = toolconfigs.last
      autoconfig = true
    end

    # Now that we sanitized the tool config...
    tool           = @tool_config.tool
    tool_id        = @tool_config.tool_id
    tool_config_id = @tool_config.id
    bourreau_id    = @tool_config.bourreau_id

    # Create the new task object
    @task       = tool.cbrain_task_class.new
    @toolname   = tool.name

    # Our new task object needs some initializing
    @task.bourreau_id    = bourreau_id
    @task.tool_config_id = tool_config_id
    @task.user           = current_user
    @task.group_id       = current_assignable_group.id
    @task.status         = "New"
    @task.params         = @task.wrapper_default_launch_args.clone

    # Filter list of files as provided by the get request
    file_ids = params[:file_ids] || []
    if @tool_config.try(:inputs_readonly) || @task.class.properties[:readonly_input_files]
      access = :read
    else
      access = :write
    end
    @files   = Userfile.find_accessible_by_user(file_ids, current_user, :access_requested => access) rescue []
    if @files.count == 0
      flash[:error] = t('tasks.flash.select_writable_file')
      redirect_to :controller  => :userfiles, :action  => :index
      return
    end

    # Check that input files are accessible from selected Bourreau
    if @task.bourreau_id
      dp_ids_of_inputs = @files.map(&:data_provider_id).uniq
      bad_dps = DataProvider.where(:id => dp_ids_of_inputs).to_a.select do |dp|
        ! dp.rr_allowed_syncing?(@task.bourreau)
      end
      if bad_dps.present?
        bad_dp_report = # this report should be made into a view code partial or something, this code is ugly
          t('tasks.flash.bad_dp_report_header', name: @task.bourreau.name )
        bad_dps.each do |dp|
          num_files =  @files.count { |f| f.data_provider_id == dp.id }
          bad_dp_report +=
            t('tasks.flash.bad_dp_report_line', name: dp.name, count: num_files)
        end
        bad_dps.select { |dp|
          dp.is_a?(UserkeyFlatDirSshDataProvider) &&
          dp.user.get_ssh_key_install_date(@task.bourreau_id).blank?
        }.each { |dp|
          bad_dp_report += t('tasks.flash.bad_dp_report_ssh_note', name: dp.name, login: dp.user.login)
        }
        flash[:error] = bad_dp_report
        redirect_to :controller  => :userfiles, :action  => :index
        return
      end
    end

    @task.params[:interface_userfile_ids] = @files.map(&:id)

    # Other common instance variables, such as @data_providers and @bourreaux
    initialize_common_form_values

    # Custom initializing
    message = @task.wrapper_before_form
    unless message.blank?
      if message =~ /error/i
        flash.now[:error] = message
      else
        flash.now[:notice] = message
      end
    end

    # Warn about archived files
    archived_files = @files.select { |f| f.is_a?(FileCollection) && f.archived? }
    if archived_files.present?
        flash.now[:notice] ||= ""
        flash.now[:notice]  += t('tasks.flash.archived_files_warning', names: archived_files.map(&:name).join(", "))
    end

    # Print message of the tool config was 'guessed'
    if autoconfig
      flash.now[:notice] ||= ""
      flash.now[:notice]  += t('tasks.flash.autoconfig_chosen', version: @tool_config.version_name, name: @task.bourreau.name)
      #@task.errors.add(:tool_config_id, "was chosen for you, make sure this is what you want.")
    end

    # Generate the form.
    respond_to do |format|
      format.html # new.html.erb
    end

  # Catch any exception and re-raise them with a proper redirect.
  rescue => ex
    if ex.is_a?(CbrainException) && ex.redirect.nil?
      ex.redirect = { :controller => :userfiles, :action => :index }
    end
    raise ex
  end

  def edit #:nodoc:
    @task        = current_user.available_tasks.find(params[:id])
    @task.add_new_params_defaults # auto-adjust params with new defaults if needed
    @toolname    = @task.name
    @tool_config = @task.tool_config

    if @task.class.properties[:cannot_be_edited]
      flash[:error] = t('tasks.flash.not_editable')
      redirect_to :action => :show, :id => params[:id]
      return
    end

    if @task.status !~ /Completed|Failed|Duplicated|Terminated/
      flash[:error] = t('tasks.flash.active_not_editable')
      redirect_to :action => :show, :id => params[:id]
      return
    end

    # In order to edit older tasks that don't have :interface_userfile_ids
    # set, we initialize an empty one.
    params = @task.params
    params[:interface_userfile_ids] ||= []

    # Old API stored the data_provider_id in params, so move it
    @task.results_data_provider_id ||= params[:data_provider_id]
    params.delete(:data_provider_id) # keep it clean

    # Other common instance variables, such as @data_providers and @bourreaux
    initialize_common_form_values
    @bourreaux = [ @task.bourreau ] # override so we leave only one, even a non-active bourreau

    # Generate the form.
    respond_to do |format|
      format.html # edit.html.erb
    end

  end

  # Creates a task.
  def create
    flash[:notice]     = ""
    flash[:error]      = ""
    flash.now[:notice] = ""
    flash.now[:error]  = ""

    new_task_params = task_params() # filters and censors

    @task           = create_initial_task_from_form(new_task_params, params[:tool_id])
    @tool_config    = @task.tool_config # for access in view

    # Give a task the ability to do a refresh of its form
    commit_name     = extract_params_key([ :refresh, :load_preset, :delete_preset, :save_preset ])
    commit_name     = :refresh if params[:commit] =~ @task.refresh_form_regex
    if commit_name == :refresh
      initialize_common_form_values
      flash.now[:notice] += @task.wrapper_refresh_form
      @task.valid? if @task.errors.empty?
      render :action => :new
      return
    end

    # Handle preset loads/saves
    unless @task.class.properties[:no_presets]
      if commit_name == :load_preset || commit_name == :delete_preset || commit_name == :save_preset
        handle_preset_actions
        initialize_common_form_values
        render :action => :new
        return
      end
    end

    # Callback: custom initialization before launching
    messages = ""
    messages += @task.wrapper_after_form

    # New behavior: user *must* provide a destination data provider;
    # we can't really force it in the model with a require_presence_of
    # because of the large history of old tasks that don't have
    # the attribute set.
    if @task.results_data_provider_id.blank? || @task.results_data_provider.blank?
      @task.errors.add(:results_data_provider_id, t('tasks.errors.results_data_provider_missing'))
    end

    if @tool_config && @tool_config.bourreau.present? && ! @tool_config.bourreau.online?
      @task.errors.add(:tool_config_id, t('tasks.errors.bourreau_offline'))
    end

    if @task.errors.any? || ! @task.valid?
      flash.now[:error] += messages
      initialize_common_form_values
      respond_to do |format|
        format.html { render :action => 'new' }
        format.xml  { render :xml  => @task.errors, :status => :unprocessable_content }
        format.json { render :json => @task.errors, :status => :unprocessable_content }
      end
      return
    end

    # Prepare final list of tasks; from the one maintask object we have,
    # we get a full array of clones of that task in tasklist
    tasklist,ftl_message = @task.wrapper_final_task_list

    # Revalidate everything for all the tasks in the new tasklist
    # This is kind of costly, but we have no choices if special validation
    # modules have been loaded for after_form().
    # As soon as any task in the task list is not valid, we stop checking and
    # return to the form.
    af_messages = "" # 'after_form' messages
    tasklist.each_with_index do |task,idx|
      af_messages += task.wrapper_after_form
      af_messages  = af_messages.split("\n").uniq.join("\n") # remove duplicate messages, if any
      next if task.errors.empty? && task.valid? # move on to next task if everything ok

      # Found at least one faulty task, so inform user
      task.errors.each { |err| @task.errors.add((err.attribute || :base),err.message) } # copy error messages, if any
      @task.errors.add(:base, t('tasks.errors.invalid_task_in_set'))
      flash.now[:error] += af_messages

      # Re-render the form
      initialize_common_form_values
      respond_to do |format|
        format.html { render :action => 'new' }
        format.xml  { render :xml  => @task.errors, :status => :unprocessable_content }
        format.json { render :json => @task.errors, :status => :unprocessable_content }
      end
      return
    end

    # Create a bunch of tasks and launch them, either in background or in foreground
    tl_messages = create_tasklist_from_initial_task(@task,tasklist)

    flash[:notice] += t('tasks.flash.launching', pretty_name: @task.pretty_name, count: tasklist.size)
    flash[:notice] += "\n#{af_messages.strip}" if af_messages.present?
    flash[:notice] += "\n#{ftl_message.strip}" if ftl_message.present?
    flash[:notice] += "\n#{tl_messages.strip}" if tl_messages.present?

    # Increment the number of times the user has launched this particular tool
    tool_id                           = @task.tool.id
    top_tool_ids                      = current_user.meta[:top_tool_ids] || {}
    top_tool_ids[tool_id]             = (top_tool_ids[tool_id].presence || 0) + 1
    current_user.meta[:top_tool_ids]  = top_tool_ids rescue nil # the rescue is in case of race conditions :-(

    respond_to do |format|
      format.html { redirect_to :controller => :tasks, :action => :index }
      format.xml  { render :xml  => tasklist.sort_by(&:id).for_api_xml }
      format.json { render :json => tasklist.sort_by(&:id).for_api     }
    end
  end

  def update #:nodoc:

    flash[:notice]     = ""
    flash[:error]      = ""
    flash.now[:notice] = ""
    flash.now[:error]  = ""

    id         = params[:id]
    @task      = current_user.available_tasks.find(id)
    old_params = @task.params.clone
    @task.add_new_params_defaults # auto-adjust params with new defaults if needed

    # Save old attributes and update the current task to reflect
    # the form's content.
    new_task_attr          = task_params # not the TASK's params[], the REQUEST's params[]
    new_task_attr.delete(:batch_id) # cannot be changed.

    old_tool_config  = @task.tool_config
    old_bourreau     = @task.bourreau
    @task.attributes = new_task_attr # just updates without saving
    @task.restore_untouchable_attributes(old_params)

    # Bourreau ID must stay the same; tool config must be one associated with it
    @task.bourreau = old_bourreau
    unless @task.tool_config && @task.tool_config.bourreau_id == old_bourreau.id
      @task.tool_config = old_tool_config
    end

    # Security checks
    @task.user_id  = @task.changed_attributes['user_id']  || @task.user_id   unless current_user.available_users.map(&:id).include?(@task.user_id)
    @task.group_id = @task.changed_attributes['group_id'] || @task.group_id  unless current_user.assignable_groups.map(&:id).include?(@task.group_id)

    # Give a task the ability to do a refresh of its form
    commit_name = extract_params_key([ :refresh, :load_preset, :delete_preset, :save_preset ], :whatever)
    commit_name = :refresh if params[:commit] =~ @task.refresh_form_regex
    if commit_name == :refresh
      initialize_common_form_values
      flash[:notice] += @task.wrapper_refresh_form
      @task.valid? if @task.errors.empty?
      render :action => :edit
      return
    end

    # Handle preset loads/saves
    unless @task.class.properties[:no_presets]
      if commit_name == :load_preset || commit_name == :delete_preset || commit_name == :save_preset
        handle_preset_actions
        initialize_common_form_values
        @bourreaux = [ @task.bourreau ] # override so we leave only one, even a non-active bourreau
        @task.valid?
        render :action => :edit
        return
      end
    end

    # Final update to the task object, this time we save it.
    messages = ""
    begin
      messages += @task.wrapper_after_form
    rescue CbrainError, CbrainNotice => ex
      @task.errors.add(:base, t('activerecord.errors.models.portal_task.in_form', :kind => ex.class.to_s.sub(/Cbrain/,""), :error => ex.message))
    end

    unless @task.errors.empty? && @task.valid?
      initialize_common_form_values
      flash.now[:error] += messages
      render :action => 'edit'
      return
    end

    # Log revision number of portal.
    @task.addlog_current_resource_revision

    # Log task params changes
    @task.log_params_changes(old_params,@task.params)

    # Log and save normal attributes of the task
    @task.save_with_logging(current_user, %w( results_data_provider_id ))

    flash[:notice] += messages + "\n" unless messages.blank?
    flash[:notice] += t('tasks.flash.params_saved')
    redirect_to :action => :show, :id => @task.id
  end

  # Allows user to update attributes of multiple tasks.
  def update_multiple
    @scope = scope_from_session('tasks#index')

    # Construct task_ids and batch_ids
    task_ids   = Array(params[:tasklist]  || [])
    batch_ids  = Array(params[:batch_ids] || [])
    batch_ids << nil if batch_ids.delete('nil')
    task_ids  += filtered_scope(CbrainTask.where(:batch_id => batch_ids)).pluck('cbrain_tasks.id')
    task_ids   = task_ids.map(&:to_i).uniq

    commit_name = extract_params_key([ :update_user_id, :update_group_id, :update_results_data_provider_id, :update_tool_config_id ])

    # If commit_name undef
    unless commit_name.present?
      flash[:error] = t('tasks.flash.no_operation')
      redirect_to :action => :index, :format  => request.format.to_sym
      return
    end

    unable_to_update = ""
    new_task_attr    = task_params
    field_to_update  =
      case commit_name
        when :update_user_id
          new_user_id = new_task_attr[:user_id].to_i
          unable_to_update = "user"   if
          ! current_user.available_users.where(:id => new_user_id).exists?
          :user
        when :update_group_id
          new_group_id = new_task_attr[:group_id].to_i
          unable_to_update = "project" if
          ! current_user.assignable_groups.where(:id => new_group_id).exists?
          :group
        when :update_results_data_provider_id
          new_dp_id = new_task_attr[:results_data_provider_id].to_i
          unable_to_update = "data provider" if
          ! DataProvider.find_all_accessible_by_user(current_user).where(:id => new_dp_id).exists?
          :results_data_provider
        when :update_tool_config_id
          new_tool_config = ToolConfig.find(new_task_attr[:tool_config_id].to_i)
          unable_to_update = "tool version" if
            ! new_tool_config.bourreau_and_tool_can_be_accessed_by?(current_user)
          :tool_config
        else
        :unknown
      end

    if unable_to_update.present?
      flash[:error] = t('tasks.flash.no_access_to', type: unable_to_update )
      redirect_to :action => :index, :format  => request.format.to_sym
      return
    end

    # For unknown field
    if field_to_update == :unknown
      flash[:error] = t('tasks.flash.unknown_field')
      redirect_to :action => :index, :format  => request.format.to_sym
      return
    end

    do_in_spawn   = task_ids.size > 5
    success_list  = []
    failed_list   = {}

    CBRAIN.spawn_with_active_records_if(do_in_spawn,current_user,"Sending update to tasks") do
      accessible_bourreau = Bourreau.find_all_accessible_by_user(current_user)
      tasklist            = CbrainTask.where(:id => task_ids, :bourreau_id => accessible_bourreau).all.to_a

      # Remove tasks who aren't accessible by current_user
      new_tasklist = tasklist.dup
      new_tasklist.reject! { |task| ! task.has_owner_access?(current_user) }
      failed_tasks = tasklist - new_tasklist
      failed_list[t('tasks.update_notifications.no_access')]  = failed_tasks if failed_tasks.present?
      tasklist     = new_tasklist

      operation =
        case field_to_update
          when :user
            ["update", {:user_id => new_user_id}]
          when :group
            user_to_avail_group_ids = {}
            new_tasklist = tasklist.dup
            new_tasklist.reject! do |task|
              t_uid = task.user_id
              # Task user need to have access to new group
              user_to_avail_group_ids[t_uid] ||= User.find(t_uid).assignable_group_ids.index_by { |id| id }
              (! user_to_avail_group_ids[t_uid][new_group_id])
            end
            failed_tasks = tasklist - new_tasklist
            failed_list[t('tasks.update_notifications.group_not_accessible')] = failed_tasks if failed_tasks.present?
            tasklist     = new_tasklist
            ["update", {:group_id => new_group_id}]
          when :results_data_provider
            user_to_avail_dp_ids = {}
            new_tasklist = tasklist.dup
            new_tasklist.reject! do |task|
              t_uid = task.user_id
              # Task user need to have access to new data provider
              user_to_avail_dp_ids[t_uid] ||= DataProvider.find_all_accessible_by_user(User.find(t_uid)).index_by { |dp| dp.id }
              (! user_to_avail_dp_ids[t_uid][new_dp_id])
            end
            failed_tasks = tasklist - new_tasklist
            failed_list[t('tasks.update_notifications.provider_not_accessible')] = failed_tasks if failed_tasks.present?
            tasklist     = new_tasklist
            ["update", {:results_data_provider_id => new_dp_id}]
          when :tool_config
            user_to_avail_new_tool_config = {}
            old_tcid_to_tool_id           = {}
            new_tasklist = tasklist.dup
            new_tasklist.reject! do |task|
              t_uid    = task.user_id
              old_tcid = task.tool_config_id
              old_bid  = task.bourreau_id
              # Task user need to have access to bourreau and tool linked to tool_config
              user_to_avail_new_tool_config[t_uid] ||= new_tool_config.bourreau_and_tool_can_be_accessed_by?(User.find(t_uid)) ? 1 : 0
              # old tool_config and new tool_config need to concern same tool
              old_tcid_to_tool_id[old_tcid] ||= ToolConfig.find(old_tcid).tool_id
              # (user has access to new tc)                     (new tc is same tool as old tc)                         (new tc has same bourreau as old tc)
              (user_to_avail_new_tool_config[t_uid] == 0) || (old_tcid_to_tool_id[old_tcid] != new_tool_config.tool_id) || (old_bid != new_tool_config.bourreau_id)
            end
            failed_tasks = tasklist - new_tasklist
            failed_list[t('tasks.update_notifications.tool_config_error')] = failed_tasks if failed_tasks.present?
            tasklist     = new_tasklist
            ["update", {:tool_config_id => new_tool_config.id}]
        end

      tasklist.each { |task| success_list << task if task.send(*operation) }

      if do_in_spawn
        # Message for successful actions
        if success_list.present?
          notice_message_sender(t('tasks.update_notifications.success'), success_list)
        end
        # Message for failed actions
        if failed_list.present?
          error_message_sender(t('tasks.update_notifications.failure'), failed_list)
        end
      end

    end # End of spawn_if block

    if do_in_spawn
      flash[:notice] = t('tasks.flash.updating_in_background')
    else
     flash[:notice] = t('tasks.flash.updated', count: success_list.count ) if success_list.present?
     failure_count  = 0
     failed_list.each_value { |v| failure_count += v.size }
     flash[:error]  = t('tasks.flash.update_failed', count: failure_count) if failure_count > 0
    end

    redirect_to :action => :index, :format  => request.format.to_sym
  end

  # Applies an operation to tasks selected by task or batch ID. Supported
  # operations include deleting and archiving tasks.
  #
  # This action handles requests to modify the status of a given task.
  # Potential operations are:
  # [*Hold*] Put the task on hold (while it is queued).
  # [*Release*] Release task from <tt>On Hold</tt> status (i.e. put it back in the queue).
  # [*Suspend*] Stop processing of the task (while it is on cpu).
  # [*Resume*] Release task from <tt>Suspended</tt> status (i.e. continue processing).
  # [*Terminate*] Kill the task, while maintaining its temporary files and its entry in the database.
  # [*Delete*] Kill the task, delete the temporary files and remove its entry in the database.
  # [*Archive*] Archive the content of task work folder
  def operation
    @scope = scope_from_session('tasks#index')

    # Validate the presence of operation
    operation  = params[:operation]
    if operation.nil? || operation.empty? || (! operation.is_a?(String))
      flash[:notice] = t('tasks.flash.list_refreshed')
      respond_to do |format|
        format.html { redirect_to :action => :index }
        format.json { render :json => { :message => 'No operation selected' } }
      end
      return
    end

    # Create/filter/parse/validate the list of tasks
    tasklist   = Array(params[:tasklist]).compact
    batch_ids  = Array(params[:batch_ids]).compact
    tasklist  += filtered_scope(CbrainTask.where(:batch_id => batch_ids)).pluck("cbrain_tasks.id") if batch_ids.present?
    tasklist   = tasklist.map(&:to_i).uniq
    tasklist   = current_user.available_tasks.where(:id => tasklist).pluck(:id)
    tasklist   = CbrainTask
      .where(:id => tasklist)
      .to_a
      .map { |task| task.id if task.has_owner_access?(current_user) }
      .compact

    if tasklist.empty?
      flash[:error] = t('tasks.flash.no_tasks_selected')
      respond_to do |format|
        format.html { redirect_to :action => :index }
        format.json { render :json => { :message => 'No tasks selected' } }
      end
      return
    end

    # Some security validations
    dup_bourreau_id = params[:dup_bourreau_id].presence # for 'duplicate' operation
    archive_dp_id   = params[:archive_dp_id].presence   # for 'archive as file' operation
    dup_bourreau_id = nil unless dup_bourreau_id && Bourreau.find_all_accessible_by_user(current_user).where(:id => dup_bourreau_id).exists?
    archive_dp_id   = nil unless archive_dp_id   && DataProvider.find_all_accessible_by_user(current_user).where(:id => archive_dp_id).exists?
    nozip           = params[:nozip].present?  && current_user.has_role?(:admin_user) # for archiving without compression, admin only

    # This does the actual work and returns info about the
    # successes and failures.
    results = apply_operation(operation.downcase, tasklist,
      :dup_bourreau_id => dup_bourreau_id,
      :archive_dp_id   => archive_dp_id,
      :nozip           => nozip
    )

    # Prepare counters for how many tasks affected.
    skipped_list = results[:skipped_list]
    success_list = results[:success_list]
    failed_list  = results[:failed_list]

    failure_size  = 0
    failed_list.each_value  { |v| failure_size += v.size }
    skipped_size  = 0
    skipped_list.each_value { |v| skipped_size += v.size }
    flash[:notice]  = t('tasks.flash.tasks_notified', ok: success_list.size, skipped: skipped_size, failed: failure_size )
    flash[:notice] += t('tasks.flash.see_ongoing_tab') if results[:bac_ids].present?

    respond_to do |format|
      format.html { redirect_to :action => :index }
      format.js   { redirect_to :action => :index }
      format.json { render :json => results }
      format.xml  { render :xml  => results }
    end
  end # method 'operation'

  # This applies an 'operation' to a set of tasks, like 'delete', or
  # 'archive' or 'terminate'. Since the operations are performed by
  # the bourreaux, not the portals, a message is sent to those bourreaux.
  #
  # +options+ contains some more parameters for tasks being archived
  # or duplicated.
  #
  # Returns a simple hash with some list for successes, failures and
  # skipped operations
  def apply_operation(operation, taskids, options = {})

    # Some other parameters
    dup_bourreau_id = options[:dup_bourreau_id] # for 'duplicate' operation
    archive_dp_id   = options[:archive_dp_id]   # for 'archive as file' operation
    nozip           = options[:nozip]           # for 'archive as file' and 'archive' operation

    # Prepare counters for how many tasks affected.
    skipped_list = {}
    success_list = []
    failed_list  = {}

    # Background Activity lookup table
    operation_to_bac = {
      "terminate"    => BackgroundActivity::TerminateTask,
      "archive"      => BackgroundActivity::ArchiveTaskWorkdir,
      "archive_file" => BackgroundActivity::ArchiveTaskWorkdir,
      "unarchive"    => BackgroundActivity::UnarchiveTaskWorkdir,
      "zap_wd"       => BackgroundActivity::RemoveTaskWorkdir,
      "save_wd"      => BackgroundActivity::SaveTaskWorkdir,
      "hold"         => BackgroundActivity::HoldTask,
      "release"      => BackgroundActivity::ReleaseTask,
      "suspend"      => BackgroundActivity::SuspendTask,
      "resume"       => BackgroundActivity::ResumeTask,
      "duplicate"    => BackgroundActivity::DuplicateTask,
      "recover"      => BackgroundActivity::RecoverTask,
      "restart_setup"       => BackgroundActivity::RestartTask,
      "restart_cluster"     => BackgroundActivity::RestartTask,
      "restart_postprocess" => BackgroundActivity::RestartTask,
    }

    # The weird new indentation starting here is because a 'spawn' wrapping block was removed.

      tasks = CbrainTask.where(:id => taskids).to_a
      bacs  = [] # for reporting back through API

      # Go through tasks, grouped by bourreau
      grouped_tasks = tasks.group_by(&:bourreau_id)
      grouped_tasks.each do |pair_bid_tasklist|
        bid       = pair_bid_tasklist[0]
        btasklist = pair_bid_tasklist[1]
        begin

          # MASS DELETE
          if operation == 'delete'

            # Three sublists, to optimize the delete
            can_be_just_deleted = btasklist
              .select { |t| t.cluster_workdir.blank? && t.workdir_archive_userfile_id.blank? }
            have_archive_local_delete = btasklist
              .select { |t| t.cluster_workdir.blank? && t.workdir_archive_userfile_id.present? }
            must_remote_delete = btasklist - can_be_just_deleted - have_archive_local_delete

            # Local delete of tasks with no workdirs and no archives
            can_be_just_deleted.each do |t|
              begin
                t.destroy
                success_list << t.id
              rescue => e
                failed_list[e.message] ||= []
                failed_list[e.message] << t.id
              end
            end

            # Local deletion of tasks with no workdirs but with archives
            bac=BackgroundActivity::DestroyTaskWithoutWorkdir.local_new(current_user.id, have_archive_local_delete.map(&:id))
            bac.save # The .save will just be ignored if the items list is empty
            bacs << bac if bac.id
            success_list += have_archive_local_delete.map(&:id)

            # Remote deletion of tasks with workdirs
            bac=BackgroundActivity::DestroyTask.local_new(current_user.id, must_remote_delete.map(&:id),bid)
            bac.save # The .save will just be ignored if the items list is empty
            bacs << bac if bac.id
            success_list += must_remote_delete.map(&:id)

            next
          end

          # MASS NEW STATUS
          new_status  = OperationToNewStatus[operation] # from HTML form keyword to Task object keyword
          oktasks = btasklist.select do |t|
            AllowedOperationsHash[[t.status,new_status]]
          end
          if oktasks.size > 0
            bac_klass = operation_to_bac[operation]
            cb_error t('tasks.errors.no_bac_class_for_operation', operation: operation ) if ! bac_klass

            bac = bac_klass.local_new(current_user.id, oktasks.map(&:id), bid, {})
            bac.options[:nozip]                    = nozip           if nozip && operation =~ /^archive(_file)?$/
            bac.options[:archive_data_provider_id] = archive_dp_id   if operation == 'archive_file'
            bac.options[:dup_bourreau_id]          = dup_bourreau_id if operation == 'duplicate'
            bac.options[:atwhat]                   = 'Setup'         if operation == 'restart_setup'
            bac.options[:atwhat]                   = 'Cluster'       if operation == 'restart_cluster'
            bac.options[:atwhat]                   = 'PostProcess'   if operation == 'restart_postprocess'
            bac.save
            bacs << bac if bac.id
          end
          success_list += oktasks.map(&:id)
          skippedtasks = btasklist - oktasks
          skipped_list["Tasks have incompatible states"] = skippedtasks.map(&:id) if skippedtasks.present?
        rescue => e
          failed_list[e.message] ||= []
          failed_list[e.message]  += btasklist.map(&:id)
        end
      end # foreach bourreaux' tasklist

    # End of weird indentation

    # This may contain nothing at all if all work was done in background...
    results =  {
      :skipped_list => skipped_list,
      :success_list => success_list,
      :failed_list  => failed_list,
      :bac_ids      => bacs.map(&:id),
    }

    return results
  end



  #####################################################################
  # Zenodo Publishing Actions
  #####################################################################

  # GET /tasks/:id/zenodo
  def zenodo #:nodoc:
    task_id     = params[:id]
    @task = current_user.available_tasks.find(task_id)

    # Check stuff
    cb_error t('tasks.errors.zenodo_not_capable'), :redirect => task_path(@task) unless
      @task.has_zenodo_capabilities?
    cb_error t('tasks.errors.zenodo_no_token'), :redirect => task_path(@task) unless
      current_user.has_zenodo_credentials?
    cb_error t('tasks.errors.zenodo_task_archived'), :redirect => task_path(@task) if
      @task.archived_status
    cb_error t('tasks.errors.zenodo_bourreau_unavailable'), :redirect => task_path(@task) unless
      @task.bourreau.is_alive?
    cb_error t('tasks.errors.zenodo_not_owner'), :redirect => task_path(@task) if
      current_user.id != @task.user_id

    # Any of these can be nil
    combined_dep_id   = @task.zenodo_deposit_id.presence # 'main-1234' or 'sandbox-1234'
    zsite, deposit_id = (combined_dep_id || "").split("-") # "main", "1234"

    # What files this task is supposed to upload
    zenodo_userfile_ids = @task.zenodo_outputfile_ids
    @zenodo_userfiles   = zenodo_userfiles_from_ids(zenodo_userfile_ids)
    if (@zenodo_userfiles.compact.empty?)
      cb_error t('tasks.errors.zenodo_no_outputs'), :redirect => task_path(@task)
    end

    # Figure out at what 'step' of the process we are at:
    #
    #   1- Nothing done yet, so present the form for the user
    #   2- A deposit has been created on zenodo and files are being uploaded in background
    #   3- A deposit has been created on zenodo and files have finished uploading
    #   4- The deposit has been published by the user
    #
    # All these steps can be repeated more than once: when
    # the deposits are on the zenodo sandbox (any number of times)
    # or the main zenodo (only once). This is tracked by a variable
    # 'zsite' with values of 'main' or 'sandbox', and it usually
    # prefixes the value of the deposit ID in the CbrainTask and Userfile
    # attribute :zenodo_deposit_id . See @combined_dep_id above.

    # For steps 2, 3 and 4: find the zenodo deposit from Zenodo
    if deposit_id.present?
      init_zenodo_client(zsite)
      @zenodo_deposit = find_existing_deposit(deposit_id)
      if @zenodo_deposit.nil?
        # Oh? It must have been deleted? TODO: check if still the case after published?
        message = t('tasks.flash.zenodo_deposit_disappeared', id: deposit_id , site: zsite )

        # Zap task's deposit info
        @task.zenodo_deposit_id = nil
        @task.save!
        @task.addlog(message)

        # Zap userfiles' deposit info
        @zenodo_userfiles.compact.each do |userfile|
          next unless userfile.zenodo_deposit_id == combined_dep_id
          userfile.zenodo_deposit_id = nil
          userfile.save!
          userfile.addlog(message)
        end

        flash.now[:notice] = message
        combined_dep_id = zsite = deposit_id = nil # so we enter step 1 code below
      else # Record DOI if needed
        if @zenodo_deposit.submitted && @zenodo_deposit.metadata.doi.present?
          zenodo_doi = @zenodo_deposit.metadata.doi
          if @task.zenodo_doi.blank?
            @task.update_column(:zenodo_doi, zenodo_doi)
            @task.addlog("Zenodo DOI added: #{zenodo_doi}")
          end
          @zenodo_userfiles.compact.each do |userfile|
            next if userfile.zenodo_doi.present?
            userfile.update_column(:zenodo_doi, zenodo_doi)
            userfile.addlog("Zenodo DOI added: #{zenodo_doi}")
          end
        end
      end
    end

    # Step 1: ask the task for what we need to build a new zenodo deposit
    # This sets up what's needed to render the initial form.
    if combined_dep_id.blank?
      @zenodo_deposit  = @task.base_zenodo_deposit
      @zenodo_metadata = @zenodo_deposit.metadata || ZenodoClient::DepositMetadata.new

      # Adjustments: creators
      author = current_user.full_name.sub(/\s+(\S+)\s*$/,"")
      last   = Regexp.last_match.try(:[],1)
      author = "#{last}, #{author}" if last.present?
      @zenodo_metadata.creators ||= []
      @zenodo_metadata.creators.unshift(ZenodoClient::Author.new( :name => author )) unless
        @zenodo_metadata.creators.any? { |a| a.name == author }
    end

    # All good for rendering the zenodo status page
    return # renders zenodo.html.erb

  end

  # POST /tasks/:id/create_zenodo
  def create_zenodo #:nodoc:
    task_id = params[:id]
    @task   = current_user.available_tasks.find(task_id)

    if @task.zenodo_doi.present?
      cb_error t('tasks.errors.zenodo_already_published'), :redirect => zenodo_task_path(@task)
    elsif @task.zenodo_deposit_id.present?
      cb_error t('tasks.errors.zenodo_already_created'), :redirect => zenodo_task_path(@task)
    end

    @zenodo_deposit     = ZenodoClient::Deposit.new(         zenodo_deposit_params.to_h          )
    @zenodo_metadata    = ZenodoClient::DepositMetadata.new( zenodo_deposit_metadata_params.to_h )
    zenodo_userfile_ids = @task.zenodo_outputfile_ids
    @zenodo_userfiles   = zenodo_userfiles_from_ids(zenodo_userfile_ids)

    # Adjustements: related files. All outputs that are already present
    # with another DOI are just refered to as such.
    related = @zenodo_userfiles
      .select { |u| u.zenodo_doi.present? }
      .map    { |u| ZenodoClient::RelatedIdentifier.new(:identifier => u.zenodo_doi, :relation => 'hasPart') }
    if related.present?
      @zenodo_metadata.related_identifiers ||= []
      @zenodo_metadata.related_identifiers  += related
    end

    # Validate the deposit structure.
    # We can't validate the metadata struct because even though
    # many fields are mandatory, they can be left blank during the
    # initial creation.
    if (! @zenodo_deposit.valid?)
      flash.now[:error] = t('tasks.flash.zenodo_deposit_invalid')
      render :zenodo
      return
    end

    # Create it on zenodo
    zsite       = init_zenodo_client(params[:zsite]) # 'main' or 'sandbox'
    new_deposit = create_initial_deposit(@zenodo_deposit, @zenodo_metadata)

    # Record in task
    @task.zenodo_deposit_id = "#{zsite}-#{new_deposit.id}"
    @task.save_with_logging(current_user, [ :zenodo_deposit_id ])

    # Upload files and data in background
    background_upload_task_info_to_deposit(new_deposit, @task, @zenodo_userfiles) # forks

    redirect_to :action => :zenodo

  rescue ZenodoClient::ApiError => ex
    if ex.message == 'FORBIDDEN'
      cb_error t('tasks.errors.zenodo_deposit_create_failed'), :redirect => task_path(@task)
    else
      raise ex
    end
  end

  # This action resets a task that has been prepared or published
  # to the zenodo sandbox, so it can be either published again on
  # the sandbox or published to the official zenodo site. Once
  # published on the official zenodo site, it can't be reset.
  def reset_zenodo
    task_id = params[:id]
    @task   = current_user.available_tasks.find(task_id)

    if @task.zenodo_doi.present? && ! @task.zenodo_doi.starts_with?(ZenodoHelper::ZenodoSandboxDOIPrefix)
      cb_error t('tasks.errors.zenodo_cannot_reset')
    end

    # Remember original IDs
    orig_deposit_id         = @task.zenodo_deposit_id
    orig_doi                = @task.zenodo_doi

    # Reset task
    @task.zenodo_deposit_id = nil
    @task.zenodo_doi        = nil
    @task.save_with_logging(current_user, [ :zenodo_deposit_id, :zenodo_doi ])

    # Reset all files
    zenodo_userfile_ids = @task.zenodo_outputfile_ids
    @zenodo_userfiles   = zenodo_userfiles_from_ids(zenodo_userfile_ids)
    @zenodo_userfiles.compact.each do |userfile|
      next if userfile.zenodo_doi.present? && ! userfile.zenodo_doi.starts_with?(ZenodoHelper::ZenodoSandboxDOIPrefix)
      userfile.zenodo_deposit_id = nil if userfile.zenodo_deposit_id == orig_deposit_id
      userfile.zenodo_doi        = nil if userfile.zenodo_doi        == orig_doi
      userfile.save_with_logging(current_user, [ :zenodo_deposit_id, :zenodo_doi ])
    end

    # Attempt to remove the deposit on Zenodo; if it's published
    # it will not be deleted no matter how much we try.
    zsite, deposit_id = (orig_deposit_id || "").split("-") # "main", "1234"
    init_zenodo_client(zsite)
    depo_api = ZenodoClient::DepositsApi.new
    depo_api.delete_deposit(deposit_id.to_i) rescue 'ignore'

    redirect_to :action => :zenodo
  end

  private

  # Returns a list of userfiles out of the
  # +ids+ ; nil elements are left in the array if
  # any id matches a missing file or a file not
  # accessible by the current user.
  def zenodo_userfiles_from_ids(ids) #:nodoc:
    ids.map do |id|
      Userfile
        .find_all_accessible_by_user(current_user)
        .where(:id => id)
        .first # we allow nils: it means the task returned an ID of a missing/unaccessible file
    end
  end

  def zenodo_server_by_zsite(zsite) #:nodoc:
    zsite == 'main' ?
      'zenodo.org'  :
      'sandbox.zenodo.org'
  end

  def token_by_zsite(zsite) #:nodoc:
    token = zsite == 'main'             ?
      current_user.zenodo_main_token    :
      current_user.zenodo_sandbox_token
    token.presence.try(:strip)
  end

  def init_zenodo_client(zsite) #:nodoc:
    zsite  = zsite == 'main' ? 'main' : 'sandbox' # sanitize
    token  = token_by_zsite(zsite)
    server = zenodo_server_by_zsite(zsite)
    ZenodoClient.configure do |config|
      config.api_key['access_token'] = token
      config.host                    = server
      #config.debugging               = true # will print info on stdout; WARNING binary junk!
    end
    # Let's be nice with the poor sysadmins who look at logs
    ZenodoClient::ApiClient.default.user_agent =
      "CBRAIN/#{CBRAIN::CBRAIN_StartTime_Revision}/ZenodoClient/#{ZenodoClient::VERSION}"
    zsite
  end

  def find_existing_deposit(deposit_id) #:nodoc:
    depo_api = ZenodoClient::DepositsApi.new
    deposit  = depo_api.get_deposit(deposit_id.to_i)
    deposit
  rescue ZenodoClient::ApiError => ex
    return nil if ex.message == 'GONE'
    raise
  end

  def create_initial_deposit(deposit, metadata) #:nodoc:
    # Create the Deposit
    depo_api    = ZenodoClient::DepositsApi.new
    new_deposit = depo_api.create_deposit(deposit)

    # Add metadata
    nested               = ZenodoClient::NestedDepositMetadata.new
    nested.metadata      = metadata
    metadata.upload_type = 'dataset'
    deposit              = depo_api.put_deposit(new_deposit.id, nested)

    # Return the deposit
    deposit
  end

  def background_upload_task_info_to_deposit(deposit, task, userfiles) #:nodoc:

    # Select which files to upload
    userfiles = userfiles
      .compact
      .reject { |u| u.zenodo_deposit_id.present? }
      .reject { |u| u.zenodo_doi.present? }

    # Note: because of a problem with libcurl not being thread-safe and fork-safe,
    # I have for the moment disabled the ability to upload files in background;
    # instead the "1.times" block below will upload in synchronous mode, blocking
    # the user interface.... :-(
    #
    # Attempts made to solve this:
    #   Typhoeus::Pool.easies.each(&:reset)
    #   Typhoeus::Pool.clear
    #
    #   Ethon::Curl.cleanup (before and/or after fork)
    #   Ethon::Curl.init
    #
    #   Ethon::Curl.global_cleanup (before and/or after fork)
    #   Ethon::Curl.global_init(0x03) # not needed, Ethon::Easy.new does it already

    #CBRAIN.spawn_with_active_records_if(userfiles.present?, current_user, 'UploadToZenodo') do
    1.times do # non-forking alternative to spawn block

      errors   = [] # array of one line text messages
      uploaded = [] # array of one line text messages

      # Real userfiles
      userfiles.each_with_index do |userfile,idx|
        begin
          #Process.setproctitle "ZenodoUpload ID=#{userfile.id} #{idx+1}/#{userfiles.size}"
          upload_userfile_to_deposit(deposit, userfile)
          uploaded << t('tasks.zenodo_notifications.file', name: userfile.name, id: userfile.id)
        rescue => ex
          errors   << t('tasks.zenodo_notifications.file_error', name: userfile.name, id: userfile.id, error: "#{ex.class}: #{ex.message}")
        end
      end

      # Contact bourreau and get task's out, err and script
      #Process.setproctitle "ZenodoUpload Task Info ID=#{task.id}"
      task.capture_job_out_err(task.run_number,100_000,100_000) rescue nil # nums are number of lines

      # Captured special data
      pretty_json_task = JSON.pretty_generate(task.for_api)
      runtime_info     = JSON.pretty_generate(task.struct_runtime_info)
      boutiques_path   = task.class.generated_from.descriptor_path rescue nil
      boutiques_json   = boutiques_path.to_s.ends_with?(".json") ? File.read(boutiques_path) : nil
      er1 = upload_text_data_to_deposit(deposit, task.script_text,    "main_cbrain_script-#{task.run_id}.sh")
      er2 = upload_text_data_to_deposit(deposit, task.cluster_stdout, "captured_stdout-#{task.run_id}.log"  )
      er3 = upload_text_data_to_deposit(deposit, task.cluster_stderr, "captured_stderr-#{task.run_id}.log"  )
      er4 = upload_text_data_to_deposit(deposit, task.getlog,         "cbrain_log-#{task.run_id}.log"       )
      er5 = upload_text_data_to_deposit(deposit, pretty_json_task,    "cbrain_task-#{task.run_id}.json"     )
      er6 = upload_text_data_to_deposit(deposit, runtime_info,        "runtime_info-#{task.run_id}.json"    )
      er7 = upload_text_data_to_deposit(deposit, boutiques_json,      "boutiques-#{task.run_id}.json"       ) if boutiques_json
      [ er1, er2, er3, er4, er5, er6, er7 ].each { |er| errors << er if er.present? }

      if errors.present?
        Message.send_message(current_user,
          :message_type  => 'error',
          :header        => t('tasks.zenodo_notifications.failure_header'),
          :description   => t('tasks.zenodo_notifications.failure_description'),
          :variable_text => t('tasks.zenodo_notifications.for_files', count: errors.size) + errors.join("\n")
        )
      end

      if uploaded.present?
        Message.send_message(current_user,
          :message_type  => 'notice',
          :header        => t('tasks.zenodo_notifications.success_header'),
          :description   => t('tasks.zenodo_notifications.success_description'),
          :variable_text => t('tasks.zenodo_notifications.for_files', count: uploaded.size) + uploaded.join("\n")
        )
      end
    end
  end

  def upload_userfile_to_deposit(deposit, userfile) #:nodoc:
    is_col = userfile.is_a?(FileCollection)

    # Identify the content
    userfile.sync_to_cache
    content_path = userfile.cache_full_path
    content_name = userfile.name
    content_path = create_tmp_tar_for_filecollection(deposit, userfile) if is_col
    content_name = userfile.name + ".tar.gz"                            if is_col

    # Upload
    dep_file = upload_file_content_to_deposit(deposit.id, content_path, content_name)

    # Log info in userfile
    zsite = deposit.links[:self].to_s =~ /sandbox/ ? 'sandbox' : 'main' # one way to guess
    userfile.addlog("Uploaded to Zenodo in Deposit #{deposit.id} with ID #{dep_file.id}")
    userfile.zenodo_deposit_id = "#{zsite}-#{deposit.id}"
    userfile.save
  ensure
    File.unlink(content_path) if is_col && content_path.present? && File.file?(content_path)
  end

  def upload_text_data_to_deposit(deposit, text, filename) #:nodoc:
    cb_error t('tasks.errors.no_content') if text.blank?

    # Prep temp file
    tmpdir = "/tmp/zenodo-upload-#{deposit.id}"
    Dir.mkdir(tmpdir, 0700) unless Dir.exist?(tmpdir)
    content_path = "#{tmpdir}/#{filename}"
    File.open(content_path, "w:BINARY") { |fh| fh.write(text) }

    # Upload
    upload_file_content_to_deposit(deposit.id, content_path, filename)

    return nil # it means all is OK
  rescue => ex
    return t('tasks.zenodo_notifications.text_file_error', name: filename, error: "#{ex.class}: #{ex.message}")
  ensure
    File.unlink(content_path) rescue nil
  end

  # This assumes filecollection has already been sychronized
  def create_tmp_tar_for_filecollection(deposit, filecollection) #:nodoc:
    cache   = filecollection.cache_full_path
    tmpdir  = "/tmp/zenodo-upload-#{deposit.id}"
    tmpbase = "#{tmpdir}/#{filecollection.name}.tar.gz"
    Dir.mkdir(tmpdir, 0700) unless Dir.exist?(tmpdir)
    ret     = system "cd #{cache.parent.to_s.bash_escape} && tar -czf #{tmpbase} #{filecollection.name.bash_escape}"
    cb_error t('tasks.errors.tmp_tar_failed', id: filecollection.id ) unless ret
    tmpbase
  end

  def upload_file_content_to_deposit(deposit_id, file_path, filename) #:nodoc:
    # Upload
    filesapi = ZenodoClient::FilesApi.new
    file_h   = File.open(file_path,"r:BINARY")
    dep_file = filesapi.create_file(deposit_id, file_h, filename)
    file_h.close rescue true # hope it's ok

    # Rename? Sometimes necessary
    zen_filename = dep_file.filename # can be different
    if zen_filename != filename
      dep_file.filename = filename
      ok = filesapi.update_file(deposit_id, dep_file.id, dep_file) rescue nil # sometimes it crashes
      dep_file.filename = zen_filename if ! ok # reset it back, we couldn't rename it.
    end

    dep_file
  end



  #####################################################################
  # Private Methods For Form Support
  #####################################################################

  private

  def task_params #:nodoc:
    task_attr = params.require_as_params(:cbrain_task).permit(
      :user_id, :group_id, :description, :status,
      :bourreau_id, :tool_config_id,
      :batch_id,
      :results_data_provider_id, :params => {}
    )
    # There are way too many 'params' in the next bit of code. Two different
    # concepts with the same name... :-(
    task_params = params.require_as_params(:cbrain_task).require_as_params(:params)
    task_params.permit!
    task_attr[:params] = task_params
    task_attr
  end

  def zenodo_deposit_params #:nodoc:
    zen_params = params.require_as_params(:zenodo_deposit).permit(
      # :title # for the moment just that
    )
    zen_params
  end

  def zenodo_deposit_metadata_params #:nodoc:
    zen_meta_params = params.require_as_params(:zenodo_deposit_metadata).permit(
      :title, :description, :community, :creators => [:name]
    )
    zen_meta_params[:creators] ||= []
    zen_meta_params[:creators].reject! { |creator| creator[:name].blank? }
    zen_meta_params
  end



  #####################################################################
  # Task Creation Private Methods
  #####################################################################

  private

  # Part of the create() process for a task
  #
  # Code extracted from the old monolithic 'create'
  def create_initial_task_from_form(new_task_info, tool_id = nil) #:nodoc:

    # Safety check
    cb_error t('tasks.errors.bad_params_argument') unless
      new_task_info.is_a?(ActionController::Parameters) and new_task_info.permitted?

    # For historical reasons, the web interface sends both a tool_id and a tool_config_id.
    # Only the tool_config_id is really necessary, as itself the tool_config object supplies
    # the tool_id and the bourreau_id.
    # For support with the external APIs, we'll try to guess missing values if we
    # only receive a tool_config_id.
    params_tool_config_id = new_task_info[:tool_config_id] # can be nil
    tool_config           = ToolConfig.find(params_tool_config_id) rescue nil
    tool_config           = nil unless tool_config && tool_config.can_be_accessed_by?(current_user) &&
                             tool_config.bourreau_and_tool_can_be_accessed_by?(current_user)
    if tool_config
      params[:tool_id]            = tool_config.tool_id     # replace whatever was there or not, tool_id is not CbrainTask parameters
      new_task_info[:bourreau_id] = tool_config.bourreau_id # replace whatever was there or not
    else
      new_task_info[:tool_config_id] = nil # ZAP value, it's incorrect; will likely cause a validation error later on.
    end

    # Validate the batch_id
    new_task_info[:batch_id] = nil unless
      new_task_info[:batch_id].present? &&
      current_user.cbrain_tasks.real_tasks.where(:id => new_task_info[:batch_id]).count == 1

    # A brand new task object!
    tool             = tool_config ? tool_config.tool : current_user.available_tools.where(:id => tool_id).first
    task_class       = tool_config ? tool_config.tool.cbrain_task_class : tool.cbrain_task_class
    task             = task_class.new(new_task_info)
    task.user_id   ||= current_user.id
    task.group_id  ||= current_assignable_group.id
    task.status      = "New" if task.status.blank? || task.status !~ /Standby/ # Standby is special.

    # Extract the Bourreau ID from the ToolConfig
    if tool_config && tool_config.bourreau
      task.bourreau = tool_config.bourreau
    else
      task.errors.add(:base, t('tasks.errors.select_server_and_version'))
    end

    # Security checks
    task.user     = current_user           unless current_user.available_users.map(&:id).include?(task.user_id)
    task.group    = current_user.own_group unless current_user.assignable_group_ids.include?(task.group_id)

    # Log revision number of portal.
    task.addlog_current_resource_revision
    task.addlog_context(self,"Created by #{current_user.login}")

    return task
  end

  # Part of the create() process for a task
  #
  # Code extracted from the old monolithic 'create'
  def create_tasklist_from_initial_task(maintask,tasklist) #:nodoc:

    messages = ""

    # Detect automatic parallelism support; in that case
    # the tasks are created in the 'Standby' state, then
    # passed to the CbrainTask::Parallelizer class to
    # launch (one or many) parallelizer objects too.
    parallel_size = nil
    prop_parallel = maintask.class.properties[:use_parallelizer] # true, or a number
    tc_ncpus      = maintask.tool_config.ncpus || 1
    if prop_parallel && (tc_ncpus > 1)
      if prop_parallel.is_a?(Integer) && prop_parallel > 1
        parallel_size = tc_ncpus < prop_parallel ? tc_ncpus : prop_parallel # min of the two
      else
        parallel_size = tc_ncpus
      end
      parallel_size = nil if parallel_size < 2 # no need then
    end

    # Disable parallelizer if no Tool object yet created.
    if parallel_size && ! CbrainTask::Parallelizer.tool
      parallel_size = nil
      messages += "Warning: parallelization cannot be performed until the admin configures a Tool for it.\n"
    end

    # Spawn a background process to launch the tasks.
    # In case of API requests, we don't spawn.
    CBRAIN.spawn_with_active_records_if(! api_request?, :admin, "Spawn Tasks") do

      batch_id            = nil # all tasks will get the same batch_id ONCE the first task is saved.
      spawn_messages      = ""
      share_wd_Nid_to_tid = {} # a negative number -> task_id

      tasklist.each do |task|
        begin

          # Set initial status
          if parallel_size && task.class == maintask.class # Parallelize only tasks of same class as original
            if (task.status || 'New') !~ /New|Standby/ # making sure task programmer knows what he's doing
              raise ScriptError.new("Trying to parallelize a task, but the status was '#{task.status}' instead of 'New' or 'Standby'.")
            end
            task.status = "Standby" # force it there; the parallelizer with turn it back to 'New' later on
          else
            task.status = "New" if task.status.blank?
          end

          # Save task and records batch_id, and set of shared WD task IDs
          task.batch_id ||= batch_id # will be nil for the first task, but we'll reset it a bit later to a real ID
          share_wd_Nid = task.share_wd_tid # the negative number for the set of tasks sharing a workdir
          if share_wd_Nid.present? && share_wd_Nid <= 0
            task.share_wd_tid = share_wd_Nid_to_tid[share_wd_Nid] # will be nil for first task in set, which is OK
            task.save! # this sets batch_id if it's still nil, in an after_save() callback
            share_wd_Nid_to_tid[share_wd_Nid] ||= task.id # first task in group
          else
            task.save! # this sets batch_id if it's still nil, in an after_save callback
          end

          # First task in the batch is the one to determine the batch_id for the other tasks
          batch_id ||= task.batch_id

        rescue => ex
          spawn_messages += "This task #{task.name} seems invalid: #{ex.class}: #{ex.message}.\n"
        end
      end

      spawn_messages += maintask.wrapper_after_final_task_list_saved(tasklist)  # TODO check, use messages?

      # Create parallelizers, if needed
      if parallel_size
        paral_tasklist = tasklist.select { |t| t.class == maintask.class }
        paral_info = CbrainTask::Parallelizer.create_from_task_list(paral_tasklist, :group_size => parallel_size)
        paral_messages = paral_info[0] # [1] is an array of Parallelizers, [2] an array of single tasks.
        if paral_messages.present?
          spawn_messages += "\n" if spawn_messages.present?
          spawn_messages += paral_messages
        end
      end

      # Send a 'wakeup workers' command to each affected bourreau
      bourreau_ids = tasklist.map(&:bourreau_id)
      bourreau_ids.uniq.each do |bourreau_id|
        # Neat trick to not spam the wakeup command more often than once per 2 minutes.
        Rails.cache.fetch("wakeup_workers_on_bourreau_#{bourreau_id}", :expires_in => 2.minutes) do
          Bourreau.find(bourreau_id).send_command_wakeup_workers rescue true
        end
      end

      if spawn_messages.present?
        Message.send_message(current_user, {
          :header        => t('task_submission_notifications.submitted', count: tasklist.size, tool: maintask.pretty_name),
          :message_type  => :notice,
          :variable_text => spawn_messages
          }
        )
      end

    end # CBRAIN spawn_if block

    return messages
  end

  # Some useful variables for the views for 'new' and 'edit'
  def initialize_common_form_values #:nodoc:

    # Find the list of Bourreaux that are both available and support the tool
    tool         = @task.tool
    bourreau_ids = tool.bourreaux.pluck(:id)
    bourreaux    = Bourreau.find_all_accessible_by_user(current_user).where( :online => true, :id => bourreau_ids ).all

    # Presets
    unless @task.class.properties[:no_presets]
      site_preset_tasks = []
      unless current_user.site.blank?
        manager_ids = current_user.site.managers.map(&:id)
        site_preset_tasks = CbrainTask.where( :status => 'SitePreset', :user_id => manager_ids )
      end
      own_preset_tasks = current_user.cbrain_tasks.where( :type => @task.class.to_s, :status => 'Preset' )
      @own_presets  = own_preset_tasks.collect  { |t| [ t.short_description, t.id ] }
      @site_presets = site_preset_tasks.collect { |t| [ "#{t.short_description} (by #{t.user.login})", t.id ] }
      @all_presets = []
      @all_presets << [ "Site Presets",     @site_presets ] if @site_presets.size > 0
      @all_presets << [ "Personal Presets", @own_presets  ] if @own_presets.size > 0
      @offer_site_preset = current_user.has_role? :site_manager
    end

    # Tool Configurations
    valid_bourreau_ids = bourreaux.index_by(&:id)
    valid_bourreau_ids = { @task.bourreau_id => @task.bourreau } if ! @task.new_record? # existing tasks have more limited choices.
    @tool_configs      = tool.tool_configs.all.to_a # all of them, too much actually
    @tool_configs.reject! do |tc|
      tc.bourreau_id.blank? ||
      ! valid_bourreau_ids[tc.bourreau_id] ||
      ! tc.can_be_accessed_by?(current_user)
    end

  end

  # This method handle the logic of loading and saving presets.
  # It's terrible old code.
  def handle_preset_actions #:nodoc:
    commit_name  = extract_params_key([ :load_preset, :delete_preset, :save_preset ], :whatewer)

    if commit_name == :load_preset
      preset_id = params[:load_preset_id] # used for delete too
      if (! preset_id.blank?) && preset = CbrainTask.where(:id => preset_id, :status => [ 'Preset', 'SitePreset' ]).first
        flash[:notice] += t('tasks.flash.preset_loaded', description: preset.short_description)
        old_params = @task.params.clone
        @task.params         = preset.params
        @task.description    = @task.description || ""
        @task.description   += "\n\nDescription from preset configuration:\n\n#{preset.description}" if preset.description.present?
        @task.restore_untouchable_attributes(old_params, :include_unpresetable => true)
        if preset.group && preset.group.can_be_accessed_by?(current_user)
          @task.group = preset.group
        end
        if preset.tool_config && preset.tool_config.can_be_accessed_by?(current_user) && (@task.new_record? || preset.tool_config.bourreau_id == @task.bourreau_id)
          if preset.tool_config.bourreau.online?
            @task.tool_config = preset.tool_config
          else
            flash[:error] += t('tasks.flash.preset_bourreau_offline')
          end
        end
        @task.bourreau = @task.tool_config.bourreau if @task.tool_config
      else
        flash[:notice] += t('tasks.flash.no_preset_selected')
      end
    end

    if commit_name == :delete_preset
      preset_id = params[:load_preset_id] # used for delete too
      if (! preset_id.blank?) && preset = CbrainTask.where(:id => preset_id, :status => [ 'Preset', 'SitePreset' ]).first
        if preset.user_id == current_user.id
          preset.delete
          flash[:notice] += t('tasks.flash.preset_deleted', description: preset.short_description)
        else
          flash[:notice] += t('tasks.flash.preset_delete_not_owner')
        end
      else
        flash[:notice] += t('tasks.flash.no_preset_selected')
      end
    end

    if commit_name == :save_preset
      preset_name = params[:save_preset_name]
      preset = nil
      if ! preset_name.blank?
        preset = @task.dup # not .clone, as of Rails 3.1.10
        preset.description = preset_name
      else
        preset_id = params[:save_preset_id]
        preset    = CbrainTask.where(:id => preset_id, :status => [ 'Preset', 'SitePreset' ]).first
        cb_error t('tasks.errors.no_such_preset', id: preset_id) unless preset
        if preset.user_id != current_user.id
          flash[:error] += t('tasks.flash.preset_update_not_owner')
          return
        end
        preset.params = @task.params.clone
      end

      # Cleanup stuff that don't need to go into a preset
      preset.status               = params[:save_as_site_preset].blank? ? 'Preset' : 'SitePreset'
      preset.bourreau_id          = 0   # convention: presets have bourreau id set to 0
      preset.batch_id             = nil
      preset.cluster_jobid        = nil
      preset.cluster_workdir      = nil
      preset.cluster_workdir_size = nil
      preset.prerequisites        = {}
      preset.rank                 = 0
      preset.level                = 0
      preset.run_number           = nil
      preset.share_wd_tid         = nil
      preset.workdir_archived     = false
      preset.workdir_archive_userfile_id = nil

      # Clean up params that are saved in the preset
      preset.wrapper_untouchable_params_attributes.each_key do |untouch|
        preset.params.delete(untouch) # no need to save these eh?
      end
      preset.wrapper_unpresetable_params_attributes.each_key do |unpreset|
        preset.params.delete(unpreset) # no need to save these either eh?
      end

      preset.save!

      flash[:notice] += t('tasks.flash.preset_saved', description: preset.short_description)
    end
  end

  def resource_class #:nodoc:
    CbrainTask
  end

  # User task scope; tasks from +base+ currently visible/accessible to the
  # user, respecting project and bourreau restrictions.
  def user_scope(base)
    base
      .where(current_project ? { :group_id => current_project.id } : {})
      .where(
        :bourreau_id => Bourreau
          .find_all_accessible_by_user(current_user)
          .pluck("#{Bourreau.quoted_table_name}.id")
      )
  end

  # Custom filters scope; filtered list of tasks respecting currently active
  # custom filters. +base+ is expected to be the initial scope to apply custom
  # filters to. Requires a valid @scope object.
  def custom_scope(base)
    (@scope.custom[:custom_filters] ||= []).map!(&:to_i)
    (@scope.custom[:custom_filters] &= current_user.custom_filter_ids)
      .map { |id| TaskCustomFilter.find_by_id(id) }
      .compact
      .inject(base) { |scope, filter| filter.filter_scope(scope) }
  end

  # Combination of +user_scope+, +custom_scope+ and @scope object; returns a
  # scoped list of tasks fitlered/ordered by all three. +base+ is expected to
  # be the base scope to start with (passed directly to +user_scope+).
  # Requires a valid @scope object.
  def filtered_scope(base)
    @scope.apply(custom_scope(user_scope(base)))
  end

  public

  # Tasks-specific status filter; filter by a broad class of statuses: whether
  # or not a given task's status is within a specific class of statuses. For
  # example, the 'active' status class contains 'New', 'Standby', 'Configured',
  # etc.
  #
  # Note that this filter uses Scope::Filter's *value* attribute to hold the
  # status class to check against, and that the *attribute* attribute is
  # statically set to 'status' (as this filter will only ever filter on a task's
  # status).
  class StatusFilter < Scope::Filter
    # Status classes and their corresponding statuses (possible values for the
    # *value* attribute). These correspond to CbrainTask's status lists.
    StatusClasses = {
      'completed'  => CbrainTask::COMPLETED_STATUS,
      'running'    => CbrainTask::RUNNING_STATUS,
      'active'     => CbrainTask::ACTIVE_STATUS,
      'queued'     => CbrainTask::QUEUED_STATUS,
      'processing' => CbrainTask::PROCESSING_STATUS,
      'failed'     => CbrainTask::FAILED_STATUS
    }

    # Create a new blank StatusFilter. Only present to pre-set *attribute*.
    def initialize
      @attribute = 'status'
    end

    # Nice string representation of this filter for +pretty_scope_filter+.
    def to_s
      key   = TasksHelper::StatusI18nKeys[@value.to_s]
      label = key ? I18n.t("tasks.statuses.#{key}", :default => @value.to_s.humanize) : @value.to_s.humanize
      I18n.t('scope_filters.status', :value => label)
    end

    # The methods below are StatusFilter specific versions of the Scope::Filter
    # interface. See Scope::Filter for more details on how these methods
    # operate and for detailed parameter information.

    # Type name to recognize this filter when in hash representation
    # (+type+ (+t+) key).
    def self.type_name
      't.sts'
    end

    # Apply this filter on +collection+, which is expected to be a tasks
    # model or scope or a collection of CbrainTask objects.
    #
    # Note that this filter is specific to CbrainTasks and will not operate
    # correctly with any other kind of object.
    def apply(collection)
      raise "no status to filter with" unless @value.present?

      statuses = StatusClasses[@value.to_s.downcase]

      # With a CbrainTask model (or scope)
      if (collection <= ApplicationRecord rescue nil)
        collection.where(:status => statuses)

      # With a Ruby Enumerable
      else
        collection.select { |t| statuses.include?(t.status) }
      end
    end

    # Check if this filter is valid (+apply+ can be used). A StatusFilter only
    # requires a valid *value* to be useable.
    def valid?
      @value.present?
    end

    # Create a new StatusFilter from a hash representation. The following keys
    # are recognized in +hash+:
    #
    # [+value+ or +v+]
    #  *value* attribute: a string or symbol denoting which set of statuses to
    #  match against; one of 'completed', 'running', 'active', 'queued',
    #  'processing' or 'failed'.
    #
    # Note that no other key from Scope::Filter's +from_hash+ is recognized.
    def self.from_hash(hash)
      return nil unless hash.is_a?(Hash)

      hash = hash.with_indifferent_access unless
        hash.is_a?(ActiveSupport::HashWithIndifferentAccess)

      filter = self.new
      value = (hash['value'] || hash['v']).to_s.downcase
      filter.value = value if StatusClasses.keys.include?(value)

      filter
    end

    # Convert this StatusFilter into a hash representation, doing the exact
    # opposite of +from_hash+.
    def to_hash(compact: false)
      hash = {
        'type'  => self.class.type_name,
        'value' => @value
      }

      compact ? self.class.compact_hash(hash) : hash
    end

    # Compact +hash+, a hash representation of StatusFilter (matching
    # +from_hash+'s structure).
    def self.compact_hash(hash)
      ViewScopes::Scope.generic_compact_hash(
        hash,
        {
          'type'  => 't',
          'value' => 'v',
        }
      )
    end
  end

  #####################################################################
  # Task States Transition Tables (For validating user actions)
  #####################################################################

  private

  # This associate one of the keywords we use in the interface
  # to a task status that 'implements' the operation (basically,
  # simply setting the task's status to the value modifies the
  # task's state). This is used in the tasks controller.
  OperationToNewStatus = {
    # HTML page keyword   =>  New status
    #------------------   -----------------
    "hold"                => "On Hold",
    "release"             => "Queued",
    "suspend"             => "Suspended",
    "resume"              => "On CPU",
    "terminate"           => "Terminated",
    "recover"             => "Recover",
    "restart_setup"       => "Restart Setup",
    "restart_cluster"     => "Restart Cluster",
    "restart_postprocess" => "Restart PostProcess",
    "duplicate"           => "Duplicated",
    "archive"             => "ArchiveWorkdir",
    "archive_file"        => "ArchiveWorkdirAsFile",
    "unarchive"           => "UnarchiveWorkdir",
    "zap_wd"              => "RemoveWorkdir",
    "save_wd"             => "SaveWorkdir",
  }

  # In order to optimize the set of state transitions
  # allowed in the tasks, this hash list when we can
  # attempt to change the tasks states. This is
  # used by the tasks controller so as not to send
  # messages to Bourreaux to do stuff on tasks that
  # are not ready for it anyway.
  AllowedOperations = { # 'Destroy' is handled differently and separately

    #===============================================================================
    # Active states
    #===============================================================================

    # Current                          => List of states we can change to
    #--------------------------------  ---------------------------------------------
    "New"                              => [               "Terminated"              ],
    "Queued"                           => [ "Duplicated", "Terminated", "On Hold"   ],
    "On Hold"                          => [ "Duplicated", "Terminated", "Queued"    ],
    "On CPU"                           => [ "Duplicated", "Terminated", "Suspended" ],
    "Suspended"                        => [ "Duplicated", "Terminated", "On CPU"    ],

    #===============================================================================
    # Passive states
    #===============================================================================

    # Current                          => List of states we can change to
    #--------------------------------  ---------------------------------------------
    "Failed To Setup"                  => [ "Duplicated", "Recover", "ArchiveWorkdir", "ArchiveWorkdirAsFile", "UnarchiveWorkdir", "RemoveWorkdir", "SaveWorkdir" ],
    "Failed On Cluster"                => [ "Duplicated", "Recover", "ArchiveWorkdir", "ArchiveWorkdirAsFile", "UnarchiveWorkdir", "RemoveWorkdir", "SaveWorkdir" ],
    "Failed To PostProcess"            => [ "Duplicated", "Recover", "ArchiveWorkdir", "ArchiveWorkdirAsFile", "UnarchiveWorkdir", "RemoveWorkdir", "SaveWorkdir" ],
    "Failed Setup Prerequisites"       => [ "Duplicated", "Recover", "ArchiveWorkdir", "ArchiveWorkdirAsFile", "UnarchiveWorkdir", "RemoveWorkdir", "SaveWorkdir" ],
    "Failed PostProcess Prerequisites" => [ "Duplicated", "Recover", "ArchiveWorkdir", "ArchiveWorkdirAsFile", "UnarchiveWorkdir", "RemoveWorkdir", "SaveWorkdir" ],
    "Terminated"                       => [ "Duplicated", "Restart Setup", "ArchiveWorkdir", "ArchiveWorkdirAsFile", "UnarchiveWorkdir", "RemoveWorkdir", "SaveWorkdir" ],
    "Completed"                        => [ "Duplicated", "Restart Setup", "Restart Cluster", "Restart PostProcess", "ArchiveWorkdir", "ArchiveWorkdirAsFile", "UnarchiveWorkdir", "RemoveWorkdir", "SaveWorkdir" ],
    "Duplicated"                       => [ "Restart Setup" ],

    #===============================================================================
    # Killed ruby code... (bourreau will check it's more than 8 hours ago)
    #===============================================================================

    # Current                          => List of states we can change to
    #--------------------------------  ---------------------------------------------
    "Setting Up"                       => [ "Duplicated", "Terminated" ],
    "Post Processing"                  => [ "Duplicated", "Terminated" ],
    "Restarting Setup"                 => [ "Duplicated", "Terminated" ],
    "Restarting Cluster"               => [ "Duplicated", "Terminated" ],
    "Restarting PostProcess"           => [ "Duplicated", "Terminated" ],
    "Recovering Setup"                 => [ "Duplicated", "Terminated" ],
    "Recovering Cluster"               => [ "Duplicated", "Terminated" ],
    "Recovering PostProcess"           => [ "Duplicated", "Terminated" ],

    #===============================================================================
    # Special states used by serializers and parallelizers
    #===============================================================================

    "Standby"                          => [],
    "Configured"                       => [ "Terminated" ],
    "Preset"                           => []   # kind of dummy last entry

    # Other transitions are not used by the interface,
    # as they cannot be triggered by the user. For
    # instance, "On CPU" to "Data Ready", which is
    # handled by the Bourreau Workers.
  }

  # This constant is a direct way of accessing AllowedOperations, with
  # true returned from AllowedOperationsHash[[state,newstate]]
  AllowedOperationsHash = AllowedOperations.inject({}) do |hash,(state,newstates)|
    newstates.each { |newstate| hash[[state,newstate]]=true } ; hash
  end

end
