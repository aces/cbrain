
# CBRAIN Project : BrainPortal

Welcome the CBRAIN BrainPortal application!

## About BrainPortal

BrainPortal is the frontend of the CBRAIN architecture. It is a Rails
application that provides a web-based graphical user interface to
CBRAIN. Users can upload, tag and search their files. They can launch
compute-intensive processing jobs on remote High-Performance Computing
sites. Remote file repositories can be created to provide files from
any network-enabled system.

## Design Philosophy

BrainPortal has been built using Ruby on
Rails. [Ruby](http://www.ruby-lang.org/en/) is a dynamic, object
oriented language. [Rails](http://rubyonrails.org/) is a web-development
framework based on Ruby. In keeping with the rails philosophy of
development, BrainPortal is built using the [model-view-controller
(MVC)](http://en.wikipedia.org/wiki/Model%E2%80%93view%E2%80%93controller)
architectural pattern, and to great extent, using principles of
[RESTful](http://en.wikipedia.org/wiki/RESTful) design, meaning that the
primary components of the system are modeled as **resources** that interact
with each other using common HTTP verbs. The two main subcategories of
resource in BrainPortal are:

- **ActiveRecord** Models that interact directly with the database.
- **ActiveResource** Models that interact with an ActiveRecord resource over a network.

### Some key models in the system include:

- **User** Represents an actual user of the system.
- **Userfile** Models a user's files as entries in the database.
- **DataProvider** Represents an external provider for the contents of the userfiles.
- **CbrainTask** Represents a task request to a cluster, and its evolving states.
- **PortalTask** The subclass of CbrainTask used to model tasks as seen on the BrainPortal side.
- **Bourreau** Represents a remote execution server for processing tasks.
                 All CbrainTask requests are sent to one of these.

## Generate OpenAPI and RDoc

The [generated CBRAIN 8.0.0 OpenAPI YAML](public/swagger/cbrain-8.0.0-openapi.yaml)
is stored beside the older versioned Swagger specs.

From the repository root, with BrainPortal configured and its bundle installed:

```sh
cd BrainPortal
bundle exec rake cbrain:openapi:yaml > public/swagger/cbrain-8.0.0-openapi.yaml.tmp &&
  mv public/swagger/cbrain-8.0.0-openapi.yaml.tmp public/swagger/cbrain-8.0.0-openapi.yaml
bundle exec rake cbrain:openapi:guide > doc/http_api.md
bundle exec rake doc:brainportal
```

The [generator](lib/cbrain_openapi.rb) builds the CBRAIN 8 OpenAPI 3.0.3
document from Rails routes and [per-controller operation metadata](lib/cbrain_openapi_metadata/).
Each file is named for its controller, such as `tags.rb` for `TagsController`,
and keys operations by action and HTTP verb. Shared helpers cover common
parameters and schema references, while operation entries specify status codes
and media types.
The generator derives the Bourreau, Group, Tag, Tool, ToolConfig, and User
response schemas from `api_attr_visible` and Rails column metadata. Their
models supply field descriptions. Request bodies and computed fields are
declared explicitly in the [shared metadata](lib/cbrain_openapi_metadata.rb).
Each operation's description comes from the first paragraph of the Ruby
comment immediately above its controller action. Later paragraphs can explain
implementation details. Keep parameters, schemas, and responses in the
structured metadata.
The guide uses the same document. Open `doc/brainportal/index.html` and select
`http_api.md` under Pages to read it. Use `bundle exec rake cbrain:openapi` for JSON.

The 7.0.0 Swagger YAML served as a reference when drafting the v8 metadata.
The request specs compare the operation list against that historical contract.
The developer tasks generate 46 operations, covering the 45 previously
documented operations plus PATCH for tag updates.

With the v8 test database configured, run the request specs:

```sh
bundle exec rspec spec/requests/api_contract_spec.rb spec/requests/tags_spec.rb
```

These specs check the authentication response for each published operation,
with authenticated cases for sessions, collections, selected records, and
all tag operations. The legacy [API fixtures](test_api/README.md) provide
additional scenarios for file and task workflows.
