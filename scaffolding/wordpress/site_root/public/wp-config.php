<?php

    //
    // Define Custom Content Directory
    //
    define( 'WP_CONTENT_DIR', __DIR__ . '/content' );
    define( 'WP_CONTENT_URL', 'http://' . $_SERVER['HTTP_HOST'] . '/content' );

    //
    // Grab WordPress configuration
    //
    include( __DIR__ . '/../wp-bootstrap-config.php' );

    //
    // Bootstrap WordPress
    //
    if ( !defined( 'ABSPATH' ) )
            define( 'ABSPATH', __DIR__ . '/wp/' );

    require_once( ABSPATH . 'wp-settings.php' );
