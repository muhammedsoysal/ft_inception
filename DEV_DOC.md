# Developer documentation

This document is for developers who set up the project from scratch, change it, or
manage its containers, images and data.

## Prerequisites

- A Linux virtual machine. The project is meant to run inside a VM.
- Docker Engine and the `docker compose` plugin (v2). Check with `docker compose version`.
- `make`.
- `sudo`, used by `make fclean` to delete the data folders.

The base images are `debian:bookworm` (Debian 12, the penultimate stable release).

## Set up the environment from scratch

### 1. Get the sources

```sh
git clone <repository-url> ft_inception
cd ft_inception
```

### 2. Create the secrets

Secrets live in `secrets/` at the repository root. This folder is listed in
`.gitignore`, so it is never committed.

```sh
mkdir -p secrets
echo 'your-root-password' > secrets/db_root_password.txt
echo 'your-db-user-password' > secrets/db_password.txt
printf 'WP_ADMIN_PASSWORD=your-admin-password\nWP_USER_PASSWORD=your-user-password\n' > secrets/credentials.txt
chmod 600 secrets/*.txt
```

Each file holds one value, with no trailing spaces. `credentials.txt` holds
`KEY=value` lines, one per password.

### 3. Create the environment file

`srcs/.env` holds the non-secret settings. It must not contain passwords.

```sh
DOMAIN_NAME=musoysal.42.fr
MYSQL_DATABASE=wordpress
MYSQL_USER=musoysal
WP_ADMIN_USER=musoysal
WP_ADMIN_EMAIL=musoysal@musoysal.com
WP_USER=msoysal
WP_USER_EMAIL=msoysal@msoysal.com
```

Rules from the subject: the administrator username must not contain `admin` or
`administrator` in any case. The default `WP_ADMIN_USER` above complies.

### 4. Map the domain

```sh
echo '127.0.0.1 musoysal.42.fr' | sudo tee -a /etc/hosts
```

### 5. Data folder

Compose binds the named volumes to `<DATA_DIR>/mariadb` and `<DATA_DIR>/wordpress`.
The Makefile creates these folders before starting.

`DATA_DIR` is defined once, in the Makefile, and exported, so `make` and Compose
always use the same path. For the project it must be `/home/<login>/data`, as the
subject requires. If `docker compose` is run directly, without `make`, Compose falls
back to `/home/musoysal/data` (`${DATA_DIR:-/home/musoysal/data}` in
`srcs/docker-compose.yml`).

For a local test on another machine, pass another path, for example
`make DATA_DIR=$HOME/inception_data`, and use the same value for `make fclean`.

## Build and launch

The `Makefile` is the only entry point. It calls Docker Compose with
`srcs/docker-compose.yml`.

```sh
make           # create data folders, build images, start containers
```

`make` runs `docker compose -f srcs/docker-compose.yml up -d --build`. `--build`
rebuilds any image whose Dockerfile or context changed.

## Makefile targets

| Target                 | What it does                                                     |
|------------------------|------------------------------------------------------------------|
| `make` / `make up`     | Create data folders, build images and start containers           |
| `make down`            | Stop and remove the containers and the network. Data is kept    |
| `make stop`            | Stop containers without removing them. `SERVICE=` limits it     |
| `make start`           | Start stopped containers. `SERVICE=` limits it                  |
| `make kill`            | Force-kill containers (SIGKILL, no clean shutdown). Last resort |
| `make logs`            | Follow logs. `SERVICE=` limits it                               |
| `make ps`              | Show container status                                           |
| `make clean`           | `down`, and remove images and volume records. Data is kept      |
| `make fclean`          | `clean`, and delete the data folders on disk. Irreversible      |
| `make re`              | `fclean` then `all`, a full rebuild from zero                   |

`SERVICE=` limits `stop`, `start`, `logs` and `kill` to one container. Valid values
are `mariadb`, `wordpress` and `nginx`. Without it, the command applies to all three.

Examples:

```sh
make stop SERVICE=wordpress
make logs SERVICE=mariadb
```

## Managing containers and volumes

Useful Docker commands for this project:

```sh
docker compose -f srcs/docker-compose.yml config        # show the resolved configuration
docker ps -a                                            # all containers, including stopped
docker images                                           # images built by this project
docker volume ls                                        # named volumes
docker volume inspect srcs_mariadb_data                 # shows the host path it is bound to
docker exec -it mariadb sh -c 'mariadb -u root -p"$(cat /run/secrets/db_root_password)"'
docker exec wordpress wp user list --path=/var/www/html --allow-root
```

`docker volume rm` removes only Docker's record of a volume. It does not delete the
files under `/home/<login>/data`. Delete those with `make fclean` or `rm -rf`.

## Where the project data lives and how it persists

| Data              | Host path                      | Container path     |
|-------------------|--------------------------------|--------------------|
| MariaDB databases | `/home/<login>/data/mariadb`   | `/var/lib/mariadb` |
| WordPress files   | `/home/<login>/data/wordpress` | `/var/www/html`    |

The entry scripts check for existing data before installing anything:

- `auto_db.sh` installs the database only if `/var/lib/mariadb/<MYSQL_DATABASE>` does
  not exist yet.
- `auto_wp.sh` installs WordPress only if `wp-config.php` does not exist yet.

So restarting or rebuilding the containers keeps the data. To test persistence:

```sh
make down && make
docker exec wordpress wp user list --path=/var/www/html --allow-root
```

The users listed before `make down` should still be there.

To start from zero, run `make fclean` and then `make`.

## Container behaviour

- Each service has its own image, named after the service: `mariadb`, `wordpress`, `nginx`.
- `restart: always` restarts a container when it crashes.
- Each entry script ends with `exec`, so the main process runs as PID 1 and receives
  `SIGTERM` from `docker stop`.
- Only NGINX publishes a port (443). WordPress and MariaDB are reachable only on
  `inception_network`.
- `mariadb/conf/50-server.cnf` sets only `datadir` and `bind-address = 0.0.0.0`. The
  second one lets WordPress, in another container, connect to MariaDB.
- The entry scripts print short status lines (`[mariadb] ...`, `[wordpress] ...`),
  readable with `docker logs <container>`.
