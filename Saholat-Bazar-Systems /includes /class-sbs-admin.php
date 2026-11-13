<?php
defined( 'ABSPATH' ) || exit;

/**
 * Admin screens: "SB Systems" -> Overview (modules, switching over from the old plugins) and Data Merge.
 */
class SBS_Admin {

	const CAP = 'manage_options';

	public static function init() {
		if ( ! is_admin() ) {
			return;
		}
		add_action( 'admin_menu', array( __CLASS__, 'menu' ) );
		add_action( 'admin_menu', array( __CLASS__, 'build_menu' ), 999 );
		add_action( 'in_admin_header', array( __CLASS__, 'module_nav' ) );
		add_action( 'admin_notices', array( __CLASS__, 'notices' ) );
		add_action( 'admin_post_sbs_module_toggle', array( __CLASS__, 'handle_toggle' ) );
		add_action( 'admin_post_sbs_switch', array( __CLASS__, 'handle_switch' ) );
		add_action( 'admin_post_sbs_run_merge', array( __CLASS__, 'handle_run_merge' ) );
		add_action( 'admin_post_sbs_save_source', array( __CLASS__, 'handle_save_source' ) );
		add_filter( 'plugin_action_links_' . SBS_BASENAME, array( __CLASS__, 'action_links' ) );
	}

	public static function menu() {
		add_menu_page( 'Saholat Bazar Systems', 'SB Systems', self::CAP, 'sbs', array( __CLASS__, 'page_hub' ), 'dashicons-networking', 55 );
		add_submenu_page( 'sbs', 'Dashboards', 'Dashboards', self::CAP, 'sbs', array( __CLASS__, 'page_hub' ) );
		add_submenu_page( 'sbs', 'Modules', 'Modules', self::CAP, 'sbs-modules', array( __CLASS__, 'page_modules' ) );
		add_submenu_page( 'sbs', 'Data Merge', 'Data Merge', self::CAP, 'sbs-merge', array( __CLASS__, 'page_merge' ) );
	}

	public static function action_links( $links ) {
		array_unshift( $links, '<a href="' . esc_url( admin_url( 'admin.php?page=sbs-merge' ) ) . '">Data Merge</a>' );
		array_unshift( $links, '<a href="' . esc_url( admin_url( 'admin.php?page=sbs-modules' ) ) . '">Modules</a>' );
		return $links;
	}

	/* ------------------------------ helpers ------------------------------ */

	private static function flash( $text, $type = 'success' ) {
		set_transient( 'sbs_flash_' . get_current_user_id(), array( 'text' => $text, 'type' => $type ), 120 );
	}

	private static function show_flash() {
		$key = 'sbs_flash_' . get_current_user_id();
		$f   = get_transient( $key );
		if ( is_array( $f ) && ! empty( $f['text'] ) ) {
			delete_transient( $key );
			$type = in_array( $f['type'], array( 'success', 'error', 'warning', 'info' ), true ) ? $f['type'] : 'info';
			echo '<div class="notice notice-' . esc_attr( $type ) . ' is-dismissible"><p>' . esc_html( $f['text'] ) . '</p></div>';
		}
	}

	private static function guard( $action ) {
		if ( ! current_user_can( self::CAP ) ) {
			wp_die( 'You are not allowed to do this.', 403 );
		}
		check_admin_referer( $action );
	}

	private static function back( $page ) {
		wp_safe_redirect( add_query_arg( 'page', $page, admin_url( 'admin.php' ) ) );
		exit;
	}

	private static function form_open( $action, $extra = '' ) {
		echo '<form method="post" action="' . esc_url( admin_url( 'admin-post.php' ) ) . '" style="display:inline-block;margin:0 8px 6px 0"' . $extra . '>'; // phpcs:ignore WordPress.Security.EscapeOutput
		echo '<input type="hidden" name="action" value="' . esc_attr( $action ) . '">';
		wp_nonce_field( $action );
	}

	private static function fmt_time( $ts ) {
		return $ts ? wp_date( 'Y-m-d H:i', (int) $ts ) : '-';
	}

	private static function state_label( $state ) {
		$map = array(
			'loaded'   => array( 'Running', '#1a7f37' ),
			'standby'  => array( 'Waiting: old plugin still active', '#b26a00' ),
			'disabled' => array( 'Switched off', '#6b7280' ),
			'broken'   => array( 'Failed to load', '#b32d2e' ),
			'missing'  => array( 'Files missing', '#b32d2e' ),
		);
		$m = isset( $map[ $state ] ) ? $map[ $state ] : array( 'Unknown', '#6b7280' );
		return '<strong style="color:' . esc_attr( $m[1] ) . '">' . esc_html( $m[0] ) . '</strong>';
	}

	/* ------------------------------ notices ------------------------------ */

	public static function notices() {
		if ( ! current_user_can( self::CAP ) ) {
			return;
		}
		$standby = array();
		foreach ( SBS_Modules::registry() as $id => $mod ) {
			$st = SBS_Modules::state( $id );
			if ( 'standby' === $st ) {
				$standby[] = $mod['legacy']['name'] ? $mod['legacy']['name'] : $mod['name'];
			}
			if ( 'broken' === $st || 'missing' === $st ) {
				echo '<div class="notice notice-error"><p><strong>Saholat Bazar Systems:</strong> the ' . esc_html( $mod['name'] ) . ' module could not start. ' . esc_html( SBS_Modules::error( $id ) ) . '</p></div>';
			}
		}
		if ( $standby ) {
			echo '<div class="notice notice-warning"><p><strong>Saholat Bazar Systems is waiting.</strong> These old plugins are still active: ' . esc_html( implode( ', ', $standby ) ) . '. Their modules stay off so nothing is charged or credited twice. <a href="' . esc_url( admin_url( 'admin.php?page=sbs-modules' ) ) . '">Open Modules</a> to merge the data and switch them off in one step.</p></div>';
		}
		$upd = get_transient( 'sbs_notice_updated' );
		if ( $upd ) {
			delete_transient( 'sbs_notice_updated' );
			echo '<div class="notice notice-info is-dismissible"><p><strong>Saholat Bazar Systems</strong> was updated from ' . esc_html( (string) $upd ) . ' to ' . esc_html( SBS_VERSION ) . '. All modules and their data were re-checked. <a href="' . esc_url( admin_url( 'admin.php?page=sbs-merge' ) ) . '">See the result</a>.</p></div>';
		}
		$last = SBS_Merge::last_check();
		if ( ! empty( $last['errors'] ) && ( ! isset( $_GET['page'] ) || 'sbs-merge' !== $_GET['page'] ) ) { // phpcs:ignore WordPress.Security.NonceVerification.Recommended
			echo '<div class="notice notice-error"><p><strong>Saholat Bazar Systems:</strong> the last data check found ' . (int) $last['errors'] . ' problem(s). <a href="' . esc_url( admin_url( 'admin.php?page=sbs-merge' ) ) . '">Open Data Merge</a>.</p></div>';
		}
	}

	/* ------------------------------ handlers ------------------------------ */

	public static function handle_toggle() {
		self::guard( 'sbs_module_toggle' );
		$id  = isset( $_POST['module'] ) ? sanitize_key( wp_unslash( $_POST['module'] ) ) : '';
		$on  = ! empty( $_POST['on'] );
		$mod = SBS_Modules::get( $id );
		if ( ! $mod ) {
			self::flash( 'Unknown module.', 'error' );
			self::back( 'sbs-modules' );
		}
		SBS_Modules::set_enabled( $id, $on );
		self::flash( $mod['name'] . ' will be ' . ( $on ? 'switched on' : 'switched off' ) . ' from the next page load.' );
		self::back( 'sbs-modules' );
	}

	/** Merge the data of a module (or all), then deactivate its old stand-alone plugin. */
	public static function handle_switch() {
		self::guard( 'sbs_switch' );
		if ( ! function_exists( 'deactivate_plugins' ) ) {
			require_once ABSPATH . 'wp-admin/includes/plugin.php';
		}
		$target = isset( $_POST['module'] ) ? sanitize_key( wp_unslash( $_POST['module'] ) ) : 'all';
		$done   = array();
		foreach ( SBS_Modules::registry() as $id => $mod ) {
			if ( 'all' !== $target && $target !== $id ) {
				continue;
			}
			$file = SBS_Modules::legacy_active_file( $mod );
			if ( '' === $file ) {
				continue;
			}
			// 1. Safe data check first: tables are shared, settings are copied when a different source is set.
			SBS_Merge::run( 'add_missing', $id, 'switch' );
			// 2. Switch the old plugin off (it keeps its files; deleting them is up to you).
			deactivate_plugins( $file );
			$done[] = $mod['legacy']['name'] ? $mod['legacy']['name'] : $file;
		}
		update_option( SBS_Modules::OPT_FLUSH, 1, false );
		if ( $done ) {
			self::flash( 'Data merged and switched off: ' . implode( ', ', $done ) . '. The matching modules start on the next page load. You can delete the old plugins from the Plugins page once you have checked the site.' );
		} else {
			self::flash( 'No old plugin was active, nothing to switch.', 'info' );
		}
		self::back( 'sbs-modules' );
	}

	public static function handle_run_merge() {
		self::guard( 'sbs_run_merge' );
		$mode = ( isset( $_POST['mode'] ) && 'overwrite' === $_POST['mode'] ) ? 'overwrite' : 'add_missing';
		$only = isset( $_POST['module'] ) ? sanitize_key( wp_unslash( $_POST['module'] ) ) : '';
		if ( 'overwrite' === $mode && empty( $_POST['confirm'] ) ) {
			self::flash( 'Nothing was changed. Tick the box to confirm that existing rows may be replaced.', 'warning' );
			self::back( 'sbs-merge' );
		}
		$r = SBS_Merge::run( $mode, $only, 'manual' );
		SBS_Upgrade::mark_checked(); // This module set has now been checked.
		$msg = 'Data check finished: ' . (int) $r['copied'] . ' rows/settings copied, ' . (int) $r['errors'] . ' problem(s).';
		self::flash( $msg, $r['errors'] ? 'warning' : 'success' );
		self::back( 'sbs-merge' );
	}

	public static function handle_save_source() {
		self::guard( 'sbs_save_source' );
		$prefix = isset( $_POST['prefix'] ) ? preg_replace( '/[^A-Za-z0-9_]/', '', (string) wp_unslash( $_POST['prefix'] ) ) : '';
		SBS_Merge::set_source_prefix( $prefix );
		self::flash( SBS_Merge::in_place() ? 'Data source: this site\'s own tables (in place).' : 'Data source set to prefix ' . SBS_Merge::source_prefix() . '. Run the check to copy missing rows.' );
		self::back( 'sbs-merge' );
	}


	/* ------------------------------ one menu: all modules, sub-navigation inside ------------------------------ */

	/** @var array module id => list of array( label, page, cap ) shown as the module's sub-navigation */
	private static $groups = array();

	/**
	 * "SB Systems" lists only the modules (Vendors, Profit & Loss, Dropshipping, Checkout). All the other screens of a
	 * module appear as a navigation bar at the top of the module's own screens. The old separate top-level menus are
	 * hidden for administrators; every screen is still the original one.
	 */
	public static function build_menu() {
		global $submenu;
		if ( ! current_user_can( self::CAP ) || ! isset( $submenu['sbs'] ) ) {
			return;
		}
		$hub  = array();
		$tail = array();
		foreach ( $submenu['sbs'] as $item ) {
			if ( 'sbs' === $item[2] ) {
				$hub[] = $item;
			} else {
				$tail[] = $item;
			}
		}
		$mods = self::hub_order( SBS_Modules::registry() );
		$mid  = array();
		foreach ( $mods as $id => $mod ) {
			if ( 'loaded' !== SBS_Modules::state( $id ) ) {
				continue;
			}
			$rows = array();
			$par  = (string) $mod['menu_parent'];
			if ( '' !== $par && ! empty( $submenu[ $par ] ) ) {
				foreach ( $submenu[ $par ] as $it ) {
					$rows[] = array( $it[0], $it[1], $it[2] );
				}
				remove_menu_page( $par );
			}
			foreach ( (array) $mod['menu_pages'] as $mp ) {
				if ( ! empty( $mp['page'] ) && ! empty( $mp['label'] ) ) {
					$rows[] = array( $mp['label'], ! empty( $mp['cap'] ) ? $mp['cap'] : 'manage_woocommerce', $mp['page'] );
				}
			}
			if ( ! $rows ) {
				continue;
			}
			self::$groups[ $id ] = $rows;
			$title = ! empty( $mod['hub']['title'] ) ? $mod['hub']['title'] : $mod['name'];
			$page  = ! empty( $mod['hub']['page'] ) ? $mod['hub']['page'] : $rows[0][2];
			$mid[] = array( $title, self::CAP, 'admin.php?page=' . $page, $title );
		}
		$submenu['sbs'] = array_merge( $hub, $mid, $tail ); // phpcs:ignore WordPress.WP.GlobalVariablesOverride
	}

	private static function hub_order( array $mods ) {
		uasort(
			$mods,
			function ( $a, $b ) {
				$x = isset( $a['hub']['order'] ) ? (int) $a['hub']['order'] : 99;
				$y = isset( $b['hub']['order'] ) ? (int) $b['hub']['order'] : 99;
				return $x - $y;
			}
		);
		return $mods;
	}

	/** Navigation bar above the screens of a module (Vendors, Settlements, Returns, ...). */
	public static function module_nav() {
		if ( empty( $_GET['page'] ) || ! self::$groups ) { // phpcs:ignore WordPress.Security.NonceVerification.Recommended
			return;
		}
		$current = sanitize_text_field( wp_unslash( $_GET['page'] ) ); // phpcs:ignore WordPress.Security.NonceVerification.Recommended
		foreach ( self::$groups as $id => $rows ) {
			$found = false;
			foreach ( $rows as $r ) {
				if ( $r[2] === $current ) {
					$found = true;
				}
			}
			if ( ! $found || count( $rows ) < 2 ) {
				continue;
			}
			$mod   = SBS_Modules::get( $id );
			$title = ( $mod && ! empty( $mod['hub']['title'] ) ) ? $mod['hub']['title'] : $id;
			echo '<div class="sbs-nav" style="margin:12px 20px 0 2px;padding:8px 12px;background:#fff;border:1px solid #c3c4c7;border-left:4px solid #2271b1;display:flex;flex-wrap:wrap;gap:4px 6px;align-items:center">';
			echo '<strong style="margin-right:10px">' . esc_html( $title ) . '</strong>';
			foreach ( $rows as $r ) {
				if ( ! current_user_can( $r[1] ) ) {
					continue;
				}
				$on = ( $r[2] === $current );
				echo '<a href="' . esc_url( admin_url( 'admin.php?page=' . rawurlencode( $r[2] ) ) ) . '" class="button' . ( $on ? ' button-primary' : '' ) . '">' . wp_kses_post( $r[0] ) . '</a>';
			}
			echo '<a href="' . esc_url( admin_url( 'admin.php?page=sbs' ) ) . '" style="margin-left:auto">&larr; All dashboards</a></div>';
			return;
		}
	}

	/* ------------------------------ page: dashboards hub ------------------------------ */

	public static function page_hub() {
		if ( ! current_user_can( self::CAP ) ) {
			return;
		}
		$mods = self::hub_order( SBS_Modules::registry() );
		echo '<div class="wrap"><h1>Saholat Bazar Systems</h1>';
		self::show_flash();
		echo '<p>All dashboards in one place. Each opens the same screen you used before.</p>';
		echo '<div style="display:grid;grid-template-columns:repeat(auto-fill,minmax(280px,1fr));gap:16px;max-width:1200px;margin-top:16px">';
		foreach ( $mods as $id => $mod ) {
			$state = SBS_Modules::state( $id );
			$title = ! empty( $mod['hub']['title'] ) ? $mod['hub']['title'] : $mod['name'];
			$text  = ! empty( $mod['hub']['text'] ) ? $mod['hub']['text'] : $mod['description'];
			echo '<div style="background:#fff;border:1px solid #c3c4c7;border-radius:6px;padding:18px;display:flex;flex-direction:column;gap:10px">';
			echo '<h2 style="margin:0;font-size:18px">' . esc_html( $title ) . '</h2>';
			echo '<p style="margin:0;color:#50575e;flex:1">' . esc_html( $text ) . '</p>';
			echo '<div>' . self::state_label( $state ) . '</div>'; // phpcs:ignore WordPress.Security.EscapeOutput
			if ( 'loaded' === $state && ! empty( $mod['hub']['page'] ) ) {
				echo '<div><a class="button button-primary" href="' . esc_url( admin_url( 'admin.php?page=' . rawurlencode( $mod['hub']['page'] ) ) ) . '">Open ' . esc_html( $title ) . '</a></div>';
				$links = array();
				foreach ( (array) $mod['admin_links'] as $l ) {
					if ( ! empty( $l['page'] ) && ! empty( $l['label'] ) && $l['page'] !== $mod['hub']['page'] ) {
						$links[] = '<a href="' . esc_url( admin_url( 'admin.php?page=' . rawurlencode( $l['page'] ) ) ) . '">' . esc_html( $l['label'] ) . '</a>';
					}
				}
				if ( $links ) {
					echo '<div>' . implode( ' &middot; ', $links ) . '</div>'; // phpcs:ignore WordPress.Security.EscapeOutput
				}
			} else {
				echo '<div><a class="button" href="' . esc_url( admin_url( 'admin.php?page=sbs-modules' ) ) . '">Open Modules</a></div>';
			}
			echo '</div>';
		}
		echo '</div></div>';
	}

	/* ------------------------------ page: overview ------------------------------ */

	public static function page_modules() {
		if ( ! current_user_can( self::CAP ) ) {
			return;
		}
		$standby = 0;
		echo '<div class="wrap"><h1>Saholat Bazar Systems <small style="font-weight:400;color:#646970">v' . esc_html( SBS_VERSION ) . '</small></h1>';
		self::show_flash();
		echo '<p>One plugin for the whole platform. Each part below is a module. The old separate plugins can be switched off once their module is running here.</p>';

		echo '<table class="widefat striped" style="max-width:1200px"><thead><tr><th>Module</th><th>Version</th><th>Status</th><th>Old plugin</th><th>Actions</th></tr></thead><tbody>';
		foreach ( SBS_Modules::registry() as $id => $mod ) {
			$state  = SBS_Modules::state( $id );
			$legacy = SBS_Modules::legacy_active_file( $mod );
			if ( 'standby' === $state ) {
				$standby++;
			}
			echo '<tr><td><strong>' . esc_html( $mod['name'] ) . '</strong><br><span class="description">' . esc_html( $mod['description'] ) . '</span>';
			if ( 'loaded' === $state && $mod['admin_links'] ) {
				$links = array();
				foreach ( (array) $mod['admin_links'] as $l ) {
					if ( ! empty( $l['page'] ) && ! empty( $l['label'] ) ) {
						$links[] = '<a href="' . esc_url( admin_url( 'admin.php?page=' . rawurlencode( $l['page'] ) ) ) . '">' . esc_html( $l['label'] ) . '</a>';
					}
				}
				if ( $links ) {
					echo '<br>' . implode( ' &middot; ', $links ); // phpcs:ignore WordPress.Security.EscapeOutput
				}
			}
			echo '</td><td>' . esc_html( SBS_Modules::version( $mod ) ) . '</td><td>' . self::state_label( $state ); // phpcs:ignore WordPress.Security.EscapeOutput
			if ( SBS_Modules::error( $id ) ) {
				echo '<br><span class="description">' . esc_html( SBS_Modules::error( $id ) ) . '</span>';
			}
			echo '</td><td>';
			if ( '' !== $legacy ) {
				echo esc_html( $mod['legacy']['name'] ) . '<br><span class="description">active (' . esc_html( $legacy ) . ')</span>';
			} else {
				echo '<span class="description">not active</span>';
			}
			echo '</td><td>';
			if ( 'standby' === $state ) {
				self::form_open( 'sbs_switch' );
				echo '<input type="hidden" name="module" value="' . esc_attr( $id ) . '">';
				echo '<button class="button button-primary" type="submit">Merge data &amp; switch off old plugin</button></form>';
			}
			self::form_open( 'sbs_module_toggle' );
			echo '<input type="hidden" name="module" value="' . esc_attr( $id ) . '">';
			if ( 'disabled' === $state ) {
				echo '<input type="hidden" name="on" value="1"><button class="button" type="submit">Switch on</button>';
			} else {
				echo '<button class="button" type="submit" onclick="return confirm(\'Switch this module off? Its screens and automatic jobs stop. Data is kept.\');">Switch off</button>';
			}
			echo '</form></td></tr>';
		}
		echo '</tbody></table>';

		if ( $standby ) {
			echo '<p style="margin-top:14px">';
			self::form_open( 'sbs_switch' );
			echo '<input type="hidden" name="module" value="all"><button class="button button-primary button-large" type="submit">Merge all data &amp; switch off all old plugins</button></form></p>';
			echo '<p class="description">This runs the data check first (it only adds what is missing), then deactivates the old plugins. Files are not deleted.</p>';
		}

		echo '<h2>Requirements</h2><ul style="list-style:disc;margin-left:20px">';
		echo '<li>WooCommerce: ' . ( class_exists( 'WooCommerce' ) ? '<strong style="color:#1a7f37">active</strong>' : '<strong style="color:#b32d2e">not active</strong>' ) . '</li>'; // phpcs:ignore WordPress.Security.EscapeOutput
		echo '<li>Wallet (module of this plugin): ' . ( class_exists( 'SBW_Wallet' ) ? '<strong style="color:#1a7f37">running</strong>' : '<strong style="color:#b32d2e">not running</strong> &ndash; MultiVendor and Reseller Dropship need it' ) . '</li>'; // phpcs:ignore WordPress.Security.EscapeOutput
		echo '</ul>';

		$last = SBS_Merge::last_check();
		echo '<p>Last data check: <strong>' . esc_html( self::fmt_time( isset( $last['time'] ) ? $last['time'] : 0 ) ) . '</strong>';
		if ( $last ) {
			echo ' (' . esc_html( (string) $last['trigger'] ) . ', ' . (int) $last['copied'] . ' copied, ' . (int) $last['errors'] . ' problem(s))';
		}
		echo ' &middot; <a href="' . esc_url( admin_url( 'admin.php?page=sbs-merge' ) ) . '">Open Data Merge</a></p>';
		echo '</div>';
	}

	/* ------------------------------ page: data merge ------------------------------ */

	public static function page_merge() {
		if ( ! current_user_can( self::CAP ) ) {
			return;
		}
		$scan = SBS_Merge::scan();
		echo '<div class="wrap"><h1>Data Merge</h1>';
		self::show_flash();
		echo '<p>Brings the data of the old plugins into Saholat Bazar Systems and checks it again after every update or new module. The check <strong>only adds what is missing</strong> and never changes existing rows.</p>';

		echo '<div style="background:#fff;border:1px solid #c3c4c7;padding:12px 16px;max-width:1200px;margin-bottom:14px">';
		if ( $scan['in_place'] ) {
			echo '<p style="margin:0"><strong>Data source: this site\'s own tables (in place).</strong> The modules use the same tables and settings as the old plugins, so all old data is already available. The check verifies every table, repairs missing ones and counts the rows.</p>';
		} else {
			echo '<p style="margin:0"><strong>Data source: tables with prefix <code>' . esc_html( $scan['source_prefix'] ) . '</code>.</strong> Rows that are missing here (see "Not yet copied") are copied when you run the check.</p>';
		}
		echo '<p style="margin:10px 0 0">';
		self::form_open( 'sbs_run_merge' );
		echo '<input type="hidden" name="mode" value="add_missing"><button class="button button-primary button-large" type="submit">Check &amp; merge now</button></form>';
		echo '<span class="description">' . (int) $scan['pending'] . ' item(s) waiting to be copied &middot; ' . (int) $scan['problems'] . ' missing table(s)</span></p>';
		echo '</div>';

		foreach ( $scan['modules'] as $id => $m ) {
			echo '<h2 style="margin-bottom:6px">' . esc_html( $m['name'] ) . ' &nbsp;<small>' . self::state_label( $m['state'] ) . '</small></h2>'; // phpcs:ignore WordPress.Security.EscapeOutput
			echo '<table class="widefat striped" style="max-width:1200px"><thead><tr><th>Data</th><th>Source rows</th><th>Rows now</th><th>Not yet copied</th><th>Status</th></tr></thead><tbody>';
			foreach ( $m['tables'] as $t ) {
				if ( ! $t['dest_exists'] ) {
					$status = 'Table missing' . ( 'loaded' === $m['state'] ? ' (created by the next check)' : '' );
				} elseif ( $t['src'] === $t['dest'] ) {
					$status = 'In place';
				} elseif ( ! $t['src_exists'] ) {
					$status = 'Source table not found';
				} else {
					$status = $t['missing'] ? 'Ready to copy' : 'Up to date';
				}
				echo '<tr><td><code>' . esc_html( $t['dest'] ) . '</code></td><td>' . (int) $t['src_rows'] . '</td><td>' . (int) $t['dest_rows'] . '</td><td>' . (int) $t['missing'] . '</td><td>' . esc_html( $status ) . '</td></tr>';
			}
			if ( ! empty( $m['options']['source'] ) || ! empty( $m['options']['current'] ) ) {
				echo '<tr><td>Settings (options)</td><td>' . (int) $m['options']['source'] . '</td><td>' . (int) $m['options']['current'] . '</td><td>' . (int) $m['options']['missing'] . '</td><td>' . esc_html( $scan['in_place'] ? 'In place' : ( $m['options']['missing'] ? 'Ready to copy' : 'Up to date' ) ) . '</td></tr>';
			}
			if ( $m['meta']['user'] || $m['meta']['post'] ) {
				echo '<tr><td>Order / product / user meta</td><td colspan="3">' . (int) $m['meta']['post'] . ' order/product rows, ' . (int) $m['meta']['user'] . ' user rows</td><td>Stays with its orders and users</td></tr>';
			}
			if ( ! $m['tables'] && empty( $m['options']['current'] ) && ! $m['meta']['user'] && ! $m['meta']['post'] ) {
				echo '<tr><td colspan="5"><span class="description">No data of its own yet.</span></td></tr>';
			}
			echo '</tbody></table>';
		}

		echo '<h2>Data source</h2>';
		echo '<p class="description" style="max-width:900px">Leave empty when the old plugins ran on this site (the normal case). If you restored the old tables under another database prefix (for example <code>old_</code>), enter it here and run the check: missing rows and settings are copied into the current tables. Existing rows are not touched.</p>';
		self::form_open( 'sbs_save_source' );
		echo '<input type="text" name="prefix" value="' . esc_attr( $scan['in_place'] ? '' : $scan['source_prefix'] ) . '" placeholder="' . esc_attr( $GLOBALS['wpdb']->prefix ) . '" class="regular-text"> <button class="button" type="submit">Save source</button></form>';

		echo '<h2>Replace existing rows (advanced)</h2>';
		echo '<p class="description" style="max-width:900px">Only for a different data source. Rows with the same ID are overwritten by the source. A backup copy of every table is made first (table name ending in <code>_bak</code> and the time).</p>';
		self::form_open( 'sbs_run_merge', ' onsubmit="return confirm(\'Replace existing rows from the data source? A backup copy of each table is made first.\');"' );
		echo '<input type="hidden" name="mode" value="overwrite"><label><input type="checkbox" name="confirm" value="1"> I understand that existing rows will be replaced</label> &nbsp; <button class="button" type="submit">Replace from source</button></form>';

		echo '<h2>Check history</h2>';
		$log = SBS_Merge::get_log();
		if ( ! $log ) {
			echo '<p class="description">No check has run yet. It runs by itself after activation, after every update or new module, and once a day.</p>';
		}
		foreach ( $log as $entry ) {
			$what = array( 'manual' => 'Manual', 'update' => 'After update / new module', 'daily' => 'Daily', 'switch' => 'Switching off an old plugin' );
			$lab  = isset( $what[ $entry['trigger'] ] ) ? $what[ $entry['trigger'] ] : $entry['trigger'];
			echo '<details style="background:#fff;border:1px solid #c3c4c7;padding:8px 12px;margin-bottom:6px;max-width:1200px"><summary><strong>' . esc_html( self::fmt_time( $entry['time'] ) ) . '</strong> &ndash; ' . esc_html( $lab ) . ', ' . ( 'overwrite' === $entry['mode'] ? 'replace' : 'add missing' ) . ': ' . (int) $entry['copied'] . ' copied, ' . (int) $entry['errors'] . ' problem(s)</summary>';
			foreach ( (array) $entry['modules'] as $mm ) {
				echo '<p style="margin:8px 0 2px"><strong>' . esc_html( $mm['name'] ) . '</strong></p><ul style="list-style:disc;margin:0 0 0 20px">';
				foreach ( (array) $mm['lines'] as $line ) {
					echo '<li>' . esc_html( $line ) . '</li>';
				}
				echo '</ul>';
			}
			echo '</details>';
		}
		echo '</div>';
	}
}
