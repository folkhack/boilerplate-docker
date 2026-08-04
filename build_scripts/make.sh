#!/usr/bin/env bash

set -euo pipefail

echo

ERROR=$'\033[38;5;9mERROR\033[39m :'
WARNING=$'\033[38;5;9mWARNING\033[39m :'

COMMAND="${1:-help}"

# Ensure that there's a configuration.
if [[ ! -f .env && "$COMMAND" != "config" && "$COMMAND" != "help" && "$COMMAND" != "--help" && "$COMMAND" != "-h" && "$COMMAND" != "nginx_normalize_ssl" ]]; then
    echo -e "$ERROR .env not present! D="
    echo -e "Either copy the .env.sample over to .env and configure by hand or run \"make config\"!\n"
    exit 1
fi

# Grab the configuration if we can.
if [[ -f .env ]]; then
    # shellcheck disable=SC1091
    source .env
fi

compose() {
    docker compose "$@"
}

require_compose_services() {

    local missing=0

    if ! compose ps --status running --services | grep -qx 'php_app'; then
        echo -e "$ERROR Docker Compose service \"php_app\" is not running."
        missing=1
    fi

    if ! compose ps --status running --services | grep -qx 'mysql'; then
        echo -e "$ERROR Docker Compose service \"mysql\" is not running."
        missing=1
    fi

    if [[ "$missing" -ne 0 ]]; then
        echo
        echo "Run:"
        echo "  make up"
        echo
        exit 1
    fi
}

app_container_exec () {

    local cmd="$1"
    local workdir="${2:-}"

    local exec_args=(
        exec
        --interactive
        --tty
        --user "${USER_ID}"
        --env HOME=/home/www-data
        --env USER=www-data
        --env LOGNAME=www-data
    )

    if [[ -n "$workdir" ]]; then
        exec_args+=( --workdir "$workdir" )
    fi

    exec_args+=( php_app bash -lc "$cmd" )

    compose "${exec_args[@]}"
}

app_container_exec_non_tty () {

    local cmd="$1"
    local workdir="${2:-}"

    local exec_args=(
        exec
        -T
        --user "${USER_ID}"
        --env HOME=/home/www-data
        --env USER=www-data
        --env LOGNAME=www-data
    )

    if [[ -n "$workdir" ]]; then
        exec_args+=( --workdir "$workdir" )
    fi

    exec_args+=( php_app bash -lc "$cmd" )

    compose "${exec_args[@]}"
}

app_container_exec_root () {

    local cmd="$1"
    local workdir="${2:-}"

    local exec_args=(
        exec
        --interactive
        --tty
        --env HOME=/root
        --env USER=root
        --env LOGNAME=root
    )

    if [[ -n "$workdir" ]]; then
        exec_args+=( --workdir "$workdir" )
    fi

    exec_args+=( php_app bash -lc "$cmd" )

    compose "${exec_args[@]}"
}

app_container_exec_root_non_tty () {

    local cmd="$1"
    local workdir="${2:-}"

    local exec_args=(
        exec
        -T
        --env HOME=/root
        --env USER=root
        --env LOGNAME=root
    )

    if [[ -n "$workdir" ]]; then
        exec_args+=( --workdir "$workdir" )
    fi

    exec_args+=( php_app bash -lc "$cmd" )

    compose "${exec_args[@]}"
}

app_shell_for_home () {

    local user="$1"
    local home="$2"
    local shell

    local exec_args=(
        exec
        -T
        --user "$user"
        --env HOME="$home"
        php_app
        bash
        -lc
        'if command -v zsh >/dev/null 2>&1 && [[ -d "$HOME/.oh-my-zsh" && -f "$HOME/.zshrc" ]]; then printf zsh; else printf bash; fi'
    )

    shell="$(compose "${exec_args[@]}" 2>/dev/null || printf bash)"

    if [[ "$shell" == "zsh" ]]; then
        printf 'zsh'
    else
        printf 'bash'
    fi
}

print_terminal_banner () {

    local message="$1"

    echo '------------------------------------------------------------------------'
    echo -e "|  ${message}"
    echo '------------------------------------------------------------------------'
}

print_section () {

    local message="$1"

    echo
    echo '------------------------------------------------------------------------'
    echo "${message}"
    echo '------------------------------------------------------------------------'
}

print_step () {

    local message="$1"

    echo
    echo "-- ${message}"
}


print_help () {

    cat <<'EOF'
Boilerplate Docker

Usage:
  make <command>

Common setup:
  make help                 Show this command reference
  make doctor               Run non-destructive environment/script checks
  make config               Create or overwrite the local .env configuration
  make build                Build the application container
  make build_full           Build the application container without cache
  make install_omz          Install/configure zsh + Oh My Zsh for www-data and root
  make install_node_tooling Install global Node tooling: grunt, gulp, bower, pm2
  make install_wp_cli       Install or update WP-CLI in the app container

Docker environment:
  make up                   Start the environment in the background
  make upf                  Start the environment in the foreground
  make down                 Stop the environment and remove Compose volumes
  make restart              Restart Compose services
  make logs                 Tail Compose logs
  make clean                Delete ephemeral environment assets, including DB volumes

Terminal/database:
  make term                 Open an app-container shell as www-data
  make root                 Open an app-container shell as root
  make mysql                Open a MySQL client session as root
  make create_database      Create a MySQL database in the Dockerized MySQL container
  make dump_database        Dump a MySQL database to ignored runtime home_dir

Nginx/PHP-FPM:
  make nginx_reload         Test nginx config and reload nginx
  make nginx_restart        Backward-compatible safe nginx reload
  make nginx_test           Test nginx configuration
  make nginx_normalize_ssl  Normalize generated site configs to use listen 443 ssl
  make php_fpm_test         Test PHP-FPM configuration
  make php_fpm_restart      Gracefully reload PHP-FPM

SSH keys:
  make import_ssh_keys      Import existing SSH keys into ignored runtime home_dir
  make generate_ssh_keys    Generate new SSH keys in ignored runtime home_dir

Site scaffolding:
  make setup_static             Scaffold a static site
  make setup_wordpress          Scaffold a WordPress site
  make setup_wordpress_vanilla  Scaffold a standard vanilla WordPress site
  make setup_laravel            Scaffold a latest-Laravel site
  make laravel_artisan          Run an Artisan command in a Laravel site
  make laravel_npm_build        Run npm install + npm run build in a Laravel site
EOF
}

mysql_exec () {

    local sql="$1"

    compose exec -T mysql env MYSQL_PWD=root mysql -uroot -e "$sql"
}

mysql_dump () {

    local database="$1"
    local dump_file="$2"

    compose exec -T mysql env MYSQL_PWD=root mysqldump \
        -uroot \
        --single-transaction \
        --quick \
        --routines \
        --triggers \
        --events \
        --databases "$database" > "$dump_file"
}


quote_env_value () {

    local value="$1"

    value="${value//\\/\\\\}"
    value="${value//\"/\\\"}"

    printf '"%s"' "$value"
}

set_env_value () {

    local env_file="$1"
    local key="$2"
    local value="$3"
    local escaped_value

    escaped_value="$(printf '%s' "$value" | sed -e 's/[#\/&]/\\&/g')"

    if grep -qE "^${key}=" "$env_file"; then
        sed -i -e "s#^${key}=.*#${key}=${escaped_value}#" "$env_file"
    else
        printf '%s=%s\n' "$key" "$value" >> "$env_file"
    fi
}

require_laravel_site () {

    local site_hostname="$1"
    local site_root_local="./nginx_sites/${site_hostname}"

    validate_hostname "$site_hostname"

    if [[ ! -f "${site_root_local}/artisan" ]]; then
        echo -e "$ERROR Laravel site not found at ${site_root_local}."
        echo 'Run "make setup_laravel" first, or enter an existing Laravel site hostname.'
        exit 1
    fi
}

require_project_file () {

    local file="$1"

    if [[ ! -e "$file" ]]; then
        echo -e "$ERROR Required project file missing: ${file}"
        exit 1
    fi
}

write_runtime_gitignore () {

    local directory="$1"

    mkdir -p "$directory"

    cat > "${directory}/.gitignore" <<'EOF'
*
!.gitignore
EOF
}

services_are_running () {

    compose ps --status running --services 2>/dev/null | grep -qx 'php_app' && \
    compose ps --status running --services 2>/dev/null | grep -qx 'mysql'
}

normalize_nginx_ssl_listen () {

    if [[ ! -d nginx_sites_enabled ]]; then
        echo 'No nginx_sites_enabled directory found; nothing to normalize.'
        return
    fi

    local files
    files=()

    while IFS= read -r -d '' file; do
        files+=( "$file" )
    done < <( find nginx_sites_enabled -maxdepth 1 -type f -print0 )

    if [[ "${#files[@]}" -eq 0 ]]; then
        echo 'No nginx site configs found; nothing to normalize.'
        return
    fi

    echo 'Normalizing generated nginx SSL listen directives...'

    sed -i \
        -e 's/^\([[:space:]]*listen[[:space:]]\+443\);$/\1 ssl;/' \
        -e 's/^\([[:space:]]*listen[[:space:]]\+\[::\]:443\);$/\1 ssl;/' \
        "${files[@]}"

    echo 'Current 443 listen directives:'
    grep -R --line-number --include='*' -E '^[[:space:]]*listen[[:space:]]+(\[::\]:)?443' nginx_sites_enabled || true
}

validate_hostname () {

    local hostname="$1"

    if [[ ! "$hostname" =~ ^[A-Za-z0-9][A-Za-z0-9.-]*[A-Za-z0-9]$ ]]; then
        echo -e "$ERROR Invalid hostname: ${hostname}"
        echo "Use something like: wp-new.test"
        exit 1
    fi
}

validate_database_name () {

    local database="$1"

    if [[ ! "$database" =~ ^[A-Za-z0-9_]+$ ]]; then
        echo -e "$ERROR Invalid database name: ${database}"
        echo "Use only letters, numbers, and underscores."
        exit 1
    fi
}

localhost_point() {

    read -r -p "Do you want to add a 127.0.0.1 localhost point for \"${1}\"? (y/n)? " choice
    case "$choice" in
        y|Y )
            echo "127.0.0.1 $1" | sudo tee -a /etc/hosts
        ;;
    esac
}

install_wp_cli_tooling () {

    print_section 'Installing/updating WP-CLI'

    app_container_exec_root_non_tty '
        set -euo pipefail

        command -v curl >/dev/null
        command -v php >/dev/null

        wp_cli_url="https://raw.githubusercontent.com/wp-cli/builds/gh-pages/phar/wp-cli.phar"
        wp_cli_tmp="$(mktemp)"

        cleanup() {
            rm -f "$wp_cli_tmp"
        }

        trap cleanup EXIT

        echo "Downloading WP-CLI..."
        curl -fsSL "$wp_cli_url" -o "$wp_cli_tmp"

        echo "Validating WP-CLI..."
        php "$wp_cli_tmp" --info >/dev/null

        install -m 0755 "$wp_cli_tmp" /usr/local/bin/wp

        echo
        /usr/local/bin/wp --info
    '

    echo
    echo 'WP-CLI installed at /usr/local/bin/wp'
}

case "$COMMAND" in

    help|--help|-h)

        print_help
    ;;

    doctor)

        print_section 'Doctor: project and script checks'

        print_step 'Checking required project files'
        require_project_file Makefile
        require_project_file docker-compose.yml
        require_project_file Dockerfile
        require_project_file build_scripts/make.sh
        require_project_file build_scripts/self_signed_ssl.sh
        require_project_file scaffolding/nginx/nginx.conf
        require_project_file scaffolding/supervisord/supervisord.conf
        require_project_file scaffolding/static_site/nginx_server.conf
        require_project_file scaffolding/wordpress/nginx_server.conf
        require_project_file scaffolding/wordpress_vanilla/nginx_server.conf
        require_project_file scaffolding/laravel/nginx_server.conf
        echo 'Required project files present.'

        print_step 'Checking shell script syntax'
        bash -n build_scripts/make.sh
        bash -n build_scripts/self_signed_ssl.sh
        echo 'Shell syntax passed.'

        print_step 'Checking Docker Compose configuration'
        compose config >/dev/null
        echo 'Docker Compose configuration passed.'

        print_section 'Doctor: runtime checks'

        if services_are_running; then
            print_step 'Runtime versions: PHP, Composer, Node, npm'
            app_container_exec_non_tty 'php -v | sed -n "1p"; composer --version; printf "Node: "; node --version; printf "npm: "; npm --version'

            print_step 'nginx configuration test'
            app_container_exec_root_non_tty 'nginx -t'

            print_step 'PHP-FPM configuration test'
            app_container_exec_root_non_tty "php-fpm${PHP_VERSION} -t"

            print_step 'MySQL connectivity'
            compose exec -T mysql env MYSQL_PWD=root mysqladmin ping -uroot --silent

            print_step 'MySQL server version and databases'
            mysql_exec 'SELECT VERSION(); SHOW DATABASES;'

            print_section 'Doctor: runtime checks passed'
        else
            echo 'Docker services are not running; skipped runtime checks.'
            echo 'Run "make up" and then "make doctor" again for full validation.'
        fi

        print_step 'WP-CLI availability'

        app_container_exec_root_non_tty '
            if command -v wp >/dev/null 2>&1; then
                wp --info
            else
                echo "WP-CLI not installed."
            fi
        '

        print_section 'Doctor: complete'
    ;;

    config)

        # If there's an existing .env configuration then ensure we want to overwrite it before continuing.
        if [[ -f .env ]]; then

            echo '------------------------------------------------------------------------'
            echo '|                                                                      |'
            echo -e "|  $WARNING There is already a \".env\" for this Docker configuration!  |"
            echo '|                                                                      |'
            echo '------------------------------------------------------------------------'
            read -r -p 'Are you sure you want continue (existing ".env" will be overwritten!)? (y/n)? ' choice
            case "$choice" in
                y|Y ) ;;
                * ) echo -e "Exiting!\n"; exit 1;;
            esac
        fi

        echo 'Configuring project...'

        echo
        echo "The PROJECT_ROOT directory is where the application's Dockerfile lives. It is likely the"
        echo "directory that you ran this \"make config\" command from. Setting this tells Docker where"
        echo "to mount the local filesystem for things like the application's web root, MySQL volumes,"
        echo "and configurations."
        echo
        echo "EXPECTED INPUT: VALID DIRECTORY"
        echo

        read -e -r -p "PROJECT_ROOT=" -i "${PWD}" PROJECT_ROOT

        echo
        echo '----------------------------------------------------------------------------------------------'

        echo
        echo "COMPOSE_PROJECT_NAME is used for prefixing project containers, volumes, networks, etc."
        echo
        echo "EXPECTED INPUT: LOWERCASE SHORT STRING"
        echo

        read -e -r -p "COMPOSE_PROJECT_NAME=" -i 'bp' COMPOSE_PROJECT_NAME

        echo
        echo '----------------------------------------------------------------------------------------------'

        echo
        echo "APP_DOCKER_HOSTNAME is the internal hostname of the application Docker container."
        echo
        echo "EXPECTED INPUT: VALID HOSTNAME"
        echo

        read -e -r -p "APP_DOCKER_HOSTNAME=" -i "${COMPOSE_PROJECT_NAME}-docker" APP_DOCKER_HOSTNAME

        echo
        echo '----------------------------------------------------------------------------------------------'

        echo
        echo "PHP version"
        echo
        echo "EXPECTED INPUT: 8.3, 8.4, 8.5"
        echo

        read -e -r -p "PHP_VERSION=" -i "8.4" PHP_VERSION

        echo
        echo '----------------------------------------------------------------------------------------------'

        echo
        echo "Node.js version"
        echo
        echo "EXPECTED INPUT: 22, 24"
        echo

        read -e -r -p "NODE_VERSION=" -i "24" NODE_VERSION

        echo
        echo '----------------------------------------------------------------------------------------------'

        USER_ID=$(id -u "${USER}")
        GROUP_ID=$(id -g "${USER}")

        echo
        echo
        echo '.env CONFIGURATION REVIEW:'
        echo
        echo "PROJECT_ROOT=${PROJECT_ROOT}"
        echo "COMPOSE_PROJECT_NAME=${COMPOSE_PROJECT_NAME}"
        echo "APP_DOCKER_HOSTNAME=${APP_DOCKER_HOSTNAME}"
        echo "PHP_VERSION=${PHP_VERSION}"
        echo "NODE_VERSION=${NODE_VERSION}"
        echo "USER_ID=${USER_ID}"
        echo "GROUP_ID=${GROUP_ID}"
        echo

        read -r -p 'Write the above to the .env configuration file? (y/n)? ' choice
        case "$choice" in
            y|Y ) ;;
            * ) echo -e "Exiting!\n"; exit 1;;
        esac

        {
            echo "PROJECT_ROOT=${PROJECT_ROOT}"
            echo "COMPOSE_PROJECT_NAME=${COMPOSE_PROJECT_NAME}"
            echo "APP_DOCKER_HOSTNAME=${APP_DOCKER_HOSTNAME}"
            echo "PHP_VERSION=${PHP_VERSION}"
            echo "NODE_VERSION=${NODE_VERSION}"
            echo "USER_ID=${USER_ID}"
            echo "GROUP_ID=${GROUP_ID}"
        } > .env

        echo
        echo '.env configuration written! Next steps:'
        echo ' - "make build" to build the application container'
        echo ' - "make up" to bring up the application and MySQL Docker container'
        echo ' - "make setup_wordpress" to configure a WordPress site'
        echo
    ;;

    import_ssh_keys)

        echo '------------------------------------------------------------------'
        echo '|                                                                |'
        echo -e "|  $WARNING This will copy these SSH keys into a .gitignore'd   |"
        echo '|  directory that will not be checked in to SCM.                 |'
        echo '|                                                                |'
        echo '------------------------------------------------------------------'
        echo

        read -r -p "Are you sure you want to do this? (y/n)? " choice
        case "$choice" in
            y|Y ) ;;
            * ) echo -e "Exiting!\n"; exit 1;;
        esac

        read -e -r -p "SSH private key location? " -i "${HOME}/.ssh/id_rsa" SSH_PRIV_KEY_FILE
        read -e -r -p "SSH public key location? " -i "${HOME}/.ssh/id_rsa.pub" SSH_PUB_KEY_FILE

        echo

        echo "SSH Private Key Location : ${SSH_PRIV_KEY_FILE}"
        echo "SSH Public Key Location  : ${SSH_PUB_KEY_FILE}"

        read -r -p "Is the above correct? (y/n)? " choice
        case "$choice" in
            y|Y ) ;;
            * ) echo -e "Exiting!\n"; exit 1;;
        esac

        mkdir -p ./home_dir/.ssh

        cp "$SSH_PRIV_KEY_FILE" ./home_dir/.ssh/id_rsa
        cp "$SSH_PUB_KEY_FILE" ./home_dir/.ssh/id_rsa.pub

        chmod 0700 ./home_dir/.ssh
        chmod 0600 ./home_dir/.ssh/id_rsa
        chmod 0644 ./home_dir/.ssh/id_rsa.pub

        echo "Done!"
    ;;

    generate_ssh_keys)

        echo "Clearing \"./home_dir/.ssh\"..."

        rm -rf ./home_dir/.ssh
        mkdir -p ./home_dir/.ssh

        echo ".ssh directory is ready!"

        read -e -r -p 'Key comment? ' -i "${USER}@${APP_DOCKER_HOSTNAME}" KEY_COMMENT

        ssh-keygen -t rsa -b 4096 -C "$KEY_COMMENT" -f ./home_dir/.ssh/id_rsa

        chmod 0700 ./home_dir/.ssh
        chmod 0600 ./home_dir/.ssh/id_rsa
        chmod 0644 ./home_dir/.ssh/id_rsa.pub

        echo '----------------------------------------------------------------------------------------------'
        echo
        echo 'PUBLIC SSH KEY:'
        echo
        cat ./home_dir/.ssh/id_rsa.pub
        echo
        echo '----------------------------------------------------------------------------------------------'
        echo
        echo "Done!"
    ;;

    nginx_reload)

        require_compose_services
        echo "Reloading nginx in Docker container..."
        app_container_exec_root_non_tty 'nginx -t && nginx -s reload'
        echo "Done!"
    ;;

    nginx_restart)

        require_compose_services
        echo "Safely reloading nginx in Docker container..."
        echo "Note: nginx is supervisor-managed; this target reloads instead of stop/start restarting."
        app_container_exec_root_non_tty 'nginx -t && nginx -s reload'
        echo "Done!"
    ;;

    nginx_test)

        require_compose_services
        echo "Testing nginx configurations in Docker container..."
        app_container_exec_root_non_tty 'nginx -t'
        echo "Done!"
    ;;

    nginx_normalize_ssl)

        normalize_nginx_ssl_listen
    ;;

    php_fpm_test)

        require_compose_services
        echo "Testing PHP-FPM configuration in Docker container..."
        app_container_exec_root_non_tty "php-fpm${PHP_VERSION} -t"
        echo "Done!"
    ;;

    php_fpm_restart)

        require_compose_services
        echo "Gracefully reloading PHP-FPM in Docker container..."
        echo "Note: PHP-FPM is supervisor-managed; this target sends SIGUSR2 to the running master process."
        app_container_exec_root_non_tty '
            php_fpm_version="${PHP_VERSION:?}"

            php-fpm"${php_fpm_version}" -t

            pid_file="/run/php/php${php_fpm_version}-fpm.pid"
            php_fpm_pid=""

            if [[ -f "$pid_file" ]]; then
                php_fpm_pid="$(cat "$pid_file")"
            fi

            if [[ -z "$php_fpm_pid" ]] || ! kill -0 "$php_fpm_pid" >/dev/null 2>&1; then
                # Debian PHP-FPM master process appears as:
                #   php-fpm: master process (/etc/php/8.4/fpm/php-fpm.conf)
                # even though the binary is versioned as php-fpm8.4. Match the
                # actual running process shape instead of the binary name.
                php_fpm_pid="$(
                    ps -eo pid=,user=,comm=,args=                         | grep -E "^[[:space:]]*[0-9]+[[:space:]]+root[[:space:]]+php-fpm[0-9.]*[[:space:]]+php-fpm: master process"                         | head -n 1                         | sed -E "s/^[[:space:]]*([0-9]+).*/\1/"
                )"
            fi

            if [[ -z "$php_fpm_pid" ]] || ! kill -0 "$php_fpm_pid" >/dev/null 2>&1; then
                echo "PHP-FPM master process not found." >&2
                echo "Current php-fpm processes:" >&2
                ps -eo pid,user,args | grep -E "[p]hp-fpm|[p]hp${php_fpm_version}-fpm" >&2 || true
                exit 1
            fi

            kill -USR2 "$php_fpm_pid"
            echo "Sent SIGUSR2 to PHP-FPM master process PID ${php_fpm_pid}."
        '
        echo "Done!"
    ;;

    setup_static)

        require_compose_services

        read -e -r -p 'Site hostname? [ex: exampledomain.com] ' SITE_HOSTNAME
        validate_hostname "$SITE_HOSTNAME"

        read -r -p "Is \"${SITE_HOSTNAME}\" correct? (y/n)? " choice
        case "$choice" in
            y|Y ) ;;
            * ) echo -e "Exiting!\n"; exit 1;;
        esac

        NGINX_SITE_ROOT_LOCAL="./nginx_sites/${SITE_HOSTNAME}"
        NGINX_SITE_CONF_LOCAL="./nginx_sites_enabled/${SITE_HOSTNAME}"

        if [[ -e "$NGINX_SITE_ROOT_LOCAL" || -e "$NGINX_SITE_CONF_LOCAL" ]]; then
            echo
            echo -e "$WARNING Existing site root or nginx config found for ${SITE_HOSTNAME}."
            read -r -p "Overwrite existing local scaffold for ${SITE_HOSTNAME}? (y/n)? " choice
            case "$choice" in
                y|Y ) ;;
                * ) echo -e "Exiting!\n"; exit 1;;
            esac

            rm -rf "$NGINX_SITE_ROOT_LOCAL"
            rm -f "$NGINX_SITE_CONF_LOCAL"
        fi

        mkdir -p ./nginx_sites ./nginx_sites_enabled ./nginx_ssl

        echo "Moving nginx and site root scaffolding into place..."

        cp ./scaffolding/static_site/site_root "$NGINX_SITE_ROOT_LOCAL" -R
        cp ./scaffolding/static_site/nginx_server.conf "$NGINX_SITE_CONF_LOCAL"

        echo "nginx and site root scaffolding in place! (\"$NGINX_SITE_ROOT_LOCAL\", \"./nginx_sites_enabled/${SITE_HOSTNAME}\")"
        echo "Replacing exampledomain.com placeholder with ${SITE_HOSTNAME}..."

        find "$NGINX_SITE_ROOT_LOCAL" -type f -exec sed -i -e "s/exampledomain.com/${SITE_HOSTNAME}/g" {} \;
        sed -i -e "s/exampledomain.com/${SITE_HOSTNAME}/g" "$NGINX_SITE_CONF_LOCAL"

        echo "exampledomain.com replaced with ${SITE_HOSTNAME}!"
        echo "Generating self-signed SSL certificates..."

        bash ./build_scripts/self_signed_ssl.sh \
            -c=US \
            -s=California \
            -l=SD \
            -o=SPC \
            -u=FU \
            -n="$SITE_HOSTNAME" \
            -e="support@${SITE_HOSTNAME}" \
            -p=./nginx_ssl/

        echo "Self-signed SSL certificates generated!"
        echo "${SITE_HOSTNAME} setup! Reloading nginx..."

        app_container_exec_root_non_tty 'nginx -t && nginx -s reload'

        if [[ -f ".srl" ]]; then
            rm .srl
        fi

        localhost_point "$SITE_HOSTNAME"

        echo "Done!"
    ;;

    create_database)

        require_compose_services

        read -e -r -p 'Database name? [ex: exampledomain_lv] ' SITE_DB
        validate_database_name "$SITE_DB"

        echo
        echo "Database name : ${SITE_DB}"

        read -r -p "Is the above correct? (y/n)? " choice
        case "$choice" in
            y|Y ) ;;
            * ) echo -e "Exiting!\n"; exit 1;;
        esac

        echo "Creating development database ${SITE_DB}..."

        mysql_exec "CREATE DATABASE IF NOT EXISTS \`${SITE_DB}\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;"

        echo "${SITE_DB} ready!"
    ;;

    dump_database)

        require_compose_services

        read -e -r -p 'Database name to dump? [ex: exampledomain_wp] ' SITE_DB
        validate_database_name "$SITE_DB"

        DUMP_DIR='./home_dir'
        DUMP_TIMESTAMP="$(date '+%Y%m%d_%H%M%S')"
        DUMP_FILE="${SITE_DB}_${DUMP_TIMESTAMP}.sql"
        DUMP_LOCAL="${DUMP_DIR}/${DUMP_FILE}"
        DUMP_TMP="${DUMP_LOCAL}.tmp"

        echo
        echo "Database name : ${SITE_DB}"
        echo "Dump file     : ${DUMP_LOCAL}"

        read -r -p "Is the above correct? (y/n)? " choice
        case "$choice" in
            y|Y ) ;;
            * ) echo -e "Exiting!\n"; exit 1;;
        esac

        mkdir -p "$DUMP_DIR"
        rm -f "$DUMP_TMP"

        echo "Dumping ${SITE_DB} to ${DUMP_LOCAL}..."

        if mysql_dump "$SITE_DB" "$DUMP_TMP"; then
            mv "$DUMP_TMP" "$DUMP_LOCAL"
            chmod 0644 "$DUMP_LOCAL"
        else
            rm -f "$DUMP_TMP"
            echo -e "$ERROR Database dump failed."
            exit 1
        fi

        echo
        echo "Database dump written!"
        echo "  ${DUMP_LOCAL}"
    ;;

    setup_wordpress)

        require_compose_services

        read -e -r -p 'Site hostname? [ex: exampledomain.com] ' SITE_HOSTNAME
        read -e -r -p 'Database name? [ex: exampledomain_wp] ' SITE_DB

        validate_hostname "$SITE_HOSTNAME"
        validate_database_name "$SITE_DB"

        echo
        echo "Site hostname : ${SITE_HOSTNAME}"
        echo "Database name : ${SITE_DB}"
        echo "Composer mode : Use active composer.json from boilerplate-seat"
        echo

        read -r -p "Is the above correct? (y/n)? " choice
        case "$choice" in
            y|Y ) ;;
            * ) echo -e "Exiting!\n"; exit 1;;
        esac

        install_wp_cli_tooling

        NGINX_SITE_ROOT_LOCAL="./nginx_sites/${SITE_HOSTNAME}"
        NGINX_SITE_ROOT_REMOTE="/var/www/nginx_sites/${SITE_HOSTNAME}"
        NGINX_SITE_CONF_LOCAL="./nginx_sites_enabled/${SITE_HOSTNAME}"

        if [[ -e "$NGINX_SITE_ROOT_LOCAL" || -e "$NGINX_SITE_CONF_LOCAL" ]]; then
            echo
            echo -e "$WARNING Existing site root or nginx config found for ${SITE_HOSTNAME}."
            read -r -p "Overwrite existing local scaffold for ${SITE_HOSTNAME}? (y/n)? " choice
            case "$choice" in
                y|Y ) ;;
                * ) echo -e "Exiting!\n"; exit 1;;
            esac

            rm -rf "$NGINX_SITE_ROOT_LOCAL"
            rm -f "$NGINX_SITE_CONF_LOCAL"
        fi

        mkdir -p ./nginx_sites ./nginx_sites_enabled ./nginx_ssl

        echo "Creating development database ${SITE_DB}..."
        mysql_exec "CREATE DATABASE IF NOT EXISTS \`${SITE_DB}\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;"
        echo "${SITE_DB} ready!"

        echo "Cloning Boilerplate Seat from GitHub..."
        git clone https://github.com/folkhack/boilerplate-seat.git "$NGINX_SITE_ROOT_LOCAL"
        echo "Boilerplate Seat cloned into ${NGINX_SITE_ROOT_LOCAL}."

        echo "Using active composer.json from cloned boilerplate-seat."

        echo "Creating wp_config.php from wp_config.sample.php..."
        cp "${NGINX_SITE_ROOT_LOCAL}/wp_config.sample.php" "${NGINX_SITE_ROOT_LOCAL}/wp_config.php"

        echo "Writing Docker/local WordPress config values..."
        sed -i \
            -e "s#http://wp-boilerplate.test#https://${SITE_HOSTNAME}#g" \
            -e "s#wp-boilerplate.test#${SITE_HOSTNAME}#g" \
            -e "s#bp_env( 'DB_NAME',     'wordpress' )#bp_env( 'DB_NAME',     '${SITE_DB}' )#g" \
            -e "s#bp_env( 'DB_USER',     'wordpress' )#bp_env( 'DB_USER',     'root' )#g" \
            -e "s#bp_env( 'DB_PASSWORD', 'wordpress' )#bp_env( 'DB_PASSWORD', 'root' )#g" \
            -e "s#bp_env( 'DB_HOST',     '127.0.0.1' )#bp_env( 'DB_HOST',     'mysql' )#g" \
            "${NGINX_SITE_ROOT_LOCAL}/wp_config.php"

        echo "Installing nginx site configuration..."
        cp ./scaffolding/wordpress/nginx_server.conf "$NGINX_SITE_CONF_LOCAL"
        sed -i -e "s/exampledomain.com/${SITE_HOSTNAME}/g" "$NGINX_SITE_CONF_LOCAL"

        echo "Generating self-signed SSL certificates..."
        bash ./build_scripts/self_signed_ssl.sh \
            -c=US \
            -s=California \
            -l=SD \
            -o=SPC \
            -u=FU \
            -n="$SITE_HOSTNAME" \
            -e="support@${SITE_HOSTNAME}" \
            -p=./nginx_ssl/

        echo "Self-signed SSL certificates generated!"

        if [[ -f ".srl" ]]; then
            rm .srl
        fi

        echo "Running Composer install inside php_app..."
        app_container_exec_non_tty "composer install -vvv" "$NGINX_SITE_ROOT_REMOTE"

        echo "Validating installed WordPress seat..."
        app_container_exec_non_tty "composer validate" "$NGINX_SITE_ROOT_REMOTE"
        app_container_exec_non_tty "php -l public/index.php && php -l public/wp-config.php && php -l wp_config.sample.php && php -l scripts/cleanup_wp_core_content.php" "$NGINX_SITE_ROOT_REMOTE"

        echo "Testing and reloading nginx..."
        app_container_exec_root_non_tty "nginx -t && nginx -s reload"

        echo
        echo "Install summary:"
        echo "  Local root     : ${NGINX_SITE_ROOT_LOCAL}"
        echo "  Remote root    : ${NGINX_SITE_ROOT_REMOTE}"
        echo "  Nginx conf     : ${NGINX_SITE_CONF_LOCAL}"
        echo "  URL            : https://${SITE_HOSTNAME}"
        echo "  Login          : https://${SITE_HOSTNAME}/wp/wp-login.php"
        echo "  Database       : ${SITE_DB}"
        echo

        echo "Core/plugin/theme directories:"
        find "${NGINX_SITE_ROOT_LOCAL}/public/wp/wp-content/plugins" -maxdepth 2 -print 2>/dev/null | sort || true
        find "${NGINX_SITE_ROOT_LOCAL}/public/wp/wp-content/themes" -maxdepth 1 -type d -print 2>/dev/null | sort || true
        find "${NGINX_SITE_ROOT_LOCAL}/public/content/plugins" -maxdepth 2 -type d -print 2>/dev/null | sort || true
        find "${NGINX_SITE_ROOT_LOCAL}/public/content/themes" -maxdepth 2 -type d -print 2>/dev/null | sort || true

        localhost_point "$SITE_HOSTNAME"

        echo "Done setting up Boilerplate + WordPress!"
    ;;

    setup_wordpress_vanilla)

        require_compose_services

        read -e -r -p 'Site hostname? [ex: exampledomain.com] ' SITE_HOSTNAME
        read -e -r -p 'Database name? [ex: exampledomain_wp] ' SITE_DB

        validate_hostname "$SITE_HOSTNAME"
        validate_database_name "$SITE_DB"

        echo
        echo "Site hostname  : ${SITE_HOSTNAME}"
        echo "Database name  : ${SITE_DB}"
        echo "WordPress mode : Vanilla WordPress via WP-CLI"
        echo

        read -r -p "Is the above correct? (y/n)? " choice
        case "$choice" in
            y|Y ) ;;
            * ) echo -e "Exiting!\n"; exit 1;;
        esac

        install_wp_cli_tooling

        NGINX_SITE_ROOT_LOCAL="./nginx_sites/${SITE_HOSTNAME}"
        NGINX_SITE_ROOT_REMOTE="/var/www/nginx_sites/${SITE_HOSTNAME}"
        NGINX_SITE_CONF_LOCAL="./nginx_sites_enabled/${SITE_HOSTNAME}"

        if [[ -e "$NGINX_SITE_ROOT_LOCAL" || -e "$NGINX_SITE_CONF_LOCAL" ]]; then
            echo
            echo -e "$WARNING Existing site root or nginx config found for ${SITE_HOSTNAME}."

            read -r -p "Overwrite existing local scaffold for ${SITE_HOSTNAME}? (y/n)? " choice
            case "$choice" in
                y|Y ) ;;
                * ) echo -e "Exiting!\n"; exit 1;;
            esac

            rm -rf "$NGINX_SITE_ROOT_LOCAL"
            rm -f "$NGINX_SITE_CONF_LOCAL"
        fi

        mkdir -p \
            ./nginx_sites \
            ./nginx_sites_enabled \
            ./nginx_ssl \
            "$NGINX_SITE_ROOT_LOCAL"

        echo "Creating development database ${SITE_DB}..."

        mysql_exec "
            CREATE DATABASE IF NOT EXISTS \`${SITE_DB}\`
            CHARACTER SET utf8mb4
            COLLATE utf8mb4_unicode_ci;
        "

        echo "${SITE_DB} ready!"

        echo "Installing vanilla nginx site configuration..."

        cp \
            ./scaffolding/wordpress_vanilla/nginx_server.conf \
            "$NGINX_SITE_CONF_LOCAL"

        sed -i \
            -e "s/exampledomain.com/${SITE_HOSTNAME}/g" \
            "$NGINX_SITE_CONF_LOCAL"

        echo "Generating self-signed SSL certificates..."

        bash ./build_scripts/self_signed_ssl.sh \
            -c=US \
            -s=California \
            -l=SD \
            -o=SPC \
            -u=FU \
            -n="$SITE_HOSTNAME" \
            -e="support@${SITE_HOSTNAME}" \
            -p=./nginx_ssl/

        echo "Self-signed SSL certificates generated!"

        if [[ -f ".srl" ]]; then
            rm .srl
        fi

        echo "Downloading vanilla WordPress core..."

        app_container_exec_non_tty \
            'wp core download https://wordpress.org/latest.zip --force' \
            "$NGINX_SITE_ROOT_REMOTE"

        echo "Creating standard wp-config.php..."

        app_container_exec_non_tty "
            wp config create \
                --dbname='${SITE_DB}' \
                --dbuser='root' \
                --dbpass='root' \
                --dbhost='mysql' \
                --dbcharset='utf8mb4' \
                --dbcollate='' \
                --dbprefix='wp_' \
                --skip-check
        " "$NGINX_SITE_ROOT_REMOTE"

        echo "Validating vanilla WordPress installation..."

        app_container_exec_non_tty \
            'wp core verify-checksums' \
            "$NGINX_SITE_ROOT_REMOTE"

        app_container_exec_non_tty \
            'php -l index.php && php -l wp-config.php' \
            "$NGINX_SITE_ROOT_REMOTE"

        echo "Testing and reloading nginx..."

        app_container_exec_root_non_tty \
            'nginx -t && nginx -s reload'

        echo
        echo "Install summary:"
        echo "  Local root  : ${NGINX_SITE_ROOT_LOCAL}"
        echo "  Remote root : ${NGINX_SITE_ROOT_REMOTE}"
        echo "  Nginx conf  : ${NGINX_SITE_CONF_LOCAL}"
        echo "  URL         : https://${SITE_HOSTNAME}"
        echo "  Installer   : https://${SITE_HOSTNAME}/wp-admin/install.php"
        echo "  Database    : ${SITE_DB}"
        echo
        echo "WordPress has been downloaded and configured."
        echo "Complete the standard WordPress installation in your browser."
        echo

        localhost_point "$SITE_HOSTNAME"

        echo "Done setting up vanilla WordPress!"
    ;;

    setup_laravel)

        require_compose_services

        read -e -r -p 'Site hostname? [ex: exampledomain.com] ' SITE_HOSTNAME
        read -e -r -p 'Database name? [ex: exampledomain_lv] ' SITE_DB
        read -e -r -p 'Application name? [ex: Example Application] ' APP_NAME

        validate_hostname "$SITE_HOSTNAME"
        validate_database_name "$SITE_DB"

        if [[ -z "$APP_NAME" ]]; then
            APP_NAME="$SITE_HOSTNAME"
        fi

        echo
        echo "Site hostname    : ${SITE_HOSTNAME}"
        echo "Database name    : ${SITE_DB}"
        echo "Application name : ${APP_NAME}"
        echo "Laravel mode     : Latest laravel/laravel via Composer create-project"

        read -r -p "Is the above correct? (y/n)? " choice
        case "$choice" in
            y|Y ) ;;
            * ) echo -e "Exiting!\n"; exit 1;;
        esac

        NGINX_SITE_ROOT_LOCAL="./nginx_sites/${SITE_HOSTNAME}"
        NGINX_SITE_ROOT_REMOTE="/var/www/nginx_sites/${SITE_HOSTNAME}"
        NGINX_SITE_CONF_LOCAL="./nginx_sites_enabled/${SITE_HOSTNAME}"

        if [[ -e "$NGINX_SITE_ROOT_LOCAL" || -e "$NGINX_SITE_CONF_LOCAL" ]]; then
            echo
            echo -e "$WARNING Existing site root or nginx config found for ${SITE_HOSTNAME}."
            read -r -p "Overwrite existing local scaffold for ${SITE_HOSTNAME}? (y/n)? " choice
            case "$choice" in
                y|Y ) ;;
                * ) echo -e "Exiting!\n"; exit 1;;
            esac

            rm -rf "$NGINX_SITE_ROOT_LOCAL"
            rm -f "$NGINX_SITE_CONF_LOCAL"
        fi

        mkdir -p ./nginx_sites ./nginx_sites_enabled ./nginx_ssl

        echo "Creating development database ${SITE_DB}..."
        mysql_exec "CREATE DATABASE IF NOT EXISTS \`${SITE_DB}\` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;"
        echo "${SITE_DB} ready!"

        echo "Installing nginx site configuration..."
        cp ./scaffolding/laravel/nginx_server.conf "$NGINX_SITE_CONF_LOCAL"
        sed -i -e "s/exampledomain.com/${SITE_HOSTNAME}/g" "$NGINX_SITE_CONF_LOCAL"

        echo "Generating self-signed SSL certificates..."
        bash ./build_scripts/self_signed_ssl.sh \
            -c=US \
            -s=California \
            -l=SD \
            -o=SPC \
            -u=FU \
            -n="$SITE_HOSTNAME" \
            -e="support@${SITE_HOSTNAME}" \
            -p=./nginx_ssl/

        echo "Self-signed SSL certificates generated!"

        if [[ -f ".srl" ]]; then
            rm .srl
        fi

        echo "Creating latest Laravel project in ${NGINX_SITE_ROOT_LOCAL}..."
        app_container_exec_non_tty "composer create-project --prefer-dist --no-interaction --no-scripts laravel/laravel ${NGINX_SITE_ROOT_REMOTE}"

        if [[ ! -f "${NGINX_SITE_ROOT_LOCAL}/.env" && -f "${NGINX_SITE_ROOT_LOCAL}/.env.example" ]]; then
            cp "${NGINX_SITE_ROOT_LOCAL}/.env.example" "${NGINX_SITE_ROOT_LOCAL}/.env"
        fi

        if [[ ! -f "${NGINX_SITE_ROOT_LOCAL}/.env" ]]; then
            echo -e "$ERROR Laravel .env file was not created."
            exit 1
        fi

        echo "Writing Docker/local Laravel .env values..."
        set_env_value "${NGINX_SITE_ROOT_LOCAL}/.env" 'APP_NAME' "$(quote_env_value "$APP_NAME")"
        set_env_value "${NGINX_SITE_ROOT_LOCAL}/.env" 'APP_ENV' 'local'
        set_env_value "${NGINX_SITE_ROOT_LOCAL}/.env" 'APP_DEBUG' 'true'
        set_env_value "${NGINX_SITE_ROOT_LOCAL}/.env" 'APP_URL' "https://${SITE_HOSTNAME}"
        set_env_value "${NGINX_SITE_ROOT_LOCAL}/.env" 'DB_CONNECTION' 'mysql'
        set_env_value "${NGINX_SITE_ROOT_LOCAL}/.env" 'DB_HOST' 'mysql'
        set_env_value "${NGINX_SITE_ROOT_LOCAL}/.env" 'DB_PORT' '3306'
        set_env_value "${NGINX_SITE_ROOT_LOCAL}/.env" 'DB_DATABASE' "$SITE_DB"
        set_env_value "${NGINX_SITE_ROOT_LOCAL}/.env" 'DB_USERNAME' 'root'
        set_env_value "${NGINX_SITE_ROOT_LOCAL}/.env" 'DB_PASSWORD' 'root'
        set_env_value "${NGINX_SITE_ROOT_LOCAL}/.env" 'SESSION_DRIVER' 'file'
        set_env_value "${NGINX_SITE_ROOT_LOCAL}/.env" 'CACHE_STORE' 'file'
        set_env_value "${NGINX_SITE_ROOT_LOCAL}/.env" 'QUEUE_CONNECTION' 'sync'

        echo "Refreshing Laravel autoload/package discovery..."
        app_container_exec_non_tty 'composer dump-autoload --no-interaction' "$NGINX_SITE_ROOT_REMOTE"

        echo "Generating Laravel application key..."
        app_container_exec_non_tty 'php artisan key:generate --force --no-interaction' "$NGINX_SITE_ROOT_REMOTE"

        echo "Running Laravel database migrations..."
        app_container_exec_non_tty 'php artisan migrate --force --no-interaction' "$NGINX_SITE_ROOT_REMOTE"

        echo "Setting Laravel writable directory permissions..."
        app_container_exec_root_non_tty 'chown -R www-data:www-data storage bootstrap/cache && chmod -R ug+rwX storage bootstrap/cache' "$NGINX_SITE_ROOT_REMOTE"

        echo "Validating installed Laravel site..."
        app_container_exec_non_tty 'composer validate --no-interaction --no-check-publish' "$NGINX_SITE_ROOT_REMOTE"
        app_container_exec_non_tty 'php artisan about --no-interaction' "$NGINX_SITE_ROOT_REMOTE"
        app_container_exec_non_tty 'php artisan config:clear --no-interaction' "$NGINX_SITE_ROOT_REMOTE"
        app_container_exec_non_tty 'php artisan route:list --no-interaction' "$NGINX_SITE_ROOT_REMOTE"
        app_container_exec_non_tty 'php artisan migrate:status --no-interaction' "$NGINX_SITE_ROOT_REMOTE"
        app_container_exec_non_tty 'php -l public/index.php' "$NGINX_SITE_ROOT_REMOTE"

        echo "Testing and reloading nginx..."
        app_container_exec_root_non_tty 'nginx -t && nginx -s reload'

        echo
        echo "Install summary:"
        echo "  Local root  : ${NGINX_SITE_ROOT_LOCAL}"
        echo "  Remote root : ${NGINX_SITE_ROOT_REMOTE}"
        echo "  Nginx conf  : ${NGINX_SITE_CONF_LOCAL}"
        echo "  URL         : https://${SITE_HOSTNAME}"
        echo "  Database    : ${SITE_DB}"
        echo
        echo "Useful next commands:"
        echo "  make laravel_artisan"
        echo "  make laravel_npm_build"
        echo "  make dump_database"
        echo

        localhost_point "$SITE_HOSTNAME"

        echo "Done setting up Laravel!"
    ;;

    laravel_artisan)

        require_compose_services

        read -e -r -p 'Site hostname? [ex: exampledomain.com] ' SITE_HOSTNAME
        require_laravel_site "$SITE_HOSTNAME"

        read -e -r -p 'Artisan command? [ex: migrate] ' -i 'about' ARTISAN_COMMAND

        if [[ -z "$ARTISAN_COMMAND" ]]; then
            echo -e "$ERROR Missing Artisan command."
            exit 1
        fi

        NGINX_SITE_ROOT_REMOTE="/var/www/nginx_sites/${SITE_HOSTNAME}"

        app_container_exec "php artisan ${ARTISAN_COMMAND}" "$NGINX_SITE_ROOT_REMOTE"
    ;;

    laravel_npm_build)

        require_compose_services

        read -e -r -p 'Site hostname? [ex: exampledomain.com] ' SITE_HOSTNAME
        require_laravel_site "$SITE_HOSTNAME"

        NGINX_SITE_ROOT_REMOTE="/var/www/nginx_sites/${SITE_HOSTNAME}"

        app_container_exec_non_tty 'npm install && npm run build' "$NGINX_SITE_ROOT_REMOTE"
    ;;

    build)

        compose build
    ;;

    build_full)

        compose build --no-cache
    ;;

    up)

        compose up -d
    ;;

    upf)

        compose up
    ;;

    down)

        compose down --volumes
    ;;

    restart)

        compose restart
    ;;

    term)

        require_compose_services

        START_SHELL="$(app_shell_for_home "${USER_ID}" '/home/www-data')"

        print_terminal_banner "Opening ${START_SHELL} within app Docker container as www-data user..."

        app_container_exec "exec ${START_SHELL} -l" '/var/www/nginx_sites'
    ;;

    root)

        require_compose_services

        START_SHELL="$(app_shell_for_home 'root' '/root')"

        print_terminal_banner "${WARNING} Opening ${START_SHELL} within app Docker container as root user..."

        app_container_exec_root "exec ${START_SHELL} -l"
    ;;

    mysql)

        require_compose_services
        compose exec --interactive --tty mysql env MYSQL_PWD=root mysql -uroot
    ;;

    install_omz)

        require_compose_services

        echo 'Ensuring zsh is installed in the application container...'

        app_container_exec_root_non_tty 'apt-get update && apt-get install -y zsh'
        app_container_exec_root_non_tty 'zsh_bin="$(command -v zsh)" && usermod --shell "$zsh_bin" root && usermod --shell "$zsh_bin" www-data'

        echo 'Downloading the current Oh My Zsh installer into the mounted www-data home...'

        app_container_exec_non_tty 'curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh -o /home/www-data/install_omz.sh && chmod 0755 /home/www-data/install_omz.sh'

        echo 'Installing Oh My Zsh for www-data if needed...'

        app_container_exec_non_tty 'if [[ ! -d /home/www-data/.oh-my-zsh ]]; then RUNZSH=no CHSH=no ZSH=/home/www-data/.oh-my-zsh sh /home/www-data/install_omz.sh --unattended; fi'
        app_container_exec_non_tty 'cp /scaffolding/zsh/zshrc /home/www-data/.zshrc'
        app_container_exec_root_non_tty 'chown -R www-data:www-data /home/www-data/.oh-my-zsh /home/www-data/.zshrc /home/www-data/install_omz.sh'

        echo 'Installing Oh My Zsh for root if needed...'

        app_container_exec_root_non_tty 'install -m 0755 /home/www-data/install_omz.sh /root/install_omz.sh'
        app_container_exec_root_non_tty 'if [[ ! -d /root/.oh-my-zsh ]]; then RUNZSH=no CHSH=no ZSH=/root/.oh-my-zsh sh /root/install_omz.sh --unattended; fi'
        app_container_exec_root_non_tty 'cp /scaffolding/zsh/zshrc /root/.zshrc'

        echo 'Oh My Zsh installed/configured for www-data and root!'
    ;;

    install_node_tooling)

        require_compose_services
        app_container_exec_root_non_tty "npm install -g grunt gulp bower pm2"
    ;;

    install_wp_cli)

        require_compose_services
        install_wp_cli_tooling
    ;;

    logs)

        compose logs -f
    ;;

    clean)

        echo '----------------------------------------------------------------'
        echo '|                                                              |'
        echo -e "|  $WARNING This will delete your current working databases!  |"
        echo '|                                                              |'
        echo '----------------------------------------------------------------'
        read -r -p 'Are you sure you want to do this? (y/n)? ' choice
        case "$choice" in
            y|Y ) ;;
            * ) echo -e "Exiting!\n"; exit 1;;
        esac

        compose down --volumes --remove-orphans

        sudo rm -rf ./mysql_volume/
        write_runtime_gitignore mysql_volume
    ;;

    *)

        echo -e "$ERROR Unknown command: ${COMMAND}"
        echo
        echo 'Run "make help" to view available commands.'
        exit 1
    ;;
esac

echo

