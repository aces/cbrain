
#
# CBRAIN Project
#
# Copyright (C) 2008-2021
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

class BoutiquesClusterTask < ClusterTask

  Revision_info=CbrainFileRevision[__FILE__] #:nodoc:

  # Descriptor-based tasks are, by default, easily restartable and recoverable
  include RestartableTask
  include RecoverableTask

  # This method returns the BoutiquesDescriptor
  # directly associated with the ToolConfig for the task
  def boutiques_descriptor
    self.tool_config.boutiques_descriptor
  end

  # This method returns the same descriptor as
  # boutiques_descriptor(), by default, but can be overridden
  # by subclasses to change the behavior of what happens
  # in the setup() method.
  def descriptor_for_setup
    self.boutiques_descriptor
  end

  # This method returns the same descriptor as
  # boutiques_descriptor(), by default, but can be overridden
  # by subclasses to change the behavior of what happens
  # in the cluster_commands() method.
  def descriptor_for_cluster_commands
    desc = self.boutiques_descriptor.dup
    desc.delete "container-image" # CBRAIN handles containerization itself
    desc
  end

  # This method returns the same descriptor as
  # boutiques_descriptor(), by default, but can be overridden
  # by subclasses to change the behavior of what happens
  # in the save_results() method.
  def descriptor_for_save_results
    self.boutiques_descriptor
  end



  ##############################
  # STANDARD PORTAL TASK METHODS
  ##############################

  def self.properties #:nodoc:
    { } # No default class-level properties!
  end

  def setup #:nodoc:
    descriptor = self.descriptor_for_setup

    self.addlog(Revision_info.format("%f rev. %s %a %d"))
    self.addlog(self.boutiques_descriptor.file_revision_info.format("%f rev. %s %a %d"))

    descriptor.file_inputs.each do |input|
      userfile_id = invoke_params[input.id]
      next if userfile_id.blank? # that happens when it's an optional file
      userfiles   = Array(Userfile.find(userfile_id))

      # Stage directly selected files, including every entry in a file list.
      if ! input.list || ! userfiles.first.is_a?(CbrainFileList)
        userfiles.each do |userfile|
          make_available(userfile, userfile.name)
        end
        next
      end

      # In case the input is a list and is assigned a CbrainFileList
      userfile = userfiles.first
      cb_error "Expected a CbrainFileList as a single entry for input '#{input.name}'" if userfiles.size > 1
      userfile.sync_to_cache
      userfile_list = userfile.userfiles_accessible_by_user!(user, nil, nil, file_access_symbol)
      userfile_list.compact.each do |subfile|
        make_available(subfile, subfile.name)
      end
    end

    true
  end

  # narrows down local dp paths only to the most relevant, to be used at setup
  def local_dp_storage_paths
    return super & input_file_dps.select{ |dp| dp.is_fast_syncing? }.pluck(:remote_dir)
  end

  # retrieve (distinct) data providers that host the task's input files
  def input_file_dps
    file_ids = descriptor_for_setup.file_inputs.map do |input|
      invoke_params[input.id]
    end
    return DataProvider.joins(:userfiles)
                       .where(userfiles: { id: file_ids })
                       .distinct
  end

  def cluster_commands #:nodoc:
    # Our two main JSON structures for 'bosh'
    descriptor    = self.descriptor_for_cluster_commands
    invoke_struct = self.invoke_params.dup # as it is in the task's params

    # Used when building absolute paths
    workdir = Pathname.new(self.full_cluster_workdir)

    # Replace userfile IDs for file basenames in the invoke struct
    descriptor.file_inputs.each do |input|
      userfile_id = invoke_params[input.id]
      next if userfile_id.blank? # that happens when it's an optional file
      userfiles   = Array(Userfile.find(userfile_id)) # can be one or many
      jsonfnames  = userfiles.map(&:name) # by default, the basename
      jsonfnames  = jsonfnames.map { |base| (workdir + base).to_s } if input.uses_absolute_path

      # Most common situation
      if ! input.list || ! userfiles.first.is_a?(CbrainFileList)
        invoke_struct[input.id] = (input.list ? jsonfnames : jsonfnames.first )
        next
      end

      # In case the input is a list and is assigned a CbrainFileList
      userfile = userfiles.first
      cb_error "Expected a CbrainFileList as a single entry for input '#{input.name}'" if
        userfiles.size > 1 || ! userfile.is_a?(CbrainFileList)
      userfile.sync_to_cache
      userfile_list = userfile.userfiles_accessible_by_user!(user, nil, nil, file_access_symbol)
      subnames = userfile_list.compact.map(&:name)  # [ 'userfilename1', 'userfilename2' ... ]
      if input.uses_absolute_path
        subnames = subnames.map { |base| (workdir + base).to_s }
      end
      invoke_struct[input.id] = subnames
    end

    # Replace the "0"/"1" strings we use for booleans with true and false
    descriptor.inputs.select { |input| input.type == 'Flag' }.each do |input|
      next if invoke_struct[input.id].blank?
      invoke_struct[input.id] = true  if invoke_struct[input.id] == '1'
      invoke_struct[input.id] = false if invoke_struct[input.id] == '0'
    end

    # Write down the file with the invoke struct
    File.open(self.invoke_json_basename ,"w") do |fh|
      modified_struct = finalize_bosh_invoke_struct(invoke_struct)
      fh.write JSON.pretty_generate(modified_struct)
      fh.write "\n"
    end

    # Write down the file with the boutiques descriptor itself
    File.open(boutiques_json_basename, "w") do |fh|
      cleaned_desc = descriptor.dup
      cleaned_desc.delete("groups")      if cleaned_desc.groups.blank?         # bosh is picky
      cleaned_desc.delete("error-codes") if cleaned_desc["error-codes"].blank? # and stupid
      fh.write JSON.pretty_generate(cleaned_desc)
      fh.write "\n"
    end

    if self.boutiques_bosh_exec_mode == :simulate # the default
      simulate_com = <<-SIMULATE
        bosh exec simulate
          -i #{self.invoke_json_basename.bash_escape}
          #{boutiques_json_basename.bash_escape}
      SIMULATE
      simulate_com.gsub!("\n"," ")
      begin
         simulout = IO.popen(simulate_com) { |fh| fh.read }
      rescue => ex
         cb_error "The 'bosh exec simulate' command failed: #{ex.class} #{ex.message}"
      end
      simul_status = $? # a Process::Status object
      if ! simul_status.success?
        bosh_message = simulout.split("\n").detect { |line| line =~ /ERROR/ }
        bosh_message &&= ": #{bosh_message}"
        cb_error "The 'bosh exec simulate' command failed with return code #{simul_status.exitstatus}#{bosh_message}"
      end
      simulout.sub!(/^Generated.*\n/,"") # header junk from simulate

      commands = ""
      if descriptor.environment_variables.present?
        commands = "# Environment variables defined by Boutiques descriptor\n"
        descriptor.environment_variables.each do |struct|
          ename  = (struct['name']  || struct[:name] ).to_s
          evalue = (struct['value'] || struct[:value]).to_s
          next if ename.blank? || ! ename.match(/\A[a-zA-Z]\w+\z/)
          commands += "export #{ename.strip}=#{evalue.bash_escape}\n"
        end
        commands += "\n"
      end

      commands += <<-COMMANDS
        # Main tool command, generated with bosh exec simulate
        #{simulout.strip}
        status=$?
        echo $status > #{exit_status_filename.bash_escape}
        bash -c "exit $status" # clumsy but I can't think of any better way
      COMMANDS
    else # exec launch mode
      # The bosh launch command. This is all a single line, but broken up
      # for readability.
      commands = <<-COMMANDS
        # Main tool command, invoked through bosh exec launch
        bosh exec launch                                                          \\
          #{boutiques_json_basename.bash_escape}                                  \\
          #{self.invoke_json_basename.bash_escape}
          status=$?
          echo $status > #{exit_status_filename.bash_escape}
          bash -c "exit $status" # clumsy but I can't think of any better way
      COMMANDS
    end
    commands.gsub!(/(\S)  +(\S)/,'\1 \2') # make pretty

    [ commands ]
  end

  def save_results #:nodoc:
    descriptor = self.descriptor_for_save_results

    self.addlog(Revision_info.format("%f rev. %s %a %d"))

    custom     = descriptor.custom || {} # 'custom' is not packaged as an object, just a hash

    # Verifications of proper exit status
    # and command completion.
    if ! custom['cbrain:ignore-exit-status']
      out = File.read(exit_status_filename()) rescue nil
      if out.nil?
        self.addlog "Missing exit status file #{exit_status_filename()}"
        return false
      end
      if out.blank?
        self.addlog "Process did not complete successfully: status file is blank"
        return false
      end
      if out !~ /\A\d+\s*\z/
        cb_error "Exit status file #{exit_status_filename()} has unexpected content"
      end
      status = out.strip.to_i
      descriptor.error_codes ||= []
      descriptor.error_codes.each do |err|  # note, 0 code is supported by boutiques
        self.addlog("Boutiques status code #{status} description: #{err['description']}") if err['code'] == status
      end
      if exit_status_means_failure?(status)
        self.addlog "Command failed, exit status #{status}"
        return false
      end
    end

    # Prepare the substitution hash, which maps things like
    # [BLAH] to a value to replace.
    substitutions_by_token  = descriptor.build_substitutions_by_tokens_hash(
                                JSON.parse(File.read(self.invoke_json_basename))
                              )

    # Process all outputs
    all_ok           = true
    cbrain_to_ignore = custom['cbrain:ignore_outputs'] || []
    descriptor.output_files
      .select { |output| ! cbrain_to_ignore.include?(output.id) }
      .each do |output|
      globpath = output.path_template
      to_strip = output.path_template_stripped_extensions || []

      # Apply substitutions.
      # Replaces things like "[BLAH]" in globpath, based on input values
      globpath = descriptor.apply_substitutions(globpath, substitutions_by_token, to_strip)

      paths = Dir.glob(globpath)
      if paths.empty?
        if output.optional
          self.addlog("Skipped optional missing output file '#{globpath}' for output #{output.id}")
          next
        end
        self.addlog("Error: couldn't find any output files matching the pattern '#{globpath}' for output #{output.id}")
        all_ok = false
        next
      end

      paths.each do |path|
        if ! path_is_in_workdir?(path) # this also checks the existence
          self.addlog("Output file is missing or outside of task work directory: #{path}")
          all_ok = false
          next
        end

        # Get name and filetype
        self.addlog("Attempting to save result file #{path}")
        name, userfile_class = name_and_type_for_output_file(output, path)

        # Select an alternative and safe output type when guessing it produces a mismatch
        userfile_class = SingleFile     if File.file?(path)      && !(userfile_class <= SingleFile)
        userfile_class = FileCollection if File.directory?(path) && !(userfile_class <= FileCollection)

        # Save the file
        outfile = safe_userfile_find_or_new(userfile_class, :name => name)
        new_out = outfile.new_record?
        name    = outfile.name # in case safe_userfile_find_or_new, above, adjusted it

        unless outfile.save
          messages = outfile.errors.full_messages.join("; ")
          self.addlog("Failed to save file #{path} as #{name}")
          self.addlog(messages) if messages.present?
          all_ok = false
          next
        end

        # Transfer content to DataProvider
        self.addlog("Created result file '#{name}' (ID #{outfile.id})") if   new_out
        self.addlog("Reused result file '#{name}' (ID #{outfile.id})")  if ! new_out
        self.addlog("Uploading content to #{outfile.data_provider.type} '#{outfile.data_provider.name}' (ID #{outfile.data_provider_id})")
        outfile.cache_copy_from_local_file(path)
        self.addlog("Content uploaded")

        # Record ID of output file in task's params
        params["_cbrain_output_#{output.id}"] ||= []
        params["_cbrain_output_#{output.id}"]  |= [ outfile.id ]

        # Add provenance logs
        all_file_input_ids = descriptor.file_inputs.map do |input|
          invoke_params[input.id]
        end.compact.uniq
        parent_userfiles = Userfile.where(:id => all_file_input_ids).to_a
        self.addlog_to_userfiles_these_created_these(parent_userfiles, [outfile], "", 2) if parent_userfiles.present?
        self.addlog_to_userfiles_created(outfile, "", 2) if parent_userfiles.blank?

        # If there is only one input file, we move the output under it
        if parent_userfiles.size == 1
          outfile.move_to_child_of(parent_userfiles[0])
        else
          # If there is exactly one mandatory file input, we use it
          # as the parent even when there are other optional files.
          req_file_inputs = descriptor.required_file_inputs
          if req_file_inputs.size == 1
            parent_userfile_id = invoke_params[req_file_inputs[0].id]
            parent_userfile    = Userfile.where(:id => parent_userfile_id).first
            outfile.move_to_child_of(parent_userfile) if parent_userfile.present?
          end
        end

      end # each path
    end # each output

    resync_inputs = custom['cbrain:save_back_inputs'] || []
    if all_ok
      resync_inputs.each do |input_id|
        userfile_id = invoke_params[input_id].presence
        next if ! userfile_id
        userfile = Userfile.find(userfile_id)
        self.addlog "Attempting to update input '#{userfile.name}' on DataProvider '#{userfile.data_provider.name}'"
        userfile.cache_is_newer
        userfile.sync_to_provider
        self.addlog_to_userfiles_processed(userfile, "(content modified in place)", 1)
      end
    end

    all_ok
  end

  #########################################################
  # Behavior methods that are meant to be overridable
  #########################################################

  # Returns the final structure to be written to the invoke
  # json file. The input is whatever was prepared by
  # cluster_commands(). By default, there's nothing
  # else to do, but modules can override this method
  # to add/remove entries in the struct.
  def finalize_bosh_invoke_struct(invoke_struct) #:nodoc:
    invoke_struct
  end

  # Returns a suggested userfile name and userfile type
  # for a Boutiques +output+ located in +pathname+
  def name_and_type_for_output_file(output, pathname)

    # Find descriptor for options; warning, we get the one for save_results
    desc      = descriptor_for_save_results
    custom    = desc.custom || {} # 'custom' is not packaged as an object, just a hash
    idlist    = custom['cbrain:no-run-id-for-outputs'].presence # list of IDs where no run id inserted
    no_run_id = true if idlist && idlist.include?(output.id)
    no_run_id = false unless self.results_data_provider.has_browse_path_capabilities?

    # Get basename, use it to guess the class
    name             = File.basename(pathname)
    lookupclass      = File.directory?(pathname) ? FileCollection : SingleFile
    userfile_class   = lookupclass.suggested_file_type(name)
    userfile_class ||= lookupclass

    # Add a run ID to the file name, to make sure the file doesn't exist.
    if ! no_run_id
      name.sub!( /(\.\w+(\.gz|\.z|\.bz2|\.zip)?)?\z/i ) { |ext| "-#{self.run_id}" + ext }
    end

    [ name, userfile_class ]
  end

  # Conservative maximal run time estimate for the job.
  # This value should be somewhat larger than the longest
  # expected run without being overly excessive; it will be submitted along
  # with the job to the cluster management system for scheduling purposes.
  def job_walltime_estimate
    descriptor = self.descriptor_for_cluster_commands
    custom     = descriptor.custom || {} # 'custom' is not packaged as an object, just a hash
    if custom['cbrain:walltime-estimate'].present?
      return custom['cbrain:walltime-estimate'].seconds
    end
    if descriptor.suggested_resources.present? && descriptor.suggested_resources['walltime-estimate'].present?
      return descriptor.suggested_resources['walltime-estimate'].seconds
    end
    nil
  end

  # Conservative maximal memory estimate for the job.
  # This value should be somewhat larger than the largest
  # expected memory use without being overly excessive; it
  # will be submitted along with the job to the cluster
  # management system for scheduling purposes. The units
  # are megabytes.
  def job_memory_estimate
    descriptor = self.descriptor_for_cluster_commands
    custom     = descriptor.custom || {} # 'custom' is not packaged as an object, just a hash
    if custom['cbrain:memory-estimate'].present?
      return custom['cbrain:memory-estimate'].to_i # in megabytes
    end
    if descriptor.suggested_resources.present? && descriptor.suggested_resources['ram'].present?
      gigs = descriptor.suggested_resources['ram'].to_f
      megs = gigs * 1024
      return megs.truncate
    end
    nil
  end

  # Returns a number of cores needed for the job; nil means to not
  # ask for anything particular.
  def job_number_of_cores
    descriptor = self.descriptor_for_cluster_commands
    if descriptor.suggested_resources.present? && descriptor.suggested_resources['cpu-cores'].present?
      return descriptor.suggested_resources['cpu-cores'].to_i
    end
    nil
  end

  #########################################################
  # Local utility methods
  #########################################################

  # Filename used to hold the exit status of the tool.
  # This file is generated as soon as the task is
  # completed and is checked in +save_results+ to make sure the task succeeded.
  def exit_status_filename
    ".qsub.exit.#{self.name}.#{self.run_id}"
  end

  # Returns either :simulate or :launch .
  #
  # In the mode 'simulate', at the moment of creating
  # the tool's script in cluster_commands(), the
  # output of 'bosh exec simulate' will be substituted in
  # the script to generate the tool's command.
  #
  # In the mode 'launch', an actual 'bosh exec launch' command
  # will be put in the script instead.
  #
  # This value can be obtained from the descriptor
  # in the field "custom"['cbrain:boutiques_bosh_exec_mode']
  #
  # The default implied value is :simulate.
  def boutiques_bosh_exec_mode
    custom = descriptor_for_cluster_commands.custom || {}
    mode   = custom['cbrain:boutiques_bosh_exec_mode'].presence
    if mode.to_s == 'launch'
      :launch
    else
      :simulate
    end
  end

  # Returns the basename of the JSON file
  # that holds the 'invoke' structure for bosh.
  def invoke_json_basename
    ".invoke.#{self.run_id}.json"
  end

  # Returns the basename of the JSON file
  # that holds the boutiques descriptor for bosh.
  def boutiques_json_basename
    ".boutiques.#{self.run_id}.json"
  end

  # Return true or false depending on if
  # the number +status+ returned by the command
  # indicates a failure. By default, anything
  # other that 0 is a failure.
  def exit_status_means_failure?(status)
    status > 0
  end

  # MAYBE IN COMMON

  def invoke_params
    self.params[:invoke] ||= {}
  end

end
