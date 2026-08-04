.DEFAULT_GOAL := help

.PHONY: \
	help \
	doctor \
	build \
	build_full \
	up \
	upf \
	down \
	restart \
	logs \
	term \
	root \
	mysql \
	dump_database \
	laravel_artisan \
	laravel_npm_build \
	install_omz \
	install_node_tooling \
	install_wp_cli \
	import_ssh_keys \
	generate_ssh_keys \
	nginx_reload \
	nginx_restart \
	nginx_test \
	nginx_normalize_ssl \
	php_fpm_test \
	php_fpm_restart \
	clean \
	config \
	setup_static \
	setup_wordpress \
	setup_wordpress_vanilla \
	setup_laravel \
	create_database

help: ;
	bash ./build_scripts/make.sh help

doctor: ;
	bash ./build_scripts/make.sh doctor

build: ;
	bash ./build_scripts/make.sh build

build_full: ;
	bash ./build_scripts/make.sh build_full

up: ;
	bash ./build_scripts/make.sh up

upf: ;
	bash ./build_scripts/make.sh upf

down: ;
	bash ./build_scripts/make.sh down

restart: ;
	bash ./build_scripts/make.sh restart

logs: ;
	bash ./build_scripts/make.sh logs

term: ;
	bash ./build_scripts/make.sh term

root: ;
	bash ./build_scripts/make.sh root

mysql: ;
	bash ./build_scripts/make.sh mysql

dump_database: ;
	bash ./build_scripts/make.sh dump_database

laravel_artisan: ;
	bash ./build_scripts/make.sh laravel_artisan

laravel_npm_build: ;
	bash ./build_scripts/make.sh laravel_npm_build

install_omz: ;
	bash ./build_scripts/make.sh install_omz

install_node_tooling: ;
	bash ./build_scripts/make.sh install_node_tooling

install_wp_cli: ;
	bash ./build_scripts/make.sh install_wp_cli

import_ssh_keys: ;
	bash ./build_scripts/make.sh import_ssh_keys

generate_ssh_keys: ;
	bash ./build_scripts/make.sh generate_ssh_keys

nginx_reload: ;
	bash ./build_scripts/make.sh nginx_reload

nginx_restart: ;
	bash ./build_scripts/make.sh nginx_restart

nginx_test: ;
	bash ./build_scripts/make.sh nginx_test

nginx_normalize_ssl: ;
	bash ./build_scripts/make.sh nginx_normalize_ssl

php_fpm_test: ;
	bash ./build_scripts/make.sh php_fpm_test

php_fpm_restart: ;
	bash ./build_scripts/make.sh php_fpm_restart

clean: ;
	bash ./build_scripts/make.sh clean

config: ;
	bash ./build_scripts/make.sh config

setup_static: ;
	bash ./build_scripts/make.sh setup_static

setup_wordpress: ;
	bash ./build_scripts/make.sh setup_wordpress

setup_wordpress_vanilla: ;
	bash ./build_scripts/make.sh setup_wordpress_vanilla

setup_laravel: ;
	bash ./build_scripts/make.sh setup_laravel

create_database: ;
	bash ./build_scripts/make.sh create_database

