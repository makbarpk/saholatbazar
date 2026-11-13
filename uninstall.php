<?php
// Wallet, marketplace, reseller and accounting records are kept on uninstall on purpose.
// Delete the tables (wp_sbw_*, wp_sbmv_*, wp_sbpl_*, wp_sbrc_*, wp_sbst_*) manually only after an accounting export.
defined( 'WP_UNINSTALL_PLUGIN' ) || exit;
