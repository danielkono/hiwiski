import 'package:flutter/widgets.dart';

/// The keys the tests find this area's widgets by.
abstract final class AccountKeys {
  static const avatarPick = ValueKey('avatar-pick');
  static const displayName = ValueKey('display-name');
  static const startPage = ValueKey('account-customize-start-page');
  static const keepFilters = ValueKey('keep-filters');
  static const doneLast = ValueKey('done-last');
  static const keepAreas = ValueKey('keep-areas');
  static const pullHint = ValueKey('pull-hint');
  static const formattedEditor = ValueKey('formatted-editor');
  static const undoSeconds = ValueKey('undo-seconds');
  static const imagePreviews = ValueKey('image-previews');
  static const customize = ValueKey('account-customize');
  static const homeWidgets = ValueKey('home-widgets');
  static const _homeWidgetRow = 'home-widget-';
  static ValueKey<String> homeWidgetRow(String kind) =>
      .new('$_homeWidgetRow$kind');
  static const homeWidgetDone = ValueKey('home-widget-done');
  static const homeWidgetRemove = ValueKey('home-widget-remove');
  static const homeWidgetList = ValueKey('home-widget-list');
  static const homeWidgetColumn = ValueKey('home-widget-column');
  static const about = ValueKey('account-about');
  static const packageLicenses = ValueKey('about-package-licenses');
  static const appPrivacy = ValueKey('about-app-privacy');
  static const signOutAcknowledge = ValueKey('sign-out-acknowledge');
  static const signOutConfirm = ValueKey('sign-out-confirm');
  static const accessLostLock = ValueKey('access-lost-lock');
  static const accessLostWipe = ValueKey('access-lost-wipe');
  static const keepReminders = ValueKey('keep-reminders');
  static const localConnect = ValueKey('local-connect');
  static const localConnectConfirm = ValueKey('local-connect-confirm');
  static const localDelete = ValueKey('local-delete');
  static const localDeleteConfirm = ValueKey('local-delete-confirm');
  static const demoReset = ValueKey('demo-reset');
  static const demoResetConfirm = ValueKey('demo-reset-confirm');
  static const legalNotice = ValueKey('legal-notice');
  static const legalPrivacy = ValueKey('legal-privacy');

  static const appLog = ValueKey('account-app-log');
  static const appLogRecord = ValueKey('app-log-record');
  static const appLogShow = ValueKey('app-log-show');
  static const appLogDelete = ValueKey('app-log-delete');
  static const appLogDeleteConfirm = ValueKey('app-log-delete-confirm');
  static const appLogExport = ValueKey('app-log-export');
  static const appLogMarked = ValueKey('app-log-marked');

  /// The switch for one kind of entry.
  static ValueKey<String> appLogKind(String kind) => .new('$_appLogKind$kind');
  static const _appLogKind = 'app-log-kind-';
}
