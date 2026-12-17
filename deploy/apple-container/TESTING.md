# Testing CBRAIN with Apple container

Use the [deployment prerequisites](README.md) and run commands from the repository root.

## Run portal specs

Run the current checkout’s RSpec suite, or pass a spec path and RSpec options:

```sh
deploy/apple-container/apple-container.sh test
deploy/apple-container/apple-container.sh test spec/models/tool_spec.rb
CI=true deploy/apple-container/apple-container.sh test spec/models/tool_spec.rb
```

Each invocation creates a disposable MariaDB and test container on a separate
network, sets `RAILS_ENV=test`, and prepares the database using CBRAIN’s existing
CI seed and sanity-check tasks. It copies the checkout from a read-only mount
into the test container, so local edits are tested and generated files stay in
the container. The image supplies the gems. Run `build` after changing Gemfiles.

The command returns RSpec’s exit status and removes both containers and their
network when it exits. Development databases and persistent volumes are separate
from these test resources. The portal and Bourreau can keep running during tests.

The launcher tracks concurrent test runs across checkouts. The last run shuts
down a runtime started for testing, including after failures or interruption
with Ctrl-C. If other containers have started, the runtime stays up. With an
already running runtime, tests leave it running and stop a builder they started.
A forced kill (SIGKILL) bypasses shell cleanup.

Shutdown refuses to interrupt isolated tests.

## Run Diagnostics

After building the image with these commands and starting the deployment, run
`deploy/apple-container/apple-container.sh smoke`. Set `CBRAIN_LOCAL_PROFILE=slurm`
for the Slurm profile. Diagnostics uses the plain tool configuration. This check
submits a real task to the selected worker and leaves its report in LocalStorage.
