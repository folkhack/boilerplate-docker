<?php

//
// Development hostnames (comma delimited)
//
define('_FHBS_DEV_HOSTS', gethostname());

//
// Development DB Creds
//
define('_FHBS_DEV_DB_USER', 'root');
define('_FHBS_DEV_DB_PASS', 'root');
define('_FHBS_DEV_DB_DB', 'example_wp');
define('_FHBS_DEV_DB_HOST', 'mysql');

//
// Production DB Creds
//
define('_FHBS_PROD_DB_USER', '');
define('_FHBS_PROD_DB_PASS', '');
define('_FHBS_PROD_DB_DB', '_wp');
define('_FHBS_PROD_DB_HOST', 'localhost');

//
// Table prefix
// - Change if multiple installs in same DB
//
$table_prefix = 'wp_';

//
// You almost certainly do not want to change these
//
define('DB_CHARSET', 'utf8');
define('DB_COLLATE', '');

//
// If hostname is found in development hosts config option
// then load development options
//
if (strpos(_FHBS_DEV_HOSTS, gethostname()) !== false) {

	// DB
	define('DB_USER', _FHBS_DEV_DB_USER);
	define('DB_PASSWORD', _FHBS_DEV_DB_PASS);
	define('DB_NAME', _FHBS_DEV_DB_DB);
	define('DB_HOST', _FHBS_DEV_DB_HOST);

	// Debugging
	ini_set('display_errors', 1);
	// define( 'SAVEQUERIES', true );
	// define( 'WP_DEBUG', true );
	// define( 'WP_DEBUG_DISPLAY', true );
	define('WP_LOCAL_DEV', true);

} else {

	// DB
	define('DB_USER', _FHBS_PROD_DB_USER);
	define('DB_PASSWORD', _FHBS_PROD_DB_PASS);
	define('DB_NAME', _FHBS_PROD_DB_DB);
	define('DB_HOST', _FHBS_PROD_DB_HOST);

	// Debugging
	ini_set('display_errors', 0);
	define('WP_DEBUG_DISPLAY', false);
	define('WP_LOCAL_DEV', false);
}

//
// Salts, for security
// - Grab from: https://api.wordpress.org/secret-key/1.1/salt
//
define('AUTH_KEY', 'put your unique phrase here');
define('SECURE_AUTH_KEY', 'put your unique phrase here');
define('LOGGED_IN_KEY', 'put your unique phrase here');
define('NONCE_KEY', 'put your unique phrase here');
define('AUTH_SALT', 'put your unique phrase here');
define('SECURE_AUTH_SALT', 'put your unique phrase here');
define('LOGGED_IN_SALT', 'put your unique phrase here');
define('NONCE_SALT', 'put your unique phrase here');

//
// Language
// - Leave blank for American English
//
define('WPLANG', '');
