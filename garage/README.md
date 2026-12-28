# Garage S3 Storage

![Supports aarch64 Architecture][aarch64-shield]
![Supports amd64 Architecture][amd64-shield]
![Supports armv7 Architecture][armv7-shield]
![Supports armhf Architecture][armhf-shield]

[aarch64-shield]: https://img.shields.io/badge/aarch64-yes-green.svg
[amd64-shield]: https://img.shields.io/badge/amd64-yes-green.svg
[armv7-shield]: https://img.shields.io/badge/armv7-yes-green.svg
[armhf-shield]: https://img.shields.io/badge/armhf-yes-green.svg

S3-compatible distributed object storage for Home Assistant, powered by [Garage](https://garagehq.deuxfleurs.fr/).

**Bundled Garage version:** `v2.6.0`

## About

Garage is a lightweight, self-hosted S3-compatible object storage system designed for small to medium deployments. It supports clustering, replication, and multi-node configurations with high availability.

This addon provides:
- **S3 API** (port 3900) - Compatible with AWS S3 SDKs, restic, rclone, etc.
- **Web Admin UI** (port 3903, embedded in the Home Assistant sidebar via ingress) - Cluster status, layout, buckets, access keys, and maintenance
- **Admin API** (port 3903) - Cluster management and metrics
- **S3 static website hosting** (port 3902) - Serve bucket websites via virtual-hosted-style routing
- **RPC** (port 3901) - Inter-node communication for clustering

## Installation

1. Add this repository to your Home Assistant add-on store
2. Install the "Garage S3 Storage" addon
3. Configure the options (see below)
4. Start the addon

## Configuration

### Basic Options

| Option | Default | Description |
|--------|---------|-------------|
| `mode` | `single-node` | Deployment mode: `single-node` or `cluster` |
| `s3_region` | `garage` | S3 region name (use `us-east-1` for Synology HyperBackup) |
| `s3_root_domain` | `.s3.garage.local` | S3 API domain suffix |
| `s3_web_root_domain` | `.web.garage.local` | S3 static website domain suffix |
| `log_level` | `info` | Log level: `debug`, `info`, `warn`, `error` |

### Storage Options

| Option | Default | Description |
|--------|---------|-------------|
| `metadata_dir` | `/data/meta` | Metadata storage path |
| `data_dir` | `/data/data` | Object data storage path |
| `db_engine` | `lmdb` | Database engine: `lmdb` or `sqlite` |
| `replication_factor` | `1` | Number of replicas (1-3) |
| `compression_level` | `1` | Compression level (0-3) |
| `block_size` | `1M` | Block size for storage |

### Network Options

| Option | Default | Description |
|--------|---------|-------------|
| `rpc_bind_addr` | `[::]:3901` | RPC listen address |
| `rpc_public_addr` | `` | Public RPC address (auto-detected if empty, required for cluster) |
| `s3_api_bind_addr` | `[::]:3900` | S3 API listen address |
| `s3_web_bind_addr` | `[::]:3902` | S3 static website hosting listen address |
| `admin_bind_addr` | `[::]:3903` | Admin API and Web Admin UI listen address |

### Security (Auto-generated on first run)

| Option | Description |
|--------|-------------|
| `rpc_secret` | Cluster RPC secret (32 hex chars) |
| `admin_token` | Admin API token (base64) |
| `metrics_token` | Metrics API token (base64) |

**Secrets are auto-generated on first start and persisted to `/data/garage-secrets.env`.** You can override them by setting the options above. The `admin_token` value is used to log in to the Web Admin UI and as the Admin API bearer token.

### Cluster Mode

For multi-node clusters:
1. Set `mode: "cluster"`
2. Set `rpc_public_addr` to this node's public IP:3901
3. Add `bootstrap_peers` with other nodes' public keys and addresses
4. Ensure all nodes share the same `rpc_secret`

Example `bootstrap_peers`:
```yaml
bootstrap_peers:
  - "NODE_PUBLIC_KEY@PUBLIC_IP:3901"
```

## Usage

### Web Admin UI

Garage v2.6.0 includes the official built-in web administration UI. The addon
serves it through Home Assistant ingress so it is embedded in the Home
Assistant sidebar as the **Garage S3 Storage** panel.

- **Home Assistant sidebar (ingress):** open the **Garage S3 Storage** panel
  (enable **Show in sidebar** on the add-on page if it is hidden).
- **Direct access:** `http://<home-assistant-host>:3903/` (redirects to `/ui/`).
- **Login token:** use the `admin_token` value from `/data/garage-secrets.env`
  or from the `admin_token` addon option.

Home Assistant ingress handles Home Assistant authentication, but Garage still
requires its own admin token login. The built-in UI covers cluster status,
layout, nodes, buckets, access keys, admin tokens, and maintenance tasks. It is
not an S3 file/object browser; use an S3 client for object operations.

Security note: the admin port uses plain HTTP and sends the bearer token with
every request. Do not expose port `3903` to the internet. Access it through
Home Assistant's ingress, a VPN, or an HTTPS reverse proxy, and prefer scoped,
expiring admin tokens created with `garage admin-token create` over the master
admin token.

### S3 Static Websites

Garage's port `3902` web server serves static websites using
**virtual-hosted-style routing** (subdomain per bucket). It is not the admin
UI and does NOT work via direct IP access (`http://ip:3902/` returns 404).

**Access methods:**

| Method | URL | Requirements |
|--------|-----|--------------|
| **DNS + virtual host** | `http://mybucket.web.garage.local:3902/` | DNS entry for `*.web.garage.local` |
| **Reverse proxy** | `https://storage.yourdomain.com/` | Proxy rewrites `Host` header to `mybucket.web.garage.local` |
| **Local testing** | `http://homeassistant.local:3902/` | mDNS + `/etc/hosts` entry for `*.web.garage.local` |

**To use static website hosting:**
1. Create a bucket via S3 API (rclone, AWS CLI, etc.)
2. Enable static website hosting on the bucket: `garage bucket website mybucket --index index.html`
3. Upload `index.html` to the bucket
4. Access via `http://mybucket.web.garage.local:3902/`

### S3 Clients

**Endpoint URL:** `http://your-ha-ip:3900` (or via hostname)

**Region:** `garage` (or your configured `s3_region`)

#### Restic
```bash
restic -r s3:http://your-ha-ip:3900/bucket-name init
```

#### Rclone
```ini
[garage]
type = s3
provider = Other
env_auth = false
access_key_id = YOUR_ACCESS_KEY
secret_access_key = YOUR_SECRET_KEY
endpoint = http://your-ha-ip:3900
region = garage
```

#### AWS CLI

**Configure profile (once):**
```bash
aws configure --profile garage
# AWS Access Key ID: YOUR_ACCESS_KEY
# AWS Secret Access Key: YOUR_SECRET_KEY
# Default region name: garage
# Default output format: json
```

**Important:** Set region to match Garage's `s3_region` (default: `garage`):
```bash
aws configure set region garage --profile garage
```

**Usage:**
```bash
# List buckets
aws --profile garage --endpoint-url http://your-ha-ip:3900 s3 ls

# Create bucket
aws --profile garage --endpoint-url http://your-ha-ip:3900 s3 mb s3://my-new-bucket

# Upload file
aws --profile garage --endpoint-url http://your-ha-ip:3900 s3 cp file.txt s3://my-bucket/

# List objects
aws --profile garage --endpoint-url http://your-ha-ip:3900 s3 ls s3://my-bucket/

# Sync directory
aws --profile garage --endpoint-url http://your-ha-ip:3900 s3 sync ./local-dir s3://my-bucket/

# Delete object
aws --profile garage --endpoint-url http://your-ha-ip:3900 s3 rm s3://my-bucket/file.txt

# Delete bucket (must be empty)
aws --profile garage --endpoint-url http://your-ha-ip:3900 s3 rb s3://my-bucket
```

### Default Bucket (Single-node mode)

In single-node mode, a default bucket and access key are created automatically using environment variables:
- `GARAGE_DEFAULT_ACCESS_KEY`
- `GARAGE_DEFAULT_SECRET_KEY`
- `GARAGE_DEFAULT_BUCKET`

These can be set in the addon configuration if needed.

## Data Persistence

All data is stored in `/data` which maps to Home Assistant's persistent storage. Your buckets and objects survive addon updates and restarts.

## Backup

The addon data directory contains everything needed for backup:
- `/data/meta` - Metadata
- `/data/data` - Object data
- `/data/garage-secrets.env` - Credentials

Use Home Assistant's backup addon or manually copy the `/data` directory.

## Upgrading

1. Back up `/data` (or use Home Assistant's backup), especially before
   upgrading Garage across versions.
2. Stop the addon
3. Update to new version
4. Start the addon

Upgrading from Garage v2.4.1 to v2.6.0 is a minor v2 upgrade; Garage handles
v2 minor upgrades automatically. Verify cluster health in the Web Admin UI or
with `garage status` after upgrading.

## Troubleshooting

### Check logs
Addon log output shows Garage startup and any errors.

### Health check
The addon includes a health check on the S3 API endpoint (`/health`).

### Common issues

**"Missing /dev/fuse"** - Not required for Garage (unlike MinIO).

**Cluster won't form** - Ensure `rpc_public_addr` is correct and `rpc_secret` matches on all nodes.

**S3 client connection refused** - Check firewall, ensure port 3900 is accessible.

**Static website returns 404 on port 3902** - S3 static website hosting uses virtual-hosted-style (subdomain per bucket). Direct IP access (`http://ip:3902/`) returns 404. Use `http://bucket.web.garage.local:3902/` with proper DNS/proxy, or configure reverse proxy to rewrite `Host` header.

**Web Admin UI** - Use the sidebar panel or `http://<ha-host>:3903/` and log in with the `admin_token` from `/data/garage-secrets.env`.

## Links

- [Garage Documentation](https://garagehq.deuxfleurs.fr/)
- [Garage GitHub](https://github.com/deuxfleurs/garage)
- [S3 API Reference](https://docs.aws.amazon.com/AmazonS3/latest/API/Welcome.html)

## License

This addon is licensed under the GPL-3.0 License. Garage itself is licensed under the AGPL-3.0 License.