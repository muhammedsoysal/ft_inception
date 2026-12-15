# User documentation

This document is for anyone who runs or uses the website: how to start and stop the
stack, where to log in, where the passwords are, and how to check that everything works.

## Services provided

The stack runs three services. Each one runs in its own container.

| Service   | Role                                              | Reachable from outside |
|-----------|---------------------------------------------------|------------------------|
| NGINX     | Web server, the only entry point, HTTPS on 443    | Yes                    |
| WordPress | The website and its administration panel          | No (through NGINX)     |
| MariaDB   | Database that stores the website content          | No                     |

## Start and stop the project

Run these commands from the root of the repository.

```sh
make           # build and start everything in the background
make down      # stop and remove the containers (your data is kept)
make start     # start the containers again after make stop
make stop      # stop the containers without removing them
```

To act on one service only, add `SERVICE=`:

```sh
make stop SERVICE=mariadb
make start SERVICE=mariadb
```

## Access the website and the administration panel

- Website: `https://musoysal.42.fr`
- Administration panel: `https://musoysal.42.fr/wp-admin`

The domain must point at your machine. Add it once to `/etc/hosts`:

```sh
echo '127.0.0.1 musoysal.42.fr' | sudo tee -a /etc/hosts
```

The browser warns about the certificate because it is self-signed. This is expected:
accept the warning to continue.

Log in to the administration panel with the administrator account. Its username is
the `WP_ADMIN_USER` value in `srcs/.env`, and its password is in
`secrets/credentials.txt` (key `WP_ADMIN_PASSWORD`).

The second account has the author role. Its username is the `WP_USER` value in
`srcs/.env`, and its password is `WP_USER_PASSWORD` in `secrets/credentials.txt`.

## Credentials

| What                       | Where                                   |
|----------------------------|-----------------------------------------|
| WordPress admin password   | `secrets/credentials.txt` (`WP_ADMIN_PASSWORD`) |
| WordPress author password  | `secrets/credentials.txt` (`WP_USER_PASSWORD`)  |
| Database user password     | `secrets/db_password.txt`               |
| Database root password     | `secrets/db_root_password.txt`          |
| Usernames                  | `srcs/.env`                             |
| WordPress e-mail addresses | `secrets/credentials.txt`               |

The `secrets/` folder is never committed to git. Keep it private. Do not paste these
values into chat, tickets or screenshots.

## Check that the services run

```sh
make ps                    # every container should show "Up"
make logs                  # live logs of all services (Ctrl+C to leave)
make logs SERVICE=nginx    # logs of one service
```

Then open `https://musoysal.42.fr` in a browser. A WordPress page should appear.

On the very first start, WordPress installs itself, so the site may show an error or
an empty page for about half a minute. Wait a little and reload.

If a service is not `Up`, look at its logs first:

```sh
docker logs mariadb
docker logs wordpress
docker logs nginx
```

On the first start, the MariaDB and WordPress logs show short status lines such as
`[mariadb] first run: installing database` and `[wordpress] installation complete`.
On later starts the setup is skipped and only the start-up lines appear.
