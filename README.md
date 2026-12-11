*This project has been created as part of the 42 curriculum by musoysal.*

# Inception

A WordPress website that runs as three Docker containers on one virtual machine.
You type `make`, wait a few seconds, and open `https://musoysal.42.fr`.

This README explains what the stack is, how a request travels through it, what
happens behind the scenes when you start it, and why it was built this way.

## Description

The point of the project is to build a small web infrastructure by hand instead of
installing everything on one machine. Each piece lives in its own container, built
from a Dockerfile written for this repository on top of `debian:bookworm`. Nothing
ready-made is pulled from Docker Hub.

| Container   | What it does                                        | Reachable from outside? |
| ----------- | --------------------------------------------------- | ----------------------- |
| `nginx`     | Web server. Handles HTTPS (TLS 1.2 and 1.3 only)    | Yes, port 443 only      |
| `wordpress` | Runs the site with PHP (php-fpm 8.2)                | No                      |
| `mariadb`   | Stores the site's content (MariaDB 10.11)           | No                      |

### How a request travels

```
                     host (the VM)              inception_network (private)
                  ┌──────────────┐      ┌───────────────────────────────────────────┐
                  │              │      │                                           │
  browser ─443──▶ │    NGINX     │ ───▶ │  WordPress + php-fpm  ───▶   MariaDB      │
          HTTPS   │  decrypts    │ 9000 │  runs the PHP code    3306   stores data  │
                  │  the request │      │                                           │
                  └──────────────┘      └───────────────────────────────────────────┘
                   the only open door        reachable only from inside the network
```

1. The browser opens an HTTPS connection to NGINX on port 443.
2. NGINX decrypts the request. Static files it serves itself. PHP requests it
   passes to WordPress over FastCGI on port 9000.
3. WordPress asks MariaDB for the page content on port 3306.
4. The answer goes back the same way.

WordPress and MariaDB have no published ports. They can be reached only by the
other containers, using their service names (`wordpress`, `mariadb`) as addresses.

### What happens when you run `make`

1. **Folders.** The Makefile creates the data folders on the host
   (`<DATA_DIR>/mariadb` and `<DATA_DIR>/wordpress`).
2. **Build.** Docker builds the three images. The NGINX image also generates its
   self-signed certificate here.
3. **Wiring.** Compose creates the private network, the two volumes (backed by those
   host folders) and mounts the password files into the containers.
4. **MariaDB starts.** If its data folder is empty, it sets itself up: it starts a
   temporary server that refuses outside connections, creates the database and the
   user, sets the root password, stops the temporary server and waits for it to
   exit. Then it starts the real server.
5. **WordPress starts.** It waits until MariaDB answers. If WordPress is not
   installed yet, WP-CLI downloads it, writes `wp-config.php`, installs the site
   and creates the two users. Then it starts php-fpm.
6. **NGINX starts.** It begins serving on port 443.

On the next `make`, steps 4 and 5 notice the data already exists and skip the setup,
so nothing is overwritten.

### Choices worth explaining

- **The server is PID 1.** Every entry script ends with `exec`, which replaces the
  script with the real server (`mariadbd`, `php-fpm8.2 -F`, `nginx`). `docker stop`
  sends its signal to PID 1, so the server shuts down cleanly. There are no
  `tail -f` or `sleep infinity` tricks keeping the container alive.
- **Passwords are files, not variables.** They are mounted under `/run/secrets/` and
  read by the scripts. `srcs/.env` only holds values that are safe to show.
- **The temporary server has no network.** During first-time setup MariaDB runs with
  `--skip-networking`, so WordPress cannot connect to a half-configured database.
- **Setup runs once.** The scripts look for existing data before installing anything.

## Instructions

You need a Linux VM with Docker, the `docker compose` plugin, `make` and `sudo`.

**1. Create the secret files** in `secrets/` at the repository root. They are
git-ignored and must never be committed.

```sh
mkdir -p secrets
echo 'root-password'    > secrets/db_root_password.txt
echo 'db-user-password' > secrets/db_password.txt
printf 'WP_ADMIN_PASSWORD=admin-password\nWP_USER_PASSWORD=user-password\n' > secrets/credentials.txt
```

**2. Fill in `srcs/.env`** with the settings that are not secret: domain name,
database name, user names and emails. It must not contain passwords.

**3. Point the domain at your machine:**

```sh
echo '127.0.0.1 musoysal.42.fr' | sudo tee -a /etc/hosts
```

**4. Start it:**

```sh
make
```

Open `https://musoysal.42.fr`. The browser warns about the certificate because it
is self-signed; accept the warning. The admin panel is at
`https://musoysal.42.fr/wp-admin`.

**Check that it works:**

```sh
make ps          # all three containers should say "Up"
make logs        # follow what the containers print
```

### Commands

| Command       | What it does                                                         |
| ------------- | -------------------------------------------------------------------- |
| `make`        | Create the data folders, build the images, start the containers (same as `make up`) |
| `make down`   | Stop and remove the containers. Your data stays on disk              |
| `make stop`   | Stop the containers but keep them (`SERVICE=` for a single one)      |
| `make start`  | Start stopped containers (`SERVICE=` for a single one)               |
| `make kill`   | Force-kill the containers (SIGKILL, no clean shutdown). Last resort only |
| `make logs`   | Follow the logs (`SERVICE=` for a single one)                        |
| `make ps`     | Show the container status                                            |
| `make clean`  | `down`, plus remove the images and volume records. Data stays        |
| `make fclean` | `clean`, plus delete the data folders. This cannot be undone         |
| `make re`     | `fclean`, then build everything again from zero                      |

`SERVICE=` limits `stop`, `start`, `logs` and `kill` to one container. The valid
values are `mariadb`, `wordpress` and `nginx`. Without `SERVICE=`, the command
applies to all three.

More detail: `USER_DOC.md` for everyday use, `DEV_DOC.md` for setting up from a
fresh clone and for how the data is stored.

## Where things live

| What                       | Where                                              |
| -------------------------- | -------------------------------------------------- |
| Passwords                  | `secrets/` (not in git)                            |
| Non-secret settings        | `srcs/.env`                                        |
| Container setup            | `srcs/docker-compose.yml`                          |
| One folder per service     | `srcs/requirements/{mariadb,nginx,wordpress}/`     |
| Database files (host)      | `/home/<login>/data/mariadb`                       |
| WordPress files (host)     | `/home/<login>/data/wordpress`                     |

```
.
├── Makefile
├── README.md  USER_DOC.md  DEV_DOC.md
├── secrets/                  # passwords, git-ignored
└── srcs/
    ├── .env
    ├── docker-compose.yml
    └── requirements/
        ├── mariadb/    Dockerfile, conf/50-server.cnf, tools/auto_db.sh
        ├── nginx/      Dockerfile, conf/nginx.conf
        └── wordpress/  Dockerfile, conf/www.conf, tools/auto_wp.sh
```

## Project design

### Virtual machines vs Docker

A virtual machine carries a complete guest operating system with its own kernel. A
container is just isolated processes that share the host's kernel. Containers start
in seconds and need far less memory, so three services fit easily on one VM. The
price is weaker isolation: a flaw in the shared kernel affects every container.

### Secrets vs environment variables

An environment variable shows up in `docker inspect` and can be read by any process
inside the container. A Docker secret is a read-only file under `/run/secrets/`, so
the value never enters the environment. Here the passwords are secrets, and
`srcs/.env` holds only the domain, database name and user names.

### Docker network vs host network

On the host network a container shares the machine's network stack, so there is no
isolation and ports can collide. On a bridge network every container gets its own
address and can reach the others by name, which is how WordPress finds `mariadb`.
Only NGINX publishes a port, so the database cannot be reached from outside.

### Docker volumes vs bind mounts

A bind mount maps a host path directly into a container and Docker does not manage
it. A named volume is managed by Docker and referenced by name. The subject asks for
named volumes whose data sits in `/home/<login>/data`, so the volumes use the
`local` driver with `driver_opts` pointing at that folder. They appear in
`docker volume ls` like any other volume, while the files stay in a place I choose.

## Resources

- [Docker documentation](https://docs.docker.com/)
- [Compose file reference](https://docs.docker.com/reference/compose-file/)
- [Docker secrets](https://docs.docker.com/engine/swarm/secrets/)
- [NGINX documentation](https://nginx.org/en/docs/)
- [MariaDB documentation](https://mariadb.com/kb/en/documentation/)
- [WordPress developer resources](https://developer.wordpress.org/)
- [WP-CLI handbook](https://make.wordpress.org/cli/handbook/)
- [PHP-FPM configuration](https://www.php.net/manual/en/install.fpm.php)
- [Docker playlist by kablosuzkedi, YouTube](https://youtube.com/playlist?list=PL_f2F0Oyaj4_xkCDqnRWp4p5ypjDeC0kO&si=0i62pYDEBUyI2935)
- [Docker tutorial video, YouTube](https://www.youtube.com/watch?v=froGt70yUmc)

### Use of AI

AI was used mainly as a research aid: to understand how Docker, Compose and PID 1
behave, how containers talk to each other and share data, and to track down the
cause of specific errors during development. It also helped draft the
documentation.
