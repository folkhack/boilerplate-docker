FROM debian:trixie-slim
LABEL maintainer="John Parks"

# Add run-user ID user/group arguments for setting ownership of www-data owned directories
ARG USER_ID
ARG GROUP_ID

# PHP/Node.js version to install
ARG PHP_VERSION
ARG NODE_VERSION

# Set an environment variable for the PHP version for supervisord.conf to pick up later
ENV PHP_VERSION ${PHP_VERSION}

# Non-interactive front-end
ENV DEBIAN_FRONTEND noninteractive

# Set the timezone for the server
ENV TZ=America/Los_Angeles
RUN ln -snf /usr/share/zoneinfo/$TZ /etc/localtime && echo $TZ > /etc/timezone

# Update packages and install base packages
RUN apt-get update
RUN apt-get install -y \
    nano \
    zsh \
    supervisor \
    curl \
    wget \
    apt-utils \
    gnupg \
    git \
    gettext \
    nginx-full \
    openssl \
    ca-certificates \
    lsb-release \
    apt-transport-https \
    unzip \
    default-mysql-client

# Install Node.js from NodeSource without the deprecated setup_X script.
#
# Node 22 is the oldest currently-supported LTS line. Debian Buster has glibc 2.28,
# which keeps this viable for a resurrection build while avoiding the Node 10 path.
RUN mkdir -p /etc/apt/keyrings \
    && curl -fsSL https://deb.nodesource.com/gpgkey/nodesource-repo.gpg.key \
        | gpg --dearmor -o /etc/apt/keyrings/nodesource.gpg \
    && echo "deb [signed-by=/etc/apt/keyrings/nodesource.gpg] https://deb.nodesource.com/node_${NODE_VERSION}.x nodistro main" \
        > /etc/apt/sources.list.d/nodesource.list \
    && apt-get update \
    && apt-get install -y nodejs

# Run the installation of PHP and packages
RUN apt-get install -y \
    php${PHP_VERSION} \
    php${PHP_VERSION}-cli \
    php${PHP_VERSION}-common \
    php${PHP_VERSION}-fpm \
    php${PHP_VERSION}-mysql \
    php${PHP_VERSION}-gd \
    php${PHP_VERSION}-curl \
    php${PHP_VERSION}-sqlite3 \
    php${PHP_VERSION}-xdebug \
    php${PHP_VERSION}-xml \
    php${PHP_VERSION}-pgsql \
    php${PHP_VERSION}-zip \
    php${PHP_VERSION}-mbstring

# Get Composer
RUN curl -sS https://getcomposer.org/installer | php -- --install-dir=/usr/local/bin --filename=composer

# Create the www directory and clear out default sites-enabled (will be mounted as a volume)
RUN mkdir -p /var/www
RUN rm -rf /etc/nginx/sites-enabled/*

# Copy over the base nginx.conf configuration
COPY scaffolding/nginx/nginx.conf /etc/nginx/nginx.conf

# Copy over the base php.ini configuration
COPY scaffolding/php/php.ini /etc/php/${PHP_VERSION}/fpm/php.ini

# Copy over the base php.ini configuration
COPY scaffolding/php/php-fpm.conf /etc/php/${PHP_VERSION}/fpm/php-fpm.conf

# Pipe all applicable logs to /dev/stdout and /dev/stderr
RUN ln -sf /dev/stdout /var/log/nginx/access.log && \
    ln -sf /dev/stderr /var/log/nginx/error.log && \
    ln -sf /dev/stderr /var/log/php${PHP_VERSION}-fpm.log

# Copy over the process listener script which logs the state-change of processes
COPY scaffolding/php/process_listener.php /process_listener.php

# Copy the supervisord configuration which manages nginx, PHP-FPM, and logging process stops
COPY scaffolding/supervisord/supervisord.conf /etc/supervisord.conf

# Expose web ports
EXPOSE 80
EXPOSE 443

# Set entrypoint
COPY scaffolding/docker/entrypoint.sh /entrypoint.sh
RUN chmod 755 /entrypoint.sh

#
# Take ownership over www-data owned directories for better Linux OS handling of file permissions
# between the Docker container and the host. Only runs if non-prod (due to wrapping conditional):
#
# 1. Checks if non-root user before applying fix
# 2. Deletes current www-data user
# 3. Deletes current www-data group
# 4. Adds user back in with USER_ID argument (set to host system's user ID - probably 1000)
# 5. Fix ownership of the directories owned by old www-data user via chown
#
# SOURCE : https://jtreminio.com/blog/running-docker-containers-as-current-host-user/
#
RUN if [ ${USER_ID:-0} -ne 0 ] && [ ${GROUP_ID:-0} -ne 0 ]; then \
    userdel -f www-data && \
    if getent group www-data ; then groupdel www-data; fi && \
    groupadd -g ${GROUP_ID} www-data && \
    useradd -l -u ${USER_ID} -g www-data www-data && \
    install -d -m 0755 -o www-data -g www-data /home/www-data && \
    chown --changes --silent --no-dereference --recursive \
          --from=33:33 ${USER_ID}:${GROUP_ID} \
        /var/www \
        /var/lib/php/sessions \
;fi

ENTRYPOINT ["/entrypoint.sh"]
