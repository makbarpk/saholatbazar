## 1.3.118 / Phase 1 app integration update
* Reseller Dashboard: add server-filtered date range using Mobile API dashboard date parameters; reject invalid date ranges in the UI.
* Reseller Dashboard: show Systems reseller order-stage counts as selectable filters while retaining the full stage dropdown and pagination.
* Keep reseller login, persistent cart, checkout, wallet, reseller orders, courier tracking and reseller support on the canonical Saholat Mobile API and existing Systems modules. Server remains authoritative for totals and wallet credits.
* Phase boundary: vendor product, shipment and vendor-support routes in Mobile API 0.7.8 remain Seller Center / Phase 2 features and are not exposed in the Phase 1 reseller app.

# Changelog

## 1.3.1
* Staff Manager 2.2.1: the Roles & Permissions screen shows the "Create a new role" form first and below it only the names of the saved roles. Clicking a role opens its page: what it can do, extra options, which staff have it, and the form to change or add permissions (and delete the role). After saving you stay on that role's page.

## 1.3.0
* New **Staff Manager** module: the separate plugin "Staff Manager for WooCommerce" 2.2.0 is now part of Saholat Bazar Systems. Its code is unchanged; only the start-up lines moved into `modules/staff-manager/module.php`.
* The administrator adds staff by hand, gives each one a saved role, and sets per role what it may do (Products, Orders, Customers, Coupons, Shipments, Vendors & approvals, Reports x Read / Write / Edit / Delete own / Delete any).
* Old data is used in place: roles and permissions (`sm_roles`), settings (`sm_settings`), staff members (`sm_staff`, `sm_disabled`), their WordPress roles, shipment and "created by" meta (`_sm_*`) and the existing Staff Dashboard page.
* While the old plugin is still active, the module waits. SB Systems -> Modules -> "Merge data & switch off old plugin" checks the data and switches it off in one step.
* After an update (no activation hook), the module runs its first-time setup once by itself: starter roles only if none are saved, the Staff Dashboard page only if it is missing.
* Menu: Staff Manager is listed under SB Systems.

## 1.2.0
* New **Courier Tracking** module: the separate plugin "SB Courier Tracking" 2.2.1 is now part of Saholat Bazar Systems. Its code is unchanged; only the start-up line moved into `modules/courier-tracking/module.php`. The class name `SBCT` is unchanged, so MultiVendor, Reseller Checkout and Reseller Dropship keep using its live courier status and COD amount.
* New **Support Tickets** module: the separate plugin "SB Support Tickets" 1.1.1 is now part of Saholat Bazar Systems. Its code is unchanged; only the start-up lines moved into `modules/support-tickets/module.php`.
* Old data is used in place: Courier Tracking settings (`sbct_couriers`, `sbct_page_url`, `sbct_cod_rules`) and the tracking numbers on orders (`_sbct_manual`, `_leopards_cn`); Support Tickets tables (`wp_sbst_tickets`, `wp_sbst_replies`, `wp_sbst_teams`, `wp_sbst_members`), settings (`sbst_settings`) and the existing Support Tickets page (`sbst_page_id`).
* While either old plugin is still active, its module waits. SB Systems -> Modules -> "Merge data & switch off old plugin" checks the data and switches the old plugin off in one step.
* Data Merge now lists the four ticket tables, the ticket settings and the courier settings; a different data source prefix copies missing ticket rows and settings too.
* Menu: Courier Tracking and Support Tickets are listed under SB Systems. Support agents and supervisors without admin rights keep their own "Support Tickets" menu.
* Module loader: an old plugin can also be recognised by its class name (`legacy.class` in `module.json`), for old plugins that define no version constant.
* Data Merge: the version marker `sbst_db_ver` is not copied between sites (like the other `_db_version` options).

## 1.1.1
* Wallet 1.10.5: deleting an entry always corrects the wallet. Deleting a history row reverses it (credit taken back, debit given back, payout balance too). Deleting an approved top-up takes its amount back; deleting a pending or paid payout gives its amount back; deleting a rejected payout changes nothing.
* Wallet 1.10.5: Cash on Delivery orders are a record only in "Old orders to ledger": the order amount is never put in the wallet. A new "Fix COD orders" button corrects COD orders imported earlier. Reseller profit still reaches the wallet only after delivery and the payout hold days.

## 1.1.0
* New **Wallet** module: the separate plugin "SB Reseller Wallet" (Wallet by Saholat Bazar) 1.10.4 is now part of Saholat Bazar Systems. Its code is unchanged; only the start-up lines moved into `modules/wallet/module.php`.
* Old wallet data is used in place: the same tables (`wp_sbw_wallets`, `wp_sbw_transactions`, `wp_sbw_topups`, `wp_sbw_withdrawals`, `wp_sbw_pending`, `wp_sbw_ref_earnings`), settings (`sbw_*`, `woocommerce_sbw_*`), user and order meta (`_sbw_*`, `sbw_accounts`) and slip folders in uploads. Balances, history, top-ups, payouts, pending profit, rewards and referrals all carry over. Payment method IDs (`sbw_wallet`, `sbw_credit`) are unchanged.
* While the old wallet plugin is still active, the Wallet module waits. SB Systems -> Modules -> "Merge data & switch off old plugin" checks the wallet data and switches the old plugin off in one step.
* Data Merge now lists the six wallet tables and wallet settings; a different data source prefix copies missing wallet rows too.
* Menu: the separate "Wallet by Saholat Bazar" menu moves under SB Systems as "Wallet" (Top-ups & slips, Payout requests, Wallets, Transactions, Settings, Credit customers, Rewards & bonuses, Referrals, Import old wallet, Old orders to ledger).
* The wallet is called "Wallet" on admin screens and in WooCommerce -> Payments. The title your customers see at checkout is your saved setting and does not change.
* MultiVendor, Reseller Dropship and Profit & Loss now refer to the Wallet module instead of a separate plugin.

## 1.0.4
* Reseller Checkout 1.6.0: the delivery line at checkout is called "Shipping Charges". It depends only on the weight of the products; typing the address, city or postcode no longer refreshes the checkout. No handling charge when the Shipping Charges are Rs 300 or more (setting "No handling charge from").
* Profit & Loss 1.4.0: the "Shipping Charges" fee line of an order is the "Delivery charge collected" (order screen and Courier expenses page), where the courier invoice amount is entered. It is not counted again as an extra fee.

## 1.0.3
* Reseller Dropship 0.5.4: Stage settings has a new "Courier checkpoints" box. The Out for delivery stage is reached when the courier writes "Assign to" (also "Assigned to") or "Out for delivery"; Order dispatched on "Picked" / "Dispatched". The admin can edit the checkpoints. "Not out for delivery", "Not assigned" and the like are ignored.

## 1.0.2
* Reseller Dropship 0.5.3: every open reseller order is checked for courier words (order notes, courier fields, live tracking), not only tracked vendor parcels. Picked / Dispatched -> Order dispatched, Assigned -> Out for delivery. New "Check courier status now" button.

## 1.0.1
* Reseller Dropship 0.5.2: orders in "To be processed" move to "Order dispatched" when the courier status says Picked or Dispatched. Shown on the Dropshipping Dashboard and the reseller dashboard.

## 1.0.0
* One menu: SB Systems lists the four modules; each module's other screens are a navigation bar on top of its own screens.
* First release. Merges SB MultiVendor 0.22.0, SB Profit & Loss 1.3.0, SB Reseller Checkout 1.5.1 and Reseller Dropship 0.5.1 into one plugin with four modules.
* Module registry: any folder in `modules/` with a `module.json` is loaded as a module.
* Old plugins still active: their module waits (no double fees, no class clashes). One button merges the data and switches them off.
* Data Merge: scan, add-missing merge, replace with backup, data source prefix, history.
* Automatic re-check after activation, update, module added/removed/changed, and daily.
* Reseller Checkout: `SBRC_Plugin::create_tables()` is now public so the Data Merge tool can repair tables. No other module code changed.
