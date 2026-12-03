# ARQOP DiminutiveCoin image

[![Image build](https://github.com/arqop/docker-diminutivecoin/actions/workflows/publish.yml/badge.svg)](https://github.com/arqop/docker-diminutivecoin/actions/workflows/publish.yml)

Builds DiminutiveCoin Core v13.2.1 from the pinned upstream source commit with checksummed source, Berkeley DB, and OpenSSL inputs. The image is for `linux/amd64` and runs the daemon directly as UID/GID `10001:10001` with home `/home/diminutivecoin`.

- Upstream source: <https://github.com/MadCatMining/DiminutiveCoin>
- ARQOP upstream fork: <https://github.com/arqop/DiminutiveCoin>
- Image recipe: <https://github.com/arqop/docker-diminutivecoin>
- Image: `ghcr.io/arqop/diminutivecoin:v13.2.1`
- P2P: TCP 49577; authenticated RPC TCP 49588 stays private inside the container
- Data directory: `/home/diminutivecoin/.diminutivecoin`

The Docker image build does not include wallet data, credentials, or miner software. The image uses a direct `diminutivecoind` entrypoint; config and data remain host-mounted.

## Build on Elias

From `/mnt/disk6/arqop/docker-diminutivecoin`:

```sh
docker build --platform linux/amd64 -t ghcr.io/arqop/diminutivecoin:v13.2.1 .
docker run --rm ghcr.io/arqop/diminutivecoin:v13.2.1 -version
```

Pushing the `v13.2.1` tag runs the GitHub Actions smoke check and publishes the versioned image and `latest` to GHCR.

## New deployment

Create the data directory and a private RPC config before starting the container:

```sh
install -d -m 700 -o 10001 -g 10001 diminutivecoin-data
cp diminutivecoin.conf.example diminutivecoin-data/diminutivecoin.conf
chmod 600 diminutivecoin-data/diminutivecoin.conf
chown 10001:10001 diminutivecoin-data/diminutivecoin.conf
```

Edit the copied config and replace both RPC credential placeholders with unique values. Then run `docker compose up -d` and check `docker compose ps` and `docker compose logs --tail=50 diminutivecoin`. Publish only TCP 49577 for P2P; do not publish RPC 49588.

## Existing data

Stop the old daemon cleanly before copying its complete data directory, including `wallet.dat`, `blocks`, `chainstate`, and its existing `diminutivecoin.conf`. Keep a verified full backup. Ensure the copied files are owned by UID/GID 10001. The healthcheck uses `diminutivecoin-cli getblockcount` through the mounted config.

The Docker recipe is MIT licensed. The upstream source license is included at `licenses/upstream-COPYING`.
