module CbrainOpenapiMetadata
  DataProviders = {
    ["index", "get"] => {"summary" => "Get a list of the Data Providers available to the current user.",
     "tags" => ["DataProviders"],
     "parameters" =>
      [{"name" => "page",
        "in" => "query",
        "description" => "Page number when paginating. See also the per_page parameter",
        "required" => false,
        "schema" => {"type" => "integer"}},
       {"name" => "per_page",
        "in" => "query",
        "description" => "Size of each page when paginating. See also the page parameter",
        "required" => false,
        "schema" => {"type" => "integer"}}],
     "responses" =>
      {"200" =>
        {"description" => "An array of Data Provider objects describing servers that store data.\n",
         "content" =>
          {"application/json" =>
            {"schema" => {"type" => "array", "items" => {"$ref" => "#/components/schemas/DataProvider"}}},
           "application/xml" =>
            {"schema" => {"type" => "array", "items" => {"$ref" => "#/components/schemas/DataProvider"}}}}},
       "401" => {"description" => "No session created yet."}},
     "operationId" => "get_data_providers"},
    ["show", "get"] => {"summary" => "Get information on a particular Data Provider.",
     "tags" => ["DataProviders"],
     "parameters" =>
      [{"name" => "id",
        "in" => "path",
        "description" => "ID of the Data Provider to get information on.",
        "required" => true,
        "schema" => {"type" => "integer"}}],
     "responses" =>
      {"200" =>
        {"description" => "A Data Provider object.\n",
         "content" =>
          {"application/json" => {"schema" => {"$ref" => "#/components/schemas/DataProvider"}},
           "application/xml" => {"schema" => {"$ref" => "#/components/schemas/DataProvider"}}}},
       "401" => {"description" => "No session created yet."}},
     "operationId" => "get_data_providers_id"},
    ["browse", "get"] => {"summary" => "List the files on a Data Provider.",
     "tags" => ["DataProviders"],
     "parameters" =>
      [{"name" => "id",
        "in" => "path",
        "description" => "The ID of the Data Provider to browse.",
        "required" => true,
        "schema" => {"type" => "integer"}}],
     "responses" =>
      {"200" =>
        {"description" =>
          "A list of files present in the Data Provider, with their associated\n" +
          "registration status, FileType, and other information.\n",
         "content" =>
          {"application/json" =>
            {"schema" => {"type" => "array", "items" => {"$ref" => "#/components/schemas/FileInfo"}}},
           "application/xml" =>
            {"schema" => {"type" => "array", "items" => {"$ref" => "#/components/schemas/FileInfo"}}}}},
       "401" => {"description" => "No session created yet."},
       "403" => {"description" => "Data Provider is not browsable."}},
     "operationId" => "get_data_providers_id_browse"},
    ["register", "post"] => {"summary" => "Registers a file as a Userfile in CBRAIN.",
     "tags" => ["DataProviders"],
     "parameters" =>
      [{"name" => "id",
        "in" => "path",
        "description" => "The ID of the Data Provider to register files on.",
        "required" => true,
        "schema" => {"type" => "integer"}}],
     "requestBody" =>
      {"required" => true,
       "content" =>
        {"application/json" => {"schema" => {"$ref" => "#/components/schemas/MultiRegistrationModReq"}}},
       "description" => "Arrays containing the filenames and types to register."},
     "responses" =>
      {"200" =>
        {"description" => "Files were successfully registered.",
         "content" =>
          {"application/json" => {"schema" => {"$ref" => "#/components/schemas/RegistrationInfo"}},
           "application/xml" => {"schema" => {"$ref" => "#/components/schemas/RegistrationInfo"}}}},
       "401" => {"description" => "No session created yet."},
       "403" => {"description" => "The current user does not have access to register files."}},
     "operationId" => "post_data_providers_id_register"},
    ["unregister", "post"] => {"summary" => "Unregisters files as Userfile in CBRAIN.",
     "tags" => ["DataProviders"],
     "parameters" =>
      [{"name" => "id",
        "in" => "path",
        "description" => "The ID of the Data Provider to unregister files from.",
        "required" => true,
        "schema" => {"type" => "integer"}}],
     "requestBody" =>
      {"required" => true,
       "content" =>
        {"application/json" => {"schema" => {"$ref" => "#/components/schemas/MultiRegistrationModReq"}}},
       "description" => "Arrays containing the filenames to unregister."},
     "responses" =>
      {"200" =>
        {"description" => "Files were successfully unregistered.\n",
         "content" =>
          {"application/json" => {"schema" => {"$ref" => "#/components/schemas/RegistrationInfo"}},
           "application/xml" => {"schema" => {"$ref" => "#/components/schemas/RegistrationInfo"}}}},
       "401" => {"description" => "No session created yet."},
       "403" => {"description" => "The current user does not have access to unregister files."}},
     "operationId" => "post_data_providers_id_unregister"},
    ["delete", "post"] => {"summary" => "Deletes unregistered files from a CBRAIN Data provider.",
     "tags" => ["DataProviders"],
     "parameters" =>
      [{"name" => "id",
        "in" => "path",
        "description" => "The ID of the Data Provider to delete files from.",
        "required" => true,
        "schema" => {"type" => "integer"}}],
     "requestBody" =>
      {"required" => true,
       "content" =>
        {"application/json" => {"schema" => {"$ref" => "#/components/schemas/MultiRegistrationModReq"}}},
       "description" => "Arrays containing the files to delete."},
     "responses" =>
      {"200" =>
        {"description" => "Successfully launched the operation in the background to delete files.",
         "content" =>
          {"application/json" => {"schema" => {"$ref" => "#/components/schemas/RegistrationInfo"}},
           "application/xml" => {"schema" => {"$ref" => "#/components/schemas/RegistrationInfo"}}}},
       "401" => {"description" => "No session created yet."},
       "403" => {"description" => "You cannot delete files from this provider."}},
     "operationId" => "post_data_providers_id_delete"},
    ["is_alive", "get"] => {"summary" => "Pings a Data Provider to check if it is running.",
     "tags" => ["DataProviders"],
     "parameters" =>
      [{"name" => "id",
        "in" => "path",
        "description" => "The ID of the Data Provider to query.",
        "required" => true,
        "schema" => {"type" => "integer", "format" => "int64"}}],
     "responses" =>
      {"200" =>
        {"description" => "Returns \"true\" or \"false\".",
         "content" =>
          {"application/json" => {"schema" => {"type" => "string"}},
           "application/xml" => {"schema" => {"type" => "string"}}}},
       "401" => {"description" => "No active session"}},
     "operationId" => "get_data_providers_id_is_alive"},
  }.freeze
end
