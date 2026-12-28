# Home Assistant Community Add-on: etcd

![Supports amd64 Architecture][amd64-shield]
![Supports aarch64 Architecture][aarch64-shield]
![Supports arm64 Architecture][arm64-shield]

[armhf-shield]: https://img.shields.io/badge/armhf-no-red.svg
[armv7-shield]: https://img.shields.io/badge/armv7-yes-green.svg
[arm64-shield]: https://img.shields.io/badge/arm64-yes-green.svg
[aarch64-shield]: https://img.shields.io/badge/aarch64-yes-green.svg
[amd64-shield]: https://img.shields.io/badge/amd64-yes-green.svg

![etcd Logo](https://raw.githubusercontent.com/etcd-io/etcd/main/logos/etcd-horizontal-color.svg)

etcd is a distributed reliable key-value store for the most critical data of a distributed system, with a focus on being:

* *Simple*: well-defined, user-facing API (gRPC)
* *Secure*: automatic TLS with optional client cert authentication
* *Fast*: benchmarked 10,000 writes/sec
* *Reliable*: properly distributed using Raft

etcd is written in Go and uses the [Raft](https://github.com/etcd-io/raft) [README.md](https://github.com/etcd-io/raft/blob/main/README.md) consensus algorithm to manage a highly-available replicated log.

## Important
**Only use this add-on if you are running home assistant on SSD drives** otherwise, the server will constantly fail because of low IO.

## Snapshots

The add-on periodically creates consistent etcd snapshots using the bundled
`etcdctl` and validates each one with `etcdutl` before keeping it.

### Options

| Option | Type | Default | Description |
| --- | --- | --- | --- |
| `snapshot_enabled` | `bool` | `true` | Enable periodic etcd snapshots. |
| `snapshot_interval_hours` | `int(1,168)` | `6` | Hours between snapshots. |
| `snapshot_retention` | `int(1,365)` | `14` | Number of local snapshots to retain. |
| `snapshot_dir` | `str` | `/data/snapshots` | Directory inside the add-on for snapshot files. |

The add-on maps `/backup` read-write, so `snapshot_dir: /backup/etcd` places
snapshots outside `/data` when that mapping is available. `/data` is on the
same disk as the etcd data directory; snapshots stored only in `/data` do not
protect against host disk loss.

### Behavior

- The first snapshot is taken as soon as etcd reports healthy on startup; later
  snapshots run every `snapshot_interval_hours`.
- A snapshot is written to `etcd-YYYYMMDDTHHMMSSZ.db.tmp`, validated with
  `etcdutl snapshot status`, set to mode `600`, then atomically renamed to
  `.db`. The snapshot directory is created with mode `700`.
- Older `etcd-*.db` files beyond `snapshot_retention` are pruned only after a
  successful save. Failed saves or failed validations leave older snapshots
  untouched and remove the temporary file.
- Snapshots are never restored automatically on startup.
- Snapshots contain cluster secrets. Protect them and do not publish them.

### Restore

Restoring requires the add-on's bundled `etcdutl` (version 3.6.0, matching the
bundled etcd). Do not restore while etcd is running.

1. Stop the etcd add-on in Home Assistant.
2. Preserve `/data/options.json`; do not wipe or replace it. The etcd data
   directory is `/data`, and etcd 3.6 stores its member data in `/data/member`.
3. Restore the snapshot into a scratch directory on the host. For example,
   using a one-off container with the add-on image, the directory holding the
   snapshot mounted at `/backup`, and an empty host scratch directory mounted
   at `/data-restore`:

   ```bash
   docker run --rm \
     -v <snapshot-backup-dir>:/backup:ro \
     -v <restore-scratch-dir>:/data-restore \
     --entrypoint /bin/sh <etcd-addon-image> -c \
     '/usr/local/bin/etcdutl snapshot restore /backup/etcd-YYYYMMDDTHHMMSSZ.db --data-dir /data-restore'
   ```

4. Replace only the etcd member data, keeping `/data/options.json` and any
   other files in `/data`:

   ```bash
   docker run --rm \
     -v <etcd-addon-data>:/data \
     -v <restore-scratch-dir>:/data-restore:ro \
     --entrypoint /bin/sh <etcd-addon-image> -c \
     'rm -rf /data/member && cp -a /data-restore/member /data/member'
   ```

   If running on a host with direct access to these directories, the
   equivalent is `rm -rf <etcd-addon-data>/member` followed by copying
   `<restore-scratch-dir>/member` to `<etcd-addon-data>/member`.
5. Start the etcd add-on and verify:
   - `etcdctl endpoint health`
   - the k3s control plane comes up
   - `kubectl get nodes` succeeds

### Off-host backups

Copying snapshots off the host (for example to a Time Capsule or another
machine via SMB) is a separate follow-up and is not performed by this add-on.
Local snapshots protect against logical corruption or accidental deletion, not
against host disk loss.

## Security
This add-on has AppArmor disabled to ensure compatibility with the Home Assistant environment.

## License
GNU GENERAL PUBLIC [LICENSE](https://github.com/alsotoes/hassio-infrastructure/blob/main/LICENSE.md) Version 3

Also, have the following in mind.

THE SOFTWARE IS PROVIDED "AS IS" WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
