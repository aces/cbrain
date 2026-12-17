module CbrainOpenapiMetadata
  DataProviders = {
    ["index", "get"] => {"summary" => "Get a list of the Data Providers available to the current user.",
     "tags" => ["DataProviders"],
     "parameters" => pagination,
     "responses" =>
      {"200" =>
        response("An array of Data Provider objects describing servers that store data.\n", schema: "DataProvider", formats: JSON_XML, array: true),
       "401" => response("No session created yet.")},
     "operationId" => "get_data_providers"},
    ["show", "get"] => {"summary" => "Get information on a particular Data Provider.",
     "tags" => ["DataProviders"],
     "parameters" => [path_id(description: "ID of the Data Provider to get information on.")],
     "responses" =>
      {"200" => response("A Data Provider object.\n", schema: "DataProvider", formats: JSON_XML),
       "401" => response("No session created yet.")},
     "operationId" => "get_data_providers_id"},
    ["browse", "get"] => {"summary" => "List the files on a Data Provider.",
     "tags" => ["DataProviders"],
     "parameters" => [path_id(description: "The ID of the Data Provider to browse.")],
     "responses" =>
      {"200" =>
        response("A list of files present in the Data Provider, with their associated\nregistration status, FileType, and other information.\n", schema: "FileInfo", formats: JSON_XML, array: true),
       "401" => response("No session created yet."),
       "403" => response("Data Provider is not browsable.")},
     "operationId" => "get_data_providers_id_browse"},
    ["register", "post"] => {"summary" => "Registers a file as a Userfile in CBRAIN.",
     "tags" => ["DataProviders"],
     "parameters" => [path_id(description: "The ID of the Data Provider to register files on.")],
     "requestBody" =>
      request_body("MultiRegistrationModReq", formats: ["application/json"], required: true, description: "Arrays containing the filenames and types to register."),
     "responses" =>
      {"200" =>
        response("Files were successfully registered.", schema: "RegistrationInfo", formats: JSON_XML),
       "401" => response("No session created yet."),
       "403" => response("The current user does not have access to register files.")},
     "operationId" => "post_data_providers_id_register"},
    ["unregister", "post"] => {"summary" => "Unregisters files as Userfile in CBRAIN.",
     "tags" => ["DataProviders"],
     "parameters" => [path_id(description: "The ID of the Data Provider to unregister files from.")],
     "requestBody" =>
      request_body("MultiRegistrationModReq", formats: ["application/json"], required: true, description: "Arrays containing the filenames to unregister."),
     "responses" =>
      {"200" =>
        response("Files were successfully unregistered.\n", schema: "RegistrationInfo", formats: JSON_XML),
       "401" => response("No session created yet."),
       "403" => response("The current user does not have access to unregister files.")},
     "operationId" => "post_data_providers_id_unregister"},
    ["delete", "post"] => {"summary" => "Deletes unregistered files from a CBRAIN Data provider.",
     "tags" => ["DataProviders"],
     "parameters" => [path_id(description: "The ID of the Data Provider to delete files from.")],
     "requestBody" =>
      request_body("MultiRegistrationModReq", formats: ["application/json"], required: true, description: "Arrays containing the files to delete."),
     "responses" =>
      {"200" =>
        response("Successfully launched the operation in the background to delete files.", schema: "RegistrationInfo", formats: JSON_XML),
       "401" => response("No session created yet."),
       "403" => response("You cannot delete files from this provider.")},
     "operationId" => "post_data_providers_id_delete"},
    ["is_alive", "get"] => {"summary" => "Pings a Data Provider to check if it is running.",
     "tags" => ["DataProviders"],
     "parameters" => [path_id(format: "int64", description: "The ID of the Data Provider to query.")],
     "responses" =>
      {"200" =>
        {"description" => "Returns \"true\" or \"false\".",
         "content" =>
          {"application/json" => {"schema" => {"type" => "string"}},
           "application/xml" => {"schema" => {"type" => "string"}}}},
       "401" => response("No active session")},
     "operationId" => "get_data_providers_id_is_alive"},
  }.freeze
end
