# CBRAIN v8 API request specs

With the v8 test database configured, run the request specs:

```sh
bundle exec rspec spec/requests/api_contract_spec.rb spec/requests/tags_spec.rb
```

The specs compare the operation list with the published 7.0.0 contract.
They check the authentication response for each published operation,
with authenticated cases for sessions, collections, selected records, and
all tag operations. The legacy [API fixtures](../../test_api/README.md) provide
additional scenarios for file and task workflows.
