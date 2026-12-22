module CbrainOpenapiMetadata
  Userfiles = {
    ["index", "get"] => {"summary" => "List of the Userfiles accessible to the current user.",
     "tags" => ["Userfiles"],
     "parameters" => pagination,
     "responses" =>
      {"200" =>
        response("List of accessible Userfiles.", schema: "Userfile", formats: JSON_XML, array: true),
       "401" => response("No Session created yet.")},
     "operationId" => "get_userfiles"},
    ["create", "post"] => {"summary" => "Creates a new Userfile and upload its content.",
     "tags" => ["Userfiles"],
     "requestBody" =>
      {"required" => true,
       "content" =>
        {"multipart/form-data" =>
          {"schema" =>
            {"type" => "object",
             "properties" =>
              {"upload_file" =>
                {"type" => "string",
                 "format" => "binary",
                 "description" => "File content to upload to CBRAIN"},
               "data_provider_id" =>
                {"type" => "integer",
                 "description" => "The ID of the Data Provider to upload the file to."},
               "userfile[group_id]" =>
                {"type" => "integer",
                 "description" => "ID of the group that will have access to the Userfile"},
               "file_type" =>
                {"type" => "string", "default" => "SingleFile", "description" => "The type of the file"},
               "_do_extract" =>
                {"type" => "string",
                 "description" =>
                  "set to the string 'on' to indicate that the uploaded content is a tar.gz or .zip archive that need to be extracted. See also the parameter _up_ex_mode"},
               "_up_ex_mode" =>
                {"type" => "string",
                 "description" =>
                  "if '_do_extract' is set to 'on', set this to 'collection' to create a single collection, or 'multiple' to create one file per entry in the uploaded content"}},
             "required" => ["upload_file", "data_provider_id", "userfile[group_id]", "file_type"]}}}},
     "responses" =>
      {"201" =>
        {"description" => "Userfile successfully created.",
         "content" =>
          {"application/json" => {"schema" => {"type" => "object"}},
           "application/xml" => {"schema" => {"type" => "object"}}}},
       "401" => response("No Session created yet.")},
     "operationId" => "post_userfiles"},
    ["show", "get"] => {"summary" => "Get information on a Userfile.",
     "tags" => ["Userfiles"],
     "parameters" => [path_id(description: "The ID number of the Userfile to get information on.")],
     "responses" =>
      {"200" =>
        response("Returns the information about the Userfile.", schema: "Userfile", formats: JSON_XML),
       "401" => response("No active session")},
     "operationId" => "get_userfiles_id"},
    ["update", "put"] => {"summary" => "Update information on a Userfile.",
     "tags" => ["Userfiles"],
     "parameters" => [path_id(format: "int64", description: "The ID number of the Userfile to update.")],
     "requestBody" => request_body("UserfileModReq", formats: JSON_FORM_MULTIPART, required: true),
     "responses" =>
      {"200" => response("Userfile updated successfully."),
       "401" => response("No session created yet.")},
     "operationId" => "put_userfiles_id"},
    ["content", "get"] => {"summary" => "Get the content of a Userfile",
     "tags" => ["Userfiles"],
     "parameters" => [path_id(description: "The ID number of the Userfile to download")],
     "responses" =>
      {"200" =>
        {"description" => "The contents of the file",
         "content" =>
          {"application/*" => {"schema" => {"type" => "string", "format" => "binary"}},
           "text/*" => {"schema" => {"type" => "string", "format" => "binary"}}}},
       "403" => response("Forbidden"),
       "401" => response("No active session")},
     "operationId" => "get_userfiles_id_content"},
    ["download", "post"] => {"summary" => "Download several files",
     "tags" => ["Userfiles"],
     "requestBody" =>
      request_body("MultiUserfilesModReq", formats: JSON_FORM_MULTIPART, required: true, description: "The IDs of the files to be downloaded. If more than one file is specified, they will be zipped into a gzip archive."),
     "responses" =>
      {"200" =>
        {"description" => "Indicates that the files are being compressed and downloaded.",
         "content" =>
          {"application/*" => {"schema" => {"type" => "string", "format" => "binary"}},
           "text/*" => {"schema" => {"type" => "string", "format" => "binary"}}}},
       "403" => response("Forbidden"),
       "401" => response("No active session")},
     "operationId" => "post_userfiles_download"},
    ["delete_files", "delete"] => {"summary" => "Delete several files that have been registered as Userfiles",
     "tags" => ["Userfiles"],
     "requestBody" =>
      request_body("MultiUserfilesModReq", formats: JSON_FORM_MULTIPART, required: true, description: "The IDs of the files to destroy."),
     "responses" =>
      {"200" => response("Indicates that the files are being deleted."),
       "401" => response("No active session")},
     "operationId" => "delete_userfiles_delete_files"},
    ["change_provider", "post"] => {"summary" => "Moves the Userfiles from their current Data Provider to a new one.",
     "tags" => ["Userfiles"],
     "requestBody" =>
      request_body("MultiUserfilesModReq", formats: JSON_FORM_MULTIPART, required: true, description: "The IDs of the files to move."),
     "responses" =>
      {"200" => response("Indicates that the files are being moved or copied in the background."),
       "401" => response("No active session")},
     "operationId" => "post_userfiles_change_provider"},
    ["compress", "post"] => {"summary" => "Compresses many Userfiles each into their own GZIP archive.",
     "tags" => ["Userfiles"],
     "requestBody" =>
      request_body("MultiUserfilesModReq", formats: JSON_FORM_MULTIPART, required: true, description: "The IDs of the files to compress."),
     "responses" =>
      {"200" => response("Indicates that the compression is starting in the background."),
       "401" => response("No active session")},
     "operationId" => "post_userfiles_compress"},
    ["uncompress", "post"] => {"summary" => "Uncompresses many Userfiles.",
     "tags" => ["Userfiles"],
     "requestBody" =>
      request_body("MultiUserfilesModReq", formats: JSON_FORM_MULTIPART, required: true, description: "The IDs of the files to uncompress."),
     "responses" =>
      {"200" => response("Indicates that files are being uncompressed in the background."),
       "401" => response("No active session")},
     "operationId" => "post_userfiles_uncompress"},
    ["sync_multiple", "post"] => {"summary" => "Syncs Userfiles to the local Data Providers cache.",
     "tags" => ["Userfiles"],
     "requestBody" =>
      request_body("MultiUserfilesModReq", formats: JSON_FORM_MULTIPART, required: true, description: "The IDs of the files to synchronize."),
     "responses" =>
      {"200" => response("Indicates that synchronization is starting in the background"),
       "401" => response("No active session")},
     "operationId" => "post_userfiles_sync_multiple"},
  }.freeze
end
