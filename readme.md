# Boilerplate Docker

Boilerplate Docker is a local PHP/MySQL development environment for quickly standing up static sites, WordPress sites, and Laravel sites behind nginx with HTTPS.

The project is intentionally Makefile-driven: `make` and `make help` show the command reference, while each command delegates to `build_scripts/make.sh` for the actual workflow.

---

## Status

This project currently targets **Ubuntu/Debian-style Linux hosts**.

The goal is to make the project more cross-platform over time, but the current scripts still assume a Linux host in several places:

- Bash shell behavior.
- GNU `sed` / coreutils behavior.
- Linux filesystem permissions and UID/GID ownership mapping.
- `/etc/hosts` updates through `sudo tee`.
- Optional Debian/Ubuntu service-management commands for disabling host nginx/apache.
- Optional Debian rootless Docker low-port sysctl configuration.

Known future portability targets:

- Ubuntu/Debian Linux.
- Other Linux distributions with minimal adjustments.
- macOS with Docker Desktop.
- Windows through WSL2.

Until that portability pass is complete, treat Ubuntu/Debian as the supported host path.

---

## What It Provides

- nginx serving one or more local development sites.
- PHP-FPM with configurable PHP version.
- MySQL 8.4 with host-mounted database storage.
- Composer inside the PHP application container.
- Node.js / npm inside the PHP application container.
- Static-site scaffolding.
- WordPress scaffolding through Boilerplate Seat or a standard vanilla WordPress layout.
- Optional WP-CLI installation and update tooling.
- Latest-Laravel scaffolding through `composer create-project laravel/laravel`.
- Optional zsh + Oh My Zsh terminal setup for `www-data` and root.
- Helpers for nginx, PHP-FPM, MySQL, Laravel Artisan, Laravel frontend builds, and database dumps.

Generated runtime state lives in ignored host-mounted directories such as `nginx_sites`, `nginx_sites_enabled`, `nginx_ssl`, `mysql_volume`, and `home_dir`.

---

## Prerequisites

Install the following on the host machine:

- Docker.
- Docker Compose v2 using native `docker compose` syntax.
- GNU Make.
- Bash.
- Git.
- `curl`.

The project intentionally uses native Docker Compose v2 commands. Use `docker compose`, not the legacy standalone `docker-compose` binary.

---

## Host Port Notes

The environment binds nginx to host ports `80` and `443`.

If the host already has Apache or nginx running, stop those services first:

```bash
sudo systemctl disable apache2
sudo service apache2 stop
sudo service apache2 status

sudo systemctl disable nginx
sudo service nginx stop
sudo service nginx status
```

On some rootless Docker / modern Debian setups, lower ports may need to be allowed explicitly:

```bash
# Temporary:
sudo sysctl -w net.ipv4.ip_unprivileged_port_start=80

# Persistent:
echo "net.ipv4.ip_unprivileged_port_start=80" | sudo tee /etc/sysctl.d/99-docker-rootless.conf
```

If port binding still fails after changing the sysctl value, reset the project networking:

```bash
docker compose down --remove-orphans
docker network prune -f
docker compose up -d
```

---

## Quick Start

```bash
make config
make build
make up
make doctor
```

Then create one of the supported site types:

```bash
make setup_static
make setup_wordpress
make setup_wordpress_vanilla
make setup_laravel
```

Run `make` or `make help` at any time to show the command reference.

---

## Command Reference

`make` defaults to `make help` so an accidental plain `make` does not trigger a build.

```bash
# Help / diagnostics
make help                 # Show command help
make doctor               # Run non-destructive project and runtime checks

# Initial configuration / image setup
make config               # Create the local .env configuration
make build                # Build the application image
make build_full           # Build the application image without cache
make install_omz          # Install/configure zsh + Oh My Zsh for www-data and root
make install_node_tooling # Install legacy global Node tooling: grunt, gulp, bower, pm2
make install_wp_cli       # Install/update WP-CLI in the app container

# Docker environment control
make up                   # Start containers in the background
make upf                  # Start containers in the foreground
make down                 # Stop containers
make restart              # Restart containers
make logs                 # Tail Docker Compose logs
make clean                # Stop containers and delete project database volume state

# Container terminals
make term                 # Open app container terminal as www-data
make root                 # Open app container terminal as root

# MySQL
make mysql                # Open MySQL shell as root
make create_database      # Create a MySQL database
make dump_database        # Dump a MySQL database into ./home_dir

# nginx / PHP-FPM
make nginx_test           # Test nginx configuration
make nginx_reload         # Test and reload nginx
make nginx_restart        # Backward-compatible safe nginx reload alias
make nginx_normalize_ssl  # Normalize generated SSL listen directives
make php_fpm_test         # Test PHP-FPM configuration
make php_fpm_restart      # Gracefully reload supervisor-managed PHP-FPM

# SSH keys
make generate_ssh_keys    # Generate environment-specific SSH keys
make import_ssh_keys      # Import existing SSH keys into ignored home_dir

# Site setup
make setup_static             # Create a static site scaffold
make setup_wordpress          # Create a WordPress site scaffold
make setup_wordpress_vanilla  # Create a standard vanilla WordPress site
make setup_laravel            # Create a latest-Laravel site scaffold

# Laravel helpers
make laravel_artisan      # Run an Artisan command inside a Laravel site
make laravel_npm_build    # Run npm install + npm run build inside a Laravel site
```

---

## Health Checks

Use `make doctor` as the first-line validation command.

Without running containers, it checks static project health:

- Required project files
- Shell script syntax
- Docker Compose configuration

With containers running, it also checks runtime health:

- PHP
- Composer
- Node.js
- npm
- nginx configuration
- PHP-FPM configuration
- MySQL connectivity
- MySQL server version and visible databases
- WP-CLI (if available)

Typical flow:

```bash
make doctor
make up
make doctor
```

---

## Full Smoke Test

Use throwaway hostnames and database names. This pass exercises the primary setup, tooling, runtime, and validation commands.

```bash
make
make help
make doctor

make build_full
make up
make doctor

make install_wp_cli
make install_omz
make install_node_tooling
make doctor

make nginx_normalize_ssl
make nginx_test
make nginx_reload
make nginx_restart

make php_fpm_test
make php_fpm_restart

make create_database
# Example database: audit_test_db

make dump_database
# Example database: audit_test_db

make setup_static
# Example hostname: static-audit.test

make setup_wordpress
# Example hostname: wp-seat-audit.test
# Example database: wp_seat_audit

make setup_wordpress_vanilla
# Example hostname: wp-vanilla-audit.test
# Example database: wp_vanilla_audit
# Complete installation at:
# https://wp-vanilla-audit.test/wp-admin/install.php

make setup_laravel
# Example hostname: lv-audit.test
# Example database: lv_audit
# Example app name: Laravel Audit

make laravel_artisan
# Example site: lv-audit.test
# Example command: about

make laravel_artisan
# Example site: lv-audit.test
# Example command: migrate:status

make laravel_npm_build
# Example site: lv-audit.test

make term
# Confirm: whoami, pwd, echo $HOME, wp --info, then exit

make root
# Confirm: whoami, pwd, echo $HOME, wp --info, then exit

make logs
# Confirm logs stream, then Ctrl+C

make doctor
make nginx_test
make php_fpm_test
make down
```

Do not run `make clean` unless you intentionally want to delete local project database volume state.

---

## Static Sites

Create a static site:

```bash
make setup_static
```

The command prompts for a hostname, then creates:

- A site root in `nginx_sites/<hostname>`.
- An nginx config in `nginx_sites_enabled/<hostname>`.
- Local self-signed certificates in `nginx_ssl`.
- An optional `/etc/hosts` entry pointing the hostname to `127.0.0.1`.

After setup:

```bash
make nginx_test
make nginx_reload
curl -kI https://static-audit.test
```

---

## WordPress Sites

Two WordPress setup paths are available.

### Boilerplate Seat

Create an opinionated Boilerplate Seat site:

```bash
make setup_wordpress
```

The command prompts for a hostname and database name, then:

- Installs or updates WP-CLI.
- Creates the MySQL database.
- Clones `folkhack/boilerplate-seat` into `nginx_sites/<hostname>`.
- Writes Docker-local WordPress configuration values.
- Installs the Seat nginx configuration.
- Generates local self-signed certificates.
- Runs Composer install inside the app container.
- Validates the installed Seat files.
- Tests and reloads nginx.
- Offers to add a host entry.

Boilerplate Seat uses a Composer-managed structure with WordPress core under `public/wp` and site content under `public/content`.

### Vanilla WordPress

Create a standard WordPress installation:

```bash
make setup_wordpress_vanilla
```

The command prompts for a hostname and database name, then:

- Installs or updates WP-CLI.
- Creates the MySQL database.
- Downloads the latest WordPress release from `latest.zip`.
- Generates a standard `wp-config.php`.
- Installs the vanilla nginx configuration.
- Generates local self-signed certificates.
- Verifies WordPress core checksums.
- Validates key PHP files.
- Tests and reloads nginx.
- Offers to add a host entry.

Vanilla WordPress uses the standard filesystem layout with `wp-admin`, `wp-content`, and `wp-includes` directly under `nginx_sites/<hostname>`.

Complete the installation through:

```text
https://<hostname>/wp-admin/install.php
```

Generated WordPress files are runtime/site state and should remain outside normal source commits unless intentionally promoted into a separate project.

---

## Laravel Sites

Create a latest-Laravel site:

```bash
make setup_laravel
```

The command prompts for hostname, database name, and application name, then:

- Creates the MySQL database.
- Installs the nginx site config.
- Generates local self-signed certificates.
- Runs `composer create-project --prefer-dist --no-scripts laravel/laravel`.
- Copies Laravel's generated `.env.example` to `.env`.
- Writes Docker-local MySQL and app settings.
- Runs Composer autoload/package discovery steps.
- Generates an application key.
- Runs migrations against MySQL.
- Fixes writable permissions for `storage` and `bootstrap/cache`.
- Validates Laravel, routes, migrations, PHP syntax, and nginx.

Useful follow-up commands:

```bash
make laravel_artisan
make laravel_npm_build
```

Example Artisan commands:

```text
about
route:list
migrate
migrate:status
config:clear
```

---

## MySQL Utilities

Open a MySQL shell:

```bash
make mysql
```

Create a database:

```bash
make create_database
```

Dump a database:

```bash
make dump_database
```

Database dumps are written into `home_dir` using host-side redirection so ownership stays friendly for the host user:

```text
home_dir/<database>_YYYYMMDD_HHMMSS.sql
```

`home_dir` is ignored runtime state, so database dumps should not be committed.

---

## Terminal Environment

Open a normal app terminal:

```bash
make term
```

Open a root terminal:

```bash
make root
```

Install zsh + Oh My Zsh:

```bash
make install_omz
```

The terminal commands choose zsh only when the shell and expected OMZ files are present. Otherwise, they safely fall back to bash.

The host-mounted `home_dir` is ignored runtime state. Do not commit `home_dir/.oh-my-zsh`, `home_dir/.zshrc`, SSH keys, shell history, or database dumps.

---

## nginx and PHP-FPM

Test nginx:

```bash
make nginx_test
```

Reload nginx:

```bash
make nginx_reload
```

Normalize older generated SSL listen directives:

```bash
make nginx_normalize_ssl
```

Test PHP-FPM:

```bash
make php_fpm_test
```

Gracefully reload PHP-FPM:

```bash
make php_fpm_restart
```

PHP-FPM is supervisor-managed in this container. The reload target avoids init-style stop/start behavior and sends `SIGUSR2` to the running PHP-FPM master process after validating configuration.

---

## HTTPS Certificates

Each site setup command generates local self-signed certificates in `nginx_ssl`.

For Chrome:

1. Go to `chrome://settings/certificates`.
2. Open the **Authorities** tab.
3. Import the matching `*_CA.pem` file from `nginx_ssl`.
4. Enable the option allowing the certificate to identify websites.
5. Reload the local site.

Generated certificate files are ignored runtime state.

---

## Xdebug / PhpStorm Notes

Base PhpStorm / IntelliJ setup:

- Go to **Settings > Languages & Frameworks > PHP > Debug**.
- Set the Xdebug debug port to `9000`.
- Enable listening for external debug connections.
- Configure DBGp proxy with IDE key `INTELLIJ`, host `localhost`, and port `9000`.

Server mapping example:

```text
Host path:
/home/<user>/dev/boilerplate/boilerplate-docker/nginx_sites/<site>

Container path:
/var/www/nginx_sites/<site>
```

Use the browser's Xdebug helper extension with IDE key `INTELLIJ` when triggering web requests.

Because this is a dev image with Xdebug enabled, PHP JIT may be disabled or noisy. That is expected for this environment.

---

## Runtime Directories and Source Control

The repository keeps runtime directories present with per-directory `.gitignore` sentinels.

These directories are expected to contain generated or private local state:

```text
home_dir/
mysql_volume/
nginx_sites/
nginx_sites_enabled/
nginx_ssl/
```

Do not commit generated contents from these directories unless there is an intentional project-level reason.

Typical ignored contents include:

- MySQL data files.
- Generated local sites.
- Generated nginx configs.
- Generated local certificates.
- OMZ installs.
- SSH keys.
- Database dumps.

---

## Cleanup

Stop containers:

```bash
make down
```

Remove project database volume state and reset the local MySQL volume directory:

```bash
make clean
```

`make clean` is destructive for local project database state. Dump anything important first:

```bash
make dump_database
```

---

## MySQL Volume Migration Note

When moving a raw `mysql_volume` directory between host systems, file ownership may not match the new host user.

If MySQL boot-loops or cannot read transferred files, correct ownership from the host:

```bash
# Bring current containers down before changing ownership underneath
#    MySQL volume to avoid unintended behavior
make down

sudo chown -R "$(id -u):$(id -g)" mysql_volume

# Bring environment back up; which will fix ownership
make up
```

This is only for raw volume migration. Normal database backup/restore should prefer SQL dumps created with `make dump_database`.
