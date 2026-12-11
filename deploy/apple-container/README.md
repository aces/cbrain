# Local CBRAIN with Apple container

This runs BrainPortal, a local Bourreau (`ScirUnix`), and MariaDB in three
ARM64 Linux containers. It uses Apple's `container` CLI;
Docker Desktop and Docker Compose are not needed. `Containerfile` uses the OCI
build syntax accepted by Apple container; `.dockerignore` is its build-context
exclusion file.

## Start

Requires an Apple silicon Mac running macOS 26 or newer, Python 3, and Apple's
`container` CLI on `PATH`. Install the signed package from the
[Apple container releases](https://github.com/apple/container/releases).
The launcher checks these prerequisites before invoking container commands or
creating local state, and explains how to resolve a missing prerequisite.
The `credentials` command can still read saved credentials without the runtime.

From the repository root:

```sh
deploy/apple-container/apple-container.sh up
deploy/apple-container/apple-container.sh credentials
```

The first `up` builds the image and starts the services. Open
<http://localhost:3000> and sign in as `admin` using the generated initial
password. CBRAIN asks you to change it on first login. The initial password
command does not track subsequent password changes.

The setup creates `LocalPortal`, `LocalBourreau`, `LocalStorage`, and local
Diagnostics, Parallelizer, and CbSerializer tool configurations. The worker runs
UNIX jobs inside `cbrain-bourreau`. BrainPortal starts the execution server
and its task worker over SSH. Scientific tools and their datasets must be
installed/configured separately.

```sh
deploy/apple-container/apple-container.sh status
deploy/apple-container/apple-container.sh smoke  # runs Diagnostics and verifies a saved report
deploy/apple-container/apple-container.sh logs
deploy/apple-container/apple-container.sh shell
deploy/apple-container/apple-container.sh stop
deploy/apple-container/apple-container.sh up
```

Only the portal's HTTP port (3000) is published, on `127.0.0.1`. All three
containers use the `cbrain-local` network. The portal starts Bourreau over SSH
and forwards its database connection through that SSH session. Bourreau
uses the forwarded portal identity to read and write `LocalStorage` on
the portal container. The launcher installs the SSH host keys it reads
from each container.

## Stop local services

Let active jobs finish first. Choose the scope you need.

| Launcher command | What stops |
| --- | --- |
| `stop` | The selected profile (UNIX by default, or Slurm with `CBRAIN_LOCAL_PROFILE=slurm`). |
| `stop-all` | Both CBRAIN profiles, including the Slurm node. |
| `shutdown` | Both profiles, BuildKit, and the Apple container runtime. |

All three commands verify the result and can be repeated. They preserve
containers, images, named volumes, and checkout state. The first two leave the
shared runtime available. Use `deploy/apple-container/apple-container.sh shutdown`
when finished with Apple container for the day. Finish any builds first.
Shutdown refuses to interrupt isolated tests. If other containers are running
after the profiles stop, it lists them and leaves the runtime up.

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

## Persistence and rebuilds

- `cbrain-db-data`: MariaDB database.
- `cbrain-app-data`: provider files, portal cache, SSH identity and host key,
  and portal logs.
- `cbrain-bourreau-data`: task work directories, worker cache, SSH host key,
  and Bourreau logs.
- `.local/apple-container/env`: generated passwords and session secret, mode 600,
  excluded from Git and the image. Keep this file with database backups.

Run the launcher from the checkout that created the profile. Its containers
and volumes are shared across checkouts, while its credentials live in that
checkout's `.local` directory.

`stop` preserves containers and volumes. If MariaDB receives a new IP on restart,
`up` recreates the portal container with the new address and reuses its data
volume. Portal startup runs migrations, and `up` ensures the local resources exist.
The admin password is set when the database is first seeded.

After changing the source, let active jobs finish, then rebuild and restart
the selected profile.

```sh
deploy/apple-container/apple-container.sh rebuild
```

`rebuild` builds the image and replaces the application containers while
keeping the database, named volumes, and shared work directory. The `build`
command is available for building the image on its own.

On upgrade from the combined container, run `rebuild`.
The launcher replaces the combined app container, copies its work directories
and worker cache into the new worker volume, and updates `LocalStorage` to
use SSH. The provider keeps the same record and files. Its old cache status
entries are cleared so each app can resync through SSH.

This is a local development deployment for CBRAIN v8, using Ruby 4.0.2
and Rails 8.1 on Debian Bookworm. The Slurm profile retains Slurm 20.11
from Debian Bullseye for compatibility with its existing accounting data and
process-based job tracking. Do not expose this deployment publicly. Budget approximately 7 GB RAM for the running services
plus the image builder during builds.

The smoke check leaves its completed task and Diagnostics report in CBRAIN so
you can inspect them in the portal. Each invocation creates one small report.

## Optional Slurm profile

Select the Slurm profile in a separate shell:

```sh
export CBRAIN_LOCAL_PROFILE=slurm
deploy/apple-container/apple-container.sh up
deploy/apple-container/apple-container.sh smoke
```

Open <http://localhost:3003>. Use the same launcher commands (`credentials`,
`status`, `logs`, and `stop`) with the profile selected. The profile uses its
own containers, volumes, credentials, and database under the `cbrain-slurm`
prefix and `.local/apple-container/slurm` state directory.

Bourreau uses `ScirSlurm` and submits jobs to the separate
`cbrain-slurm-node` container. That container runs the Slurm controller,
compute daemon, and accounting daemon. Accounting uses a dedicated schema
in the profile's MariaDB. Bourreau and the compute node mount the same
`/cluster` directory for job work, cache, and Slurm configuration. Keep
the profile's state directory with its volumes to preserve that data and
the Munge key.

The Slurm image includes ARM64 Apptainer 1.5.5. For a containerized tool, set
the Tool Config's container engine to **Singularity** and select an ARM64
image. For an OCI source, use `docker://` as the index location. Bourreau
builds and caches a SIF under `/cluster/cache`, then stages it for the Slurm
job to run on the compute node. The default Diagnostics smoke test uses the
plain tool configuration.

Inspect scheduler state and job history:

```sh
container exec -e SLURM_CONF=/cluster/slurm.conf cbrain-slurm-bourreau sinfo
container exec -e SLURM_CONF=/cluster/slurm.conf cbrain-slurm-bourreau sacct -X
```

The node has two CPUs and a one-hour job limit. It uses Slurm's process-based
tracking with cgroup enforcement disabled. Allow about 9 GB of memory for
the running services.
