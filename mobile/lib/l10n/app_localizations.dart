import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_id.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale) : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate = _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('en'), Locale('id')];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'ParLine'**
  String get appTitle;

  /// No description provided for @demoDisclosure.
  ///
  /// In en, this message translates to:
  /// **'Demo data — simulated for a fictional chain, not real business results.'**
  String get demoDisclosure;

  /// No description provided for @demoAccountsDisclosure.
  ///
  /// In en, this message translates to:
  /// **'Demo accounts · simulated data for a fictional retail chain.'**
  String get demoAccountsDisclosure;

  /// No description provided for @demoChip.
  ///
  /// In en, this message translates to:
  /// **'Demo'**
  String get demoChip;

  /// No description provided for @mockModeLabel.
  ///
  /// In en, this message translates to:
  /// **'Demo/offline mock mode'**
  String get mockModeLabel;

  /// No description provided for @mockModeHelper.
  ///
  /// In en, this message translates to:
  /// **'Uses built-in sample data. No server needed.'**
  String get mockModeHelper;

  /// No description provided for @signInTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in to ParLine'**
  String get signInTitle;

  /// No description provided for @loginTagline.
  ///
  /// In en, this message translates to:
  /// **'Offline-first stock counts and calibrated restock advice.'**
  String get loginTagline;

  /// No description provided for @demoRole.
  ///
  /// In en, this message translates to:
  /// **'Demo role'**
  String get demoRole;

  /// No description provided for @roleStaff.
  ///
  /// In en, this message translates to:
  /// **'Branch staff'**
  String get roleStaff;

  /// No description provided for @roleManager.
  ///
  /// In en, this message translates to:
  /// **'Area manager'**
  String get roleManager;

  /// No description provided for @username.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get username;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @showPassword.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get showPassword;

  /// No description provided for @hidePassword.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get hidePassword;

  /// No description provided for @signIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get signIn;

  /// No description provided for @signingIn.
  ///
  /// In en, this message translates to:
  /// **'Signing in…'**
  String get signingIn;

  /// No description provided for @usernameRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter your username.'**
  String get usernameRequired;

  /// No description provided for @passwordRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter your password.'**
  String get passwordRequired;

  /// No description provided for @errorInvalidCredentials.
  ///
  /// In en, this message translates to:
  /// **'Username or password is incorrect.'**
  String get errorInvalidCredentials;

  /// No description provided for @errorServerUnreachable.
  ///
  /// In en, this message translates to:
  /// **'Can\'t reach the server. Turn on mock mode to explore with sample data.'**
  String get errorServerUnreachable;

  /// No description provided for @useMockMode.
  ///
  /// In en, this message translates to:
  /// **'Use mock mode'**
  String get useMockMode;

  /// No description provided for @navHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// No description provided for @navInventory.
  ///
  /// In en, this message translates to:
  /// **'Inventory'**
  String get navInventory;

  /// No description provided for @navScan.
  ///
  /// In en, this message translates to:
  /// **'Scan'**
  String get navScan;

  /// No description provided for @navOutbox.
  ///
  /// In en, this message translates to:
  /// **'Outbox'**
  String get navOutbox;

  /// No description provided for @navSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get navSettings;

  /// No description provided for @navBadge.
  ///
  /// In en, this message translates to:
  /// **'{count} waiting'**
  String navBadge(int count);

  /// No description provided for @navOverview.
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get navOverview;

  /// No description provided for @navOrders.
  ///
  /// In en, this message translates to:
  /// **'Orders'**
  String get navOrders;

  /// No description provided for @navAccuracy.
  ///
  /// In en, this message translates to:
  /// **'Accuracy'**
  String get navAccuracy;

  /// No description provided for @statusCritical.
  ///
  /// In en, this message translates to:
  /// **'Critical'**
  String get statusCritical;

  /// No description provided for @statusLow.
  ///
  /// In en, this message translates to:
  /// **'Low'**
  String get statusLow;

  /// No description provided for @statusHealthy.
  ///
  /// In en, this message translates to:
  /// **'Healthy'**
  String get statusHealthy;

  /// No description provided for @statusOverstock.
  ///
  /// In en, this message translates to:
  /// **'Overstock'**
  String get statusOverstock;

  /// No description provided for @statusExpiry.
  ///
  /// In en, this message translates to:
  /// **'Expiry risk'**
  String get statusExpiry;

  /// No description provided for @statusPending.
  ///
  /// In en, this message translates to:
  /// **'Pending sync'**
  String get statusPending;

  /// No description provided for @statusConflict.
  ///
  /// In en, this message translates to:
  /// **'Needs review'**
  String get statusConflict;

  /// No description provided for @statusSynced.
  ///
  /// In en, this message translates to:
  /// **'Synced'**
  String get statusSynced;

  /// No description provided for @statusFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed · retrying'**
  String get statusFailed;

  /// No description provided for @statusSyncing.
  ///
  /// In en, this message translates to:
  /// **'Syncing…'**
  String get statusSyncing;

  /// No description provided for @statusDraft.
  ///
  /// In en, this message translates to:
  /// **'Draft'**
  String get statusDraft;

  /// No description provided for @statusApproved.
  ///
  /// In en, this message translates to:
  /// **'Approved'**
  String get statusApproved;

  /// No description provided for @statusRejected.
  ///
  /// In en, this message translates to:
  /// **'Rejected'**
  String get statusRejected;

  /// No description provided for @reasonOutOfStock.
  ///
  /// In en, this message translates to:
  /// **'Out of stock'**
  String get reasonOutOfStock;

  /// No description provided for @reasonCoverBelowLeadTime.
  ///
  /// In en, this message translates to:
  /// **'Runs out before the next delivery'**
  String get reasonCoverBelowLeadTime;

  /// No description provided for @reasonCoverBelowSafety.
  ///
  /// In en, this message translates to:
  /// **'Below safety cover'**
  String get reasonCoverBelowSafety;

  /// No description provided for @reasonSellThrough.
  ///
  /// In en, this message translates to:
  /// **'Won\'t sell before expiry'**
  String get reasonSellThrough;

  /// No description provided for @reasonExpiringSoon.
  ///
  /// In en, this message translates to:
  /// **'Expiring within 48 hours'**
  String get reasonExpiringSoon;

  /// No description provided for @reasonExcessCover.
  ///
  /// In en, this message translates to:
  /// **'More than 45 days of cover'**
  String get reasonExcessCover;

  /// No description provided for @reasonOk.
  ///
  /// In en, this message translates to:
  /// **'Within target cover'**
  String get reasonOk;

  /// No description provided for @offlineBanner.
  ///
  /// In en, this message translates to:
  /// **'You\'re offline · {count, plural, =0{no counts queued} =1{1 count queued} other{{count} counts queued}}'**
  String offlineBanner(int count);

  /// No description provided for @syncNow.
  ///
  /// In en, this message translates to:
  /// **'Sync now'**
  String get syncNow;

  /// No description provided for @syncNowShort.
  ///
  /// In en, this message translates to:
  /// **'Sync'**
  String get syncNowShort;

  /// No description provided for @syncWhenOnline.
  ///
  /// In en, this message translates to:
  /// **'Sync when online'**
  String get syncWhenOnline;

  /// No description provided for @pillPending.
  ///
  /// In en, this message translates to:
  /// **'{count} pending'**
  String pillPending(int count);

  /// No description provided for @pillConflict.
  ///
  /// In en, this message translates to:
  /// **'{count} to review'**
  String pillConflict(int count);

  /// No description provided for @pillFailed.
  ///
  /// In en, this message translates to:
  /// **'{count} failed'**
  String pillFailed(int count);

  /// No description provided for @kpiExpiring.
  ///
  /// In en, this message translates to:
  /// **'Expiring ≤ 48 h'**
  String get kpiExpiring;

  /// No description provided for @welcomeBack.
  ///
  /// In en, this message translates to:
  /// **'Welcome back'**
  String get welcomeBack;

  /// No description provided for @needsAttention.
  ///
  /// In en, this message translates to:
  /// **'Needs attention'**
  String get needsAttention;

  /// No description provided for @ofItems.
  ///
  /// In en, this message translates to:
  /// **'{total, plural, =1{of 1 item} other{of {total} items}}'**
  String ofItems(int total);

  /// No description provided for @healthyShare.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item healthy ({percent})} other{{count} items healthy ({percent})}}'**
  String healthyShare(int count, String percent);

  /// No description provided for @asOfDate.
  ///
  /// In en, this message translates to:
  /// **'As of {date}'**
  String asOfDate(String date);

  /// No description provided for @seeAll.
  ///
  /// In en, this message translates to:
  /// **'See all'**
  String get seeAll;

  /// No description provided for @mostUrgent.
  ///
  /// In en, this message translates to:
  /// **'Most urgent now'**
  String get mostUrgent;

  /// No description provided for @homeEmpty.
  ///
  /// In en, this message translates to:
  /// **'All stock looks healthy. Nothing urgent this shift.'**
  String get homeEmpty;

  /// No description provided for @viewInventory.
  ///
  /// In en, this message translates to:
  /// **'View inventory'**
  String get viewInventory;

  /// No description provided for @conflictBanner.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 count needs review} other{{count} counts need review}}'**
  String conflictBanner(int count);

  /// No description provided for @review.
  ///
  /// In en, this message translates to:
  /// **'Review'**
  String get review;

  /// No description provided for @savedDataFrom.
  ///
  /// In en, this message translates to:
  /// **'Showing saved data from {time}'**
  String savedDataFrom(String time);

  /// No description provided for @couldNotRefresh.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t refresh. Showing data from {time}.'**
  String couldNotRefresh(String time);

  /// No description provided for @tryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get tryAgain;

  /// No description provided for @loadFailedTitle.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load this screen'**
  String get loadFailedTitle;

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Search name or SKU'**
  String get searchHint;

  /// No description provided for @scanBarcode.
  ///
  /// In en, this message translates to:
  /// **'Scan barcode'**
  String get scanBarcode;

  /// No description provided for @filterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get filterAll;

  /// No description provided for @sortBy.
  ///
  /// In en, this message translates to:
  /// **'Sort'**
  String get sortBy;

  /// No description provided for @sortUrgency.
  ///
  /// In en, this message translates to:
  /// **'Most urgent'**
  String get sortUrgency;

  /// No description provided for @sortName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get sortName;

  /// No description provided for @sortCover.
  ///
  /// In en, this message translates to:
  /// **'Days of cover'**
  String get sortCover;

  /// No description provided for @noMatch.
  ///
  /// In en, this message translates to:
  /// **'No items match \'{query}\'. Check the spelling or scan the barcode.'**
  String noMatch(String query);

  /// No description provided for @clearSearch.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get clearSearch;

  /// No description provided for @noItemsForStatus.
  ///
  /// In en, this message translates to:
  /// **'No items are {status} right now.'**
  String noItemsForStatus(String status);

  /// No description provided for @onHand.
  ///
  /// In en, this message translates to:
  /// **'On hand'**
  String get onHand;

  /// No description provided for @countAction.
  ///
  /// In en, this message translates to:
  /// **'Count'**
  String get countAction;

  /// No description provided for @daysOfCover.
  ///
  /// In en, this message translates to:
  /// **'{days} days of cover'**
  String daysOfCover(String days);

  /// No description provided for @expiresOn.
  ///
  /// In en, this message translates to:
  /// **'exp. {date}'**
  String expiresOn(String date);

  /// No description provided for @expiringQty.
  ///
  /// In en, this message translates to:
  /// **'{qty} expiring ≤ 48 h'**
  String expiringQty(String qty);

  /// No description provided for @localQty.
  ///
  /// In en, this message translates to:
  /// **'Counted {qty} on this phone'**
  String localQty(String qty);

  /// No description provided for @systemQty.
  ///
  /// In en, this message translates to:
  /// **'System: {qty} {unit} · v{version}'**
  String systemQty(String qty, String unit, String version);

  /// No description provided for @countedQty.
  ///
  /// In en, this message translates to:
  /// **'Counted quantity'**
  String get countedQty;

  /// No description provided for @decrease.
  ///
  /// In en, this message translates to:
  /// **'Decrease'**
  String get decrease;

  /// No description provided for @increase.
  ///
  /// In en, this message translates to:
  /// **'Increase'**
  String get increase;

  /// No description provided for @note.
  ///
  /// In en, this message translates to:
  /// **'Note (optional)'**
  String get note;

  /// No description provided for @saveCount.
  ///
  /// In en, this message translates to:
  /// **'Save count'**
  String get saveCount;

  /// No description provided for @savedLocally.
  ///
  /// In en, this message translates to:
  /// **'Saved on this phone · will sync'**
  String get savedLocally;

  /// No description provided for @undo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get undo;

  /// No description provided for @qtyInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a whole number from 0 to 9,999.'**
  String get qtyInvalid;

  /// No description provided for @qtyMuchLower.
  ///
  /// In en, this message translates to:
  /// **'Much lower than expected (~{expected}). Double-check?'**
  String qtyMuchLower(String expected);

  /// No description provided for @qtyMuchHigher.
  ///
  /// In en, this message translates to:
  /// **'Much higher than expected (~{expected}). Double-check?'**
  String qtyMuchHigher(String expected);

  /// No description provided for @earlierConflict.
  ///
  /// In en, this message translates to:
  /// **'An earlier count of this item needs review.'**
  String get earlierConflict;

  /// No description provided for @scanInstruction.
  ///
  /// In en, this message translates to:
  /// **'Point at the barcode'**
  String get scanInstruction;

  /// No description provided for @startingCamera.
  ///
  /// In en, this message translates to:
  /// **'Starting camera…'**
  String get startingCamera;

  /// No description provided for @searchInstead.
  ///
  /// In en, this message translates to:
  /// **'Search instead'**
  String get searchInstead;

  /// No description provided for @torch.
  ///
  /// In en, this message translates to:
  /// **'Torch'**
  String get torch;

  /// No description provided for @cameraDenied.
  ///
  /// In en, this message translates to:
  /// **'Camera access is off. You can still search by name or SKU.'**
  String get cameraDenied;

  /// No description provided for @cameraUnavailable.
  ///
  /// In en, this message translates to:
  /// **'No camera is available on this device. Search by name or SKU instead.'**
  String get cameraUnavailable;

  /// No description provided for @unknownBarcode.
  ///
  /// In en, this message translates to:
  /// **'No item with barcode {code}'**
  String unknownBarcode(String code);

  /// No description provided for @searchByName.
  ///
  /// In en, this message translates to:
  /// **'Search by name'**
  String get searchByName;

  /// No description provided for @matchedFromCache.
  ///
  /// In en, this message translates to:
  /// **'Matched from saved data'**
  String get matchedFromCache;

  /// No description provided for @outboxSummary.
  ///
  /// In en, this message translates to:
  /// **'{pending} pending · {conflicts} need review'**
  String outboxSummary(int pending, int conflicts);

  /// No description provided for @lastSync.
  ///
  /// In en, this message translates to:
  /// **'Last sync {time}'**
  String lastSync(String time);

  /// No description provided for @neverSynced.
  ///
  /// In en, this message translates to:
  /// **'Not synced yet'**
  String get neverSynced;

  /// No description provided for @outboxEmpty.
  ///
  /// In en, this message translates to:
  /// **'Everything\'s synced. Counts you save offline will wait here.'**
  String get outboxEmpty;

  /// No description provided for @offlineWillSync.
  ///
  /// In en, this message translates to:
  /// **'Offline · will sync automatically when you\'re back online'**
  String get offlineWillSync;

  /// No description provided for @retryIn.
  ///
  /// In en, this message translates to:
  /// **'retry in {seconds} s'**
  String retryIn(String seconds);

  /// No description provided for @attempts.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 attempt} other{{count} attempts}}'**
  String attempts(int count);

  /// No description provided for @countedAt.
  ///
  /// In en, this message translates to:
  /// **'Counted {qty} · {time}'**
  String countedAt(String qty, String time);

  /// No description provided for @conflictTitle.
  ///
  /// In en, this message translates to:
  /// **'This item changed while you were offline'**
  String get conflictTitle;

  /// No description provided for @yourCount.
  ///
  /// In en, this message translates to:
  /// **'Your count'**
  String get yourCount;

  /// No description provided for @serverCount.
  ///
  /// In en, this message translates to:
  /// **'Server'**
  String get serverCount;

  /// No description provided for @yourCountDetail.
  ///
  /// In en, this message translates to:
  /// **'{qty} · {time} on this phone'**
  String yourCountDetail(String qty, String time);

  /// No description provided for @serverCountDetail.
  ///
  /// In en, this message translates to:
  /// **'{qty} · updated by {user}'**
  String serverCountDetail(String qty, String user);

  /// No description provided for @keepMine.
  ///
  /// In en, this message translates to:
  /// **'Keep my count ({qty})'**
  String keepMine(String qty);

  /// No description provided for @useServer.
  ///
  /// In en, this message translates to:
  /// **'Use server count ({qty})'**
  String useServer(String qty);

  /// No description provided for @conflictHelp.
  ///
  /// In en, this message translates to:
  /// **'Keep yours if you just counted it. Use the server count if someone recounted after you.'**
  String get conflictHelp;

  /// No description provided for @resolvedKeepMine.
  ///
  /// In en, this message translates to:
  /// **'Your count will be sent again.'**
  String get resolvedKeepMine;

  /// No description provided for @resolvedUseServer.
  ///
  /// In en, this message translates to:
  /// **'Server count kept.'**
  String get resolvedUseServer;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @languageChanged.
  ///
  /// In en, this message translates to:
  /// **'Language changed to English'**
  String get languageChanged;

  /// No description provided for @dataMode.
  ///
  /// In en, this message translates to:
  /// **'Data'**
  String get dataMode;

  /// No description provided for @dataModeLive.
  ///
  /// In en, this message translates to:
  /// **'Live API'**
  String get dataModeLive;

  /// No description provided for @dataModeMock.
  ///
  /// In en, this message translates to:
  /// **'Demo mock data'**
  String get dataModeMock;

  /// No description provided for @dataModeHelp.
  ///
  /// In en, this message translates to:
  /// **'Changing the data mode signs you out.'**
  String get dataModeHelp;

  /// No description provided for @syncLog.
  ///
  /// In en, this message translates to:
  /// **'Sync log'**
  String get syncLog;

  /// No description provided for @about.
  ///
  /// In en, this message translates to:
  /// **'About & data disclaimer'**
  String get about;

  /// No description provided for @account.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get account;

  /// No description provided for @signOut.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get signOut;

  /// No description provided for @signOutUnsynced.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 count hasn\'t synced} other{{count} counts haven\'t synced}}. Sign out anyway? They stay on this phone.'**
  String signOutUnsynced(int count);

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @signOutAnyway.
  ///
  /// In en, this message translates to:
  /// **'Sign out anyway'**
  String get signOutAnyway;

  /// No description provided for @syncLogEmpty.
  ///
  /// In en, this message translates to:
  /// **'No sync attempts yet.'**
  String get syncLogEmpty;

  /// No description provided for @triggerManual.
  ///
  /// In en, this message translates to:
  /// **'Manual'**
  String get triggerManual;

  /// No description provided for @triggerAuto.
  ///
  /// In en, this message translates to:
  /// **'Automatic'**
  String get triggerAuto;

  /// No description provided for @triggerReconnect.
  ///
  /// In en, this message translates to:
  /// **'Back online'**
  String get triggerReconnect;

  /// No description provided for @syncLogEntry.
  ///
  /// In en, this message translates to:
  /// **'{sent} sent · {accepted} accepted · {duplicate} duplicate · {conflict} conflict'**
  String syncLogEntry(int sent, int accepted, int duplicate, int conflict);

  /// No description provided for @aboutDataTitle.
  ///
  /// In en, this message translates to:
  /// **'Simulated data'**
  String get aboutDataTitle;

  /// No description provided for @datasetId.
  ///
  /// In en, this message translates to:
  /// **'Dataset'**
  String get datasetId;

  /// No description provided for @dataWindow.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get dataWindow;

  /// No description provided for @businessDate.
  ///
  /// In en, this message translates to:
  /// **'Business date'**
  String get businessDate;

  /// No description provided for @randomSeed.
  ///
  /// In en, this message translates to:
  /// **'Random seed'**
  String get randomSeed;

  /// No description provided for @generator.
  ///
  /// In en, this message translates to:
  /// **'Generator'**
  String get generator;

  /// No description provided for @modelTitle.
  ///
  /// In en, this message translates to:
  /// **'Forecast model'**
  String get modelTitle;

  /// No description provided for @metricsSource.
  ///
  /// In en, this message translates to:
  /// **'Metrics come from metrics.json generated by forecasting.py.'**
  String get metricsSource;

  /// No description provided for @usabilityStatus.
  ///
  /// In en, this message translates to:
  /// **'Usability testing: [TO_BE_MEASURED]'**
  String get usabilityStatus;

  /// No description provided for @licenses.
  ///
  /// In en, this message translates to:
  /// **'Open-source licences'**
  String get licenses;

  /// No description provided for @overviewSummary.
  ///
  /// In en, this message translates to:
  /// **'{amount} at risk across {count} branches today (simulated)'**
  String overviewSummary(String amount, int count);

  /// No description provided for @moneyAtRisk.
  ///
  /// In en, this message translates to:
  /// **'Money at risk'**
  String get moneyAtRisk;

  /// No description provided for @riskAcrossBranches.
  ///
  /// In en, this message translates to:
  /// **'at risk across {count} branches today (simulated)'**
  String riskAcrossBranches(int count);

  /// No description provided for @draftsToReview.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No drafts to review} =1{1 draft to review} other{{count} drafts to review}}'**
  String draftsToReview(int count);

  /// No description provided for @criticalItems.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 critical item} other{{count} critical items}}'**
  String criticalItems(int count);

  /// No description provided for @branchesTitle.
  ///
  /// In en, this message translates to:
  /// **'Branches'**
  String get branchesTitle;

  /// No description provided for @riskStockout.
  ///
  /// In en, this message translates to:
  /// **'Stockout risk'**
  String get riskStockout;

  /// No description provided for @riskNone.
  ///
  /// In en, this message translates to:
  /// **'No risk'**
  String get riskNone;

  /// No description provided for @openDrafts.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No open drafts} =1{1 open draft} other{{count} open drafts}}'**
  String openDrafts(int count);

  /// No description provided for @lastCount.
  ///
  /// In en, this message translates to:
  /// **'Last count {time}'**
  String lastCount(String time);

  /// No description provided for @noCountYet.
  ///
  /// In en, this message translates to:
  /// **'No counts yet'**
  String get noCountYet;

  /// No description provided for @overviewEmpty.
  ///
  /// In en, this message translates to:
  /// **'No exceptions across your branches today.'**
  String get overviewEmpty;

  /// No description provided for @offlineReadOnly.
  ///
  /// In en, this message translates to:
  /// **'Offline · showing data from {time}'**
  String offlineReadOnly(String time);

  /// No description provided for @stockoutRate.
  ///
  /// In en, this message translates to:
  /// **'Stockout rate'**
  String get stockoutRate;

  /// No description provided for @wasteCost.
  ///
  /// In en, this message translates to:
  /// **'Waste cost'**
  String get wasteCost;

  /// No description provided for @lostSales.
  ///
  /// In en, this message translates to:
  /// **'Est. lost sales'**
  String get lostSales;

  /// No description provided for @last28Days.
  ///
  /// In en, this message translates to:
  /// **'Last 28 days'**
  String get last28Days;

  /// No description provided for @createDraft.
  ///
  /// In en, this message translates to:
  /// **'Create PO draft'**
  String get createDraft;

  /// No description provided for @reviewDraft.
  ///
  /// In en, this message translates to:
  /// **'Review draft PO-{id}'**
  String reviewDraft(String id);

  /// No description provided for @branchEmpty.
  ///
  /// In en, this message translates to:
  /// **'No exceptions in {branch}.'**
  String branchEmpty(String branch);

  /// No description provided for @needsConnection.
  ///
  /// In en, this message translates to:
  /// **'Connect to create or decide on orders.'**
  String get needsConnection;

  /// No description provided for @draftCreated.
  ///
  /// In en, this message translates to:
  /// **'Draft PO-{id} created'**
  String draftCreated(String id);

  /// No description provided for @nothingToOrder.
  ///
  /// In en, this message translates to:
  /// **'Nothing to order: current stock covers expected demand.'**
  String get nothingToOrder;

  /// No description provided for @orderQty.
  ///
  /// In en, this message translates to:
  /// **'Order {qty} {unit}'**
  String orderQty(String qty, String unit);

  /// No description provided for @likelyNeed.
  ///
  /// In en, this message translates to:
  /// **'likely need {low}–{high} over {days} days'**
  String likelyNeed(String low, String high, String days);

  /// No description provided for @costLine.
  ///
  /// In en, this message translates to:
  /// **'Est. stockout risk {stockout} · waste risk {waste}'**
  String costLine(String stockout, String waste);

  /// No description provided for @chartSummary.
  ///
  /// In en, this message translates to:
  /// **'Next {days} days: about {p50} expected, likely between {p10} and {p90}. Current stock of {onHand} lasts about {cover} days.'**
  String chartSummary(String days, String p50, String p10, String p90, String onHand, String cover);

  /// No description provided for @viewDaily.
  ///
  /// In en, this message translates to:
  /// **'Daily demand'**
  String get viewDaily;

  /// No description provided for @viewCover.
  ///
  /// In en, this message translates to:
  /// **'Stock cover'**
  String get viewCover;

  /// No description provided for @showAsList.
  ///
  /// In en, this message translates to:
  /// **'Show as list'**
  String get showAsList;

  /// No description provided for @showChart.
  ///
  /// In en, this message translates to:
  /// **'Show chart'**
  String get showChart;

  /// No description provided for @legendActual.
  ///
  /// In en, this message translates to:
  /// **'Actual sales'**
  String get legendActual;

  /// No description provided for @legendSoldOut.
  ///
  /// In en, this message translates to:
  /// **'Sold out — true demand was higher'**
  String get legendSoldOut;

  /// No description provided for @legendP50.
  ///
  /// In en, this message translates to:
  /// **'Expected (p50)'**
  String get legendP50;

  /// No description provided for @legendRange.
  ///
  /// In en, this message translates to:
  /// **'Likely range (p10–p90)'**
  String get legendRange;

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today;

  /// No description provided for @onHandLine.
  ///
  /// In en, this message translates to:
  /// **'On hand {qty}'**
  String onHandLine(String qty);

  /// No description provided for @cumulativeDemand.
  ///
  /// In en, this message translates to:
  /// **'Cumulative demand'**
  String get cumulativeDemand;

  /// No description provided for @whyThisNumber.
  ///
  /// In en, this message translates to:
  /// **'Why this number?'**
  String get whyThisNumber;

  /// No description provided for @howCalculated.
  ///
  /// In en, this message translates to:
  /// **'How it\'s calculated'**
  String get howCalculated;

  /// No description provided for @howCalculatedBody.
  ///
  /// In en, this message translates to:
  /// **'The model forecasts daily demand quantiles. A calibration step, fitted on recent weeks the model never trained on, adjusts the range so the p90 is exceeded about 1 day in 10. The order covers demand from delivery day for the chosen horizon at the chosen service level, minus stock on hand and on order. For perishables it is capped at what can sell before expiry.'**
  String get howCalculatedBody;

  /// No description provided for @coverageFootnote.
  ///
  /// In en, this message translates to:
  /// **'Range = calibrated p10–p90. Backtest p90 coverage: {coverage} (simulated data).'**
  String coverageFootnote(String coverage);

  /// No description provided for @coverageUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Backtest coverage is not available yet.'**
  String get coverageUnavailable;

  /// No description provided for @noOrderNeeded.
  ///
  /// In en, this message translates to:
  /// **'No order needed. Current stock covers expected demand.'**
  String get noOrderNeeded;

  /// No description provided for @forecastsNotReady.
  ///
  /// In en, this message translates to:
  /// **'Forecasts aren\'t ready yet.'**
  String get forecastsNotReady;

  /// No description provided for @wasteCapApplied.
  ///
  /// In en, this message translates to:
  /// **'Shelf-life cap applied'**
  String get wasteCapApplied;

  /// No description provided for @recommendedOrder.
  ///
  /// In en, this message translates to:
  /// **'Recommended order'**
  String get recommendedOrder;

  /// No description provided for @date.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get date;

  /// No description provided for @ordersDrafts.
  ///
  /// In en, this message translates to:
  /// **'Drafts ({count})'**
  String ordersDrafts(int count);

  /// No description provided for @ordersDecided.
  ///
  /// In en, this message translates to:
  /// **'Decided'**
  String get ordersDecided;

  /// No description provided for @ordersEmpty.
  ///
  /// In en, this message translates to:
  /// **'No drafts to review.'**
  String get ordersEmpty;

  /// No description provided for @ordersDecidedEmpty.
  ///
  /// In en, this message translates to:
  /// **'No decided orders yet.'**
  String get ordersDecidedEmpty;

  /// No description provided for @poTitle.
  ///
  /// In en, this message translates to:
  /// **'PO-{id}'**
  String poTitle(String id);

  /// No description provided for @poItems.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item} other{{count} items}}'**
  String poItems(int count);

  /// No description provided for @poValue.
  ///
  /// In en, this message translates to:
  /// **'Recommended {value}'**
  String poValue(String value);

  /// No description provided for @poHeader.
  ///
  /// In en, this message translates to:
  /// **'{branch} · {days}-day cover · {level} service level'**
  String poHeader(String branch, String days, String level);

  /// No description provided for @createdBy.
  ///
  /// In en, this message translates to:
  /// **'Created by {user} · {time}'**
  String createdBy(String user, String time);

  /// No description provided for @decidedBy.
  ///
  /// In en, this message translates to:
  /// **'Decided by {user} · {time}'**
  String decidedBy(String user, String time);

  /// No description provided for @changedFrom.
  ///
  /// In en, this message translates to:
  /// **'Changed from {qty}'**
  String changedFrom(String qty);

  /// No description provided for @likelyRange.
  ///
  /// In en, this message translates to:
  /// **'likely {low}–{high}'**
  String likelyRange(String low, String high);

  /// No description provided for @approveOrder.
  ///
  /// In en, this message translates to:
  /// **'Approve order'**
  String get approveOrder;

  /// No description provided for @rejectOrder.
  ///
  /// In en, this message translates to:
  /// **'Reject order'**
  String get rejectOrder;

  /// No description provided for @reject.
  ///
  /// In en, this message translates to:
  /// **'Reject'**
  String get reject;

  /// No description provided for @saveChanges.
  ///
  /// In en, this message translates to:
  /// **'Save changes ({count})'**
  String saveChanges(int count);

  /// No description provided for @discard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get discard;

  /// No description provided for @decisionsOffline.
  ///
  /// In en, this message translates to:
  /// **'Connect to decide on orders. Decisions aren\'t queued offline, so two managers can\'t approve the same order twice.'**
  String get decisionsOffline;

  /// No description provided for @alreadyDecided.
  ///
  /// In en, this message translates to:
  /// **'This order was already decided.'**
  String get alreadyDecided;

  /// No description provided for @approvedSnack.
  ///
  /// In en, this message translates to:
  /// **'Order approved'**
  String get approvedSnack;

  /// No description provided for @rejectedSnack.
  ///
  /// In en, this message translates to:
  /// **'Order rejected'**
  String get rejectedSnack;

  /// No description provided for @modifiedSnack.
  ///
  /// In en, this message translates to:
  /// **'Changes saved and order approved'**
  String get modifiedSnack;

  /// No description provided for @decisionReason.
  ///
  /// In en, this message translates to:
  /// **'Reason: {reason}'**
  String decisionReason(String reason);

  /// No description provided for @reasonTitleModify.
  ///
  /// In en, this message translates to:
  /// **'Why are you changing this order?'**
  String get reasonTitleModify;

  /// No description provided for @reasonTitleReject.
  ///
  /// In en, this message translates to:
  /// **'Why are you rejecting this order?'**
  String get reasonTitleReject;

  /// No description provided for @chipPromotion.
  ///
  /// In en, this message translates to:
  /// **'Planned promotion'**
  String get chipPromotion;

  /// No description provided for @chipSupplier.
  ///
  /// In en, this message translates to:
  /// **'Supplier shortage'**
  String get chipSupplier;

  /// No description provided for @chipEvent.
  ///
  /// In en, this message translates to:
  /// **'Branch event or closure'**
  String get chipEvent;

  /// No description provided for @chipStorage.
  ///
  /// In en, this message translates to:
  /// **'Storage limit'**
  String get chipStorage;

  /// No description provided for @chipForecast.
  ///
  /// In en, this message translates to:
  /// **'Forecast looks wrong'**
  String get chipForecast;

  /// No description provided for @reasonField.
  ///
  /// In en, this message translates to:
  /// **'Reason (required)'**
  String get reasonField;

  /// No description provided for @reasonRequired.
  ///
  /// In en, this message translates to:
  /// **'Add a reason so the team knows why this changed.'**
  String get reasonRequired;

  /// No description provided for @reasonTooLong.
  ///
  /// In en, this message translates to:
  /// **'Keep the reason under 500 characters.'**
  String get reasonTooLong;

  /// No description provided for @auditNote.
  ///
  /// In en, this message translates to:
  /// **'This reason is saved to the audit log with your name.'**
  String get auditNote;

  /// No description provided for @accuracyIntro.
  ///
  /// In en, this message translates to:
  /// **'How often the real demand stayed under our p90 \'safe\' number in past tests. Target: 90 %.'**
  String get accuracyIntro;

  /// No description provided for @coverageTitle.
  ///
  /// In en, this message translates to:
  /// **'p90 coverage by method'**
  String get coverageTitle;

  /// No description provided for @target90.
  ///
  /// In en, this message translates to:
  /// **'Target 90 %'**
  String get target90;

  /// No description provided for @metricsTable.
  ///
  /// In en, this message translates to:
  /// **'Metrics by method'**
  String get metricsTable;

  /// No description provided for @metricModel.
  ///
  /// In en, this message translates to:
  /// **'Method'**
  String get metricModel;

  /// No description provided for @backtestDesign.
  ///
  /// In en, this message translates to:
  /// **'Backtest design'**
  String get backtestDesign;

  /// No description provided for @evaluatedOnSimulated.
  ///
  /// In en, this message translates to:
  /// **'Evaluated on simulated data for a fictional chain.'**
  String get evaluatedOnSimulated;

  /// No description provided for @whyCalibration.
  ///
  /// In en, this message translates to:
  /// **'Why calibration matters'**
  String get whyCalibration;

  /// No description provided for @whyCalibrationBody.
  ///
  /// In en, this message translates to:
  /// **'An uncalibrated range can look reasonable yet be exceeded far more often than promised. Conformal calibration measures the model\'s real errors on recent weeks it never trained on and shifts the range until the p90 holds about 9 days in 10.'**
  String get whyCalibrationBody;

  /// No description provided for @metricsUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Model metrics aren\'t available yet. Run forecasting.py to generate them.'**
  String get metricsUnavailable;

  /// No description provided for @generatedAt.
  ///
  /// In en, this message translates to:
  /// **'Generated {time}'**
  String generatedAt(String time);

  /// No description provided for @errorGeneric.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Try again.'**
  String get errorGeneric;

  /// No description provided for @errorNetwork.
  ///
  /// In en, this message translates to:
  /// **'Can\'t reach the server. Check your connection and try again.'**
  String get errorNetwork;

  /// No description provided for @errorSessionExpired.
  ///
  /// In en, this message translates to:
  /// **'Your session ended. Sign in again.'**
  String get errorSessionExpired;

  /// No description provided for @units.
  ///
  /// In en, this message translates to:
  /// **'{qty} {unit}'**
  String units(String qty, String unit);

  /// No description provided for @branchAndSku.
  ///
  /// In en, this message translates to:
  /// **'{branch} · {sku}'**
  String branchAndSku(String branch, String sku);

  /// UI text: categoryBakery
  ///
  /// In en, this message translates to:
  /// **'Bakery'**
  String get categoryBakery;

  /// UI text: categoryBeverages
  ///
  /// In en, this message translates to:
  /// **'Beverages'**
  String get categoryBeverages;

  /// UI text: categoryChilledDairy
  ///
  /// In en, this message translates to:
  /// **'Chilled & dairy'**
  String get categoryChilledDairy;

  /// UI text: categoryHousehold
  ///
  /// In en, this message translates to:
  /// **'Household'**
  String get categoryHousehold;

  /// UI text: categoryPantry
  ///
  /// In en, this message translates to:
  /// **'Pantry'**
  String get categoryPantry;

  /// UI text: categoryReadyMeals
  ///
  /// In en, this message translates to:
  /// **'Ready meals'**
  String get categoryReadyMeals;

  /// UI text: categorySnacks
  ///
  /// In en, this message translates to:
  /// **'Snacks'**
  String get categorySnacks;

  /// UI text: tomorrow
  ///
  /// In en, this message translates to:
  /// **'Tomorrow'**
  String get tomorrow;

  /// UI text: expiryEmpty
  ///
  /// In en, this message translates to:
  /// **'Nothing expires in the next 48 hours.'**
  String get expiryEmpty;

  /// UI text: undoTooLate
  ///
  /// In en, this message translates to:
  /// **'Already sent. Count the item again to correct it.'**
  String get undoTooLate;

  /// UI text: statusResolved
  ///
  /// In en, this message translates to:
  /// **'Resolved'**
  String get statusResolved;

  /// UI text: retryNow
  ///
  /// In en, this message translates to:
  /// **'Retry now'**
  String get retryNow;

  /// UI text: simulateOffline
  ///
  /// In en, this message translates to:
  /// **'Simulate offline'**
  String get simulateOffline;

  /// UI text: simulateOfflineHelp
  ///
  /// In en, this message translates to:
  /// **'Blocks every request so you can test the outbox and saved data.'**
  String get simulateOfflineHelp;

  /// UI text: usabilityTitle
  ///
  /// In en, this message translates to:
  /// **'Usability research'**
  String get usabilityTitle;

  /// UI text: sourceLabel
  ///
  /// In en, this message translates to:
  /// **'Source'**
  String get sourceLabel;

  /// UI text: runsOut
  ///
  /// In en, this message translates to:
  /// **'Runs out ~{day}'**
  String runsOut(String day);

  /// UI text: onHandPlusOrder
  ///
  /// In en, this message translates to:
  /// **'On hand + on order {qty}'**
  String onHandPlusOrder(String qty);

  /// UI text: coverBandNote
  ///
  /// In en, this message translates to:
  /// **'Band = summed daily p10/p90, wider than the order range above. It shows timing only.'**
  String get coverBandNote;

  /// UI text: approvedQtyLine
  ///
  /// In en, this message translates to:
  /// **'Approved {approved} · recommended {recommended}'**
  String approvedQtyLine(String approved, String recommended);

  /// UI text: methodSeasonalNaive
  ///
  /// In en, this message translates to:
  /// **'Seasonal naive'**
  String get methodSeasonalNaive;

  /// UI text: methodAutoEts
  ///
  /// In en, this message translates to:
  /// **'AutoETS'**
  String get methodAutoEts;

  /// UI text: methodLgbmRaw
  ///
  /// In en, this message translates to:
  /// **'LightGBM (uncalibrated)'**
  String get methodLgbmRaw;

  /// UI text: methodLgbmBuffer
  ///
  /// In en, this message translates to:
  /// **'LightGBM + error buffer'**
  String get methodLgbmBuffer;

  /// UI text: methodLgbmConformal
  ///
  /// In en, this message translates to:
  /// **'LightGBM + conformal'**
  String get methodLgbmConformal;

  /// UI text: metricMase
  ///
  /// In en, this message translates to:
  /// **'MASE'**
  String get metricMase;

  /// UI text: metricWape
  ///
  /// In en, this message translates to:
  /// **'WAPE'**
  String get metricWape;

  /// UI text: metricPinball
  ///
  /// In en, this message translates to:
  /// **'Pinball p90'**
  String get metricPinball;

  /// UI text: metricCoverage
  ///
  /// In en, this message translates to:
  /// **'p90 coverage'**
  String get metricCoverage;

  /// UI text: metricInterval
  ///
  /// In en, this message translates to:
  /// **'p10–p90 coverage'**
  String get metricInterval;

  /// UI text: metricCost
  ///
  /// In en, this message translates to:
  /// **'Simulated cost'**
  String get metricCost;
}

class _AppLocalizationsDelegate extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>['en', 'id'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'id':
      return AppLocalizationsId();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
