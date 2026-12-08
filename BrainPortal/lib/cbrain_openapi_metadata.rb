# CBRAIN 8 HTTP API contract. Operation paths are resolved by CbrainOpenapi
# from Rails routes. The first draft used Swagger 7.0.0 as a reference.
module CbrainOpenapiMetadata
  VERSION = "8.0.0".freeze
  INFO = {"title" => "CBRAIN API",
   "description" => "API for interacting with the CBRAIN Platform",
   "license" =>
    {"name" => "GNU Public License, Version 3", "url" => "https://opensource.org/licenses/GPL-3.0"},
   "contact" => {"name" => "CBRAIN Development Team", "url" => "https://github.com/aces/cbrain"}}.freeze

  COMPONENTS = {"schemas" =>
    {"SessionInfo" =>
      {"type" => "object",
       "properties" =>
        {"user_id" => {"type" => "integer", "format" => "int64"},
         "cbrain_api_token" => {"type" => "string"}}},
     "User" =>
      {"type" => "object",
       "properties" =>
        {"id" =>
          {"type" => "integer", "format" => "int64", "description" => "Unique numerical ID for the user."},
         "login" => {"type" => "string", "description" => "UNIX-style username."},
         "password" => {"type" => "string", "format" => "password", "description" => "Password field"},
         "password_confirmation" =>
          {"type" => "string",
           "format" => "password",
           "description" => "Password field (generally same as 'password')"},
         "full_name" => {"type" => "string", "description" => "Full name of the user."},
         "email" => {"type" => "string", "description" => "email address of the user."},
         "city" => {"type" => "string", "description" => "city where the user is located"},
         "country" => {"type" => "string", "description" => "country where the user is located"},
         "time_zone" => {"type" => "string", "description" => "time-zone (should make it this an enum)"},
         "type" =>
          {"type" => "string",
           "default" => "NormalUser",
           "description" => "Classification of user permission level"},
         "site_id" =>
          {"type" => "integer",
           "format" => "int64",
           "description" => "ID of the site affiliation for the user."},
         "last_connected_at" =>
          {"type" => "string",
           "format" => "dateTime",
           "description" => "time of last connection by the user. (can be empty)"},
         "account_locked" =>
          {"type" => "boolean", "description" => "Whether or not the account is locked."}}},
     "ToolConfig" =>
      {"type" => "object",
       "properties" =>
        {"id" =>
          {"type" => "integer",
           "format" => "int64",
           "description" => "Unique numerical ID for the ToolConfig."},
         "version_name" => {"type" => "string", "description" => "the version name of the configuration"},
         "description" => {"type" => "string", "description" => "a description of the configuration"},
         "tool_id" =>
          {"type" => "integer",
           "format" => "int64",
           "description" => "the ID of the tool associated with this configuration"},
         "bourreau_id" =>
          {"type" => "integer",
           "format" => "int64",
           "description" =>
            "The ID of the execution server where this tool\n" + "configuration is available.\n"},
         "group_id" =>
          {"type" => "integer",
           "format" => "int64",
           "description" => "the ID of the project controlling access to this ToolConfig"},
         "ncpus" =>
          {"type" => "integer",
           "format" => "int32",
           "description" =>
            "A hint at how many CPUs the CBRAIN task will allocate\n" + "to run this tool configuration\n"}}},
     "Tag" =>
      {"type" => "object",
       "properties" =>
        {"id" => {"type" => "integer", "format" => "int64", "description" => "Unique identifier for the tag"},
         "name" =>
          {"type" => "string",
           "description" =>
            "Name of the tag. This holds all the information about what the tag is supposed to indicate about your files.\n"},
         "user_id" =>
          {"type" => "integer",
           "format" => "int64",
           "description" => "The ID of the user that the tag belongs to.\n"},
         "group_id" =>
          {"type" => "integer",
           "format" => "int64",
           "description" => "The ID of the group that the tag belongs to.\n"}}},
     "Bourreau" =>
      {"type" => "object",
       "properties" =>
        {"id" =>
          {"type" => "integer",
           "format" => "int64",
           "description" => "Unique numerical ID for the bourreau."},
         "name" => {"type" => "string", "description" => "Name given by the creator to the bourreau."},
         "user_id" =>
          {"type" => "integer", "format" => "int64", "description" => "ID of the creator of the bourreau."},
         "group_id" =>
          {"type" => "integer",
           "format" => "int64",
           "description" => "ID of the group allowed to use the bourreau."},
         "online" => {"type" => "string", "format" => "boolean", "description" => "online"},
         "read_only" =>
          {"type" => "string",
           "format" => "boolean",
           "description" => "Specifies whether the bourreau is read-only or can be modified."},
         "description" => {"type" => "string", "description" => "Description of the bourreau."}}},
     "DataProvider" =>
      {"type" => "object",
       "properties" =>
        {"id" =>
          {"type" => "integer", "format" => "int64", "description" => "Unique ID for the Data Provider."},
         "name" => {"type" => "string", "description" => "Name of the Data Provider."},
         "type" =>
          {"type" => "string",
           "description" =>
            "Type of Data Provider, which usually indicates whether it is a local Data Provider, has a flat internal directory structure, or is meant for file uploading to CBRAIN."},
         "user_id" =>
          {"type" => "integer",
           "format" => "int64",
           "description" => "Creator and owner of the Data Provider."},
         "group_id" =>
          {"type" => "integer",
           "format" => "int64",
           "description" => "ID of the group that has access to this Data Provider."},
         "online" =>
          {"type" => "string",
           "format" => "boolean",
           "description" =>
            "Boolean variable that indicates whether the system hosting the Data Provider is accessible."},
         "read_only" =>
          {"type" => "string",
           "format" => "boolean",
           "description" => "Boolean variable that indicates whether the Data Provider can be written to."},
         "description" => {"type" => "string", "description" => "Description of the Data Provider."},
         "is_browsable" => {"type" => "string", "format" => "boolean"},
         "is_fast_syncing" => {"type" => "string", "format" => "boolean"},
         "allow_file_owner_change" => {"type" => "string", "format" => "boolean"},
         "content_storage_shared_between_users" => {"type" => "string", "format" => "boolean"}}},
     "Group" =>
      {"type" => "object",
       "properties" =>
        {"id" => {"type" => "integer", "format" => "int64", "description" => "ID number of the group."},
         "name" => {"type" => "string", "description" => "Name of the group."},
         "description" => {"type" => "string", "description" => "Description of the group."},
         "type" => {"type" => "string", "description" => "Type of group."},
         "site_id" =>
          {"type" => "integer",
           "format" => "int64",
           "description" => "ID of the site associated with the group."},
         "creator_id" =>
          {"type" => "integer",
           "format" => "int64",
           "description" => "ID of the User who created the group.\n"},
         "invisible" =>
          {"type" => "boolean",
           "description" =>
            "Specifies whether or not the group is visible to Normal Users.\n" +
            "Invisible groups exist to specify levels of access to Userfiles,\n" +
            "DataProviders and Bourreaux.\n"}}},
     "Userfile" =>
      {"type" => "object",
       "properties" =>
        {"id" => {"type" => "integer", "format" => "int64", "description" => "ID number of the file."},
         "name" => {"type" => "string", "description" => "Name of the file that the Userfile represents"},
         "browse_path" =>
          {"type" => "string",
           "description" =>
            "The intermediate path of the file, but only on DataProviders that are of type MultiLevel. Otherwise the value is null"},
         "size" =>
          {"type" => "integer",
           "format" => "int64",
           "description" => "Number of bytes used to store the file."},
         "user_id" =>
          {"type" => "integer", "format" => "int64", "description" => "ID of the owner of the file."},
         "parent_id" =>
          {"type" => "integer",
           "format" => "int64",
           "description" => "ID of the parent Userfile, if any exists, or null otherwise."},
         "type" =>
          {"type" => "string",
           "description" =>
            "Type of the file. This is important in determining what tools can be run on the file. The most generic file types, are the Single File, which represents one file, and the File Collection, which represents a directory full of files."},
         "group_id" =>
          {"type" => "integer",
           "format" => "int64",
           "description" => "ID of the group that owns the file, which determines its visibility status."},
         "data_provider_id" =>
          {"type" => "integer",
           "format" => "int64",
           "description" =>
            "ID of the Data Provider that is hosting the persistent copy of the file. It may exist in caches across the systems that make up CBRAIN, as copies of the file are made in order to run scientific programs on them on remote systems."},
         "group_writable" =>
          {"type" => "string",
           "format" => "boolean",
           "description" =>
            "Boolean variable that specifies whether members of the owner group have access to modify or overwrite the file."},
         "num_files" =>
          {"type" => "integer",
           "format" => "int64",
           "description" =>
            "Number of files that the Userfiles represents. For Single Files, this is always 1."},
         "hidden" =>
          {"type" => "string",
           "format" => "boolean",
           "description" =>
            "Boolean variable that specifies whether this file is hidden or not in the user interface."},
         "immutable" =>
          {"type" => "string",
           "format" => "boolean",
           "description" =>
            "Boolean variable that specifies whether any user can modify the contents of the file."},
         "archived" =>
          {"type" => "string",
           "format" => "boolean",
           "description" =>
            "Boolean variable that specifies whether the file is available, uncompressed, or has been archived."},
         "description" => {"type" => "string", "description" => "Description of the file."}}},
     "CbrainTask" =>
      {"type" => "object",
       "properties" =>
        {"id" =>
          {"type" => "integer", "format" => "int64", "description" => "Unique identifier for the Task."},
         "type" => {"type" => "string", "description" => "The task type"},
         "user_id" =>
          {"type" => "integer", "format" => "int64", "description" => "ID of the User who created the Task."},
         "group_id" =>
          {"type" => "integer",
           "format" => "int64",
           "description" => "ID of the group that this task is being run in."},
         "bourreau_id" =>
          {"type" => "integer",
           "format" => "int64",
           "description" => "ID of the Bourreau the Task was launched on."},
         "tool_config_id" =>
          {"type" => "integer",
           "format" => "int64",
           "description" =>
            "ID number that specifies which Tool Config to use. The Tool Config specifies environment variables and other system-specific scripts necessary for the Task to be run in the target environment."},
         "batch_id" =>
          {"type" => "integer",
           "format" => "int64",
           "description" =>
            "ID of the batch this task was launched as part of. Batches of tasks consist of the same task, with the same parameters, being run on many different input files."},
         "params" =>
          {"type" => "object",
           "description" =>
            "Parameters used as inputs to the scientific calculation associated with the task."},
         "status" => {"type" => "string", "description" => "Current status of the task."},
         "created_at" => {"type" => "string", "format" => "dateTime", "description" => "Date created."},
         "updated_at" => {"type" => "string", "format" => "dateTime", "description" => "Last updated."},
         "run_number" =>
          {"type" => "integer",
           "format" => "int64",
           "description" => "The number of times that this task was run."},
         "results_data_provider_id" =>
          {"type" => "integer",
           "format" => "int64",
           "description" =>
            "ID of the Data Provider that contains the Userfile that represents the results of the task."},
         "cluster_workdir_size" =>
          {"type" => "integer", "format" => "int64", "description" => "size of workdirectory"},
         "workdir_archived" =>
          {"type" => "string",
           "format" => "boolean",
           "description" =>
            "Boolean variable that indicates whether the working directory of the task is available on the processing server or has been archived and is no longer accessible."},
         "workdir_archive_userfile_id" =>
          {"type" => "integer",
           "format" => "int64",
           "description" =>
            "ID of the userfile created as part of the archival process, if the working directory of the task has been archived."},
         "description" => {"type" => "string", "description" => "Description of the Task."}}},
     "Tool" =>
      {"type" => "object",
       "properties" =>
        {"id" =>
          {"type" => "integer", "format" => "int64", "description" => "Unique identifier for the Tool."},
         "name" => {"type" => "string", "description" => "Name of the Tool."},
         "user_id" => {"type" => "integer", "format" => "int64", "description" => "Creator of the Tool."},
         "group_id" =>
          {"type" => "integer", "format" => "int64", "description" => "Group that has access to the Tool."},
         "category" => {"type" => "string", "description" => "Category of the Tool"},
         "cbrain_task_class_name" =>
          {"type" => "string",
           "description" =>
            "The name of the Task class that will be created when jobs are launched using the Tool."},
         "select_menu_text" => {"type" => "string", "description" => "Text that appears for Tool selection."},
         "description" => {"type" => "string", "description" => "Description of the Tool."},
         "url" =>
          {"type" => "string",
           "description" =>
            "URL of the website that describes the Tool and possibly has code for the Tool."}}},
     "RegistrationInfo" =>
      {"type" => "object",
       "properties" =>
        {"notice" => {"type" => "string"},
         "error" => {"type" => "string"},
         "newly_registered_userfiles" =>
          {"type" => "array", "items" => {"$ref" => "#/components/schemas/Userfile"}},
         "previously_registered_userfiles" =>
          {"type" => "array", "items" => {"$ref" => "#/components/schemas/Userfile"}},
         "userfiles_in_transit" =>
          {"type" => "array", "items" => {"$ref" => "#/components/schemas/Userfile"}},
         "num_unregistered" => {"type" => "integer", "format" => "int64"},
         "num_erased" => {"type" => "integer", "format" => "int64"}}},
     "FileInfo" =>
      {"type" => "object",
       "properties" =>
        {"userfile_id" => {"type" => "integer", "format" => "int64", "description" => "id of the userfile"},
         "name" => {"type" => "string", "description" => "the base filename"},
         "group" =>
          {"type" => "string", "description" => "string representation of gid, the name of the group"},
         "gid" => {"type" => "integer", "format" => "int64", "description" => "numeric group id of the file"},
         "owner" =>
          {"type" => "string", "description" => "string representation of uid, the name of the owner"},
         "uid" => {"type" => "integer", "format" => "int64", "description" => "numeric uid of owner"},
         "permissions" =>
          {"type" => "integer",
           "format" => "int64",
           "description" => "an int interpreted in octal, e.g. 0640"},
         "size" => {"type" => "integer", "format" => "int64", "description" => "size of file in bytes"},
         "state_ok" =>
          {"type" => "boolean",
           "description" => "flag that tell whether or not it is OK to register/unregister"},
         "message" =>
          {"type" => "string", "description" => "a message to give more information about the state_ok flag"},
         "symbolic_type" => {"type" => "string", "description" => "one of :regular, :symlink, :directory"},
         "atime" => {"type" => "integer", "description" => "access time (an int, since Epoch)"},
         "mtime" => {"type" => "integer", "description" => "modification time (an int, since Epoch)"}}},
     "UserModReq" =>
      {"type" => "object",
       "properties" =>
        {"user" => {"$ref" => "#/components/schemas/User"},
         "no_password_reset_needed" =>
          {"description" => "For new user accounts, the user must reset the password at first login",
           "type" => "integer",
           "default" => 0},
         "force_password_reset" =>
          {"description" => "For existing accounts, boolean to force a password change",
           "type" => "boolean"}}},
     "TagModReq" => {"type" => "object", "properties" => {"tag" => {"$ref" => "#/components/schemas/Tag"}}},
     "GroupModReq" =>
      {"type" => "object", "properties" => {"group" => {"$ref" => "#/components/schemas/Group"}}},
     "UserfileModReq" =>
      {"type" => "object", "properties" => {"userfile" => {"$ref" => "#/components/schemas/Userfile"}}},
     "CbrainTaskModReq" =>
      {"type" => "object", "properties" => {"cbrain_task" => {"$ref" => "#/components/schemas/CbrainTask"}}},
     "MultiUserfilesModReq" =>
      {"type" => "object",
       "properties" =>
        {"file_ids" => {"type" => "array", "items" => {"type" => "string"}},
         "data_provider_id_for_mv_cp" => {"type" => "integer"},
         "specified_filename" =>
          {"type" => "string",
           "description" =>
            "The name of the archive file that the Userfiles will be compressed into when downloading."},
         "operation" =>
          {"type" => "string",
           "description" =>
            "Used when affecting the synchronization status of files. Either \"sync_local\" or \"all_newer\". \"sync_local\" will ensure that the version of the file in the CBRAIN portal cache is the most recent version that exists on the Data Provider. \"all_newer\" will ensure that ALL caches known to CBRAIN are updated with the most recent version of the files in the host Data Provider."}}},
     "MultiRegistrationModReq" =>
      {"type" => "object",
       "properties" =>
        {"basenames" => {"type" => "array", "items" => {"type" => "string"}},
         "filetypes" =>
          {"description" =>
            "An array containing the filetypes associated with the files to register; each element must be a string containing the cbrain file type, a single dash, and then a repeat of the basename found in the basenames parameters. For example, \"TextFile-abc.txt\"",
           "type" => "array",
           "items" => {"type" => "string"}},
         "as_user_id" => {"type" => "integer", "description" => "The ID of the user to register files as."},
         "other_group_id" =>
          {"type" => "integer",
           "format" => "int64",
           "description" => "The ID of the project controlling access to the registered files."},
         "delete" =>
          {"type" => "boolean",
           "description" =>
            "Specifies to delete the file contents. This is only used during an \"unregister\" action.",
           "default" => false}}},
     "BatchTaskModReq" =>
      {"type" => "object",
       "properties" =>
        {"tasklist" => {"type" => "array", "items" => {"type" => "integer"}},
         "batch_ids" => {"type" => "array", "items" => {"type" => "integer"}}}}},
   "securitySchemes" =>
    {"BrainPortalSession" => {"type" => "apiKey", "name" => "cbrain_api_token", "in" => "query"}}}.freeze

  def self.each_operation
    Dir[File.join(__dir__, "cbrain_openapi_metadata", "*.rb")].sort.each do |file|
      require file
      name = File.basename(file, ".rb").camelize
      const_get(name, false).each do |(action, verb), metadata|
        yield "#{name}Controller", action, verb, metadata
      end
    end
  end
end
