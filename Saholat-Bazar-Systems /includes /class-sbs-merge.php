<?php
defined( 'ABSPATH' ) || exit;

/**
 * Data Merge engine: finds the data of the old plugins, brings it into the tables and options this plugin uses,
 * and repeats the check whenever the plugin is updated or a module is added.
 *
 * How the data is stored (important):
 *  - The modules use the SAME table names and option names as the old plugins. On a normal site that means all
 *    old data is already "in place": nothing has to be copied and nothing is duplicated. The check then only
 *    verifies that every table exists, upgrades its structure when needed and counts the rows.
 *  - If the old data sits under a DIFFERENT database prefix (for example a restored copy of the old tables), set
 *    that prefix as the data source. Rows that are missing here are then copied over. "Add missing" never changes
 *    a row that already exists; "Replace" overwrites them after making a backup copy of each table.
 *  - Order, product and user meta (for example _sbmv_*, sbrd_customers) belong to the orders, products and users
 *    themselves. They are not copied; the check only counts them.
 */
class SBS_Merge {

	const OPT_SOURCE = 'sbs_source_prefix';
	const OPT_LOG    = 'sbs_merge_log';
	const OPT_LAST   = 'sbs_last_check';

	/** Options that must not be copied between sites (they describe the state of the plugin on THIS site). */
	private static $skip_option_like = array( '_db_version', '_db_ver', '_flush_rewrite', '_rules_version', '_pages_ok', '_settings_version', '_cache_v' );

	/* ------------------------------ source ------------------------------ */

	public static function source_prefix() {
		global $wpdb;
		$p = preg_replace( '/[^A-Za-z0-9_]/', '', (string) get_option( self::OPT_SOURCE, '' ) );
		return '' === $p ? $wpdb->prefix : $p;
	}

	public static function in_place() {
		global $wpdb;
		return self::source_prefix() === $wpdb->prefix;
	}

	public static function set_source_prefix( $prefix ) {
		global $wpdb;
		$p = preg_replace( '/[^A-Za-z0-9_]/', '', (string) $prefix );
		if ( '' === $p || $p === $wpdb->prefix ) {
			delete_option( self::OPT_SOURCE );
		} else {
			update_option( self::OPT_SOURCE, $p, false );
		}
	}

	/* ------------------------------ low-level helpers ------------------------------ */

	/** Back-quoted table name, or '' when the name has characters other than letters, digits and underscore. */
	private static function q( $name ) {
		return preg_match( '/^[A-Za-z0-9_]+$/', (string) $name ) ? '`' . $name . '`' : '';
	}

	public static function table_exists( $name ) {
		global $wpdb;
		if ( '' === self::q( $name ) ) {
			return false;
		}
		$found = $wpdb->get_var( $wpdb->prepare( 'SHOW TABLES LIKE %s', $wpdb->esc_like( $name ) ) );
		return is_string( $found ) && strtolower( $found ) === strtolower( $name );
	}

	/** @return string[] column names */
	public static function columns( $name ) {
		global $wpdb;
		$q = self::q( $name );
		if ( '' === $q || ! self::table_exists( $name ) ) {
			return array();
		}
		$cols = $wpdb->get_col( "SHOW COLUMNS FROM {$q}", 0 ); // phpcs:ignore WordPress.DB.PreparedSQL.InterpolatedNotPrepared
		return is_array( $cols ) ? $cols : array();
	}

	public static function count_rows( $name ) {
		global $wpdb;
		$q = self::q( $name );
		if ( '' === $q || ! self::table_exists( $name ) ) {
			return 0;
		}
		return (int) $wpdb->get_var( "SELECT COUNT(*) FROM {$q}" ); // phpcs:ignore WordPress.DB.PreparedSQL.InterpolatedNotPrepared
	}

	/** Rows that exist in the source table but not yet in the destination table. */
	public static function missing_rows( $src, $dest ) {
		global $wpdb;
		if ( $src === $dest || ! self::table_exists( $src ) ) {
			return 0;
		}
		if ( ! self::table_exists( $dest ) ) {
			return self::count_rows( $src );
		}
		$s = self::q( $src );
		$d = self::q( $dest );
		if ( in_array( 'id', self::columns( $src ), true ) && in_array( 'id', self::columns( $dest ), true ) ) {
			return (int) $wpdb->get_var( "SELECT COUNT(*) FROM {$s} s LEFT JOIN {$d} d ON s.id = d.id WHERE d.id IS NULL" ); // phpcs:ignore WordPress.DB.PreparedSQL.InterpolatedNotPrepared
		}
		return max( 0, self::count_rows( $src ) - self::count_rows( $dest ) );
	}

	/** @return string[] option names that start with one of the prefixes (volatile ones left out) */
	private static function option_names( $options_table, array $prefixes ) {
		global $wpdb;
		$q = self::q( $options_table );
		if ( '' === $q || ! self::table_exists( $options_table ) ) {
			return array();
		}
		$names = array();
		foreach ( $prefixes as $pre ) {
			$rows = $wpdb->get_col( $wpdb->prepare( "SELECT option_name FROM {$q} WHERE option_name LIKE %s", $wpdb->esc_like( $pre ) . '%' ) ); // phpcs:ignore WordPress.DB.PreparedSQL.InterpolatedNotPrepared
			foreach ( (array) $rows as $n ) {
				$skip = false;
				foreach ( self::$skip_option_like as $frag ) {
					if ( false !== strpos( $n, $frag ) ) {
						$skip = true;
						break;
					}
				}
				if ( ! $skip ) {
					$names[ $n ] = $n;
				}
			}
		}
		return array_values( $names );
	}

	/** Number of meta rows whose key starts with one of the prefixes. */
	private static function count_meta( $table, $key_column, array $prefixes ) {
		global $wpdb;
		$q = self::q( $table );
		if ( '' === $q || ! $prefixes || ! self::table_exists( $table ) ) {
			return 0;
		}
		$total = 0;
		foreach ( $prefixes as $pre ) {
			$total += (int) $wpdb->get_var( $wpdb->prepare( "SELECT COUNT(*) FROM {$q} WHERE {$key_column} LIKE %s", $wpdb->esc_like( $pre ) . '%' ) ); // phpcs:ignore WordPress.DB.PreparedSQL.InterpolatedNotPrepared
		}
		return $total;
	}

	/* ------------------------------ scan (read only) ------------------------------ */

	/**
	 * Read-only look at every module's data.
	 *
	 * @return array
	 */
	public static function scan() {
		global $wpdb;
		$src_prefix = self::source_prefix();
		$out        = array(
			'source_prefix' => $src_prefix,
			'in_place'      => self::in_place(),
			'modules'       => array(),
			'pending'       => 0,
			'problems'      => 0,
		);
		foreach ( SBS_Modules::registry() as $id => $mod ) {
			$row = array(
				'name'    => $mod['name'],
				'state'   => SBS_Modules::state( $id ),
				'tables'  => array(),
				'options' => array( 'source' => 0, 'current' => 0, 'missing' => 0 ),
				'meta'    => array( 'user' => 0, 'post' => 0 ),
			);
			foreach ( (array) $mod['tables'] as $suffix ) {
				$dest   = $wpdb->prefix . $suffix;
				$src    = $src_prefix . $suffix;
				$t      = array(
					'suffix'      => $suffix,
					'dest'        => $dest,
					'src'         => $src,
					'dest_exists' => self::table_exists( $dest ),
					'src_exists'  => ( $src === $dest ) ? self::table_exists( $dest ) : self::table_exists( $src ),
					'dest_rows'   => self::count_rows( $dest ),
					'src_rows'    => ( $src === $dest ) ? self::count_rows( $dest ) : self::count_rows( $src ),
					'missing'     => self::missing_rows( $src, $dest ),
				);
				if ( ! $t['dest_exists'] && 'loaded' === $row['state'] ) {
					$out['problems']++;
				}
				$out['pending'] += (int) $t['missing'];
				$row['tables'][] = $t;
			}

			$prefixes = (array) $mod['option_prefixes'];
			if ( $prefixes ) {
				$cur = self::option_names( $wpdb->options, $prefixes );
				$src = ( $src_prefix === $wpdb->prefix ) ? $cur : self::option_names( $src_prefix . 'options', $prefixes );
				$row['options'] = array(
					'source'  => count( $src ),
					'current' => count( $cur ),
					'missing' => count( array_diff( $src, $cur ) ),
				);
				$out['pending'] += $row['options']['missing'];
			}

			$row['meta']['user'] = self::count_meta( $wpdb->usermeta, 'meta_key', (array) $mod['usermeta_prefixes'] );
			$post_prefixes       = (array) $mod['postmeta_prefixes'];
			$row['meta']['post'] = self::count_meta( $wpdb->postmeta, 'meta_key', $post_prefixes ) + self::count_meta( $wpdb->prefix . 'wc_orders_meta', 'meta_key', $post_prefixes );

			$out['modules'][ $id ] = $row;
		}
		return $out;
	}

	/* ------------------------------ merge ------------------------------ */

	/**
	 * Checks every module and brings missing data in.
	 *
	 * @param string $mode    add_missing (default, never changes existing rows) or overwrite (replaces rows, backs up first).
	 * @param string $only    A module id to limit the run to, or '' for all modules.
	 * @param string $trigger manual | update | daily | switch
	 * @return array Report.
	 */
	public static function run( $mode = 'add_missing', $only = '', $trigger = 'manual' ) {
		global $wpdb;
		$mode   = ( 'overwrite' === $mode ) ? 'overwrite' : 'add_missing';
		$report = array(
			'time'     => time(),
			'trigger'  => (string) $trigger,
			'mode'     => $mode,
			'user'     => (int) get_current_user_id(),
			'source'   => self::source_prefix(),
			'in_place' => self::in_place(),
			'copied'   => 0,
			'errors'   => 0,
			'modules'  => array(),
		);

		foreach ( SBS_Modules::registry() as $id => $mod ) {
			if ( '' !== $only && $only !== $id ) {
				continue;
			}
			$res = array( 'name' => $mod['name'], 'lines' => array(), 'copied' => 0, 'errors' => 0 );

			// 1. Make sure this site's tables exist and have the current structure (module code does the dbDelta).
			if ( 'loaded' === SBS_Modules::state( $id ) && $mod['tables'] ) {
				$missing_dest = false;
				foreach ( (array) $mod['tables'] as $suffix ) {
					if ( ! self::table_exists( $wpdb->prefix . $suffix ) ) {
						$missing_dest = true;
					}
				}
				if ( $missing_dest ) {
					SBS_Modules::call( $mod['schema'] );
					$res['lines'][] = 'Tables were missing and were created.';
				}
			}

			// 2. Tables.
			foreach ( (array) $mod['tables'] as $suffix ) {
				$dest = $wpdb->prefix . $suffix;
				$src  = self::source_prefix() . $suffix;
				$line = self::merge_table( $src, $dest, $mode );
				$res['lines'][] = $line['text'];
				$res['copied'] += $line['copied'];
				$res['errors'] += $line['error'] ? 1 : 0;
			}

			// 3. Settings (options).
			if ( ! empty( $mod['option_prefixes'] ) ) {
				$line = self::merge_options( (array) $mod['option_prefixes'], $mode );
				$res['lines'][] = $line['text'];
				$res['copied'] += $line['copied'];
				$res['errors'] += $line['error'] ? 1 : 0;
			}

			// 4. Meta that stays on orders / products / users: counted only.
			$user_meta = self::count_meta( $wpdb->usermeta, 'meta_key', (array) $mod['usermeta_prefixes'] );
			$pp        = (array) $mod['postmeta_prefixes'];
			$post_meta = self::count_meta( $wpdb->postmeta, 'meta_key', $pp ) + self::count_meta( $wpdb->prefix . 'wc_orders_meta', 'meta_key', $pp );
			if ( $user_meta || $post_meta ) {
				$res['lines'][] = 'Stays with its orders/products/users (already available): ' . $post_meta . ' order/product meta rows, ' . $user_meta . ' user meta rows.';
			}

			$report['modules'][ $id ] = $res;
			$report['copied']        += $res['copied'];
			$report['errors']        += $res['errors'];
		}

		self::log( $report );
		return $report;
	}

	/** @return array text, copied, error */
	private static function merge_table( $src, $dest, $mode ) {
		global $wpdb;
		$out = array( 'text' => '', 'copied' => 0, 'error' => false );

		if ( $src === $dest ) {
			$out['text'] = $dest . ': in place, ' . self::count_rows( $dest ) . ' rows.';
			return $out;
		}
		if ( ! self::table_exists( $src ) ) {
			$out['text'] = $src . ': not found in the data source (nothing to copy).';
			return $out;
		}
		if ( ! self::table_exists( $dest ) ) {
			$out['text']  = $dest . ': this table does not exist yet, so nothing could be copied. Activate the module first.';
			$out['error'] = true;
			return $out;
		}

		$cols = array_values( array_intersect( self::columns( $src ), self::columns( $dest ) ) );
		if ( ! $cols ) {
			$out['text']  = $dest . ': no matching columns between source and destination.';
			$out['error'] = true;
			return $out;
		}
		$col_sql = '`' . implode( '`,`', $cols ) . '`';
		$s       = self::q( $src );
		$d       = self::q( $dest );

		if ( 'overwrite' === $mode ) {
			$bak = substr( $dest, 0, 50 ) . '_bak' . gmdate( 'ymdHi' );
			$bq  = self::q( $bak );
			if ( '' === $bq ) {
				$out['text']  = $dest . ': could not make a backup name, nothing changed.';
				$out['error'] = true;
				return $out;
			}
			$ok = $wpdb->query( "CREATE TABLE {$bq} LIKE {$d}" ); // phpcs:ignore WordPress.DB.DirectDatabaseQuery
			if ( false !== $ok ) {
				$ok = $wpdb->query( "INSERT INTO {$bq} SELECT * FROM {$d}" ); // phpcs:ignore WordPress.DB.DirectDatabaseQuery
			}
			if ( false === $ok ) {
				$out['text']  = $dest . ': backup failed, nothing changed.';
				$out['error'] = true;
				return $out;
			}
			$n = $wpdb->query( "REPLACE INTO {$d} ({$col_sql}) SELECT {$col_sql} FROM {$s}" ); // phpcs:ignore WordPress.DB.DirectDatabaseQuery
			$verb = 'replaced/added';
		} else {
			$n    = $wpdb->query( "INSERT IGNORE INTO {$d} ({$col_sql}) SELECT {$col_sql} FROM {$s}" ); // phpcs:ignore WordPress.DB.DirectDatabaseQuery
			$verb = 'added';
		}

		if ( false === $n ) {
			$out['text']  = $dest . ': copy failed (' . $wpdb->last_error . ').';
			$out['error'] = true;
			return $out;
		}
		$out['copied'] = (int) $n;
		$out['text']   = $dest . ': ' . (int) $n . ' rows ' . $verb . ' from ' . $src . ' (now ' . self::count_rows( $dest ) . ' rows).' . ( 'overwrite' === $mode ? ' Backup: ' . $bak . '.' : '' );
		return $out;
	}

	/** @return array text, copied, error */
	private static function merge_options( array $prefixes, $mode ) {
		global $wpdb;
		$out     = array( 'text' => '', 'copied' => 0, 'error' => false );
		$src_tbl = self::source_prefix() . 'options';
		if ( $src_tbl === $wpdb->options ) {
			$n           = count( self::option_names( $wpdb->options, $prefixes ) );
			$out['text'] = 'Settings: in place, ' . $n . ' options.';
			return $out;
		}
		if ( ! self::table_exists( $src_tbl ) ) {
			$out['text'] = 'Settings: source options table not found (nothing to copy).';
			return $out;
		}

		$sq    = self::q( $src_tbl );
		$names = self::option_names( $src_tbl, $prefixes );
		$cur   = self::option_names( $wpdb->options, $prefixes );
		$todo  = ( 'overwrite' === $mode ) ? $names : array_values( array_diff( $names, $cur ) );
		$done  = 0;
		foreach ( $todo as $name ) {
			$row = $wpdb->get_row( $wpdb->prepare( "SELECT option_value, autoload FROM {$sq} WHERE option_name = %s", $name ), ARRAY_A ); // phpcs:ignore WordPress.DB.PreparedSQL.InterpolatedNotPrepared
			if ( ! $row ) {
				continue;
			}
			$sql = ( 'overwrite' === $mode )
				? "INSERT INTO {$wpdb->options} (option_name, option_value, autoload) VALUES (%s, %s, %s) ON DUPLICATE KEY UPDATE option_value = VALUES(option_value), autoload = VALUES(autoload)"
				: "INSERT IGNORE INTO {$wpdb->options} (option_name, option_value, autoload) VALUES (%s, %s, %s)";
			$r   = $wpdb->query( $wpdb->prepare( $sql, $name, $row['option_value'], $row['autoload'] ) ); // phpcs:ignore WordPress.DB.PreparedSQL.NotPrepared
			if ( false === $r ) {
				$out['error'] = true;
			} else {
				$done++;
			}
		}
		if ( $done ) {
			wp_cache_delete( 'alloptions', 'options' );
			wp_cache_delete( 'notoptions', 'options' );
			wp_cache_flush();
		}
		$out['copied'] = $done;
		$out['text']   = 'Settings: ' . $done . ' options ' . ( 'overwrite' === $mode ? 'replaced/added' : 'added' ) . ' from ' . $src_tbl . '.' . ( $out['error'] ? ' Some options could not be copied.' : '' );
		return $out;
	}

	/* ------------------------------ log ------------------------------ */

	private static function log( array $report ) {
		$entry = array(
			'time'     => $report['time'],
			'trigger'  => $report['trigger'],
			'mode'     => $report['mode'],
			'user'     => $report['user'],
			'source'   => $report['source'],
			'in_place' => $report['in_place'],
			'copied'   => $report['copied'],
			'errors'   => $report['errors'],
			'modules'  => $report['modules'],
		);
		$log = get_option( self::OPT_LOG, array() );
		if ( ! is_array( $log ) ) {
			$log = array();
		}
		array_unshift( $log, $entry );
		update_option( self::OPT_LOG, array_slice( $log, 0, 15 ), false );
		update_option(
			self::OPT_LAST,
			array(
				'time'    => $report['time'],
				'copied'  => $report['copied'],
				'errors'  => $report['errors'],
				'trigger' => $report['trigger'],
			),
			false
		);
	}

	public static function get_log() {
		$log = get_option( self::OPT_LOG, array() );
		return is_array( $log ) ? $log : array();
	}

	public static function last_check() {
		$l = get_option( self::OPT_LAST, array() );
		return is_array( $l ) ? $l : array();
	}
}
