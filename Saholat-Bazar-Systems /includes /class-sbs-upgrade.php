<?php
defined( 'ABSPATH' ) || exit;

/**
 * Re-checks the data every time something changes:
 *  - this plugin is updated (new SBS_VERSION),
 *  - a module is added, removed, updated, switched on/off, or its old stand-alone plugin is switched off,
 *  - once a day (WP-Cron), as a safety net.
 *
 * The automatic check only ever ADDS missing rows (never overwrites) and repairs missing tables, so it is safe
 * to run without asking. The result is kept in the Data Merge log and shown in an admin notice.
 */
class SBS_Upgrade {

	const OPT_SIGNATURE = 'sbs_signature';
	const OPT_VERSION   = 'sbs_installed_version';
	const CRON          = 'sbs_daily_check';
	const LOCK          = 'sbs_check_lock';

	public static function init() {
		add_action( 'admin_init', array( __CLASS__, 'maybe_check_admin' ) );
		add_action( self::CRON, array( __CLASS__, 'cron' ) );
		add_action( 'init', array( __CLASS__, 'ensure_cron' ), 30 );
	}

	/** Fingerprint of everything that should trigger a new check. */
	public static function signature() {
		$parts = array( SBS_VERSION, SBS_Merge::source_prefix() );
		foreach ( SBS_Modules::registry() as $id => $mod ) {
			$parts[] = $id . ':' . SBS_Modules::version( $mod ) . ':' . SBS_Modules::state( $id );
		}
		return md5( implode( '|', $parts ) );
	}

	/** True when the plugin or its modules changed since the last check. */
	public static function changed() {
		return get_option( self::OPT_SIGNATURE ) !== self::signature();
	}

	public static function maybe_check_admin() {
		if ( ! current_user_can( 'manage_options' ) || wp_doing_ajax() ) {
			return;
		}
		if ( self::changed() ) {
			self::check( 'update' );
		}
	}

	public static function cron() {
		self::check( 'daily' );
	}

	public static function ensure_cron() {
		if ( ! wp_next_scheduled( self::CRON ) ) {
			wp_schedule_event( time() + 900, 'daily', self::CRON );
		}
	}

	/**
	 * Runs the safe data check and remembers that this version/module set was checked.
	 *
	 * @param string $trigger update | daily
	 * @return array|null Report, or null when another check is already running.
	 */
	public static function check( $trigger = 'update' ) {
		if ( get_transient( self::LOCK ) ) {
			return null;
		}
		set_transient( self::LOCK, 1, 5 * MINUTE_IN_SECONDS );

		$previous = get_option( self::OPT_VERSION, '' );
		$report   = SBS_Merge::run( 'add_missing', '', $trigger );

		self::mark_checked();
		if ( 'update' === $trigger ) {
			update_option( SBS_Modules::OPT_FLUSH, 1, false );
			if ( '' !== $previous && $previous !== SBS_VERSION ) {
				set_transient( 'sbs_notice_updated', $previous, DAY_IN_SECONDS );
			}
		}
		delete_transient( self::LOCK );
		return $report;
	}

	/** Remembers that the current plugin version and module set have been checked. */
	public static function mark_checked() {
		update_option( self::OPT_SIGNATURE, self::signature(), false );
		update_option( self::OPT_VERSION, SBS_VERSION, false );
	}
}
