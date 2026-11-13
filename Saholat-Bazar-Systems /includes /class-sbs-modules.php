<?php
defined( 'ABSPATH' ) || exit;

/**
 * Module registry and loader.
 *
 * Every folder in modules/ that has a module.json is a module. Adding a new module later = dropping a folder
 * with module.json + module.php into modules/ (see README.md). Nothing else has to be edited.
 *
 * Safety rule: if the OLD stand-alone plugin of a module is still running, that module waits ("standby") so
 * nothing is registered, charged or credited twice and PHP never sees the same class twice. The admin page
 * has a button that merges the data and switches the old plugin off.
 */
class SBS_Modules {

	const OPT_ENABLED = 'sbs_modules_enabled';
	const OPT_FLUSH   = 'sbs_flush_rewrite';

	/** @var array|null */
	private static $registry = null;

	/** @var array id => loaded | standby | disabled | broken | missing */
	private static $state = array();

	/** @var array id => error message for modules that failed to load */
	private static $errors = array();

	/* ------------------------------ registry ------------------------------ */

	/** @return array id => manifest (with defaults filled in) */
	public static function registry() {
		if ( null !== self::$registry ) {
			return self::$registry;
		}
		$out   = array();
		$files = glob( SBS_DIR . 'modules/*/module.json' );
		foreach ( (array) $files as $file ) {
			$raw = json_decode( (string) file_get_contents( $file ), true );
			if ( ! is_array( $raw ) || empty( $raw['id'] ) || empty( $raw['entry'] ) ) {
				continue;
			}
			$mod = array_merge(
				array(
					'id'                => '',
					'name'              => '',
					'version'           => '0',
					'description'       => '',
					'order'             => 50,
					'entry'             => 'module.php',
					'legacy'            => array(),
					'requires'          => array(),
					'schema'            => '',
					'activate'          => '',
					'deactivate'        => '',
					'tables'            => array(),
					'option_prefixes'   => array(),
					'usermeta_prefixes' => array(),
					'postmeta_prefixes' => array(),
					'admin_links'       => array(),
					'hub'               => array(),
					'menu_parent'       => '',
					'menu_pages'        => array(),
				),
				$raw
			);
			$mod['legacy'] = array_merge( array( 'name' => '', 'file' => '', 'constant' => '', 'class' => '' ), (array) $mod['legacy'] );
			$mod['id']     = sanitize_key( $mod['id'] );
			$mod['dir']    = dirname( $file ) . '/';
			if ( '' === $mod['id'] ) {
				continue;
			}
			$out[ $mod['id'] ] = $mod;
		}
		uasort(
			$out,
			function ( $a, $b ) {
				return (int) $a['order'] - (int) $b['order'];
			}
		);
		self::$registry = apply_filters( 'sbs_modules', $out );
		return self::$registry;
	}

	public static function get( $id ) {
		$all = self::registry();
		return isset( $all[ $id ] ) ? $all[ $id ] : null;
	}

	/* ------------------------------ enabled / state ------------------------------ */

	public static function is_enabled( $id ) {
		$saved = get_option( self::OPT_ENABLED, array() );
		if ( ! is_array( $saved ) || ! isset( $saved[ $id ] ) ) {
			return true; // Every module is on by default, including modules added later.
		}
		return (bool) $saved[ $id ];
	}

	public static function set_enabled( $id, $on ) {
		$saved = get_option( self::OPT_ENABLED, array() );
		if ( ! is_array( $saved ) ) {
			$saved = array();
		}
		$saved[ $id ] = $on ? 1 : 0;
		update_option( self::OPT_ENABLED, $saved, false );
		update_option( self::OPT_FLUSH, 1, false );
	}

	/** loaded | standby | disabled | broken | missing | '' (not decided yet) */
	public static function state( $id ) {
		return isset( self::$state[ $id ] ) ? self::$state[ $id ] : '';
	}

	public static function error( $id ) {
		return isset( self::$errors[ $id ] ) ? self::$errors[ $id ] : '';
	}

	public static function version( $mod ) {
		return (string) $mod['version'];
	}

	/* ------------------------------ old stand-alone plugins ------------------------------ */

	/** Plugin path (folder/file.php) of the old plugin when it is still active, otherwise ''. */
	public static function legacy_active_file( $mod ) {
		$needle = (string) $mod['legacy']['file'];
		if ( '' === $needle ) {
			return '';
		}
		$active = (array) get_option( 'active_plugins', array() );
		if ( is_multisite() ) {
			$active = array_merge( $active, array_keys( (array) get_site_option( 'active_sitewide_plugins', array() ) ) );
		}
		foreach ( $active as $path ) {
			if ( basename( (string) $path ) === $needle ) {
				return (string) $path;
			}
		}
		return '';
	}

	/**
	 * True when the old plugin's code is already loaded in this request.
	 * Checked with the constant the old plugin defines, or (for old plugins without a constant, such as
	 * SB Courier Tracking) with its main class. Only called before the module itself is loaded.
	 */
	public static function legacy_loaded( $mod ) {
		$const = (string) $mod['legacy']['constant'];
		if ( '' !== $const && defined( $const ) ) {
			return true;
		}
		$class = (string) $mod['legacy']['class'];
		return '' !== $class && class_exists( $class, false );
	}

	/* ------------------------------ loading ------------------------------ */

	/**
	 * Loads every enabled module whose old plugin is not running. Safe to call twice.
	 *
	 * @param bool $force_ignore_legacy Not used by the plugin itself; kept for tests.
	 */
	public static function load( $force_ignore_legacy = false ) {
		foreach ( self::registry() as $id => $mod ) {
			if ( isset( self::$state[ $id ] ) ) {
				continue;
			}
			if ( ! self::is_enabled( $id ) ) {
				self::$state[ $id ] = 'disabled';
				continue;
			}
			if ( ! $force_ignore_legacy && self::legacy_loaded( $mod ) ) {
				self::$state[ $id ] = 'standby';
				continue;
			}
			$entry = $mod['dir'] . $mod['entry'];
			if ( ! is_readable( $entry ) ) {
				self::$state[ $id ] = 'missing';
				self::$errors[ $id ] = 'Module file not found: ' . $mod['entry'];
				continue;
			}
			try {
				require_once $entry;
				self::$state[ $id ] = 'loaded';
			} catch ( \Throwable $e ) {
				self::$state[ $id ]  = 'broken';
				self::$errors[ $id ] = $e->getMessage();
			}
		}
	}

	public static function init() {
		add_action( 'init', array( __CLASS__, 'maybe_flush' ), 99 );
	}

	/** Refreshes the permalink rules once after activation, a module being switched on/off, or an update. */
	public static function maybe_flush() {
		if ( get_option( self::OPT_FLUSH ) ) {
			delete_option( self::OPT_FLUSH );
			flush_rewrite_rules( false );
		}
	}

	/* ------------------------------ activation ------------------------------ */

	public static function activate() {
		self::load();
		if ( class_exists( 'WooCommerce' ) ) {
			foreach ( self::registry() as $id => $mod ) {
				if ( 'loaded' === self::state( $id ) ) {
					self::call( $mod['activate'] );
				}
			}
		}
		delete_option( SBS_Upgrade::OPT_SIGNATURE ); // Forces the first data check on the next admin page.
		update_option( self::OPT_FLUSH, 1, false );
		if ( ! wp_next_scheduled( SBS_Upgrade::CRON ) ) {
			wp_schedule_event( time() + 600, 'daily', SBS_Upgrade::CRON );
		}
	}

	public static function deactivate() {
		self::load();
		foreach ( self::registry() as $id => $mod ) {
			if ( 'loaded' === self::state( $id ) ) {
				self::call( $mod['deactivate'] );
			}
		}
		wp_clear_scheduled_hook( SBS_Upgrade::CRON );
		flush_rewrite_rules();
	}

	/** Calls a manifest callable ("function_name" or "Class::method") when it exists. */
	public static function call( $callable ) {
		$callable = (string) $callable;
		if ( '' === $callable || ! is_callable( $callable ) ) {
			return null;
		}
		try {
			return call_user_func( $callable );
		} catch ( \Throwable $e ) {
			return null;
		}
	}
}
