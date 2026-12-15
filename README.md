*This project has been created as part of the 42 curriculum by musoysal.*

# Inception

## Description

Inception is a system administration project from the 42 curriculum. The goal is to
set up a small web infrastructure with Docker, running inside a virtual machine, and
to understand how each part works by building it by hand instead of using ready-made
images.

The result is a WordPress website served over HTTPS. It is made of three services,
each in its own container, built from a Dockerfile written for this repository on top
of `debian:bookworm`. Nothing is pulled from Docker Hub. Docker Compose connects the
containers on a private network, and the data survives restarts because the database
and the site files are stored in volumes on the host.

| Container   | What it does                                        | Reachable from outside? |
| ----------- | --------------------------------------------------- | ----------------------- |
| `nginx`     | Web server. Handles HTTPS (TLS 1.2 and 1.3 only)    | Yes, port 443 only      |
| `wordpress` | Runs the site with PHP (php-fpm 8.2)                | No                      |
| `mariadb`   | Stores the site's content (MariaDB 10.11)           | No                      |

```
                     host (the VM)              inception_network (private)
                  ┌──────────────┐      ┌───────────────────────────────────────────┐
  browser ─443──▶ │    NGINX     │ ───▶ │  WordPress + php-fpm  ───▶   MariaDB      │
          HTTPS   │  decrypts    │ 9000 │  runs the PHP code    3306   stores data  │
                  └──────────────┘      └───────────────────────────────────────────┘
                   the only open door        reachable only from inside the network
```

NGINX decrypts the request, serves static files itself and passes PHP requests to
WordPress over FastCGI. WordPress asks MariaDB for the content. WordPress and MariaDB
publish no ports; the containers reach each other by service name.

### Main design choices

- **The server is PID 1.** Every entry script ends with `exec`, so `docker stop`
  reaches the real server and it shuts down cleanly. There is no `tail -f` or
  `sleep infinity` keeping a container alive.
- **Passwords are files, not variables.** They are mounted under `/run/secrets/`.
  `srcs/.env` only holds values that are safe to show.
- **Database setup uses `mariadbd --bootstrap`.** It runs the setup SQL and exits, so
  no temporary server runs in the background.
- **WordPress waits for MariaDB, with a limit.** At most 30 pings, 2 seconds apart;
  then it exits and `restart: always` starts it again.
- **Images are always built, never pulled** (`pull_policy: build`).
- **Ports come from `srcs/.env`** and can be changed in one place (see `DEV_DOC.md`).

### Virtual machines vs Docker

| | Virtual machine | Docker container |
| --- | --- | --- |
| What it carries | A full guest operating system with its own kernel | Only the app and its libraries; shares the host's kernel |
| Start time | Minutes | Seconds |
| Memory and disk | Heavy (a whole OS per VM) | Light (just the isolated processes) |
| Isolation | Strong, separate kernels | Weaker, a kernel flaw affects every container |
| Fits when | You need a different OS or strong separation | You run several small services on one machine |

The main difference is what is isolated. A virtual machine imitates a whole computer,
so every VM boots its own operating system and kernel. A container only isolates
processes on the same kernel, which is why it starts in seconds and uses little
memory, but also why a flaw in the shared kernel can affect every container.

Here three small services run on one VM, so containers are the better fit: each
service is separate from the others without paying for three operating systems.

### Secrets vs environment variables

An environment variable shows up in `docker inspect` and can be read by any process
inside the container. A Docker secret is a read-only file under `/run/secrets/`, so
the value never enters the environment. Here the passwords are secrets, and
`srcs/.env` holds only the domain, database name, user names and ports.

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

## Instructions

You need a Linux VM with Docker, the `docker compose` plugin, `make` and `sudo`.

**1. Create the secret files** in `secrets/` at the repository root, with passwords
you choose yourself. The folder is git-ignored and must never be committed. No example
passwords are given here on purpose.

- `secrets/db_root_password.txt`: one line, the MariaDB root password.
- `secrets/db_password.txt`: one line, the MariaDB user password.
- `secrets/credentials.txt`: four `KEY=value` lines: `WP_ADMIN_PASSWORD=`,
  `WP_USER_PASSWORD=`, `WP_ADMIN_EMAIL=` and `WP_USER_EMAIL=`. The e-mail addresses
  are kept here, not in `srcs/.env`, because the repository is public.

**2. Fill in `srcs/.env`** with the settings that are not secret: domain name,
database name, user names and ports. It must not contain passwords.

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

Useful commands: `make ps` (status), `make logs` (follow logs), `make down` (stop and
remove the containers, data stays), `make fclean` (also delete the data, cannot be
undone), `make re` (rebuild from zero). All targets and the port settings are in
`DEV_DOC.md`; everyday use is in `USER_DOC.md`.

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

## Resources

- [Docker documentation](https://docs.docker.com/)
- [Compose file reference](https://docs.docker.com/reference/compose-file/)
- [NGINX documentation](https://nginx.org/en/docs/)
- [MariaDB documentation](https://mariadb.com/kb/en/documentation/)
- [WP-CLI handbook](https://make.wordpress.org/cli/handbook/)
- [Docker playlist by kablosuzkedi, YouTube](https://youtube.com/playlist?list=PL_f2F0Oyaj4_xkCDqnRWp4p5ypjDeC0kO&si=0i62pYDEBUyI2935)
- [Docker tutorial video, YouTube](https://www.youtube.com/watch?v=froGt70yUmc)
- [WP-CLI tutorial video, YouTube](https://youtu.be/bBoL3sFPeSM)

### Use of AI

AI was used mainly as a research aid: to understand how Docker, Compose and PID 1
behave, how containers talk to each other and share data, and to track down the
cause of specific errors during development. It also helped draft the
documentation.
