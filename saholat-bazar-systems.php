<?php
/**
 * Plugin Name: Saholat Bazar Systems
 * Plugin URI:  https://saholatbazar.com
 * Description: One plugin for the whole Saholat Bazar platform. Wallet, MultiVendor marketplace, Reseller Checkout, Reseller Dropship, Profit & Loss, Courier Tracking, Support Tickets and Staff Manager run as modules. A Data Merge tool brings in the data of the old separate plugins and re-checks it after every update or new module.
 * Version:     1.3.1
 * Author:      Saholat Bazar
 * Requires at least: 6.0
 * Requires PHP: 7.4
 * WC requires at least: 7.0
 * Text Domain: saholat-bazar-systems
 */

defined( 'ABSPATH' ) || exit;

if ( defined( 'SBS_VERSION' ) ) {
	return; // A second copy of this plugin is already loaded.
}

define( 'SBS_VERSION', '1.3.1' );
define( 'SBS_FILE', __FILE__ );
define( 'SBS_DIR', plugin_dir_path( __FILE__ ) );
define( 'SBS_URL', plugin_dir_url( __FILE__ ) );
define( 'SBS_BASENAME', plugin_basename( __FILE__ ) );

require_once SBS_DIR . 'includes/class-sbs-modules.php';
require_once SBS_DIR . 'includes/class-sbs-merge.php';
require_once SBS_DIR . 'includes/class-sbs-upgrade.php';
require_once SBS_DIR . 'includes/class-sbs-admin.php';

register_activation_hook( __FILE__, array( 'SBS_Modules', 'activate' ) );
register_deactivation_hook( __FILE__, array( 'SBS_Modules', 'deactivate' ) );

// One declaration covers every module (the old plugins each declared their own).
add_action(
	'before_woocommerce_init',
	function () {
		if ( class_exists( '\Automattic\WooCommerce\Utilities\FeaturesUtil' ) ) {
			\Automattic\WooCommerce\Utilities\FeaturesUtil::declare_compatibility( 'custom_order_tables', SBS_FILE, true );
			\Automattic\WooCommerce\Utilities\FeaturesUtil::declare_compatibility( 'cart_checkout_blocks', SBS_FILE, true );
		}
	}
);

/*
 * Priority 5: before the modules register their own plugins_loaded hooks (priorities 20, 30 and 40), so the order
 * of start-up is exactly the order the separate plugins had (Wallet first). Courier Tracking, Support Tickets and
 * Staff Manager start here too, as the old plugins did when their files were loaded.
 */
add_action( 'plugins_loaded', 'sbs_boot', 5 );
function sbs_boot() {
	SBS_Modules::load();
	SBS_Modules::init();
	SBS_Upgrade::init();
	SBS_Admin::init();
}
